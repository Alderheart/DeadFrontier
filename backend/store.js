// Everything the backend keeps, in one SQLite database (Node's built-in
// node:sqlite, so no packages). All reads and writes go through this file, so
// moving to another database later means changing only this file.
//
//   tiles           OpenFreeMap vector tiles, gzipped
//   geocode         address lookups
//   entrances       doors and single trees from Overpass, per tile
//   players         each player's health, energy, thirst and hunger, by the id
//                   their browser made up
//   tuned_stats     stats of weapons and zombies changed on the admin site, where
//                   they differ from guns.json and the like (tuning.js)
//   tuning_changes  every such change ever made
//   overture_rows   Overture buildings, fences, places and street objects, per tile
//   overture_areas  the tile ranges Overture rows cover, once complete
//   overture_extras kinds of row added since the first areas were stored, and
//                   which areas have them
//
// WAL mode lets the preload tool write while the server reads.

'use strict';
const fs = require('node:fs');
const path = require('node:path');

// node:sqlite still prints an "experimental" warning; it is stable enough here.
const quiet = process.emitWarning;
process.emitWarning = (warning, ...rest) => (String(warning).includes('SQLite') ? undefined : quiet.call(process, warning, ...rest));
const { DatabaseSync } = require('node:sqlite');
process.emitWarning = quiet;

class Store {
  constructor(file) {
    fs.mkdirSync(path.dirname(file), { recursive: true });
    this.db = new DatabaseSync(file);
    this.db.exec(`
      PRAGMA journal_mode = WAL;
      PRAGMA synchronous = NORMAL;
      PRAGMA busy_timeout = 10000;
      CREATE TABLE IF NOT EXISTS tiles (
        z INTEGER, x INTEGER, y INTEGER, data BLOB, fetched_at INTEGER,
        PRIMARY KEY (z, x, y)) WITHOUT ROWID;
      CREATE TABLE IF NOT EXISTS geocode (
        query TEXT PRIMARY KEY, result TEXT, fetched_at INTEGER);
      CREATE TABLE IF NOT EXISTS entrances (
        x INTEGER, y INTEGER, result TEXT, fetched_at INTEGER,
        PRIMARY KEY (x, y)) WITHOUT ROWID;
      CREATE TABLE IF NOT EXISTS canopy (
        x INTEGER, y INTEGER, result TEXT, fetched_at INTEGER,
        PRIMARY KEY (x, y)) WITHOUT ROWID;
      CREATE TABLE IF NOT EXISTS players (
        id TEXT PRIMARY KEY, vitals TEXT, saved_at INTEGER) WITHOUT ROWID;
      CREATE TABLE IF NOT EXISTS tuned_stats (
        owner TEXT, stat TEXT, value TEXT,
        PRIMARY KEY (owner, stat)) WITHOUT ROWID;
      CREATE TABLE IF NOT EXISTS tuning_changes (
        id INTEGER PRIMARY KEY, owner TEXT, stat TEXT, before TEXT, after TEXT, made_at INTEGER);
      CREATE TABLE IF NOT EXISTS overture_rows (
        tx INTEGER, ty INTEGER, kind TEXT, data TEXT);
      CREATE INDEX IF NOT EXISTS overture_rows_tile ON overture_rows (tx, ty);
      CREATE TABLE IF NOT EXISTS overture_areas (
        name TEXT PRIMARY KEY, release TEXT, x0 INTEGER, y0 INTEGER, x1 INTEGER, y1 INTEGER,
        rows INTEGER, made TEXT);
      CREATE TABLE IF NOT EXISTS overture_extras (
        area TEXT, extra TEXT, release TEXT, rows INTEGER, made TEXT,
        PRIMARY KEY (area, extra)) WITHOUT ROWID;
    `);
    this.statements = {
      tile: this.db.prepare('SELECT data, fetched_at FROM tiles WHERE z = ? AND x = ? AND y = ?'),
      putTile: this.db.prepare('INSERT OR REPLACE INTO tiles VALUES (?, ?, ?, ?, ?)'),
      geocode: this.db.prepare('SELECT result FROM geocode WHERE query = ?'),
      putGeocode: this.db.prepare('INSERT OR REPLACE INTO geocode VALUES (?, ?, ?)'),
      entrances: this.db.prepare('SELECT result, fetched_at FROM entrances WHERE x = ? AND y = ?'),
      putEntrances: this.db.prepare('INSERT OR REPLACE INTO entrances VALUES (?, ?, ?, ?)'),
      canopy: this.db.prepare('SELECT result FROM canopy WHERE x = ? AND y = ?'),
      putCanopy: this.db.prepare('INSERT OR REPLACE INTO canopy VALUES (?, ?, ?, ?)'),
      player: this.db.prepare('SELECT vitals FROM players WHERE id = ?'),
      putPlayer: this.db.prepare('INSERT OR REPLACE INTO players VALUES (?, ?, ?)'),
      forgetPlayers: this.db.prepare('DELETE FROM players WHERE saved_at < ?'),
      tunedStats: this.db.prepare('SELECT owner, stat, value FROM tuned_stats'),
      putTunedStat: this.db.prepare('INSERT OR REPLACE INTO tuned_stats VALUES (?, ?, ?)'),
      dropTunedStat: this.db.prepare('DELETE FROM tuned_stats WHERE owner = ? AND stat = ?'),
      tuningChanges: this.db.prepare('SELECT * FROM tuning_changes ORDER BY id DESC LIMIT ?'),
      addTuningChange: this.db.prepare('INSERT INTO tuning_changes (owner, stat, before, after, made_at) VALUES (?, ?, ?, ?, ?)'),
      overture: this.db.prepare('SELECT kind, data FROM overture_rows WHERE tx = ? AND ty = ?'),
      area: this.db.prepare('SELECT * FROM overture_areas WHERE ? BETWEEN x0 AND x1 AND ? BETWEEN y0 AND y1 ORDER BY (x1 - x0) LIMIT 1'),
      areas: this.db.prepare('SELECT * FROM overture_areas ORDER BY name'),
      addRow: this.db.prepare('INSERT INTO overture_rows VALUES (?, ?, ?, ?)'),
      clearRows: this.db.prepare('DELETE FROM overture_rows WHERE tx BETWEEN ? AND ? AND ty BETWEEN ? AND ?'),
      clearKind: this.db.prepare('DELETE FROM overture_rows WHERE tx BETWEEN ? AND ? AND ty BETWEEN ? AND ? AND kind = ?'),
      extra: this.db.prepare('SELECT 1 FROM overture_extras WHERE area = ? AND extra = ?'),
      putExtra: this.db.prepare('INSERT OR REPLACE INTO overture_extras VALUES (?, ?, ?, ?, ?)'),
      areasWithout: this.db.prepare('SELECT * FROM overture_areas WHERE name NOT IN (SELECT area FROM overture_extras WHERE extra = ?) ORDER BY name'),
      putArea: this.db.prepare('INSERT OR REPLACE INTO overture_areas VALUES (?, ?, ?, ?, ?, ?, ?, ?)'),
    };
  }

  // { data: Buffer, fetchedAt } or null.
  tile(z, x, y) {
    const row = this.statements.tile.get(z, x, y);
    return row ? { data: Buffer.from(row.data), fetchedAt: row.fetched_at } : null;
  }

  putTile(z, x, y, data, fetchedAt = Date.now()) {
    this.statements.putTile.run(z, x, y, data, fetchedAt);
  }

  geocode(query) {
    const row = this.statements.geocode.get(query);
    return row ? JSON.parse(row.result) : null;
  }

  putGeocode(query, result) {
    this.statements.putGeocode.run(query, JSON.stringify(result), Date.now());
  }

  // { result, fetchedAt } or null.
  entrances(x, y) {
    const row = this.statements.entrances.get(x, y);
    return row ? { result: JSON.parse(row.result), fetchedAt: row.fetched_at } : null;
  }

  putEntrances(x, y, result) {
    this.statements.putEntrances.run(x, y, JSON.stringify(result), Date.now());
  }

  // A tile's tree canopy grid (see canopy.js), or null.
  canopy(x, y) {
    const row = this.statements.canopy.get(x, y);
    return row ? JSON.parse(row.result) : null;
  }

  putCanopy(x, y, result) {
    this.statements.putCanopy.run(x, y, JSON.stringify(result), Date.now());
  }

  // A player's { health, energy, thirst, hunger } as last saved, or null.
  player(id) {
    const row = this.statements.player.get(id);
    return row ? JSON.parse(row.vitals) : null;
  }

  putPlayer(id, vitals) {
    this.statements.putPlayer.run(id, JSON.stringify(vitals), Date.now());
  }

  // Drops players not seen since a time. Returns how many.
  forgetPlayers(before) {
    return Number(this.statements.forgetPlayers.run(before).changes);
  }

  // { id: { stat: value } }, only what was changed on the admin site.
  tunedStats() {
    const byOwner = {};
    for (const row of this.statements.tunedStats.all()) (byOwner[row.owner] ||= {})[row.stat] = JSON.parse(row.value);
    return byOwner;
  }

  // The last changes, newest first: [{ owner, stat, before, after, at }].
  tuningChanges(limit) {
    return this.statements.tuningChanges.all(limit).map((row) => ({
      owner: row.owner, stat: row.stat, before: JSON.parse(row.before), after: JSON.parse(row.after), at: row.made_at,
    }));
  }

  // Saves [{ owner, stat, before, after, isOriginal }] all at once. A value back
  // at its original is dropped rather than kept.
  tune(changes) {
    this.db.exec('BEGIN');
    try {
      for (const { owner, stat, before, after, isOriginal } of changes) {
        if (isOriginal) this.statements.dropTunedStat.run(owner, stat);
        else this.statements.putTunedStat.run(owner, stat, JSON.stringify(after));
        this.statements.addTuningChange.run(owner, stat, JSON.stringify(before), JSON.stringify(after), Date.now());
      }
      this.db.exec('COMMIT');
    } catch (error) {
      this.db.exec('ROLLBACK');
      throw error;
    }
  }

  // The Overture area holding a tile, or null when none has been made.
  overtureArea(x, y) {
    return this.statements.area.get(x, y) || null;
  }

  overtureAreas() {
    return this.statements.areas.all();
  }

  hasOvertureExtra(area, extra) {
    return Boolean(this.statements.extra.get(area, extra));
  }

  overtureAreasWithout(extra) {
    return this.statements.areasWithout.all(extra);
  }

  // [{ kind, row }] for a tile.
  overtureRows(x, y) {
    return this.statements.overture.all(x, y).map((r) => ({ kind: r.kind, row: JSON.parse(r.data) }));
  }

  // Replaces the rows in an area's tile range. `rows` is an async iterable of
  // { tx, ty, kind, data }. The area is listed only once all its rows are in.
  // `extras` names the later kinds of row that are among them.
  async replaceOvertureArea(area, rows, extras = [], batch = 20000) {
    const { x0, y0, x1, y1 } = area.tiles;
    this.db.exec('BEGIN');
    this.statements.clearRows.run(x0, x1, y0, y1);
    let count = 0;
    for await (const r of rows) {
      this.statements.addRow.run(r.tx, r.ty, r.kind, r.data);
      count += 1;
      if (count % batch === 0) {
        this.db.exec('COMMIT');
        this.db.exec('BEGIN');
      }
    }
    this.statements.putArea.run(area.name, area.release, x0, y0, x1, y1, count, new Date().toISOString());
    for (const extra of extras) this.statements.putExtra.run(area.name, extra, area.release, null, new Date().toISOString());
    this.db.exec('COMMIT');
    return count;
  }

  // Adds rows of one new kind to an area already stored, replacing only that
  // kind. The rows are gathered first and go in all at once.
  async addOvertureExtra(area, extra, kind, rows) {
    const { x0, y0, x1, y1 } = area.tiles;
    const all = [];
    for await (const r of rows) all.push(r);
    this.db.exec('BEGIN');
    try {
      this.statements.clearKind.run(x0, x1, y0, y1, kind);
      for (const r of all) this.statements.addRow.run(r.tx, r.ty, kind, r.data);
      this.statements.putExtra.run(area.name, extra, area.release, all.length, new Date().toISOString());
      this.db.exec('COMMIT');
    } catch (error) {
      this.db.exec('ROLLBACK');
      throw error;
    }
    return all.length;
  }

  // Moves the old file cache (cache/tiles, cache/geocode, cache/entrances) in, once.
  importFileCache(cacheDir) {
    let moved = 0;
    const tiles = path.join(cacheDir, 'tiles');
    for (const name of fs.existsSync(tiles) ? fs.readdirSync(tiles) : []) {
      const match = name.match(/^(\d+)_(\d+)_(\d+)\.pbf\.gz$/);
      if (!match) continue;
      const file = path.join(tiles, name);
      this.putTile(Number(match[1]), Number(match[2]), Number(match[3]), fs.readFileSync(file), fs.statSync(file).mtimeMs);
      fs.rmSync(file);
      moved += 1;
    }
    for (const dir of ['geocode', 'entrances', 'tiles']) {
      const full = path.join(cacheDir, dir);
      // Geocode files are named by a hash of the query, so they cannot be moved; they are refetched.
      if (fs.existsSync(full)) fs.rmSync(full, { recursive: true, force: true });
    }
    return moved;
  }
}

module.exports = { Store };
