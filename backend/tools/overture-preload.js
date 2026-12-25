#!/usr/bin/env node
// Fetches the regions in overture-regions.json from Overture into the store.
// Slow (tens of minutes a state) and network heavy; run it in the background:
//
//   node tools/overture-preload.js            # every region, skipping pieces already fetched
//   node tools/overture-preload.js tennessee  # just these, fetched again
//
// Uses DuckDB (DUCKDB, default ~/.local/bin/duckdb) and CACHE_DIR like the server.
'use strict';
const path = require('node:path');
const { Store } = require('../store');
const { importArea, latestRelease, tileOf, tileBounds } = require('../overture');

const CACHE = path.resolve(process.env.CACHE_DIR || path.join(__dirname, '..', 'cache'));

// Regions are fetched in squares of this many tiles a side, so DuckDB stays
// within the memory a small server has, and an interrupted preload resumes.
const PIECE = 48;

async function main() {
  const wanted = process.argv.slice(2);
  const { regions } = require('../overture-regions.json');
  const store = new Store(path.join(CACHE, 'backend.sqlite'));
  const have = new Set(store.overtureAreas().map((a) => a.name));
  const release = await latestRelease();
  for (const region of regions) {
    if (wanted.length && !wanted.includes(region.name)) continue;
    const [x0, y0] = tileOf(region.west, region.north);
    const [x1, y1] = tileOf(region.east, region.south);
    const pieces = [];
    for (let px = x0; px <= x1; px += PIECE) {
      for (let py = y0; py <= y1; py += PIECE) {
        pieces.push({ x0: px, y0: py, x1: Math.min(px + PIECE - 1, x1), y1: Math.min(py + PIECE - 1, y1) });
      }
    }
    console.log(`${region.name}: ${pieces.length} pieces from Overture ${release}`);
    let n = 0;
    for (const tiles of pieces) {
      n += 1;
      const name = `${region.name}_${tiles.x0}_${tiles.y0}`;
      if (have.has(name) && !wanted.length) continue;
      const nw = tileBounds(tiles.x0, tiles.y0);
      const se = tileBounds(tiles.x1, tiles.y1);
      const area = { west: nw.west, north: nw.north, east: se.east, south: se.south };
      const started = Date.now();
      const done = await importArea(store, CACHE, name, area, {
        release,
        tiles,
        memory: process.env.DUCKDB_MEMORY || '900MB',
        logFile: path.join(CACHE, 'overture-preload.log'),
      });
      console.log(`${region.name} ${n}/${pieces.length}: ${done.rows} rows in ${Math.round((Date.now() - started) / 1000)} s`);
    }
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
