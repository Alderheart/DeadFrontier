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


func new_game(seed_value := 7) -> Node3D:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	game.run_seed = seed_value
	root.add_child(game)
	game.player.mouse_aim = false
	await frames(3)
	return game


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
	var house: House = game.arena.house
	var player: Player = game.player
	var indoors := get_nodes_of_type(game).filter(func(z: Zombie) -> bool: return house.contains(z.global_position))
	check(indoors.size() == 3, "some zombies wait in the house")
	check(not house.revealed and house.darkness.visible, "the house starts dark")
	check(indoors.all(func(z: Zombie) -> bool: return not z.visible), "zombies in the dark are hidden")

	var zombie := keep_one_zombie(game)
	var door := house.global_position + Vector3(4, 0, 5) # the front door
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
	check(not house.revealed, "standing outside the door shows nothing")
	Input.action_press("move_up")
	await frames(30)
	Input.action_release("move_up")
	check(house.contains(player.global_position), "the player walks in through the door")
	await frames(30)
	check(house.revealed and not house.darkness.visible, "and the inside appears")
	check(house.pieces.any(func(p: HousePiece) -> bool: return p.body.scale.y < 0.5), "walls in front of the camera drop")
	check(house.pieces.any(func(p: HousePiece) -> bool: return p.body.scale.y == 1.0), "walls behind the player stay up")
	player.global_position = door + Vector3(0, 0, 3)
	await frames(30)
	check(not house.revealed and house.darkness.visible, "leaving makes it dark again")
	check(house.pieces.all(func(p: HousePiece) -> bool: return p.body.scale.y > 0.99), "and the walls go back up")

	# Every room can be reached, so no zombie can get stuck out of reach.
	var map := game.get_world_3d().navigation_map
	var reachable := house.shuffled_cells(game.rng).all(func(cell: Vector3) -> bool:
		var path := NavigationServer3D.map_get_path(map, Vector3.ZERO, cell, true)
		return not path.is_empty() and path[-1].distance_to(cell) < 0.8)
	check(reachable, "every room connects to the outside")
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
		layouts.append(game.arena.get_children().map(func(n: Node3D) -> Vector3: return n.position))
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


## Removes the rest of the wave without counting kills.
func keep_one_zombie(game: Node3D) -> Zombie:
	var zombies := get_nodes_of_type(game)
	for zombie: Zombie in zombies.slice(1):
		zombie.free()
	game.alive = 1
	return zombies[0]


func get_nodes_of_type(game: Node) -> Array:
	return game.get_children().filter(func(n: Node) -> bool: return n is Zombie)
