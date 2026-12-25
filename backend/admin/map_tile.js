// Reads a map tile: a Mapbox Vector Tile, which is protobuf. Only what the Map area draws
// is kept. The game has a reader of its own in frontend/map/data/.
'use strict';

const MapTile = (() => {
  // A field of a message: its number, and a number or the bytes it holds.
  function* fieldsOf(bytes) {
    let at = 0;
    const varint = () => {
      let value = 0;
      let scale = 1;
      for (;;) {
        const byte = bytes[at++];
        value += (byte & 127) * scale;
        if (!(byte & 128)) return value;
        scale *= 128;
      }
    };
    while (at < bytes.length) {
      const key = varint();
      const kind = key & 7;
      if (kind === 0) yield [key >> 3, varint()];
      else {
        const size = kind === 2 ? varint() : kind === 1 ? 8 : 4;
        yield [key >> 3, bytes.subarray(at, at += size)];
      }
    }
  }

  function numbersOf(bytes) {
    const numbers = [];
    let value = 0;
    let scale = 1;
    for (const byte of bytes) {
      value += (byte & 127) * scale;
      scale *= 128;
      if (byte & 128) continue;
      numbers.push(value);
      value = 0;
      scale = 1;
    }
    return numbers;
  }

  // Lines or rings, as lists of [x, y] from 0 to 1 across the tile. Rings do not repeat
  // their first point.
  function linesOf(numbers, extent) {
    const lines = [];
    let x = 0;
    let y = 0;
    let at = 0;
    const step = () => {
      const number = numbers[at++];
      return number % 2 ? -(number + 1) / 2 : number / 2;
    };
    while (at < numbers.length) {
      const command = numbers[at++];
      const kind = command & 7;
      if (kind === 7) continue;
      for (let left = command >> 3; left > 0; left--) {
        x += step();
        y += step();
        if (kind === 1) lines.push([]);
        lines.at(-1).push([x / extent, y / extent]);
      }
    }
    return lines;
  }

  const text = new TextDecoder();
  // Numbers are left out, as nothing here needs them.
  function wordOf(bytes) {
    for (const [field, value] of fieldsOf(bytes)) if (field === 1) return text.decode(value);
    return undefined;
  }

  // { layer: [{ shape, lines, props }] }, only the layers asked for. A shape is 1 for
  // points, 2 for lines and 3 for areas.
  function read(bytes, wanted) {
    const layers = {};
    for (const [field, body] of fieldsOf(bytes)) {
      if (field !== 3) continue;
      const parts = [...fieldsOf(body)];
      const name = text.decode(parts.find(([part]) => part === 1)[1]);
      if (!wanted.includes(name)) continue;
      const all = (part) => parts.filter(([one]) => one === part).map(([, value]) => value);
      const keys = all(3).map((key) => text.decode(key));
      const words = all(4).map(wordOf);
      const [extent = 4096] = all(5);
      layers[name] = all(2).map((feature) => {
        const { 2: tags = [], 3: shape, 4: geometry = [] } = Object.fromEntries(fieldsOf(feature));
        const props = {};
        const pairs = numbersOf(tags);
        for (let i = 0; i < pairs.length; i += 2) props[keys[pairs[i]]] = words[pairs[i + 1]];
        return { shape, lines: linesOf(numbersOf(geometry), extent), props };
      });
    }
    return layers;
  }

  return { read };
})();
