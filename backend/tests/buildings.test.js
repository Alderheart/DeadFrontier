// Run with: node --test 'backend/tests/*.test.js'
'use strict';
const { test } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { Store } = require('../store');
const { Buildings, FIELDS } = require('../buildings');
const { Games } = require('../games');
const { Keys } = require('../keys');
const { tileOf } = require('../overture');

const AT = [-80.1365, 40.7945];
const TILE = tileOf(...AT);
const HERE = { lat: AT[1], lon: AT[0] };

function setUp(t, places = []) {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'buildings-'));
  const store = new Store(path.join(folder, 'test.sqlite'));
  t.after(() => {
    store.db.close();
    fs.rmSync(folder, { recursive: true });
  });
  const buildings = new Buildings(store, places);
  const games = new Games(store, {
    tile: async () => zlib.gzipSync('roads'),
    extras: { building_shapes: async (x, y) => buildings.shapes(x, y) },
    live: { building_details: (x, y) => buildings.tile(x, y) },
  }, { hasChanged: (game) => buildings.changedShapeSince(game) });
  const read = (hash) => hash && JSON.parse(zlib.gunzipSync(games.part(hash))).buildings;
  return { store, buildings, games, read };
}

test('details of a building are kept, changed and taken back', (t) => {
  const { store, buildings } = setUp(t);
  assert.deepEqual(buildings.tile(...TILE), { available: false, buildings: [] });
  assert.deepEqual(buildings.change({ at: AT, change: { material: 'brick' } }), { c: AT, material: 'brick' });
  // Another phone names the same building a little differently.
  const near = [AT[0] + 1e-5, AT[1] - 1e-5];
  assert.deepEqual(buildings.change({ at: near, change: { type: 'school' } }), { c: AT, material: 'brick', type: 'school' });
  buildings.change({ at: [AT[0] + 1e-4, AT[1]], change: { material: 'siding' } });
  assert.equal(buildings.tile(...TILE).buildings.length, 2, 'the house next door is another building');
  assert.deepEqual(buildings.shapes(...TILE), { available: true, buildings: [{ c: AT, type: 'school' }] });
  assert.deepEqual(buildings.change({ at: AT, change: { type: null, material: null } }), { c: AT });
  assert.equal(buildings.tile(...TILE).buildings.length, 1);
  const kept = store.db.prepare('SELECT field, before, after FROM building_changes ORDER BY id').all();
  assert.equal(kept.length, 5, 'every change is kept, to be able to undo it');
});

test('the admin map gets every building changed by hand, once', (t) => {
  const ring = [[AT[0] - 1e-4, AT[1] - 1e-4], [AT[0] + 1e-4, AT[1] - 1e-4], [AT[0] + 1e-4, AT[1] + 1e-4], [AT[0] - 1e-4, AT[1] + 1e-4]];
  const far = [-82.419097, 36.143629];
  const { store, buildings } = setUp(t, [{ name: 'The shop', at: AT, details: { type: 'shop', outline: ring } }]);
  assert.deepEqual(buildings.all(), [{ c: AT, name: 'The shop', ring, details: { type: 'shop', outline: ring, by_hand: true } }]);
  buildings.change({ at: AT, change: { material: 'brick' } });
  buildings.change({ at: far, change: { type: 'church' } });
  const traced = [[far[0] - 1e-4, far[1] - 1e-4], [far[0] + 1e-4, far[1] - 1e-4], [far[0], far[1] + 1e-4]];
  const [x, y] = tileOf(...far);
  store.db.prepare('INSERT INTO overture_rows VALUES (?, ?, ?, ?)').run(x, y, 'b', JSON.stringify({ c: far, g: { type: 'Polygon', coordinates: [traced] } }));
  const [shop, church, ...rest] = buildings.all();
  assert.deepEqual(shop.details, { type: 'shop', outline: ring, by_hand: true, material: 'brick' });
  assert.deepEqual(church, { c: far, name: undefined, ring: traced, details: { type: 'church' } });
  assert.equal(rest.length, 0);
  buildings.change({ at: far, change: { type: null } });
  buildings.change({ at: [AT[0] + 2e-4, AT[1]], change: { type: 'shed' } });
  assert.deepEqual(buildings.all().map((one) => one.name), ['The shop', undefined], 'places with a name come first');
  buildings.change({ at: [AT[0] + 2e-4, AT[1]], change: { type: null } });
  assert.equal(buildings.all().length, 1, 'one taken back is as the map has it again');
});

test('what a building cannot be is refused', (t) => {
  const { buildings } = setUp(t);
  const wrong = [null, {}, { at: AT }, { at: AT, change: {} }, { at: AT, change: { type: 'castle' } }, { at: AT, change: { smell: 'red' } },
    { at: AT, change: { constructor: null } }, { at: AT, change: [] }, { at: [1], change: { type: 'shop' } }, { at: ['1', 2], change: { type: 'shop' } }, { at: [0, 89], change: { type: 'shop' } }];
  for (const sent of wrong) assert.throws(() => buildings.change(sent), Error, JSON.stringify(sent));
  assert.equal(buildings.tile(...TILE).available, false);
});

test('a game keeps its walls, and gets the newest looks', async (t) => {
  const { buildings, games, read } = setUp(t);
  const first = games.create(HERE);
  const before = await games.parts(first.id, ...TILE);
  assert.equal(before.building_shapes, null);
  assert.equal(before.building_details, null);
  buildings.change({ at: AT, change: { material: 'brick' } });
  const looks = await games.parts(first.id, ...TILE);
  assert.deepEqual(read(looks.building_details), [{ c: AT, material: 'brick' }]);
  assert.equal(looks.building_shapes, null);
  assert.equal(games.create({ ...HERE, after: first.id }).same_map, true, 'looks alone need no new map');
  buildings.change({ at: AT, change: { type: 'shop' } });
  const later = await games.parts(first.id, ...TILE);
  assert.equal(later.building_shapes, null, 'the walls of a game under way stay');
  assert.deepEqual(read(later.building_details), [{ c: AT, material: 'brick', type: 'shop' }]);
  const next = games.create({ ...HERE, after: first.id });
  assert.equal(next.same_map, false);
  assert.deepEqual(read((await games.parts(next.id, ...TILE)).building_shapes), [{ c: AT, type: 'shop' }]);
});

test('only keys made on the admin site fit, until they are taken back', (t) => {
  const { store } = setUp(t);
  const keys = new Keys(store);
  const key = keys.make();
  assert.ok(keys.fits(key));
  for (const wrong of [undefined, '', 'x', '0'.repeat(32), key.toUpperCase() + 'x', { key }]) assert.ok(!keys.fits(wrong));
  assert.equal(store.db.prepare('SELECT count(*) AS n FROM admin_keys WHERE hash = ?').get(key).n, 0, 'the key itself is not stored');
  assert.equal(keys.count(), 1);
  keys.forgetAll();
  assert.ok(!keys.fits(key));
});

test('a tile with thousands of changed buildings is still quick to serve', (t) => {
  const { store, buildings } = setUp(t);
  store.together(() => {
    for (let i = 0; i < 3000; i++) store.putBuildingDetails(...TILE, [AT[0] + i * 1e-5, AT[1]], { type: 'house', material: 'brick' }, []);
    for (let i = 0; i < 20000; i++) store.putBuildingDetails(i, 7, AT, { material: 'brick' }, []);
  });
  const started = performance.now();
  for (let i = 0; i < 10; i++) assert.equal(buildings.tile(...TILE).buildings.length, 3000);
  const each = (performance.now() - started) / 10;
  t.diagnostic(`${each.toFixed(1)} ms for 3,000 buildings`);
  assert.ok(each < 100);
});

test('a door is a point near its building', (t) => {
  const { buildings } = setUp(t);
  const door = [AT[0] + 1e-4, AT[1] + 1.23456789e-4];
  const kept = [-80.1364, 40.7946235];
  assert.deepEqual(buildings.change({ at: AT, change: { door, walkway: 'wide' } }), { c: AT, door: kept, walkway: 'wide' });
  assert.deepEqual(buildings.shapes(...TILE).buildings, [{ c: AT, door: kept, walkway: 'wide' }]);
  for (const wrong of ['north', [1], [AT[0] + 1, AT[1]], ['1', 2]]) assert.throws(() => buildings.change({ at: AT, change: { door: wrong } }), Error);
  assert.throws(() => buildings.change({ at: AT, change: { paths: [[AT, AT]] } }), Error, 'paths come only with the code');
  assert.deepEqual(buildings.change({ at: AT, change: { door: null, walkway: null } }), { c: AT });
});

test('places made by hand come with the code, and what is picked counts instead', (t) => {
  const paths = [[AT, [AT[0], AT[1] + 1e-4]]];
  const { buildings } = setUp(t, [{ name: 'Church', at: AT, details: { material: 'brick', type: 'church', paths } }]);
  // The mark that keeps the game from adding decorations of its own.
  const church = { c: AT, material: 'brick', type: 'church', paths, by_hand: true };
  assert.deepEqual(buildings.tile(...TILE).buildings, [church]);
  const near = [AT[0] + 1e-5, AT[1]];
  assert.deepEqual(buildings.change({ at: near, change: { material: 'stucco' } }), { ...church, material: 'stucco' });
  assert.deepEqual(buildings.tile(...TILE).buildings, [{ ...church, material: 'stucco' }]);
  assert.deepEqual(buildings.change({ at: near, change: { material: null } }), church);
});

test('every place in buildings.json makes sense', () => {
  for (const { name, at, details } of require('../buildings.json')) {
    const points = [details.door || at, ...(details.paths || []).flat(), ...(details.sidewalks || []).flat(), ...(details.outline || []), details.part_of || at];
    if (details.outline) assert.ok(details.outline.length >= 3, `${name}: outline`);
    for (const point of points) assert.ok(point.length === 2 && point.every((degrees, i) => Math.abs(degrees - at[i]) < 2e-3), name);
    for (const [field, value] of Object.entries(details)) {
      assert.ok(FIELDS[field], `${name}: ${field}`);
      if (FIELDS[field].values) assert.ok(FIELDS[field].values.includes(value), `${name}: ${value}`);
    }
  }
});
