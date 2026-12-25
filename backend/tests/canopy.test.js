// Run with: node --test 'backend/tests/*.test.js'
'use strict';
const { test } = require('node:test');
const assert = require('node:assert');
const zlib = require('node:zlib');
const { Canopy, GRID, quadkey } = require('../canopy');

const FILE_BLOCKS = 64;
const QUIET = { warn() {} };

// A file like those of the tree height maps, with one tile's 4 x 4 blocks in it.
function heightMap(column, row, heightAt) {
  const head = Buffer.alloc(64 * 1024);
  const offsets = 200;
  const sizes = offsets + FILE_BLOCKS * FILE_BLOCKS * 4;
  head.write('II', 'latin1');
  head.writeUInt16LE(42, 2);
  head.writeUInt32LE(8, 4);
  const tags = [[256, 3, 1, 32768], [257, 3, 1, 32768], [258, 3, 1, 8], [259, 3, 1, 8], [317, 3, 1, 1], [322, 3, 1, 512], [323, 3, 1, 512],
    [324, 4, 4096, offsets], [325, 4, 4096, sizes]];
  head.writeUInt16LE(tags.length, 8);
  tags.forEach(([tag, type, count, value], i) => {
    head.writeUInt16LE(tag, 10 + i * 12);
    head.writeUInt16LE(type, 12 + i * 12);
    head.writeUInt32LE(count, 14 + i * 12);
    head.writeUInt32LE(value, 18 + i * 12);
  });
  const parts = [head];
  let end = head.length;
  for (let down = 0; down < 4; down++) {
    for (let across = 0; across < 4; across++) {
      const heights = Buffer.alloc(512 * 512);
      for (let i = 0; i < heights.length; i++) heights[i] = heightAt(across * 512 + (i % 512), down * 512 + Math.floor(i / 512));
      const packed = zlib.deflateSync(heights);
      const n = (row * 4 + down) * FILE_BLOCKS + column * 4 + across;
      head.writeUInt32LE(end, offsets + n * 4);
      head.writeUInt32LE(packed.length, sizes + n * 4);
      parts.push(packed);
      end += packed.length;
    }
  }
  return Buffer.concat(parts);
}

function setUp(answer) {
  const kept = new Map();
  const asked = [];
  const store = { canopy: (x, y) => kept.get(`${x}/${y}`) || null, putCanopy: (x, y, result) => kept.set(`${x}/${y}`, result) };
  const fetcher = async (url, { headers }) => {
    asked.push(url);
    const [, from, to] = headers.Range.match(/bytes=(\d+)-(\d+)/).map(Number);
    return answer(from, to);
  };
  return { canopy: new Canopy(store, { log: QUIET, fetcher }), kept, asked };
}

test('each cell says how much of it is under trees', async () => {
  // Tile 4441/6425 is column 9 and row 9 of its file. Trees in the west half, bushes in the
  // east half, and no data in the bottom quarter.
  const file = heightMap(9, 9, (x, y) => (y >= 1536 ? 255 : x < 1024 ? 12 : 2));
  const { canopy, asked } = setUp((from, to) => new Response(file.subarray(from, to + 1), { status: 206 }));
  const [found, again] = await Promise.all([canopy.tile(4441, 6425), canopy.tile(4441, 6425)]);
  assert.equal(found, again);
  assert.equal(found.available, true);
  assert.equal(found.grid, GRID);
  assert.equal(found.values.length, GRID * GRID);
  assert.equal(found.values[0], 100);
  assert.equal(found.values[GRID / 2 - 1], 100);
  assert.equal(found.values[GRID / 2], 0);
  assert.equal(found.values[GRID * GRID - 1], -1);
  assert.equal(asked.length, 5, 'the list of blocks and one request for each row of them');
  assert.ok(asked[0].endsWith(`/${quadkey(277, 401, 10)}.tif`));
  await canopy.tile(4441, 6425);
  assert.equal(asked.length, 5, 'then it is kept');
});

test('a place without a file has no data, and is not asked for again', async () => {
  const { canopy, asked } = setUp(() => new Response('', { status: 404 }));
  assert.deepEqual(await canopy.tile(1, 2), { available: false });
  assert.deepEqual(await canopy.tile(1, 2), { available: false });
  assert.equal(asked.length, 1);
});

test('nothing is kept of a service that is down, or sends something else', async () => {
  for (const answer of [() => new Response('', { status: 503 }), () => new Response('whole file', { status: 200 }), () => new Response(Buffer.alloc(65536), { status: 206 })]) {
    const { canopy, kept } = setUp(answer);
    assert.deepEqual(await canopy.tile(1, 2), { available: false });
    assert.equal(kept.size, 0);
  }
});
