// Games: worlds that several players can be in. The backend picks what must be the
// same for all of them: the seed, the place that positions are measured from, how
// high the land is there, and the exact map data of every tile.
//
// Map data changes. Overture's part of a new area arrives half a minute after the
// first visitor, and tiles are renewed every month. So the first time anyone in a
// game asks for a tile, its parts are fixed for that game. Each part is kept once
// under a hash of what is in it, however many games use it, and what a hash stands
// for never changes, so browsers can keep it.

'use strict';
const crypto = require('node:crypto');
const zlib = require('node:zlib');

// Whoever knows an id can join, so it must not be guessable. No letters that look alike.
const LETTERS = 'abcdefghjkmnpqrstuvwxyz23456789';
const ID = /^[a-z0-9]{10}$/;
const HASH = /^[0-9a-f]{32}$/;
const MAX_SEED = 999_999;
// The map is a square that ends here.
const MAX_LAT = 85;
// Doors, buildings and tree cover are a bonus. A tile does not wait longer for them.
const EXTRA_WAIT_MS = 5000;
const MAX_AGE_DAYS = 7;

function newId() {
  return Array.from({ length: 10 }, () => LETTERS[crypto.randomInt(LETTERS.length)]).join('');
}

function hashOf(data) {
  return crypto.createHash('sha256').update(data).digest('hex').slice(0, 32);
}

class Games {
  // `sources` gives the newest map data of a tile: `tile(x, y)` a gzipped vector tile
  // or null, and `extras`, a function for each other part, whose answer counts only
  // when it says `available: true`. `live` is the same for parts that are not fixed: a
  // game under way gets the newest, so nothing that everyone must agree on belongs there.
  // `hasChanged(game)` says whether a game's map is out of date on purpose.
  constructor(store, sources, { extraWait = EXTRA_WAIT_MS, hasChanged = () => false } = {}) {
    this.store = store;
    this.sources = sources;
    this.extraWait = extraWait;
    this.hasChanged = hasChanged;
    this.fixing = new Map();
  }

  // Starts a game at { lat, lon }. `after` is the game the player comes from: at the
  // same place it keeps that game's map, so the phone need not read it all again, unless
  // someone has changed a building there since.
  // With `ended`, everyone in that game goes on to this one, and so do those who come later
  // with an invitation to it. Null when what was sent makes no sense.
  // `ground` is how high the land is at the place, in meters above sea level, or null
  // when that is not known. Heights in the game are measured from it, so that they stay
  // small numbers in the mountains too.
  create(sent, ground = null) {
    const { lat, lon, after, ended } = sent || {};
    if (!Number.isFinite(lat) || !Number.isFinite(lon) || Math.abs(lat) > MAX_LAT || Math.abs(lon) > 180) return null;
    const game = { id: newId(), seed: crypto.randomInt(1, MAX_SEED + 1), lat, lon, ground: Number.isFinite(ground) ? ground : null };
    const last = typeof after === 'string' && ID.test(after) ? this.store.game(after) : null;
    const same_map = last !== null && last.lat === lat && last.lon === lon && !this.hasChanged(last);
    this.store.putGame(game, same_map ? last.id : null);
    if (last && ended === true) this.store.setNextGame(last.id, game.id);
    return { ...game, age: 0, same_map };
  }

  // A game someone wants to join, or null. `age` is in seconds, for the time of day.
  // It is not the time it was made, because the clocks of phones can be minutes off.
  join(id) {
    const game = ID.test(id) ? this.store.game(id) : null;
    if (!game) return null;
    this.store.sawGame(id);
    const { made_at, ...shared } = game;
    return { ...shared, age: Math.max(0, (Date.now() - made_at) / 1000) };
  }

  // Where the people of a game are now, for someone with an old invitation, or null.
  newest(id) {
    let at = ID.test(id) && this.store.game(id) ? id : null;
    for (const seen = new Set(); at && !seen.has(at);) {
      seen.add(at);
      const next = this.store.nextGame(at);
      if (!next || !this.store.game(next)) break;
      at = next;
    }
    return at && this.join(at);
  }

  // { tile, entrances, overture, ... }: the hash of each part of a tile, the same
  // for everyone in the game but for the live ones. An extra there was nothing of is
  // null. Null when the tile itself cannot be had yet.
  async parts(id, x, y) {
    const key = `${id}/${x}/${y}`;
    let fixed = this.store.gameTile(id, x, y);
    if (!fixed) {
      if (!this.fixing.has(key)) this.fixing.set(key, this.fix(id, x, y).finally(() => this.fixing.delete(key)));
      fixed = await this.fixing.get(key);
    }
    return fixed && { ...fixed, ...this.live(x, y) };
  }

  // Kept under a hash like the fixed parts, so that phones download each version once.
  live(x, y) {
    const parts = {};
    for (const [name, source] of Object.entries(this.sources.live || {})) {
      const found = source(x, y);
      parts[name] = null;
      if (!found.available) continue;
      const plain = Buffer.from(JSON.stringify(found));
      parts[name] = hashOf(plain);
      this.store.putMapPart(parts[name], () => zlib.gzipSync(plain));
    }
    return parts;
  }

  async fix(id, x, y) {
    const names = Object.keys(this.sources.extras);
    const [tile, ...extras] = await Promise.all([this.sources.tile(x, y), ...names.map((name) => this.extra(name, x, y))]);
    if (!tile) return null;
    const parts = {};
    const data = [];
    // Hashed unpacked, because packing the same thing twice need not give the same bytes.
    const keep = (name, plain, packed) => {
      parts[name] = hashOf(plain);
      data.push({ hash: parts[name], data: packed });
    };
    keep('tile', zlib.gunzipSync(tile), tile);
    names.forEach((name, i) => {
      if (!extras[i]?.available) {
        parts[name] = null;
        return;
      }
      const plain = Buffer.from(JSON.stringify(extras[i]));
      keep(name, plain, zlib.gzipSync(plain));
    });
    this.store.putGameTile(id, x, y, parts, data);
    this.store.sawGame(id);
    return parts;
  }

  async extra(name, x, y) {
    let timer;
    const late = new Promise((resolve) => { timer = setTimeout(resolve, this.extraWait, null); });
    try {
      return await Promise.race([Promise.resolve(this.sources.extras[name](x, y)).catch(() => null), late]);
    } finally {
      clearTimeout(timer);
    }
  }

  // One part of a tile, gzipped, or null.
  part(hash) {
    return HASH.test(hash) ? this.store.mapPart(hash) : null;
  }

  // Drops games nobody has been in for a while, and map data no game uses any more.
  forgetOld() {
    return this.store.forgetGames(Date.now() - MAX_AGE_DAYS * 86400 * 1000);
  }
}

module.exports = { Games, ID };
