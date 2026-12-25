extends SceneTree
## Makes res://map/far/far_trees.png: a picture of each kind of tree from the side, for
## the cards that stand in for trees far off (see FarCell). Run it again after changing
## how trees or their leaves look. It draws real trees, so unlike the other tools it
## needs a screen. From frontend/:
##   godot --rendering-driver opengl3 --script res://tools/make_far_trees.gd
##   tools/godot.sh --import
## Where there is no screen, put `xvfb-run -a` in front of the first.
##
## A picture holds the tree's own colors with no light on them. The far view lights it
## as leaves are lit nearby. Each fills its square from side to side, whatever the shape
## of the tree, and the card is as wide as the tree.

## Pixels of one picture.
const CELL := Vector2i(128, 256)
## How much of its color a trunk keeps in the picture. Nearby it stands in the shadow of
## its crown for most of the day. The far view casts no shadows, so there it would
## shine in the sun.
const TRUNK_IN_SHADE := 0.45
const OUT := "res://map/far/far_trees.png"


func _initialize() -> void:
	# For its materials, which are the ones that trees are drawn with nearby.
	var town := Town.new()
	root.add_child(town)
	await process_frame # until it has made them
	town.first_person = true
	# No light of their own either.
	RenderingServer.global_shader_parameter_set("own_light", 0.0)
	var views: Array[SubViewport] = []
	for species: String in FarCell.SPECIES:
		views.append(_stage(species, town))
	for i in 4:
		await process_frame
	var sheet := Image.create(CELL.x * views.size(), CELL.y, false, Image.FORMAT_RGBA8)
	for i in views.size():
		var picture := views[i].get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, 0))
	sheet.save_png(ProjectSettings.globalize_path(OUT))
	print("%d trees in %s" % [views.size(), OUT])
	quit()


## A tree of average size on a stage of its own, with a camera that sees all of it.
func _stage(species: String, town: Town) -> SubViewport:
	var recipe: Dictionary = TreeKit.SPECIES[species]
	var tree := { "at": Vector2.ZERO, "kind": "yard", "species": species, "seed": _plain_seed(),
			"height": (recipe.height[0] + recipe.height[1]) / 2.0, "radius": (recipe.width[0] + recipe.width[1]) / 2.0 }
	var view := SubViewport.new()
	view.size = CELL
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var surroundings := WorldEnvironment.new()
	surroundings.environment = Environment.new()
	surroundings.environment.background_mode = Environment.BG_CLEAR_COLOR
	surroundings.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	surroundings.environment.ambient_light_color = Color.WHITE
	surroundings.environment.ambient_light_energy = 1.0
	view.add_child(surroundings)
	var high: float = tree.height * FarCell.TREE_ROOM
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = high
	camera.position = Vector3(0.0, high / 2.0, 40.0)
	camera.far = 80.0
	view.add_child(camera)
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	TreeKit.build(tree, wood, leaves, MeshBuilder.new())
	for i in wood.colors.size():
		wood.colors[i] = wood.colors[i].darkened(1.0 - TRUNK_IN_SHADE)
	var whole := Node3D.new()
	# Squeezed or stretched so that the tree's width is the picture's.
	var wide: float = high * CELL.x / CELL.y / 2.0 / (tree.radius * FarCell.TREE_ROOM)
	whole.scale = Vector3(wide, 1.0, wide)
	view.add_child(whole)
	for part: Array in [[wood, town._materials.trunk], [leaves, town._materials.foliage]]:
		var drawn := MeshInstance3D.new()
		drawn.mesh = part[0].commit()
		drawn.material_override = part[1]
		whole.add_child(drawn)
	return view


## A seed whose tree has just the color of its kind, neither lighter nor yellower (see
## TreeKit.build): the far view gives each tree its own shade.
func _plain_seed() -> int:
	var rng := RandomNumberGenerator.new()
	for tried in range(1, 100000):
		rng.seed = tried
		rng.randf()
		if absf(rng.randf_range(-0.08, 0.08)) < 0.004 and absf(rng.randf_range(-0.025, 0.02)) < 0.002:
			return tried
	return 1
