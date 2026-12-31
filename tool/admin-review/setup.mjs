// This is the only local command that can fetch missing dependencies.
// --check and normal application starts never invoke the installation path.
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { parseEnv } from "node:util";
import { cachedSdk, composeConfig, digest, docker, root, run, sandboxProviders, sdkCache, verifySdk } from "../admin-local-stack.mjs";

const archiveUrl = "https://registry.npmjs.org/@supabase/supabase-js/-/supabase-js-2.112.3.tgz";
const archiveHash = "f28b54178a3ab925260562e4089beb8bb3edccee1cea6391ebe20facff0aa211";
const windows = process.platform === "win32";

export function extractSdk(bytes) {
  if (digest(bytes) !== archiveHash) throw Error("Checksum arsip Supabase JS tidak cocok.");
  // No npm scripts and no archive paths written to disk.
  const result = spawnSync("tar", ["-xzOf", "-", "package/dist/umd/supabase.js"], {
    input: bytes, windowsHide: true, timeout: 15000, maxBuffer: 1024 * 1024,
  });
  if (result.status !== 0) throw Error("Periksa tar di PATH atau tentukan ONGKIRIN_ADMIN_SDK_UMD.");
  const sdk = verifySdk(result.stdout.toString("utf8"));
  if (!sdk) throw Error("Checksum isi Supabase JS tidak cocok.");
  return sdk;
}

async function getSdk() {
  const response = await fetch(archiveUrl, {redirect:"error", signal:AbortSignal.timeout(60000)});
  if (!response.ok) throw Error("Unduhan SDK gagal, HTTP "+response.status);
  const chunks = [];
  let size = 0;
  for await (const chunk of response.body) {
    size += chunk.length;
    if (size > 1024 * 1024) throw Error("Ukuran arsip SDK tidak sesuai.");
    chunks.push(chunk);
  }
  return extractSdk(Buffer.concat(chunks));
}

function flutter(args) {
  return run(windows ? "cmd.exe" : "flutter", windows ? ["/d","/c","flutter.bat",...args] : args,
    "Flutter "+args[0]+" gagal. Periksa Flutter di PATH dan pubspec.lock", {
      timeout:420000,env:{FLUTTER_SUPPRESS_ANALYTICS:"true",DART_SUPPRESS_ANALYTICS:"true"},
    });
}

export function localImages() {
  const {services} = composeConfig("check","check");
  return [...new Set(Object.values(services).map(service=>service.image))];
}

export function checkProviderFile({sandbox,proxy},file=join(root,"proxy",".env")) {
  if(!sandbox && !proxy) return;
  if(!existsSync(file)) throw Error("Buat proxy/.env mengikuti proxy/.env.template untuk mode ini.");
  const values = parseEnv(readFileSync(file,"utf8"));
  if(sandbox) sandboxProviders(values);
  else if(!values.RAJAONGKIR_API_KEY?.trim()) throw Error("Lengkapi RAJAONGKIR_API_KEY di proxy/.env.");
}

export async function prepareLocal({install=false,sandbox=false,proxy=false}={}) {
  if(Number(process.versions.node.split(".")[0]) < 24) throw Error("Gunakan Node.js 24 atau lebih baru.");
  checkProviderFile({sandbox,proxy});
  if (docker(["info","--format","{{.OSType}}"],"Aktifkan Docker Desktop dengan Linux containers") !== "linux")
    throw Error("Docker harus memakai Linux containers.");
  docker(["compose","version","--short"],"Periksa Docker Compose v2");
  console.log("OK Node, Docker Linux dan Compose.");
  flutter(["--version"]);
  const images = localImages();
  const list = () => new Set(docker(["image","ls","--format","{{.Repository}}:{{.Tag}}"],"Inventaris image lokal").split(/\r?\n/));
  const available = list();
  const missing = images.filter(name=>!available.has(name));
  const pub = join(root,".dart_tool","package_config.json");
  const sdk = cachedSdk();
  if(install) {
    for(const name of missing) {
      console.log("Menyiapkan "+name);
      docker(["pull",name],"Unduhan Docker gagal untuk "+name,undefined,900000);
    }
    if (!existsSync(sdkCache) || !verifySdk(readFileSync(sdkCache,"utf8"))) {
      const bundle=sdk ?? await getSdk();
      mkdirSync(dirname(sdkCache),{recursive:true});
      writeFileSync(sdkCache,bundle,{flag:existsSync(sdkCache)?"w":"wx"});
    }
    flutter(["pub","get","--enforce-lockfile"]);
  }
  const pending=[];
  if(!existsSync(pub)) pending.push("dependensi Flutter");
  if(!(install?cachedSdk():sdk)) pending.push("Supabase JS");
  const after=install?list():available;
  pending.push(...images.filter(name=>!after.has(name)));
  if(pending.length) throw Error("Belum siap: "+pending.join(", ")+". Jalankan node tool/admin-local.mjs --setup.");
  console.log("OK Flutter, cache SDK terverifikasi dan "+images.length+" image lokal.");
  if (sandbox || proxy) console.log("OK format konfigurasi "+(sandbox?"Sandbox dan RajaOngkir":"RajaOngkir")+". Provider belum dihubungi.");
}
