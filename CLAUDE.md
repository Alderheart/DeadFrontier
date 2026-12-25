# Dead Frontier

A first-person zombie roguelike on real-world streets. Godot 4.8 and GDScript in `frontend/`, a small Node backend in `backend/`, server setup in `deploy/`. It is played in a browser, mostly on phones.

## Read before you change anything

1. [`docs/design-rules.md`](docs/design-rules.md): what Mark, who owns the game, has asked for. Do not break these.
2. [`docs/game-guide.md`](docs/game-guide.md): how the game fits together, and what else to check when you change a part.
3. [`docs/decisions.md`](docs/decisions.md): why the big choices were made. Search it before undoing or replacing something.

Adding a file? [`docs/folders.md`](docs/folders.md) says where it goes.

Working on weapons, ammo or progression? Read [`docs/weapons.md`](docs/weapons.md) too: Mark's plan, and what is still undecided.

Working on what can be found, or on anything that holds things? [`docs/looting.md`](docs/looting.md) has the plan and where the numbers are.

Working on apartment buildings? [`docs/apartments.md`](docs/apartments.md) has their rules.

The game will be multiplayer. Before building a feature that changes health, items, zombies or the world, read [`docs/multiplayer.md`](docs/multiplayer.md): what has to run on a server, and how to write new code so that it can move there.

Adding a type of zombie, or an animation for them? [`docs/zombies.md`](docs/zombies.md) lists every animation a type needs.

## Keep the docs true

Update them in the same pull request as the change:

- Mark states a preference or rule: add it to `design-rules.md`.
- You add, move or remove a system, or change how two of them meet: fix `game-guide.md`.
- You add a folder or change what one is for: fix `folders.md`.
- You choose between real alternatives, or drop something: add an entry to `decisions.md`.

Write down what the code cannot say: reasons, rules and connections. Leave out what a quick look at the code shows. A change that touches none of this needs no docs.

This repository is public. Keep out secrets, server access details, and any real address someone gave while testing.

## Working here

- Work on a branch and open a pull request. Never push to `main`: merging there puts a new build live within minutes.
- Run the tests: `CI=1 frontend/tools/test.sh`. It needs Godot 4.8 at `~/.local/bin/godot`. Leave out `CI=1` on the game's own server, where the script caps Godot's memory.
- Run some of them: `CI=1 frontend/tools/godot.sh --fixed-fps 60 --script res://tests/run_tests.gd -- test_hearing test_house`. On a fresh clone, run `CI=1 frontend/tools/godot.sh --import` first.
- A new test function must also be added to the list in `_run()` in `frontend/tests/run_tests.gd`, or it never runs.
- Commit the `.uid` and `.import` files Godot makes beside new scripts, shaders and textures.
- Comments are plain sentences that say why. `##` comments document classes, functions and constants.
