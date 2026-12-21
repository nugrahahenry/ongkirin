// Runs the real Supabase Edge Function source (index.ts) under Node:
// - globalThis.Deno provides env + serve (serve captures the handler)
// - createClient() returns a PostgREST-like client backed by PGlite as service_role
// - globalThis.fetch is routed to fake RajaOngkir / Midtrans providers
// Requires: node --experimental-strip-types --import ./edge/register.mjs
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { asRole } from '../db.mjs';

const functionsDir = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../functions');

function normalize(value) {
  if (typeof value === 'bigint') return Number(value);
  if (value instanceof Date) return value.toISOString();
  if (Array.isArray(value)) return value.map(normalize);
  if (value && typeof value === 'object') {
    return Object.fromEntries(Object.entries(value).map(([k, v]) => [k, normalize(v)]));
  }
  return value;
}

function param(value) {
  if (value !== null && typeof value === 'object' && !(value instanceof Date)) return JSON.stringify(value);
  return value;
}

const IDENT = /^[a-z_][a-z0-9_]*$/;
function ident(name) {
  if (!IDENT.test(name)) throw new Error(`unsafe identifier ${name}`);
  return name;
}

class Query {
  constructor(run, table) {
    this.run = run;
    this.table = ident(table);
    this.mode = 'select';
    this.columns = '*';
    this.filters = [];
    this.params = [];
    this.orderBy = [];
    this.returning = null;
  }
  select(columns = '*') {
    const cols = columns.split(',').map((c) => c.trim()).filter(Boolean);
    const list = cols.length === 1 && cols[0] === '*' ? '*' : cols.map(ident).join(', ');
    if (this.mode === 'select') this.columns = list;
    else this.returning = list;
    return this;
  }
  eq(column, value) {
    this.params.push(value === null ? null : String(value));
    this.filters.push(`${ident(column)}::text = $${this.params.length}`);
    return this;
  }
  in(column, values) {
    this.params.push(values.map(String));
    this.filters.push(`${ident(column)}::text = any($${this.params.length}::text[])`);
    return this;
  }
  order(column, { ascending = true } = {}) {
    this.orderBy.push(`${ident(column)} ${ascending ? 'asc' : 'desc'}`);
    return this;
  }
  insert(row) {
    this.mode = 'insert';
    this.row = row;
    return this;
  }
  update(row) {
    this.mode = 'update';
    this.row = row;
    return this;
  }
  buildSql() {
    const where = this.filters.length ? ` where ${this.filters.join(' and ')}` : '';
    if (this.mode === 'select') {
      const order = this.orderBy.length ? ` order by ${this.orderBy.join(', ')}` : '';
      return { sql: `select ${this.columns} from public.${this.table}${where}${order}`, params: this.params };
    }
    const keys = Object.keys(this.row).map(ident);
    if (this.mode === 'insert') {
      const values = keys.map((_, i) => `$${i + 1}`);
      return {
        sql: `insert into public.${this.table} (${keys.join(', ')}) values (${values.join(', ')}) returning ${this.returning ?? '*'}`,
        params: keys.map((k) => param(this.row[k])),
      };
    }
    const offset = this.params.length;
    const sets = keys.map((k, i) => `${k} = $${offset + i + 1}`);
    return {
      sql: `update public.${this.table} set ${sets.join(', ')}${where} returning ${this.returning ?? '*'}`,
      params: [...this.params, ...keys.map((k) => param(this.row[k]))],
    };
  }
  async execute() {
    const { sql, params } = this.buildSql();
    try {
      const rows = await this.run(sql, params);
      return { data: normalize(rows), error: null };
    } catch (error) {
      return { data: null, error: { message: error.message, details: error.detail ?? null, code: error.code } };
    }
  }
  async maybeSingle() {
    const result = await this.execute();
    if (result.error) return result;
    if (result.data.length > 1) return { data: null, error: { message: 'multiple rows' } };
    return { data: result.data[0] ?? null, error: null };
  }
  async single() {
    const result = await this.execute();
    if (result.error) return result;
    if (result.data.length !== 1) return { data: null, error: { message: 'expected one row' } };
    return { data: result.data[0], error: null };
  }
  then(resolve, reject) {
    return this.execute().then(resolve, reject);
  }
}

export function installRuntime({ db, env, tokens, providers }) {
  const run = async (sql, params) =>
    (await asRole(db, 'service_role', null, (tx) => tx.query(sql, params))).rows;

  globalThis.__ONGKIRIN_TEST__ = {
    createClient() {
      return {
        auth: {
          async getUser(token) {
            const id = tokens.get(token);
            return id
              ? { data: { user: { id } }, error: null }
              : { data: { user: null }, error: { message: 'invalid JWT' } };
          },
        },
        from(table) {
          return new Query(run, table);
        },
        async rpc(name, args = {}) {
          const keys = Object.keys(args).map(ident);
          const sql = `select public.${ident(name)}(${keys.map((k, i) => `${k} => $${i + 1}`).join(', ')}) as r`;
          try {
            const rows = await run(sql, keys.map((k) => param(args[k])));
            return { data: normalize(rows[0].r), error: null };
          } catch (error) {
            return { data: null, error: { message: error.message, details: error.detail ?? null, code: error.code } };
          }
        },
      };
    },
  };

  globalThis.Deno = {
    env: { get: (key) => env.get(key) },
    serve(handler) {
      globalThis.__ONGKIRIN_TEST__.lastHandler = handler;
    },
  };

  globalThis.fetch = async (input, init = {}) => {
    const url = typeof input === 'string' ? input : input.url;
    for (const provider of providers) {
      const response = await provider(url, init);
      if (response) return response;
    }
    throw new Error(`unexpected outbound fetch to ${url}`);
  };
}

let loadCounter = 0;
export async function loadFunction(name) {
  const file = pathToFileURL(path.join(functionsDir, name, 'index.ts')).href;
  globalThis.__ONGKIRIN_TEST__.lastHandler = null;
  await import(`${file}?load=${loadCounter++}`);
  const handler = globalThis.__ONGKIRIN_TEST__.lastHandler;
  if (!handler) throw new Error(`${name} did not call Deno.serve`);
  return handler;
}
