// What is known about single buildings better than the map knows it: picked in the admin
// menu while standing in one. Only what was changed is kept, so a building nobody touched
// costs nothing, and the game works out the rest from the map as before.
//
// Phones never ask about one building. What is known of all of a tile's comes along with
// the tile (games.js), as two of its parts:
//
//   building_shapes   the fields that decide where walls stand. Fixed for a game, as its
//                     server and every phone must build the same.
//   building_details  every field, always the newest. It is for what is only seen, and
//                     tells the admin menu what is saved but not built yet.
// buildings.json holds places made by hand, which come with the code. What is picked in
// the game counts instead of what is there, and taking that back returns to it.
//
// To add a detail, give it a line in FIELDS and the same in the game's building_details.gd.

'use strict';
const { tileOf } = require('./overture');
const PLACES = require('./buildings.json');

// Field -> what it can be, and whether walls depend on it, or the ground around them. In
// the game's order. A `spot` is a point near the building, [lon, lat]. `lines` are paths or
// sidewalks, each a list of such points, and a `ring` goes around a building that the map
// lacks, or around one part of a building that is really several. Each part has the `place`
// of the map's building, which it replaces. `spots` are the real power poles near it, plain
// ones and those with transformers. Only buildings.json can give those. Its buildings all get
// the `by_hand` flag, which keeps the game from decorating them by itself.
//
// `rings` are several rings: roofs on posts, and lots for parking. `lines_of` has lines under
// each kind of fence, and `things` spots under each kind of object, with the way it faces in
// degrees as a third number. A building with the flag `gone` is not there any more.
const FIELDS = {
  material: { values: ['siding', 'brick', 'stucco', 'blocks'], shapes: false },
  type: { values: ['house', 'apartments', 'shop', 'office', 'school', 'church', 'warehouse', 'hospital', 'clinic', 'garage', 'shed'], shapes: true },
  color: { values: ['white', 'cream', 'tan', 'yellow', 'gray', 'blue', 'green', 'red', 'brown'], shapes: false },
  floors: { values: ['one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'twelve', 'fifteen', 'twenty', 'thirty', 'forty', 'fifty', 'seventy', 'hundred'], shapes: true },
  garage: { values: ['none'], shapes: true },
  ceiling: { values: ['usual', 'high'], shapes: true },
  door: { spot: true, shapes: true },
  walkway: { values: ['none', 'narrow', 'wide'], shapes: true },
  steps: { values: ['none', 'brick', 'concrete'], shapes: true },
  columns: { values: ['none', 'two', 'four', 'six', 'glass'], shapes: true },
  steeple: { values: ['none', 'green', 'gray', 'white'], shapes: true },
  windows: { values: ['none', 'plain', 'stained', 'front', 'arched', 'office'], shapes: true },
  window_sides: { values: ['all', 'front'], shapes: true },
  shopfront: { values: ['none', 'black', 'white', 'brown', 'blue', 'green', 'red'], shapes: true },
  awning: { values: ['none', 'black', 'white', 'blue', 'green', 'red', 'flat'], shapes: true },
  cornice: { values: ['none', 'brick', 'stone'], shapes: true },
  trim: { values: ['none', 'stone', 'tan', 'edge'], shapes: true },
  roof_units: { values: ['none', 'some'], shapes: true },
  wear: { values: ['kept', 'worn', 'damaged', 'ruined'], shapes: true },
  chimney: { values: ['none', 'brick', 'stone'], shapes: true },
  shutters: { values: ['none', 'black', 'white', 'green', 'blue', 'red', 'brown'], shapes: true },
  gutters: { values: ['none', 'white', 'brown'], shapes: true },
  fire_escape: { values: ['none', 'iron'], shapes: true },
  window_units: { values: ['none', 'some'], shapes: true },
  loading_doors: { spots: true, shapes: true },
  service_doors: { spots: true, shapes: true },
  canopies: { rings: true, shapes: true },
  pavilions: { rings: true, shapes: true },
  lots: { rings: true, shapes: true },
  bays: { lines: true, shapes: true },
  fences: { lines_of: true, shapes: true },
  objects: { things: true, shapes: true },
  gone: { flag: true, shapes: true },
  paths: { lines: true, shapes: true },
  sidewalks: { lines: true, shapes: true },
  outline: { ring: true, shapes: true },
  poles: { spots: true, shapes: true },
  transformers: { spots: true, shapes: true },
  part_of: { place: true, shapes: true },
  by_hand: { flag: true, shapes: true },
};
const SHAPES = Object.keys(FIELDS).filter((field) => FIELDS[field].shapes);
// A building is named by a point inside it. Phones round it a little differently, so
// points this close, in degrees (about 2 m), are the same building.
const SAME = 2e-5;
// Nothing about a building is farther from its middle than this, in degrees (about 200 m).
const NEAR = 2e-3;
const MAX_LAT = 85;

const isObject = (value) => value !== null && typeof value === 'object' && !Array.isArray(value);
const round = (degrees) => Math.round(degrees * 1e6) / 1e6;
// To about a centimeter, as a doorway must not move along its wall.
const exact = (point) => point.map((degrees) => Math.round(degrees * 1e7) / 1e7);
const isPoint = (value) => Array.isArray(value) && value.length === 2 && value.every(Number.isFinite);
const isNear = (one, other, reach) => one.every((degrees, i) => Math.abs(degrees - other[i]) <= reach);
const listed = (rows) => ({ available: rows.length > 0, buildings: rows });

// Whether a building at a point can have this. Paths are not drawn in the game.
function allows(field, value, at) {
  if (FIELDS[field].spot) return isPoint(value) && isNear(value, at, NEAR);
  return Boolean(FIELDS[field].values?.includes(value));
}

// Whether a point is inside a ring of points around a building.
function isInside([x, y], ring) {
  let inside = false;
  ring.forEach(([ax, ay], i) => {
    const [bx, by] = ring.at(i - 1);
    if (ay > y !== by > y && x < ((bx - ax) * (y - ay)) / (by - ay) + ax) inside = !inside;
  });
  return inside;
}

// Something was sent that cannot be. The message is for whoever sent it.
class Refused extends Error {}

class Buildings {
  // `places` is what buildings.json holds: [{ name, at: [lon, lat], details }].
  constructor(store, places = PLACES) {
    this.store = store;
    this.places = new Map();
    for (const { name, at, details } of places) {
      const key = String(tileOf(...at));
      this.places.set(key, [...(this.places.get(key) || []), { name, at, details: { ...details, by_hand: true } }]);
    }
  }

  // { available, buildings: [{ c: [lon, lat], type, material }] }, each with only the
  // fields that were changed. Not available when a tile has none.
  tile(x, y) {
    const picked = this.store.buildingDetails(x, y);
    const made = this.places.get(String([x, y])) || [];
    return listed([
      ...picked.map(({ at, details }) => ({ c: at, ...made.find((one) => isNear(one.at, at, SAME))?.details, ...details })),
      ...made.filter((one) => !picked.some(({ at }) => isNear(one.at, at, SAME))).map(({ at, details }) => ({ c: at, ...details })),
    ]);
  }

  // Every building anyone changed by hand, for the admin site's map: [{ c, name, ring, details }].
  // Only those in buildings.json have a name, and they come first in each tile, in its order,
  // because an area goes by its first name. A `ring` goes around one that the map's own
  // tiles lack, if we know its outline.
  all() {
    const tiles = new Map([...this.places.keys(), ...this.store.buildingTiles().map(String)].map((key) => [key, key.split(',').map(Number)]));
    return [...tiles].flatMap(([key, [x, y]]) => {
      const traced = this.store.overtureRows(x, y).filter(({ kind, row }) => kind === 'b' && row.g)
        .flatMap(({ row }) => (row.g.type === 'MultiPolygon' ? row.g.coordinates : [row.g.coordinates]).map(([outer]) => outer));
      const made = this.places.get(key) || [];
      const placeOf = (c) => made.findIndex((one) => isNear(one.at, c, SAME));
      const rows = this.tile(x, y).buildings.sort((a, b) => (placeOf(a.c) + 1 || Infinity) - (placeOf(b.c) + 1 || Infinity) || 0);
      return rows.map(({ c, ...details }) => ({
        c,
        name: made[placeOf(c)]?.name,
        ring: details.outline || traced.find((ring) => isInside(c, ring)),
        details,
      }));
    });
  }

  // The same as tile() with only the fields that walls depend on.
  shapes(x, y) {
    const rows = [];
    for (const { c, ...details } of this.tile(x, y).buildings) {
      const kept = Object.fromEntries(Object.entries(details).filter(([field]) => SHAPES.includes(field)));
      if (Object.keys(kept).length) rows.push({ c, ...kept });
    }
    return listed(rows);
  }

  // Changes some fields of the building at a point: { at: [lon, lat], change: { field: value } }.
  // Null goes back to what buildings.json or the map says. Returns the building as tile() lists it.
  change(wanted) {
    const { at, change } = wanted || {};
    if (!isPoint(at) || Math.abs(at[0]) > 180 || Math.abs(at[1]) > MAX_LAT) throw new Refused('That is not a place on the map');
    if (!isObject(change) || !Object.keys(change).length) throw new Refused('There is nothing to change');
    for (const [field, value] of Object.entries(change)) {
      if (!Object.hasOwn(FIELDS, field) || (value !== null && !allows(field, value, at))) throw new Refused(`A building cannot have that ${field.slice(0, 20)}`);
    }
    const [x, y] = tileOf(...at);
    const known = this.store.buildingDetails(x, y).find((one) => isNear(at, one.at, SAME));
    const made = (this.places.get(String([x, y])) || []).find((one) => isNear(at, one.at, SAME));
    const place = known ? known.at : made ? made.at : at.map(round);
    const before = known ? known.details : {};
    const details = { ...before };
    const changes = [];
    for (const [field, sent] of Object.entries(change)) {
      const value = FIELDS[field].spot && sent ? exact(sent) : sent;
      if (JSON.stringify(before[field] ?? null) === JSON.stringify(value)) continue;
      if (value === null) delete details[field];
      else details[field] = value;
      changes.push({ field, before: before[field] ?? null, after: value });
    }
    if (changes.length) this.store.putBuildingDetails(x, y, place, details, changes);
    return { c: place, ...made?.details, ...details };
  }

  // True when walls on a game's map would stand elsewhere in a new game.
  changedShapeSince(game) {
    return this.store.buildingChangesInGame(game).some((field) => SHAPES.includes(field));
  }
}

module.exports = { Buildings, Refused, FIELDS };
