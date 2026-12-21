// Dead Frontier backend. For now it serves map data:
//
//   GET /api/health                  -> { ok: true }
//   GET /api/tiles/14/{x}/{y}.pbf    -> an OpenStreetMap vector tile (buildings, roads)
//   GET /api/geocode?q=...           -> { lat, lon, name } for an address
//
// Tiles come from OpenFreeMap and are kept on disk, so each one is downloaded
// once for every player. Addresses go to Nominatim, with Photon as a backup.
// Map data is (c) OpenStreetMap contributors, under the ODbL.
//
// No packages needed: Node 22 or newer.

'use strict';
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');

const PORT = Number(process.env.PORT || 8070);
const HOST = process.env.HOST || '127.0.0.1';
const CACHE = path.resolve(process.env.CACHE_DIR || path.join(__dirname, 'cache'));
const TILEJSON = 'https://tiles.openfreemap.org/planet';
// The game only reads zoom 14, the most detailed level OpenFreeMap has.
const ZOOM = 14;
const USER_AGENT = 'DeadFrontier/1.0 (game map backend)';
// Tiles change weekly upstream. A cached tile is reused for this long.
const TILE_MAX_AGE_DAYS = 30;
const TEMPLATE_MAX_AGE_MS = 6 * 3600 * 1000;
// Nominatim asks for at most one request a second.
const GEOCODE_GAP_MS = 1100;

fs.mkdirSync(path.join(CACHE, 'tiles'), { recursive: true });
fs.mkdirSync(path.join(CACHE, 'geocode'), { recursive: true });

let template = null;
let templateAt = 0;
const inFlight = new Map();

async function tileTemplate() {
  if (template && Date.now() - templateAt < TEMPLATE_MAX_AGE_MS) return template;
  const saved = path.join(CACHE, 'template.txt');
  try {
    const reply = await fetch(TILEJSON, { headers: { 'User-Agent': USER_AGENT }, signal: AbortSignal.timeout(10000) });
    const json = await reply.json();
    if (Array.isArray(json.tiles) && json.tiles.length) {
      template = json.tiles[0];
      templateAt = Date.now();
      fs.writeFileSync(saved, template);
      return template;
    }
  } catch (error) {
    console.warn('TileJSON failed:', error.message);
  }
  // Upstream is down, but tiles from the last known version still work.
  if (!template && fs.existsSync(saved)) template = fs.readFileSync(saved, 'utf8').trim();
  return template;
}

// Returns the tile gzipped, from disk or downloaded. Null when it cannot be had.
async function tile(x, y) {
  const file = path.join(CACHE, 'tiles', `${ZOOM}_${x}_${y}.pbf.gz`);
  try {
    const stat = fs.statSync(file);
    if (Date.now() - stat.mtimeMs < TILE_MAX_AGE_DAYS * 86400 * 1000) return fs.readFileSync(file);
  } catch {}
  const key = `${x}/${y}`;
  if (!inFlight.has(key)) {
    inFlight.set(key, download(x, y, file).finally(() => inFlight.delete(key)));
  }
  return inFlight.get(key);
}

async function download(x, y, file) {
  const url = (await tileTemplate())?.replace('{z}', ZOOM).replace('{x}', x).replace('{y}', y);
  if (!url) return staleOrNull(file);
  try {
    const reply = await fetch(url, { headers: { 'User-Agent': USER_AGENT }, signal: AbortSignal.timeout(15000) });
    if (reply.status === 204 || reply.status === 404) {
      // Empty land or sea.
      const empty = zlib.gzipSync(Buffer.alloc(0));
      fs.writeFileSync(file, empty);
      return empty;
    }
    if (!reply.ok) throw new Error(`HTTP ${reply.status}`);
    const body = zlib.gzipSync(Buffer.from(await reply.arrayBuffer()), { level: 9 });
    const temporary = `${file}.${process.pid}.tmp`;
    fs.writeFileSync(temporary, body);
    fs.renameSync(temporary, file);
    return body;
  } catch (error) {
    console.warn(`Tile ${x},${y} failed:`, error.message);
    return staleOrNull(file);
  }
}

function staleOrNull(file) {
  try { return fs.readFileSync(file); } catch { return null; }
}

let lastGeocode = 0;
const geocodeQueue = [];

async function geocode(query) {
  const key = query.toLowerCase().replace(/\s+/g, ' ').trim();
  const file = path.join(CACHE, 'geocode', `${require('node:crypto').createHash('sha1').update(key).digest('hex')}.json`);
  try { return JSON.parse(fs.readFileSync(file, 'utf8')); } catch {}
  const found = (await nominatim(key)) || (await photon(key));
  if (found) fs.writeFileSync(file, JSON.stringify(found));
  return found;
}

async function nominatim(query) {
  // Wait for our turn, so requests stay a second apart.
  await new Promise((resolve) => {
    geocodeQueue.push(resolve);
    if (geocodeQueue.length === 1) nextGeocode();
  });
  try {
    const url = 'https://nominatim.openstreetmap.org/search?format=jsonv2&limit=1&q=' + encodeURIComponent(query);
    const reply = await fetch(url, { headers: { 'User-Agent': USER_AGENT }, signal: AbortSignal.timeout(10000) });
    const json = await reply.json();
    if (Array.isArray(json) && json.length) {
      return { lat: Number(json[0].lat), lon: Number(json[0].lon), name: json[0].display_name || query };
    }
  } catch (error) {
    console.warn('Nominatim failed:', error.message);
  }
  return null;
}

function nextGeocode() {
  const wait = Math.max(0, lastGeocode + GEOCODE_GAP_MS - Date.now());
  setTimeout(() => {
    lastGeocode = Date.now();
    geocodeQueue.shift()();
    if (geocodeQueue.length) nextGeocode();
  }, wait);
}

async function photon(query) {
  try {
    const url = 'https://photon.komoot.io/api/?limit=1&q=' + encodeURIComponent(query);
    const reply = await fetch(url, { headers: { 'User-Agent': USER_AGENT }, signal: AbortSignal.timeout(10000) });
    const json = await reply.json();
    const feature = json.features?.[0];
    if (feature) {
      const [lon, lat] = feature.geometry.coordinates;
      const p = feature.properties || {};
      const name = ['name', 'housenumber', 'street', 'city', 'state', 'country'].filter((k) => p[k]).map((k) => p[k]).join(', ');
      return { lat, lon, name: name || query };
    }
  } catch (error) {
    console.warn('Photon failed:', error.message);
  }
  return null;
}

function send(response, status, body, headers = {}) {
  response.writeHead(status, { 'Access-Control-Allow-Origin': '*', ...headers });
  response.end(body);
}

function sendJson(response, status, value) {
  send(response, status, JSON.stringify(value), { 'Content-Type': 'application/json', 'Cache-Control': 'no-cache' });
}

const server = http.createServer(async (request, response) => {
  try {
    const url = new URL(request.url, 'http://localhost');
    if (request.method !== 'GET' && request.method !== 'HEAD') return sendJson(response, 405, { error: 'GET only' });
    if (url.pathname === '/api/health') return sendJson(response, 200, { ok: true });

    const match = url.pathname.match(/^\/api\/tiles\/(\d+)\/(\d+)\/(\d+)\.pbf$/);
    if (match) {
      const [z, x, y] = match.slice(1).map(Number);
      const size = 1 << ZOOM;
      if (z !== ZOOM || x >= size || y >= size) return sendJson(response, 404, { error: `only zoom ${ZOOM} tiles` });
      const body = await tile(x, y);
      if (!body) return sendJson(response, 502, { error: 'map data unavailable' });
      const gzip = /\bgzip\b/.test(request.headers['accept-encoding'] || '');
      return send(response, 200, gzip ? body : zlib.gunzipSync(body), {
        'Content-Type': 'application/x-protobuf',
        ...(gzip ? { 'Content-Encoding': 'gzip' } : {}),
        'Cache-Control': 'public, max-age=86400',
        Vary: 'Accept-Encoding',
      });
    }

    if (url.pathname === '/api/geocode') {
      const query = (url.searchParams.get('q') || '').slice(0, 200);
      if (!query.trim()) return sendJson(response, 400, { error: 'q is empty' });
      const found = await geocode(query);
      return found ? sendJson(response, 200, found) : sendJson(response, 404, { error: 'not found' });
    }

    sendJson(response, 404, { error: 'not found' });
  } catch (error) {
    console.error(error);
    sendJson(response, 500, { error: 'server error' });
  }
});

server.listen(PORT, HOST, () => console.log(`Dead Frontier backend on http://${HOST}:${PORT}`));
