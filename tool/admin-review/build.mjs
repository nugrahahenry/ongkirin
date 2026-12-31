import {existsSync, readFileSync, readdirSync, unlinkSync, writeFileSync} from "node:fs";
import {join} from "node:path";
import {api,digest,root,run,work} from "../admin-local-stack.mjs";

export const web=join(work,"web");

export function build(key, sandbox=false, photos=false) {
  const defines=JSON.stringify({
    ONGKIRIN_ADMIN_LOCAL_URL:api,
    ONGKIRIN_ADMIN_LOCAL_PUBLISHABLE_KEY:key,
    ONGKIRIN_ADMIN_REVIEW:true,
    ONGKIRIN_LOCAL_PHOTOS:photos,
    ONGKIRIN_MARKETING_LOCAL:true,
    ONGKIRIN_SELLER_LOCAL:true,
    ONGKIRIN_FULFILLMENT_LOCAL:true,
    SUPABASE_URL:api, SUPABASE_PUBLISHABLE_KEY:key,
    ONGKIRIN_E3_TRANSACTIONS_ENABLED:sandbox, ONGKIRIN_E7_PAYMENT_SANDBOX_ENABLED:sandbox,
    ONGKIRIN_E7_ADDRESSES_ENABLED:true, ONGKIRIN_E7_ORDERS_ENABLED:true,
  });
  const inputs=["pubspec.lock","pubspec.yaml",".dart_tool/package_config.json", ...["lib","web","assets"].flatMap(dir =>
    readdirSync(join(root,dir),{recursive:true,withFileTypes:true})
      .filter(entry=>entry.isFile()).map(entry=>join(entry.parentPath,entry.name)).sort())];
  const stamp=join(work,"build.sha256");
  const hash=digest(defines+inputs.map(path=>path+digest(readFileSync(path.startsWith(root)?path:join(root,path)))).join("\n"));
  if (existsSync(stamp) && readFileSync(stamp,"utf8")===hash && existsSync(join(web,"main.dart.js"))) {
    console.log("Build Admin lokal masih sesuai.");
    return;
  }
  console.log("Membangun Flutter Web Admin lokal…");
  const file=join(work,"local-public.json");
  writeFileSync(file,defines);
  try {
    const args=["build","web","--release","--no-pub","--no-web-resources-cdn",
      "-t","lib/main_admin_local.dart","--output=.dart_tool/admin-review-a5/web",
      "--dart-define-from-file=.dart_tool/admin-review-a5/local-public.json"];
    const windows=process.platform==="win32";
    run(windows?"cmd.exe":"flutter", windows?["/d","/c","flutter.bat",...args]:args,
      "Flutter build web",{timeout:420000,env:{FLUTTER_SUPPRESS_ANALYTICS:"true"}});
    writeFileSync(stamp,hash);
  } finally {
    unlinkSync(file);
  }
}
