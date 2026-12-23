// Run with: node --test 'backend/tests/*.test.js'
'use strict';
const { test } = require('node:test');
const assert = require('node:assert');
const http = require('node:http');
const { Rooms } = require('../rooms');

// Stands in for the game's program. It says which game it is to whoever connects, repeats
// what they send, and ends when they leave.
const ROOM = `
  const server = require('node:net').createServer((socket) => {
    socket.once('data', () => {
      socket.write('HTTP/1.1 101 Switching Protocols\\r\\nConnection: Upgrade\\r\\nUpgrade: websocket\\r\\n\\r\\n' + process.env.DEAD_FRONTIER_GAME + ' ');
      socket.pipe(socket);
    });
    socket.on('error', () => {});
    socket.on('close', () => process.exit());
  }).listen(0, '127.0.0.1', () => console.log('hello\\nGAME SERVER READY ' + server.address().port));
`;

async function setUp(t, command, options = {}) {
  const rooms = new Rooms(command, { backend: 'http://127.0.0.1:1', ...options });
  const server = http.createServer();
  server.on('upgrade', (request, socket, head) => rooms.connect(request.url.slice(1), request, socket, head));
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  t.after(() => server.close());
  const join = (id) => new Promise((resolve, reject) => {
    const request = http.get({ port: server.address().port, path: `/${id}`, headers: { Connection: 'Upgrade', Upgrade: 'websocket' } });
    request.on('response', (reply) => resolve(reply.statusCode));
    request.on('upgrade', (reply, socket, head) => {
      let text = head.toString();
      socket.on('data', (data) => { text += data; });
      resolve({ socket, text: () => text });
    });
    request.on('error', reject);
  });
  return { rooms, join };
}

async function until(done) {
  for (let i = 0; i < 200 && !done(); i++) await new Promise((resolve) => setTimeout(resolve, 20));
  assert.ok(done());
}

test('everyone in a game reaches the same server, and it goes when they leave', async (t) => {
  const { rooms, join } = await setUp(t, [process.execPath, '-e', ROOM], { max: 1 });
  const [one, two] = await Promise.all([join('first'), join('first')]);
  one.socket.write('hi');
  await until(() => one.text() === 'first hi' && two.text() === 'first ');
  assert.equal(rooms.rooms.size, 1);
  assert.equal(await join('second'), 503, 'no more games than fit');
  one.socket.destroy();
  two.socket.destroy();
  await until(() => rooms.rooms.size === 0);
  const later = await join('second');
  await until(() => later.text() === 'second ');
  later.socket.destroy();
  await until(() => rooms.rooms.size === 0);
});

test('without the program, or when it fails, phones are told so', async (t) => {
  const missing = await setUp(t, ['/no/such/program']);
  assert.equal(await missing.join('first'), 503);
  assert.equal(missing.rooms.rooms.size, 0, 'and the next one may try again');
  const stuck = await setUp(t, [process.execPath, '-e', 'setInterval(() => {}, 1000)'], { startTime: 200 });
  assert.equal(await stuck.join('first'), 503);
  const failing = await setUp(t, [process.execPath, '-e', 'process.exit(1)']);
  assert.equal(await failing.join('first'), 503);
});
