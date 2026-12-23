// The stats every melee weapon starts out with. The numbers are in melee.json,
// and are checked here like the guns' in guns.js.

'use strict';

const { text, inRange, oneOf } = require('./stat_checks');

// What can be changed on the admin site, as in guns.js. A stat with `options` is a choice.
const STATS = [
  { id: 'damage', label: 'Damage', min: 1, max: 100, step: 1, help: 'Health a hit takes from a zombie.' },
  { id: 'power', label: 'Power', min: 1, max: 10, step: 0.1, help: 'How hard a hit pushes a zombie back and a kill throws the body, on the same scale as guns. Also how much blood there is.' },
  { id: 'length', label: 'Length', unit: 'm', min: 0.05, max: 3, step: 0.05, help: 'Longer reaches further.' },
  { id: 'weight', label: 'Weight', unit: 'kg', min: 0.1, max: 20, step: 0.1, help: 'Heavier swings slower and costs more energy, but staggers for longer.' },
  { id: 'speed', label: 'Speed', unit: '×', min: 0.5, max: 3, step: 0.1, help: 'Swings this many times as fast as its weight alone would have it. Each swing then costs that much less energy and staggers that much more briefly.' },
  { id: 'damage_type', label: 'Damage type', options: ['blunt', 'sharp'], help: 'Blunt staggers for longer and hits up to 2 zombies a swing. Sharp hits up to 3.' },
  { id: 'hearing_range', label: 'Noise', unit: 'm', min: 0, max: 100, step: 1, help: 'Zombies this close hear a hit and come to look. Blunt weapons should be louder than sharp ones, and all quieter than guns.' },
];

class MeleeWeapon {
  constructor({ id, name, type, ...rest }) {
    // What the game knows the weapon by. Unlike the name, it must never change.
    this.id = text('id', id);
    this.name = text('name', name);
    this.type = text('type', type);
    for (const stat of STATS) {
      this[stat.id] = stat.options ? oneOf(stat, rest[stat.id]) : inRange(stat, rest[stat.id]);
      delete rest[stat.id];
    }
    const unknown = Object.keys(rest);
    if (unknown.length) throw new Error(`Weapon ${id}: unknown stat ${unknown.join(', ')}`);
    Object.freeze(this);
  }
}

const melee = require('./melee.json').map((stats) => new MeleeWeapon(stats));

module.exports = { MeleeWeapon, melee, STATS };
