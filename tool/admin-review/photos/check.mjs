import {readFileSync} from "node:fs";
import {sql} from "../../admin-local-stack.mjs";

const read = name=>readFileSync(new URL(name,import.meta.url),"utf8");
const source=read("gallery.sql").trim();
if (!source.endsWith("commit;")) throw Error("Missing transaction boundary");
sql(source.slice(0,-7)+read("test.sql")+"\nrollback;", "Uji transaksi foto A5");
console.log("PASS local photo RPC: roles, revoke, version, replay, sort, replace, cover (rollback)");
