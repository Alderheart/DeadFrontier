extends SceneTree
## Headless gameplay checks. Run with tools/test.sh.

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await test_movement()
	await test_shooting()
	await test_zombies_idle_until_close()
	await test_house()
	await test_real_map()
	await test_magazine()
	await test_landscape()
	await test_wave_and_upgrade()
	await test_same_seed_same_arena()
	await test_touch()
	print("FAILED: %d" % failures if failures else "ALL TESTS PASSED")
	quit(1 if failures else 0)


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


## Starts a run on the offline map, or on `map` if given.
func new_game(seed_value := 7, map: MapData = null) -> Node3D:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	game.run_seed = seed_value
	game.offline = true
	game.map = map
	root.add_child(game)
	game.player.mouse_aim = false
	if not game.started:
		await game.map_ready
	# The navigation server takes the navmesh on in the background, over a few
	# updates, and answers from the last test's map until then. Wait until the
	# updates stop and paths work.
	var nav := game.get_world_3d().navigation_map
	var here: Vector3 = game.player.global_position
	var last := -1
	var steady := 0
	for i in 300:
		await physics_frame
		var iteration := NavigationServer3D.map_get_iteration_id(nav)
		steady = steady + 1 if iteration == last else 0
		last = iteration
		if steady >= 5 and NavigationServer3D.map_get_path(nav, here, here + Vector3(2, 0, 0), true).size() > 0:
			break
	await frames(3)
	return game


## The map test tile is OpenStreetMap data, (c) OpenStreetMap contributors (ODbL).
func fixture_map() -> MapData:
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile := VectorTile.decode(bytes, PackedStringArray(MapLoader.LAYERS))
	var tiles: Array[Dictionary] = [{ "x": 4544, "y": 6155, "tile": tile }]
	return MapData.from_tiles(tiles, 40.7945, -80.1365, 60.0)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func test_movement() -> void:
	var game := await new_game()
	var camera := root.get_camera_3d()
	var before := camera.unproject_position(game.player.global_position)
	var start: Vector3 = game.player.global_position
	Input.action_press("move_up")
	await frames(20)
	Input.action_release("move_up")
	check(game.player.global_position.distance_to(start) > 1.0, "player moves")
	# Project both points with one camera pose, so the follow does not matter.
	var after := camera.unproject_position(game.player.global_position)
	var origin := camera.unproject_position(start)
	check(after.y < origin.y and absf(after.x - origin.x) < 1.0, "up moves straight up the screen")
	check(before != Vector2.ZERO, "camera is active")
	check(is_zero_approx(camera.global_rotation.y), "the camera looks straight along the grid")
	var zombie := keep_one_zombie(game)
	zombie.set_physics_process(false)
	for spot: Vector3 in [Vector3(25, 0, 0), Vector3(-25, 0, 0), Vector3(0, 0, 58)]:
		zombie.global_position = game.player.global_position + spot
		await process_frame
		await process_frame
		var aim := Vector2.from_angle(game.hud.get_node("Pointer")._angle)
		check(game.hud.get_node("Pointer")._shown and aim.dot(Vector2(spot.x, spot.z).normalized()) > 0.95, "the arrow points to a zombie at %s" % spot)
	game.free()


func test_shooting() -> void:
	var game := await new_game()
	var zombie := keep_one_zombie(game)
	zombie.set_physics_process(false)
	zombie.global_position = Vector3(0, 0, -3)
	await frames(2)
	game.player.aim_at(zombie.global_position)
	Input.action_press("shoot")
	await frames(2)
	check(zombie.health < zombie.max_health, "a shot damages the zombie")
	await frames(120)
	Input.action_release("shoot")
	check(game.kills == 1, "enough shots kill it")
	game.free()


func test_zombies_idle_until_close() -> void:
	var game := await new_game()
	var zombies := get_nodes_of_type(game)
	check(zombies.size() == 8, "the whole wave is there from the start")
	var before := zombies.map(func(z: Zombie) -> Vector3: return z.global_position)
	await frames(60 * 10)
	check(zombies.map(func(z: Zombie) -> Vector3: return z.global_position) == before, "far zombies stay put")
	check(game.player.health == game.player.max_health, "and leave the player alone")

	var zombie := keep_one_zombie(game)
	var player: Player = game.player
	player.global_position = Vector3.ZERO
	zombie.global_position = Vector3(0, 0, Zombie.NOTICE_RANGE + 0.5)
	await frames(30)
	check(zombie.state == Zombie.State.IDLE, "just out of range, it stays idle")
	zombie.global_position = Vector3(0, 0, Zombie.NOTICE_RANGE - 0.5)
	await frames(2)
	check(zombie.state == Zombie.State.CHASING and zombie.alert_mark.visible, "in range, it notices")
	await frames(60 * 40)
	check(game.state == game.State.DEAD and game.hud.panel.visible, "it hunts down an idle player")
	game.free()

	game = await new_game()
	zombie = keep_one_zombie(game)
	zombie.take_damage(1.0)
	check(zombie.state == Zombie.State.CHASING, "shooting a far zombie wakes it")
	var start := zombie.global_position.distance_to(game.player.global_position)
	await frames(60 * 4)
	check(zombie.global_position.distance_to(game.player.global_position) < start - 4.0, "and it finds its way to you")
	check(not zombie.alert_mark.visible, "the alert mark goes away")
	game.free()


func test_house() -> void:
	var game := await new_game()
	var town: Town = game.town
	var player: Player = game.player
	var inside := func(z: Zombie) -> bool: return town.building_at(z.global_position) == 0
	var indoors := get_nodes_of_type(game).filter(inside)
	check(indoors.size() == 3, "some zombies wait in the house")
	check(town.active_building == -1 and town.reveal_amount() == 0.0, "the house starts dark")
	await frames(10)
	check(indoors.all(func(z: Zombie) -> bool: return not z.visible), "zombies in the dark are hidden")

	var zombie := keep_one_zombie(game)
	var door := Vector3(0, 0, -8) # the front door, straight up from the start
	zombie.global_position = door + Vector3(-6, 0, -1.5) # behind the front wall
	player.global_position = door + Vector3(-6, 0, 1.5)
	await frames(30)
	check(zombie.state == Zombie.State.IDLE, "a zombie cannot see through a wall")
	zombie.alert()
	zombie.speed = 4.0
	player.max_health = 1.0e6
	player.health = 1.0e6
	await frames(60 * 12)
	check(player.health < player.max_health, "but once awake it finds the way out by the door")

	zombie.global_position = Vector3(25, 0, 25)
	zombie.set_physics_process(false)
	player.global_position = door + Vector3(0, 0, 1.5)
	await frames(30)
	check(town.active_building == -1, "standing outside the door shows nothing")
	Input.action_press("move_up")
	await frames(30)
	Input.action_release("move_up")
	check(town.building_at(player.global_position) == 0, "the player walks in through the door")
	await frames(30)
	check(town.active_building == 0 and town.reveal_amount() == 1.0, "and the inside appears")
	check(town.walls_material.get_shader_parameter("cut") == 1.0, "walls in front of the camera drop")
	player.global_position = door + Vector3(0, 0, 3)
	await frames(30)
	check(town.active_building == -1 and town.reveal_amount() == 0.0, "leaving makes it dark again")
	check(town.walls_material.get_shader_parameter("cut") == 0.0, "and the walls go back up")

	# Every room can be reached, so no zombie can get stuck out of reach.
	var nav := game.get_world_3d().navigation_map
	var rooms := [Vector3(-9, 0, -16), Vector3(1, 0, -16), Vector3(-4, 0, -13), Vector3(-8, 0, -9), Vector3(-1, 0, -9)]
	var reachable := rooms.all(func(room: Vector3) -> bool:
		var path := NavigationServer3D.map_get_path(nav, Vector3.ZERO, room, true)
		return not path.is_empty() and path[-1].distance_to(room) < 0.8)
	check(reachable, "every room connects to the outside")
	game.free()


func test_real_map() -> void:
	var start := Time.get_ticks_msec()
	var map := fixture_map()
	print("     building the map took %d ms" % (Time.get_ticks_msec() - start))
	check(map.buildings.size() >= 20, "a real town has its buildings (%d)" % map.buildings.size())
	check(map.roads.size() >= 5, "and its roads (%d)" % map.roads.size())
	check(map.credit.contains("OpenStreetMap"), "and credits OpenStreetMap")
	var bounds := Rect2(-map.half_size, -map.half_size, map.half_size * 2.0, map.half_size * 2.0)
	check(map.half_size >= 60.0 and map.half_size <= 85.0, "the map grows a little to fit buildings whole (%.0f m)" % map.half_size)
	check(map.buildings.all(func(o: PackedVector2Array) -> bool: return bounds.grow(-2.0).encloses(MapData._bounds_of(o))), "every building is inside the map")
	var doors := {}
	for wall in map.walls:
		if wall.door:
			doors[wall.building] = true
	check(doors.size() >= map.buildings.size() * 0.8, "nearly every building has a door (%d of %d)" % [doors.size(), map.buildings.size()])
	check(map.is_open(map.start, 1.5) and map.start.length() < 30.0, "the player starts outdoors near the middle")
	check(MapData.tiles_around(40.7945, -80.1365, 60.0) == [Vector2i(4544, 6155)], "one tile covers the map")

	start = Time.get_ticks_msec()
	var game := await new_game(7, map)
	print("     building the town took about %d ms" % (Time.get_ticks_msec() - start))
	var town: Town = game.town
	check(game.hud.credit.text.contains("OpenStreetMap"), "the credit is on screen")
	check(Vector2(game.player.global_position.x, game.player.global_position.z).distance_to(map.start) < 0.5, "the player is at the start")
	var nav := game.get_world_3d().navigation_map
	var unreachable := 0
	for building: int in doors:
		var points := town.random_indoor_points(RandomNumberGenerator.new(), 1, Vector3(999, 0, 999))
		var inside := Vector3.ZERO
		for attempt in 50:
			var rng := RandomNumberGenerator.new()
			rng.seed = attempt
			var rect := MapData._bounds_of(map.buildings[building])
			var spot := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
			if Geometry2D.is_point_in_polygon(spot, map.buildings[building]) and not town._near_wall(building, spot, 0.7):
				inside = Vector3(spot.x, 0, spot.y)
				break
		var path := NavigationServer3D.map_get_path(nav, game.player.global_position, inside, true)
		if path.is_empty() or path[-1].distance_to(inside) > 1.0:
			unreachable += 1
	check(unreachable <= doors.size() / 10, "zombies can walk into buildings with doors (%d of %d unreachable)" % [unreachable, doors.size()])
	var indoors := get_nodes_of_type(game).filter(func(z: Zombie) -> bool: return town.building_at(z.global_position) >= 0)
	check(indoors.size() == 3, "zombies wait inside real buildings")

	# Walk in through a door.
	var wall: Dictionary = map.walls.filter(func(w: Dictionary) -> bool: return w.door)[0]
	var middle: Vector2 = (wall.a + wall.b) / 2.0
	var across: Vector2 = (wall.b - wall.a).orthogonal().normalized()
	if not Geometry2D.is_point_in_polygon(middle + across, map.buildings[wall.building]):
		across = -across
	keep_one_zombie(game).global_position = Vector3(999, 0, 999)
	game.player.global_position = Vector3(middle.x - across.x * 1.5, 0, middle.y - across.y * 1.5)
	game.player.aim_at(game.player.global_position + Vector3(across.x, 0, across.y))
	await frames(5)
	check(town.active_building == -1, "a real building is dark from outside")
	for i in 40:
		game.player.velocity = Vector3(across.x, 0, across.y) * 4.0
		game.player.move_and_slide()
		await physics_frame
	await frames(30)
	check(town.active_building == wall.building and town.reveal_amount() == 1.0, "and lights up once the player is through the door")
	game.free()


func test_magazine() -> void:
	var game := await new_game()
	var player: Player = game.player
	var panel: GunPanel = game.hud.gun_panel
	check(panel.icon.texture != null and panel.gun_name.text == "Pistol", "the panel shows the gun")
	check(panel.ammo.text == "12 / 12", "and a full magazine")
	Input.action_press("shoot")
	await frames(2)
	Input.action_release("shoot")
	check(player.tracer.visible, "a shot draws a tracer")
	await frames(6)
	await process_frame
	check(not player.tracer.visible, "the tracer goes away")
	check(player.ammo == 11 and panel.ammo.text == "11 / 12", "a shot uses one round")
	Input.action_press("reload")
	await frames(2)
	Input.action_release("reload")
	check(player.is_reloading(), "R reloads early")
	await frames(80)
	check(player.ammo == 12 and not player.is_reloading(), "reloading fills the magazine")
	Input.action_press("shoot")
	while not player.is_reloading():
		await physics_frame
	check(player.ammo == 0, "it reloads by itself when empty")
	await frames(30)
	check(player.ammo == 0, "and cannot fire while reloading")
	Input.action_release("shoot")
	await frames(60)
	check(player.ammo == 12, "then it is full again")
	player.ammo = 3
	touch(0, panel.get_global_rect().get_center(), true)
	await frames(2)
	check(player.is_reloading() and game.touch._fingers.is_empty(), "tapping the panel reloads without moving")
	touch(0, Vector2.ZERO, false)
	Upgrades.apply(&"damage", player)
	game.free()
	game = await new_game()
	check(game.player.gun.damage == 15.0, "gun upgrades do not leak into the next run")
	game.free()


func test_landscape() -> void:
	var game := await new_game()
	var original := root.size
	check(not game.player.touch_mode and game.hud.key_help.visible, "a computer starts with keyboard and mouse")
	root.size = Vector2i(390, 844)
	await process_frame
	check(not paused, "a tall window on a computer does not pause")
	game.touch._set_touch_mode(true)
	await process_frame
	check(paused and game.hud.turn_phone.visible, "an upright phone pauses and asks to turn")
	root.size = Vector2i(844, 390)
	await process_frame
	check(not paused and not game.hud.turn_phone.visible, "turning it sideways resumes")
	check(not game.hud.key_help.visible, "phones do not show the key help")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	await frames(2)
	check(not game.player.touch_mode and not game.touch.visible, "pressing a key switches to keyboard and mouse")
	var start: Vector3 = game.player.global_position
	await frames(20)
	check(game.player.global_position.distance_to(start) > 1.0, "W moves the player")
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	root.size = original
	await process_frame
	game.free()


func test_wave_and_upgrade() -> void:
	var game := await new_game()
	game.player.max_health = 1.0e6
	game.player.health = 1.0e6
	for zombie: Zombie in get_nodes_of_type(game):
		zombie.take_damage(1.0e6)
	check(game.state == game.State.UPGRADING, "clearing the wave offers upgrades")
	check(game.offers.size() == 3, "three upgrades are offered")
	var ammo: int = game.player.ammo
	Input.action_press("shoot")
	await frames(5)
	Input.action_release("shoot")
	check(game.player.ammo == ammo, "clicking in the menu does not fire")
	check(game.hud.choices.get_child(0).disabled, "buttons ignore taps at first")
	await create_timer(0.7).timeout
	check(not game.hud.choices.get_child(0).disabled, "then they work")
	game.hud.choices.get_child(0).pressed.emit()
	check(game.wave == 2 and game.alive == 11, "picking one starts a bigger wave")
	check(not game.hud.panel.visible, "the upgrade panel closes")
	game.free()


func test_same_seed_same_arena() -> void:
	var layouts: Array = []
	for seed_value: int in [42, 42, 43]:
		var game := await new_game(seed_value)
		layouts.append(game.town.get_children().map(func(n: Node3D) -> Vector3: return n.position))
		game.free()
	check(layouts[0] == layouts[1], "the same seed builds the same arena")
	check(layouts[0] != layouts[2], "another seed builds another arena")


func touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)


func drag(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)


func test_touch() -> void:
	var game := await new_game()
	var zombie := keep_one_zombie(game)
	zombie.set_physics_process(false)
	var player: Player = game.player
	var start := player.global_position
	touch(0, Vector2(100, 400), true)
	drag(0, Vector2(100, 340))
	await frames(20)
	check(player.touch_mode, "a touch switches to touch mode")
	var mouse := InputEventMouseMotion.new()
	mouse.position = Vector2(100, 340)
	Input.parse_input_event(mouse)
	await frames(2)
	check(player.touch_mode and game.touch.visible, "a browser's fake mouse event does not end touch mode")
	check(player.global_position.distance_to(start) > 1.0, "the left stick moves the player")
	check(player._cooldown < -0.2, "the left stick does not fire")
	player.global_position = Vector3.ZERO # the middle has no crates in the way
	# Straight up the screen is north. Aim 8 degrees off it.
	zombie.global_position = player.global_position + Vector3.FORWARD.rotated(Vector3.UP, 0.14) * 1.8
	await frames(2) # let physics see the move
	touch(1, Vector2(800, 400), true)
	drag(1, Vector2(800, 340))
	await frames(3)
	check(zombie.health < zombie.max_health, "the right stick aims, assists and fires while moving")
	touch(1, Vector2(800, 340), false)
	await frames(2)
	check(player.aim_stick == Vector2.ZERO and player.move_stick != Vector2.ZERO, "sticks release separately")
	zombie.take_damage(1.0e6)
	check(player.move_stick == Vector2.ZERO, "opening the upgrade menu releases the sticks")
	await create_timer(0.7).timeout
	# The left thumb is still down, so this tap is the second finger.
	touch(1, game.hud.choices.get_child(1).get_global_rect().get_center(), true)
	await frames(2)
	check(game.wave == 2, "a second finger can pick an upgrade")
	touch(1, Vector2.ZERO, false)
	touch(0, Vector2.ZERO, false)
	await frames(2)
	player.take_damage(1.0e6)
	await create_timer(0.7).timeout
	var pressed := [0]
	game.hud.restart_pressed.disconnect(game.restart)
	game.hud.restart_pressed.connect(func() -> void: pressed[0] += 1)
	var button: Vector2 = game.hud.choices.get_child(0).get_global_rect().get_center()
	touch(0, button, true)
	await frames(2)
	touch(0, button, false)
	await frames(2)
	check(pressed[0] == 1, "tapping New run works")
	game.free()


## Removes the rest of the wave without counting kills. Keeps one outdoors.
func keep_one_zombie(game: Node3D) -> Zombie:
	var zombies := get_nodes_of_type(game)
	zombies.sort_custom(func(a: Zombie, b: Zombie) -> bool: return game.town.building_at(a.global_position) < game.town.building_at(b.global_position))
	for zombie: Zombie in zombies.slice(1):
		zombie.free()
	game.alive = 1
	return zombies[0]


func get_nodes_of_type(game: Node) -> Array:
	return game.get_children().filter(func(n: Node) -> bool: return n is Zombie)
