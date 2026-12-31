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

export function startShippingProxy() {
  const samples = shippingSamples();
  const child = fork(join(root,'proxy','server.mjs'), [], {
    windowsHide: true, silent: true, execArgv: [],
    env: {
      PROXY_HOST: '127.0.0.1', PORT: '8787', ONGKIRIN_REVIEW_TIMING_IPC: '1',
      RAJAONGKIR_API_KEY: process.env.RAJAONGKIR_API_KEY || '',
    },
  });
  child.stdout.resume();
  child.stderr.resume();
  let stopping = false;
  const timer = setInterval(samples.flush, 5000);
  child.on('message', sample => {
    if (typeof sample?.ready === 'boolean') {
      console.log(sample.ready ? 'Proxy Cek Ongkir terhubung di 127.0.0.1:8787.'
        : 'Proxy aktif tanpa kunci RajaOngkir. Periksa proxy/.env.');
    } else {
      samples.observe(sample);
    }
  });
  child.on('error', () => console.warn('Proxy Cek Ongkir gagal berjalan.'));
  child.on('close', () => {
    clearInterval(timer);
    if (!stopping) {
      console.warn('Proxy Cek Ongkir berhenti. Periksa port 8787.');
      samples.flush();
    }
  });
  return () => {
    stopping = true;
    clearInterval(timer);
    if (child.exitCode == null && child.signalCode == null) child.kill();
    samples.flush();
  };
}
