# Multiplayer

Mark said on 2026-12-23 that the game will be multiplayer: small groups first, one big world later. This is what has to move off the phone, what can stay, and in what order. It moves one whole system at a time, and the game stays playable after each. When a system is done, what is still true goes in the [game guide](game-guide.md) and is deleted here.

## Where it stands

| | System | |
| --- | --- | --- |
| 1 | **Shared world:** seed, starting place and exact map come from the backend | Done |
| 2 | **Game server and movement:** two people walking in the same street | Being moved now |
| 3 | **Zombies and combat** | |
| 4 | **Items, ammo, health, energy, thirst, hunger, and the admin menu's powers** | |
| 5 | **Getting together:** names, inviting friends, rejoining | |

Other threads change the game meanwhile. Before changing something in the system being moved, ask the thread "Move game to multiplayer backend".

## The short version

Today every phone runs its own complete game. The backend gives everyone in a game the same world, serves stats, and stores the bars exactly as the phone reports them. Two people in the same game have the same streets but cannot see each other.

- **Must move to a server:** where players are, everything about zombies, every hit and all damage, ammo and reloading, the four bars, what everyone carries, and the admin menu's powers.
- **Must be identical on the server and every phone:** the map, houses, furniture and cars. The same code builds them in both places, from the seed and map the backend gives. See [the game guide](game-guide.md#a-run-maingd).
- **Stays on the phone:** drawing, camera, controls, minimap, blood, ragdolls, bullet trails and menus.

## Where it should run

**Proposal: run this same Godot project on the server, without a screen, beside the Node backend.** The server runs the zombies and decides what happens. The Node backend keeps doing what must outlive a game: map data, stats, players.

| Option | For | Against |
| --- | --- | --- |
| **Godot on the server** | Uses the existing zombies, paths, houses and combat. One set of rules | A new program to run and keep alive |
| Rewrite the rules in Node | One backend | Map, house, furniture, path and combat code would all exist twice and have to agree exactly |
| One player's phone runs the game | No server load | The game stops when that phone locks or loses signal, and that player can cheat |

Browsers cannot use Godot's usual UDP networking, only [WebSocket and WebRTC](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html). WebSocket is the simple choice, because [Cloudflare passes it through](https://developers.cloudflare.com/network/websockets/) as set up now. Its weakness is that one lost packet holds up those behind it, so on a bad phone connection others will stutter. Cloudflare also drops connections now and then, so rejoining must work from the start.

### How heavy it is

Measured on 2026-12-23 without a screen on a cloud machine, not on our VPS, with one player on the Zelienople test tile. A step is 1/60 s, so it must stay well under 16.7 ms.

| Situation | Average step | Slowest step |
| --- | --- | --- |
| No zombies | 1.3 ms | 6 ms |
| 45 zombies standing about | 2.3 to 2.8 ms | 13 ms |
| 45 zombies chasing | 5.8 to 6.4 ms | 38 ms |
| Sprinting, with new streets being built | 3.1 ms | 17 ms |

It used about 230 MB of memory. So one small group fits easily, and running the rules 30 times a second instead of 60 would roughly halve the work. Players spread out over the map cost more, since each needs their own streets and zombies. That is not measured, because `Town` can only follow one player.

## What moves to the server

| What | Today | What has to change |
| --- | --- | --- |
| **Movement and sprinting** | `Player._physics_process()` reads the keys, sticks and camera, and moves the player in the same function | Phones send what the player wants to do; the server moves them. The phone also moves its own player at once and corrects itself, or walking would feel late |
| **Shooting** | `Player.shoot()` picks the stray, casts the ray, and damages the zombie | The server does all three, and checks fire rate, ammo and reloading. It must allow for the shooter seeing zombies slightly in the past. The phone shows flash and trail at once |
| **Melee** | `Player.strike()` finds and hits zombies on the phone | The server runs the swing's timing and decides who is hit. The short freeze on a hit becomes only a picture |
| **Damage, stagger and death** | The zombie calls `Player.take_damage()` directly | Decided on the server and sent to everyone near |
| **Zombies** | `zombie.gd` thinks, moves and attacks, with one `target`: the one player | Runs only on the server; phones draw what they are told. It must choose between players, and needs a rule for when its target dies or leaves, as it never gives up a chase now |
| **Spawning** | `main.gd` fills a chunk out of sight of one player, 50 at most in the whole game | Out of sight of every player, with a limit that suits a group. Phones cannot work zombies out from the seed, because where they appear also depends on where the player is |
| **What has been killed** | Leaving a chunk empties it, and coming back fills it again (`_empty()`) | The server keeps a chunk while anyone is near and remembers it afterwards |
| **Corpses that get up** | Each phone decides when, by its own player (`corpse.gd`, `risen`) | The server decides, by whichever player comes near. Phones must not be told which bodies can rise |
| **Noise** | `shoot()` tells every zombie | The same, on the server, for any player's shot |
| **Health, energy, thirst, hunger** | The phone changes them, and reports them every five seconds. The backend checks only that they are in range | The server changes them. The phone only shows them |
| **Items, ammo, hotbar** | Exist only on the phone, and are lost on a reload | The server holds them and allows or refuses each move. Without this, items can be duplicated. The rules are already being split from the screen into `Belongings`, in the open inventory pull requests |
| **Admin menu** | Everyone sees it: go anywhere, be invincible, clear zombies, give items. It acts on the phone | The server must do these, and only for people who are allowed. Otherwise anyone can use them on everyone |
| **Who a player is** | A random id in the browser, which is also the only proof of being that player | Other players must never see it. Give each a separate public id and a name. Accounts can come later |

Finding weapons, ammo with weight and cost, and food are planned but not built. They should start out on the server.

## Still open about the shared world

- A phone that fails to get a tile after several tries counts it as empty land, and then its streets differ from the others'. Once the server runs the world, it should decide.
- A test should compare what a phone builds with what the server builds. Rounding could differ between them.
- If joining fails because of a bad connection, the phone starts a game of its own.

## What stays on the phone

- **Drawing:** chunk meshes, shaders, dark insides, trees, plants, furniture meshes, and the camera's tilt.
- **Controls:** sticks, tapping, aim assist and the aiming line. The phone sends only the direction aimed in.
- **Effects:** blood, muzzle flash, trails, animations and ragdolls. The server says who was hit, from where and how hard. Bodies may fall a little differently on each screen, which hurts nothing, as they block nobody.
- **Screen:** bars, hotbar, inventory, minimap and messages, showing what the server says. Which zombies are on the minimap stays personal.
- **Settings,** such as the touch style.

To make cheating harder, the server should send a phone only what is near it, and no zombies in dark buildings the player has not entered.

**Already in the right place:** stats of guns, melee weapons and zombies, the admin site, map data and address lookups. One change: a game should use one set of stats, held by the server, instead of each phone asking for its own.

## What multiplayer breaks

- **Pausing.** The inventory, the admin menu and an upright phone all pause the game (`_fit_screen()`). A shared game cannot pause, so a player can be attacked while sorting a bag.
- **Restarting.** Dying reloads the whole scene. In a group the others play on.
- **What one player sees decides what happens.** `Town` hides zombies by the building the one player is in, and that same `visible` decides whether a corpse may rise and what a shot can be aimed at. What is true and what one player sees must be separated.
- **One of everything.** `Town` builds around one player. `Zombie.target`, `Corpse.target`, the camera and the screen all assume one too.
- **Updates.** Merging puts a new build live within minutes. That would end games being played, and a phone with the old page open would disagree with a new server. Joining needs a version check, and updates should wait for games to end or warn people.

## Writing new features meanwhile

Keep what happens apart from how it is shown. A function that changes health, items or zombies should not read `Input`, the camera, the screen or `visible`, and should not assume there is only one player.

## Not decided

Ask Mark when the work reaches one of these. Do not guess.

- How many can be in a group.
- Whether players can hurt each other.
- What happens when one dies: watch, come back, or be revived. And whether the run ends only when all are dead.
- What a player keeps from one run to the next.
- Whether players need accounts, or an invite link and a name are enough.
- Whether single-player without a connection must keep working.
