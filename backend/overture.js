// Overture Maps extracts: building types, heights and floor counts, fences
// and walls, businesses, and street objects such as traffic lights, on top of
// the OpenStreetMap tiles.
//
// DuckDB reads Overture's files straight from its public bucket, for an area,
// and the rows go into the SQLite store (store.js), one row per building,
// fence or place, keyed by zoom 14 tile. Regions listed in
// overture-regions.json are fetched ahead of time (tools/overture-preload.js).
// Anywhere else, the first request for a tile starts a fetch of the 4 x 4
// tiles around it in the background; until then the game does without.
//
// Street objects and facades (what a few buildings are made of outside) came
// later than the rest. Areas stored without them keep working, and get them
// added in the background, one area at a time. EXTRAS lists them.
//
// Overture data is (c) Overture Maps Foundation and its contributors. It mixes
// ODbL (OpenStreetMap) with CDLA-Permissive and public domain sources.

'use strict';
const fs = require('node:fs');
const path = require('node:path');
const readline = require('node:readline');
const { spawn } = require('node:child_process');

const ZOOM = 14;
const BUCKET = 'https://overturemaps-us-west-2.s3.us-west-2.amazonaws.com';
const DUCKDB = process.env.DUCKDB || path.join(process.env.HOME || '/home/ubuntu', '.local/bin/duckdb');
// Areas fetched on demand: blocks of BLOCK x BLOCK tiles.
const BLOCK = 4;
const FENCE_CLASSES = ['fence', 'wall', 'hedge'];
const STREET_CLASSES = ['traffic_signals', 'stop', 'crossing', 'street_lamp', 'bus_stop', 'fire_hydrant', 'bench', 'post_box'];
// What was added since the first areas were stored: by the name it goes by in the
// store's list of what each area has, the kind of its rows and how to get them.
const EXTRAS = {
  street: { kind: 's', select: streetSelect },
  facades: { kind: 'm', select: facadeSelect },
};
const RETRY_MS = 30 * 60 * 1000;

function tileOf(lon, lat) {
  const n = 1 << ZOOM;
  const rad = (lat * Math.PI) / 180;
  return [Math.floor(((lon + 180) / 360) * n), Math.floor(((1 - Math.asinh(Math.tan(rad)) / Math.PI) / 2) * n)];
}

function tileBounds(x, y) {
  const n = 1 << ZOOM;
  const lon = (i) => (i / n) * 360 - 180;
  const lat = (j) => (Math.atan(Math.sinh(Math.PI * (1 - (2 * j) / n))) * 180) / Math.PI;
  return { south: lat(y + 1), west: lon(x), north: lat(y), east: lon(x + 1) };
}

// The newest release, like "2026-12-16.0".
async function latestRelease() {
  const reply = await fetch(`${BUCKET}/?list-type=2&prefix=release/&delimiter=/`, { signal: AbortSignal.timeout(15000) });
  const releases = [...(await reply.text()).matchAll(/<Prefix>release\/([^/<]+)\/<\/Prefix>/g)].map((m) => m[1]).sort();
  if (!releases.length) throw new Error('no Overture releases listed');
  return releases[releases.length - 1];
}

const quote = (text) => `'${text.replace(/'/g, "''")}'`;
const s3Path = (release) => `s3://overturemaps-us-west-2/release/${release}`;
const inBox = (area) => `bbox.xmin < ${area.east} AND bbox.xmax > ${area.west} AND bbox.ymin < ${area.north} AND bbox.ymax > ${area.south}`;

// Street objects, with the tags that say how each one looks: a crossing's
// markings, which arms of a junction stop, and what a bus stop has.
function streetSelect(release, area) {
  const tag = (name) => `map_extract(source_tags, ${quote(name)})[1]`;
  return `
    SELECT tx(ST_X(ST_Centroid(geometry))) AS tx, ty(ST_Y(ST_Centroid(geometry))) AS ty, 's' AS k,
      [round(ST_X(ST_Centroid(geometry)), 6), round(ST_Y(ST_Centroid(geometry)), 6)] AS c, class AS cl,
      CASE WHEN class = 'crossing' THEN coalesce(${tag('crossing:markings')}, ${tag('crossing')}) END AS mk,
      CASE WHEN class = 'stop' THEN ${tag('stop')} END AS stop,
      CASE WHEN class = 'bus_stop' AND ${tag('shelter')} = 'yes' THEN 1 END AS sh,
      CASE WHEN class = 'bus_stop' AND ${tag('bench')} = 'yes' THEN 1 END AS bn,
      CASE WHEN class = 'bench' THEN TRY_CAST(${tag('direction')} AS DOUBLE) END AS dir
    FROM read_parquet('${s3Path(release)}/theme=base/type=infrastructure/*')
    WHERE ${inBox(area)} AND class IN (${STREET_CLASSES.map(quote).join(', ')})
      AND NOT (class = 'crossing' AND (coalesce(${tag('crossing')}, '') = 'unmarked' OR coalesce(${tag('crossing:markings')}, '') = 'no'))`;
}

// What buildings are made of outside. The map knows it of about one in 3,000.
function facadeSelect(release, area) {
  return `
    SELECT tx(ST_X(ST_Centroid(geometry))) AS tx, ty(ST_Y(ST_Centroid(geometry))) AS ty, 'm' AS k,
      [round(ST_X(ST_Centroid(geometry)), 6), round(ST_Y(ST_Centroid(geometry)), 6)] AS c, facade_material AS mt
    FROM read_parquet('${s3Path(release)}/theme=buildings/type=building/*')
    WHERE ${inBox(area)} AND facade_material IS NOT NULL AND NOT coalesce(is_underground, false)`;
}

// Everything there is about an area, or with `extra` only that one of EXTRAS.
function extractSql(release, area, tiles, outFile, tempDir, memory, extra) {
  const s3 = s3Path(release);
  const box = inBox(area);
  const inTiles = `tx BETWEEN ${tiles.x0} AND ${tiles.x1} AND ty BETWEEN ${tiles.y0} AND ${tiles.y1}`;
  return `
LOAD spatial; LOAD httpfs;
SET s3_region = 'us-west-2';
SET memory_limit = '${memory}';
SET threads = 2;
SET preserve_insertion_order = false;
SET temp_directory = ${quote(tempDir)};
CREATE MACRO tx(lon) AS floor((lon + 180) / 360 * ${1 << ZOOM})::INT;
CREATE MACRO ty(lat) AS floor((1 - ln(tan(radians(lat)) + 1 / cos(radians(lat))) / pi()) / 2 * ${1 << ZOOM})::INT;
COPY (
  SELECT * FROM (${extra ? '' : `
    SELECT tx(ST_X(c)) AS tx, ty(ST_Y(c)) AS ty, 'b' AS k,
      [round(ST_X(c), 6), round(ST_Y(c), 6)] AS c, round(height, 1) AS h, num_floors AS f,
      class AS cl, subtype AS st, osm AS o,
      CASE WHEN osm THEN NULL ELSE ST_AsGeoJSON(ST_SimplifyPreserveTopology(geometry, 0.000002))::JSON END AS g
    FROM (
      SELECT ST_Centroid(geometry) AS c, geometry, height, num_floors, class, subtype,
        coalesce(list_filter(sources, lambda s: s.property = '')[1].dataset = 'OpenStreetMap', false) AS osm
      FROM read_parquet('${s3}/theme=buildings/type=building/*')
      WHERE ${box} AND NOT coalesce(is_underground, false)
    )
    UNION ALL BY NAME
    SELECT tx(ST_X(ST_Centroid(geometry))) AS tx, ty(ST_Y(ST_Centroid(geometry))) AS ty, 'f' AS k,
      class AS cl, ST_AsGeoJSON(geometry)::JSON AS g
    FROM read_parquet('${s3}/theme=base/type=infrastructure/*')
    WHERE ${box} AND class IN (${FENCE_CLASSES.map(quote).join(', ')})
      AND ST_GeometryType(geometry) IN ('LINESTRING', 'MULTILINESTRING', 'POLYGON')
    UNION ALL BY NAME
    SELECT tx(ST_X(geometry)) AS tx, ty(ST_Y(geometry)) AS ty, 'p' AS k,
      [round(ST_X(geometry), 6), round(ST_Y(geometry), 6)] AS c, basic_category AS cl,
      taxonomy.hierarchy[1] AS st, names."primary" AS n
    FROM read_parquet('${s3}/theme=places/type=place/*')
    WHERE ${box} AND confidence >= 0.5 AND coalesce(operating_status, 'open') = 'open'
    UNION ALL BY NAME`}${(extra ? [EXTRAS[extra]] : Object.values(EXTRAS)).map(({ select }) => select(release, area)).join('\n    UNION ALL BY NAME')}
  )
  WHERE ${inTiles}
) TO ${quote(outFile)} (FORMAT json);
`;
}

// Runs DuckDB on a script. Resolves when it is done; rejects with its error.
function runDuckdb(sql, logFile) {
  return new Promise((resolve, reject) => {
    const child = spawn(DUCKDB, ['-no-agent', '-batch'], { stdio: ['pipe', 'ignore', 'pipe'] });
    let errors = '';
    child.stderr.on('data', (chunk) => {
      errors += chunk;
      if (logFile) fs.appendFileSync(logFile, chunk);
    });
    child.on('error', reject);
    child.on('close', (code) => (code === 0 && !/^Error|\nError/.test(errors) ? resolve() : reject(new Error(errors.trim().split('\n').slice(-3).join(' ') || `duckdb exited ${code}`))));
    child.stdin.end(sql);
  });
}

// Reads DuckDB's output as rows for the store, without empty fields.
async function* rowsOf(rawFile) {
  const lines = readline.createInterface({ input: fs.createReadStream(rawFile), crlfDelay: Infinity });
  for await (const line of lines) {
    if (!line.trim()) continue;
    const row = JSON.parse(line);
    const { tx, ty, k } = row;
    delete row.tx;
    delete row.ty;
    delete row.k;
    for (const name of Object.keys(row)) if (row[name] === null || row[name] === false) delete row[name];
    yield { tx, ty, kind: k, data: JSON.stringify(row) };
  }
}

// Fetches an area (west, south, east, north in degrees) from Overture into the
// store. With `extra`, adds that one of EXTRAS to an area already there and
// leaves its other rows alone.
async function importArea(store, cacheDir, name, area, options = {}) {
  const tempDir = path.join(cacheDir, 'overture-tmp');
  fs.mkdirSync(tempDir, { recursive: true });
  const release = options.release || (await latestRelease());
  const [x0, y0] = tileOf(area.west, area.north);
  const [x1, y1] = tileOf(area.east, area.south);
  const tiles = options.tiles || { x0, y0, x1, y1 };
  const raw = path.join(tempDir, `${name}${options.extra ? `.${options.extra}` : ''}.raw.ndjson`);
  try {
    await runDuckdb(extractSql(release, area, tiles, raw, tempDir, options.memory || '600MB', options.extra), options.logFile);
    const rows = options.extra
      ? await store.addOvertureExtra({ name, release, tiles }, options.extra, EXTRAS[options.extra].kind, rowsOf(raw))
      : await store.replaceOvertureArea({ name, release, tiles }, rowsOf(raw), Object.keys(EXTRAS));
    return { name, release, tiles, rows };
  } finally {
    fs.rmSync(raw, { force: true });
  }
}

function areaOf(tiles) {
  const nw = tileBounds(tiles.x0, tiles.y0);
  const se = tileBounds(tiles.x1, tiles.y1);
  return { west: nw.west, north: nw.north, east: se.east, south: se.south };
}

// Serves Overture rows per tile, and fetches areas nobody has visited yet.
class Overture {
  constructor(store, cacheDir, log = console) {
    this.store = store;
    this.cacheDir = cacheDir;
    this.log = log;
    this.jobs = new Map();
    this.queue = [];
    this.running = false;
    this.failedUntil = new Map();
  }

  // { available, buildings, fences, places, street, facades } for a tile. Not available
  // while its area is still being fetched.
  tile(x, y) {
    const area = this.store.overtureArea(x, y);
    if (!area) {
      this.fetchBlock(x, y);
      return { available: false, buildings: [], fences: [], places: [], street: [], facades: [] };
    }
    for (const extra of Object.keys(EXTRAS)) if (!this.store.hasOvertureExtra(area.name, extra)) this.fetchExtra(area, extra, true);
    const result = { available: true, release: area.release, buildings: [], fences: [], places: [], street: [], facades: [] };
    const lists = { b: result.buildings, f: result.fences, p: result.places, s: result.street, m: result.facades };
    for (const { kind, row } of this.store.overtureRows(x, y)) lists[kind]?.push(row);
    return result;
  }

  // Starts fetching the block of tiles around one, one block at a time.
  fetchBlock(x, y) {
    const bx = Math.floor(x / BLOCK) * BLOCK;
    const by = Math.floor(y / BLOCK) * BLOCK;
    const tiles = { x0: bx, y0: by, x1: bx + BLOCK - 1, y1: by + BLOCK - 1 };
    // Before any extras waiting, since a player has nothing here yet.
    this.add(`block_${ZOOM}_${bx}_${by}`, { tiles }, true);
  }

  // Adds one of EXTRAS to a stored area that lacks it. Areas someone is
  // playing in go first.
  fetchExtra(area, extra, first = false) {
    const { x0, y0, x1, y1 } = area;
    this.add(`${area.name}+${extra}`, { area: area.name, tiles: { x0, y0, x1, y1 }, extra }, first);
  }

  // Queues every stored area that still lacks an extra.
  addMissing() {
    for (const extra of Object.keys(EXTRAS)) {
      const missing = this.store.overtureAreasWithout(extra);
      if (missing.length) this.log.log(`Overture: adding ${extra} to ${missing.length} stored areas`);
      for (const area of missing) this.fetchExtra(area, extra);
    }
  }

  add(name, job, first) {
    if ((this.failedUntil.get(name) || 0) > Date.now()) return;
    if (this.jobs.has(name)) {
      const at = this.queue.indexOf(name);
      if (!first || at < 0) return;
      this.queue.splice(at, 1);
    }
    this.jobs.set(name, job);
    if (first) this.queue.unshift(name);
    else this.queue.push(name);
    this.next();
  }

  async next() {
    if (this.running || !this.queue.length) return;
    this.running = true;
    const name = this.queue.shift();
    const job = this.jobs.get(name);
    const started = Date.now();
    try {
      const done = await importArea(this.store, this.cacheDir, job.area || name, areaOf(job.tiles), { tiles: job.tiles, memory: '500MB', extra: job.extra });
      this.log.log(`Overture ${name}: ${done.rows} rows in ${Math.round((Date.now() - started) / 1000)} s`);
    } catch (error) {
      this.log.warn(`Overture ${name} failed:`, error.message);
      this.failedUntil.set(name, Date.now() + RETRY_MS);
      // Missing blocks are asked for again by players. Stored areas may not be.
      if (job.extra) setTimeout(() => this.add(name, job, false), RETRY_MS + 1000).unref();
    }
    this.jobs.delete(name);
    this.running = false;
    this.next();
  }
}

module.exports = { Overture, importArea, latestRelease, runDuckdb, s3Path, inBox, tileOf, tileBounds };
