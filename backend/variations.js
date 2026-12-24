// Versions of the game's models that were made on the admin site: a model with some of
// its options picked, colors of its own, and a size. What there is to pick from comes
// from the game itself, in library.json (frontend/tools/export_library.gd).

'use strict';
const fs = require('node:fs');
const path = require('node:path');

// A published build has its own copy (deploy/pack.sh). A checkout has the one last made there.
const LIBRARY_FOLDERS = ['admin/library', '../frontend/build/library'].map((folder) => path.join(__dirname, folder));
const ID = /^[0-9a-f]{32}$/;
const COLOR = /^[0-9a-f]{6}$/;
const LONGEST_NAME = 40;
const SIZES = { least: 0.5, most: 2 };
const MOST = 2000;

const isObject = (value) => value !== null && typeof value === 'object' && !Array.isArray(value);

function readThings(folders = LIBRARY_FOLDERS) {
  const file = folders.map((folder) => path.join(folder, 'library.json')).find((at) => fs.existsSync(at));
  return file ? JSON.parse(fs.readFileSync(file, 'utf8')).things : [];
}

class Variations {
  // `things` are library.json's.
  constructor(store, things = readThings()) {
    this.store = store;
    this.things = new Map(things.map((thing) => [thing.id, thing]));
  }

  // [{ id, thing, name, options: { id: value }, colors: { part: "rrggbb" }, size }], oldest first.
  // One whose model or option is gone since is still listed, so that nothing is lost.
  all() {
    return this.store.variations();
  }

  // Adds one, or replaces the one with that id. Throws, with a message for whoever sent it,
  // when something about it cannot be.
  save(id, sent) {
    if (!ID.test(id) || !isObject(sent)) throw new Error('That is not a variation');
    const thing = this.things.get(sent.thing);
    if (!thing) throw new Error('There is no such model');
    const name = typeof sent.name === 'string' ? sent.name.trim() : '';
    if (!name || name.length > LONGEST_NAME) throw new Error(`Give it a name of at most ${LONGEST_NAME} letters`);
    if (!isObject(sent.options) || !isObject(sent.colors)) throw new Error('Its options or colors are missing');
    const options = {};
    for (const option of thing.options) {
      const value = sent.options[option.id];
      if (!option.values.some((one) => one.id === value)) throw new Error(`${thing.name} cannot have that ${option.name.toLowerCase()}`);
      options[option.id] = value;
    }
    const colors = {};
    for (const [part, color] of Object.entries(sent.colors)) {
      if (!thing.parts.some((one) => one.id === part) || typeof color !== 'string' || !COLOR.test(color)) throw new Error(`${thing.name} cannot have that color`);
      colors[part] = color;
    }
    const { size } = sent;
    if (typeof size !== 'number' || !(size >= SIZES.least && size <= SIZES.most)) throw new Error('It cannot have that size');
    const known = this.all();
    if (known.length >= MOST && !known.some((one) => one.id === id)) throw new Error(`There are ${MOST} variations already`);
    this.store.putVariation(id, { thing: thing.id, name, options, colors, size });
  }

  // False when there is none with that id.
  remove(id) {
    return this.store.dropVariation(id);
  }
}

module.exports = { Variations, LIBRARY_FOLDERS };
