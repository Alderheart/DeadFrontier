// The Buildings area of the admin page. Buildings themselves are changed in the game,
// standing in them. This makes the link that lets a device do so (the backend's keys.js).
// Uses the helpers of admin.js.
'use strict';

const Buildings = (() => {
  async function ask(method) {
    const reply = await fetch('/api/keys', { method, headers: { 'Content-Type': 'application/json' } });
    const answer = await reply.json();
    if (!reply.ok) throw new Error(answer.error);
    return answer;
  }

  async function draw() {
    const outcome = make('p', { className: 'note', role: 'status', textContent: 'Loading…' });
    const link = make('p');
    const unlock = make('button', { type: 'button', className: 'primary', textContent: 'Make a link' });
    const lock = make('button', { type: 'button', textContent: 'Lock every device' });
    area.replaceChildren(
      make('p', { className: 'note', textContent: 'To change a building, stand in it in the game and open Settings, Admin, Building. A device can only save changes once it has been unlocked: make a link and open it on that device, in the browser you play in. Whoever opens the link can change buildings, so do not share it.' }),
      make('div', { className: 'buttons' }, unlock, lock),
      link,
      outcome,
    );
    const act = async (method) => {
      unlock.disabled = lock.disabled = true;
      try {
        const answer = await ask(method);
        link.replaceChildren(...(answer.link ? [make('a', { href: answer.link, textContent: 'Unlock this device and open the game' }),
          make('p', { className: 'note', textContent: 'For another device, copy the link’s address and open it there.' })] : []));
        outcome.textContent = answer.devices ? `Links that work: ${answer.devices}` : 'No device can change buildings now.';
        lock.disabled = !answer.devices;
      } catch (error) {
        outcome.textContent = `That did not work: ${error.message}`;
        lock.disabled = false;
      }
      unlock.disabled = false;
    };
    unlock.addEventListener('click', () => act('POST'));
    lock.addEventListener('click', () => act('DELETE'));
    await act('GET');
  }

  return { draw };
})();
