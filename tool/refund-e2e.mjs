import {createServer} from 'node:http';
import {once} from 'node:events';
import {realpathSync} from 'node:fs';
import {serveAsset} from './admin-review/server.mjs';
import {run,withRefundStack} from './admin-local-stack.mjs';
import {fixture} from './admin-review/refund-scenario.mjs';
import {runChrome} from './refund-chrome.mjs';

// Interactive mode serves only the compiled Flutter fixture on a random
// loopback port. Automated mode accepts only the child test runner's origin.
// No hosted endpoints, access tokens, provider calls or generic proxy routes.
const interactive=process.argv.includes('--interactive');
if(interactive){
  console.log('Building the interactive Flutter refund review…');
  const windows=process.platform==='win32';
  const args=['build','web','--release','--no-pub','--no-web-resources-cdn',
    '-t','test/refund_review.dart','--output=.dart_tool/refund-e2e/web'];
  run(windows?'cmd.exe':'flutter',windows?['/d','/c','flutter.bat',...args]:args,
    'Refund review Web build',{timeout:420000,env:{FLUTTER_SUPPRESS_ANALYTICS:'true'}});
}
const web=interactive?realpathSync(new URL('../.dart_tool/refund-e2e/web/',import.meta.url)):null;
await withRefundStack(async database=>{
  const scenario=await fixture(database);
  let origin;
  let port;
  let next;
  let done;
  let timer;
  const completed=new Promise(resolve=>{done=resolve;});
  const server=createServer(async(req,res)=>{
    res.setHeader('Cache-Control','no-store');
    const finish=(status,data)=>{
      res.writeHead(status,{'content-type':'application/json'});
      res.end(JSON.stringify(data));
    };
    if(!origin || req.headers.host!=='127.0.0.1:'+port) return finish(403);
    if(interactive && ['GET','HEAD'].includes(req.method)){
      res.setHeader('X-Frame-Options','DENY');
      res.setHeader('X-Content-Type-Options','nosniff');
      res.setHeader('Cross-Origin-Resource-Policy','same-origin');
      return serveAsset(web,req,res,finish);
    }
    if(req.headers.origin!==origin) return finish(403);
    res.setHeader('Access-Control-Allow-Origin',origin);
    res.setHeader('Access-Control-Allow-Methods','POST');
    res.setHeader('Access-Control-Allow-Headers','content-type');
    if(req.method==='OPTIONS')return finish(204);
    if(req.method!=='POST'||!req.headers['content-type']?.startsWith('application/json')||
        !(Number(req.headers['content-length'])<=535000))return finish(400);
    try {
      if(req.url==='/first')return finish(200,scenario.first);
      if(req.url==='/next'){
        next??=scenario.next().catch(error=>{next=undefined;throw error;});
        return finish(200,await next);
      }
      if(interactive && req.url==='/verify'){
        await scenario.verify();
        res.once('finish',()=>done(true));
        return finish(200,{verified:true});
      }
      if(!['/buyer','/staff'].includes(req.url))return finish(404);
      const role=req.url.slice(1);
      let raw='';
      req.setEncoding('utf8');
      for await (const chunk of req)raw+=chunk;
      const body=JSON.parse(raw);
      const {operation}=body;
      const allowed=role==='staff'?
        ['ADM-FULFILLMENT','ADM-SUPPORT','ADM-CASES','ADM-PROOF']:
        ['SHOP-FULFILLMENT','SHOP-BALANCE','SHOP-PAY-BALANCE','SHOP-ISSUE','SHOP-PROOF'];
      if(!allowed.includes(operation))return finish(403);
      const response=await scenario.invoke(role,body);
      console.log('Edge',operation,response.status);
      finish(response.status,await response.json());
    }catch{
      console.error('Local refund request failed');
      finish(500);
    }
  });
  server.listen(0,'127.0.0.1');
  await once(server,'listening');
  port=server.address().port;
  try{
    if(interactive){
      origin='http://127.0.0.1:'+port;
      console.log('Refund review',origin);
      timer=setTimeout(()=>done(false),15*60*1000);
      process.once('SIGINT',done);
      if((await completed)!==true)throw new Error('Review ended before a successful audit');
    }else{
      await runChrome({port,allow(value){origin??=value;}});
      await scenario.verify();
    }
  }finally{
    clearTimeout(timer);
    process.off('SIGINT',done);
    server.close();
    server.closeAllConnections();
  }
});
