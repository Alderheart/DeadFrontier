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
//
// To add a detail, give it a line in FIELDS and the same in the game's building_details.gd.

'use strict';
const { tileOf } = require('./overture');

// Field -> what it can be, and whether walls depend on it. In the game's order.
const FIELDS = {
  material: { values: ['siding', 'brick', 'stucco', 'blocks'], shapes: false },
  type: { values: ['house', 'apartments', 'shop', 'office', 'school', 'church', 'warehouse', 'hospital', 'clinic', 'garage', 'shed'], shapes: true },
};
const SHAPES = Object.keys(FIELDS).filter((field) => FIELDS[field].shapes);
// A building is named by a point inside it. Phones round it a little differently, so
// points this close, in degrees (about 2 m), are the same building.
const SAME = 2e-5;
const MAX_LAT = 85;

const isObject = (value) => value !== null && typeof value === 'object' && !Array.isArray(value);
const round = (degrees) => Math.round(degrees * 1e6) / 1e6;
const listed = (rows) => ({ available: rows.length > 0, buildings: rows });

// Something was sent that cannot be. The message is for whoever sent it.
class Refused extends Error {}

class Buildings {
  constructor(store) {
    this.store = store;
  }

  // { available, buildings: [{ c: [lon, lat], type, material }] }, each with only the
  // fields that were changed. Not available when a tile has none.
  tile(x, y) {
    return listed(this.store.buildingDetails(x, y).map(({ at, details }) => ({ c: at, ...details })));
  }

  // The same with only the fields that walls depend on.
  shapes(x, y) {
    const rows = [];
    for (const { c, ...details } of this.tile(x, y).buildings) {
      const kept = Object.fromEntries(Object.entries(details).filter(([field]) => SHAPES.includes(field)));
      if (Object.keys(kept).length) rows.push({ c, ...kept });
    }
    return listed(rows);
  }

  // Changes some fields of the building at a point: { at: [lon, lat], change: { field: value } }.
  // Null goes back to what the map says. Returns the building as tile() lists it.
  change(sent) {
    const { at, change } = sent || {};
    if (!Array.isArray(at) || at.length !== 2 || !at.every(Number.isFinite) || Math.abs(at[0]) > 180 || Math.abs(at[1]) > MAX_LAT) throw new Refused('That is not a place on the map');
    if (!isObject(change) || !Object.keys(change).length) throw new Refused('There is nothing to change');
    for (const [field, value] of Object.entries(change)) {
      if (!Object.hasOwn(FIELDS, field) || (value !== null && !FIELDS[field].values.includes(value))) throw new Refused(`A building cannot have that ${field.slice(0, 20)}`);
    }
    const [x, y] = tileOf(...at);
    const known = this.store.buildingDetails(x, y).find((one) => at.every((degrees, i) => Math.abs(degrees - one.at[i]) <= SAME));
    const place = known ? known.at : at.map(round);
    const before = known ? known.details : {};
    const details = { ...before };
    const changes = [];
    for (const [field, value] of Object.entries(change)) {
      if ((before[field] ?? null) === value) continue;
      if (value === null) delete details[field];
      else details[field] = value;
      changes.push({ field, before: before[field] ?? null, after: value });
    }
    if (changes.length) this.store.putBuildingDetails(x, y, place, details, changes);
    return { c: place, ...details };
  }

  // True when walls on a game's map would stand elsewhere in a new game.
  changedShapeSince(game) {
    return this.store.buildingChangesInGame(game).some((field) => SHAPES.includes(field));
  }
}

module.exports = { Buildings, Refused, FIELDS };
