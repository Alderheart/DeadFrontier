// The admin site: a page in admin/ and the requests it makes.
//
//   GET /api/stats  -> { lists: [{ id, stats, things }], history } (tuning.js)
//   PUT /api/stats  <- { id: { stat: value } }, answered like GET
//   GET /api/variations          -> { variations } (variations.js)
//   PUT /api/variations/{id}     <- { thing, name, options, colors, size }, answered like GET
//   DELETE /api/variations/{id}  answered like GET
//   GET /api/keys     -> { devices } (keys.js)
//   POST /api/keys    -> { devices, link }, which lets the device that opens it change buildings
//   DELETE /api/keys  takes that back from every device, answered like GET
//   GET /api/designed -> { buildings: [{ c, name, ring, details }] }, changed by hand (buildings.js)
//   GET /api/tiles/{z}/{x}/{y}.pbf  the game's own map tiles, and those of zooms below its 14
//   GET /library/{file}          the game's models (frontend/tools/export_library.gd)
//   GET /icons/{weapon or gear id}.png
//   GET /zombies/{type id}.png   frames of it walking (frontend/tools/draw_zombies.gd)
//
// It does not ask who you are. It listens on a port of its own that nothing but
// the Cloudflare tunnel can reach, and Cloudflare lets only Mark through. So never
// serve any of this from server.js's public port, or set HOST to a public address.

'use strict';
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const zlib = require('node:zlib');
const { LIBRARY_FOLDERS } = require('./variations');

const FILES = {
  '/': ['index.html', 'text/html; charset=utf-8'],
  '/admin.css': ['admin.css', 'text/css; charset=utf-8'],
  '/departure-mono.woff2': ['departure-mono.woff2', 'font/woff2'],
  '/admin.js': ['admin.js', 'text/javascript; charset=utf-8'],
  '/buildings.js': ['buildings.js', 'text/javascript; charset=utf-8'],
  '/map.js': ['map.js', 'text/javascript; charset=utf-8'],
  '/map_tile.js': ['map_tile.js', 'text/javascript; charset=utf-8'],
  '/models.js': ['models.js', 'text/javascript; charset=utf-8'],
  '/model_viewer.js': ['model_viewer.js', 'text/javascript; charset=utf-8'],
};
// A published build has its own copies (deploy/pack.sh). A checkout has the game's.
const ICON_FOLDERS = ['admin/icons', '../frontend/guns', '../frontend/items', '../frontend/gear'].map((folder) => path.join(__dirname, folder));
const ZOMBIE_FOLDERS = [path.join(__dirname, 'admin/zombies')];
// Cloudflare tells browsers to keep scripts, styles and pictures for four hours,
// whatever we say. So the page, which it leaves alone, asks for them by an address
// that changes with them: VERSION in index.html stands for this.
const VERSION = versionOf(path.join(__dirname, 'admin'), ...ICON_FOLDERS, ...LIBRARY_FOLDERS);
// Where the game is, for links into it.
const GAME_URL = process.env.GAME_URL || 'https://zombies.foxxed.dev';
// The most detailed map tiles there are.
const MAX_ZOOM = 14;
const LIBRARY_TYPES = { json: 'application/json', bin: 'application/octet-stream', png: 'image/png' };
const HEADERS = {
  'Cache-Control': 'no-cache',
  'Content-Security-Policy': "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self'; font-src 'self'; connect-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
  'X-Content-Type-Options': 'nosniff',
};

function versionOf(...folders) {
  const hash = crypto.createHash('sha256');
  for (const folder of folders.filter((one) => fs.existsSync(one))) {
    for (const file of fs.readdirSync(folder, { recursive: true }).sort()) {
      if (/\.(js|css|png|json|bin)$/.test(file)) hash.update(fs.readFileSync(path.join(folder, file)));
    }
  }
  return hash.digest('hex').slice(0, 12);
}

function send(response, status, body, type, more = {}) {
  response.writeHead(status, { ...HEADERS, 'Content-Type': type, ...more });
  response.end(body);
}

function sendJson(response, status, value) {
  send(response, status, JSON.stringify(value), 'application/json');
}

function find(folders, name) {
  const file = folders.map((folder) => path.join(folder, name)).find((at) => fs.existsSync(at));
  return file ? fs.readFileSync(file) : null;
}

// `tile` and `readJson` are server.js's.
function createAdmin({ tuning, variations, keys, buildings, tile, readJson }) {
  return http.createServer(async (request, response) => {
    try {
      const { pathname } = new URL(request.url, 'http://localhost');
      if (pathname === '/api/stats' && request.method === 'PUT') {
        // Another website cannot make a browser send a PUT here without asking
        // first, and that question is never answered with a yes.
        const sent = await readJson(request);
        try {
          tuning.change(sent);
        } catch (error) {
          return sendJson(response, 400, { error: error.message });
        }
        return sendJson(response, 200, tuning.overview());
      }
      const [, variation] = pathname.match(/^\/api\/variations\/([^/]+)$/) || [];
      if (variation && request.method === 'PUT') {
        const sent = await readJson(request);
        try {
          variations.save(variation, sent);
        } catch (error) {
          return sendJson(response, 400, { error: error.message });
        }
        return sendJson(response, 200, { variations: variations.all() });
      }
      if (variation && request.method === 'DELETE') {
        // One that is gone already is as good as deleted.
        variations.remove(variation);
        return sendJson(response, 200, { variations: variations.all() });
      }
      if (pathname === '/api/keys') {
        // Another website could make a browser send a POST here without asking first,
        // but not one that says it holds JSON.
        const isOurs = request.headers['content-type'] === 'application/json';
        // After the #, so that the key is never sent to a server or kept in its logs.
        if (request.method === 'POST' && isOurs) {
          const link = `${GAME_URL}/#admin=${keys.make()}`;
          return sendJson(response, 200, { devices: keys.count(), link });
        }
        if (request.method === 'DELETE') keys.forgetAll();
        if (request.method !== 'POST') return sendJson(response, 200, { devices: keys.count() });
      }
      if (request.method !== 'GET' && request.method !== 'HEAD') return sendJson(response, 405, { error: 'not allowed' });
      if (pathname === '/api/stats') return sendJson(response, 200, tuning.overview());
      if (pathname === '/api/variations') return sendJson(response, 200, { variations: variations.all() });
      if (pathname === '/api/designed') return sendJson(response, 200, { buildings: buildings.all() });
      const spot = pathname.match(/^\/api\/tiles\/(\d{1,2})\/(\d{1,5})\/(\d{1,5})\.pbf$/);
      if (spot) {
        const [z, x, y] = spot.slice(1).map(Number);
        if (z > MAX_ZOOM || x >= 1 << z || y >= 1 << z) return sendJson(response, 404, { error: 'no such tile' });
        const body = await tile(x, y, z);
        if (!body) return sendJson(response, 502, { error: 'map data unavailable' });
        const zipped = /\bgzip\b/.test(request.headers['accept-encoding'] || '');
        return send(response, 200, zipped ? body : zlib.gunzipSync(body), 'application/x-protobuf', {
          'Cache-Control': 'private, max-age=86400',
          Vary: 'Accept-Encoding',
          ...(zipped ? { 'Content-Encoding': 'gzip' } : {}),
        });
      }
      if (Object.hasOwn(FILES, pathname)) {
        const [file, type] = FILES[pathname];
        const body = fs.readFileSync(path.join(__dirname, 'admin', file));
        return send(response, 200, pathname === '/' ? body.toString().replaceAll('VERSION', VERSION) : body, type);
      }
      const wanted = pathname.match(/^\/(icons|zombies)\/([a-z0-9_]+\.png)$/);
      const found = wanted && find(wanted[1] === 'icons' ? ICON_FOLDERS : ZOMBIE_FOLDERS, wanted[2]);
      if (found) return send(response, 200, found, 'image/png');
      const [, name, kind] = pathname.match(/^\/library\/([a-z0-9_]+\.(json|bin|png))$/) || [];
      const model = name && find(LIBRARY_FOLDERS, name);
      if (model) {
        // Meshes shrink to a fifth, and pictures not at all.
        const zipped = kind !== 'png' && /\bgzip\b/.test(request.headers['accept-encoding'] || '');
        return send(response, 200, zipped ? zlib.gzipSync(model) : model, LIBRARY_TYPES[kind], zipped ? { 'Content-Encoding': 'gzip' } : {});
      }
      return sendJson(response, 404, { error: 'not found' });
    } catch (error) {
      console.error(error);
      return sendJson(response, 500, { error: 'server error' });
    }
  });
}

module.exports = { createAdmin };
