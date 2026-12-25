# Zombie types and their animations

What a new type of zombie needs. The types so far are a man and a woman, a fat and a muscular one of each, and the crawler, which goes on all fours. For how zombies behave, see the [game guide](game-guide.md#zombies-zombiegd).

## Animations

Every type's model must hold every clip marked "yes", under exactly this name. Crawlers have two others in place of the walks and `run`: see below. A missing one gives no error until a zombie tries to play it. `test_zombie_kinds` checks for them.

| Clip | Needed | Length | Plays | What it shows |
| --- | --- | --- | --- | --- |
| `idle` | yes | 3.6 s, loops | Standing about, the moment after noticing something, and after the player dies | Slumped and swaying, arms hanging |
| `walk_lurch` | yes | 1 s, loops | Walking to a noise, or chasing without running | Both arms out, the right foot dragging |
| `walk_stagger` | yes | 1 s, loops | The same | Legs wide, arms dangling, the body swinging from side to side |
| `walk_limp` | yes | 1 s, loops | The same | Hunched, a stiff left leg trailing, one arm reaching |
| `run` | yes | 1 s, loops | Chasing, for those that run | Bent far forward, long bounding strides, the arms clawing ahead in turn |
| `attack` | yes | 3 s, once: a second each for winding up, striking and recovering | The player is within its type's `attack_range` | It rears back with the right arm high, throws its whole body into one raking blow, and hangs there spent |
| `attack_left` | walkers | 3 s, once | The walker lacks its right hand | The left hand delivers the mirrored blow at the same instant |
| `hit` | yes | 0.6 s, once | A melee weapon hits it and it lives, or a shot breaks off its attack | Head and chest snap round and back, the arms fly up, and it catches itself on a step back. Not to be confused with `walk_stagger`, which is a way of walking |
| `rise_back` | yes | 2.4 s, once | A corpse gets up | From flat on its back, sitting up with a jerk |
| `rise_front` | yes | the same | The same | From its face, pushing itself onto its knees |
| `rise_side` | yes | the same | The same | From curled up on its left side |
| `rise_slumped` | yes | the same | The same | From sitting against a wall, legs out, chin on its chest |
| `rise_leaning` | yes | the same | The same | From sitting against a wall, sagging to one side with a knee up |

- **Walks:** each zombie is given one of the three at random and keeps it, so every type needs all three. Playback speeds up or slows down to match how fast the zombie moves.
- **Run:** all types share one, sped up or slowed down like the walks. How many of a type run, and how fast, are its `run_chance` and `run_speed`.
- **Crawlers** have `scurry`, a four-legged run, where the others walk, and `gallop` where the others run. So `speed` is how fast one runs, `run_chance` how many gallop and `run_speed` how fast. Both clips last 1 s and loop, with their strides in `ZombieModel.SCURRY` and `GALLOP`. Their other clips have the usual names and poses of their own, but they lie dead like everyone else.
- **Attack:** each second is sped up or slowed down to last as long as that part of the attack, which is a share (`Zombie.ATTACK_SHARES`) of its type's `attack_interval`. The blow lands at 1.5 s in the clip (`Zombie.CONTACT`), so a new attack must reach furthest there. The wind-up is the player's warning, so it must be easy to see from above.
- **Hit:** stretched to last as long as the weapon staggers (`MeleeWeapon.stagger_time()`). The zombie turns to face the player, is pushed back by `zombie.gd` and can do nothing else. Another hit starts it over. A shot plays it, briefly, only when it breaks off an attack.
- **Rise:** the first frame is also how a [corpse](game-guide.md#corpses-corpsegd) lies until it gets up, or for good. The last is the start of `idle`. A wall must fit `Corpse.WALL_GAP` behind the sitting ones. A new way of lying goes in `Corpse.LYING` or `SITTING`.
- **Death has no clip.** The body becomes a [ragdoll](game-guide.md#dead-zombies-ragdollgd) from whatever pose it was in.
- **Noticing the player or a shot has no clip.** It stands in `idle` for a moment under a "!" or "?".

## Adding a type

If it has the same skeleton, it gets all the animations for free: only its body is new.

1. **Body:** in `frontend/tools/make_characters.gd`, copy `_zombie_female()` as a start, and call the new function from `_init()`. End it with `_save(name, s, _zombie_animations())`. Pass the new kind to `_zombie_sculptor`. Keep the body near 1,000 triangles and use one shared clothing atlas for every injury. Check the flank and thigh rings in `tools/zombie_damage.gd` if the body proportions change.
2. **Files:** run the script, then the import, as its header says. Give the model a material like `zombie_female.tres`, and point to it from the `.glb.import` file as `zombie_female.glb.import` does.
3. **Stats:** a `.tres` file in `frontend/zombies/types/` and an entry with the same `id` in `backend/zombies.json`. `share` is how often it turns up. It then appears on the admin site by itself, and `frontend/tools/draw_zombies.gd` makes its picture there.
4. **Code:** add it to `Kind` and `TYPES` in `zombie.gd`, and to `BODIES` and `HEIGHTS` in `zombie_model.gd`.
5. **Test:** add how many hits it takes to `test_zombie_kinds`.

All types share the same collision shape, crawlers too: shots and swings are level, and would pass over a low one. `Zombie.hit_spot()` moves the blood and the end of the shot down to its back.

## Changing or adding animations

- The poses are functions in `make_characters.gd`, listed in `_zombie_animations()`. Clips that repeat end in `-loop` there. Godot drops that ending on import, and it is what makes them loop.
- **A new clip for all types:** add it to `_zombie_animations()`, a function that plays it to `ZombieModel`, the table above, and the check in `test_zombie_kinds`.
- **A new walk** also needs its stride in `ZombieModel.WALKS`, or the feet skate. The test measures it.
- **The run** has its stride in `ZombieModel.RUN`. The test measures that too.
- **A type that moves in its own way** needs a set of clips of its own, as in `_crawler_animations()`, and the names and strides of its ways of moving in `ZombieModel.become()`. If it folds up further than a person walking, it also needs joints for the ragdoll, like `CRAWLING_JOINTS`: a body that dies outside its limits is flung about.
- **A wider body**, like the fat and muscular ones: set `_build` in `make_characters.gd` before making it. It moves the shoulders and hips out, and `_make_room()` bends every pose to fit, so the arms reach round the belly and new clips need nothing extra, unless the body lies down: then its `girth` must lift it, as in the `_rise_from_` poses. In `zombie_model.gd`, set how thick its parts are for the ragdoll, as `FAT` and `MUSCULAR` do, or the dead body sinks into the ground. These bodies still fit the shared collision shape.
- **A dress or skirt** needs `skirt` in `_torso()`, so that it follows the thighs. One that hangs from the hips alone lets them poke through at every step.
- **Any other skeleton** must keep the bone names, with every bone upright at rest. `PARTS` in `ragdoll.gd` holds the bones' heights, which all types share.
