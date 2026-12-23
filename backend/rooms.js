// Rooms: the game servers, one process for each game that someone is in. A phone opens
// a WebSocket to /api/games/{id}/play. This starts the game's server if it is not
// running, and passes everything on to it without looking inside. A server ends itself
// when everyone has left (frontend/online/game_server.gd).
//
// Without the program, or with too many games running, phones play on alone.

'use strict';
const net = require('node:net');
const { spawn } = require('node:child_process');

const READY = /^GAME SERVER READY (\d+)$/m;
const START_TIME_MS = 20 * 1000;
// Each takes about 250 MB, and the VPS runs other things too.
const MAX_ROOMS = 4;
const MEMORY_MAX = '600M';

class Rooms {
  // `command` is the program and its arguments. `backend` is where it finds this server.
  // `scoped` gives each room a memory limit of its own through systemd. Otherwise they
  // would share the backend's, and a heavy game could take the backend down.
  constructor(command, { backend, max = MAX_ROOMS, scoped = false, startTime = START_TIME_MS }) {
    this.command = command;
    this.backend = backend;
    this.max = max;
    this.scoped = scoped;
    this.startTime = startTime;
    this.rooms = new Map();
  }

  // The port of a game's server, which is started if need be. Null when there is none.
  port(id) {
    if (!this.rooms.has(id)) {
      if (this.rooms.size >= this.max) return Promise.resolve(null);
      this.rooms.set(id, this.start(id));
    }
    return this.rooms.get(id);
  }

  async start(id) {
    let port = await this.run(id, this.scoped);
    if (port === null && this.scoped) {
      console.warn('A game server did not start with systemd-run, so trying without');
      port = await this.run(id, false);
      if (port !== null) this.scoped = false;
    }
    if (port === null) this.rooms.delete(id);
    return port;
  }

  run(id, scoped) {
    const command = scoped
      ? ['systemd-run', '--user', '--scope', '--quiet', '--collect', '-p', `MemoryMax=${MEMORY_MAX}`, '-p', 'MemorySwapMax=0', '--', ...this.command]
      : this.command;
    return new Promise((resolve) => {
      const child = spawn(command[0], command.slice(1), {
        env: { ...process.env, DEAD_FRONTIER_GAME: id, DEAD_FRONTIER_BACKEND: this.backend },
        stdio: ['ignore', 'pipe', 'pipe'],
      });
      let said = '';
      let ready = false;
      const timer = setTimeout(() => child.kill('SIGKILL'), this.startTime);
      const log = (text) => text.split('\n').filter((line) => /error/i.test(line)).forEach((line) => console.warn(`Game ${id.slice(0, 3)}...: ${line}`));
      child.stdout.setEncoding('utf8').on('data', (text) => {
        if (ready) return;
        said = (said + text).slice(-4000);
        const found = said.match(READY);
        if (!found) return;
        ready = true;
        clearTimeout(timer);
        resolve(Number(found[1]));
      });
      child.stderr.setEncoding('utf8').on('data', log);
      child.on('error', (error) => {
        console.warn('A game server did not start:', error.message);
        clearTimeout(timer);
        resolve(null);
      });
      child.on('exit', () => {
        clearTimeout(timer);
        if (ready) this.rooms.delete(id);
        resolve(null); // means nothing once it was ready
      });
    });
  }

  // Joins a phone's connection to the server of its game. `request` is the one that asks
  // to become a WebSocket, and is passed on as it came.
  async connect(id, request, socket, head) {
    socket.on('error', () => socket.destroy());
    const port = await this.port(id);
    if (socket.destroyed) return;
    if (port === null) return refuse(socket, 503, 'Service Unavailable');
    const room = net.connect(port, '127.0.0.1');
    room.setNoDelay(true);
    socket.setNoDelay(true);
    socket.setTimeout(0);
    room.on('error', () => socket.destroy());
    room.on('close', () => socket.destroy());
    socket.on('close', () => room.destroy());
    room.on('connect', () => {
      const headers = [];
      for (let i = 0; i < request.rawHeaders.length; i += 2) headers.push(`${request.rawHeaders[i]}: ${request.rawHeaders[i + 1]}`);
      room.write(`GET / HTTP/1.1\r\n${headers.join('\r\n')}\r\n\r\n`);
      if (head.length) room.write(head);
      room.pipe(socket);
      socket.pipe(room);
    });
  }
}

function refuse(socket, status, why) {
  socket.end(`HTTP/1.1 ${status} ${why}\r\nConnection: close\r\nContent-Length: 0\r\n\r\n`);
}

module.exports = { Rooms, refuse };
