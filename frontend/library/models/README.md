# Models made by hand

A finished model that no script makes goes here: drawn in Blender, or by another tool or AI. It then shows up on the admin site, under Models, once it is merged. Scripts in `frontend/tools/` never touch this folder, so nothing overwrites it.

- Put it in the folder of its group: `furniture/`, `street/`, `cars/`, `trees/`, `plants/` or `yard/`. Make the folder if it is not there.
- One `.glb` file for each model, with its picture inside. The file's name in `snake_case` is its name: `old_couch.glb` becomes "Old Couch". It must not be the name of a model that is there already.
- It stands on the origin, faces -Z, and is as big as in the game: the player is 2.2 units tall.
- Its material needs a color picture, or a plain color. Pixels are 33 to a unit, like everything in the world.
- Run `frontend/tools/godot.sh --import` and commit the files Godot makes beside it.

Do not change `furniture.glb`, `street_objects.glb`, `cars.glb` or `clean_cars.glb` by hand: scripts make them, and the next run would undo it. A new version of one of those models goes here as a model of its own. The game does not use a model here until something places it.
