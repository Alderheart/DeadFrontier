// Real hospitals and clinics, from the lists in medical/, one file for each
// state. tools/medical-list.js makes those from public registers and matches
// every address to its building.

'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { tileOf } = require('./overture');

const FOLDER = path.join(__dirname, 'medical');

const places = [];
for (const file of fs.readdirSync(FOLDER).filter((name) => name.endsWith('.json')).sort()) {
  const list = JSON.parse(fs.readFileSync(path.join(FOLDER, file), 'utf8'));
  for (const place of list.places) places.push({ ...place, state: list.state });
}

// "x/y" -> what the game needs of each building with a hospital or clinic in
// that tile. A building with several goes by its hospital, or else by the first.
const tiles = new Map();
const taken = new Set();
for (const place of [...places].sort((a, b) => (b.kind === 'hospital') - (a.kind === 'hospital'))) {
  if (!place.building || taken.has(place.building)) continue;
  taken.add(place.building);
  const key = tileOf(...place.at).join('/');
  if (!tiles.has(key)) tiles.set(key, []);
  tiles.get(key).push({ c: place.at, kind: place.kind, type: place.type, n: place.name });
}

const medicalTile = (x, y) => ({ available: true, places: tiles.get(`${x}/${y}`) || [] });

// Everything on the lists that fits; an empty filter fits all.
function medicalPlaces({ state, city, kind }) {
  const same = (value, wanted) => !wanted || value.toLowerCase() === wanted.trim().toLowerCase();
  return places.filter((place) => same(place.state, state) && same(place.city, city) && same(place.kind, kind));
}

module.exports = { medicalTile, medicalPlaces };
