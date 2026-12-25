// The Map area of the admin page: the real map the game is made from, with every building
// that someone changed by hand in red. What counts comes from the backend (all() in
// buildings.js), so a new place or a new kind of detail shows up here by itself.
// Uses the helpers of admin.js.
//
// Places are in "world" units: 0 to 1 across the whole map, west to east and north to south.
'use strict';

const DesignMap = (() => {
  // How wide a tile is drawn at its own zoom. The tiles are made for this.
  const TILE = 512;
  const MAX_TILE_ZOOM = 14;
  const MAX_ZOOM = 19.5;
  // As near as "Show all" goes, so that a single building has its street around it.
  const FIT_ZOOM = 17.5;
  const KEPT_TILES = 150;
  const RETRY_MS = 15000;
  // Buildings with less than this between them, in meters, are one area.
  const AREA_GAP = 120;
  // The red around a building, in meters, and the least of it in pixels, so that a single
  // one can still be seen on a map of the country.
  const GLOW = 8;
  const MIN_GLOW = 7;
  const TAP_SLOP = 8;
  const STREET_NAMES_FROM = 15.5;
  const FONT = '16px "Jersey 25", sans-serif';
  const COLORS = {
    land: '#1b1e23', green: '#1e2a22', water: '#1c3346', road: '#454b55', path: '#31363e',
    building: '#333943', edge: '#4a515d', border: '#5a606b', text: '#c9ccd1', red: '#ff4b3e', picked: '#ffffff',
  };
  const LAYERS = ['water', 'waterway', 'park', 'landcover', 'boundary', 'transportation', 'transportation_name', 'building', 'place'];
  // Real widths in meters, and the least in pixels.
  const ROADS = {
    motorway: [16, 2], trunk: [13, 1.6], primary: [11, 1.4], secondary: [10, 1.1], tertiary: [9, 0.9],
    minor: [7, 0.7], service: [4, 0.4], track: [3, 0.3], path: [1.8, 0.3], rail: [2, 0.4],
  };
  // Kinds of place whose names show, with the zooms they show at.
  const PLACES = { country: [0, 5], state: [3.5, 8], city: [4, 15], town: [8, 16], village: [10.5, 16], hamlet: [12.5, 16] };
  // What each detail is called. One not named here shows under its own name.
  const WORDS = {
    type: 'Type', material: 'Walls', color: 'Color', floors: 'Floors', garage: 'Garage', walkway: 'Walkway', steps: 'Steps',
    columns: 'Columns', steeple: 'Steeple', windows: 'Windows', window_sides: 'Windows on',
    shopfront: 'Shop front', awning: 'Awning', cornice: 'Cornice', trim: 'Bands round windows', roof_units: 'On the roof',
    wear: 'Wear', chimney: 'Chimney', shutters: 'Shutters', gutters: 'Gutters', fire_escape: 'Fire escape', window_units: 'In the windows',
    loading_doors: 'Loading doors', service_doors: 'Steel doors', canopies: 'Flat shelters', pavilions: 'Sloping shelters', lots: 'Parking lots', bays: 'Parking spaces',
    fences: 'Fences', objects: 'Things around it', gone: 'Not there any more', by_hand: 'Decorations', door: 'Door', paths: 'Paths', sidewalks: 'Sidewalks', outline: 'Outline', part_of: 'Part of a building of the map',
  };

  // Key -> { layers, paths, failedAt }. Kept while the page is open.
  const tiles = new Map();
  const view = { x: 0.5, y: 0.5, zoom: 1 };
  let buildings = [];
  let picked = null;
  let canvas = null;
  let info = null;
  let isDue = false;
  // The red around buildings is drawn here first, so that it is one shape where it overlaps.
  const glow = document.createElement('canvas');

  const toWorld = ([lon, lat]) => [(lon + 180) / 360, (1 - Math.asinh(Math.tan((lat * Math.PI) / 180)) / Math.PI) / 2];
  // World units in a meter at a place.
  const meter = (y) => Math.cosh(Math.PI * (1 - 2 * y)) / 40075016.7;
  const scale = () => TILE * 2 ** view.zoom;
  const toScreen = ([x, y]) => [(x - view.x) * scale() + canvas.clientWidth / 2, (y - view.y) * scale() + canvas.clientHeight / 2];

  function isInside([x, y], ring) {
    let inside = false;
    ring.forEach(([ax, ay], i) => {
      const [bx, by] = ring.at(i - 1);
      if (ay > y !== by > y && x < ((bx - ax) * (y - ay)) / (by - ay) + ax) inside = !inside;
    });
    return inside;
  }

  function pathOf(lines, isClosed, path = new Path2D()) {
    for (const line of lines) {
      line.forEach(([x, y], i) => (i ? path.lineTo(x, y) : path.moveTo(x, y)));
      if (isClosed) path.closePath();
    }
    return path;
  }

  // ---- Tiles ----

  async function load(z, x, y) {
    const key = `${z}/${x}/${y}`;
    const known = tiles.get(key);
    if (known && !(known.failedAt < Date.now() - RETRY_MS)) return;
    const tile = { layers: null, paths: {} };
    tiles.set(key, tile);
    try {
      const reply = await fetch(`api/tiles/${key}.pbf`, { redirect: 'manual' });
      if (!reply.ok) throw new Error(`HTTP ${reply.status}`);
      tile.layers = MapTile.read(new Uint8Array(await reply.arrayBuffer()), LAYERS);
      prepare(tile);
      if (z === MAX_TILE_ZOOM) findRings(tile, z, x, y);
    } catch {
      tile.failedAt = Date.now();
      setTimeout(redrawSoon, RETRY_MS + 100);
    }
    redrawSoon();
  }

  function prepare(tile) {
    const add = (name, feature, isClosed) => pathOf(feature.lines, isClosed, tile.paths[name] ||= new Path2D());
    const each = (layer, use) => (tile.layers[layer] || []).forEach(use);
    each('water', (one) => add('water', one, true));
    each('waterway', (one) => add('waterway', one, false));
    each('park', (one) => one.shape === 3 && add('green', one, true));
    each('landcover', (one) => ['wood', 'grass'].includes(one.props.class) && add('green', one, true));
    each('boundary', (one) => add('border', one, false));
    each('building', (one) => add('building', one, true));
    each('transportation', (one) => one.shape === 2 && ROADS[one.props.class] && add(one.props.class, one, false));
  }

  // Finds the outlines of the buildings in red among the map's own.
  function findRings(tile, z, x, y) {
    const size = 2 ** z;
    const wanted = buildings.filter((one) => !one.ring && Math.floor(one.at[0] * size) === x && Math.floor(one.at[1] * size) === y);
    if (!wanted.length || !tile.layers) return;
    const rings = (tile.layers.building || []).flatMap((one) => one.lines);
    for (const one of wanted) {
      const spot = [one.at[0] * size - x, one.at[1] * size - y];
      one.ring = rings.find((ring) => isInside(spot, ring))?.map(([px, py]) => [(x + px) / size, (y + py) / size]);
    }
  }

  function forgetOld(used) {
    for (const key of tiles.keys()) {
      if (tiles.size <= KEPT_TILES) return;
      if (!used.has(key) && (tiles.get(key).layers || tiles.get(key).failedAt)) tiles.delete(key);
    }
  }

  // ---- Drawing ----

  function redrawSoon() {
    if (isDue || !canvas) return;
    isDue = true;
    requestAnimationFrame(() => {
      isDue = false;
      if (canvas?.isConnected) redraw();
    });
  }

  function redraw() {
    const width = canvas.clientWidth;
    const height = canvas.clientHeight;
    const sharp = devicePixelRatio || 1;
    for (const one of [canvas, glow]) {
      if (one.width !== Math.round(width * sharp) || one.height !== Math.round(height * sharp)) {
        one.width = Math.round(width * sharp);
        one.height = Math.round(height * sharp);
      }
    }
    const pen = canvas.getContext('2d');
    pen.setTransform(sharp, 0, 0, sharp, 0, 0);
    pen.fillStyle = COLORS.land;
    pen.fillRect(0, 0, width, height);

    const z = Math.min(MAX_TILE_ZOOM, Math.max(0, Math.floor(view.zoom)));
    const count = 2 ** z;
    const size = scale() / count;
    const [left, top] = toScreen([0, 0]);
    const used = new Set();
    const shown = [];
    for (let y = Math.max(0, Math.floor(-top / size)); y < Math.min(count, (height - top) / size); y++) {
      for (let x = Math.max(0, Math.floor(-left / size)); x < Math.min(count, (width - left) / size); x++) {
        load(z, x, y);
        used.add(`${z}/${x}/${y}`);
        // Until it is there, a part of the coarser one that holds it.
        for (let up = 0; up <= z; up++) {
          const key = `${z - up}/${x >> up}/${y >> up}`;
          if (!tiles.get(key)?.layers) continue;
          used.add(key);
          const big = size * 2 ** up;
          shown.push({ tile: tiles.get(key), clip: [left + x * size, top + y * size, size, size], x: left + (x >> up) * big, y: top + (y >> up) * big, size: big });
          break;
        }
      }
    }
    forgetOld(used);
    for (const one of shown) drawTile(pen, one);
    drawRed(pen, width, height, sharp);
    drawNames(pen, shown, width, height);
  }

  function drawTile(pen, { tile, clip, x, y, size }) {
    const { paths } = tile;
    pen.save();
    pen.beginPath();
    // A little over the edge, or the background shows between tiles.
    pen.rect(clip[0] - 0.3, clip[1] - 0.3, clip[2] + 0.6, clip[3] + 0.6);
    pen.clip();
    pen.translate(x, y);
    pen.scale(size, size);
    pen.lineCap = pen.lineJoin = 'round';
    const fill = (path, color) => {
      if (!path) return;
      pen.fillStyle = color;
      pen.fill(path, 'evenodd');
    };
    const line = (path, color, pixels) => {
      if (!path) return;
      pen.strokeStyle = color;
      pen.lineWidth = pixels / size;
      pen.stroke(path);
    };
    const perMeter = meter(view.y) * scale();
    fill(paths.green, COLORS.green);
    fill(paths.water, COLORS.water);
    line(paths.waterway, COLORS.water, Math.max(1, 3 * perMeter));
    for (const [kind, [meters, least]] of Object.entries(ROADS).reverse()) {
      line(paths[kind], ['path', 'track', 'rail', 'service'].includes(kind) ? COLORS.path : COLORS.road, Math.max(least, meters * perMeter));
    }
    fill(paths.building, COLORS.building);
    if (view.zoom > 15) line(paths.building, COLORS.edge, 1);
    line(paths.border, COLORS.border, 1);
    pen.restore();
  }

  function drawRed(pen, width, height, sharp) {
    const around = Math.max(MIN_GLOW, GLOW * meter(view.y) * scale());
    const soft = glow.getContext('2d');
    soft.setTransform(sharp, 0, 0, sharp, 0, 0);
    soft.clearRect(0, 0, width, height);
    soft.fillStyle = soft.strokeStyle = COLORS.red;
    soft.lineCap = soft.lineJoin = 'round';
    soft.lineWidth = 2 * around;
    const outlines = [];
    for (const one of buildings) {
      const [x, y] = toScreen(one.at);
      // Nothing about a building is farther from it than about 200 m.
      const reach = around + 300 * meter(view.y) * scale();
      if (x < -reach || y < -reach || x > width + reach || y > height + reach) continue;
      const shape = new Path2D();
      if (one.ring) pathOf([one.ring.map(toScreen)], true, shape);
      else shape.arc(x, y, around / 2, 0, 2 * Math.PI);
      soft.fill(shape);
      soft.stroke(shape);
      const ways = pathOf(one.ways.map((way) => way.map(toScreen)), false);
      soft.stroke(ways);
      outlines.push([one, shape, ways]);
    }
    pen.save();
    pen.setTransform(1, 0, 0, 1, 0, 0);
    pen.globalAlpha = 0.32;
    pen.drawImage(glow, 0, 0);
    pen.restore();
    pen.fillStyle = pen.strokeStyle = COLORS.red;
    pen.lineCap = pen.lineJoin = 'round';
    for (const [, shape, ways] of outlines) {
      pen.fill(shape);
      pen.lineWidth = Math.max(1, 1.8 * meter(view.y) * scale());
      pen.stroke(ways);
    }
    // Neighbors that touch stay apart, and the one picked stands out.
    for (const [one, shape] of outlines.sort(([a], [b]) => (a === picked) - (b === picked))) {
      if (one !== picked && view.zoom < 16) continue;
      pen.strokeStyle = one === picked ? COLORS.picked : COLORS.land;
      pen.lineWidth = one === picked ? 3 : 1;
      pen.stroke(shape);
    }
  }

  function drawNames(pen, shown, width, height) {
    const taken = [];
    const write = (words, x, y, turn, apart = 0) => {
      const long = pen.measureText(words).width + 8;
      const w = Math.abs(Math.cos(turn)) * long + Math.abs(Math.sin(turn)) * 18;
      const h = Math.abs(Math.sin(turn)) * long + Math.abs(Math.cos(turn)) * 18;
      if (x + w / 2 < 0 || y + h / 2 < 0 || x - w / 2 > width || y - h / 2 > height) return;
      if (taken.some((one) => (Math.abs(one.x - x) < (one.w + w) / 2 && Math.abs(one.y - y) < (one.h + h) / 2) || (one.words === words && Math.hypot(one.x - x, one.y - y) < apart))) return;
      taken.push({ words, x, y, w, h });
      pen.save();
      pen.translate(x, y);
      pen.rotate(turn);
      pen.strokeText(words, 0, 0);
      pen.fillText(words, 0, 0);
      pen.restore();
    };
    pen.font = FONT;
    pen.textAlign = 'center';
    pen.textBaseline = 'middle';
    pen.lineJoin = 'round';
    pen.lineWidth = 4;
    pen.strokeStyle = COLORS.land;
    pen.fillStyle = COLORS.text;
    const kinds = Object.keys(PLACES);
    const places = shown.flatMap(({ tile, x, y, size }) => (tile.layers.place || [])
      .filter(({ props }) => PLACES[props.class] && view.zoom >= PLACES[props.class][0] && view.zoom < PLACES[props.class][1])
      .map(({ props, lines }) => ({ props, x: x + lines[0][0][0] * size, y: y + lines[0][0][1] * size })));
    places.sort((a, b) => kinds.indexOf(a.props.class) - kinds.indexOf(b.props.class));
    for (const { props, x, y } of places) write(props['name:latin'] || props.name || '', x, y, 0, 80);
    if (view.zoom < STREET_NAMES_FROM) return;
    for (const { tile, x, y, size } of shown) {
      for (const { props, lines, shape } of tile.layers.transportation_name || []) {
        if (shape !== 2 || !props.name) continue;
        for (const line of lines) {
          // On the longest straight piece, if the name fits there.
          let best = null;
          line.forEach(([bx, by], i) => {
            if (!i) return;
            const [ax, ay] = line[i - 1];
            const length = Math.hypot(bx - ax, by - ay) * size;
            if (!best || length > best.length) best = { length, x: x + ((ax + bx) / 2) * size, y: y + ((ay + by) / 2) * size, turn: Math.atan((by - ay) / (bx - ax || 1e-12)) };
          });
          if (best && best.length > pen.measureText(props.name).width) write(props.name, best.x, best.y, best.turn, 300);
        }
      }
    }
  }

  // ---- Moving ----

  // Zooms so that the place under a point of the canvas stays there.
  function zoomTo(zoom, x = canvas.clientWidth / 2, y = canvas.clientHeight / 2) {
    const dx = x - canvas.clientWidth / 2;
    const dy = y - canvas.clientHeight / 2;
    const before = scale();
    view.zoom = Math.min(MAX_ZOOM, Math.max(0, zoom));
    move(dx / before - dx / scale(), dy / before - dy / scale());
  }

  function move(x, y) {
    view.x = Math.min(1, Math.max(0, view.x + x));
    view.y = Math.min(1, Math.max(0, view.y + y));
    redrawSoon();
  }

  function show(some) {
    if (!some.length) return;
    const xs = some.map(({ at }) => at[0]);
    const ys = some.map(({ at }) => at[1]);
    const [x0, x1, y0, y1] = [Math.min(...xs), Math.max(...xs), Math.min(...ys), Math.max(...ys)];
    // Room around the middles of the buildings for the buildings themselves.
    const room = 60 * meter((y0 + y1) / 2);
    view.x = (x0 + x1) / 2;
    view.y = (y0 + y1) / 2;
    const fits = Math.min(canvas.clientWidth / (x1 - x0 + room), canvas.clientHeight / (y1 - y0 + room));
    view.zoom = Math.min(FIT_ZOOM, Math.max(0, Math.log2(fits / TILE)));
    redrawSoon();
  }

  function pickAt(x, y) {
    const spot = [view.x + (x - canvas.clientWidth / 2) / scale(), view.y + (y - canvas.clientHeight / 2) / scale()];
    const away = (one) => Math.hypot(...toScreen(one.at).map((at, i) => at - [x, y][i]));
    const near = buildings.filter((one) => away(one) < 24).sort((a, b) => away(a) - away(b));
    picked = buildings.find((one) => one.ring && isInside(spot, one.ring)) || near[0] || null;
    tell();
    redrawSoon();
  }

  function listen() {
    const down = new Map();
    let travelled = 0;
    const place = (event) => {
      const box = canvas.getBoundingClientRect();
      return [event.clientX - box.left - canvas.clientLeft, event.clientY - box.top - canvas.clientTop];
    };
    // The middle of the fingers, and how far apart they are.
    const grip = () => {
      const [a, b = a] = [...down.values()];
      return { x: (a[0] + b[0]) / 2, y: (a[1] + b[1]) / 2, apart: Math.hypot(a[0] - b[0], a[1] - b[1]) };
    };
    canvas.addEventListener('pointerdown', (event) => {
      if (!down.size) travelled = 0;
      // A second finger is never a tap.
      else travelled = Infinity;
      if (down.size < 2) down.set(event.pointerId, place(event));
      canvas.setPointerCapture(event.pointerId);
    });
    canvas.addEventListener('pointermove', (event) => {
      if (!down.has(event.pointerId)) return;
      const before = grip();
      down.set(event.pointerId, place(event));
      const now = grip();
      travelled += Math.hypot(now.x - before.x, now.y - before.y);
      if (travelled < TAP_SLOP) return;
      move((before.x - now.x) / scale(), (before.y - now.y) / scale());
      if (down.size === 2 && before.apart && now.apart) zoomTo(view.zoom + Math.log2(now.apart / before.apart), now.x, now.y);
    });
    canvas.addEventListener('pointerup', (event) => {
      if (down.delete(event.pointerId) && !down.size && travelled < TAP_SLOP) pickAt(...place(event));
    });
    canvas.addEventListener('pointercancel', (event) => down.delete(event.pointerId));
    canvas.addEventListener('wheel', (event) => {
      event.preventDefault();
      // Firefox counts in lines.
      const turned = event.deltaY * (event.deltaMode ? 30 : 1);
      zoomTo(view.zoom - Math.max(-1, Math.min(1, turned / 300)), ...place(event));
    }, { passive: false });
    canvas.addEventListener('keydown', (event) => {
      const step = 80 / scale();
      const act = {
        ArrowLeft: () => move(-step, 0), ArrowRight: () => move(step, 0), ArrowUp: () => move(0, -step), ArrowDown: () => move(0, step),
        '+': () => zoomTo(view.zoom + 0.5), '=': () => zoomTo(view.zoom + 0.5), '-': () => zoomTo(view.zoom - 0.5),
      }[event.key];
      if (!act || event.ctrlKey || event.metaKey || event.altKey) return;
      event.preventDefault();
      act();
    });
    const watcher = new ResizeObserver(() => (canvas?.isConnected ? redrawSoon() : watcher.disconnect()));
    watcher.observe(canvas);
  }

  // ---- The page ----

  // Groups of buildings close to each other, the largest first.
  function areasOf(all) {
    const left = new Set(all);
    const areas = [];
    for (const first of all) {
      if (!left.delete(first)) continue;
      const group = [first];
      for (const one of group) {
        for (const other of left) {
          if (Math.hypot(other.at[0] - one.at[0], other.at[1] - one.at[1]) > AREA_GAP * meter(one.at[1])) continue;
          left.delete(other);
          group.push(other);
        }
      }
      areas.push(group.sort((a, b) => all.indexOf(a) - all.indexOf(b)));
    }
    return areas.sort((a, b) => b.length - a.length);
  }

  const nameOf = (one) => one.name || `A building changed in the game (${one.c[1].toFixed(5)}, ${one.c[0].toFixed(5)})`;

  function tell() {
    if (!picked) {
      info.replaceChildren(make('p', { className: 'note', textContent: 'Tap a red building to see what was set by hand.' }));
      return;
    }
    const facts = Object.entries(picked.details).flatMap(([field, set]) => [
      make('dt', { textContent: WORDS[field] || field }), make('dd', { textContent: typeof set === 'string' ? set : 'placed by hand' }),
    ]);
    info.replaceChildren(make('section', { className: 'card' }, make('h3', { textContent: nameOf(picked) }), make('dl', { className: 'facts' }, ...facts)));
  }

  async function draw() {
    area.replaceChildren(make('p', { className: 'note', textContent: 'Loading…' }));
    let answer;
    try {
      answer = await ask({}, 'api/designed');
    } catch (error) {
      if (isOpen()) area.replaceChildren(make('p', { className: 'error', textContent: error.message }));
      return;
    }
    if (!isOpen()) return;
    buildings = answer.buildings.map((one) => ({
      ...one,
      at: toWorld(one.c),
      ring: one.ring?.map(toWorld),
      ways: [...(one.details.paths || []), ...(one.details.sidewalks || [])].map((way) => way.map(toWorld)),
    }));
    for (const [key, tile] of tiles) {
      const [z, x, y] = key.split('/').map(Number);
      if (z === MAX_TILE_ZOOM) findRings(tile, z, x, y);
    }
    picked = null;

    canvas = make('canvas', { className: 'design-map', tabIndex: 0 });
    canvas.setAttribute('role', 'application');
    canvas.setAttribute('aria-label', 'Map of the areas designed by hand. Arrow keys move it, plus and minus zoom.');
    const button = (textContent, name, act) => {
      const one = make('button', { type: 'button', textContent });
      if (name) one.setAttribute('aria-label', name);
      one.addEventListener('click', act);
      return one;
    };
    info = make('div', { className: 'map-info', role: 'status' });
    const areas = areasOf(buildings);
    const list = areas.map((group) => {
      const name = nameOf(group.find((one) => one.name) || group[0]);
      const count = `${group.length} ${group.length === 1 ? 'building' : 'buildings'}`;
      const go = button('Show', `Show ${name}`, () => {
        show(group);
        canvas.scrollIntoView({ block: 'center' });
      });
      return make('li', {}, make('div', {}, name, make('span', { className: 'area-count', textContent: count })), go);
    });
    area.replaceChildren(
      make('p', { className: 'note' }, make('span', { className: 'red-key' }), buildings.length
        ? 'Red areas were designed by hand. Everything else is made up by the game from map data.'
        : 'Areas designed by hand show in red. There are none yet.'),
      canvas,
      make('div', { className: 'map-tools' }, button('−', 'Zoom out', () => zoomTo(view.zoom - 1)), button('+', 'Zoom in', () => zoomTo(view.zoom + 1)),
        button('Show all', '', () => show(buildings)),
        make('span', { className: 'credit' }, '© ', make('a', { href: 'https://www.openstreetmap.org/copyright', textContent: 'OpenStreetMap' }), ', ',
          make('a', { href: 'https://openfreemap.org', textContent: 'OpenFreeMap' }))),
      info,
      ...(areas.length ? [make('h2', { textContent: 'Designed areas' }), make('ul', { className: 'history' }, ...list)] : []),
    );
    listen();
    tell();
    show(buildings);
    redrawSoon();
    // Canvases do not wait for a font.
    document.fonts.load(FONT).then(redrawSoon);
  }

  // The answer can come after another tab was opened.
  const isOpen = () => location.hash.slice(1).split('/')[0] === 'map';

  return { draw };
})();
