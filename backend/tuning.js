// Stats of weapons, gear and zombies as changed on the admin site. guns.json, melee.json,
// gear.json and zombies.json hold what each starts out with. Only what differs from them is
// kept in the database, so a stat nobody touched still follows its file.

'use strict';

const { Gun, guns, STATS: GUN_STATS } = require('./guns');
const { MeleeWeapon, melee, STATS: MELEE_STATS } = require('./melee');
const { Gear, gear, STATS: GEAR_STATS } = require('./gear');
const { ZombieType, zombies, STATS: ZOMBIE_STATS, checkShares } = require('./zombies');

const LISTS = {
  guns: { Kind: Gun, originals: guns, stats: GUN_STATS },
  melee: { Kind: MeleeWeapon, originals: melee, stats: MELEE_STATS },
  gear: { Kind: Gear, originals: gear, stats: GEAR_STATS },
  zombies: { Kind: ZombieType, originals: zombies, stats: ZOMBIE_STATS, checkAll: checkShares },
};
// Changes and what the game asks for name a thing by its id alone.
const ids = Object.values(LISTS).flatMap(({ originals }) => originals.map((thing) => thing.id));
if (new Set(ids).size !== ids.length) throw new Error('Two things have the same id');
const HISTORY = 50;

class Tuning {
  constructor(store) {
    this.store = store;
    this.load();
  }

  load() {
    this.lists = {};
    const saved = this.store.tunedStats();
    for (const [list, { Kind, originals }] of Object.entries(LISTS)) {
      this.lists[list] = originals.map((original) => {
        let thing = original;
        for (const [stat, value] of Object.entries(saved[original.id] || {})) {
          // One at a time, so that a change a newer build no longer allows is
          // left out without taking the others with it.
          try {
            thing = new Kind({ ...thing, [stat]: value });
          } catch (error) {
            console.warn(`Ignoring a saved change to ${original.id}: ${error.message}`);
          }
        }
        return thing;
      });
    }
  }

  // The weapons, gear or zombies as the game should have them. `list` is a key of LISTS.
  all(list) {
    return this.lists[list];
  }

  // All the admin site shows.
  overview() {
    return {
      lists: Object.entries(LISTS).map(([id, { originals, stats }]) => ({
        id,
        stats,
        things: this.lists[id].map((thing, i) => ({ ...thing, original: originals[i] })),
      })),
      history: this.store.tuningChanges(HISTORY),
    };
  }

  // Saves { id: { stat: value } }, all of it or, if anything is not allowed,
  // nothing. Then it throws, with a message for whoever sent it.
  change(sent) {
    const isObject = (value) => value !== null && typeof value === 'object' && !Array.isArray(value);
    if (!isObject(sent)) throw new Error('No changes were sent');
    const changes = [];
    const after = { ...this.lists };
    for (const [id, values] of Object.entries(sent)) {
      const list = Object.keys(LISTS).find((name) => LISTS[name].originals.some((thing) => thing.id === id));
      if (!list || !isObject(values)) throw new Error(`There is no ${id}`);
      const { Kind, originals, stats } = LISTS[list];
      const now = this.lists[list].find((thing) => thing.id === id);
      const original = originals.find((thing) => thing.id === id);
      for (const stat of Object.keys(values)) {
        if (!stats.some((known) => known.id === stat)) throw new Error(`${now.name} has no stat ${stat} to change`);
      }
      const next = new Kind({ ...now, ...values });
      after[list] = after[list].map((thing) => (thing.id === id ? next : thing));
      for (const stat of Object.keys(values)) {
        if (next[stat] === now[stat]) continue;
        changes.push({ owner: id, stat, before: now[stat], after: next[stat], isOriginal: next[stat] === original[stat] });
      }
    }
    for (const [list, { checkAll }] of Object.entries(LISTS)) checkAll?.(after[list]);
    if (changes.length) this.store.tune(changes);
    this.load();
  }
}

module.exports = { Tuning };
