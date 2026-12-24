// The stats every type of zombie starts out with. The numbers are in zombies.json,
// and are checked here like the guns' in guns.js.

'use strict';

const { text, inRange } = require('./stat_checks');

// What can be changed on the admin site, as in guns.js.
const STATS = [
  { id: 'health', label: 'Health', min: 1, max: 300, step: 1, help: 'Damage it takes before it dies.' },
  { id: 'speed', label: 'Speed', unit: 'm/s', min: 0.2, max: 12, step: 0.01, help: 'How fast it walks, or for a crawler, runs. The player walks at 5.4 and sprints at 8.6.' },
  { id: 'speed_variation', label: 'Speed variation', unit: '%', min: 0, max: 90, step: 0.5, help: 'Each one is faster or slower than that by up to this much.' },
  { id: 'run_chance', label: 'Runners', unit: '%', min: 0, max: 100, step: 1, help: 'How many of them run at the player once they give chase. The rest walk. For crawlers it is how many gallop; the rest run.' },
  { id: 'run_speed', label: 'Running speed', unit: 'm/s', min: 0.2, max: 15, step: 0.01, help: 'How fast those run, with the same variation. The player walks at 5.4 and sprints at 8.6.' },
  { id: 'damage', label: 'Damage', min: 0, max: 100, step: 1, help: 'Health one hit takes from the part of the player it lands on: the head has 25, the arms 30, the torso 50 and the legs 35. At 0 the head or torso kills.' },
  { id: 'attack_interval', label: 'Attack time', unit: 's', min: 0.1, max: 5, step: 0.05, help: 'One whole attack: a bit under half of it is the wind-up, then the strike and getting back up. Lower is faster and harder to interrupt.' },
  { id: 'stagger', label: 'Stagger', unit: 's', min: 0, max: 3, step: 0.05, help: 'How long a hit staggers the player, who can not attack or sprint meanwhile. More also pushes harder.' },
  { id: 'attack_range', label: 'Reach', unit: 'm', min: 1, max: 5, step: 0.05, help: 'How close it must be to attack, from middle to middle. It steps in a little as it strikes.' },
  { id: 'notice_range', label: 'Detection radius', unit: 'm', min: 0, max: 50, step: 0.5, help: 'How far ahead it sees the player. Walls block it.' },
  { id: 'view_angle', label: 'Field of view', unit: '°', min: 0, max: 360, step: 5, help: 'How wide it sees, from its far left to its far right. It does not notice a player outside this until they touch. At 360 it sees all around.' },
  { id: 'reaction_time', label: 'Reaction time', unit: 's', min: 0, max: 5, step: 0.05, help: 'How long it stands still after noticing something.' },
  { id: 'share', label: 'How common', min: 0, max: 10, step: 0.1, help: 'Next to the other types. At 0 it never turns up.' },
];

class ZombieType {
  constructor({ id, name, ...rest }) {
    // What the game knows the type by. Unlike the name, it must never change.
    this.id = text('id', id);
    this.name = text('name', name);
    for (const stat of STATS) {
      this[stat.id] = inRange(stat, rest[stat.id]);
      delete rest[stat.id];
    }
    const unknown = Object.keys(rest);
    if (unknown.length) throw new Error(`Zombie ${id}: unknown stat ${unknown.join(', ')}`);
    Object.freeze(this);
  }
}

function checkShares(types) {
  if (!types.some((type) => type.share > 0)) throw new Error('At least one type of zombie must turn up');
}

const zombies = require('./zombies.json').map((stats) => new ZombieType(stats));
checkShares(zombies);

module.exports = { ZombieType, zombies, STATS, checkShares };
