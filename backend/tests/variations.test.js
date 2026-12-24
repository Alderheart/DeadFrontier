// Run with: node --test 'backend/tests/*.test.js'
'use strict';
const { test } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { Store } = require('../store');
const { Variations } = require('../variations');

const THINGS = [{
  id: 'couch', name: 'Couch',
  options: [{ id: 'seats', name: 'Seats', values: [{ id: '2' }, { id: '3' }] }],
  parts: [{ id: 'cloth', colors: ['8c3b32'] }],
}];
const ID = '0'.repeat(31);
const RED = { thing: 'couch', name: ' Red ', options: { seats: '3' }, colors: { cloth: 'ff0000' }, size: 1.2 };

function setUp(t) {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'variations-'));
  const store = new Store(path.join(folder, 'test.sqlite'));
  t.after(() => {
    store.db.close();
    fs.rmSync(folder, { recursive: true });
  });
  return { store, variations: new Variations(store, THINGS) };
}

test('versions of a model are kept, changed and deleted', (t) => {
  const { store, variations } = setUp(t);
  variations.save(`${ID}2`, RED);
  variations.save(`${ID}1`, { ...RED, name: 'Blue', colors: { cloth: '0000ff' } });
  assert.deepEqual(new Set(variations.all().map(({ name }) => name)), new Set(['Red', 'Blue']));
  variations.save(`${ID}2`, { ...RED, name: 'Old red', extra: 'left out' });
  const changed = variations.all().find(({ id }) => id === `${ID}2`);
  assert.deepEqual(changed, { ...RED, id: `${ID}2`, name: 'Old red' });
  assert.equal(new Variations(store, []).all().length, 2, 'also when their model is gone');
  assert.ok(variations.remove(`${ID}2`));
  assert.ok(!variations.remove(`${ID}2`));
  assert.deepEqual(variations.all().map(({ name }) => name), ['Blue']);
});

test('what a model cannot be is refused', (t) => {
  const { variations } = setUp(t);
  const wrong = [
    null, [], { ...RED, thing: 'horse' }, { ...RED, name: ' ' }, { ...RED, name: 'x'.repeat(41) }, { ...RED, options: {} }, { ...RED, options: { seats: '9' } },
    { ...RED, colors: { cloth: 'red' } }, { ...RED, colors: { horn: 'ff0000' } }, { ...RED, size: 9 }, { ...RED, size: '1' },
  ];
  for (const sent of wrong) assert.throws(() => variations.save(`${ID}1`, sent), Error, JSON.stringify(sent));
  assert.throws(() => variations.save('../1', RED));
  assert.deepEqual(variations.all(), []);
});
