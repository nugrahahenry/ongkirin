import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { cityReferences } from './city-reference.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const envPath = path.join(here, '.env');

if (fs.existsSync(envPath)) {
  for (const line of fs.readFileSync(envPath, 'utf8').split(/\r?\n/)) {
    const match = line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$/);
    if (match && !process.env[match[1]]) {
      process.env[match[1]] = match[2].replace(/^['"]|['"]$/g, '');
    }
  }
}

const port = Number(process.env.PORT || 8787);
const host = process.env.PROXY_HOST || '127.0.0.1';
// Only a loopback child of the Admin launcher can emit server-side timings.
const recordTimings = host === '127.0.0.1' && process.connected &&
  process.env.ONGKIRIN_REVIEW_TIMING_IPC === '1';
const recordCities = recordTimings && process.env.ONGKIRIN_REVIEW_CITIES_IPC === '1';
function report(message) {
  if (!recordTimings || !process.connected) return;
  process.send(message, (error) => {
    if (error) console.warn('Pengukuran kinerja proxy tidak terkirim.');
  });
}
const upstreamOrigin = 'https://rajaongkir.komerce.id';
const maxBodyBytes = 16 * 1024;
const maxQueryLength = 160;
const requestTimeoutMs = 20_000;
const mapThrottleMs = 1_100;
const geocodeCache = new Map();
const rateBuckets = new Map();
let lastMapRequestAt = 0;

const apiRoutes = new Map([
  ['/api/v1/destination/domestic-destination', new Set(['GET'])],
  ['/api/v1/calculate/domestic-cost', new Set(['POST'])],
]);

class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

function allowedOrigin(origin) {
  if (!origin) return null;
  const configured = (process.env.APP_ORIGIN || '')
    .split(',')
    .map((value) => value.trim())
    .filter(Boolean);
  if (configured.includes(origin)) return origin;
  if (process.env.ALLOW_LOCAL_ORIGINS === 'false') return null;
  try {
    const parsed = new URL(origin);
    if (
      (parsed.protocol === 'http:' || parsed.protocol === 'https:') &&
      (parsed.hostname === 'localhost' || parsed.hostname === '127.0.0.1')
    ) {
      return origin;
    }
  } catch (_) {
    return null;
  }
  return null;
}

function addCorsHeaders(request, response) {
  const origin = allowedOrigin(request.headers.origin);
  if (origin) {
    response.setHeader('Access-Control-Allow-Origin', origin);
    response.setHeader('Access-Control-Allow-Headers', 'Content-Type');
    response.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    response.setHeader('Vary', 'Origin');
  }
}

function writeJson(response, status, payload) {
  response.writeHead(status, { 'Content-Type': 'application/json' });
  response.end(JSON.stringify(payload));
}

function readBody(request) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    request.on('data', (chunk) => {
      size += chunk.length;
      if (size > maxBodyBytes) {
        reject(new HttpError(413, 'Request body terlalu besar.'));
        request.destroy();
        return;
      }
      chunks.push(chunk);
    });
    request.on('end', () => resolve(Buffer.concat(chunks)));
    request.on('error', reject);
  });
}

async function fetchWithTimeout(url, options = {}) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), requestTimeoutMs);
  try {
    return await fetch(url, { ...options, signal: controller.signal });
  } finally {
    clearTimeout(timer);
  }
}

async function fetchJson(url, options = {}) {
  const upstreamResponse = await fetchWithTimeout(url, options);
  const body = await upstreamResponse.text();
  let payload;
  try {
    payload = JSON.parse(body);
  } catch (_) {
    throw new Error(`Response peta tidak valid (${upstreamResponse.status}).`);
  }
  if (!upstreamResponse.ok) {
    throw new Error(payload.message || `Layanan peta menolak request (${upstreamResponse.status}).`);
  }
  return payload;
}

async function waitForMapThrottle() {
  const elapsed = Date.now() - lastMapRequestAt;
  if (elapsed < mapThrottleMs) {
    await new Promise((resolve) => setTimeout(resolve, mapThrottleMs - elapsed));
  }
  lastMapRequestAt = Date.now();
}

async function geocodePlace(query) {
  const normalized = query.trim().slice(0, maxQueryLength);
  const cached = geocodeCache.get(normalized);
  if (cached) return cached;
  await waitForMapThrottle();
  const geocodeUrl = new URL('https://nominatim.openstreetmap.org/search');
  geocodeUrl.searchParams.set('format', 'jsonv2');
  geocodeUrl.searchParams.set('limit', '1');
  geocodeUrl.searchParams.set('countrycodes', 'id');
  geocodeUrl.searchParams.set('q', `${normalized}, Indonesia`);
  const results = await fetchJson(geocodeUrl, {
    headers: { 'User-Agent': 'Ongkirin/1.0 local development' },
  });
  const place = Array.isArray(results) ? results[0] : null;
  if (!place?.lat || !place?.lon) throw new Error('Lokasi tidak ditemukan.');
  const placeResult = {
    label: place.display_name || normalized,
    latitude: Number(place.lat),
    longitude: Number(place.lon),
  };
  if (geocodeCache.size >= 100) geocodeCache.delete(geocodeCache.keys().next().value);
  geocodeCache.set(normalized, placeResult);
  return placeResult;
}

function checkRateLimit(request) {
  const address = request.socket.remoteAddress || 'local';
  const now = Date.now();
  const bucket = rateBuckets.get(address);
  if (!bucket || now - bucket.startedAt >= 60_000) {
    rateBuckets.set(address, { startedAt: now, count: 1 });
    return;
  }
  bucket.count += 1;
  if (bucket.count > 60) throw new HttpError(429, 'Terlalu banyak request.');
}

function validateApiRoute(requestUrl, request) {
  const methods = apiRoutes.get(requestUrl.pathname);
  if (!methods || !methods.has(request.method)) {
    throw new HttpError(404, 'Proxy endpoint tidak ditemukan.');
  }
  for (const key of requestUrl.searchParams.keys()) {
    if (!['search', 'limit', 'offset'].includes(key)) {
      throw new HttpError(400, 'Parameter query tidak diizinkan.');
    }
  }
  if (requestUrl.pathname.endsWith('/domestic-destination')) {
    const search = requestUrl.searchParams.get('search') || '';
    if (search.trim().length < 2 || search.length > maxQueryLength) {
      throw new HttpError(400, 'Parameter pencarian tidak valid.');
    }
  }
  if (request.method === 'POST' && request.headers['content-type'] !== 'application/x-www-form-urlencoded') {
    throw new HttpError(415, 'Content-Type request tidak didukung.');
  }
}

function validateGetQuery(requestUrl, allowedKeys) {
  for (const key of requestUrl.searchParams.keys()) {
    if (!allowedKeys.includes(key)) {
      throw new HttpError(400, 'Parameter query tidak diizinkan.');
    }
  }
  if (requestUrl.search.length > maxQueryLength * 2) {
    throw new HttpError(400, 'Query terlalu panjang.');
  }
}

async function forwardRajaOngkir(request, response, requestUrl) {
  const key = process.env.RAJAONGKIR_API_KEY?.trim();
  if (!key) {
    writeJson(response, 500, {
      code: 'RAJAONGKIR_NOT_CONFIGURED',
      message: 'Proxy belum memiliki konfigurasi upstream.',
    });
    return;
  }

  const body = request.method === 'GET' ? undefined : await readBody(request);
  const upstreamUrl = `${upstreamOrigin}${requestUrl.pathname}${requestUrl.search}`;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), requestTimeoutMs);
  const started = performance.now();
  let outcome = 'error';

  try {
    const upstream = await fetch(upstreamUrl, {
      method: request.method,
      headers: {
        key,
        ...(body ? { 'Content-Type': 'application/x-www-form-urlencoded' } : {}),
      },
      body,
      redirect: 'error',
      signal: controller.signal,
    });

    if (!upstream.ok) {
      void upstream.body?.cancel().catch(() => {});
      if (upstream.status === 429) {
        writeJson(response, 429, {
          code: 'RAJAONGKIR_RATE_LIMITED',
          message: 'RajaOngkir sedang membatasi permintaan. Coba lagi nanti.',
        });
      } else if (upstream.status >= 400 && upstream.status < 500) {
        writeJson(response, upstream.status, {
          code: 'RAJAONGKIR_UPSTREAM_REJECTED',
          message: 'RajaOngkir menolak permintaan.',
        });
      } else {
        writeJson(response, 502, {
          code: 'RAJAONGKIR_UPSTREAM_UNAVAILABLE',
          message: 'Layanan RajaOngkir belum tersedia.',
        });
      }
      return;
    }

    const payload = Buffer.from(await upstream.arrayBuffer());
    outcome = 'ok';
    response.writeHead(upstream.status, {
      'Content-Type': upstream.headers.get('content-type') || 'application/json',
    });
    response.end(payload);
    // Only the trusted provider response, after the browser response has ended.
    // No address, query string, user/session ID or provider payload crosses IPC.
    if (recordCities && requestUrl.pathname === '/api/v1/destination/domestic-destination' &&
        upstream.status === 200 && payload.length <= 1024 * 1024) {
      setImmediate(() => {
        try {
          const cities = cityReferences(JSON.parse(payload.toString('utf8')));
          if (cities.length) report({cities});
        } catch {
          console.warn('Referensi kota tidak dapat dibaca.');
        }
      });
    }
  } catch {
    const timedOut = controller.signal.aborted;
    if (timedOut) outcome = 'timeout';
    writeJson(response, timedOut ? 504 : 502, {
      code: timedOut ? 'RAJAONGKIR_UPSTREAM_TIMEOUT' : 'RAJAONGKIR_UPSTREAM_UNAVAILABLE',
      message: timedOut ? 'RajaOngkir tidak merespons tepat waktu.' : 'Layanan RajaOngkir belum tersedia.',
    });
  } finally {
    clearTimeout(timer);
    if (recordTimings) {
      report({ outcome, duration: Math.round(performance.now() - started) });
    }
  }
}

const server = http.createServer(async (request, response) => {
  addCorsHeaders(request, response);
  try {
    checkRateLimit(request);
    if (request.method === 'OPTIONS') {
      response.writeHead(204);
      response.end();
      return;
    }

    const requestUrl = new URL(
      request.url,
      `http://${request.headers.host || `${host}:${port}`}`,
    );

    if (requestUrl.pathname === '/geocode/reverse') {
      if (request.method !== 'GET') throw new HttpError(405, 'Method tidak diizinkan.');
      validateGetQuery(requestUrl, ['lat', 'lon']);
      const latitude = Number(requestUrl.searchParams.get('lat'));
      const longitude = Number(requestUrl.searchParams.get('lon'));
      if (!Number.isFinite(latitude) || !Number.isFinite(longitude) || latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) {
        throw new HttpError(400, 'Koordinat lokasi tidak valid.');
      }
      await waitForMapThrottle();
      const geocodeUrl = new URL('https://nominatim.openstreetmap.org/reverse');
      geocodeUrl.searchParams.set('format', 'jsonv2');
      geocodeUrl.searchParams.set('addressdetails', '1');
      geocodeUrl.searchParams.set('zoom', '18');
      geocodeUrl.searchParams.set('lat', `${latitude}`);
      geocodeUrl.searchParams.set('lon', `${longitude}`);
      const geocodeResponse = await fetchWithTimeout(geocodeUrl, {
        headers: { 'User-Agent': 'Ongkirin/1.0 local development' },
      });
      response.writeHead(geocodeResponse.status, {
        'Content-Type': geocodeResponse.headers.get('content-type') || 'application/json',
      });
      response.end(Buffer.from(await geocodeResponse.arrayBuffer()));
      return;
    }

    if (requestUrl.pathname === '/maps/route') {
      if (request.method !== 'GET') throw new HttpError(405, 'Method tidak diizinkan.');
      validateGetQuery(requestUrl, ['origin', 'destination']);
      const originQuery = requestUrl.searchParams.get('origin')?.trim();
      const destinationQuery = requestUrl.searchParams.get('destination')?.trim();
      if (!originQuery || !destinationQuery || originQuery.length > maxQueryLength || destinationQuery.length > maxQueryLength) {
        throw new HttpError(400, 'Asal dan tujuan rute belum lengkap.');
      }
      const origin = await geocodePlace(originQuery);
      const destination = await geocodePlace(destinationQuery);
      await waitForMapThrottle();
      const routeUrl = new URL(
        `https://router.project-osrm.org/route/v1/driving/${origin.longitude},${origin.latitude};${destination.longitude},${destination.latitude}`,
      );
      routeUrl.searchParams.set('overview', 'full');
      routeUrl.searchParams.set('geometries', 'geojson');
      routeUrl.searchParams.set('steps', 'false');
      const routePayload = await fetchJson(routeUrl, {
        headers: { 'User-Agent': 'Ongkirin/1.0 local development' },
      });
      const route = routePayload.routes?.[0];
      if (!route?.geometry) throw new Error('Rute jalan tidak ditemukan.');
      writeJson(response, 200, {
        origin,
        destination,
        route: {
          distanceMeters: route.distance,
          durationSeconds: route.duration,
          geometry: route.geometry,
        },
      });
      return;
    }

    validateApiRoute(requestUrl, request);
    await forwardRajaOngkir(request, response, requestUrl);
  } catch (error) {
    const status = error instanceof HttpError ? error.status : 502;
    const message = error?.name === 'AbortError'
      ? 'Upstream timeout.'
      : error?.message || 'Proxy gagal memproses request.';
    writeJson(response, status, { message });
  }
});

if (recordTimings) process.once('disconnect', () => server.close());
server.listen(port, host, () => {
  report({ ready: Boolean(process.env.RAJAONGKIR_API_KEY?.trim()) });
  console.log(`RajaOngkir proxy aktif di http://${host}:${server.address().port}`);
  if (!process.env.RAJAONGKIR_API_KEY?.trim()) {
    console.log('RAJAONGKIR_API_KEY belum ada di proxy/.env. Request API akan ditolak.');
  }
});
