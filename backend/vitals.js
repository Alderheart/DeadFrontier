// What keeps the player going: health, energy, thirst and hunger. All of them
// are best when full, so an empty thirst bar means very thirsty. The rules are in
// vitals.json, and are checked here when the backend starts.

'use strict';

const { number } = require('./stat_checks');

const IDS = ['health', 'energy', 'thirst', 'hunger'];
// These run down by themselves. Health and energy change only by what happens in the game.
const RUN_DOWN = ['thirst', 'hunger'];

const vitals = require('./vitals.json');
if (Object.keys(vitals).sort().join() !== [...IDS].sort().join()) throw new Error(`vitals.json must have exactly ${IDS.join(', ')}`);
for (const id of IDS) {
  const { max, loss_per_minute, ...rest } = vitals[id];
  number(`${id} max`, max, max > 0);
  if (RUN_DOWN.includes(id)) number(`${id} loss_per_minute`, loss_per_minute, loss_per_minute >= 0);
  else if (loss_per_minute !== undefined) throw new Error(`${id} does not run down by itself`);
  const unknown = Object.keys(rest);
  if (unknown.length) throw new Error(`${id}: unknown setting ${unknown.join(', ')}`);
}

// A player's values as sent by the game, held between 0 and the maximum. Null
// when any is missing or not a number. Anything else sent along is dropped.
function readValues(sent) {
  const values = {};
  for (const id of IDS) {
    const value = sent?.[id];
    if (!Number.isFinite(value)) return null;
    values[id] = Math.min(Math.max(value, 0), vitals[id].max);
  }
  return values;
}

module.exports = { vitals, readValues };
