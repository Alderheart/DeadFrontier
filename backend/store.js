// Everything the backend keeps, in one SQLite database (Node's built-in
// node:sqlite, so no packages). All reads and writes go through this file, so
// moving to another database later means changing only this file.
//
//   tiles           OpenFreeMap vector tiles, gzipped
//   geocode         address lookups
//   entrances       doors and single trees from Overpass, per tile
//   elevation       how high the land is, on a grid over each tile (elevation.js)
//   players         each player's health, energy, thirst and hunger, by the id
//                   their browser made up
//   games           worlds players share: seed and starting place (games.js)
//   game_tiles      which map data each game uses, by hash, for each part of a tile
//   map_parts       that data, gzipped, once however many games use it
//   tuned_stats     stats of weapons and zombies changed on the admin site, where
//                   they differ from guns.json and the like (tuning.js)
//   tuning_changes  every such change ever made
//   model_variations versions of models made on the admin site (variations.js)
//   building_details what was changed about single buildings in the game's admin menu
//                   (buildings.js), per tile, and building_changes, each change made
//   admin_keys      hashes of the keys that let a device do that (keys.js)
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
      CREATE TABLE IF NOT EXISTS tree_cover (
        x INTEGER, y INTEGER, result TEXT, fetched_at INTEGER,
        PRIMARY KEY (x, y)) WITHOUT ROWID;
      CREATE TABLE IF NOT EXISTS elevation (
        x INTEGER, y INTEGER, result TEXT, fetched_at INTEGER,
        PRIMARY KEY (x, y)) WITHOUT ROWID;
      CREATE TABLE IF NOT EXISTS players (
        id TEXT PRIMARY KEY, vitals TEXT, saved_at INTEGER) WITHOUT ROWID;
      CREATE TABLE IF NOT EXISTS games (
        id TEXT PRIMARY KEY, seed INTEGER, lat REAL, lon REAL, made_at INTEGER, seen_at INTEGER, next TEXT, ground REAL) WITHOUT ROWID;
      CREATE TABLE IF NOT EXISTS game_tiles (
        game TEXT, x INTEGER, y INTEGER, part TEXT, hash TEXT,
        PRIMARY KEY (game, x, y, part)) WITHOUT ROWID;
      CREATE TABLE IF NOT EXISTS map_parts (
        hash TEXT PRIMARY KEY, data BLOB);
      CREATE TABLE IF NOT EXISTS tuned_stats (
        owner TEXT, stat TEXT, value TEXT,
        PRIMARY KEY (owner, stat)) WITHOUT ROWID;
      CREATE TABLE IF NOT EXISTS tuning_changes (
        id INTEGER PRIMARY KEY, owner TEXT, stat TEXT, before TEXT, after TEXT, made_at INTEGER);
      CREATE TABLE IF NOT EXISTS model_variations (
        id TEXT PRIMARY KEY, data TEXT, made_at INTEGER) WITHOUT ROWID;
      CREATE TABLE IF NOT EXISTS building_details (
        tx INTEGER, ty INTEGER, lon REAL, lat REAL, data TEXT,
        PRIMARY KEY (tx, ty, lon, lat)) WITHOUT ROWID;
      CREATE TABLE IF NOT EXISTS building_changes (
        id INTEGER PRIMARY KEY, tx INTEGER, ty INTEGER, lon REAL, lat REAL,
        field TEXT, before TEXT, after TEXT, made_at INTEGER);
      CREATE INDEX IF NOT EXISTS building_changes_tile ON building_changes (tx, ty, made_at);
      CREATE TABLE IF NOT EXISTS admin_keys (
        hash TEXT PRIMARY KEY, made_at INTEGER) WITHOUT ROWID;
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
    // Added after the first games were stored.
    for (const [name, type] of [['next', 'TEXT'], ['ground', 'REAL']]) {
      if (!this.db.prepare('PRAGMA table_info(games)').all().some((column) => column.name === name)) {
        this.db.exec(`ALTER TABLE games ADD COLUMN ${name} ${type}`);
      }
    }
    // Accuracy was one number before it was split into standing and moving.
    this.db.exec(`
      UPDATE OR IGNORE tuned_stats SET stat = 'standing_accuracy' WHERE stat = 'accuracy';
      UPDATE tuning_changes SET stat = 'standing_accuracy' WHERE stat = 'accuracy';
    `);
    this.statements = {
      tile: this.db.prepare('SELECT data, fetched_at FROM tiles WHERE z = ? AND x = ? AND y = ?'),
      putTile: this.db.prepare('INSERT OR REPLACE INTO tiles VALUES (?, ?, ?, ?, ?)'),
      geocode: this.db.prepare('SELECT result FROM geocode WHERE query = ?'),
      putGeocode: this.db.prepare('INSERT OR REPLACE INTO geocode VALUES (?, ?, ?)'),
      entrances: this.db.prepare('SELECT result, fetched_at FROM entrances WHERE x = ? AND y = ?'),
      putEntrances: this.db.prepare('INSERT OR REPLACE INTO entrances VALUES (?, ?, ?, ?)'),
      canopy: this.db.prepare('SELECT result FROM tree_cover WHERE x = ? AND y = ?'),
      putCanopy: this.db.prepare('INSERT OR REPLACE INTO tree_cover VALUES (?, ?, ?, ?)'),
      elevation: this.db.prepare('SELECT result FROM elevation WHERE x = ? AND y = ?'),
      putElevation: this.db.prepare('INSERT OR REPLACE INTO elevation VALUES (?, ?, ?, ?)'),
      elevationGained: this.db.prepare(`SELECT 1 FROM (SELECT DISTINCT x, y FROM game_tiles WHERE game = ?) t
        JOIN elevation e ON e.x = t.x AND e.y = t.y
        WHERE json_extract(e.result, '$.available') = 1 AND NOT EXISTS (
          SELECT 1 FROM game_tiles g WHERE g.game = ? AND g.x = t.x AND g.y = t.y AND g.part = 'elevation' AND g.hash IS NOT NULL)
        LIMIT 1`),
      player: this.db.prepare('SELECT vitals FROM players WHERE id = ?'),
      putPlayer: this.db.prepare('INSERT OR REPLACE INTO players VALUES (?, ?, ?)'),
      forgetPlayers: this.db.prepare('DELETE FROM players WHERE saved_at < ?'),
      game: this.db.prepare('SELECT id, seed, lat, lon, ground, made_at FROM games WHERE id = ?'),
      putGame: this.db.prepare('INSERT INTO games (id, seed, lat, lon, ground, made_at, seen_at) VALUES (?, ?, ?, ?, ?, ?, ?)'),
      nextGame: this.db.prepare('SELECT next FROM games WHERE id = ?'),
      setNextGame: this.db.prepare('UPDATE games SET next = ? WHERE id = ? AND next IS NULL'),
      sawGame: this.db.prepare('UPDATE games SET seen_at = ? WHERE id = ?'),
      copyGameTiles: this.db.prepare('INSERT INTO game_tiles SELECT ?, x, y, part, hash FROM game_tiles WHERE game = ?'),
      gameTile: this.db.prepare('SELECT part, hash FROM game_tiles WHERE game = ? AND x = ? AND y = ?'),
      putGameTile: this.db.prepare('INSERT INTO game_tiles VALUES (?, ?, ?, ?, ?)'),
      mapPart: this.db.prepare('SELECT data FROM map_parts WHERE hash = ?'),
      putMapPart: this.db.prepare('INSERT OR IGNORE INTO map_parts VALUES (?, ?)'),
      forgetGames: this.db.prepare('DELETE FROM games WHERE seen_at < ?'),
      dropGameTiles: this.db.prepare('DELETE FROM game_tiles WHERE game NOT IN (SELECT id FROM games)'),
      dropMapParts: this.db.prepare('DELETE FROM map_parts WHERE hash NOT IN (SELECT hash FROM game_tiles WHERE hash IS NOT NULL)'),
      tunedStats: this.db.prepare('SELECT owner, stat, value FROM tuned_stats'),
      putTunedStat: this.db.prepare('INSERT OR REPLACE INTO tuned_stats VALUES (?, ?, ?)'),
      dropTunedStat: this.db.prepare('DELETE FROM tuned_stats WHERE owner = ? AND stat = ?'),
      tuningChanges: this.db.prepare('SELECT * FROM tuning_changes ORDER BY id DESC LIMIT ?'),
      addTuningChange: this.db.prepare('INSERT INTO tuning_changes (owner, stat, before, after, made_at) VALUES (?, ?, ?, ?, ?)'),
      variations: this.db.prepare('SELECT id, data FROM model_variations ORDER BY made_at, id'),
      putVariation: this.db.prepare('INSERT INTO model_variations VALUES (?, ?, ?) ON CONFLICT (id) DO UPDATE SET data = excluded.data'),
      dropVariation: this.db.prepare('DELETE FROM model_variations WHERE id = ?'),
      buildingDetails: this.db.prepare('SELECT lon, lat, data FROM building_details WHERE tx = ? AND ty = ?'),
      buildingTiles: this.db.prepare('SELECT DISTINCT tx, ty FROM building_details'),
      putBuildingDetails: this.db.prepare('INSERT OR REPLACE INTO building_details VALUES (?, ?, ?, ?, ?)'),
      dropBuildingDetails: this.db.prepare('DELETE FROM building_details WHERE tx = ? AND ty = ? AND lon = ? AND lat = ?'),
      addBuildingChange: this.db.prepare('INSERT INTO building_changes (tx, ty, lon, lat, field, before, after, made_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)'),
      buildingChangesInGame: this.db.prepare(`SELECT DISTINCT c.field FROM game_tiles g JOIN building_changes c ON c.tx = g.x AND c.ty = g.y
        WHERE g.game = ? AND g.part = 'tile' AND c.made_at >= ?`),
      adminKey: this.db.prepare('SELECT 1 FROM admin_keys WHERE hash = ?'),
      putAdminKey: this.db.prepare('INSERT INTO admin_keys VALUES (?, ?)'),
      countAdminKeys: this.db.prepare('SELECT count(*) AS n FROM admin_keys'),
      dropAdminKeys: this.db.prepare('DELETE FROM admin_keys'),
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

  // A tile's grid of heights (see elevation.js), or null.
  elevation(x, y) {
    const row = this.statements.elevation.get(x, y);
    return row ? JSON.parse(row.result) : null;
  }

  putElevation(x, y, result) {
    this.statements.putElevation.run(x, y, JSON.stringify(result), Date.now());
  }

  // True when heights are kept now for a tile that a game got without them.
  elevationGainedIn(game) {
    return Boolean(this.statements.elevationGained.get(game, game));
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

  // { id, seed, lat, lon, ground, made_at } or null.
  game(id) {
    const row = this.statements.game.get(id);
    return row ? { ...row } : null;
  }

  // Adds a game, with the same map data as another one if given.
  putGame({ id, seed, lat, lon, ground = null }, mapFrom = null) {
    this.together(() => {
      this.statements.putGame.run(id, seed, lat, lon, ground, Date.now(), Date.now());
      if (mapFrom) this.statements.copyGameTiles.run(id, mapFrom);
    });
  }

  // The game that everyone in this one went on to, or null.
  nextGame(id) {
    return this.statements.nextGame.get(id)?.next ?? null;
  }

  // Only the first time counts, so that a group is never sent two ways.
  setNextGame(id, next) {
    this.statements.setNextGame.run(next, id);
  }

  sawGame(id) {
    this.statements.sawGame.run(Date.now(), id);
  }

  // The hash of each part of a tile in a game, or null when it is not fixed yet.
  gameTile(game, x, y) {
    const rows = this.statements.gameTile.all(game, x, y);
    return rows.length ? Object.fromEntries(rows.map((row) => [row.part, row.hash])) : null;
  }

  // `parts` is { name: hash or null }, `data` the [{ hash, data }] behind them.
  putGameTile(game, x, y, parts, data) {
    this.together(() => {
      for (const part of data) this.statements.putMapPart.run(part.hash, part.data);
      for (const [name, hash] of Object.entries(parts)) this.statements.putGameTile.run(game, x, y, name, hash);
    });
  }

  // Adds one part by itself, unless it is there. `data` makes what is behind it.
  putMapPart(hash, data) {
    if (!this.statements.mapPart.get(hash)) this.statements.putMapPart.run(hash, data());
  }

  mapPart(hash) {
    const row = this.statements.mapPart.get(hash);
    return row ? Buffer.from(row.data) : null;
  }

  // Drops games not seen since a time, and the map data only they used. Returns how many.
  forgetGames(before) {
    return this.together(() => {
      const gone = Number(this.statements.forgetGames.run(before).changes);
      if (gone) {
        this.statements.dropGameTiles.run();
        this.statements.dropMapParts.run();
      }
      return gone;
    });
  }

  // Runs several writes so that all of them happen or none. A savepoint, unlike BEGIN,
  // also works while replaceOvertureArea() is partway through its own.
  together(writes) {
    this.db.exec('SAVEPOINT together');
    try {
      const result = writes();
      this.db.exec('RELEASE together');
      return result;
    } catch (error) {
      this.db.exec('ROLLBACK TO together');
      this.db.exec('RELEASE together');
      throw error;
    }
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

  // Every version of a model made on the admin site, oldest first: [{ id, ...data }].
  variations() {
    return this.statements.variations.all().map((row) => ({ id: row.id, ...JSON.parse(row.data) }));
  }

  // Adds one, or replaces it and leaves it in its place in the list.
  putVariation(id, data) {
    this.statements.putVariation.run(id, JSON.stringify(data), Date.now());
  }

  dropVariation(id) {
    return this.statements.dropVariation.run(id).changes > 0;
  }

  // [{ at: [lon, lat], details }] for a tile.
  buildingDetails(x, y) {
    return this.statements.buildingDetails.all(x, y).map((row) => ({ at: [row.lon, row.lat], details: JSON.parse(row.data) }));
  }

  // [[x, y]] of every tile with such a building.
  buildingTiles() {
    return this.statements.buildingTiles.all().map((row) => [row.tx, row.ty]);
  }

  // Keeps a building's details, or drops them when there are none left. `changes` is
  // [{ field, before, after }].
  putBuildingDetails(x, y, [lon, lat], details, changes) {
    this.together(() => {
      if (Object.keys(details).length) this.statements.putBuildingDetails.run(x, y, lon, lat, JSON.stringify(details));
      else this.statements.dropBuildingDetails.run(x, y, lon, lat);
      for (const { field, before, after } of changes) {
        this.statements.addBuildingChange.run(x, y, lon, lat, field, JSON.stringify(before), JSON.stringify(after), Date.now());
      }
    });
  }

  // The fields changed of any building on a game's map, since the game was made.
  buildingChangesInGame({ id, made_at }) {
    return this.statements.buildingChangesInGame.all(id, made_at).map((row) => row.field);
  }

  hasAdminKey(hash) {
    return Boolean(this.statements.adminKey.get(hash));
  }

  putAdminKey(hash) {
    this.statements.putAdminKey.run(hash, Date.now());
  }

  countAdminKeys() {
    return Number(this.statements.countAdminKeys.get().n);
  }

  dropAdminKeys() {
    this.statements.dropAdminKeys.run();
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
