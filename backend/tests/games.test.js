// Run with: node --test 'backend/tests/*.test.js'
'use strict';
const { test } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { Store } = require('../store');
const { Games } = require('../games');

const HERE = { lat: 40.7945, lon: -80.1365 };

function setUp(t) {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'games-'));
  const store = new Store(path.join(folder, 'test.sqlite'));
  t.after(() => {
    store.db.close();
    fs.rmSync(folder, { recursive: true });
  });
  // What the map services would answer. Tests change it as time passes.
  const map = { tile: 'roads', overture: { available: false }, asked: 0 };
  const games = new Games(store, {
    tile: async () => { map.asked += 1; return map.tile && zlib.gzipSync(map.tile); },
    extras: { overture: async () => map.overture, canopy: () => map.canopy || Promise.reject(new Error('down')) },
  }, { extraWait: 50 });
  return { store, games, map };
}

test('everyone in a game gets the same seed, place and map', async (t) => {
  const { games, map } = setUp(t);
  const made = games.create(HERE);
  assert.ok(made.seed >= 1 && made.seed <= 999_999);
  const { same_map, age, ...shared } = made;
  assert.equal(same_map, false);
  assert.equal(age, 0);
  const { age: later_age, ...joined } = games.join(made.id);
  assert.deepEqual(joined, shared);
  assert.ok(later_age >= 0 && later_age < 60);

  const [first, second] = await Promise.all([games.parts(made.id, 1, 2), games.parts(made.id, 1, 2)]);
  assert.deepEqual(first, second);
  assert.equal(map.asked, 1);
  assert.equal(first.overture, null);
  assert.equal(first.canopy, null);
  assert.equal(zlib.gunzipSync(games.part(first.tile)).toString(), 'roads');

  // Newer data is for newer games only.
  map.tile = 'new roads';
  map.overture = { available: true, buildings: [1] };
  assert.deepEqual(await games.parts(made.id, 1, 2), first);
  const later = await games.parts(games.create(HERE).id, 1, 2);
  assert.notEqual(later.tile, first.tile);
  assert.deepEqual(JSON.parse(zlib.gunzipSync(games.part(later.overture))), map.overture);
});

test('an old invitation leads to where the group is now', (t) => {
  const { games } = setUp(t);
  const first = games.create(HERE);
  assert.equal(games.newest(first.id).id, first.id);
  // Someone who goes on by themselves does not take the invitation along.
  games.create({ ...HERE, after: first.id });
  assert.equal(games.newest(first.id).id, first.id);
  const second = games.create({ ...HERE, after: first.id, ended: true });
  const third = games.create({ ...HERE, after: second.id, ended: true });
  games.create({ ...HERE, after: first.id, ended: true });
  assert.equal(games.newest(first.id).id, third.id);
  assert.equal(games.join(first.id).id, first.id);
  assert.equal(games.newest('nosuchgame'), null);
});

test('someone who joins hears how old the game is', (t) => {
  const { store, games } = setUp(t);
  const { id } = games.create(HERE);
  store.db.prepare('UPDATE games SET made_at = made_at - 90000 WHERE id = ?').run(id);
  const { age } = games.join(id);
  assert.ok(age >= 90 && age < 100);
});

test('a new game at the same place keeps the map, and elsewhere does not', async (t) => {
  const { games, map } = setUp(t);
  const first = games.create(HERE);
  const parts = await games.parts(first.id, 1, 2);
  map.tile = 'new roads';
  const again = games.create({ ...HERE, after: first.id });
  assert.equal(again.same_map, true);
  assert.notEqual(again.id, first.id);
  assert.deepEqual(await games.parts(again.id, 1, 2), parts);
  assert.equal(games.create({ lat: 41, lon: -80, after: first.id }).same_map, false);
  assert.equal(games.create({ ...HERE, after: 'aaaaaaaaaa' }).same_map, false);
});

test('an extra that is slow is left out, and a missing tile is not fixed', async (t) => {
  const { games, map } = setUp(t);
  const { id } = games.create(HERE);
  map.tile = null;
  assert.equal(await games.parts(id, 1, 2), null);
  map.tile = 'roads';
  map.canopy = new Promise(() => {});
  assert.equal((await games.parts(id, 1, 2)).canopy, null);
});

test('nonsense is refused', (t) => {
  const { games } = setUp(t);
  for (const sent of [null, {}, { lat: '1', lon: 2 }, { lat: 91, lon: 0 }, { lat: 0, lon: 200 }]) assert.equal(games.create(sent), null);
  assert.equal(games.join('nope'), null);
  assert.equal(games.part("' OR 1"), null);
});

test('old games go, with the map data only they used', async (t) => {
  const { store, games, map } = setUp(t);
  const old = games.create(HERE);
  const oldParts = await games.parts(old.id, 1, 2);
  const newer = games.create(HERE);
  map.tile = 'new roads';
  const newParts = await games.parts(newer.id, 1, 2);
  store.db.prepare('UPDATE games SET seen_at = 1 WHERE id = ?').run(old.id);
  assert.equal(games.forgetOld(), 1);
  assert.equal(games.join(old.id), null);
  assert.equal(games.part(oldParts.tile), null);
  assert.ok(games.part(newParts.tile));
});
