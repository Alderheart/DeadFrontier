# Multiplayer

Mark said on 2026-12-23 that the game will be multiplayer: small groups first, one big world later. This is what has to move off the phone, what can stay, and in what order. It moves one whole system at a time, and the game stays playable after each. When a system is done, what is still true goes in the [game guide](game-guide.md) and is deleted here.

## Where it stands

| | System | |
| --- | --- | --- |
| 1 | **Shared world:** seed, starting place and exact map come from the backend | Done |
| 2 | **Game server and movement:** two people walking in the same street | Done |
| 3 | **Zombies and combat** | Done |
| 4 | **Items, ammo, health, energy, thirst, hunger, and the admin menu's powers** | Done |
| 5 | **Getting together:** names, inviting friends, rejoining | Done |

Other threads change the game meanwhile. Before changing something in the system being moved, ask the thread "Move game to multiplayer backend".

## The short version

Everyone in a game has the same world, sees the others and fights the same zombies, which run on the game's own server. The server also keeps every player's health, bars, ammo and items. It forgets them when it ends, and the backend stores only the bars, as the phone reports them.

- **Must still move to a server:** what is kept of a player between games. Nothing proves who a player is but the secret in their browser.
- **Must be identical on the server and every phone:** the map, houses, furniture and cars. The same code builds them in both places, from the seed and map the backend gives. The heights of the land come with that map, and the height they count from is on the game (`ground`), so hills are the same for everyone. See [the game guide](game-guide.md#a-run-maingd).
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
| **Admin menu** | The server gives the items, makes someone invincible, changes the time and clears the zombies, for anyone who asks, as everyone has the menu | Only for people who are allowed. That needs to know who a player is. Changing buildings already needs a key from the admin site, because it lasts |
| **Who a player is** | A random id in the browser, which only the backend sees. The game server gets a key made from it, good for one game, and the others only a number and a name | Accounts, if they are wanted |

Ammo with weight and cost is planned but not built. It should start out on the server, as searching did (`ServerLoot`, see [looting.md](looting.md)). Eating, drinking and treatment already run there too.

## Still open about the world and movement

- **Working cars** are on the server, but it takes the phone's word that a lock was picked by someone with a pick, and anyone can put a car down from the admin menu. Someone whose connection drops is out of their car.
- The first place a phone reports is believed only of the first one in a game, whom the server does not tell where to begin.
- During a bad connection the server spares a player for up to 10 seconds (`GameServer.MOST_MERCY`) and lets them say they hit zombies farther from where it has them. A cheater can pretend to have one, but not for longer.
- A phone that fails to get a tile after several tries counts it as empty land, and then its streets differ from the others'. The server may then also put them back at walls they cannot see.
- A test should compare what a phone builds with what the server builds. Rounding could differ between them.
- If joining fails because of a bad connection, the phone starts a game of its own, and says so.

## Still open about items and health

- A server that has just started believes what the phone says its player has. So a cheater can bring anything into a game, but cannot get more once in it.
- The backend still gets the bars from the phone. The game server should save them, once it knows who a player is.
- Nothing can be dropped on the ground or handed to a friend yet, only left in a container. That belongs on the server too.
- What is in containers is lost when the server stops, as the rest of the game is.
- When someone goes on alone after losing the server, they keep what they had.

## Still open about zombies

- A chunk that everyone has left forgets who was killed there, and is filled again when someone comes back. In a lasting world the server should remember.
- Phones are told about zombies in dark buildings nearby, though they do not show them. A cheater could.
- A game that is under way can be joined by anyone with its address. Someone who died in it and comes back is still dead, unless they come with another browser.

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

- How many can be in a group. It is four for now (`GameServer.MAX_PLAYERS`), which Claude picked as light on the server.
- What a player keeps from one run to the next.
- Whether players need accounts. For now an invite link and a name are enough, which Claude picked as the quickest way to play.
- Whether single-player without a connection must keep working.
