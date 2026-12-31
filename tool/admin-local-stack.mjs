// Infrastructure for the disposable Admin review only. No linked-project commands.
import { createHash, createHmac, randomBytes } from "node:crypto";
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { parseEnv } from "node:util";
import * as tls from "node:tls";
import { checkoutRoutes } from "./admin-review/router/sandbox.mjs";

export const root = fileURLToPath(new URL("../", import.meta.url));
export const work = join(root, ".dart_tool", "admin-review-a5");
export const project = "ongkirin-review-a5";
export const api = "http://127.0.0.1:56821";
export const site = "http://127.0.0.1:5194";
export const storageImage = "supabase/storage-api:v1.112.8";
const db = project + "-db-1";
const windows = process.platform === "win32";
const engine = windows ? "npipe:////./pipe/dockerDesktopLinuxEngine" : "unix:///var/run/docker.sock";
const edges = ["admin-read-v1", "admin-catalog-read-v2", "admin-stock-v1", "admin-catalog-write-v1", "admin-orders-read-v1", "admin-analytics-v1", "marketing-events-v1", "seller-applications-v1", "order-fulfillment-v1"];

export function digest(input) {
  return createHash("sha256").update(input).digest("hex");
}

export function run(bin, args, label, { input, env = {}, timeout = 180000 } = {}) {
  const result = spawnSync(bin, args, {
    cwd: root, input, timeout, windowsHide: true, encoding: "utf8", maxBuffer: 8 * 1024 * 1024,
    env: { ...process.env, DOCKER_HOST: engine, ...env },
  });
  // CLI status and auth responses can contain keys. Only surface a limited diagnostic.
  if (result.status !== 0) {
    const code = (result.stderr ?? "").match(/(?:ERROR:\s+|SQLSTATE )[A-Z0-9]{5}|[a-zA-Z0-9_]+\.dart:\d+:\d+: Error|port is already allocated|address already in use|unhealthy/i)?.[0];
    throw new Error(label + " (" + (code ?? result.error?.code ?? result.status) + ")");
  }
  return result.stdout.trim();
}

export function docker(args, label, input, timeout) {
  return run("docker", ["--host",engine,...args], label, {input,timeout});
}

export function sql(input, label, vars={}) {
  return databaseQuery(db,input,label,vars);
}

function databaseQuery(container,input,label,vars={}) {
  const args = Object.entries(vars).flatMap(([key,value]) => {
    if (!/^[a-z_]+$/.test(key) || !/^[0-9a-f-]{36}$/.test(value)) throw new Error("ID fixture tidak valid");
    return ["-v", key + "=" + value];
  });
  return docker(["exec","-i",container,"psql","-XqAt","-U","postgres","-d","postgres",
    "-v","ON_ERROR_STOP=1","-v","VERBOSITY=sqlstate",...args], label, input);
}

export const sdkCache=join(work,"supabase","functions","_shared","supabase_fixture_sdk.mjs");

export function verifySdk(source) {
  const data=source+(source.endsWith("export const createClient = supabase.createClient;\r\n")?
    "":"export const createClient = supabase.createClient;\r\n");
  return digest(data)==="fee35d04af6b88e2d577da0008b234ed258f09a76a918095c75167325d338b04" ? data : null;
}

export function cachedSdk(base=join(work,"supabase")) {
  const dart=join(root,".dart_tool");
  const sdk="functions/_shared/supabase_fixture_sdk.mjs";
  const candidates=[
    join(base,sdk),join(work,"supabase",sdk),process.env.ONGKIRIN_ADMIN_SDK_UMD,
    join(root,"node_modules/@supabase/supabase-js/dist/umd/supabase.js"),
    ...(existsSync(dart)?readdirSync(dart):[]).filter(name=>name.startsWith("ad05-")).flatMap(name=>[
      join(dart,name,"supabase",sdk),join(dart,name,"vendor/package/dist/umd/supabase.js"),
    ]),
  ];
  for (const path of candidates) {
    if(!path || !existsSync(path)) continue;
    const data=verifySdk(readFileSync(path,"utf8"));
    if(data) return data;
  }
  return null;
}

function prepare(sandbox,base=join(work,"supabase")) {
  const put = (name, data) => {
    const target = join(base,name);
    mkdirSync(resolve(target,".."), {recursive:true});
    writeFileSync(target,data);
  };
  const bundle=cachedSdk(base);
  if (!bundle) throw new Error("SDK lokal belum siap. Jalankan node tool/admin-local.mjs --setup.");
  put("functions/_shared/supabase_fixture_sdk.mjs",bundle);
  for (const file of ["index.ts","handler.mjs"]) {
    put("functions/admin-photos-local/"+file,
      readFileSync(join(root,"tool/admin-review/photos",file),"utf8"));
  }
  if (sandbox) {
    if (!tls.getCACertificates) throw new Error("Mode Sandbox memerlukan Node 24.");
    const roots=new Set([...tls.getCACertificates("default"),...tls.getCACertificates("system")]);
    put("ca.pem",[...roots].join("\n"));
  }
  for (const name of ["_shared/admin_read.mjs","_shared/admin_cursor.mjs",
    ...(sandbox?["_shared/payment_status.mjs",...checkoutRoutes.map(route=>route+"/index.ts")]:[]),
    "order-fulfillment-v1/support.mjs",
    ...edges.flatMap(edge=>[edge+"/handler.mjs",edge+"/index.ts"])]) {
    const content=readFileSync(join(root,"supabase","functions",name),"utf8");
    put("functions/"+name, content.replace("npm:@supabase/supabase-js@2","../_shared/supabase_fixture_sdk.mjs"));
  }
}

const fresh = () => randomBytes(32).toString("hex");
function jwt(role, secret) {
  const encode = object => Buffer.from(JSON.stringify(object)).toString("base64url");
  const data = encode({ alg:"HS256",typ:"JWT" }) + "." + encode({ role, iss:"supabase", exp:(Math.floor(Date.now()/86400000)+2)*86400 });
  return data+"."+createHmac("sha256",secret).update(data).digest("base64url");
}

function settings() {
  const exists = docker(["ps","-a","--filter","name=^/"+db+"$","--format","{{.Names}}"],"Docker Desktop Linux");
  if (!exists) {
    const volumes=docker(["volume","ls","--format","{{.Name}}"],"Cek volume A5");
    if(volumes.split(/\r?\n/).includes(project+"_data")) {
      throw new Error("Volume A5 masih ada tanpa container DB. Pulihkan konfigurasi lokal lama dulu. Data tidak dihapus.");
    }
    return [fresh(),fresh(),true];
  }
  const info=JSON.parse(docker(["inspect",db,"--format","{{json .Config}}"],"Periksa stack review"));
  if (info.Labels["com.docker.compose.project"]!==project) throw new Error("Nama stack sudah digunakan");
  return ["POSTGRES_PASSWORD","JWT_SECRET"].map(name=>{
    const value=info.Env.find(line=>line.startsWith(name+"="))?.split("=")[1];
    if (!/^[a-f0-9]{64}$/.test(value)) throw new Error("Stack A5 tidak dikenal");
    return value;
  });
}

export function sandboxProviders(values) {
  const payment=values.MIDTRANS_SERVER_KEY?.trim();
  const shipping=values.RAJAONGKIR_API_KEY?.trim();
  if (values.MIDTRANS_ENVIRONMENT?.trim().toLowerCase()!=="sandbox" ||
      !/^SB-Mid-server-[\w-]+$/.test(payment??"") || !shipping || /\s/.test(shipping)) {
    throw new Error("Periksa konfigurasi Midtrans Sandbox dan RajaOngkir di proxy/.env.");
  }
  return {payment,shipping};
}

export function composeConfig(password,secret,sandbox=false) {
  const uri = name=>"postgres://"+name+":"+password+"@db:5432/postgres";
  const image = name=>"public.ecr.aws/supabase/"+name;
  const mount = (source,target)=>({type:"bind",source:join(root,source),target,read_only:true});
  return {name:project,networks:{default:{internal:true},web:{}},services:{
    db:{image:image("postgres:17.12.0.009"),
      environment:{POSTGRES_PASSWORD:password,PGPASSWORD:password,JWT_SECRET:secret,JWT_EXP:"3600"},
      command:["postgres","-c","config_file=/etc/postgresql/postgresql.conf"],
      volumes:["data:/var/lib/postgresql/data"]},
    auth:{image:"ghcr.io/supabase/gotrue:v2.199.0",environment:{
      GOTRUE_API_HOST:"0.0.0.0",GOTRUE_API_PORT:"9999",API_EXTERNAL_URL:api+"/auth/v1",GOTRUE_SITE_URL:site,
      GOTRUE_DB_DRIVER:"postgres",GOTRUE_DB_DATABASE_URL:uri("supabase_auth_admin"),
      GOTRUE_JWT_SECRET:secret,GOTRUE_JWT_AUD:"authenticated",GOTRUE_JWT_DEFAULT_GROUP_NAME:"authenticated",
      GOTRUE_JWT_ISSUER:api+"/auth/v1",GOTRUE_MAILER_AUTOCONFIRM:"true",GOTRUE_EXTERNAL_EMAIL_ENABLED:"true",
      GOTRUE_LOG_LEVEL:"error"}},
    rest:{image:image("postgrest:v16.8"),environment:{PGRST_DB_URI:uri("authenticator"),
      PGRST_DB_ANON_ROLE:"anon",PGRST_DB_SCHEMAS:"public",PGRST_JWT_SECRET:secret,PGRST_LOG_LEVEL:"error"}},
    storage:{image:storageImage,volumes:["photos:/var/lib/storage"],environment:{
      ANON_KEY:jwt("anon",secret),SERVICE_KEY:jwt("service_role",secret),AUTH_JWT_SECRET:secret,
      DATABASE_URL:uri("supabase_storage_admin"),STORAGE_PUBLIC_URL:api,
      STORAGE_BACKEND:"file",FILE_STORAGE_BACKEND_PATH:"/var/lib/storage",
      FILE_SIZE_LIMIT:"393216",GLOBAL_S3_BUCKET:"ongkirin",TENANT_ID:"ongkirin",REGION:"local",
      ENABLE_IMAGE_TRANSFORMATION:"false",LOG_LEVEL:"error"}},
    checkout:{profiles:["sandbox"],networks:["default","web"],image:image("edge-runtime:v1.82.0"),
      command:["start","--main-service","/opt/sandbox","--quiet"],
      tmpfs:["/run/checkout:mode=0700"],
      volumes:[mount(".dart_tool/admin-review-a5/supabase/functions","/opt/functions"),
        mount("tool/admin-review/sandbox","/opt/sandbox"),
        mount(".dart_tool/admin-review-a5/supabase/ca.pem","/opt/ca.pem")],
      environment:{DENO_TLS_CA_STORE:"system",SSL_CERT_FILE:"/opt/ca.pem",
        SUPABASE_SERVICE_ROLE_KEY:jwt("service_role",secret)}},
    edge:{image:image("edge-runtime:v1.82.0"),command:["start","--main-service","/opt/router","--quiet"],
      volumes:[mount(".dart_tool/admin-review-a5/supabase/functions","/opt/functions"),mount("tool/admin-review/router","/opt/router")],
      environment:{SUPABASE_URL:"http://kong:8000",SUPABASE_SERVICE_ROLE_KEY:jwt("service_role",secret),
        ONGKIRIN_ADMIN_A1_ENABLED:"true", ONGKIRIN_ADMIN_A2_ENABLED:"true",
        ONGKIRIN_ADMIN_A3_ENABLED:"true", ONGKIRIN_ADMIN_A4_ENABLED:"true",
        ONGKIRIN_ADMIN_ANALYTICS_ENABLED:"true", ONGKIRIN_MARKETING_LOCAL:"true",
        ONGKIRIN_SELLER_LOCAL:"true",
        ONGKIRIN_FULFILLMENT_LOCAL:"true",
        ONGKIRIN_LOCAL_CHECKOUT:String(sandbox),
        ONGKIRIN_ADMIN_A1_JWT_ISSUER:api+"/auth/v1", ONGKIRIN_APP_ORIGIN:site,
        ONGKIRIN_ADMIN_A2_CURSOR_SECRET:fresh(),ONGKIRIN_ADMIN_A4_CURSOR_SECRET:fresh()}},
    kong:{image:image("kong:2.8.1"),networks:["default","web"],ports:["127.0.0.1:56821:8000"],
      volumes:[mount("tool/admin-review/kong.yml","/opt/kong.yml")],
      environment:{KONG_DATABASE:"off",KONG_DECLARATIVE_CONFIG:"/opt/kong.yml",KONG_DNS_ORDER:"LAST,A,CNAME",
        KONG_ADMIN_LISTEN:"off",KONG_PROXY_ACCESS_LOG:"off",KONG_LOG_LEVEL:"error"}}
  },volumes:{data:{},photos:{}}};
}

function compose(config,...args){
  return docker(["compose","--env-file",windows?"NUL":"/dev/null","--project-name",project,"-f","-",...args],
    "Compose A5 "+args[0],JSON.stringify(config));
}

export function stopStack() {
  const [password,secret]=settings();
  compose(composeConfig(password,secret),"--profile","sandbox","stop","-t","5");
}

// The bare image needs the two Supabase service logins before Auth starts.
// Only a fresh, uninitialized local database can pass both checks.
function bootstrapDatabase(container) {
  if(container!==db && !/^ongkirin-refund-[0-9a-f]{16}-db-1$/.test(container)) throw Error("Unexpected database target");
  docker(["exec","-i",container,"psql","-XqAt","-U","supabase_admin","-d","postgres","-v","ON_ERROR_STOP=1"],
    "Inisialisasi layanan database lokal",String.raw`\getenv initial POSTGRES_PASSWORD
      begin;
      do $$ begin
        if inet_client_addr() is not null or to_regclass('review_local.migrations') is not null
          or to_regclass('public.profiles') is not null or to_regclass('auth.sessions') is not null
          then raise exception 'Expected fresh local database'; end if;
      end $$;
      alter role supabase_auth_admin password :'initial';
      alter role authenticator password :'initial';
      commit;`);
}

const wait = ms=>Atomics.wait(new Int32Array(new SharedArrayBuffer(4)),0,0,ms);
function ready(check, label) {
  for (let i=0;i<45;i++) {
    try { if (check()) return; } catch { /* startup may briefly refuse connections */ }
    wait(650);
  }
  throw new Error("Belum siap: "+label);
}

function migrate(sql, {freshVolume=false}={}) {
  const dir=join(root,"supabase","migrations");
  const files=readdirSync(dir).filter(f=>/^\d+_\w+\.sql$/.test(f)).sort();
  sql("create schema if not exists review_local; revoke all on schema review_local from public; create table if not exists review_local.migrations (file text primary key, checksum text not null);","Riwayat lokal");
  const history=freshVolume ? new Map() :
    new Map(sql("select file,checksum from review_local.migrations;","Cek riwayat").split("\n").map(row=>row.split("|")));
  for (const file of files) {
    const body=readFileSync(join(dir,file),"utf8").replaceAll("\r","");
    if (history.has(file)) {
      if (history.get(file)!==digest(body)) throw new Error("Migrasi lokal berubah: "+file);
      continue;
    }
    sql("begin;\n"+body+"\ninsert into review_local.migrations values ('"+file+"','"+digest(body)+"'); commit;","Migrasi lokal "+file);
  }
  sql(readFileSync(join(root,"tool/admin-review/order-sources.sql"),"utf8"),"Referensi transaksi A5");
  sql(readFileSync(join(root,"tool/admin-review/sellers.sql"),"utf8"),"Pengajuan seller A5");
  sql(readFileSync(join(root,"tool/admin-review/commerce.sql"),"utf8"),"Agregat rute dan retensi A5");
  sql(readFileSync(join(root,"tool/admin-review/marketing.sql"),"utf8"),"Event pemasaran A5");
  sql(readFileSync(join(root,"tool/admin-review/cancellation.sql"),"utf8"),"Pembatalan pesanan A5");
  sql(readFileSync(join(root,"tool/admin-review/wallet.sql"),"utf8"),"Saldo belanja A5");
  sql(readFileSync(join(root,"tool/admin-review/order-reads.sql"),"utf8"),"Pembacaan pembatalan A5");
  sql(readFileSync(join(root,"tool/admin-review/fulfillment.sql"),"utf8"),"Pemenuhan pesanan A5");
  sql(readFileSync(join(root,"tool/admin-review/support.sql"),"utf8"),"Komplain dan tindak lanjut dana A5");
  sql(readFileSync(join(root,"tool/admin-review/order-inbox.sql"),"utf8"),"Notifikasi pesanan A5");
  sql(readFileSync(join(root,"tool/admin-review/store-actions.sql"),"utf8"),"Bukti dan pembayaran saldo A5");
  sql("notify pgrst,'reload schema';","Refresh skema");
}

function initializeStorage(up) {
  // Initialize only the unused Storage service login in this Compose project.
  // Never rotate an existing password or connect to a linked database.
  docker(["exec","-i",db,"psql","-XqAt","-U","supabase_admin","-d","postgres","-v","ON_ERROR_STOP=1"],
    "Inisialisasi Storage lokal",String.raw`\getenv initial POSTGRES_PASSWORD
      select inet_client_addr() is null and to_regclass('review_local.migrations') is not null
        and exists (select from pg_authid where rolname='supabase_storage_admin' and rolpassword is null)
        as initialize_storage \gset
      \if :initialize_storage
        alter role supabase_storage_admin password :'initial';
      \endif`);
  up("storage");
  ready(()=>docker(["exec",project+"-storage-1","node","-e",
    "fetch('http://127.0.0.1:5000/status').then(r=>process.exit(r.ok?0:1))"],"Storage",undefined,5000)==="","Storage");
  docker(["exec","-i",project+"-storage-1","node","--input-type=module"],
    "Bucket foto produk lokal",readFileSync(join(root,"tool/admin-review/photos/bucket.mjs"),"utf8"));
  sql(readFileSync(join(root,"tool/admin-review/photos/gallery.sql"),"utf8"),"Galeri foto produk");
}

export function startStack({sandbox=false}={}) {
  mkdirSync(work,{recursive:true});
  const providers=sandbox?sandboxProviders(parseEnv(readFileSync(join(root,"proxy/.env"),"utf8"))):null;
  prepare(sandbox);
  const [password,secret,firstStart]=settings();
  const cfg=composeConfig(password,secret,sandbox);
  const up=(...services)=>compose(cfg,"up","--pull","never","-d",...services);
  console.log("Menyiapkan Supabase lokal di Docker…");
  try {
    up("db");
    ready(()=>docker(["exec",db,"pg_isready","-h","127.0.0.1","-U","postgres"],"Postgres").includes("accepting connections"),"Postgres");
    if(firstStart) bootstrapDatabase(db);
    up("auth");
    ready(()=>sql("select to_regclass('auth.sessions') is not null;","Auth")==="t","Auth");
    migrate(sql);
    const photos=docker(["image","ls","--format","{{.Repository}}:{{.Tag}}"],"Image Storage lokal")
      .split(/\r?\n/).includes(storageImage);
    if (photos) initializeStorage(up);
    else console.log("Storage lokal belum tersedia. Pengelolaan foto dinonaktifkan.");
    cfg.services.edge.environment.ONGKIRIN_LOCAL_PHOTOS=String(photos);
    if (providers) {
      sql(readFileSync(join(root,"tool/admin-review/sandbox.sql"),"utf8"),"Asal checkout A5");
      up("--force-recreate","checkout");
      // Only RAM inside this local service. Never put provider keys in the
      // Compose config, CLI arguments, generated Dart defines, or mounted files.
      docker(["exec","-i",project+"-checkout-1","sh","-c","umask 077 && cat > /run/checkout/providers"],
        "Kunci provider lokal",JSON.stringify(providers));
    } else {
      compose(cfg,"--profile","sandbox","stop","-t","5","checkout");
    }
    up("rest","edge");
    // Kong reads its bind-mounted routes only at startup.
    up("--force-recreate","kong");
    const binding=docker(["port",project+"-kong-1","8000/tcp"],"Port A5");
    if(binding!=="127.0.0.1:56821") throw new Error("Binding eksternal ditolak");
    for (const stage of ["a1","a2","a3","a4","analytics"]) {
      const source=readFileSync(join(root,"supabase","verification","ad05_"+stage+"_database_preflight.sql"),"utf8");
      if (JSON.parse(sql(source,"Preflight "+stage)).database_checks_pass !== true) {
        throw new Error("Preflight "+stage+" gagal. Periksa migration lokal sebelum melanjutkan.");
      }
    }
    console.log("Preflight A1–A4 dan analitik lulus.");
    return {key:jwt("anon",secret),photos};
  } catch(error) {
    stopStack();
    throw error;
  }
}

// Use the same local Auth, PostgREST, Kong and Edge images as A5. A random
// Compose project with a volatile database ensures fixture orders, stock
// and credentials never reach a reviewer's persistent volume.
export async function withRefundStack(test,{releaseSql}={}) {
  const name="ongkirin-refund-"+randomBytes(8).toString("hex");
  const container=name+"-db-1";
  const base=join(root,".dart_tool",releaseSql?"hosted-rehearsal":"refund-e2e","supabase");
  prepare(false,base);
  const secret=fresh();
  const config=composeConfig(fresh(),secret);
  if(releaseSql) config.services.edge.environment.ONGKIRIN_REHEARSE_OPS="true";
  config.name=name;
  delete config.services.checkout;
  // Preserve the image's initialized data directory (including Auth roles).
  // Compose scopes this fresh volume under the random project name.
  config.volumes.data.name=name+"-data";
  config.services.edge.volumes.find(m=>m.target==="/opt/functions").source=join(base,"functions");
  config.services.kong.ports=["127.0.0.1::8000"];
  const stack=(...args)=>docker(["compose","--env-file",windows?"NUL":"/dev/null",
    "--project-name",name,"-f","-",...args],"Refund "+args[0],JSON.stringify(config));
  const query=(...args)=>databaseQuery(container,...args);
  const up=(...services)=>stack("up","--pull","never","-d",...services);
  try {
    up("db");
    ready(()=>docker(["exec",container,"pg_isready","-h","127.0.0.1","-U","postgres"],"Postgres").includes("accepting connections"),"Postgres");
    bootstrapDatabase(container);
    up("auth");
    ready(()=>query("select to_regclass('auth.sessions') is not null;","Auth")==="t","Auth");
    console.log("PASS local Auth schema");
    // Only this fresh volume has an empty migration history. Keep SQL in
    // order and send it in one psql session instead of 40 Docker round trips.
    if(releaseSql){
      const dir=join(root,"supabase","migrations");
      const existing=readdirSync(dir).filter(f=>/^\d+_\w+\.sql$/.test(f) && f<"20261222090001").sort();
      if(existing.length!==24) throw Error("Unexpected E3 baseline");
      query(existing.map(f=>readFileSync(join(dir,f),"utf8")).join("\n"),"E3 baseline");
      query(releaseSql+"rollback;","Hosted package rollback");
      if(query("select to_regnamespace('ongkirin_admin') is null and to_regnamespace('ongkirin_ops') is null;","Rollback verification")!=="t")
        throw Error("Rollback left new schemas");
      console.log("PASS release rollback on E3 baseline");
      query(releaseSql+"commit;","Hosted package rehearsal");
    }else{
      const statements=[];
      migrate(text=>statements.push(text),{freshVolume:true});
      query(statements.join("\n"),"Isolated A5 migration batch");
    }
    up("rest","edge","kong");
    const binding=stack("port","kong","8000");
    if(!/^127\.0\.0\.1:\d+$/.test(binding) || "http://"+binding===api) throw new Error("Unexpected refund gateway");
    console.log("PASS isolated local Supabase stack and migrations");
    return await test({url:"http://"+binding,key:jwt("anon",secret),query});
  } finally {
    stack("down","--volumes","--timeout","3");
  }
}
