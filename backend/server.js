// Dead Frontier backend. It serves map data and the stats of weapons and zombies, and keeps
// how each player is doing. The admin site is on a port of its own (admin.js):
//
//   GET /api/health                  -> { ok: true }
//   GET /api/guns                    -> { guns: [{ id, name, type, damage, ... }] } (guns.js, tuning.js)
//   GET /api/melee                   -> { melee: [{ id, name, type, damage, ... }] } (melee.js, tuning.js)
//   GET /api/gear                    -> { gear: [{ id, name, type, protection }] } (gear.js, tuning.js)
//   GET /api/zombies                 -> { zombies: [{ id, name, health, speed, ... }] } (zombies.js, tuning.js)
//   GET /api/variations              -> { variations: [{ id, thing, name, options, colors, size }] } (variations.js)
//   GET /api/players/{id}            -> { vitals: { health: { head: { max, hit_chance }, ... }, energy: { max }, ... }, saved: { health: { head, ... }, energy, thirst, hunger } or null }
//   PUT /api/players/{id}            <- { health: { head, torso, arms, legs }, energy, thirst, hunger } (vitals.js)
//   POST /api/games                  <- { lat, lon, after?, ended? } -> { id, seed, lat, lon, ground, age, same_map } (games.js)
//   GET /api/games/{id}              -> { id, seed, lat, lon, ground, age }, to join it
//   GET /api/games/{id}/newest       -> the same, of the game its players went on to
//   GET /api/games/{id}/tiles/14/{x}/{y}.json -> { tile, entrances, overture, canopy, elevation, medical, building_shapes, building_details }
//       the hash of each part of a tile, the same for everyone in the game
//       building_details is the newest, even in a game under way (buildings.js)
//   WebSocket /api/games/{id}/play   -> the game's own server (rooms.js)
//   PUT /api/buildings               <- { at: [lon, lat], change: { type, material } } -> { building } (buildings.js)
//       what Mark knows better than the map, from the game's admin menu. Needs a key (keys.js)
//   GET /api/map/{hash}              -> such a part, as the routes below give it
//
// The game gets its map through those. The rest are where the parts come from, and
// still serve pages that were open before there were games:
//
//   GET /api/tiles/14/{x}/{y}.pbf    -> an OpenStreetMap vector tile (buildings, roads)
//   GET /api/geocode?q=...           -> { lat, lon, name } for an address
//   GET /api/entrances/14/{x}/{y}.json -> { available, points: [[lat, lon, kind]] }
//     (marked doors, plus single trees with kind "tree")
//       doors marked in OpenStreetMap inside a tile, from Overpass
//   GET /api/overture/14/{x}/{y}.json -> { available, buildings, fences, places, street, facades }
//     building types, heights and floors, fences, businesses and street objects
//     (traffic lights, stop signs, crossings...) from Overture
//   GET /api/medical/14/{x}/{y}.json -> { available, places: [{ c: [lon, lat], kind, type, n }] }
//     buildings that are hospitals or clinics (medical.js)
//   GET /api/medical?state=IL&city=...&kind=hospital -> { places: [{ name, kind, type, address, ... }] }
//   GET /api/elevation/14/{x}/{y}.json -> { available, grid, values }
//     how high the land is on a grid over the tile, from USGS 3DEP (elevation.js)
//   GET /api/canopy/14/{x}/{y}.json  -> { available, grid, values }
//     percent of the ground under trees on a grid over the tile, from Meta and WRI (canopy.js)
//
// Everything fetched is kept in SQLite (store.js), so each tile is downloaded
// once for every player. Tiles come from OpenFreeMap; addresses go to
// Nominatim, with Photon as a backup; Overture comes via DuckDB (overture.js).
// Map data is (c) OpenStreetMap contributors, under the ODbL, and Overture
// Maps Foundation and contributors.
//
// No packages needed: Node 22 or newer.

'use strict';
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');
const { Store } = require('./store');
const { Overture } = require('./overture');
const { Canopy } = require('./canopy');
const { Elevation } = require('./elevation');
const { medicalTile, medicalPlaces } = require('./medical');
const { Tuning } = require('./tuning');
const { Variations } = require('./variations');
const { createAdmin } = require('./admin');
const { Games } = require('./games');
const { Buildings, Refused } = require('./buildings');
const { Keys } = require('./keys');
const { Rooms, refuse } = require('./rooms');
const { vitals, readValues } = require('./vitals');

const PORT = Number(process.env.PORT || 8070);
const ADMIN_PORT = Number(process.env.ADMIN_PORT || 8071);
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
// There are no accounts. The game makes up a long random id, and whoever knows it is that player.
const PLAYER_ID = /^[0-9a-f]{32}$/;
const PLAYER_MAX_AGE_DAYS = 90;
// A player's values take about a hundred bytes, and changes to everything on the admin site a few thousand.
const MAX_BODY_BYTES = 16 * 1024;

const store = new Store(path.join(CACHE, 'backend.sqlite'));
const moved = store.importFileCache(CACHE);
if (moved) console.log(`Moved ${moved} cached tiles into SQLite`);
const forgotten = store.forgetPlayers(Date.now() - PLAYER_MAX_AGE_DAYS * 86400 * 1000);
if (forgotten) console.log(`Forgot ${forgotten} players not seen for ${PLAYER_MAX_AGE_DAYS} days`);
const tuning = new Tuning(store);
const variations = new Variations(store);
const overture = new Overture(store, CACHE);
const canopy = new Canopy(store);
// tileBounds is a function declaration below, so it is ready here.
const elevation = new Elevation(store, tileBounds);
const buildings = new Buildings(store);
const keys = new Keys(store);
const games = new Games(store, {
  tile,
  extras: { entrances, overture: async (x, y) => overture.tile(x, y), canopy: (x, y) => canopy.tile(x, y), elevation: (x, y) => elevation.tile(x, y), medical: async (x, y) => medicalTile(x, y), building_shapes: async (x, y) => buildings.shapes(x, y) },
  live: { building_details: (x, y) => buildings.tile(x, y) },
  // Heights that came too late for a game are there for the next one at the place, which
  // would otherwise keep the level map for as long as its players go on.
}, { hasChanged: (game) => buildings.changedShapeSince(game) || store.elevationGainedIn(game.id) });
// The program that runs one game. Found by the path this was started with, which on the
// VPS goes through a link to the live build, so that new games run the newest one.
const GAME_SERVER = process.env.GAME_SERVER
  ? process.env.GAME_SERVER.split(' ')
  : [path.join(path.dirname(path.resolve(process.argv[1])), '../server/DeadFrontierServer.x86_64'), '--headless'];
const rooms = new Rooms(GAME_SERVER, {
  backend: `http://${HOST}:${PORT}`,
  // Set by systemd for the services it runs.
  scoped: Boolean(process.env.INVOCATION_ID),
});
function forgetGames() {
  const gone = games.forgetOld();
  if (gone) console.log(`Forgot ${gone} games nobody is in any more`);
}
forgetGames();
setInterval(forgetGames, 86400 * 1000).unref();

// Public Overpass servers, tried in turn. They are often busy or down.
const OVERPASS = [
  'https://overpass-api.de/api/interpreter',
  'https://overpass.kumi.systems/api/interpreter',
  'https://overpass.private.coffee/api/interpreter',
];
// After every server fails, wait this long before asking again, so players are not kept waiting.
const OVERPASS_RETRY_MS = 10 * 60 * 1000;
const OVERPASS_TIMEOUT_MS = 8000;
let overpassDownUntil = 0;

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

// Returns the tile gzipped, stored or downloaded. Null when it cannot be had. Only the
// admin site's map asks for other zooms.
async function tile(x, y, z = ZOOM) {
  const kept = store.tile(z, x, y);
  if (kept && Date.now() - kept.fetchedAt < TILE_MAX_AGE_DAYS * 86400 * 1000) return kept.data;
  const key = `${z}/${x}/${y}`;
  if (!inFlight.has(key)) {
    inFlight.set(key, download(z, x, y, kept).finally(() => inFlight.delete(key)));
  }
  return inFlight.get(key);
}

async function download(z, x, y, kept) {
  const url = (await tileTemplate())?.replace('{z}', z).replace('{x}', x).replace('{y}', y);
  if (!url) return kept?.data || null;
  try {
    const reply = await fetch(url, { headers: { 'User-Agent': USER_AGENT }, signal: AbortSignal.timeout(15000) });
    if (reply.status === 204 || reply.status === 404) {
      // Empty land or sea.
      const empty = zlib.gzipSync(Buffer.alloc(0));
      store.putTile(z, x, y, empty);
      return empty;
    }
    if (!reply.ok) throw new Error(`HTTP ${reply.status}`);
    const body = zlib.gzipSync(Buffer.from(await reply.arrayBuffer()), { level: 9 });
    store.putTile(z, x, y, body);
    return body;
  } catch (error) {
    console.warn(`Tile ${z}/${x}/${y} failed:`, error.message);
    // An old copy is better than none.
    return kept?.data || null;
  }
}

let lastGeocode = 0;
const geocodeQueue = [];

async function geocode(query) {
  const key = query.toLowerCase().replace(/\s+/g, ' ').trim();
  const kept = store.geocode(key);
  if (kept) return kept;
  const found = (await nominatim(key)) || (await photon(key));
  if (found) store.putGeocode(key, found);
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

function tileBounds(x, y) {
  const n = 1 << ZOOM;
  const lon = (i) => (i / n) * 360 - 180;
  const lat = (j) => (Math.atan(Math.sinh(Math.PI * (1 - (2 * j) / n))) * 180) / Math.PI;
  return { south: lat(y + 1), west: lon(x), north: lat(y), east: lon(x + 1) };
}

// Doors (entrance=*) and single trees (natural=tree) marked in OpenStreetMap inside a tile. Kept on disk once found.
async function entrances(x, y) {
  const kept = store.entrances(x, y);
  if (kept && Date.now() - kept.fetchedAt < TILE_MAX_AGE_DAYS * 86400 * 1000) return kept.result;
  if (Date.now() < overpassDownUntil) return kept?.result || { available: false, points: [] };
  const key = `entrances ${x}/${y}`;
  if (!inFlight.has(key)) {
    inFlight.set(key, fetchEntrances(x, y, kept).finally(() => inFlight.delete(key)));
  }
  return inFlight.get(key);
}

async function fetchEntrances(x, y, kept) {
  const b = tileBounds(x, y);
  const box = `(${b.south},${b.west},${b.north},${b.east})`;
  const query = `[out:json][timeout:15];(node["entrance"]${box};node["natural"="tree"]${box};);out;`;
  for (const server of OVERPASS) {
    try {
      const reply = await fetch(server, {
        method: 'POST',
        headers: { 'User-Agent': USER_AGENT, 'Content-Type': 'application/x-www-form-urlencoded' },
        body: 'data=' + encodeURIComponent(query),
        signal: AbortSignal.timeout(OVERPASS_TIMEOUT_MS),
      });
      if (!reply.ok) throw new Error(`HTTP ${reply.status}`);
      // A broken server answers 200 with an HTML error page.
      const json = JSON.parse(await reply.text());
      const points = (json.elements || [])
        .filter((e) => e.type === 'node')
        .map((e) => [e.lat, e.lon, e.tags?.natural === 'tree' && !e.tags?.entrance ? 'tree' : String(e.tags?.entrance || 'yes')]);
      const result = { available: true, points };
      store.putEntrances(x, y, result);
      return result;
    } catch (error) {
      console.warn(`Overpass ${server} failed for ${x},${y}:`, error.message);
    }
  }
  overpassDownUntil = Date.now() + OVERPASS_RETRY_MS;
  return kept?.result || { available: false, points: [] };
}

function send(response, status, body, headers = {}) {
  response.writeHead(status, { 'Access-Control-Allow-Origin': '*', ...headers });
  response.end(body);
}

function sendJson(response, status, value) {
  send(response, status, JSON.stringify(value), { 'Content-Type': 'application/json', 'Cache-Control': 'no-cache' });
}

// The same for long answers.
function sendZipped(request, response, value) {
  const body = zlib.gzipSync(JSON.stringify(value));
  const gzip = /\bgzip\b/.test(request.headers['accept-encoding'] || '');
  send(response, 200, gzip ? body : zlib.gunzipSync(body), {
    'Content-Type': 'application/json',
    ...(gzip ? { 'Content-Encoding': 'gzip' } : {}),
    'Cache-Control': 'no-cache',
    Vary: 'Accept-Encoding',
  });
}

// The JSON sent with a request. Null when it is too long or not JSON.
async function readJson(request) {
  const parts = [];
  let size = 0;
  for await (const part of request) {
    size += part.length;
    if (size > MAX_BODY_BYTES) return null;
    parts.push(part);
  }
  try {
    return JSON.parse(Buffer.concat(parts).toString('utf8'));
  } catch {
    return null;
  }
}

async function player(request, response, id) {
  if (!PLAYER_ID.test(id)) return sendJson(response, 404, { error: 'no such player' });
  if (request.method !== 'PUT') return sendJson(response, 200, { vitals, saved: readValues(store.player(id)) });
  const values = readValues(await readJson(request));
  if (!values) return sendJson(response, 400, { error: 'health of each part, energy, thirst and hunger must be numbers' });
  store.putPlayer(id, values);
  return sendJson(response, 200, { ok: true });
}

// Everything under /api/games. `rest` is what follows it in the address.
async function game(request, response, rest) {
  if (!rest) {
    if (request.method !== 'POST') return sendJson(response, 405, { error: 'POST only' });
    const sent = await readJson(request);
    const known = Number.isFinite(sent?.lat) && Number.isFinite(sent?.lon) && Math.abs(sent.lat) <= 85 && Math.abs(sent.lon) <= 180;
    const made = games.create(sent, known ? await elevation.at(sent.lat, sent.lon) : null);
    return made ? sendJson(response, 200, made) : sendJson(response, 400, { error: 'lat and lon must be a place on the map' });
  }
  if (request.method !== 'GET' && request.method !== 'HEAD') return sendJson(response, 405, { error: 'GET only' });
  const [, invited] = rest.match(/^\/([^/]+)\/newest$/) || [];
  if (invited) {
    const newest = games.newest(invited);
    return newest ? sendJson(response, 200, newest) : sendJson(response, 404, { error: 'no such game' });
  }
  const [, id, tileName] = rest.match(/^\/([^/]+)(?:\/tiles\/(.+))?$/) || [];
  const found = id && games.join(id);
  if (!found) return sendJson(response, 404, { error: 'no such game' });
  if (!tileName) return sendJson(response, 200, found);
  const [z, x, y] = (tileName.match(/^(\d+)\/(\d+)\/(\d+)\.json$/) || []).slice(1).map(Number);
  if (z !== ZOOM || x >= 1 << ZOOM || y >= 1 << ZOOM) return sendJson(response, 404, { error: `only zoom ${ZOOM} tiles` });
  const parts = await games.parts(id, x, y);
  return parts ? sendJson(response, 200, parts) : sendJson(response, 502, { error: 'map data unavailable' });
}

// Changes what is known about one building.
async function building(request, response) {
  const [, key] = (request.headers.authorization || '').match(/^Bearer (\S+)$/) || [];
  if (!keys.fits(key)) return sendJson(response, 403, { error: 'this device may not change buildings' });
  try {
    return sendJson(response, 200, { building: buildings.change(await readJson(request)) });
  } catch (error) {
    if (!(error instanceof Refused)) throw error;
    return sendJson(response, 400, { error: error.message });
  }
}

const server = http.createServer(async (request, response) => {
  try {
    const url = new URL(request.url, 'http://localhost');
    const who = url.pathname.match(/^\/api\/players\/([^/]+)$/);
    if (who && ['GET', 'HEAD', 'PUT'].includes(request.method)) return await player(request, response, who[1]);
    const shared = url.pathname.match(/^\/api\/games(\/.*)?$/);
    if (shared) return await game(request, response, shared[1]);
    if (url.pathname === '/api/buildings' && request.method === 'PUT') return await building(request, response);
    if (request.method !== 'GET' && request.method !== 'HEAD') return sendJson(response, 405, { error: 'GET only' });
    if (url.pathname === '/api/health') return sendJson(response, 200, { ok: true });
    if (url.pathname === '/api/guns') return sendJson(response, 200, { guns: tuning.all('guns') });
    if (url.pathname === '/api/melee') return sendJson(response, 200, { melee: tuning.all('melee') });
    if (url.pathname === '/api/gear') return sendJson(response, 200, { gear: tuning.all('gear') });
    if (url.pathname === '/api/zombies') return sendJson(response, 200, { zombies: tuning.all('zombies') });
    if (url.pathname === '/api/variations') return sendJson(response, 200, { variations: variations.all() });

    const hashed = url.pathname.match(/^\/api\/map\/([^/]+)$/);
    if (hashed) {
      const part = games.part(hashed[1]);
      if (!part) return sendJson(response, 404, { error: 'no such map data' });
      const gzip = /\bgzip\b/.test(request.headers['accept-encoding'] || '');
      return send(response, 200, gzip ? part : zlib.gunzipSync(part), {
        'Content-Type': 'application/octet-stream',
        ...(gzip ? { 'Content-Encoding': 'gzip' } : {}),
        'Cache-Control': 'public, max-age=31536000, immutable',
        Vary: 'Accept-Encoding',
      });
    }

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

    const doors = url.pathname.match(/^\/api\/entrances\/(\d+)\/(\d+)\/(\d+)\.json$/);
    if (doors) {
      const [z, x, y] = doors.slice(1).map(Number);
      const size = 1 << ZOOM;
      if (z !== ZOOM || x >= size || y >= size) return sendJson(response, 404, { error: `only zoom ${ZOOM} tiles` });
      return sendJson(response, 200, await entrances(x, y));
    }

    const heights = url.pathname.match(/^\/api\/elevation\/(\d+)\/(\d+)\/(\d+)\.json$/);
    if (heights) {
      const [z, x, y] = heights.slice(1).map(Number);
      const size = 1 << ZOOM;
      if (z !== ZOOM || x >= size || y >= size) return sendJson(response, 404, { error: `only zoom ${ZOOM} tiles` });
      return sendJson(response, 200, await elevation.tile(x, y));
    }

    const trees = url.pathname.match(/^\/api\/canopy\/(\d+)\/(\d+)\/(\d+)\.json$/);
    if (trees) {
      const [z, x, y] = trees.slice(1).map(Number);
      const size = 1 << ZOOM;
      if (z !== ZOOM || x >= size || y >= size) return sendJson(response, 404, { error: `only zoom ${ZOOM} tiles` });
      return sendJson(response, 200, await canopy.tile(x, y));
    }

    const extra = url.pathname.match(/^\/api\/overture\/(\d+)\/(\d+)\/(\d+)\.json$/);
    if (extra) {
      const [z, x, y] = extra.slice(1).map(Number);
      const size = 1 << ZOOM;
      if (z !== ZOOM || x >= size || y >= size) return sendJson(response, 404, { error: `only zoom ${ZOOM} tiles` });
      return sendZipped(request, response, overture.tile(x, y));
    }

    const medical = url.pathname.match(/^\/api\/medical\/(\d+)\/(\d+)\/(\d+)\.json$/);
    if (medical) {
      const [z, x, y] = medical.slice(1).map(Number);
      const size = 1 << ZOOM;
      if (z !== ZOOM || x >= size || y >= size) return sendJson(response, 404, { error: `only zoom ${ZOOM} tiles` });
      return sendJson(response, 200, medicalTile(x, y));
    }
    if (url.pathname === '/api/medical') {
      const { state, city, kind } = Object.fromEntries(url.searchParams);
      return sendZipped(request, response, { places: medicalPlaces({ state, city, kind }) });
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

server.on('upgrade', (request, socket, head) => {
  const [, id] = request.url.match(/^\/api\/games\/([^/?]+)\/play$/) || [];
  if (!id || !games.join(id)) return refuse(socket, 404, 'Not Found');
  rooms.connect(id, request, socket, head);
});

server.listen(PORT, HOST, () => {
  console.log(`Dead Frontier backend on http://${HOST}:${PORT}`);
  overture.addMissing();
});

const admin = createAdmin({ tuning, variations, keys, buildings, tile, readJson });
// The game must keep running without the admin site, such as when its port is taken.
admin.on('error', (error) => console.error('The admin site is not running:', error.message));
admin.listen(ADMIN_PORT, HOST, () => console.log(`Admin site on http://${HOST}:${ADMIN_PORT}`));
