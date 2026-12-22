// Tree canopy: how much of the ground is under trees, from the USDA Forest
// Service's NLCD Tree Canopy Cover (30 m pixels, contiguous US only; public
// domain). For each zoom-14 tile the backend samples a GRID x GRID lattice of
// points and keeps the percentages, -1 where there is no data (outside the US,
// or over open water).
//
//   { available, grid, values: [row by row, north first, west to east] }
//
// The game smooths these into a tree density (see WorldMap.canopy_at).
'use strict';

const SERVICE = 'https://imagery.geoplatform.gov/iipp/rest/services/Vegetation/USFS_EDW_NLCD_TCC_CONUS/ImageServer/getSamples';
const GRID = 30; // 900 points, under the service's limit of 1000 a request
const TIMEOUT_MS = 15000;
// After a failure, wait this long before asking again.
const RETRY_MS = 60 * 1000;
// The data covers the contiguous US; tiles outside this box are not asked for.
const CONUS = { west: -125.5, east: -66.5, south: 24.0, north: 49.5 };

class Canopy {
  constructor(store, tileBounds, log = console) {
    this.store = store;
    this.tileBounds = tileBounds;
    this.log = log;
    this.inFlight = new Map();
    this.downUntil = 0;
  }

  async tile(x, y) {
    const kept = this.store.canopy(x, y);
    if (kept) return kept;
    if (Date.now() < this.downUntil) return { available: false };
    const key = `${x}/${y}`;
    if (!this.inFlight.has(key)) {
      this.inFlight.set(key, this.fetch(x, y).finally(() => this.inFlight.delete(key)));
    }
    return this.inFlight.get(key);
  }

  async fetch(x, y) {
    const b = this.tileBounds(x, y);
    if (b.east < CONUS.west || b.west > CONUS.east || b.north < CONUS.south || b.south > CONUS.north) {
      const none = { available: false };
      this.store.putCanopy(x, y, none);
      return none;
    }
    const points = [];
    for (let row = 0; row < GRID; row++) {
      // Rows are even in the tile's own (Mercator) space, like the game's map.
      const lat = mercatorLat(y + (row + 0.5) / GRID);
      for (let column = 0; column < GRID; column++) {
        points.push([+(b.west + ((column + 0.5) / GRID) * (b.east - b.west)).toFixed(6), +lat.toFixed(6)]);
      }
    }
    const body = new URLSearchParams({
      geometry: JSON.stringify({ points, spatialReference: { wkid: 4326 } }),
      geometryType: 'esriGeometryMultipoint',
      returnFirstValueOnly: 'true',
      f: 'json',
    });
    try {
      const reply = await fetch(SERVICE, { method: 'POST', body, signal: AbortSignal.timeout(TIMEOUT_MS) });
      if (!reply.ok) throw new Error(`HTTP ${reply.status}`);
      const json = await reply.json();
      if (!Array.isArray(json.samples)) throw new Error(json.error?.message || 'no samples');
      const values = new Array(GRID * GRID).fill(-1);
      for (const sample of json.samples) {
        const value = Number(sample.value);
        if (Number.isInteger(sample.locationId) && value >= 0 && value <= 100) values[sample.locationId] = value;
      }
      const result = { available: values.some((v) => v >= 0), grid: GRID, values };
      this.store.putCanopy(x, y, result);
      return result;
    } catch (error) {
      this.log.warn(`Canopy failed for ${x},${y}:`, error.message);
      this.downUntil = Date.now() + RETRY_MS;
      return { available: false };
    }
  }
}

// The latitude at a fractional zoom-14 tile row.
function mercatorLat(row) {
  const n = Math.PI * (1 - (2 * row) / (1 << 14));
  return (Math.atan(Math.sinh(n)) * 180) / Math.PI;
}

module.exports = { Canopy, GRID };
