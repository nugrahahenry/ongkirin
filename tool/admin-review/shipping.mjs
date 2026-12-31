import { fork } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { join } from 'node:path';
import { root, sql } from '../admin-local-stack.mjs';

// Only the child process has an IPC channel. Do not expose a browser write API,
// serialize requests, or pass a database credential to the shipping proxy.
export function shippingSamples(write = sql) {
  const queue = [];
  let warned = false;
  function warn() {
    if (!warned) console.warn('Tidak dapat menyimpan semua sampel Cek Ongkir.');
    warned = true;
  }
  return {
    observe(sample) {
      if (!sample || Object.keys(sample).length !== 2 ||
          !['ok', 'timeout', 'error'].includes(sample.outcome) ||
          !Number.isInteger(sample.duration) || sample.duration < 0 || sample.duration > 120000) {
        return false;
      }
      if (queue.length >= 250) {
        warn();
        return false;
      }
      queue.push(`('${randomUUID()}',to_timestamp(${Date.now()}/1000.0),'shipping','${sample.outcome}',${sample.duration})`);
      return true;
    },
    flush() {
      if (!queue.length) return;
      try {
        write('insert into ongkirin_admin.timings(id,observed_at,source,outcome,duration_ms) values ' +
          queue.join(',') + ' on conflict (id) do nothing;', 'Sampel Cek Ongkir');
        queue.length = 0;
        warned = false;
      } catch {
        // Retain the same IDs for a retry even if Docker lost the acknowledgement.
        warn();
      }
    },
  };
}

// Deduplicate pairs, not just IDs. Conflicting codes must reach quarantine
// even when returned in the same search. No timestamps or lookup history.
export function cityBatch(write = sql) {
  const pending = new Set();
  return {
    observe(pairs) {
      if (!Array.isArray(pairs) || pairs.length>1000 ||
          !pairs.every(row => Array.isArray(row) && row.length===2 &&
            Number.isInteger(row[0]) && row[0]>0 && row[0]<=2147483647 &&
            typeof row[1]==='string' && /^[1-9][0-9]{3}$/.test(row[1]))) return false;
      if (pending.size+pairs.length>5000) return false;
      for (const [id,code] of pairs) pending.add(`(${id},'${code}')`);
      return true;
    },
    flush() {
      if (!pending.size) return;
      try {
        write('select review_local.register_city(id,code) from (values '+
          [...pending].sort().join(',')+') refs(id,code);','Referensi kota A5');
        pending.clear();
      } catch {
        console.warn('Referensi kota belum tersimpan. Akan dicoba lagi.');
      }
    },
  };
}

export function startShippingProxy() {
  const samples = shippingSamples();
  const cities = cityBatch();
  const flush = () => { samples.flush(); cities.flush(); };
  const child = fork(join(root,'proxy','server.mjs'), [], {
    windowsHide: true, silent: true,
    execArgv: process.allowedNodeEnvironmentFlags.has('--use-system-ca') ? ['--use-system-ca'] : [],
    env: {
      PROXY_HOST: '127.0.0.1', PORT: '8787', ONGKIRIN_REVIEW_TIMING_IPC: '1',
      ONGKIRIN_REVIEW_CITIES_IPC: '1',
      RAJAONGKIR_API_KEY: process.env.RAJAONGKIR_API_KEY || '',
    },
  });
  child.stdout.resume();
  child.stderr.resume();
  let stopping = false;
  const timer = setInterval(flush, 5000);
  child.on('message', sample => {
    if (typeof sample?.ready === 'boolean') {
      console.log(sample.ready ? 'Proxy Cek Ongkir terhubung di 127.0.0.1:8787.'
        : 'Proxy aktif tanpa kunci RajaOngkir. Periksa proxy/.env.');
    } else if (sample?.cities && Object.keys(sample).length === 1) {
      if (!cities.observe(sample.cities)) console.warn('Batch referensi kota ditolak.');
    } else {
      samples.observe(sample);
    }
  });
  child.on('error', () => console.warn('Proxy Cek Ongkir gagal berjalan.'));
  child.on('close', () => {
    clearInterval(timer);
    if (!stopping) {
      console.warn('Proxy Cek Ongkir berhenti. Periksa port 8787.');
      flush();
    }
  });
  return () => {
    stopping = true;
    clearInterval(timer);
    if (child.exitCode == null && child.signalCode == null) child.kill();
    flush();
  };
}
