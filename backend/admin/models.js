// The Models area of the admin page: every decoration and world object of the game in
// groups, and the versions of them made here. What there is comes from the game's build
// (frontend/tools/export_library.gd). Uses the helpers of admin.js and ModelViewer.
'use strict';

const Models = (() => {
  const SMALLEST = 0.5;
  const LARGEST = 2;
  // How tall the player is, in world units.
  const PLAYER_HEIGHT = 2.2;
  const TURN_SPEED = 0.01;

  let library = null;
  let viewer = null;
  let variations = [];
  let loading = null;
  // Counts pages drawn, so that work for one that is gone is dropped.
  let page = 0;

  const group = (id) => library.groups.find((one) => one.id === id) || library.groups[0];
  const thingOf = (id) => library.things.find((one) => one.id === id);
  const usual = (thing) => ({ options: Object.fromEntries(thing.options.map(({ id, values }) => [id, values[0].id])), colors: {}, size: 1 });
  const address = (thing, variation) => `#models/${thing.group}/${thing.id}${variation ? `/${variation.id}` : ''}`;
  const versionsOf = (thing) => variations.filter((one) => one.thing === thing.id);

  // A color with something done to each of its three amounts, from 0 to 1.
  const changed = (color, by) => [0, 2, 4].map((from) => Math.round(by(parseInt(color.slice(from, from + 2), 16) / 255) * 255).toString(16).padStart(2, '0')).join('');
  // Undoes what darkened() does.
  const lightened = (value) => (value <= 0.0031308 ? value * 12.92 : 1.055 * value ** (1 / 2.4) - 0.055);

  // A saved version as it can be drawn: whatever its model no longer has goes back to the usual.
  function fitting(thing, saved) {
    const made = usual(thing);
    for (const { id, values } of thing.options) {
      if (values.some((one) => one.id === saved.options[id])) made.options[id] = saved.options[id];
    }
    for (const { id } of thing.parts) if (saved.colors[id]) made.colors[id] = saved.colors[id];
    made.size = saved.size;
    return made;
  }

  async function start() {
    const [answer, saved] = await Promise.all([
      fetch(`library/library.json?v=${VERSION}`, { redirect: 'manual' }).catch(() => null),
      ask({}, 'api/variations'),
    ]);
    if (!answer?.ok) throw new Error(answer?.status === 404 ? 'This build has no models to show.' : 'The models could not be loaded. Reload the page to try again.');
    const found = await answer.json();
    viewer = new ModelViewer(found, (file) => `library/${file}?v=${VERSION}`);
    library = found;
    variations = saved.variations;
  }

  // A picture of a thing, drawn once it is loaded.
  function picture(thing, made, size, className) {
    const canvas = make('canvas', { width: size, height: size, className });
    canvas.setAttribute('aria-hidden', 'true');
    const mine = page;
    viewer.load(thing).then(() => {
      if (mine === page) viewer.draw(canvas, thing, made);
    }, () => canvas.replaceWith(make('span', { className: `${className} missing`, textContent: '?' })));
    return canvas;
  }

  function tile(thing, variation) {
    const made = variation ? fitting(thing, variation) : usual(thing);
    const count = versionsOf(thing).length;
    const shapes = Object.keys(thing.looks).length;
    const small = variation ? thing.name : [shapes > 1 ? `${shapes} shapes` : '', count ? `${count} saved` : ''].filter(Boolean).join(', ');
    return make('a', { className: `tile${variation ? ' own' : ''}`, href: address(thing, variation) },
      picture(thing, made, 240, 'tile-picture'),
      make('span', { className: 'tile-name', textContent: variation ? variation.name : thing.name }),
      make('span', { className: 'tile-note', textContent: small }));
  }

  // Every thing in a group, each followed by the versions made of it.
  function drawGroup(open) {
    const things = library.things.filter((thing) => thing.group === open.id);
    const parts = [make('p', { className: 'note', textContent: 'Tap a model to turn it round, and to save versions of it in other shapes, colors and sizes. The current map does not use saved versions.' })];
    for (const section of new Set(things.map((thing) => thing.section))) {
      const tiles = things.filter((thing) => thing.section === section).flatMap((thing) => [tile(thing), ...versionsOf(thing).map((one) => tile(thing, one))]);
      parts.push(make('h2', { textContent: section }), make('div', { className: 'tiles' }, ...tiles));
    }
    area.replaceChildren(...parts);
    viewer.onRestored = () => drawGroup(open);
  }

  // One thing, large, with all that can be changed about it.
  function drawThing(thing, variation) {
    const made = variation ? fitting(thing, variation) : usual(thing);
    const seen = { yaw: 0.6, pitch: 0.35, zoom: 1, floor: true };
    const mine = page;
    const updates = [];
    let waiting = false;

    const stage = make('canvas', { className: 'stage' });
    stage.setAttribute('role', 'img');
    stage.setAttribute('aria-label', `${variation ? variation.name : thing.name} in 3D`);
    const facts = make('p', { className: 'model-facts' });
    let ready = false;
    let onlyTurned = true;

    // Draws at the next frame, however much changed until then.
    function show(turned = false) {
      onlyTurned &&= turned;
      if (waiting || !ready) return;
      waiting = true;
      requestAnimationFrame(() => {
        waiting = false;
        if (mine !== page) return;
        const sharp = Math.min(devicePixelRatio || 1, 2);
        const width = Math.round(stage.clientWidth * sharp);
        const height = Math.round(stage.clientHeight * sharp);
        if (stage.width !== width || stage.height !== height) Object.assign(stage, { width, height });
        viewer.draw(stage, thing, made, seen);
        if (!onlyTurned) for (const update of updates) update();
        onlyTurned = true;
      });
    }
    updates.push(() => {
      const { low, high, triangles } = viewer.boundsOf(thing, made.options);
      const [wide, tall, deep] = [0, 1, 2].map((axis) => ((high[axis] - low[axis]) * made.size).toFixed(1));
      facts.textContent = `${tall} tall, ${wide} wide, ${deep} deep. The player is ${PLAYER_HEIGHT} tall, and a square on the floor is 1. ${triangles} triangles.`;
    });

    const touches = new Map();
    const spread = () => {
      const [a, b] = [...touches.values()];
      return Math.hypot(a.x - b.x, a.y - b.y);
    };
    const zoomBy = (by) => {
      seen.zoom = Math.min(Math.max(seen.zoom * by, 0.4), 6);
      show(true);
    };
    stage.addEventListener('pointerdown', (event) => {
      stage.setPointerCapture(event.pointerId);
      touches.set(event.pointerId, { x: event.clientX, y: event.clientY });
    });
    stage.addEventListener('pointermove', (event) => {
      const was = touches.get(event.pointerId);
      if (!was) return;
      const apart = touches.size === 2 ? spread() : 0;
      touches.set(event.pointerId, { x: event.clientX, y: event.clientY });
      if (touches.size === 2) return zoomBy(spread() / Math.max(apart, 1));
      if (touches.size > 2) return;
      seen.yaw += (event.clientX - was.x) * TURN_SPEED;
      seen.pitch = Math.min(Math.max(seen.pitch + (event.clientY - was.y) * TURN_SPEED, -0.2), 1.5);
      show(true);
    });
    for (const end of ['pointerup', 'pointercancel']) stage.addEventListener(end, (event) => touches.delete(event.pointerId));
    stage.addEventListener('wheel', (event) => {
      event.preventDefault();
      zoomBy(Math.exp(-event.deltaY * 0.0015));
    }, { passive: false });

    const button = (text, name, act, className = '') => {
      const one = make('button', { type: 'button', textContent: text, className });
      if (name) one.setAttribute('aria-label', name);
      one.addEventListener('click', act);
      return one;
    };
    const turnBy = (yaw) => () => { seen.yaw += yaw; show(true); };
    const tools = make('div', { className: 'stage-tools' },
      button('<', 'Turn left', turnBy(-0.5)), button('>', 'Turn right', turnBy(0.5)), button('−', 'Further away', () => zoomBy(1 / 1.25)), button('+', 'Closer', () => zoomBy(1.25)));

    const controls = [];
    for (const option of thing.options) {
      const buttons = option.values.map(({ id, name }) => {
        const small = make('canvas', { width: 144, height: 144 });
        small.setAttribute('aria-hidden', 'true');
        const one = make('button', { type: 'button', className: 'look' }, small, make('span', { textContent: name }));
        one.addEventListener('click', () => { made.options[option.id] = id; show(); });
        updates.push(() => {
          one.setAttribute('aria-pressed', made.options[option.id] === id);
          viewer.draw(small, thing, { ...made, size: 1, options: { ...made.options, [option.id]: id } });
        });
        return one;
      });
      const row = make('div', { className: 'looks', role: 'group' }, ...buttons);
      row.setAttribute('aria-label', option.name);
      controls.push(make('section', { className: 'control' }, make('h3', { textContent: option.name }), row));
    }

    for (const part of thing.parts) {
      // Colors are kept as the game takes them, and picked and shown as they look there.
      const look = (color) => (part.darkened ? changed(color, darkened) : color);
      const taken = (color) => (part.darkened ? changed(color, lightened) : color);
      const now = () => made.colors[part.id] || part.colors[0];
      const pick = (color) => {
        if (color === part.colors[0]) delete made.colors[part.id];
        else made.colors[part.id] = color;
        show();
      };
      const swatches = part.colors.map((color, i) => {
        const one = button('', `${part.name} ${i ? `color ${i + 1}` : 'as it is'}`, () => pick(color), 'swatch');
        one.style.background = `#${look(color)}`;
        updates.push(() => one.setAttribute('aria-pressed', now() === color));
        return one;
      });
      const any = make('input', { type: 'color' });
      any.setAttribute('aria-label', `Any color for ${part.name}`);
      any.addEventListener('input', () => pick(taken(any.value.slice(1))));
      const own = make('label', { className: 'any-color' }, any, 'Any color');
      updates.push(() => {
        any.value = `#${look(now())}`;
        own.classList.toggle('picked', !part.colors.includes(now()));
      });
      const row = make('div', { className: 'swatches', role: 'group' }, ...swatches, own);
      row.setAttribute('aria-label', `${part.name} color`);
      controls.push(make('section', { className: 'control' }, make('h3', { textContent: part.name }), row));
    }

    const size = make('input', { type: 'range', min: SMALLEST * 100, max: LARGEST * 100, step: 5, id: 'model-size' });
    const sizeText = make('span', { className: 'unit' });
    size.addEventListener('input', () => { made.size = size.valueAsNumber / 100; show(); });
    updates.push(() => {
      size.value = Math.round(made.size * 100);
      sizeText.textContent = ` ${Math.round(made.size * 100)}%`;
    });
    controls.push(make('section', { className: 'control' }, make('h3', {}, make('label', { htmlFor: 'model-size' }, 'Size', sizeText)), size,
      make('p', { className: 'help', textContent: 'Far from 100%, its pixels look bigger or smaller than those around it.' })));

    // ---- Saving ----

    const name = make('input', { type: 'text', id: 'model-name', maxLength: 40, value: variation?.name || '', placeholder: 'Such as: Old green', autocomplete: 'off' });
    const status = make('p', { className: 'error', role: 'alert' });
    // `act` sends something and gives the address to go to after it.
    const send = async (act) => {
      if (saving.inert) return;
      saving.inert = true;
      status.textContent = '';
      try {
        const next = await act();
        if (mine !== page) return;
        if (location.hash === next) redrawPage();
        else location.hash = next;
      } catch (error) {
        status.textContent = `Not saved. ${error.message}`;
      }
      saving.inert = false;
    };
    const save = (id) => send(async () => {
      if (!name.value.trim()) {
        name.focus();
        throw new Error('Give it a name first.');
      }
      const body = JSON.stringify({ thing: thing.id, name: name.value, options: made.options, colors: made.colors, size: made.size });
      ({ variations } = await ask({ method: 'PUT', headers: { 'Content-Type': 'application/json' }, body }, `api/variations/${id}`));
      return address(thing, { id });
    });
    const newId = () => [...crypto.getRandomValues(new Uint8Array(16))].map((byte) => byte.toString(16).padStart(2, '0')).join('');
    const surprise = button('Surprise me', '', () => {
      const any = (list) => list[Math.floor(Math.random() * list.length)];
      for (const { id, values } of thing.options) made.options[id] = any(values).id;
      made.colors = {};
      for (const { id, colors } of thing.parts) {
        const color = any(colors);
        if (color !== colors[0]) made.colors[id] = color;
      }
      show();
    });
    const buttons = variation
      ? [button('Save changes', '', () => save(variation.id), 'primary'), button('Save as another', '', () => save(newId())), surprise]
      : [button('Save this version', '', () => save(newId()), 'primary'), surprise];
    if (variation) {
      let sure = false;
      const remove = button('Delete', '', () => {
        if (!sure) {
          sure = true;
          remove.textContent = 'Really delete?';
          return;
        }
        send(async () => {
          ({ variations } = await ask({ method: 'DELETE' }, `api/variations/${variation.id}`));
          return address(thing);
        });
      });
      buttons.push(remove);
    }
    const saving = make('section', { className: 'control' }, make('h3', {}, make('label', { htmlFor: 'model-name', textContent: 'Name of this version' })), name, make('div', { className: 'buttons' }, ...buttons), status);
    controls.push(saving);

    const versions = versionsOf(thing);
    const others = make('div', { className: 'tiles' }, tile(thing), ...versions.map((one) => tile(thing, one)));
    others.children[variation ? 1 + versions.indexOf(variation) : 0]?.setAttribute('aria-current', 'page');
    const back = make('a', { className: 'back', href: `#models/${thing.group}`, textContent: `< ${group(thing.group).name}` });
    area.replaceChildren(back, make('h2', { className: 'model-title', textContent: variation ? `${variation.name} (${thing.name.toLowerCase()})` : thing.name }),
      make('div', { className: 'model' },
        make('div', { className: 'stage-side' }, stage, tools, facts),
        make('div', {}, ...controls)),
      make('h2', { textContent: 'The original and saved versions' }), others,
      make('h2', { textContent: 'Made in' }), make('ul', { className: 'files' }, ...thing.files.map((file) => make('li', { textContent: file }))));

    new ResizeObserver(() => show(true)).observe(stage);
    viewer.onRestored = () => show();
    viewer.load(thing).then(() => {
      ready = true;
      onlyTurned = false;
      show();
    }, (error) => { facts.textContent = error.message; });
  }

  let redrawPage = () => {};

  // `rest` is what follows #models/ in the address: a group, a thing, and one of its versions.
  function draw([groupId, thingId, variationId]) {
    page += 1;
    const mine = page;
    redrawPage = () => draw([groupId, thingId, variationId]);
    if (!library) {
      area.replaceChildren(make('p', { className: 'note', textContent: 'Loading…' }));
      loading ||= start();
      loading.then(() => {
        if (mine === page) redrawPage();
      }, (error) => {
        loading = null;
        if (mine === page) area.replaceChildren(make('p', { className: 'error', textContent: error.message }));
      });
      return;
    }
    const open = group(groupId);
    typeTabs.hidden = false;
    typeTabs.setAttribute('aria-label', 'Groups of models');
    fillTabs(typeTabs, library.groups.map(({ id, name }) => ({ id, label: name })), (id) => id === open.id, (id) => `models/${id}`);
    typeTabs.querySelector('[aria-current]')?.scrollIntoView({ block: 'nearest', inline: 'nearest' });
    const thing = thingOf(thingId);
    if (thing) drawThing(thing, versionsOf(thing).find((one) => one.id === variationId));
    else drawGroup(open);
  }

  // Drops what is still being drawn when another area opens.
  const leave = () => { page += 1; };

  return { draw, leave };
})();
