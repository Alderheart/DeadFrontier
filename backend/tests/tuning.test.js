// Run with: node --test 'backend/tests/*.test.js'
'use strict';
const { test } = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { Store } = require('../store');
const { Tuning } = require('../tuning');

test('a change to accuracy from before it was split is kept as standing accuracy', (t) => {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'tuning-'));
  t.after(() => fs.rmSync(folder, { recursive: true }));
  const file = path.join(folder, 'test.sqlite');
  const old = new Store(file);
  old.tune([{ owner: 'm1911', stat: 'accuracy', before: 6, after: 8, isOriginal: false }]);
  old.db.close();
  const store = new Store(file);
  t.after(() => store.db.close());
  const tuning = new Tuning(store);
  const gun = tuning.all('guns').find(({ id }) => id === 'm1911');
  assert.equal(gun.standing_accuracy, 8);
  assert.equal(gun.accuracy, undefined);
  assert.equal(tuning.overview().history[0].stat, 'standing_accuracy');
  tuning.change({ m1911: { moving_accuracy: 3, vertical_recoil: 0 } });
  assert.equal(new Tuning(store).all('guns').find(({ id }) => id === 'm1911').moving_accuracy, 3);
  assert.throws(() => tuning.change({ m1911: { horizontal_recoil: -1 } }));
});
