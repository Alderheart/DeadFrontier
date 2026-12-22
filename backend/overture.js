// Overture Maps extracts: building types, heights and floor counts, fences
// and walls, and businesses, on top of the OpenStreetMap tiles.
//
// DuckDB reads Overture's files straight from its public bucket, for an area,
// and the rows go into the SQLite store (store.js), one row per building,
// fence or place, keyed by zoom 14 tile. Regions listed in
// overture-regions.json are fetched ahead of time (tools/overture-preload.js).
// Anywhere else, the first request for a tile starts a fetch of the 4 x 4
// tiles around it in the background; until then the game does without.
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

function extractSql(release, area, tiles, outFile, tempDir, memory) {
  const s3 = `s3://overturemaps-us-west-2/release/${release}`;
  const box = `bbox.xmin < ${area.east} AND bbox.xmax > ${area.west} AND bbox.ymin < ${area.north} AND bbox.ymax > ${area.south}`;
  const inTiles = `tx BETWEEN ${tiles.x0} AND ${tiles.x1} AND ty BETWEEN ${tiles.y0} AND ${tiles.y1}`;
  const quote = (text) => `'${text.replace(/'/g, "''")}'`;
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
  SELECT * FROM (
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

// Fetches an area (west, south, east, north in degrees) from Overture into the store.
async function importArea(store, cacheDir, name, area, options = {}) {
  const tempDir = path.join(cacheDir, 'overture-tmp');
  fs.mkdirSync(tempDir, { recursive: true });
  const release = options.release || (await latestRelease());
  const [x0, y0] = tileOf(area.west, area.north);
  const [x1, y1] = tileOf(area.east, area.south);
  const tiles = options.tiles || { x0, y0, x1, y1 };
  const raw = path.join(tempDir, `${name}.raw.ndjson`);
  try {
    await runDuckdb(extractSql(release, area, tiles, raw, tempDir, options.memory || '600MB'), options.logFile);
    const rows = await store.replaceOvertureArea({ name, release, tiles }, rowsOf(raw));
    return { name, release, tiles, rows };
  } finally {
    fs.rmSync(raw, { force: true });
  }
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

  // { available, buildings, fences, places } for a tile. Not available while
  // its area is still being fetched.
  tile(x, y) {
    const area = this.store.overtureArea(x, y);
    if (!area) {
      this.fetchBlock(x, y);
      return { available: false, buildings: [], fences: [], places: [] };
    }
    const result = { available: true, release: area.release, buildings: [], fences: [], places: [] };
    const lists = { b: result.buildings, f: result.fences, p: result.places };
    for (const { kind, row } of this.store.overtureRows(x, y)) lists[kind]?.push(row);
    return result;
  }

  // Starts fetching the block of tiles around one, one block at a time.
  fetchBlock(x, y) {
    const bx = Math.floor(x / BLOCK) * BLOCK;
    const by = Math.floor(y / BLOCK) * BLOCK;
    const name = `block_${ZOOM}_${bx}_${by}`;
    if (this.jobs.has(name) || (this.failedUntil.get(name) || 0) > Date.now()) return;
    const tiles = { x0: bx, y0: by, x1: bx + BLOCK - 1, y1: by + BLOCK - 1 };
    const nw = tileBounds(tiles.x0, tiles.y0);
    const se = tileBounds(tiles.x1, tiles.y1);
    this.jobs.set(name, { area: { west: nw.west, north: nw.north, east: se.east, south: se.south }, tiles });
    this.queue.push(name);
    this.next();
  }

  async next() {
    if (this.running || !this.queue.length) return;
    this.running = true;
    const name = this.queue.shift();
    const job = this.jobs.get(name);
    const started = Date.now();
    try {
      const done = await importArea(this.store, this.cacheDir, name, job.area, { tiles: job.tiles, memory: '500MB' });
      this.log.log(`Overture ${name}: ${done.rows} rows in ${Math.round((Date.now() - started) / 1000)} s`);
    } catch (error) {
      this.log.warn(`Overture ${name} failed:`, error.message);
      this.failedUntil.set(name, Date.now() + 30 * 60 * 1000);
    }
    this.jobs.delete(name);
    this.running = false;
    this.next();
  }
}

module.exports = { Overture, importArea, latestRelease, tileOf, tileBounds };
