// The admin page. What can be changed, and how far, comes from the backend
// (STATS in guns.js, melee.js, gear.js and zombies.js), so a stat added there shows up
// here by itself.
'use strict';

const AREAS = [
  { id: 'weapons', label: 'Weapons', lists: ['guns', 'melee'] },
  { id: 'gear', label: 'Gear', lists: ['gear'] },
  { id: 'zombies', label: 'Zombies', lists: ['zombies'] },
  // Has pages of its own, in models.js.
  { id: 'models', label: 'Models', lists: [] },
  // In map.js.
  { id: 'map', label: 'Map', lists: [] },
  // In buildings.js.
  { id: 'buildings', label: 'Buildings', lists: [] },
];
// The tabs for weapons, by their `type`. One not named here comes last, under its own name.
const WEAPON_TYPES = {
  pistol: 'Pistols', melee: 'Melee', shotgun: 'Shotguns', rifle: 'Rifles', smg: 'SMGs', sniper: 'Snipers', 'machine gun': 'Machine guns',
};
// Of the parts whose loss kills, as in the backend's vitals.json.
const PLAYER_HEAD = 25;
const PLAYER_TORSO = 50;

// Goes on the address of every picture (VERSION in the backend's admin.js).
const VERSION = document.documentElement.dataset.version;

let data = null;
// Changes not saved yet: { id: { stat: value } }.
let draft = {};
// Functions that bring what is on screen up to date with the draft.
let redraws = [];
// The ids of the cards that are open. All start closed.
const opened = new Set();
// The type of weapon last looked at, to come back to from another area.
let lastType = '';

const area = document.getElementById('area');
const tabs = document.getElementById('tabs');
const typeTabs = document.getElementById('type-tabs');
const bar = document.getElementById('save-bar');
const barText = document.getElementById('save-text');
const saveButton = document.getElementById('save');
const discardButton = document.getElementById('discard');

function make(tag, properties = {}, ...children) {
  const element = Object.assign(document.createElement(tag), properties);
  element.append(...children);
  return element;
}

const list = (id) => data.lists.find((one) => one.id === id);
const value = (thing, stat) => draft[thing.id]?.[stat] ?? thing[stat];
// Rounds off what adding up decimals leaves behind.
const tidy = (number) => Number(number.toFixed(4));
const withUnit = (stat, amount) => (stat.unit ? `${amount}${stat.unit === '%' ? '' : ' '}${stat.unit}` : String(amount));

function set(thing, stat, wanted) {
  let next = wanted;
  if (!stat.options) {
    next = tidy(Math.min(Math.max(wanted, stat.min), stat.max));
    if (stat.whole) next = Math.round(next);
  }
  if (next === thing[stat.id]) {
    if (draft[thing.id]) delete draft[thing.id][stat.id];
    if (draft[thing.id] && !Object.keys(draft[thing.id]).length) delete draft[thing.id];
  } else {
    (draft[thing.id] ||= {})[stat.id] = next;
  }
  redraw();
}

function redraw() {
  for (const one of redraws) one();
  drawBar();
}

function drawBar(problem = '') {
  const count = Object.values(draft).reduce((sum, stats) => sum + Object.keys(stats).length, 0);
  bar.hidden = !count && !problem;
  barText.textContent = problem || `${count} unsaved ${count === 1 ? 'change' : 'changes'}`;
  barText.classList.toggle('error', Boolean(problem));
}

// ---- What the numbers come down to ----

const hits = (health, damage) => (damage > 0 ? Math.ceil(health / damage) : '∞');

function facts(listId, thing) {
  const now = (stat) => value(thing, stat);
  if (listId === 'gear') {
    return list('zombies').things.map((type) => [`Damage from ${type.name}`, tidy(value(type, 'damage') * (1 - now('protection') / 100))]);
  }
  if (listId === 'zombies') {
    const spread = now('speed_variation') / 100;
    const range = (speed) => `${(speed * (1 - spread)).toFixed(2)} to ${(speed * (1 + spread)).toFixed(2)} m/s`;
    const shares = list('zombies').things.reduce((sum, type) => sum + value(type, 'share'), 0);
    return [
      ...[...list('guns').things, ...list('melee').things].map((weapon) => [`Hits to kill with ${weapon.name}`, hits(now('health'), value(weapon, 'damage'))]),
      ['Hits to the head to kill the player', hits(PLAYER_HEAD, now('damage'))],
      ['Hits to the torso to kill the player', hits(PLAYER_TORSO, now('damage'))],
      ['Slowest to fastest', range(now('speed'))],
      ['Runners, slowest to fastest', now('run_chance') > 0 ? range(Math.max(now('run_speed'), now('speed'))) : 'none run'],
      ['Of all zombies', shares ? `${Math.round((100 * now('share')) / shares)}%` : '0%'],
    ];
  }
  const kills = list('zombies').things.map((type) => [`Hits to kill: ${type.name}`, hits(value(type, 'health'), now('damage'))]);
  if (listId !== 'guns') return kills;
  return [
    ...kills,
    ['Shots a minute', Math.round(60 / now('fire_interval'))],
    ['Damage in a full magazine', tidy(now('damage') * now('magazine_size'))],
  ];
}

// ---- Drawing ----

function statRow(thing, stat) {
  const key = `${thing.id}-${stat.id}`;
  const original = thing.original[stat.id];
  const row = make('div', { className: 'stat' });
  const head = make('div', { className: 'stat-head' });
  row.append(head);
  let show;

  if (stat.options) {
    head.append(make('label', { textContent: stat.label, id: key }));
    const buttons = stat.options.map((option) => {
      const button = make('button', { type: 'button', textContent: option });
      button.addEventListener('click', () => set(thing, stat, option));
      return button;
    });
    const choice = make('div', { className: 'choice', role: 'group' }, ...buttons);
    choice.setAttribute('aria-labelledby', key);
    row.append(choice);
    show = (now) => buttons.forEach((button, i) => button.setAttribute('aria-pressed', stat.options[i] === now));
  } else {
    const box = make('input', { type: 'number', id: key, min: stat.min, max: stat.max, step: 'any', inputMode: stat.whole ? 'numeric' : 'decimal' });
    const slider = make('input', { type: 'range', min: stat.min, max: stat.max, step: stat.step });
    slider.setAttribute('aria-label', `${thing.name} ${stat.label}`);
    const step = (by, text, name) => {
      const button = make('button', { type: 'button', textContent: text });
      button.setAttribute('aria-label', `${name} ${stat.label}`);
      button.addEventListener('click', () => set(thing, stat, value(thing, stat.id) + by));
      return button;
    };
    head.append(
      make('label', { htmlFor: key }, stat.label, ...(stat.unit ? [' ', make('span', { className: 'unit', textContent: stat.unit })] : [])),
      step(-stat.step, '−', 'Lower'), box, step(stat.step, '+', 'Raise'),
    );
    slider.addEventListener('input', () => set(thing, stat, slider.valueAsNumber));
    box.addEventListener('change', () => set(thing, stat, Number.isFinite(box.valueAsNumber) ? box.valueAsNumber : value(thing, stat.id)));
    const track = make('div', { className: 'slider' }, slider);
    track.style.setProperty('--original', (original - stat.min) / (stat.max - stat.min));
    row.append(track);
    show = (now) => {
      box.value = now;
      slider.value = now;
    };
  }

  const back = make('button', { type: 'button', textContent: 'Reset' });
  back.setAttribute('aria-label', `Reset ${thing.name} ${stat.label}`);
  back.addEventListener('click', () => set(thing, stat, original));
  const was = make('div', { className: 'original' }, make('span', { textContent: `Originally ${withUnit(stat, original)}` }), back);
  row.append(make('p', { className: 'help', textContent: stat.help }), was);

  redraws.push(() => {
    const now = value(thing, stat.id);
    show(now);
    row.classList.toggle('changed', now !== thing[stat.id]);
    was.hidden = now === original;
  });
  return row;
}

// One stat of a closed card. The bar is the slider's, so a full one is as far as the slider goes.
function barRow(thing, stat) {
  const amount = make('span', { className: 'amount' });
  const row = make('div', { className: 'bar-row' }, make('span', { textContent: stat.label }));
  const share = (number) => (number - stat.min) / (stat.max - stat.min);
  const fill = make('span', { className: 'bar' });
  if (!stat.options) {
    fill.style.setProperty('--original', share(thing.original[stat.id]));
    row.append(fill);
  }
  row.append(amount);
  redraws.push(() => {
    const now = value(thing, stat.id);
    amount.textContent = withUnit(stat, now);
    if (!stat.options) fill.style.setProperty('--now', share(now));
    row.classList.toggle('changed', now !== thing[stat.id]);
  });
  return row;
}

function picture(listId, thing) {
  if (listId === 'zombies') {
    const walking = make('span', { className: 'zombie' });
    walking.style.backgroundImage = `url("zombies/${thing.id}.png?v=${VERSION}")`;
    return walking;
  }
  const icon = make('img', { src: `icons/${thing.id}.png?v=${VERSION}`, alt: '' });
  icon.addEventListener('error', () => icon.remove());
  return icon;
}

function card(listId, stats, thing) {
  // Only a button may be pressed, and a heading may hold one but not the other way round.
  const toggle = make('button', { type: 'button', className: 'card-head' }, picture(listId, thing),
    make('span', { className: 'name', textContent: thing.name }),
    ...(thing.ammo_type ? [make('span', { className: 'ammo', textContent: thing.ammo_type })] : []));
  const reset = make('button', { type: 'button', textContent: 'Reset all' });
  reset.setAttribute('aria-label', `Reset all of ${thing.name}`);
  reset.addEventListener('click', () => {
    for (const stat of stats) set(thing, stat, thing.original[stat.id]);
  });
  const summary = make('dl', { className: 'facts' });
  redraws.push(() => {
    reset.hidden = stats.every((stat) => value(thing, stat.id) === thing.original[stat.id]);
    summary.replaceChildren(...facts(listId, thing).flatMap(([name, amount]) => [make('dt', { textContent: name }), make('dd', { textContent: amount })]));
  });
  const bars = make('div', { className: 'bars' }, ...stats.map((stat) => barRow(thing, stat)));
  const body = make('div', { id: `body-${thing.id}` }, summary, ...stats.map((stat) => statRow(thing, stat)), reset);
  if (listId === 'zombies') {
    // Load alternate strips on demand. Previewing a look never edits stats.
    const walking = toggle.querySelector('.zombie');
    const next = make('button', { type: 'button', textContent: 'Next look · 1/5' });
    let look = 0;
    next.addEventListener('click', () => {
      look = (look + 1) % 5;
      const suffix = look ? `_${look}` : '';
      walking.style.backgroundImage = `url("zombies/${thing.id}${suffix}.png?v=${VERSION}")`;
      next.textContent = `Next look · ${look + 1}/5`;
    });
    body.prepend(next);
  }
  toggle.setAttribute('aria-controls', body.id);
  const section = make('section', { className: 'card' }, make('h3', {}, toggle), bars, body);

  const show = () => {
    const isOpen = opened.has(thing.id);
    section.classList.toggle('open', isOpen);
    toggle.setAttribute('aria-expanded', isOpen);
    bars.hidden = isOpen;
    body.hidden = !isOpen;
  };
  const flip = () => {
    if (!opened.delete(thing.id)) opened.add(thing.id);
    show();
  };
  toggle.addEventListener('click', flip);
  bars.addEventListener('click', flip);
  show();
  return section;
}

function historyOf(lists) {
  const entries = [];
  for (const change of data.history) {
    for (const { stats, things } of lists) {
      const thing = things.find((one) => one.id === change.owner);
      const stat = stats.find((one) => one.id === change.stat);
      if (!thing || !stat) continue;
      const back = make('button', { type: 'button', textContent: `Use ${withUnit(stat, change.before)}` });
      back.setAttribute('aria-label', `Set ${thing.name} ${stat.label} back to ${withUnit(stat, change.before)}`);
      back.addEventListener('click', () => set(thing, stat, change.before));
      redraws.push(() => { back.disabled = value(thing, stat.id) === change.before; });
      const when = new Date(change.at);
      entries.push(make('li', {}, make('div', {},
        `${thing.name}: ${stat.label.toLowerCase()} from ${change.before} to ${withUnit(stat, change.after)}`,
        make('time', { dateTime: when.toISOString(), textContent: when.toLocaleString([], { dateStyle: 'medium', timeStyle: 'short' }) })), back));
    }
  }
  return entries;
}

// The types of the weapons there are, in the order of their tabs.
function weaponTypes(lists) {
  const used = new Set(lists.flatMap(({ things }) => things.map((thing) => thing.type)));
  return [...new Set([...Object.keys(WEAPON_TYPES), ...used])].filter((type) => used.has(type));
}

function fillTabs(nav, choices, isOpen, address) {
  nav.replaceChildren(...choices.map(({ id, label }) => {
    const tab = make('button', { type: 'button', textContent: label });
    if (isOpen(id)) tab.setAttribute('aria-current', 'page');
    tab.addEventListener('click', () => { location.hash = address(id); });
    return tab;
  }));
}

// The address ends in #zombies, or in #weapons/pistol for one type of weapon, or in
// #models/furniture/couch for one model.
function draw() {
  const [areaId, ...rest] = location.hash.slice(1).split('/').map(decodeURIComponent);
  const [wanted = ''] = rest;
  const open = AREAS.find((one) => one.id === areaId) || AREAS[0];
  redraws = [];
  fillTabs(tabs, AREAS, (id) => id === open.id, (id) => id);
  tabs.querySelector('[aria-current]').scrollIntoView({ block: 'nearest', inline: 'nearest' });

  Models.leave();
  if (open.id === 'models') {
    typeTabs.hidden = true;
    Models.draw(rest);
    drawBar();
    return;
  }

  if (open.id === 'map' || open.id === 'buildings') {
    typeTabs.hidden = true;
    (open.id === 'map' ? DesignMap : Buildings).draw();
    drawBar();
    return;
  }

  let lists = open.lists.map(list);
  typeTabs.hidden = open.id !== 'weapons';
  if (!typeTabs.hidden) {
    typeTabs.setAttribute('aria-label', 'Types of weapon');
    const types = weaponTypes(lists);
    if (types.includes(wanted)) lastType = wanted;
    const type = types.includes(lastType) ? lastType : types[0];
    fillTabs(typeTabs, types.map((id) => ({ id, label: WEAPON_TYPES[id] || id })), (id) => id === type, (id) => `weapons/${encodeURIComponent(id)}`);
    typeTabs.querySelector('[aria-current]')?.scrollIntoView({ block: 'nearest', inline: 'nearest' });
    lists = lists.map((one) => ({ ...one, things: one.things.filter((thing) => thing.type === type) }));
  }

  const cards = lists.flatMap(({ id, stats, things }) => things.map((thing) => card(id, stats, thing)));
  const parts = [
    make('p', { className: 'note', textContent: 'Saved changes reach a player at the start of their next run. Tap a card to change its stats. The small mark on a bar or slider is where that stat started out.' }),
    make('div', { className: 'cards' }, ...cards),
  ];
  const entries = historyOf(lists);
  if (entries.length) parts.push(make('h2', { textContent: 'Latest changes' }), make('ul', { className: 'history' }, ...entries));
  area.replaceChildren(...parts);
  redraw();
}

// ---- Loading and saving ----

async function ask(options = {}, address = 'api/stats') {
  let reply;
  try {
    // Once the sign-in runs out, the answer is a redirect to the sign-in page.
    reply = await fetch(address, { redirect: 'manual', ...options });
  } catch {
    throw new Error('The server did not answer. Try again in a moment.');
  }
  if (reply.type === 'opaqueredirect' || reply.status === 401 || reply.status === 403) throw new Error('You are signed out. Reload the page to sign in again.');
  const answer = await reply.json().catch(() => ({}));
  if (!reply.ok) throw new Error(answer.error || 'The server had a problem. Try again in a moment.');
  return answer;
}

async function save() {
  saveButton.disabled = discardButton.disabled = true;
  area.inert = true;
  barText.textContent = 'Saving…';
  try {
    data = await ask({ method: 'PUT', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(draft) });
    draft = {};
    const at = scrollY;
    draw();
    scrollTo(0, at);
  } catch (error) {
    drawBar(`Not saved. ${error.message}`);
  }
  area.inert = false;
  saveButton.disabled = discardButton.disabled = false;
}

saveButton.addEventListener('click', save);
discardButton.addEventListener('click', () => {
  draft = {};
  redraw();
});
addEventListener('hashchange', () => {
  if (!data) return;
  draw();
  scrollTo(0, 0);
});
addEventListener('beforeunload', (event) => {
  if (Object.keys(draft).length) event.preventDefault();
});

ask().then((answer) => {
  data = answer;
  draw();
}, (error) => {
  area.replaceChildren(make('p', { className: 'error', textContent: error.message }));
});
