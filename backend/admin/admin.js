// The admin page. What can be changed, and how far, comes from the backend
// (STATS in guns.js, melee.js and zombies.js), so a stat added there shows up
// here by itself.
'use strict';

const AREAS = [
  { id: 'weapons', label: 'Weapons', lists: ['guns', 'melee'] },
  { id: 'zombies', label: 'Zombies', lists: ['zombies'] },
];
const LIST_NAMES = { guns: 'Guns', melee: 'Melee weapons', zombies: 'Types of zombie' };
const PLAYER_HEALTH = 100;

let data = null;
// Changes not saved yet: { id: { stat: value } }.
let draft = {};
// Functions that bring what is on screen up to date with the draft.
let redraws = [];

const area = document.getElementById('area');
const tabs = document.getElementById('tabs');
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
const withUnit = (stat, amount) => (stat.unit ? `${amount} ${stat.unit}` : String(amount));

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
  if (listId === 'zombies') {
    const spread = now('speed_variation') / 100;
    const shares = list('zombies').things.reduce((sum, type) => sum + value(type, 'share'), 0);
    return [
      ...[...list('guns').things, ...list('melee').things].map((weapon) => [`Hits to kill with ${weapon.name}`, hits(now('health'), value(weapon, 'damage'))]),
      ['Hits to kill the player', hits(PLAYER_HEALTH, now('damage'))],
      ['Slowest to fastest', `${(now('speed') * (1 - spread)).toFixed(2)} to ${(now('speed') * (1 + spread)).toFixed(2)} m/s`],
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

function card(listId, stats, thing) {
  const isWeapon = listId !== 'zombies';
  const head = make('div', { className: 'card-head' });
  if (isWeapon) {
    const picture = make('img', { src: `icons/${thing.id}.png`, alt: '' });
    picture.addEventListener('error', () => picture.remove());
    head.append(picture);
  }
  head.append(make('div', {}, make('h3', { textContent: thing.name }),
    ...(isWeapon ? [make('p', { textContent: [thing.type, thing.ammo_type].filter(Boolean).join(', ') })] : [])));
  const reset = make('button', { type: 'button', textContent: 'Reset all' });
  reset.setAttribute('aria-label', `Reset all of ${thing.name}`);
  reset.addEventListener('click', () => {
    for (const stat of stats) set(thing, stat, thing.original[stat.id]);
  });
  head.append(reset);

  const summary = make('dl', { className: 'facts' });
  redraws.push(() => {
    reset.hidden = stats.every((stat) => value(thing, stat.id) === thing.original[stat.id]);
    summary.replaceChildren(...facts(listId, thing).flatMap(([name, amount]) => [make('dt', { textContent: name }), make('dd', { textContent: amount })]));
  });
  return make('section', { className: 'card' }, head, summary, ...stats.map((stat) => statRow(thing, stat)));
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

function draw() {
  const open = AREAS.find((one) => `#${one.id}` === location.hash) || AREAS[0];
  redraws = [];
  tabs.replaceChildren(...AREAS.map((one) => {
    const tab = make('button', { type: 'button', textContent: one.label });
    if (one === open) tab.setAttribute('aria-current', 'page');
    tab.addEventListener('click', () => { location.hash = one.id; });
    return tab;
  }));
  const lists = open.lists.map(list);
  const parts = [make('p', { className: 'note', textContent: 'Saved changes reach a player at the start of their next run. The small mark under a slider is where that stat started out.' })];
  for (const { id, stats, things } of lists) {
    parts.push(make('h2', { textContent: LIST_NAMES[id] || id }), make('div', { className: 'cards' }, ...things.map((thing) => card(id, stats, thing))));
  }
  const entries = historyOf(lists);
  if (entries.length) parts.push(make('h2', { textContent: 'Latest changes' }), make('ul', { className: 'history' }, ...entries));
  area.replaceChildren(...parts);
  redraw();
}

// ---- Loading and saving ----

async function ask(options = {}) {
  let reply;
  try {
    // Once the sign-in runs out, the answer is a redirect to the sign-in page.
    reply = await fetch('api/stats', { redirect: 'manual', ...options });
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
