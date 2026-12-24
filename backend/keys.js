// Keys that let a device change the world for everyone, from the admin menu in the game.
//
// Everybody who plays has that menu, and nothing proves who a player is. The admin site,
// which only Mark can open, makes a link with a key in it. The device that opens the link
// keeps the key, and sends it with each change. Only hashes are stored here.

'use strict';
const crypto = require('node:crypto');

const KEY = /^[0-9a-f]{32}$/;

const hashOf = (key) => crypto.createHash('sha256').update(key).digest('hex');

class Keys {
  constructor(store) {
    this.store = store;
  }

  // A new key. It cannot be read again later.
  make() {
    const key = crypto.randomBytes(16).toString('hex');
    this.store.putAdminKey(hashOf(key));
    return key;
  }

  fits(key) {
    return typeof key === 'string' && KEY.test(key) && this.store.hasAdminKey(hashOf(key));
  }

  count() {
    return this.store.countAdminKeys();
  }

  forgetAll() {
    this.store.dropAdminKeys();
  }
}

module.exports = { Keys };
