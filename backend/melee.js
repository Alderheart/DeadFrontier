// The stats of every melee weapon, for the game to load when it starts. The
// numbers are in melee.json, and are checked here like the guns' in guns.js.

'use strict';

const { text, number } = require('./stat_checks');

const DAMAGE_TYPES = ['blunt', 'sharp'];

class MeleeWeapon {
  constructor({ id, name, type, damage, length, weight, damage_type, ...rest }) {
    // What the game knows the weapon by. Unlike the name, it must never change.
    this.id = text('id', id);
    this.name = text('name', name);
    this.type = text('type', type);
    this.damage = number('damage', damage, damage > 0);
    // In meters. Longer reaches further.
    this.length = number('length', length, length > 0 && length <= 3);
    // In kilograms. Heavier swings slower, tires more and staggers for longer.
    this.weight = number('weight', weight, weight > 0 && weight <= 20);
    if (!DAMAGE_TYPES.includes(damage_type)) throw new Error(`Weapon ${id}: damage_type must be one of ${DAMAGE_TYPES.join(', ')}`);
    this.damage_type = damage_type;
    const unknown = Object.keys(rest);
    if (unknown.length) throw new Error(`Weapon ${id}: unknown stat ${unknown.join(', ')}`);
    Object.freeze(this);
  }
}

const melee = require('./melee.json').map((stats) => new MeleeWeapon(stats));
// The game looks guns and melee weapons up in one list, so no two may share an id.
const ids = [...require('./guns').guns, ...melee].map((weapon) => weapon.id);
if (new Set(ids).size !== ids.length) throw new Error('Two weapons have the same id');

module.exports = { MeleeWeapon, melee };
