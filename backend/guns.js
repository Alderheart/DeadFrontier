// The stats of every gun, for the game to load when it starts. The numbers are
// in guns.json. They are checked here when the backend starts, so a typo there
// shows up at once instead of as a broken gun in the game.

'use strict';

class Gun {
  constructor({ id, name, type, damage, magazine_size, power, ammo_type, ...rest }) {
    // What the game knows the gun by. Unlike the name, it must never change.
    this.id = text('id', id);
    this.name = text('name', name);
    this.type = text('type', type);
    this.damage = number('damage', damage, damage > 0);
    this.magazine_size = number('magazine_size', magazine_size, Number.isInteger(magazine_size) && magazine_size > 0);
    // From 1 to 10: how hard a kill throws the body.
    this.power = number('power', power, power >= 1 && power <= 10);
    this.ammo_type = text('ammo_type', ammo_type);
    const unknown = Object.keys(rest);
    if (unknown.length) throw new Error(`Gun ${id}: unknown stat ${unknown.join(', ')}`);
    Object.freeze(this);
  }
}

function text(stat, value) {
  if (typeof value !== 'string' || !value.trim()) throw new Error(`Gun stat ${stat} is missing or not text: ${value}`);
  return value;
}

function number(stat, value, allowed) {
  if (!Number.isFinite(value) || !allowed) throw new Error(`Gun stat ${stat} is not allowed: ${value}`);
  return value;
}

const guns = require('./guns.json').map((stats) => new Gun(stats));
if (new Set(guns.map((gun) => gun.id)).size !== guns.length) throw new Error('Two guns have the same id');

module.exports = { Gun, guns };
