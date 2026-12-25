// Elevation: how high the land is, from the US Geological Survey's 3D Elevation
// Program (3DEP; public domain). It covers the United States and its territories.
// For each zoom-14 tile the backend asks 3DEP's image service for a GRID x GRID
// lattice of heights, in one request, and keeps it.
//
//   { available, grid, values: [row by row, north first, west to east] }
//
// The first and last rows and columns lie exactly on the tile's edges, so two tiles
// side by side hold the same heights along the edge they share, and the land joins up.
// Rows are even in the tile's own (Mercator) space, like the game's map. The values
// are centimeters above sea level, each but the first as its difference from the one
// before, which packs to a third of the size.
//
// The game lays the ground over these (see Terrain in the frontend).
'use strict';

const SERVICE = 'https://elevation.nationalmap.gov/arcgis/rest/services/3DEPElevation/ImageServer/exportImage';
// 128 steps across a tile: about 15 m at 40 degrees north, and 3DEP's own grid is 10 m
// in most places. Finer would be four times the data for bumps nobody walks over.
const GRID = 129;
// The service can take a quarter of a minute over a tile it has not been asked for
// lately. Nobody waits that long for it: a game goes without the heights that are not
// there in time (see Games and at()), and a later one finds them kept.
const TIMEOUT_MS = 60000;
// After a failure, wait this long before asking again.
const RETRY_MS = 60 * 1000;
// Tiles outside this box are not asked for. It holds Alaska, Hawaii and Puerto Rico;
// what 3DEP lacks inside it comes back marked as no data.
const COVERED = { west: -180, east: -64, south: 17, north: 72 };
// Web Mercator, which both the tiles and the service use.
const HALF_WORLD = Math.PI * 6378137;
const ZOOM = 14;
// Heights outside these are a mistake in the data, not land.
const LOWEST = -500;
const HIGHEST = 7000;

class Elevation {
  constructor(store, tileBounds, { log = console, fetcher = fetch } = {}) {
    this.store = store;
    this.tileBounds = tileBounds;
    this.log = log;
    this.fetcher = fetcher;
    this.inFlight = new Map();
    this.downUntil = 0;
  }

  async tile(x, y) {
    const kept = this.store.elevation(x, y);
    if (kept) return kept;
    if (Date.now() < this.downUntil) return { available: false };
    const key = `${x}/${y}`;
    if (!this.inFlight.has(key)) {
      this.inFlight.set(key, this.fetch(x, y).finally(() => this.inFlight.delete(key)));
    }
    return this.inFlight.get(key);
  }

  // Meters above sea level at a place, or null when that is not known within `wait` ms.
  async at(lat, lon, wait = 4000) {
    const n = 1 << ZOOM;
    const column = ((lon + 180) / 360) * n;
    const row = ((1 - Math.asinh(Math.tan((lat * Math.PI) / 180)) / Math.PI) / 2) * n;
    let timer;
    const late = new Promise((resolve) => { timer = setTimeout(resolve, wait, null); });
    const found = await Promise.race([this.tile(Math.floor(column), Math.floor(row)).catch(() => null), late]);
    clearTimeout(timer);
    if (!found?.available) return null;
    return heightIn(found, column - Math.floor(column), row - Math.floor(row));
  }

  async fetch(x, y) {
    const b = this.tileBounds(x, y);
    if (b.east < COVERED.west || b.west > COVERED.east || b.north < COVERED.south || b.south > COVERED.north) {
      const none = { available: false };
      this.store.putElevation(x, y, none);
      return none;
    }
    const size = (2 * HALF_WORLD) / (1 << ZOOM);
    const west = -HALF_WORLD + x * size;
    const north = HALF_WORLD - y * size;
    // The service gives the height at the middle of each pixel. Half a step more on every
    // side puts those middles on the lattice, with the outer ones on the tile's edges.
    const half = size / (GRID - 1) / 2;
    const query = new URLSearchParams({
      bbox: [west - half, north - size - half, west + size + half, north + half].join(','),
      bboxSR: '3857',
      imageSR: '3857',
      size: `${GRID},${GRID}`,
      format: 'bsq',
      pixelType: 'F32',
      interpolation: 'RSP_BilinearInterpolation',
      f: 'image',
    });
    try {
      const reply = await this.fetcher(`${SERVICE}?${query}`, { signal: AbortSignal.timeout(TIMEOUT_MS) });
      if (!reply.ok) throw new Error(`HTTP ${reply.status}`);
      const result = pack(read(Buffer.from(await reply.arrayBuffer())));
      this.store.putElevation(x, y, result);
      return result;
    } catch (error) {
      this.log.warn(`Elevation failed for ${x},${y}:`, error.message);
      this.downUntil = Date.now() + RETRY_MS;
      return { available: false };
    }
  }
}

// The heights in the service's answer, in meters, with NaN where it has none. The answer
// is every height as a 32-bit float, then a bit for each that says whether it is known.
function read(bytes) {
  const count = GRID * GRID;
  if (bytes.length < count * 4) throw new Error(`${bytes.length} bytes are not ${GRID} x ${GRID} heights`);
  const mask = bytes.length >= count * 4 + Math.ceil(count / 8) ? bytes.subarray(count * 4) : null;
  const heights = new Array(count);
  for (let i = 0; i < count; i++) {
    const height = bytes.readFloatLE(i * 4);
    const known = (!mask || (mask[i >> 3] & (0x80 >> (i & 7))) !== 0) && height > LOWEST && height < HIGHEST;
    heights[i] = known ? height : NaN;
  }
  return heights;
}

// What is kept and sent of a tile's heights. Where some are unknown, as out at sea, they
// count as the lowest one known, since that is where the water is.
function pack(heights) {
  const known = heights.filter((height) => !Number.isNaN(height));
  if (known.length === 0) return { available: false };
  const lowest = known.reduce((a, b) => Math.min(a, b));
  const values = [];
  let last = 0;
  for (const height of heights) {
    const whole = Math.round((Number.isNaN(height) ? lowest : height) * 100);
    values.push(whole - last);
    last = whole;
  }
  return { available: true, grid: GRID, values };
}

// The heights of a packed tile, in meters.
function unpack(tile) {
  const heights = new Array(tile.values.length);
  let last = 0;
  tile.values.forEach((step, i) => {
    last += step;
    heights[i] = last / 100;
  });
  return heights;
}

// The height at a spot in a packed tile, from 0 to 1 across and down it.
function heightIn(tile, across, down) {
  const heights = unpack(tile);
  const last = tile.grid - 1;
  const column = Math.min(Math.floor(across * last), last - 1);
  const row = Math.min(Math.floor(down * last), last - 1);
  const s = across * last - column;
  const t = down * last - row;
  const of = (r, c) => heights[r * tile.grid + c];
  return (of(row, column) * (1 - s) + of(row, column + 1) * s) * (1 - t) + (of(row + 1, column) * (1 - s) + of(row + 1, column + 1) * s) * t;
}

module.exports = { Elevation, GRID, read, pack, unpack, heightIn };
