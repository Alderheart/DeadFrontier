// Makes a game and joins it the way a phone does, to check that game servers start.
//   node backend/tools/join-game.js http://127.0.0.1:8070
//
// With no build to name, the server's answer is that this is another build of the
// game, which it can only give when all of it works.

'use strict';
const OTHER_BUILD = 4001;
const HELLO = 0;
const WAIT_MS = 25 * 1000;

async function main(backend) {
  const reply = await fetch(`${backend}/api/games`, { method: 'POST', body: JSON.stringify({ lat: 40.7945, lon: -80.1365 }) });
  const { id } = await reply.json();
  const code = await new Promise((resolve) => {
    const socket = new WebSocket(`${backend.replace('http', 'ws')}/api/games/${id}/play`);
    const hello = JSON.stringify({ build: 'none', key: '0123456789abcdef' });
    socket.onopen = () => socket.send(Buffer.concat([Buffer.from([HELLO]), Buffer.from(hello)]));
    socket.onclose = (event) => resolve(event.code);
    setTimeout(resolve, WAIT_MS, 'nothing');
  });
  console.log(code === OTHER_BUILD ? 'The game server answers' : `The game server does not answer as it should (${code})`);
  process.exit(code === OTHER_BUILD ? 0 : 1);
}

main(process.argv[2] || 'http://127.0.0.1:8070');
