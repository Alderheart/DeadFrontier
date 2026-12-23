// Checks shared by guns.js, melee.js, zombies.js and vitals.js. Each returns the value, or
// throws. That stops the backend from starting when the value is in one of its own
// files, and refuses the change when it comes from the admin site.

'use strict';

function text(stat, value) {
  if (typeof value !== 'string' || !value.trim()) throw new Error(`Stat ${stat} is missing or not text: ${value}`);
  return value;
}

function number(stat, value, allowed) {
  if (!Number.isFinite(value) || !allowed) throw new Error(`Stat ${stat} is not allowed: ${value}`);
  return value;
}

function inRange({ id, min, max, whole }, value) {
  return number(id, value, value >= min && value <= max && (!whole || Number.isInteger(value)));
}

function oneOf({ id, options }, value) {
  if (!options.includes(value)) throw new Error(`Stat ${id} must be one of ${options.join(', ')}`);
  return value;
}

module.exports = { text, number, inRange, oneOf };
