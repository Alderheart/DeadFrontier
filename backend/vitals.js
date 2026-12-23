// What keeps the player going: health, energy, thirst and hunger. Health is kept for
// each part of the body, with the chance that a hit lands there. All of them
// are best when full, so an empty thirst bar means very thirsty. The rules are in
// vitals.json, and are checked here when the backend starts.

'use strict';

const { number } = require('./stat_checks');

const IDS = ['health', 'energy', 'thirst', 'hunger'];
// These run down by themselves. Health and energy change only by what happens in the game.
const RUN_DOWN = ['thirst', 'hunger'];
const PARTS = ['head', 'torso', 'arms', 'legs'];
// What the player gets worse at, in percent, once a limb has no health left (`loses`).
const ABILITIES = ['move_speed', 'sprint', 'melee_damage', 'swing_speed', 'accuracy'];

const vitals = require('./vitals.json');
if (Object.keys(vitals).sort().join() !== [...IDS].sort().join()) throw new Error(`vitals.json must have exactly ${IDS.join(', ')}`);
if (Object.keys(vitals.health).sort().join() !== [...PARTS].sort().join()) throw new Error(`health must have exactly ${PARTS.join(', ')}`);
for (const part of PARTS) {
  const { max, hit_chance, loses = {}, ...rest } = vitals.health[part];
  number(`${part} max`, max, max > 0);
  number(`${part} hit_chance`, hit_chance, hit_chance >= 0);
  for (const [ability, percent] of Object.entries(loses)) {
    if (!ABILITIES.includes(ability)) throw new Error(`${part}: unknown ability ${ability}`);
    number(`${part} ${ability}`, percent, percent >= 0 && percent <= (ability === 'swing_speed' ? 90 : 100)); // a swing must end
  }
  if (Object.keys(rest).length) throw new Error(`${part}: unknown setting ${Object.keys(rest).join(', ')}`);
}
const chances = PARTS.reduce((sum, part) => sum + vitals.health[part].hit_chance, 0);
if (Math.abs(chances - 100) > 1e-6) throw new Error(`The hit chances must add up to 100, not ${chances}`);
for (const id of IDS.filter((one) => one !== 'health')) {
  const { max, loss_per_minute, ...rest } = vitals[id];
  number(`${id} max`, max, max > 0);
  if (RUN_DOWN.includes(id)) number(`${id} loss_per_minute`, loss_per_minute, loss_per_minute >= 0);
  else if (loss_per_minute !== undefined) throw new Error(`${id} does not run down by itself`);
  const unknown = Object.keys(rest);
  if (unknown.length) throw new Error(`${id}: unknown setting ${unknown.join(', ')}`);
}

// Health used to be one number up to 100. Players saved then, and pages opened then,
// still have that: each part gets its share.
function byPart(health) {
  if (typeof health !== 'number') return health;
  return Object.fromEntries(PARTS.map((part) => [part, (vitals.health[part].max * health) / 100]));
}

// The numbers named in `rules`, held between 0 and their maximum, or null.
function readNumbers(rules, sent) {
  const values = {};
  for (const id of Object.keys(rules)) {
    if (!Number.isFinite(sent?.[id])) return null;
    values[id] = Math.min(Math.max(sent[id], 0), rules[id].max);
  }
  return values;
}

// A player's values as sent by the game, held between 0 and the maximum. Null
// when any is missing or not a number. Anything else sent along is dropped.
function readValues(sent) {
  const { health: parts, ...others } = vitals;
  const health = readNumbers(parts, byPart(sent?.health));
  const values = readNumbers(others, sent);
  return health && values && { health, ...values };
}

module.exports = { vitals, readValues };
