// From the repository root: node tool/admin-local.mjs [--with-proxy | --with-sandbox] [--no-open] or --stop
import {spawn} from "node:child_process";
import {existsSync,mkdirSync,readFileSync,unlinkSync,writeFileSync} from "node:fs";
import {once} from "node:events";
import {join} from "node:path";
import {setTimeout as sleep} from "node:timers/promises";
import {site,startStack,stopStack,work} from "./admin-local-stack.mjs";
import {build,web} from "./admin-review/build.mjs";
import {prepareOperator} from "./admin-review/operator.mjs";
import {reviewServer} from "./admin-review/server.mjs";
import {startShippingProxy} from "./admin-review/shipping.mjs";

const stopFile=join(work,"stop");
const lock=join(work,"runner.pid");
const options=process.argv.slice(2);
const sandbox=options.includes("--with-sandbox");

async function online() {
  try {
    const res=await fetch(site+"/__review/health",{signal:AbortSignal.timeout(1500),redirect:"error"});
    return res.ok && (await res.text())==="ongkirin-admin-a5";
  } catch {
    return false;
  }
}

function openChrome() {
  console.log("Ongkirin Admin lokal siap di "+site+"/");
  if(options.includes("--no-open")) return;
  const exe=process.platform==="win32"
    ? [process.env.ProgramFiles,process.env["ProgramFiles(x86)"],process.env.LOCALAPPDATA]
        .filter(Boolean).map(dir=>join(dir,"Google","Chrome","Application","chrome.exe")).find(existsSync)
    : "google-chrome";
  const manual=()=>console.warn("Buka alamat di atas di Chrome untuk meninjau panel.");
  if (!exe) return manual();
  const chrome=spawn(exe,[site+"/"],{detached:true,stdio:"ignore"});
  chrome.once("error",manual);
  chrome.unref();
}

function running() {
  if(!existsSync(lock)) return false;
  const pid=Number(readFileSync(lock,"utf8"));
  if(!Number.isSafeInteger(pid)||pid<=0) throw new Error("File PID tidak valid");
  try {
    process.kill(pid,0);
    return true;
  } catch(error) {
    if(error.code!=="ESRCH") throw error;
    unlinkSync(lock);
    return false;
  }
}

async function main() {
  if(options.some(arg=>!["--no-open","--stop","--with-proxy","--with-sandbox"].includes(arg)) ||
      (options.includes("--stop") && options.length!==1)) {
    throw new Error("Gunakan node tool/admin-local.mjs [--with-proxy | --with-sandbox] [--no-open] atau --stop");
  }
  mkdirSync(work,{recursive:true});
  if(options.includes("--stop")) {
    if(!running()) {
      stopStack();
    } else {
      writeFileSync(stopFile,"stop");
      for(let i=0;i<120 && existsSync(lock);i++) await sleep(500);
      if(existsSync(lock)) throw new Error("Penghentian belum selesai. Periksa terminal runner.");
    }
    return console.log("Panel lokal berhenti. Data review disimpan di volume Docker.");
  }
  if(await online()) {
    if(sandbox || options.includes("--with-proxy")) console.log("Runner sudah aktif. Untuk mengganti mode, hentikan dahulu dengan --stop.");
    return openChrome();
  }
  if(running()) throw new Error("Runner A5 sudah berjalan. Tunggu sampai build siap.");
  writeFileSync(lock,String(process.pid),{flag:"wx"});
  let operator,server,stopProxy,started=false;
  try {
    if(existsSync(stopFile)) unlinkSync(stopFile);
    const key=startStack({sandbox});
    started=true;
    build(key,sandbox);
    operator=await prepareOperator(key);
    server=reviewServer(web,operator.session);
    const url=new URL(site);
    server.listen(Number(url.port),url.hostname);
    await once(server,"listening");
    if(sandbox || options.includes("--with-proxy")) stopProxy=startShippingProxy();
    if(sandbox) console.log("Toko dan Midtrans Sandbox: "+site+"/?shop=1");
    console.log("Simulasi lokal khusus komputer ini. Tekan Ctrl+C atau jalankan node tool/admin-local.mjs --stop.");
    openChrome();
    await new Promise(resolve=>{
      const stop=()=>{
        clearInterval(timer);
        resolve();
      };
      const timer=setInterval(()=>{if(existsSync(stopFile)) stop();},600);
      process.once("SIGINT",stop);
      process.once("SIGTERM",stop);
    });
  } finally {
    stopProxy?.();
    server?.close();
    server?.closeAllConnections();
    try {
      operator?.revoke();
    } finally {
      try {
        if(started) stopStack();
      } finally {
        if(existsSync(stopFile)) unlinkSync(stopFile);
        unlinkSync(lock);
      }
    }
  }
}

main().catch(error=>{
  console.error("Admin lokal:",error.message);
  process.exitCode=1;
});
