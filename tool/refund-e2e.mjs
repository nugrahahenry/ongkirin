import {createServer} from 'node:http';
import {once} from 'node:events';
import {withRefundStack} from './admin-local-stack.mjs';
import {fixture} from './admin-review/refund-scenario.mjs';
import {runChrome} from './refund-chrome.mjs';

// Only serve the exact origin announced by this child Flutter test runner.
// No hosted endpoints, access tokens, provider calls or generic proxy routes.
await withRefundStack(async database=>{
  const scenario=await fixture(database);
  let origin;
  let port;
  let next;
  const server=createServer(async(req,res)=>{
    res.setHeader('Cache-Control','no-store');
    const finish=(status,data)=>{
      res.writeHead(status,{'content-type':'application/json'});
      res.end(JSON.stringify(data));
    };
    if(!origin || req.headers.origin!==origin || req.headers.host!=='127.0.0.1:'+port) return finish(403);
    res.setHeader('Access-Control-Allow-Origin',origin);
    res.setHeader('Access-Control-Allow-Methods','POST');
    res.setHeader('Access-Control-Allow-Headers','content-type');
    if(req.method==='OPTIONS')return finish(204);
    if(req.method!=='POST'||!req.headers['content-type']?.startsWith('application/json')||
        !(Number(req.headers['content-length'])<=535000))return finish(400);
    try {
      if(req.url==='/first')return finish(200,scenario.first);
      if(req.url==='/next'){
        next??=scenario.next();
        return finish(200,await next);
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
    await runChrome({port,allow(value){origin??=value;}});
    await scenario.verify();
  }finally{
    server.close();
    server.closeAllConnections();
  }
});
