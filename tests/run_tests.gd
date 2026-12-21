extends SceneTree
## Headless gameplay checks. Run with tools/test.sh.

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await test_movement()
	await test_shooting()
	await test_zombie_reaches_player()
	await test_wave_and_upgrade()
	await test_same_seed_same_arena()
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
	game.free()


func test_shooting() -> void:
	var game := await new_game()
	game.to_spawn = 1
	game._spawn_zombie()
	var zombie: Zombie = get_nodes_of_type(game)[0]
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


func test_zombie_reaches_player() -> void:
	var game := await new_game()
	game.wave = 0
	await frames(60 * 30)
	check(game.player.health < game.player.max_health, "zombies path to the player and attack")
	await frames(60 * 30)
	check(game.state == game.State.DEAD, "an idle player dies")
	check(game.hud.panel.visible, "game over is shown")
	game.free()


func test_wave_and_upgrade() -> void:
	var game := await new_game()
	game.player.max_health = 1.0e6
	game.player.health = 1.0e6
	while game.to_spawn > 0:
		await physics_frame
	for zombie: Zombie in get_nodes_of_type(game):
		zombie.take_damage(1.0e6)
	check(game.state == game.State.UPGRADING, "clearing the wave offers upgrades")
	check(game.offers.size() == 3, "three upgrades are offered")
	game.hud.choices.get_child(0).pressed.emit()
	check(game.wave == 2 and game.to_spawn == 9, "picking one starts a bigger wave")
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


func get_nodes_of_type(game: Node) -> Array:
	return game.get_children().filter(func(n: Node) -> bool: return n is Zombie)
