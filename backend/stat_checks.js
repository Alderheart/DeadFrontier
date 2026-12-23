// Checks shared by guns.js and melee.js. Each returns the value, or throws, which
// stops the backend from starting.

'use strict';

function text(stat, value) {
  if (typeof value !== 'string' || !value.trim()) throw new Error(`Weapon stat ${stat} is missing or not text: ${value}`);
  return value;
}

function number(stat, value, allowed) {
  if (!Number.isFinite(value) || !allowed) throw new Error(`Weapon stat ${stat} is not allowed: ${value}`);
  return value;
}

module.exports = { text, number };
