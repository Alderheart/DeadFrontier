// The stats every piece of gear to wear starts out with. The numbers are in gear.json,
// and are checked here like the guns' in guns.js.

'use strict';

const { text, inRange, oneOf } = require('./stat_checks');

// What can be changed on the admin site, as in guns.js.
const STATS = [
  { id: 'protection', label: 'Protection', unit: '%', min: 0, max: 20, step: 0.5, help: 'How much less damage the player takes while wearing it. Everything worn adds up.' },
];

class Gear {
  constructor({ id, name, type, ...rest }) {
    // What the game knows the piece by. Unlike the name, it must never change.
    this.id = text('id', id);
    this.name = text('name', name);
    // Where it is worn: backpack, vest, jacket, shirt or pants.
    this.type = oneOf({ id: 'type', options: ['backpack', 'vest', 'jacket', 'shirt', 'pants'] }, type);
    for (const stat of STATS) {
      this[stat.id] = inRange(stat, rest[stat.id]);
      delete rest[stat.id];
    }
    const unknown = Object.keys(rest);
    if (unknown.length) throw new Error(`Gear ${id}: unknown stat ${unknown.join(', ')}`);
    Object.freeze(this);
  }
}

const gear = require('./gear.json').map((stats) => new Gear(stats));

module.exports = { Gear, gear, STATS };
