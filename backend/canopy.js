// Tree canopy: how much of the ground is under trees, from the tree height maps of Meta
// and the World Resources Institute (CHMv2, worldwide, CC BY 4.0). They give the height
// of what grows on every spot of about a meter. For each zoom-14 tile the backend reads
// its 2048 x 2048 heights and keeps, for a GRID x GRID lattice, the percent of each cell
// that has trees on it.
//
//   { available, grid, values: [row by row, north first, west to east] }
//
// The game turns these into how many trees grow (see WorldMap.tree_chance).
//
// The maps are GeoTIFFs of 300 MB in a public bucket, one for each zoom-10 tile and cut
// into blocks of 512 x 512. A zoom-14 tile is exactly 4 x 4 of those, so only they are
// downloaded: 1 to 3 MB, once for all players.
'use strict';
const zlib = require('node:zlib');
const { promisify } = require('node:util');

const inflate = promisify(zlib.inflate);

const SOURCE = 'https://dataforgood-fb-data.s3.amazonaws.com/forests/v2/global/dinov3_global_chm_v2_ml3/chm';
const GRID = 128; // cells about 15 m wide, so that a lawn and the woods beside it differ
const BLOCK = 512;
const BLOCKS = 4; // in a zoom-14 tile, each way
const CELL = (BLOCK * BLOCKS) / GRID;
const FILE_BLOCKS = 64; // in a file, each way
// Lower than this is a bush or a hedge. Meters.
const TREE_HEIGHT = 3;
// Heights are whole meters, and this stands for no data.
const NO_DATA = 255;
const TIMEOUT_MS = 20000;
// After a failure, wait this long before asking again.
const RETRY_MS = 60 * 1000;
// The lists of blocks of this many files are remembered, at about 100 KB each.
const FILES_KEPT = 20;

class Canopy {
  constructor(store, { log = console, fetcher = fetch } = {}) {
    this.store = store;
    this.log = log;
    this.fetcher = fetcher;
    this.inFlight = new Map();
    this.files = new Map();
    this.downUntil = 0;
  }

  async tile(x, y) {
    const kept = this.store.canopy(x, y);
    if (kept) return kept;
    if (Date.now() < this.downUntil) return { available: false };
    const key = `${x}/${y}`;
    if (!this.inFlight.has(key)) {
      this.inFlight.set(key, this.read(x, y).finally(() => this.inFlight.delete(key)));
    }
    return this.inFlight.get(key);
  }

  async read(x, y) {
    try {
      const name = quadkey(x >> 4, y >> 4, 10);
      const blocks = await this.blocksOf(name);
      // There is no file where there is no land.
      const result = blocks ? await this.measure(name, blocks, x & 15, y & 15) : { available: false };
      this.store.putCanopy(x, y, result);
      return result;
    } catch (error) {
      this.log.warn(`Canopy failed for ${x},${y}:`, error.message);
      this.downUntil = Date.now() + RETRY_MS;
      return { available: false };
    }
  }

  // Where each block of a file is: { offsets, sizes }, or null if there is no such file.
  blocksOf(name) {
    if (!this.files.has(name)) {
      if (this.files.size >= FILES_KEPT) this.files.delete(this.files.keys().next().value);
      const reading = this.readBlocks(name);
      this.files.set(name, reading);
      reading.catch(() => this.files.delete(name));
    }
    return this.files.get(name);
  }

  async readBlocks(name) {
    const head = await this.bytes(name, 0, 64 * 1024);
    return head && readIndex(head);
  }

  async measure(name, blocks, column, row) {
    const trees = new Uint32Array(GRID * GRID);
    const known = new Uint32Array(GRID * GRID);
    await Promise.all(Array.from({ length: BLOCKS }, async (_, down) => {
      const first = (row * BLOCKS + down) * FILE_BLOCKS + column * BLOCKS;
      const numbers = Array.from({ length: BLOCKS }, (_, i) => first + i).filter((n) => blocks.sizes[n] > 0);
      if (!numbers.length) return;
      // Blocks of a row lie one after the other, so one request gets them all.
      const start = Math.min(...numbers.map((n) => blocks.offsets[n]));
      const end = Math.max(...numbers.map((n) => blocks.offsets[n] + blocks.sizes[n]));
      const data = await this.bytes(name, start, end - start);
      if (!data) throw new Error('the file is gone');
      for (const n of numbers) {
        const at = blocks.offsets[n] - start;
        const heights = await inflate(data.subarray(at, at + blocks.sizes[n]));
        if (heights.length !== BLOCK * BLOCK) throw new Error(`a block of ${heights.length} bytes`);
        count(heights, n - first, down, trees, known);
      }
    }));
    const values = Array.from(trees, (n, i) => (known[i] ? Math.round((n / known[i]) * 100) : -1));
    return { available: values.some((v) => v >= 0), grid: GRID, values };
  }

  // Part of a file, or null if there is no such file.
  async bytes(name, start, length) {
    const reply = await this.fetcher(`${SOURCE}/${name}.tif`, {
      headers: { Range: `bytes=${start}-${start + length - 1}` }, signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    if (reply.status === 404) return null;
    // Anything but a part would be the whole 300 MB.
    if (reply.status !== 206) {
      await reply.body?.cancel();
      throw new Error(`HTTP ${reply.status}`);
    }
    return Buffer.from(await reply.arrayBuffer());
  }
}

// Adds one block's heights to the cells of its tile.
function count(heights, across, down, trees, known) {
  for (let y = 0; y < BLOCK; y++) {
    const line = Math.floor((down * BLOCK + y) / CELL) * GRID;
    for (let x = 0; x < BLOCK; x++) {
      const height = heights[y * BLOCK + x];
      if (height === NO_DATA) continue;
      const cell = line + Math.floor((across * BLOCK + x) / CELL);
      known[cell] += 1;
      if (height >= TREE_HEIGHT) trees[cell] += 1;
    }
  }
}

// The list of blocks in the head of a TIFF. Throws unless it is laid out as expected, so
// that a change to the files means no data instead of nonsense.
function readIndex(head) {
  if (head.toString('latin1', 0, 2) !== 'II' || head.readUInt16LE(2) !== 42) throw new Error('not the kind of TIFF expected');
  const start = head.readUInt32LE(4);
  const tags = new Map();
  for (let i = 0; i < head.readUInt16LE(start); i++) {
    const at = start + 2 + i * 12;
    const short = head.readUInt16LE(at + 2) === 3;
    tags.set(head.readUInt16LE(at), { count: head.readUInt32LE(at + 4), value: short ? head.readUInt16LE(at + 8) : head.readUInt32LE(at + 8) });
  }
  const side = BLOCK * FILE_BLOCKS;
  // Width, height, bits, deflate, no predictor, and the size of a block.
  for (const [tag, wanted] of [[256, side], [257, side], [258, 8], [259, 8], [317, 1], [322, BLOCK], [323, BLOCK]]) {
    if ((tags.get(tag)?.value ?? 1) !== wanted) throw new Error(`TIFF tag ${tag} is ${tags.get(tag)?.value}`);
  }
  const list = (tag) => {
    const { count: length, value: from } = tags.get(tag);
    if (length !== FILE_BLOCKS * FILE_BLOCKS) throw new Error(`${length} blocks`);
    return Array.from({ length }, (_, i) => head.readUInt32LE(from + i * 4));
  };
  return { offsets: list(324), sizes: list(325) };
}

// The name of a map tile as one number in base four.
function quadkey(x, y, zoom) {
  let name = '';
  for (let bit = zoom - 1; bit >= 0; bit--) name += ((x >> bit) & 1) + 2 * ((y >> bit) & 1);
  return name;
}

module.exports = { Canopy, GRID, quadkey, SOURCE };
