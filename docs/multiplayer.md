# Multiplayer

Mark said on 2026-12-23 that the game will be multiplayer: small groups first, one big world later. This is what has to move off the phone, what can stay, and in what order. It moves one whole system at a time, and the game stays playable after each. When a system is done, what is still true goes in the [game guide](game-guide.md) and is deleted here.

## Where it stands

| | System | |
| --- | --- | --- |
| 1 | **Shared world:** seed, starting place and exact map come from the backend | Done |
| 2 | **Game server and movement:** two people walking in the same street | Done |
| 3 | **Zombies and combat** | Done |
| 4 | **Items, ammo, health, energy, thirst, hunger, and the admin menu's powers** | Next |
| 5 | **Getting together:** names, inviting friends, rejoining | |

Other threads change the game meanwhile. Before changing something in the system being moved, ask the thread "Move game to multiplayer backend".

## The short version

Everyone in a game has the same world, sees the others and fights the same zombies, which run on the game's own server. Each phone still keeps its player's health, bars, ammo and items, and the backend stores the bars exactly as the phone reports them.

- **Must move to a server:** ammo and reloading, the four bars, what everyone carries, and the admin menu's powers.
- **Must be identical on the server and every phone:** the map, houses, furniture and cars. The same code builds them in both places, from the seed and map the backend gives. See [the game guide](game-guide.md#a-run-maingd).
- **Stays on the phone:** drawing, camera, controls, minimap, blood, ragdolls, bullet trails and menus.

## How heavy the server is

Measured on 2026-12-23 without a screen on a cloud machine, not on our VPS, with one player on the Zelienople test tile. A step is 1/60 s, so it must stay well under 16.7 ms.

| Situation | Average step | Slowest step |
| --- | --- | --- |
| No zombies | 1.3 ms | 6 ms |
| 45 zombies standing about | 2.3 to 2.8 ms | 13 ms |
| 45 zombies chasing | 5.8 to 6.4 ms | 38 ms |
| Sprinting, with new streets being built | 3.1 ms | 17 ms |

It used about 230 MB of memory. So one small group fits easily, and running the rules 30 times a second instead of 60 would roughly halve the work. Players spread out over the map cost more, since each needs their own streets and zombies. That is not measured yet. `backend/rooms.js` allows four games at once and 600 MB for each.

## What moves to the server

| What | Today | What has to change |
| --- | --- | --- |
| **Sprinting** | The server checks that nobody is faster than a sprint, but not whether they have the energy | The server counts energy, with the other bars |
| **Shooting and melee** | The server checks what the phone says was hit, but not ammo, reloading or energy, and takes the phone's word for how much hurt arms weaken a blow | It checks those too |
| **Damage and death** | The server says how hard a zombie hit. The phone works out the part of the body and the armor, and says when its player is dead | Decided on the server |
| **Health, energy, thirst, hunger** | The phone changes them, and reports them every five seconds. The backend checks only that they are in range | The server changes them. The phone only shows them |
| **Items, ammo, hotbar** | Exist only on the phone, and are lost on a reload | The server holds them and allows or refuses each move. Without this, items can be duplicated. The rules are already being split from the screen into `Belongings`, in the open inventory pull requests |
| **Admin menu** | Everyone sees it: go anywhere, be invincible, clear zombies, give items. It acts on the phone, and clearing zombies on the server for anyone who asks | The server must do these, and only for people who are allowed. Otherwise anyone can use them on everyone |
| **Who a player is** | A random id in the browser, which is also the only proof of being that player | Other players must never see it. Give each a separate public id and a name. Accounts can come later |

Finding weapons, ammo with weight and cost, and food are planned but not built. They should start out on the server.

## Still open about the world and movement

- **Working cars** are on the server, but it takes the phone's word that a lock was picked, and anyone can put a car down from the admin menu. Someone whose connection drops is out of their car.
- The first place a phone reports after connecting is believed. Once the server keeps players between connections, it should not be.
- A phone that fails to get a tile after several tries counts it as empty land, and then its streets differ from the others'. The server may then also put them back at walls they cannot see.
- A test should compare what a phone builds with what the server builds. Rounding could differ between them.
- If joining fails because of a bad connection, the phone starts a game of its own.

## Still open about zombies

- A chunk that everyone has left forgets who was killed there, and is filled again when someone comes back. In a lasting world the server should remember.
- Phones are told about zombies in dark buildings nearby, though they do not show them. A cheater could.
- Everyone starts in the same spot, and a game that is under way can be joined by anyone with its address, also by someone who has just died in it and reloads the page.

## What stays on the phone

- **Drawing:** chunk meshes, shaders, dark insides, trees, plants, furniture meshes, and the camera's tilt.
- **Controls:** sticks, tapping, aim assist and the aiming line. The phone sends only the direction aimed in.
- **Effects:** blood, muzzle flash, trails, animations and ragdolls. The server says who was hit, from where and how hard. Bodies may fall a little differently on each screen, which hurts nothing, as they block nobody.
- **Screen:** bars, hotbar, inventory, minimap and messages, showing what the server says. Which zombies are on the minimap stays personal.
- **Interactions,** such as picking a lock. The server gives out the level and seed of a lock, and decides what follows once it is told that it was solved.
- **Settings,** such as the touch style.

To make cheating harder, the server should send a phone only what is near it, and no zombies in dark buildings the player has not entered.

**Already in the right place:** stats of guns, melee weapons and zombies, the admin site, map data and address lookups. Damage goes by the server's stats, but phones still ask for their own to show and to aim with.

## What multiplayer breaks

- **What one player sees decides what happens.** `Town` hides zombies by the building the one player is in, and that same `visible` decides what a shot can be aimed at. That is right for the phone's own controls, but nothing on the server may ask it.
- **Updates.** A new build ends no game by itself, but a change to the backend cuts every connection for a few seconds. Those who still have the old page then go on alone, and are told to reload.

## Writing new features meanwhile

Keep what happens apart from how it is shown. A function that changes health, items or zombies should not read `Input`, the camera, the screen or `visible`, and should not assume there is only one player.

## Not decided

Ask Mark when the work reaches one of these. Do not guess.

- How many can be in a group. The server stops at eight for now, only to protect itself.
- What a player keeps from one run to the next.
- Whether players need accounts, or an invite link and a name are enough.
- Whether single-player without a connection must keep working.
