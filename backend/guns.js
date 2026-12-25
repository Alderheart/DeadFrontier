// The stats every gun starts out with. The numbers are in guns.json. They are
// checked here when the backend starts, so a typo there shows up at once instead
// of as a broken gun in the game. What the game gets also has the changes made on
// the admin site (tuning.js).

'use strict';

const { text, inRange } = require('./stat_checks');

// The numbers that can be changed on the admin site, in the order it shows them,
// and how far each may go. A new one only has to be added here and in the game.
const STATS = [
  { id: 'damage', label: 'Damage', min: 1, max: 100, step: 1, help: 'Health a hit takes from a zombie, at any distance.' },
  { id: 'fire_interval', label: 'Time between shots', unit: 's', min: 0.03, max: 3, step: 0.01, help: 'Lower fires faster.' },
  { id: 'magazine_size', label: 'Magazine size', unit: 'rounds', min: 1, max: 100, step: 1, whole: true, help: 'Shots before a reload.' },
  { id: 'reload_time', label: 'Reload time', unit: 's', min: 0.1, max: 10, step: 0.1, help: 'The gun cannot fire while it reloads.' },
  { id: 'standing_accuracy', label: 'Standing accuracy', min: 1, max: 10, step: 0.1, help: 'While standing still. At 10 every shot goes exactly where aimed. Each point less lets shots stray 0.825° further to any side. The crosshair shows how far.' },
  { id: 'moving_accuracy', label: 'Moving accuracy', min: 1, max: 10, step: 0.1, help: 'The same at walking speed and above. The gun gets there within moments of setting off, and back when the player stops.' },
  { id: 'vertical_recoil', label: 'Vertical recoil', unit: '°', min: 0, max: 15, step: 0.1, help: 'How far each shot makes the aim jump up. It settles back by itself, but not fully before a quick next shot.' },
  { id: 'horizontal_recoil', label: 'Horizontal recoil', unit: '°', min: 0, max: 15, step: 0.1, help: 'The furthest each shot makes the aim jump to the left or right, by chance.' },
  { id: 'sway', label: 'Sway', unit: '°', min: 0, max: 5, step: 0.05, help: 'How far the gun drifts about while aiming down the sights, where every shot goes exactly where they point. Up to twice as far on the move. At 0 it holds still.' },
  { id: 'power', label: 'Power', min: 1, max: 10, step: 0.1, help: 'How hard a kill throws the body. Also the size of the muzzle flash and bullet trail.' },
  { id: 'hearing_range', label: 'Noise', unit: 'm', min: 0, max: 100, step: 1, help: 'Zombies this close hear a shot and come to look.' },
];

class Gun {
  constructor({ id, name, type, ammo_type, ...rest }) {
    // What the game knows the gun by. Unlike the name, it must never change.
    this.id = text('id', id);
    this.name = text('name', name);
    this.type = text('type', type);
    this.ammo_type = text('ammo_type', ammo_type);
    for (const stat of STATS) {
      this[stat.id] = inRange(stat, rest[stat.id]);
      delete rest[stat.id];
    }
    const unknown = Object.keys(rest);
    if (unknown.length) throw new Error(`Gun ${id}: unknown stat ${unknown.join(', ')}`);
    Object.freeze(this);
  }
}

const guns = require('./guns.json').map((stats) => new Gun(stats));

module.exports = { Gun, guns, STATS };
