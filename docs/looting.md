# Looting

Mark asked for it on 2026-12-25: furniture to loot first, then a yellow highlight on it and on the trunks of cars, which can be looted too. Later that day Mark said that everything was lootable, and asked for about 1 in 15 things to be. The other numbers and choices below are ours, a first guess for Mark to change.

## How it plays

- About 1 in 15 pieces of furniture and trunks can be looted, others in each run. Only those are highlighted, and the rest do not open. The same ones are lootable for everyone in a game.
- In front of something highlighted there is a round button with a magnifying glass, or the key E. The one nearest the middle of the view is searched.
- It opens in the inventory, with its room on the left where the body otherwise is. A tap takes a thing, **Take all** takes what fits, and things can be dragged both ways. So a cupboard can also be used to leave things in, for a friend or for later in the run.
- Food and medicine must be taken out before they are used, as the bars they go on are not shown meanwhile.
- Its drawers and doors then stand open. Once it is empty it loses the highlight. Both are the same for everyone in the game.
- A working car's trunk opens once its lock is picked, and not while someone sits in it. Wrecks are never locked.
- Someone alone has the game paused meanwhile. With friends it goes on, and being pushed away shuts it.

## Changing what is found

All of it is in [`loot_rules.gd`](../frontend/loot/loot_rules.gd): one line for each kind of container.

- `ONE_IN`: one in this many things can be looted.
- `room`: how many cells it has.
- `tries` and `chance`: so many times something may be in it, and how likely it is each time. If that leaves it empty it gets one thing anyway: with so few to loot, an empty one would be a letdown.
- `finds`: what it can be, and how common each thing is beside the others. A 4 comes up twice as often as a 2. A new item needs only its id here.

`test_containers` prints what 400 of each kind have in them, and how many things can be looted.

What we chose:

- Food and water are in kitchens, shops, boxes and trunks. Medicine is mostly in bathrooms and first-aid cabinets, and tools on racks, workbenches and in trunks. Vending machines only have snacks and water.
- Pistols are rare. The Bobcat is in nightstands, filing cabinets, cash registers and safes. The Glock 19 is in trunks, about 1 in 50 that can be looted, and rarely in a safe. The M1911 is only in trunks, as often. They are loaded.
- The Ruger rifle is found nowhere yet, as Mark has not said where it stands in the progression.
- There is no ammo to find, as reloading is still free.
- Backpacks, vests, cargo pants and clothes are in boxes, racks, lockers, crates, dressers, wardrobes, washing machines and trunks.
- Safes also have bandages and lock picks. They open like anything else, without a code. Trash cans have a little food and water.
- Nothing fills up again during a run.

## How it is built

- `Containers` says what can be reached from a spot, and decides what is in each container when it is first opened. The game server has one, seeded with a secret, so that no phone can work out what is where. A phone that plays alone has its own.
- `Searching` is the player's side: the button, opening and shutting. `ServerLoot` is the server's.
- The open container is a `Gear` that nobody wears, in `Belongings.found`. So things move in and out by the same rules as between pockets, and the server checks them with the same code.
- When a friend changes something in a container that the player has open too, the player gets everything anew, as after a refusal: see `ServerLoot.share()`.
- `Containers.is_lootable()` picks what can be looted, from the run's seed and the container's key. So phones and the server agree without a word. A cheater could work out which ones, but the highlight shows that anyway, and not what is inside.
- `WorldMap.searched` has the look: furniture and cars are drawn by it.

## Not decided

- Whether searching should take time, or make noise.
- Whether friends should each find their own things. Now whoever comes first gets them.
- Whether trunks should be shown open. They have no hollow inside yet.
