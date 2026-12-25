// Run with: node --test 'backend/tests/*.test.js'
'use strict';
const { test } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { Elevation, GRID, read, pack, unpack, heightIn } = require('../elevation');
const { Store } = require('../store');
const { Games } = require('../games');

const QUIET = { warn() {} };
const COUNT = GRID * GRID;

function tileBounds(x, y) {
  const n = 1 << 14;
  const lon = (i) => (i / n) * 360 - 180;
  const lat = (j) => (Math.atan(Math.sinh(Math.PI * (1 - (2 * j) / n))) * 180) / Math.PI;
  return { south: lat(y + 1), west: lon(x), north: lat(y), east: lon(x + 1) };
}

// What 3DEP answers: every height as a 32-bit float, then one bit for each that says
// whether it is known. `heightAt` gives null where it is not.
function answer(heightAt) {
  const bytes = Buffer.alloc(COUNT * 4 + Math.ceil(COUNT / 8));
  for (let i = 0; i < COUNT; i++) {
    const height = heightAt(i % GRID, Math.floor(i / GRID));
    bytes.writeFloatLE(height === null ? -3.4e38 : height, i * 4);
    if (height !== null) bytes[COUNT * 4 + (i >> 3)] |= 0x80 >> (i & 7);
  }
  return bytes;
}

function setUp(reply) {
  const kept = new Map();
  const asked = [];
  const store = { elevation: (x, y) => kept.get(`${x}/${y}`) || null, putElevation: (x, y, result) => kept.set(`${x}/${y}`, result) };
  const fetcher = async (url) => {
    asked.push(new URL(url));
    return reply();
  };
  return { elevation: new Elevation(store, tileBounds, { log: QUIET, fetcher }), kept, asked };
}

const ok = (bytes) => ({ ok: true, arrayBuffer: async () => bytes });

test('a tile is a lattice of heights whose outer rows lie on its edges', async () => {
  const { elevation, kept, asked } = setUp(() => ok(answer((x, y) => 500 + x * 0.5 - y * 0.25)));
  const tile = await elevation.tile(4441, 6425);
  assert.equal(tile.available, true);
  assert.equal(tile.grid, GRID);
  const heights = unpack(tile);
  assert.equal(heights.length, COUNT);
  assert.ok(Math.abs(heights[0] - 500) < 0.006);
  assert.ok(Math.abs(heights[GRID * 3 + 10] - (505 - 0.75)) < 0.006);
  // One pixel for each point, and half a step more on every side than the tile itself.
  const sent = asked[0].searchParams;
  assert.equal(sent.get('size'), `${GRID},${GRID}`);
  const [west, south, east, north] = sent.get('bbox').split(',').map(Number);
  const side = (2 * Math.PI * 6378137) / (1 << 14);
  assert.ok(Math.abs(east - west - side * (1 + 1 / (GRID - 1))) < 0.001);
  assert.ok(Math.abs(north - south - (east - west)) < 0.001);
  // It is kept, and not asked for again.
  assert.deepEqual(kept.get('4441/6425'), tile);
  assert.deepEqual(await elevation.tile(4441, 6425), tile);
  assert.equal(asked.length, 1);
});

test('heights the service does not know count as the lowest it does', async () => {
  const { elevation } = setUp(() => ok(answer((x, y) => (x < 10 ? null : 3 + y * 0.01))));
  const heights = unpack(await elevation.tile(4441, 6425));
  assert.equal(heights[0], 3);
  assert.equal(heights[GRID * 50 + 5], 3);
  assert.ok(Math.abs(heights[GRID * 50 + 20] - 3.5) < 0.006);
  // A height that cannot be right is unknown too, whatever its bit says.
  const odd = read(answer((x) => (x === 7 ? 9000 : 12)));
  assert.ok(Number.isNaN(odd[7]) && odd[8] === 12);
  assert.deepEqual(pack(new Array(COUNT).fill(NaN)), { available: false });
});

test('a place outside the United States is not asked for', async () => {
  const { elevation, kept, asked } = setUp(() => ok(answer(() => 1)));
  // Paris.
  assert.deepEqual(await elevation.tile(8297, 5635), { available: false });
  assert.equal(asked.length, 0);
  assert.deepEqual(kept.get('8297/5635'), { available: false });
});

test('a failure is not kept, and the service is left alone for a while', async () => {
  let down = true;
  const { elevation, kept, asked } = setUp(() => (down ? { ok: false, status: 503 } : ok(answer(() => 7))));
  assert.deepEqual(await elevation.tile(4441, 6425), { available: false });
  assert.equal(kept.size, 0);
  down = false;
  assert.deepEqual(await elevation.tile(4441, 6425), { available: false });
  assert.equal(asked.length, 1);
  elevation.downUntil = 0;
  assert.equal((await elevation.tile(4441, 6425)).available, true);
});

test('the height at a place is read between the points around it', async () => {
  const { elevation } = setUp(() => ok(answer((x, y) => 100 + x + y * 2)));
  const tile = await elevation.tile(4441, 6425);
  assert.ok(Math.abs(heightIn(tile, 0.5, 0.25) - (100 + 64 + 64)) < 0.01);
  assert.ok(Math.abs(heightIn(tile, 1, 1) - (100 + 128 + 256)) < 0.01);
  // The church in Erwin is in this tile.
  const b = tileBounds(4441, 6425);
  const lat = 36.1447;
  const lon = -82.4168;
  const across = (lon - b.west) / (b.east - b.west);
  const height = await elevation.at(lat, lon);
  assert.ok(height > 100 + across * 128 && height < 100 + across * 128 + 256);
  // Somewhere the service has nothing for.
  assert.equal(await elevation.at(48.85, 2.35), null);
});

test('a game remembers how high its starting place is', (t) => {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'elevation-'));
  const store = new Store(path.join(folder, 'test.sqlite'));
  t.after(() => {
    store.db.close();
    fs.rmSync(folder, { recursive: true });
  });
  const games = new Games(store, { tile: async () => null, extras: {} }, { extraWait: 50 });
  const made = games.create({ lat: 36.1447, lon: -82.4168 }, 509.25);
  assert.equal(made.ground, 509.25);
  assert.equal(games.join(made.id).ground, 509.25);
  // Without heights, as outside the United States, the game is on level land.
  const flat = games.create({ lat: 48.85, lon: 2.35 }, null);
  assert.equal(flat.ground, null);
  assert.equal(games.join(flat.id).ground, null);
  const tile = pack(new Array(COUNT).fill(42));
  store.putElevation(1, 2, tile);
  assert.deepEqual(store.elevation(1, 2), tile);
  assert.equal(store.elevation(1, 3), null);
});

test('heights that came too late for a game are there for the next one at the place', async (t) => {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'elevation-'));
  const store = new Store(path.join(folder, 'test.sqlite'));
  t.after(() => {
    store.db.close();
    fs.rmSync(folder, { recursive: true });
  });
  const games = new Games(store, {
    tile: async () => zlib.gzipSync(Buffer.from('a tile')),
    extras: { elevation: async (x, y) => store.elevation(x, y) || { available: false } },
  }, { extraWait: 50, hasChanged: (game) => store.elevationGainedIn(game.id) });
  const place = { lat: 36.1447, lon: -82.4168 };
  const first = games.create(place, null);
  assert.equal((await games.parts(first.id, 4441, 6425)).elevation, null);
  // Nothing has come since, so the next game keeps the map, and the phone what it read.
  const second = games.create({ ...place, after: first.id }, null);
  assert.equal(second.same_map, true);
  // Somewhere the service has nothing for stays as it is too.
  store.putElevation(4441, 6425, { available: false });
  assert.equal(games.create({ ...place, after: second.id }, null).same_map, true);
  store.putElevation(4441, 6425, pack(new Array(COUNT).fill(510)));
  const third = games.create({ ...place, after: second.id }, 510);
  assert.equal(third.same_map, false);
  assert.notEqual((await games.parts(third.id, 4441, 6425)).elevation, null);
  // With its heights in, the map is kept again.
  assert.equal(games.create({ ...place, after: third.id }, 510).same_map, true);
});
