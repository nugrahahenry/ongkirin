import {createServer} from "node:http";
import {createReadStream, realpathSync, statSync} from "node:fs";
import {extname,resolve,sep} from "node:path";
import {site} from "../admin-local-stack.mjs";

const mime={
  ".html":"text/html; charset=utf-8", ".js":"application/javascript", ".json":"application/json",
  ".wasm":"application/wasm", ".ttf":"font/ttf", ".otf":"font/otf", ".woff2":"font/woff2",
  ".png":"image/png", ".ico":"image/x-icon", ".jpg":"image/jpeg", ".jpeg":"image/jpeg",
  ".svg":"image/svg+xml", ".webp":"image/webp", ".css":"text/css", ".bin":"application/octet-stream",
};

export function reviewServer(web,session,mode="local") {
  const dir=realpathSync(web);
  const issuing=new Set();
  return createServer(async (req,res)=>{
    const end=(status,body="")=>{
      res.statusCode=status;
      res.end(body);
    };
    res.setHeader("Cache-Control","no-store");
    res.setHeader("X-Content-Type-Options","nosniff");
    res.setHeader("X-Frame-Options","DENY");
    res.setHeader("Cross-Origin-Resource-Policy","same-origin");
    res.setHeader("Referrer-Policy","no-referrer");
    if (req.headers.host!==new URL(site).host) return end(403);
    if (req.url==="/__review/session" || req.url==="/__review/applicant") {
      if (req.method!=="POST" || req.headers.origin!==site ||
          req.headers["sec-fetch-site"]!=="same-origin" || req.headers["x-ongkirin-review"]!=="1" ||
          req.headers["transfer-encoding"] || Number(req.headers["content-length"]??0)!==0) return end(403);
      const kind=req.url==="/__review/applicant"?"applicant":"operator";
      if(issuing.has(kind)) return end(429);
      issuing.add(kind);
      try {
        res.setHeader("Content-Type","text/plain");
        return end(200,await session(kind));
      } catch {
        return end(503);
      } finally {
        issuing.delete(kind);
      }
    }
    if (req.method!=="GET" && req.method!=="HEAD") return end(405);
    if (req.url==="/__review/health") {
      res.setHeader("X-Ongkirin-Mode",mode);
      return end(200,"ongkirin-admin-a5");
    }
    serveAsset(dir,req,res,end);
  });
}

export function serveAsset(dir,req,res,end) {
  try {
    const path=decodeURIComponent(req.url.split("?")[0]);
    if (!path.startsWith("/") || /[\\:\0]/.test(path) || path.split("/").some(part=>part.startsWith("."))) return end(404);
    const file=realpathSync(resolve(dir,path==="/"?"index.html":path.slice(1)));
    if(!file.startsWith(dir+sep) || !statSync(file).isFile() || file.endsWith(".map")) return end(404);
    res.setHeader("Content-Type",mime[extname(file)]??"application/octet-stream");
    if(req.method==="HEAD") return end(200);
    createReadStream(file).on("error",()=>res.destroy()).pipe(res);
  } catch {
    end(404);
  }
}
