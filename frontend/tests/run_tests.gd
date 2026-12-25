extends SceneTree
## Headless gameplay checks. Run with tools/test.sh.

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


## Pass test names after "--" to run only those, e.g. -- test_house test_streaming
func _run() -> void:
	var only := OS.get_cmdline_user_args()
	# Not whatever was last picked on this computer.
	FirstPerson.look_speed = 1.0
	# Most tests see as far as the chunks around the player, and no far view is made.
	FirstPerson.fog_distance = FirstPerson.FOG_SURE
	check(FirstPerson.wanted, "a player sees the game in first person")
	# Most of these were written for the view from above, and test what both share.
	FirstPerson.wanted = false
	for test in ["test_sidewalk_slabs", "test_movement", "test_sprint", "test_jumping", "test_crouching", "test_shooting", "test_zombies_idle_until_close", "test_sneaking", "test_hearing", "test_house", "test_camera_tilt", "test_tall_buildings", "test_towers", "test_doorway_walls", "test_roofs", "test_real_map", "test_no_empty_navmesh",
			"test_streaming", "test_fade_in", "test_admin_menu", "test_lock_puzzle", "test_lock_picking", "test_car_key", "test_vehicle_state", "test_vehicles", "test_car_drive", "test_driving", "test_driving_in_first_person", "test_driving_together", "test_settings_by_touch", "test_escape_menu", "test_items", "test_inventory", "test_survival_supplies", "test_held_supplies", "test_magazine", "test_environment_sound", "test_shot_effects", "test_blood", "test_gun_stats", "test_weapon_sizes", "test_accuracy", "test_headshots", "test_landscape", "test_vitals", "test_body_health", "test_lost_limbs", "test_zombies_fill_the_map",
			"test_day_clock", "test_daylight", "test_read_in_steps", "test_map_is_loaded", "test_loading_screen",
			"test_first_person_hides_the_shoulders", "test_first_person_grip", "test_first_person_reload", "test_first_person_holds_steady", "test_sights", "test_sway", "test_sights_by_touch", "test_unsteady_aim", "test_recoil", "test_crosshair",
			"test_wire", "test_game_server", "test_several_players", "test_served_zombies", "test_bad_connection", "test_dying_together", "test_server_player", "test_served_items", "test_served_supplies", "test_getting_together", "test_crawlers",
			"test_same_seed_same_arena", "test_touch", "test_first_person", "test_fog_distance", "test_far_view", "test_first_person_by_touch", "test_door_clues", "test_driveways", "test_driveway_rules", "test_garages", "test_backyards", "test_backyard_rules", "test_fence_shapes", "test_outdoors", "test_overture", "test_medical", "test_building_details", "test_walkways", "test_porches", "test_shop_fronts", "test_decorations", "test_wall_trim", "test_house_trim", "test_decay", "test_grounds", "test_church_parts", "test_building_page",
			"test_full_map", "test_full_map_far_away", "test_hills", "test_hill_town", "test_hill_streets", "test_rivers", "test_bridges", "test_river_town", "test_far_hills", "test_pixel_size", "test_floors", "test_wall_finishes", "test_shared_walls",
			"test_zombie_outfits",
			"test_street_objects", "test_street_furniture", "test_models", "test_zombie_kinds", "test_zombie_stats", "test_zombies_run", "test_running_and_dying", "test_holding", "test_reloading", "test_clothes", "test_melee", "test_pocket_knife", "test_zombie_attack", "test_melee_stats", "test_gear_stats", "test_turning", "test_house_plans", "test_windows", "test_through_windows", "test_other_buildings", "test_flats", "test_furniture", "test_storage_furniture", "test_loot_highlight", "test_containers", "test_searching", "test_served_searching", "test_church_furniture", "test_furnished_house", "test_stairs", "test_ragdolls", "test_ragdoll_limits", "test_ragdolls_fall_over", "test_ragdolls_lie_down", "test_ragdolls_leave_their_feet", "test_ragdolls_from_any_pose", "test_ragdolls_on_stairs", "test_corpse_places", "test_corpses_rise", "test_minimap_met", "test_minimap_doors", "test_trees", "test_plants", "test_model_library", "test_same_from_any_start", "test_same_in_any_order", "test_served_game", "test_cars", "test_made_sidewalks", "test_lane_lines", "test_curbs", "test_power_lines"]:
		if only.is_empty() or only.has(test):
			await call(test)
	print("FAILED: %d" % failures if failures else "ALL TESTS PASSED")
	quit(1 if failures else 0)


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


## Starts a run on the offline yard, or in `world` if given.
func new_game(seed_value := 7, world: WorldMap = null) -> Node3D:
	var game: Node3D = load("res://main/main.tscn").instantiate()
	game.run_seed = seed_value
	game.offline = true
	game.world = world
	root.add_child(game)
	game.player.mouse_aim = false
	make_exact(game.player.gun) # so that no test hangs on a lucky shot
	if not game.started:
		await game.map_ready
	await frames(3)
	return game


## Makes a gun's shots go right where they are aimed, one after another.
func make_exact(gun: Gun) -> void:
	gun.standing_accuracy = 10.0
	gun.moving_accuracy = 10.0
	gun.vertical_recoil = 0.0
	gun.horizontal_recoil = 0.0
	gun.sway = 0.0


## The map test tile is OpenStreetMap data, (c) OpenStreetMap contributors (ODbL).
## Tiles around it count as empty land.
func fixture_world() -> WorldMap:
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var world := WorldMap.new(40.7945, -80.1365)
	await world.add_tile(Vector2i(4544, 6155), tile)
	world.fixed = true
	return world


## True when a zombie could walk from one point to the other.
func reachable(town: Town, from: Vector3, to: Vector3, slack := 0.8) -> bool:
	var path := town.find_path(from, to)
	return not path.is_empty() and path[-1].distance_to(Vector2(to.x, to.z)) < slack


## The same every time. With a random seed, point_inside() now and then finds nowhere.
func same_luck() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	return rng


func frames(count: int) -> void:
	for i in count:
		await physics_frame


## The admin site shows all of it, so a mesh with a new name or a new one nobody listed is found here.
func test_model_library() -> void:
	var used := {}
	var whole := true
	var standing := true
	for thing in ModelLibrary.things():
		for choice in ModelLibrary.choices(thing):
			var low := INF
			var pieces := ModelLibrary.pieces_of(thing, choice)
			whole = whole and not pieces.is_empty()
			for piece in pieces:
				var key: String = piece.source + ":" + piece.mesh
				if not used.has(key):
					used[key] = ModelLibrary.surfaces(piece.source, piece.mesh)
				for surface: Dictionary in used[key]:
					whole = whole and not surface.vertices.is_empty() and surface.normals.size() == surface.vertices.size() and surface.uvs.size() == surface.vertices.size()
					for point: Vector3 in surface.vertices:
						low = minf(low, point.y + piece.at.y)
			if absf(low) > 0.13:
				standing = false
				print("     %s %s starts at %.2f" % [thing.id, choice, low])
	check(ModelLibrary.things().size() > 60 and whole, "every model in the library can be made, in all its shapes")
	check(standing, "and stands on the floor")
	var missing := []
	for source: String in ModelLibrary.SOURCES:
		var scene: Node = load(ModelLibrary.SOURCES[source].model).instantiate()
		for mesh in scene.get_children():
			if not used.has(source + ":" + mesh.name):
				missing.append(mesh.name)
		scene.free()
	check(missing.is_empty(), "it has everything there is in the model files, missing %s" % [missing])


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
	zombie.met = false
	zombie.global_position = game.player.global_position + Vector3(25, 0, 0)
	await process_frame
	await process_frame
	check(not game.hud.get_node("Pointer")._shown, "the arrow does not give away a zombie the player has not met")
	zombie.meet()
	for spot: Vector3 in [Vector3(25, 0, 0), Vector3(-25, 0, 0), Vector3(0, 0, 58)]:
		zombie.global_position = game.player.global_position + spot
		await process_frame
		await process_frame
		var aim := Vector2.from_angle(game.hud.get_node("Pointer")._angle)
		check(game.hud.get_node("Pointer")._shown and aim.dot(Vector2(spot.x, spot.z).normalized()) > 0.95, "the arrow points to a zombie at %s" % spot)
	game.free()


func test_sprint() -> void:
	var game := await new_game()
	keep_one_zombie(game).set_physics_process(false)
	var player: Player = game.player
	player.global_position = Vector3.ZERO
	Input.action_press("move_up")
	await frames(2)
	check(player.velocity.length() > 0.5 and player.velocity.length() < player.speed * 0.8, "walking takes a moment to get up to speed")
	await frames(16)
	check(is_equal_approx(player.velocity.length(), player.speed), "but only a moment")
	Input.action_release("move_up")
	await frames(2)
	check(player.velocity.length() > 0.5, "stopping takes a moment too")
	await frames(14)
	check(player.velocity == Vector3.ZERO, "and then the player stands still")
	check(player.energy == player.max_energy, "walking uses no energy")

	Input.action_press("sprint")
	await frames(10)
	check(player.energy == player.max_energy, "nor does standing still with sprint held")
	player.global_position = Vector3.ZERO
	Input.action_press("move_up")
	await frames(20)
	check(player.velocity.length() > player.speed * 1.5, "sprinting is faster")
	await frames(2)
	var bars: VitalBars = game.hud.vital_bars
	await process_frame
	check(player.energy < player.max_energy and is_equal_approx(bars.filled("energy"), player.energy / player.max_energy), "it uses energy, and the bar shows it")
	for i in 300:
		player.global_position = Vector3.ZERO
		await physics_frame
		if player.is_tired():
			break
	check(player.is_tired() and player.energy == 0.0, "energy runs out")
	for i in 20:
		player.global_position = Vector3.ZERO
		await physics_frame
	check(is_equal_approx(player.velocity.length(), player.speed), "then the player walks, even with sprint held")
	Input.action_release("move_up")
	Input.action_release("sprint")
	await frames(130)
	check(not player.is_tired() and player.energy >= player.tired_until, "resting brings energy back")

	# On a phone, with the left thumb on the stick.
	player.global_position = Vector3.ZERO
	touch(0, Vector2(100, 400), true)
	drag(0, Vector2(100, 340))
	var button: SprintButton = game.touch.sprint_button
	touch(1, button.get_global_rect().get_center(), true)
	await frames(15)
	check(player.sprinting and player.velocity.length() > player.speed * 1.5, "holding the button sprints")
	check(not player.fire_held and player.ammo == player.gun.magazine_size, "without firing")
	touch(1, button.get_global_rect().get_center(), false)
	await frames(2)
	check(not player.sprinting and player.move_stick != Vector2.ZERO, "letting go walks on")
	touch(1, button.get_global_rect().get_center(), true)
	await frames(2)
	paused = true
	await process_frame
	paused = false
	check(not player.sprint_held, "a pause lets go of the button")
	touch(1, Vector2.ZERO, false)
	touch(0, Vector2.ZERO, false)
	await frames(2)
	game.touch._set_touch_mode(true)
	var screen := game.get_viewport().get_visible_rect()
	check(screen.encloses(button.get_global_rect()), "the button is on screen")
	for other: Control in [game.settings.open_button, game.hud.get_node("Minimap"), game.hud.gun_panel, game.hud.hotbar, bars]:
		check(not button.get_global_rect().intersects(other.get_global_rect()), "and clear of %s" % other.name)
	game.touch.enabled = false
	check(not button.is_visible_in_tree(), "it goes away with the sticks")
	game.free()


## Presses a key for a moment, as someone at a computer does.
func tap_key(action: String) -> void:
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)


func test_jumping() -> void:
	var game := await new_game()
	game._clear_zombies()
	var player: Player = game.player
	await see_first_person(game)
	player.global_position = Vector3.ZERO
	player.look = Vector2.ZERO
	await frames(3)
	var camera := root.get_camera_3d()
	var stood := camera.global_position.y
	var skeleton: Skeleton3D = player.model.get_node("Model/Skeleton3D")
	var feet := [INF]
	player.model._joints.modification_processed.connect(func() -> void:
		feet[0] = INF
		for side: String in ["R", "L"]:
			feet[0] = minf(feet[0], (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("foot_" + side))).origin.y))
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	check(space.is_action("jump") and not space.is_action("shoot"), "space jumps and does not shoot")
	var ammo := player.ammo
	Input.action_press("jump")
	var most := 0.0
	var seen := 0.0
	var tucked := 0.0
	var steps := 0
	for i in 90:
		await physics_frame
		await process_frame
		most = maxf(most, player.lift)
		seen = maxf(seen, camera.global_position.y - stood)
		tucked = maxf(tucked, feet[0] - player.lift)
		steps += int(player.lift > 0.0)
		check(player.global_position.y == 0.0, "the player's place stays on the ground") if i == 15 else null
	Input.action_release("jump")
	check(absf(most - Player.JUMP_HEIGHT) < 0.03 and absf(steps / 60.0 - Player.JUMP_TIME) < 0.06, "one press is one jump (%.2f m, %.2f s)" % [most, steps / 60.0])
	check(seen > Player.JUMP_HEIGHT * 0.9, "the eyes go up with it (%.2f m)" % seen)
	check(Player.EYE_HEIGHT + most < MapChunk.DOOR_TOP - 0.1, "but not into the top of a doorway")
	check(tucked > 0.2, "the feet are pulled up (%.2f m)" % tucked)
	check(player.lift == 0.0 and absf(camera.global_position.y - stood) < 0.02 and absf(feet[0] - PlayerJoints.ANKLE * 1.21) < 0.03, "and it ends standing on the ground")
	check(player.ammo == ammo, "without a shot")
	player.busy = true
	await tap_key("jump")
	check(not player.is_in_air(), "nobody jumps with their hands in a menu")
	player.busy = false
	await frames(3)
	await tap_key("jump")
	await frames(8)
	check(player.lift > 0.3, "in the air")
	player.take_damage(1000.0, "head")
	await frames(100)
	await process_frame
	check(player.model.global_position.y == 0.0 and camera.global_position.y < 0.6, "whoever dies in a jump comes down")
	await see_first_person(game, false)
	game.free()


func test_crouching() -> void:
	var game := await new_game()
	game._clear_zombies()
	var player: Player = game.player
	await see_first_person(game)
	player.global_position = Vector3.ZERO
	player.look = Vector2.ZERO
	await frames(3)
	var camera := root.get_camera_3d()
	var stood := camera.global_position.y
	var skeleton: Skeleton3D = player.model.get_node("Model/Skeleton3D")
	# Seen from the camera, the right hand, and the lowest an ankle gets.
	var hand := [Vector3.ZERO]
	var low := [INF]
	player.model._joints.modification_processed.connect(func() -> void:
		var at := skeleton.get_global_transform_interpolated()
		hand[0] = camera.get_camera_transform().affine_inverse() * at * skeleton.get_bone_global_pose(skeleton.find_bone("hand_R")).origin
		for side: String in ["R", "L"]:
			low[0] = minf(low[0], (at * skeleton.get_bone_global_pose(skeleton.find_bone("foot_" + side)).origin).y))
	await frames(30)
	var held: Vector3 = hand[0]
	var ctrl := InputEventKey.new()
	ctrl.physical_keycode = KEY_CTRL
	check(ctrl.is_action("crouch"), "Ctrl crouches")
	await tap_key("crouch")
	var off := 0.0
	for i in 40:
		await physics_frame
		await process_frame
		off = maxf(off, held.distance_to(hand[0]))
	check(player.crouching and absf(stood - camera.global_position.y - Player.CROUCH_DROP) < 0.01, "one press gets down and stays down")
	check(off < 0.03, "and the gun goes along with the eyes (%.3f m off)" % off)
	Input.action_press("move_up")
	await frames(30)
	check(absf(player.velocity.length() - player.speed * Player.CROUCH_SPEED) < 0.05, "crouched, the player walks slower")
	var w := InputEventKey.new()
	w.physical_keycode = KEY_W
	w.ctrl_pressed = true
	check(w.is_action("move_up"), "W still walks while Ctrl is down")
	check(low[0] > PlayerJoints.ANKLE * 1.21 - 0.05, "the feet stay above the ground (%.2f m)" % low[0])
	Input.action_press("sprint")
	await frames(20)
	check(player.sprinting and not player.crouching and player.lowered == 0.0, "sprinting gets up")
	Input.action_release("sprint")
	Input.action_release("move_up")
	await frames(20)
	await tap_key("crouch")
	await frames(20)
	await tap_key("jump")
	await frames(16)
	check(player.lift > 0.5 and player.lowered < 0.05, "the legs stretch for a jump")
	await frames(50)
	check(player.lowered == 1.0, "and the crouch goes on after it")
	check(is_equal_approx(player.model.eye_height(), Player.eyes_over(0.0, 1.0)), "shots start where the eyes are")
	var before := camera.global_position.y
	player.take_damage(1000.0, "head")
	var highest := 0.0
	for i in 90:
		await physics_frame
		await process_frame
		highest = maxf(highest, camera.global_position.y)
	check(highest < before + 0.03 and camera.global_position.y < 0.6, "whoever dies crouching falls from there")
	await see_first_person(game, false)
	game.free()

	# On a phone.
	game = await new_game()
	player = game.player
	await see_first_person(game)
	game.touch._set_touch_mode(true)
	await frames(2)
	var touch_ui: TouchControls = game.touch
	touch(1, touch_ui.crouch_button.get_global_rect().get_center(), true)
	await frames(2)
	touch(1, Vector2.ZERO, false)
	await frames(20)
	check(player.crouching and player.lowered == 1.0 and not player.fire_held, "a tap on the button crouches")
	touch(1, touch_ui.crouch_button.get_global_rect().get_center(), true)
	await frames(2)
	touch(1, Vector2.ZERO, false)
	touch(1, touch_ui.jump_button.get_global_rect().get_center(), true)
	await frames(3)
	touch(1, Vector2.ZERO, false)
	check(not player.crouching and player.is_in_air(), "another tap gets up, and the other button jumps")
	var fire := Rect2(touch_ui.size + TouchControls.FIRE_AT, Vector2.ZERO).grow(TouchControls.FIRE_RADIUS)
	for mine: Control in [touch_ui.jump_button, touch_ui.crouch_button]:
		check(not fire.intersects(mine.get_global_rect()), "%s is clear of the fire button" % mine.name)
		for other: Control in [touch_ui.sprint_button, touch_ui.reload_button, touch_ui.aim_button, game.hud.hotbar, game.hud.gun_panel]:
			check(not mine.get_global_rect().intersects(other.get_global_rect()), "and of %s" % other.name)
	await see_first_person(game, false)
	game.free()


func test_shooting() -> void:
	var game := await new_game()
	var zombie := keep_one_zombie(game)
	zombie.set_physics_process(false)
	zombie.global_position = Vector3(0, 0, -3)
	# Several shots, but less than a magazine, whichever type it is.
	var health: float = game.player.gun.damage * 3.5
	zombie.health = health
	await frames(2)
	game.player.aim_at(zombie.global_position)
	Input.action_press("shoot")
	await frames(2)
	check(zombie.health < health, "a shot damages the zombie")
	await frames(120)
	Input.action_release("shoot")
	check(not is_instance_valid(zombie), "enough shots kill it")
	game.free()


func test_zombies_idle_until_close() -> void:
	var game := await new_game()
	var zombies := get_nodes_of_type(game)
	check(zombies.size() >= 3, "zombies are waiting from the start (%d)" % zombies.size())
	var before := zombies.map(func(z: Zombie) -> Vector3: return z.global_position)
	await frames(60 * 10)
	check(zombies.map(func(z: Zombie) -> Vector3: return z.global_position) == before, "far zombies stay put")
	check(game.player.health == game.player.max_health, "and leave the player alone")

	var zombie := keep_one_zombie(game)
	var player: Player = game.player
	player.global_position = Vector3.ZERO
	zombie.global_position = Vector3(0, 0, zombie.type.notice_range + 0.5)
	zombie.rotation.y = 0.0 # towards the player
	await frames(30)
	check(zombie.state == Zombie.State.IDLE, "just out of range, it stays idle")
	zombie.global_position = Vector3(0, 0, zombie.type.notice_range - 0.5)
	zombie.rotation.y = 0.0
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


func test_sneaking() -> void:
	var game := await new_game()
	var zombie := keep_one_zombie(game)
	var player: Player = game.player
	player.global_position = Vector3.ZERO
	var knife: MeleeWeapon = load("res://items/pocket_knife.tres")
	# Whether it notices the player from `away` meters, turned `degrees` away from them.
	var notices := func(away: float, degrees: float) -> bool:
		zombie.state = Zombie.State.IDLE
		zombie.global_position = Vector3(0, 0, away)
		zombie.rotation.y = deg_to_rad(degrees)
		zombie._idle_turn = 0.0
		await frames(2)
		return zombie.state == Zombie.State.CHASING
	var edge := zombie.type.view_angle / 2.0
	check(await notices.call(8.0, edge - 5.0) and await notices.call(8.0, 5.0 - edge), "it notices the player to either side ahead")
	check(not await notices.call(8.0, edge + 5.0) and not await notices.call(8.0, -edge - 5.0), "but not further round")
	check(await notices.call(Zombie.TOUCH_RANGE - 0.05, 180.0), "touching it from behind gives the player away")
	var reach := knife.reach() + Zombie.RADIUS - 0.05
	check(reach > Zombie.TOUCH_RANGE + 0.2 and not await notices.call(reach, 180.0), "but a knife reaches it before that")
	player.aim_at(zombie.global_position)
	check(player.strike(knife) == 1 and zombie.state == Zombie.State.CHASING, "and the blow wakes it")
	game.free()

	# How often one turns round on a player who takes three seconds to walk up behind it.
	game = await new_game()
	zombie = keep_one_zombie(game)
	game.player.global_position = Vector3(0, 0, 40)
	zombie.global_position = Vector3.ZERO
	var caught := 0
	var turned := 0.0
	for attempt in 40:
		zombie.rotation.y = 0.0
		zombie._idle_turn = 0.0
		var most := 0.0
		for step in 180:
			zombie._idle(1.0 / 60.0)
			most = maxf(most, absf(zombie.rotation.y))
		caught += int(most > deg_to_rad(180.0 - edge))
		turned = maxf(turned, most)
	check(caught <= 2 and turned > 0.2, "it looks round now and then, but seldom right behind it (%d of 40)" % caught)
	game.free()


func test_hearing() -> void:
	var game := await new_game()
	var zombie := keep_one_zombie(game)
	var player: Player = game.player
	var hearing: float = player.gun.hearing_range
	check(hearing > zombie.type.notice_range, "a gunshot carries further than sight")
	player.global_position = Vector3.ZERO
	player.aim_at(Vector3(-5, 0, 0)) # away from the zombie
	zombie.global_position = Vector3(0, 0, hearing + 0.5)
	player.shoot()
	check(zombie.state == Zombie.State.IDLE, "out of earshot, it stays idle")
	zombie.global_position = Vector3(0, 0, hearing - 0.5)
	await frames(30)
	check(zombie.state == Zombie.State.IDLE, "in earshot but with no shot, it stays idle")
	player.shoot()
	check(zombie.state == Zombie.State.INVESTIGATING and zombie.alert_mark.text == "?", "a shot in earshot draws it")

	# The player slips away, so it finds nobody where the shot was.
	player.global_position = Vector3(25, 0, 25)
	await frames(60 * 15)
	check(zombie.global_position.length() <= Zombie.SEARCH_REACHED + 0.1, "it walks to where the shot was fired")
	check(zombie.state == Zombie.State.IDLE, "and goes idle when nobody is there")

	var from := Vector3(3, 0, 15)
	zombie.global_position = from
	player.global_position = Vector3.ZERO
	player.shoot()
	await frames(20)
	player.shoot()
	await frames(20)
	check(zombie.global_position.distance_to(from) > 0.3, "more shots do not hold it in place")
	while zombie.state == Zombie.State.INVESTIGATING:
		await physics_frame
	check(zombie.state == Zombie.State.CHASING and zombie.alert_mark.text == "!", "it chases once it sees the player")
	check(zombie.global_position.distance_to(player.global_position) > zombie.type.notice_range - 0.5, "as soon as they are in sight")
	game.free()

	# Blows are heard too, but less far.
	game = await new_game()
	zombie = keep_one_zombie(game)
	player = game.player
	var hammer: MeleeWeapon = load("res://items/hammer.tres")
	player.global_position = Vector3.ZERO
	player.aim_at(Vector3(-5, 0, 0))
	zombie.global_position = Vector3(0, 0, hammer.hearing_range - 0.5)
	check(player.strike(hammer) == 0 and zombie.state == Zombie.State.IDLE, "a swing through the air is silent")
	dummy(game, Vector3(-1.3, 0, 0))
	zombie.global_position = Vector3(0, 0, hammer.hearing_range + 0.5)
	check(player.strike(hammer) == 1 and zombie.state == Zombie.State.IDLE, "out of earshot, a blow draws nobody")
	zombie.global_position = Vector3(0, 0, hammer.hearing_range - 0.5)
	check(player.strike(hammer) == 1 and zombie.state == Zombie.State.INVESTIGATING, "in earshot, it does")
	game.free()

	# Sound goes through walls, unlike sight.
	game = await new_game()
	zombie = keep_one_zombie(game)
	player = game.player
	zombie.global_position = Vector3(-6, 0, -9.5) # behind the front wall
	player.global_position = Vector3(-6, 0, -6.5)
	await frames(30)
	check(zombie.state == Zombie.State.IDLE, "a wall hides the player")
	player.shoot()
	check(zombie.state == Zombie.State.INVESTIGATING, "but not the sound of a shot")
	game.free()


func test_house() -> void:
	var game := await new_game()
	var town: Town = game.town
	var player: Player = game.player
	var inside := func(z: Zombie) -> bool: return town.building_at(z.global_position) == 0
	var indoors := get_nodes_of_type(game).filter(inside)
	var rng := RandomNumberGenerator.new()
	game.horde.spawn(town.point_inside(rng, 0), rng)
	indoors = get_nodes_of_type(game).filter(inside)
	check(not indoors.is_empty(), "zombies can wait in the house")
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
	player.global_position = door + Vector3(0, 0, 3)
	await frames(30)
	check(town.active_building == -1 and town.reveal_amount() == 0.0, "leaving makes it dark again")

	# Every room can be reached, so no zombie can get stuck out of reach.
	var rooms := [Vector3(-11.7, 0, -18.4), Vector3(1.3, 0, -18.4), Vector3(-5.2, 0, -14.5), Vector3(-10.4, 0, -9.3), Vector3(-1.3, 0, -9.3)]
	check(rooms.all(func(room: Vector3) -> bool: return reachable(town, Vector3.ZERO, room)), "every room connects to the outside")
	game.free()


## Walls stay up, and the camera swings overhead to see over them.
func test_camera_tilt() -> void:
	var original := root.size
	root.size = Vector2i(844, 390)
	var game := await new_game()
	var player: Player = game.player
	var rig: CameraRig = game.camera_rig
	var camera := rig.camera
	keep_one_zombie(game).global_position = Vector3(25, 0, 25)
	var distance := camera.position.length()
	var stand := func(spot: Vector3) -> void:
		player.global_position = spot
		player.reset_physics_interpolation()
		rig.global_position = spot
		await frames(150)
	await stand.call(Vector3(0, 0, 0))
	check(is_equal_approx(rig.tilt, CameraRig.USUAL_TILT), "in the open the camera keeps its usual angle")
	await stand.call(Vector3(-6, 0, -7.3))
	check(is_equal_approx(rig.tilt, CameraRig.USUAL_TILT), "and with a wall behind the player")

	# Inside, right behind the front wall.
	var behind := Vector3(-6, 0, -8.6)
	await stand.call(Vector3(-6, 0, -11.0))
	check(is_equal_approx(rig.tilt, CameraRig.USUAL_TILT), "and across the room from the wall in front")
	player.global_position = behind
	player.reset_physics_interpolation()
	var last := rig.tilt
	var biggest := 0.0
	for i in 60:
		await process_frame
		biggest = maxf(biggest, absf(rig.tilt - last))
		last = rig.tilt
	check(rig.tilt > deg_to_rad(80.0), "behind a wall it looks almost straight down (%.0f degrees)" % rad_to_deg(rig.tilt))
	check(biggest < deg_to_rad(2.0), "and gets there smoothly (%.1f degrees a frame at most)" % rad_to_deg(biggest))
	await stand.call(behind)
	var ray := (camera.global_position - player.global_position).normalized()
	var over := player.global_position + ray * ((-8.0 - MapChunk.WALL_THICKNESS / 2.0 - behind.z) / ray.z)
	var past := player.global_position + ray * ((-8.0 + MapChunk.WALL_THICKNESS / 2.0 - behind.z) / ray.z)
	check(minf(over.y, past.y) > MapChunk.WALL_HEIGHT, "so it sees the player's feet over the wall")
	check(is_equal_approx(camera.position.length(), distance), "from as far away as before")
	check(is_zero_approx(camera.global_rotation.y) and camera.global_basis.y.z < 0.0, "with north still up")
	var walls: PackedStringArray = []
	for uniform: Dictionary in game.town.walls_material.shader.get_shader_uniform_list():
		walls.append(uniform.name)
	check(not walls.has("cut"), "no wall drops")

	# Aiming and spawning work from the steeper angle too.
	var worst := 0.0
	for turn in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 8.0)
		var hit: Vector3 = player._under_screen(camera.unproject_position(player.global_position + way * 2.5 + Vector3.UP * Player.MUZZLE_HEIGHT), camera)
		var aimed := hit - player.global_position
		worst = maxf(worst, rad_to_deg(Vector2(aimed.x, aimed.z).angle_to(Vector2(way.x, way.z))))
	check(worst < 0.5, "and the mouse aims where it points (at most %.2f degrees off)" % worst)
	var seen := 0
	for x in range(-60, 61):
		for z in range(-60, 61):
			var spot := player.global_position + Vector3(x, 0, z)
			if game.horde.out_of_view(spot) and not camera.is_position_behind(spot) and root.get_visible_rect().has_point(camera.unproject_position(spot)):
				seen += 1
	check(seen == 0, "and zombies are not placed in view (%d spots)" % seen)

	# The front door, straight up from the start, and the wall beside it.
	await stand.call(Vector3(0, 0, -4))
	player.touch_mode = true
	var walk := func(way: Vector2, count: int) -> float:
		var most := 0.0
		player.move_stick = way
		for i in count:
			await physics_frame
			most = maxf(most, rig.tilt)
		player.move_stick = Vector2.ZERO
		return most
	var most: float = await walk.call(Vector2.UP, 90)
	check(player.global_position.z < -9.0 and most < CameraRig.USUAL_TILT + deg_to_rad(0.1), "it keeps still when the player walks in through a door")
	await stand.call(Vector3(0, 0, -8.9))
	check(rig.tilt < CameraRig.USUAL_TILT + deg_to_rad(0.1), "and when the player stands behind the doorway")
	await stand.call(Vector3(0, 0, -4))
	check(rig.tilt < CameraRig.USUAL_TILT + deg_to_rad(0.1), "and comes back down outside")

	# Real walls stand at every angle. Beside one, as close as the player can get,
	# only those nearer to running across the screen count.
	var town: Town = game.town
	var beside := func(degrees: float, floors: int) -> float:
		var along := Vector2.from_angle(deg_to_rad(degrees))
		var middle := Vector2(-along.y, along.x) * 0.62
		town._close_walls.assign([{ "a": middle - along * 9.0, "b": middle + along * 9.0, "across": along.x >= absf(along.y),
				"top": (floors - 1) * HousePlan.FLOOR_HEIGHT + MapChunk.WALL_HEIGHT, "half": MapChunk.WALL_THICKNESS / 2.0 / maxf(along.x, 0.05) }])
		town._close_walls_at = Vector2.ZERO
		town._close_walls_in = Vector2i(town.active_building, town.active_level)
		return town.sight_angle(Vector3.ZERO)
	check(beside.call(0.0, 1) > CameraRig.USUAL_TILT and beside.call(40.0, 1) > CameraRig.USUAL_TILT, "a wall running across the screen tilts it")
	check(beside.call(50.0, 1) == 0.0 and beside.call(80.0, 1) == 0.0 and beside.call(90.0, 1) == 0.0, "one running up and down does not")
	check(beside.call(90.0, 3) < CameraRig.USUAL_TILT and beside.call(70.0, 3) > CameraRig.USUAL_TILT, "unless it is tall and hides the player completely")
	root.size = original
	await process_frame
	game.free()


## From outside a building stands at its full height, and the player stays in
## view behind it.
func test_tall_buildings() -> void:
	var world := await fixture_world()
	# The nearest house with a door and open ground behind it, made three floors tall.
	var id := -1
	var behind := Vector2.ZERO
	for other in world.buildings_near(Rect2(Vector2.ZERO, Vector2.ZERO).grow(150.0)):
		var middle := world.bounds[other].get_center()
		if not world.is_house(other) or not world.has_door(other) or (id >= 0 and middle.length() > behind.length()):
			continue
		var spot := Vector2(middle.x, world.bounds[other].position.y)
		while world.building_at(spot) != other and spot.y < middle.y:
			spot.y += 0.05
		spot.y -= 0.6
		if world.is_open(spot, 0.3):
			id = other
			behind = spot
	world.facts_of(id).floors = 3
	world._plans.erase(id)
	world._drafts.erase(id)
	var game := await new_game(7, world)
	var town: Town = game.town
	var player: Player = game.player
	keep_one_zombie(game).set_physics_process(false)
	check(world.floors_seen(id) == 3, "a house with three floors on the map shows three")
	player.global_position = Vector3(behind.x, 0, behind.y)
	player.reset_physics_interpolation()
	await town.build_around(behind)
	await frames(150)
	var full := 2 * HousePlan.FLOOR_HEIGHT + MapChunk.WALL_HEIGHT
	var chunk: MapChunk = town.chunks[world.owners[id]]
	var drawn: Array = chunk.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and n.material_override == town.walls_material)
	var arrays: Array = drawn[0].mesh.surface_get_arrays(0)
	var top := 0.0
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		if is_equal_approx(arrays[Mesh.ARRAY_TEX_UV][i].y, id):
			top = maxf(top, arrays[Mesh.ARRAY_VERTEX][i].y)
	# Gables go higher than the walls, and a chimney with its pots over the roof.
	check(top > full - 0.05 and top < RoofMaker.HIGHEST + HouseTrim.CHIMNEY_HIGH + 0.6, "its outside reaches the top (%.1f m)" % top)
	check(town.active_building != id and town.reveal_amount() == 0.0, "nothing of it is hidden from outside")
	var camera: Camera3D = game.camera_rig.camera
	var ray := camera.global_position - player.global_position
	var hidden := 0
	for level in 3:
		for wall in world.shell_on(id, level):
			var met: Variant = Geometry2D.segment_intersects_segment(behind, behind + Vector2(ray.x, ray.z), wall.a, wall.b)
			if met != null:
				var height := (met as Vector2).distance_to(behind) / Vector2(ray.x, ray.z).length() * ray.y
				hidden += int(height < level * HousePlan.FLOOR_HEIGHT + MapChunk.WALL_HEIGHT)
	check(hidden == 0 and game.camera_rig.tilt > CameraRig.LOW_WALL_TILT, "the player is seen right behind it (%.0f degrees)" % rad_to_deg(game.camera_rig.tilt))
	check(camera.global_position.y - RoofMaker.HIGHEST > camera.near, "and the camera stays clear of its top")

	var inside := town.point_inside(same_luck(), id)
	player.global_position = inside
	player.reset_physics_interpolation()
	await frames(40)
	check(town.active_building == id and town.walls_material.get_shader_parameter("reveal") == 1.0, "going in takes the floors above away")
	game.free()


## A tower has all of its floors, and every one can be climbed to, but only those around
## the player are really there.
func test_towers() -> void:
	var guesses := { 5.0: 1, 7.0: 2, 11.0: 3, 14.0: 4, 101.0: 29, 9000.0: HouseRules.MOST_FLOORS }
	check(guesses.keys().all(func(height: float) -> bool:
		return WorldMap._floors_in(height, HouseRules.OTHER_TWO_FLOORS_HEIGHT, HouseRules.OTHER_THREE_FLOORS_HEIGHT, HouseRules.OTHER_MORE_FLOORS_HEIGHT) == guesses[height]), "a height stands for as many floors as fit in it")
	var world := await fixture_world()
	var id := -1
	for other in world.buildings_near(Rect2(Vector2.ZERO, Vector2.ZERO).grow(250.0)):
		var area := WorldMap._area(world.buildings[other])
		if area > 1200.0 and area < 2600.0 and (id < 0 or world.bounds[other].get_center().length() < world.bounds[id].get_center().length()) and world.has_door(other):
			id = other
	world.facts_of(id).floors = 40
	world.facts_of(id)["class"] = "apartments"
	world._plans.erase(id)
	world._drafts.erase(id)
	world._windows.erase(id)
	var plan := world.plan_of(id)
	check(world.floors_seen(id) == 40 and plan.floors == 40, "a tower has as many floors as the map says")
	check(plan.levels.size() == HouseRules.OWN_FLOORS and is_same(plan.on_floor(39), plan.levels[-1]), "and those high up share one layout")
	check(plan.stairs.size() == 39 and range(39).all(func(level: int) -> bool: return plan.flight_from(level).level == level) and plan.flight_from(39).is_empty(), "stairs lead to every one of them")
	var top := 39 * HousePlan.FLOOR_HEIGHT
	var middle := HousePlan.stairs_end(plan.flight_from(38), true)
	check(plan.level_at(top) == 39 and is_equal_approx(plan.height_at(Vector3(middle.x, top, middle.y)), top), "someone can stand on the highest")
	check(plan.solid_floors(20).size() < plan.levels.reduce(func(sum: int, level: Dictionary) -> int: return sum + level.rooms.size(), 0) * 4, "a body falls on the floors around it, not on all of them")
	var tops := world.tops_of(id)
	check(tops[-1].level == 39 and tops.size() < 6, "only its top has a roof, and its wings")

	var game := await new_game(7, world)
	var town: Town = game.town
	var player: Player = game.player
	player.max_health = 1.0e6
	player.health = 1.0e6
	keep_one_zombie(game).set_physics_process(false)
	var outside := world.front_door(id) + WallFinishes.way_out(world.walls_of(id)[0].a, world.walls_of(id)[0].b, world.buildings[id])
	await town.build_around(outside)
	var chunk: MapChunk = town.chunks[world.owners[id]]
	var closed: StaticBody3D = chunk._closed[id]
	var shut := closed.get_child_count()
	check(town.upper_floors.is_empty() and shut > 0 and shut <= plan.upper_outline.size(), "from the street its upper floors are only a shell")
	var corners := 0
	for drawn in chunk.get_children():
		if drawn is MeshInstance3D and drawn.mesh and drawn.material_override in [town.walls_material, town.windows_material]:
			var uvs: PackedVector2Array = drawn.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
			for uv in uvs:
				corners += int(uv.x >= HouseRules.OWN_FLOORS and uv.x < 40.0 and is_equal_approx(uv.y, id))
	check(corners > 0 and corners < 37 * 1000, "which is cheap to draw (%d corners)" % corners)
	var up := func(level: int) -> Vector3:
		player.global_position = town.point_inside(same_luck(), id, level)
		player.reset_physics_interpolation()
		await wait_until(func() -> bool: return town._floors_wanted().all(func(at: Vector2i) -> bool: return town.upper_floors.has(at)), 600)
		await frames(20)
		return player.global_position
	var at: Vector3 = await up.call(20)
	var levels: Array = town.upper_floors.keys().map(func(one: Vector2i) -> int: return one.y)
	levels.sort()
	check(levels == [19, 20, 21], "around the player the floors are built (%s)" % [levels])
	check(is_equal_approx(at.y, 20 * HousePlan.FLOOR_HEIGHT) and town.is_built(at) and not town.is_built(at + Vector3.UP * 5.0 * HousePlan.FLOOR_HEIGHT), "and no others")
	var hidden: Vector2 = town.walls_material.get_shader_parameter("opened_from_to")
	check(town.walls_material.get_shader_parameter("opened") == float(id) and is_equal_approx(hidden.x, MapChunk._wall_foot(19)) and is_equal_approx(hidden.y, MapChunk._wall_foot(22)), "the shell makes way for them")
	check(closed.get_child_count() == shut * 2, "and is solid above and below")
	# Out through a wall, on a floor that is built and on one that is not.
	var space := town.get_world_3d().direct_space_state
	for level: int in [20, 30]:
		var walled := world.shell_on(id, level).filter(func(wall: Dictionary) -> bool:
			var spot: Vector2 = (wall.a + wall.b) / 2.0
			var out := WallFinishes.way_out(wall.a, wall.b, plan.upper_outline)
			var high := level * HousePlan.FLOOR_HEIGHT + 0.5
			var ray := PhysicsRayQueryParameters3D.create(Vector3(spot.x - out.x, high, spot.y - out.y), Vector3(spot.x + out.x, high, spot.y + out.y), 1)
			ray.hit_from_inside = true
			return not space.intersect_ray(ray).is_empty())
		check(walled.size() == world.shell_on(id, level).size(), "nobody walks out of floor %d" % level)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var from := town.point_inside(rng, id, 20)
	var to := town.point_inside(rng, id, 21)
	await frames(20)
	var path := town.find_path(from, to)
	var foot := HousePlan.stairs_end(plan.flight_from(20), false)
	check(path.size() > 2 and Vector2(to.x, to.z).distance_to(path[-1]) < 0.5 and Array(path).any(func(point: Vector2) -> bool: return point.distance_to(foot) < 0.1), "zombies find the stairs up there")
	check(game.horde.populated_floors.has(Vector2i(id, 20)), "and some may wait there")
	var things: Array = world.furniture_of(id, 20).levels[20].pieces
	check(not things.is_empty() and str(things) != str(world.furniture_of(id, 21).levels[21].pieces), "each floor is furnished its own way")
	# On up by the stairs, with the player's own legs.
	var flight := plan.flight_from(20)
	player.global_position = Vector3(foot.x, 20 * HousePlan.FLOOR_HEIGHT, foot.y)
	player.reset_physics_interpolation()
	var way: Vector2 = flight.run.normalized()
	for i in 240:
		player.velocity = Vector3.ZERO
		player.global_position += Vector3(way.x, 0, way.y) * 0.05
		player.global_position.y = town.height_at(player.global_position)
		await physics_frame
		if player.global_position.y > 21 * HousePlan.FLOOR_HEIGHT - 0.01:
			break
	check(is_equal_approx(player.global_position.y, 21 * HousePlan.FLOOR_HEIGHT), "the stairs lead on up")
	await wait_until(func() -> bool: return town.upper_floors.has(Vector2i(id, 22)), 600)
	check(town.upper_floors.has(Vector2i(id, 22)), "and the next floor is built")
	await up.call(39)
	check(town.upper_floors.size() == 2, "at the top there is none above")
	player.global_position = Vector3(outside.x, 0, outside.y)
	player.reset_physics_interpolation()
	await frames(30)
	check(town.upper_floors.is_empty() and closed.get_child_count() == shut and town.walls_material.get_shader_parameter("opened") == -1.0 and world._furniture_above.is_empty(), "back on the street all of them are gone")
	game.free()


## The pieces around a doorway are drawn as one solid with no slots: every edge
## belongs to two faces.
func test_doorway_walls() -> void:
	var wall := { "a": Vector2(3.1, 7.3), "b": Vector2(11.7, 10.2), "door": true, "door_at": Vector2(6.2, 8.4), "door_width": 1.9 }
	var outline := PackedVector2Array([wall.a, wall.b, Vector2(6, 20)])
	for outer: bool in [false, true]:
		var chunk := MapChunk.new()
		chunk._wall_body = StaticBody3D.new()
		for i in 3 if outer else 1:
			# An outer wall's ends are open, so it takes the whole ring to close it.
			var drawn := wall.duplicate() if i == 0 else { "a": outline[i], "b": outline[(i + 1) % 3], "door": false }
			if outer:
				drawn.reach = WorldMap.corner_reach(outline, (i + 1) % 3)
				drawn.miters = [WorldMap.corner_miter(outline, i), WorldMap.corner_miter(outline, (i + 1) % 3)]
			chunk._add_wall(drawn, 0, 1)
		var edges := {}
		var points := chunk._walls.vertices
		for i in points.size():
			var from := points[i]
			var to := points[i + 1 if i % 3 < 2 else i - 2]
			var key := [from, to] if from < to else [to, from]
			edges[key] = edges.get(key, 0) + 1
		var loose := edges.values().filter(func(count: int) -> bool: return count % 2 == 1).size()
		check(points.size() > 0 and loose == 0, "%s wall with a doorway has no slots (%d of %d edges loose)" % ["an outer" if outer else "an inner", loose, edges.size()])
		chunk._wall_body.free()
		chunk.free()


func test_real_map() -> void:
	var start := Time.get_ticks_msec()
	var world := await fixture_world()
	print("     reading the tile took %d ms" % (Time.get_ticks_msec() - start))
	check(world.buildings.size() >= 100, "a real town has its buildings (%d)" % world.buildings.size())
	check(world.credit.contains("OpenStreetMap"), "and credits OpenStreetMap")
	check(Vector2i(WorldMap.tile_position(world.lat, world.lon)) == Vector2i(4544, 6155), "the tile holds the middle")
	# Read a little each frame, as in play. Half read does not count.
	var slow := WorldMap.new(world.lat, world.lon)
	var tile: VectorTile = await VectorTile.decode(FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf"), PackedStringArray(WorldMap.LAYERS))
	slow.add_tile(Vector2i(4544, 6155), tile, FrameBudget.new(self, 1.0))
	check(not slow.has_tile(Vector2i(4544, 6155)), "a tile counts as read only when it is all read")
	var waited := 0
	while not slow.has_tile(Vector2i(4544, 6155)) and waited < 600:
		await process_frame
		waited += 1
	check(slow.buildings.size() == world.buildings.size(), "reading a bit each frame gives the same town (%d frames)" % waited)
	var spot := world.start_near(Vector2.ZERO)
	check(world.is_open(spot, 1.5) and spot.length() < 30.0, "the player starts outdoors near the middle")
	check(not world.roads_in(WorldMap.chunk_of(spot)).is_empty(), "on a road")
	var nearby := world.buildings_near(Rect2(-100, -100, 200, 200))
	var with_doors := Array(nearby).filter(func(id: int) -> bool: return world.has_door(id))
	check(with_doors.size() >= nearby.size() * 0.8, "nearly every building has a door (%d of %d)" % [with_doors.size(), nearby.size()])

	start = Time.get_ticks_msec()
	var game := await new_game(7, world)
	print("     building the first chunks took about %d ms" % (Time.get_ticks_msec() - start))
	var town: Town = game.town
	check(town.chunks.size() >= 9, "the chunks around the player are built (%d)" % town.chunks.size())
	check(game.hud.credit.text.contains("OpenStreetMap"), "the credit is on screen")
	check(Vector2(game.player.global_position.x, game.player.global_position.z).distance_to(spot) < 0.5, "the player is at the start")
	# Buildings wholly on built ground, with a door.
	var here := WorldMap.chunk_of(spot)
	var built := Rect2(Vector2(here - Vector2i.ONE) * WorldMap.CHUNK_SIZE, Vector2.ONE * WorldMap.CHUNK_SIZE * 3.0).grow(-2.0)
	var testable: Array = Array(world.buildings_near(built)).filter(func(id: int) -> bool: return built.encloses(world.bounds[id]) and world.has_door(id))
	var unreachable := 0
	for building: int in testable:
		var inside := Vector3.INF
		for attempt in 50:
			var rng := RandomNumberGenerator.new()
			rng.seed = attempt
			var rect := world.bounds[building]
			var point := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
			if Geometry2D.is_point_in_polygon(point, world.buildings[building]) and not town.near_wall(building, point, 0.7) and not (world.furniture_of(building) and world.furniture_of(building).blocks(point, 0, 0.5)):
				inside = Vector3(point.x, 0, point.y)
				break
		if inside == Vector3.INF or not reachable(town, game.player.global_position, inside, 1.0):
			unreachable += 1
	check(testable.size() >= 10 and unreachable <= testable.size() / 10, "zombies can walk into buildings with doors (%d of %d unreachable)" % [unreachable, testable.size()])
	var indoors := get_nodes_of_type(game).filter(func(z: Zombie) -> bool: return town.building_at(z.global_position) >= 0)
	check(indoors.size() >= 1, "zombies wait inside real buildings (%d)" % indoors.size())

	# Walk in through the nearest door.
	var doors: Array[Dictionary] = []
	for id: int in testable:
		doors.append_array(world.walls_of(id).filter(func(w: Dictionary) -> bool: return w.door))
	doors.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.door_at.distance_to(spot) < q.door_at.distance_to(spot))
	var wall: Dictionary = doors[0]
	var middle: Vector2 = wall.door_at
	var across: Vector2 = (wall.b - wall.a).orthogonal().normalized()
	if not Geometry2D.is_point_in_polygon(middle + across, world.buildings[wall.building]):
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


func test_trees() -> void:
	print("Trees grow from their seeds, and the map's canopy sets how many grow")
	var heights := 0.0
	var count := 0
	for kind: String in TreeKit.MIX:
		for i in 40:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([kind, i])
			var tree := TreeKit.grow(Vector2(i * 7.0, 3.0), kind, rng)
			heights += tree.height
			count += 1
	var mean := heights / count
	# The old trees stood 4.5 to 6.5 units tall, 5.5 on average.
	check(mean > 5.5 * 1.2 and mean < 5.5 * 1.45, "trees are about 30%% taller than before (%.1f on average)" % mean)
	var built_all := true
	for species: String in TreeKit.SPECIES:
		var trunks := MeshBuilder.new()
		var crowns := MeshBuilder.new()
		var shade := MeshBuilder.new()
		TreeKit.build({ "at": Vector2.ZERO, "species": species, "height": 7.0, "radius": 2.5, "seed": 5 }, trunks, crowns, shade)
		var top := 0.0
		for v in crowns.vertices:
			top = maxf(top, v.y)
		if trunks.vertices.is_empty() or crowns.vertices.is_empty() or top < 5.0 or top > 9.0:
			built_all = false
			print("     %s: %d trunk and %d crown points, top at %.1f" % [species, trunks.vertices.size(), crowns.vertices.size(), top])
	check(built_all, "every kind of tree builds a trunk and a crown of the right height")
	var a := MeshBuilder.new()
	var b := MeshBuilder.new()
	var rng_a := RandomNumberGenerator.new()
	rng_a.seed = 77
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = 77
	TreeKit.build(TreeKit.grow(Vector2(4, 4), "park", rng_a), MeshBuilder.new(), a, MeshBuilder.new())
	TreeKit.build(TreeKit.grow(Vector2(4, 4), "park", rng_b), MeshBuilder.new(), b, MeshBuilder.new())
	check(a.vertices == b.vertices, "the same place grows the same tree")

	# Mark plays on a phone, so trees must stay cheap, and leaves must not hide zombies.
	var most := 0
	var lowest := INF
	var widest := 0.0
	for species: String in TreeKit.SPECIES:
		var recipe: Dictionary = TreeKit.SPECIES[species]
		var shapes := {}
		for i in 30:
			var wood := MeshBuilder.new()
			var leaves := MeshBuilder.new()
			var radius := lerpf(recipe.width[0], recipe.width[1], i / 29.0)
			TreeKit.build({ "at": Vector2.ZERO, "species": species, "height": lerpf(recipe.height[0], recipe.height[1], i / 29.0), "radius": radius, "seed": i }, wood, leaves, MeshBuilder.new())
			most = maxi(most, (wood.vertices.size() + leaves.vertices.size()) / 3)
			shapes[[wood.vertices.size(), leaves.vertices]] = true
			for v in leaves.vertices:
				lowest = minf(lowest, v.y)
				widest = maxf(widest, Vector2(v.x, v.z).length() - radius)
		check(shapes.size() == 30, "every seed grows its own kind of %s" % species)
	check(most < 1200, "no tree takes more than 1,200 triangles (%d at most)" % most)
	# A card's corners hang lower than the leaves drawn on it.
	check(lowest > 1.5, "leaves hang above the zombies' heads (%.1f at the lowest)" % lowest)
	check(widest < 0.9, "crowns keep to their size (at most %.1f beyond it)" % widest)

	var world := WorldMap.new(40.7945, -80.1365)
	var at := Vector2i(WorldMap.tile_position(40.7945, -80.1365).floor())
	var spot := Vector2.ZERO
	var usual := world.tree_chance(spot, 0.2, 81.0)
	check(world.canopy_at(spot) == -1.0 and is_equal_approx(usual, 0.2 * 81.0 / WorldMap.GROUND_PER_TREE * 1.1), "with no tree data, a usual share of trees grows, and 10%% more (%.2f)" % usual)
	world._canopy[at] = even_canopy(0)
	check(world.tree_chance(spot, 0.2, 81.0) == 0.0, "no trees grow where there are none in real life")
	world._canopy[at] = even_canopy(20)
	check(is_equal_approx(world.tree_chance(spot, 0.8, 81.0), usual), "the data counts, whatever is usual")
	world._canopy[at] = even_canopy(-1)
	check(world.canopy_at(spot) == -1.0, "cells with no data count as unknown")

	# The west half of the tile is a wood and the east half is bare, whatever the map says is there.
	var halves := even_canopy(0)
	for i in halves.values.size():
		halves.values[i] = 90 if i % 128 < 64 else 0
	var town := await fixture_world()
	town._canopy[at] = halves
	var box := town.tile_rect_of(at)
	var west := 0
	var east := 0
	var fullest := 0
	for chunk in WorldMap.chunks_in(box.grow(-WorldMap.CHUNK_SIZE)):
		var trees := town.trees_in(chunk)
		fullest = maxi(fullest, trees.size())
		for tree: Dictionary in trees:
			if tree.at.x < box.get_center().x - 20.0:
				west += 1
			elif tree.at.x > box.get_center().x + 20.0:
				east += 1
	check(west > 1000 and east == 0, "trees stand where they do in real life (%d in the wooded half, %d in the bare one)" % [west, east])
	check(fullest <= 64, "a thick wood stays quick to draw (%d trees in the fullest chunk)" % fullest)


## Tree data for a tile that has the same percent everywhere.
func even_canopy(percent: int) -> Dictionary:
	var values := []
	values.resize(128 * 128)
	values.fill(percent)
	return { "grid": 128, "values": values }


## The same tile read by runs that start at different addresses.
func test_plants() -> void:
	print("Grass, flowers and bushes grow off the roads and out of the houses")
	var world := await fixture_world()
	var kinds := { "tufts": 0, "flowers": 0, "bushes": 0 }
	var misplaced := 0
	var blocking_doors := 0
	var most := 0
	var chunks := 0
	for x in range(-3, 4):
		for y in range(-3, 4):
			var bed := PlantBed.new(Vector2i(x, y))
			while not bed.work(world, Time.get_ticks_usec() + 1000):
				pass
			chunks += 1
			most = maxi(most, (bed.pictures.vertices.size() + bed.leaves.vertices.size()) / 3)
			for kind: String in kinds:
				var spots: PackedVector2Array = bed.get(kind)
				kinds[kind] += spots.size()
				for spot in spots:
					misplaced += int(world.building_at(spot, 0.3) >= 0 or world._near_road(spot, 0.3) or world.in_water(spot) or world.on_sidewalk(spot))
			for spot in bed.bushes:
				blocking_doors += int(world.near_door(spot, 3.5))
	print("     %s in %d chunks, at most %d triangles in one" % [kinds, chunks, most])
	check(kinds.tufts > chunks * 60 and kinds.bushes > chunks, "tufts and bushes grow")
	check(kinds.flowers > chunks and kinds.flowers < kinds.tufts / 5, "flowers do too, sparingly")
	check(misplaced == 0, "none on roads, sidewalks, water or buildings (%d)" % misplaced)
	check(blocking_doors == 0, "no bush stands before a door (%d)" % blocking_doors)
	check(most < 5000, "a chunk's plants stay cheap to draw")


func test_same_from_any_start() -> void:
	print("What is made up depends on the place, not on where the run started")
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/zelienople_street_objects.json"))
	var seen: Array[Dictionary] = []
	var lengths: Array[float] = []
	var seen_cars: Array[Dictionary] = []
	var seen_plants: Array[PackedVector2Array] = []
	var seen_driveways: Array[Dictionary] = []
	var seen_yards: Array[Dictionary] = []
	for start: Vector2 in [Vector2(40.7945, -80.1365), Vector2(40.7871, -80.1502), Vector2(40.8302, -80.0903)]:
		var world := WorldMap.new(start.x, start.y)
		await world.add_tile(Vector2i(4544, 6155), tile, null, [], { "available": true, "street": rows })
		world.fixed = true
		var trees := {}
		var middle := world.tile_rect_of(Vector2i(4544, 6155)).get_center()
		for tree: Dictionary in world.trees_near(Rect2(middle, Vector2.ZERO).grow(900.0)):
			# Its seed was drawn from its place, so it names the tree.
			trees[tree.seed] = tree.at - middle
		seen.append(trees)
		var length := 0.0
		for road in made_sidewalks(world):
			for i in range(1, road.points.size()):
				length += road.points[i - 1].distance_to(road.points[i])
		lengths.append(length)
		var cars := {}
		for car: Dictionary in world.cars_near(Rect2(middle, Vector2.ZERO).grow(900.0)):
			cars[[car.luck, car.kind, car.color]] = car.at - middle
		seen_cars.append(cars)
		var driveways := {}
		for driveway in world.driveways_near(Rect2(middle, Vector2.ZERO).grow(900.0)):
			# Drawn from its house's seed, so it names the driveway.
			driveways[driveway.tag] = [driveway.points[1] - middle, driveway.paved]
		for garage: Dictionary in world.garages.values():
			driveways[garage.name] = [garage.door_at - middle, [garage.closed, garage.paint, garage.attached, garage.cars.size()]]
		seen_driveways.append(driveways)
		var yards := {}
		for yard: Dictionary in world.backyards.values():
			yards[yard.name] = [yard.door_at - middle, [yard.patio.is_empty(), yard.pool.is_empty(), yard.fences.size(), yard.things.size()]]
		seen_yards.append(yards)
		var plants := PackedVector2Array()
		var patch := Rect2(middle, Vector2.ZERO).grow(100.0)
		for chunk in WorldMap.chunks_in(patch.grow(5.0)):
			var bed := PlantBed.new(chunk)
			while not bed.work(world, Time.get_ticks_usec() + 100000):
				pass
			for spots: PackedVector2Array in [bed.tufts, bed.flowers, bed.bushes]:
				for spot in spots:
					if patch.has_point(spot):
						plants.append(spot - middle)
		seen_plants.append(plants)
	for other in seen_plants.slice(1):
		var missing := 0
		for spot in seen_plants[0]:
			var found := false
			for twin in other:
				if twin.distance_squared_to(spot) < 0.04:
					found = true
					break
			missing += int(not found)
		# The odd one sits right at the edge of the square looked at, or only just fits.
		check(seen_plants[0].size() > 300 and missing <= seen_plants[0].size() / 50, "the same plants grow (%d of %d differ)" % [missing, seen_plants[0].size()])
	for other in seen_cars.slice(1):
		var missing := seen_cars[0].keys().filter(func(car: Array) -> bool: return not other.has(car) or other[car].distance_to(seen_cars[0][car]) > 1.5)
		check(seen_cars[0].size() > 30 and missing.size() <= seen_cars[0].size() / 100, "the same cars stand there (%d of %d differ)" % [missing.size(), seen_cars[0].size()])
	for other in seen_driveways.slice(1):
		var missing := seen_driveways[0].keys().filter(func(tag: Variant) -> bool:
			return not other.has(tag) or other[tag][1] != seen_driveways[0][tag][1] or other[tag][0].distance_to(seen_driveways[0][tag][0]) > 1.5)
		check(seen_driveways[0].size() > 150 and missing.size() <= seen_driveways[0].size() / 50, "the same driveways and garages belong to the houses (%d of %d differ)" % [missing.size(), seen_driveways[0].size()])
	for other in seen_yards.slice(1):
		var missing := seen_yards[0].keys().filter(func(house: Variant) -> bool:
			return not other.has(house) or other[house][1] != seen_yards[0][house][1] or other[house][0].distance_to(seen_yards[0][house][0]) > 1.5)
		check(seen_yards[0].size() > 300 and missing.size() <= seen_yards[0].size() / 40, "the same backyards lie behind the houses (%d of %d differ)" % [missing.size(), seen_yards[0].size()])
	for other in seen.slice(1):
		var missing := seen[0].keys().filter(func(tree: int) -> bool: return not other.has(tree) or other[tree].distance_to(seen[0][tree]) > 1.5)
		# Rounding may tip the odd one that only just fits.
		check(seen[0].size() > 300 and missing.size() <= seen[0].size() / 200, "the same trees grow (%d of %d differ)" % [missing.size(), seen[0].size()])
	check(lengths.all(func(length: float) -> bool: return length > 1000.0 and absf(length - lengths[0]) < lengths[0] * 0.005),
			"and the same sidewalks are made (%s long)" % ", ".join(lengths.map(func(length: float) -> String: return "%.0f" % length)))


func test_same_in_any_order() -> void:
	print("Two phones in one game build the same world, whichever tile comes first")
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/zelienople_street_objects.json"))
	# The same town twice, side by side. A building traced from imagery stands on the
	# line between them, once for each tile, a little apart, so only one can stay.
	var at := [Vector2i(4544, 6155), Vector2i(4545, 6155)]
	var seen: Array[Dictionary] = []
	for order: Array in [[0, 1], [1, 0]]:
		var world := WorldMap.new(40.7945, -80.1365)
		var edge := world.tile_rect_of(at[1]).position.x
		var middle_y := world.tile_rect_of(at[1]).get_center().y
		for i: int in order:
			var traced := []
			for n in 40:
				var y := middle_y + (n - 20) * 90.0
				var x := edge + (6.0 if i == 1 else -6.0)
				var ring := []
				for corner: Vector2 in [Vector2(-10, -8), Vector2(10, -8), Vector2(10, 8), Vector2(-10, 8), Vector2(-10, -8)]:
					ring.append(lon_lat(world, Vector2(x, y) + corner))
				traced.append({ "c": lon_lat(world, Vector2(x, y)), "g": { "type": "Polygon", "coordinates": [ring] } })
			await world.add_tile(at[i], tile, null, [], { "available": true, "street": rows, "buildings": traced })
		world.fixed = true
		seen.append(what_stands(world, Rect2(Vector2(edge, middle_y), Vector2.ZERO).grow(1300.0)))
	for kind: String in seen[0]:
		var here: Dictionary = seen[0][kind]
		var there: Dictionary = seen[1][kind]
		var odd := here.keys().filter(func(thing: Variant) -> bool: return not there.has(thing)).size() \
				+ there.keys().filter(func(thing: Variant) -> bool: return not here.has(thing)).size()
		check(here.size() > 0 and odd == 0, "the same %s (%d of %d differ)" % [kind, odd, here.size()])


func lon_lat(world: WorldMap, spot: Vector2) -> Array:
	return [world.lon + spot.x / WorldMap.SCALE / (111320.0 * cos(deg_to_rad(world.lat))), world.lat - spot.y / WorldMap.SCALE / 110574.0]


## Everything solid in an area, by kind, each exactly where it stands.
func what_stands(world: WorldMap, area: Rect2) -> Dictionary:
	var found := { "buildings": {}, "walls": {}, "windows": {}, "furniture": {}, "sidewalks": {}, "trees": {}, "cars": {}, "street objects": {}, "driveways": {}, "garages": {}, "backyards": {}, "cables": {} }
	for id in world.buildings_near(area):
		found.buildings[world.buildings[id]] = true
		for wall in world.walls_of(id):
			found.walls[[wall.a, wall.b, wall.door, wall.get("door_at")]] = true
		var plan := world.plan_of(id)
		if plan and area.grow(-1000.0).has_point(world.bounds[id].get_center()):
			for level in plan.levels.size():
				for wall in world.walls_on(id, level):
					found.walls[[level, wall.a, wall.b, wall.door]] = true
				for window: Dictionary in world.windows_on(id, level):
					found.windows[[level, window.a, window.b, window.kind]] = true
			found.furniture[var_to_str(world.furniture_of(id).levels)] = true
	for chunk in WorldMap.chunks_in(area):
		for road: Dictionary in world.roads_in(chunk):
			if not road.made.is_empty():
				found.sidewalks[road.points] = true
	for driveway in world.driveways_near(area):
		found.driveways[[driveway.points, driveway.half, driveway.paved]] = true
	for id in world.buildings_near(area):
		if world.garages.has(id):
			var garage: Dictionary = world.garages[id]
			found.garages[[garage.shape, garage.door_at, garage.door_width, garage.closed, garage.paint]] = true
	for chunk in WorldMap.chunks_in(area):
		for yard: Dictionary in world.backyards_in(chunk):
			found.backyards[var_to_str([yard.outline, yard.door_at, yard.patio, yard.pool, yard.fences, yard.things])] = true
	for tree: Dictionary in world.trees_near(area):
		found.trees[[tree.at, tree.seed]] = true
	for car: Dictionary in world.cars_near(area):
		found.cars[[car.at, car.kind, car.turn]] = true
	for chunk in WorldMap.chunks_in(area):
		for cable in world.cables_in(chunk):
			found.cables[[cable[0].at, cable[1].at]] = true
	for object: Dictionary in world.objects_near(area):
		found["street objects"][[object.at, object.kind]] = true
	return found


func test_served_game() -> void:
	print("What the backend says about a game")
	var game := ServedGame.new()
	var sent := '{"id":"2x4egf7mq7","seed":982489,"lat":40.79451234567,"lon":-80.13651234567,"same_map":true}'
	check(game.read(JSON.parse_string(sent)) and game.id == "2x4egf7mq7" and game.run_seed == 982489 and game.same_map, "the game is read")
	check(game.lat == 40.79451234567 and game.lon == -80.13651234567, "and its place exactly")
	check(not game.read({}) and not game.read({ "error": "no such game" }), "an error is no game")
	game.free()
	var parts := { "tile": PackedByteArray([1]), "entrances": '{"available":true,"points":[[1,2,"yes"],[3]]}'.to_utf8_buffer(),
			"canopy": '{"available":true,"grid":30}'.to_utf8_buffer() }
	var extras := await MapLoader.read_extras(parts)
	check(extras.entrances.size() == 1 and extras.canopy.grid == 30.0 and not extras.has("overture") and not extras.has("tile"), "and so are the extras of a tile")
	check((await MapLoader.read_extras({ "tile": PackedByteArray() })).entrances == [], "which can all be missing")
	var rows := []
	for i in 450:
		rows.append({ "c": [i, -0.5], "g": { "type": "Polygon", "coordinates": [[[i, 1], [2, 3]]] }, "n": ["Joe's", "A \"},{\" B", "}],\"places\":[{", "end}]}"][i % 4] })
	for lists: Array in [[rows, []], [[], rows], [rows, rows.slice(0, 100)], [rows.slice(0, 1), rows.slice(0, 3)]]:
		var long := JSON.stringify({ "available": true, "buildings": lists[0], "fences": [], "places": lists[1] }, "", false)
		check(await MapLoader.read_json(long) == JSON.parse_string(long), "long lists of %d and %d are read the same bit by bit" % [lists[0].size(), lists[1].size()])


func test_day_clock() -> void:
	print("The time of day")
	var clock := DayClock.new(7)
	check(is_equal_approx(clock.hour(), DayClock.new(7).hour()) and absf(DayClock.new(8).hour() - clock.hour()) > 0.01, "it comes from the game's seed")
	clock.set_hour(9.0)
	var ahead := DayClock.new(7, 60.0).hour() - DayClock.new(7).hour()
	check(absf(ahead - 60.0 / DayClock.DAY_HOUR) < 0.01, "someone who joins later sees the time it has become")
	check(range(50).all(func(i: int) -> bool: return DayClock.is_day(DayClock.new(i).hour())), "a game always begins by day")
	OS.delay_msec(1200)
	check(absf(clock.hour() - 9.01) < 0.005, "it goes on by itself")
	for hour: float in [0.0, 5.9, 6.0, 12.0, 17.9, 18.0, 23.9]:
		clock.set_hour(hour)
		check(absf(wrapf(clock.hour() - hour, -12.0, 12.0)) < 0.01, "it can be set to %s" % DayClock.words(hour))
	clock.set_hour(DayClock.SUNSET - 0.001)
	clock._made -= 1000
	check(clock.hour() > DayClock.SUNSET and not DayClock.is_day(clock.hour()), "night follows sunset")
	clock._made -= int(DayClock.NIGHT * 1000.0)
	check(DayClock.is_day(clock.hour()) and clock.hour() < DayClock.SUNRISE + 0.1, "and sunrise the night")
	check(DayClock.is_hour(0.0) and not DayClock.is_hour(24.0) and not DayClock.is_hour(NAN) and not DayClock.is_hour("7"), "nonsense is no time")
	check(DayClock.words(7.5) == "7:30" and DayClock.words(14.0) == "14:00", "it is written as a time")
	var game := ServedGame.new()
	var sent := '{"id":"2x4egf7mq7","seed":1,"lat":40.5,"lon":-80.5%s}'
	check(game.read(JSON.parse_string(sent % ',"age":90.5')) and game.age == 90.5, "the backend says how long a game has gone on")
	check(game.read(JSON.parse_string(sent % "")) and game.age == 0.0, "and an old backend that does not is no trouble")
	game.free()


func test_daylight() -> void:
	print("Sun and shadows")
	var game := await new_game()
	var daylight: Daylight = game.daylight
	var sun: DirectionalLight3D = daylight.sun
	# A light shines along its -Z, and shadows fall the same way.
	daylight.set_hour(8.0)
	check(-sun.global_basis.z.x < -0.3 and sun.shadow_enabled, "in the morning shadows fall to the west")
	daylight.set_hour(12.0)
	check(absf(sun.global_basis.z.x) < 0.01 and -sun.global_basis.z.z < -0.3, "at noon to the north")
	check(not daylight._filter.visible and is_equal_approx(sun.light_energy, 1.0), "with nothing orange")
	var noon := sun.global_basis.z.y
	daylight.set_hour(16.0)
	check(-sun.global_basis.z.x > 0.3, "and in the afternoon to the east")
	daylight.set_hour(17.0)
	check(sun.global_basis.z.y < noon * 0.7, "they are longer when the sun is low")
	check(daylight._filter.visible and daylight._filter.color.a > 0.05 and daylight.layer < game.hud.layer, "towards sunset the picture turns orange, and the bars do not")
	check(Daylight.strength(DayClock.SUNRISE) == 0.0 and Daylight.strength(DayClock.SUNSET) == 0.0, "the light is out while sun and moon change over")
	var by_day := daylight.sky.ambient_light_energy
	daylight.set_hour(0.0)
	check(sun.visible and sun.light_energy > 0.1 and sun.light_energy < 0.5 and sun.global_basis.z.y > 0.5, "at midnight the moon stands high and shines faintly")
	check(daylight.sky.ambient_light_energy < by_day * 0.6 and daylight.sky.fog_light_color.get_luminance() < 0.15, "and it is dark, the haze too")
	check(not daylight._filter.visible and daylight.sky_material.get_shader_parameter("night") == 1.0, "with stars and nothing orange")
	var jumps := 0
	var last := 0.0
	for i in 24 * 60:
		var dark := Daylight.darkness(i / 60.0) + Daylight.glow(i / 60.0) + Daylight.strength(i / 60.0)
		jumps += int(i > 0 and absf(dark - last) > 0.1)
		last = dark
	check(jumps == 0, "it never gets dark or light all at once")
	game.admin._hour.value = 10.0
	check(absf(game.clock.hour() - 10.0) < 0.01, "the admin menu can change the time")
	game.admin.hour_buttons.Midnight.pressed.emit()
	check(game.clock.hour() < 0.01 and game.admin._hour_label.text.contains("0:00"), "to midnight with one tap")
	game.free()


func made_sidewalks(world: WorldMap) -> Array:
	var made := []
	for chunk: Vector2i in world._chunk_roads:
		made.append_array(world.roads_in(chunk).filter(func(road: Dictionary) -> bool: return ["walk", "join"].has(road.made)))
	return made


func test_lane_lines() -> void:
	print("Lines are painted along streets")
	var count := func(kind: String, oneway: bool) -> Array:
		var across := LaneLines.lines_across(WorldMap.ROAD_WIDTHS[kind] * WorldMap.SCALE, oneway, LaneLines.DASHED_MIDDLE.has(kind))
		var yellow := across.filter(func(line: Dictionary) -> bool: return line.yellow)
		return [yellow.size(), across.size() - yellow.size()]
	check(count.call("minor", false) == [1, 0], "a side street has one yellow line")
	check(count.call("secondary", false) == [2, 0] and count.call("primary", false) == [2, 2], "a bigger one two, and more lanes if it is wide")
	check(count.call("minor", true) == [0, 1] and count.call("motorway", true)[0] == 0, "a one-way street has no yellow")
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/zelienople_street_objects.json"))
	var world := WorldMap.new(40.7945, -80.1365)
	await world.add_tile(Vector2i(4544, 6155), tile, null, [], { "available": true, "street": rows })
	world.fixed = true
	var lines := []
	for chunk: Vector2i in world._chunk_lane_lines:
		lines.append_array(world.lane_lines_in(chunk))
	check(lines.size() > 500, "a town has plenty (%d)" % lines.size())
	# Beside the edge, the asphalt under a line can be the next tile's.
	var inside := world.tile_rect_of(Vector2i(4544, 6155)).grow(-12.0)
	check(lines.all(func(line: Dictionary) -> bool: return Array(line.points).all(func(p: Vector2) -> bool: return not inside.has_point(p) or world.on_street(p))), "all on streets")
	var crossings := []
	for some: Array in world._chunk_crossings.values():
		crossings.append_array(some)
	check(not crossings.any(func(c: Dictionary) -> bool:
		var stripes := StreetObjects._crossing_outline(c.at, c.along, c.width / 2.0, 0.0)
		return lines.any(func(line: Dictionary) -> bool: return line.points[0].distance_to(c.at) < 90.0 and not Geometry2D.intersect_polyline_with_polygon(line.points, stripes).is_empty())), "none runs over a crosswalk")
	var junction := Vector2(-0.3, -8.0) # where Main Street crosses
	check(not lines.any(func(line: Dictionary) -> bool: return LaneLines._along(line.points, junction).y < 8.0), "none runs through a junction")
	var bare := await fixture_world()
	check(not bare._chunk_lane_lines.is_empty(), "streets have them without Overture data too")


func test_power_lines() -> void:
	print("Power poles and cables")
	var world := await fixture_world()
	var poles := []
	var cables: Array[Array] = []
	for chunk: Vector2i in world._chunk_objects:
		poles.append_array(world.objects_in(chunk).filter(func(o: Dictionary) -> bool: return o.kind.begins_with("PowerPole")))
	for chunk: Vector2i in world._chunk_cables:
		cables.append_array(world.cables_in(chunk))
	check(poles.size() > 100 and cables.size() > 100, "streets have them (%d poles, %d stretches of cable)" % [poles.size(), cables.size()])
	check(["PowerPole", "PowerPoleTransformer", "PowerPoleCorner"].all(func(kind: String) -> bool:
		return poles.any(func(pole: Dictionary) -> bool: return pole.kind == kind)), "some carry transformers, and some cables both ways")
	check(not poles.any(func(pole: Dictionary) -> bool: return world.building_at(pole.at, 0.3) >= 0), "none stands in a wall")
	check(not poles.any(func(pole: Dictionary) -> bool: return world._near_road(pole.at, 0.2)), "or on a road, a path or a driveway")
	check(not cables.any(func(cable: Array) -> bool: return cable[0].at.distance_to(cable[1].at) > PowerLines.LONGEST), "no cable is too long")
	var through := cables.filter(func(cable: Array) -> bool:
		var line := PackedVector2Array([cable[0].at, cable[1].at])
		return Array(world.buildings_near(WorldMap._bounds_of(line))).any(func(id: int) -> bool:
			return not Geometry2D.intersect_polyline_with_polygon(line, world.buildings[id]).is_empty()))
	check(through.is_empty(), "or goes through a building (%d)" % through.size())
	var held := {}
	for cable in cables:
		for pole: Dictionary in cable:
			held[pole.at] = true
	var bare := poles.filter(func(pole: Dictionary) -> bool: return not held.has(pole.at)).size()
	check(bare <= poles.size() / 20, "hardly a pole stands alone (%d)" % bare)
	# At both ends, and never below what a truck needs.
	var lowest := INF
	var ends_right := true
	for cable in cables:
		var builder := MeshBuilder.new()
		PowerLines.draw(builder, cable[0], cable[1])
		for point in builder.vertices:
			lowest = minf(lowest, point.y)
		var way: Vector2 = (cable[1].at - cable[0].at).normalized()
		for pole: Dictionary in cable:
			for hook in PowerLines.hooks_on(pole, way):
				ends_right = ends_right and Array(builder.vertices).any(func(point: Vector3) -> bool: return point.distance_to(hook) < 0.01) and Vector2(hook.x, hook.z).distance_to(pole.at) < 1.3
	check(ends_right and lowest > 5.0, "cables hang from pole to pole, well above the street (%.1f)" % lowest)

	# A street that runs on from one tile to the next, with poles put by hand beside it.
	var at := [Vector2i(4544, 6155), Vector2i(4545, 6155)]
	var street := VectorTile.new()
	street.layers = { "transportation": { "extent": 4096, "features": [{ "shape": VectorTile.Shape.LINE, "props": { "class": "minor" },
			"parts": [PackedVector2Array([Vector2(-64, 2048), Vector2(4160, 2048)])] }] } }
	for order: Array in [[0, 1], [1, 0]]:
		var joined := WorldMap.new(40.7945, -80.1365)
		var rect := joined.tile_rect_of(at[0])
		var spot := Vector2(rect.get_center().x, rect.get_center().y + 7.0)
		var row := { "c": lon_lat(joined, spot + Vector2(0, 20)), "poles": [lon_lat(joined, spot)], "transformers": [lon_lat(joined, spot + Vector2(50, 0))] }
		for i: int in order:
			await joined.add_tile(at[i], street, null, [], {}, {}, {}, { "building_shapes": { "buildings": [row] if i == 0 else [] } })
		joined.fixed = true
		var over := []
		for chunk in WorldMap.chunks_in(Rect2(rect.end.x - 80.0, rect.get_center().y - 80.0, 160, 160)):
			over.append_array(joined.cables_in(chunk).filter(func(cable: Array) -> bool:
				return (cable[0].at.x < rect.end.x) != (cable[1].at.x < rect.end.x)))
		check(over.size() == 1, "one cable goes on from tile to tile (%d)" % over.size())
		var given := joined.objects_near(Rect2(spot, Vector2.ZERO).grow(8.0)) + joined.objects_near(Rect2(spot + Vector2(50, 0), Vector2.ZERO).grow(8.0))
		check(given.size() == 2 and given[0].at.distance_to(spot) < 1.5 and given[0].kind == "PowerPole" and given[1].kind == "PowerPoleTransformer",
				"and poles put by hand stand where they were put, on that side of the street")


func test_curbs() -> void:
	print("Streets have curbs")
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/zelienople_street_objects.json"))
	var world := WorldMap.new(40.7945, -80.1365)
	await world.add_tile(Vector2i(4544, 6155), tile, null, [], { "available": true, "street": rows })
	world.fixed = true
	var raised := 0
	var on_road := 0
	var in_building := 0
	var up := func(curb: Dictionary) -> bool: return minf(curb.from, curb.to) >= CurbMaker.HEIGHT
	for chunk: Vector2i in world._chunk_curbs:
		for curb in world.curbs_in(chunk):
			var points: PackedVector2Array = curb.points
			for i in range(1, points.size()):
				var middle := (points[i - 1] + points[i]) / 2.0
				in_building += int(world.building_at(middle, 0.0) >= 0)
				if not up.call(curb):
					continue
				raised += 1
				for near in WorldMap.chunks_in(Rect2(middle, Vector2.ZERO).grow(16.0)):
					on_road += int(world.roads_in(near).any(func(road: Dictionary) -> bool:
						return not road.footpath and road.made != "driveway" and world._distance_to_line(middle, road.points) < road.width / 2.0 - 0.3))
	check(raised > 500, "along plenty of street (%d pieces)" % raised)
	check(on_road == 0, "none stands on a road or across an alley (%d)" % on_road)
	check(in_building == 0, "none is in a building (%d)" % in_building)
	var stands_at := func(spot: Vector2) -> bool:
		for chunk in WorldMap.chunks_in(Rect2(spot, Vector2.ZERO).grow(1.0)):
			for curb in world.curbs_in(chunk):
				if up.call(curb) and world._distance_to_line(spot, curb.points) < 0.5:
					return true
		return false
	var blocked := 0
	var seen := 0
	for chunk: Vector2i in world._chunk_driveways:
		for driveway: Dictionary in world.driveways_in(chunk):
			if driveway.road.sort == "street":
				seen += 1
				blocked += int(stands_at.call(driveway.kerb))
	check(seen > 20 and blocked == 0, "it is lowered at driveways (%d of %d are not)" % [blocked, seen])
	# Two halves of one street, as the map often has them.
	var halves: Array[PackedVector2Array] = [PackedVector2Array([Vector2(0, 0), Vector2(20, 0)]), PackedVector2Array([Vector2(40, 0), Vector2(20.05, 0)])]
	check((await CurbMaker._joined(halves)).size() == 1, "and goes on where the map cuts a street in two")


func test_made_sidewalks() -> void:
	print("Sidewalks are made up where crosswalks lead nowhere")
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/zelienople_street_objects.json"))
	var bare := await fixture_world()
	check(made_sidewalks(bare).is_empty(), "none without crosswalks")
	var world := WorldMap.new(40.7945, -80.1365)
	await world.add_tile(Vector2i(4544, 6155), tile, null, [], { "available": true, "street": rows })
	world.fixed = true
	var streets := []
	for chunk: Vector2i in world._chunk_roads:
		# Sidewalks may cross driveways and lanes.
		streets.append_array(world.roads_in(chunk).filter(func(road: Dictionary) -> bool: return not road.footpath and road.width >= WorldMap.ROAD_WIDTHS.minor * WorldMap.SCALE))
	var ends := 0
	var joined := 0
	for chunk: Vector2i in world._chunk_crossings:
		for crossing: Dictionary in world.crossings_in(chunk):
			for side: float in [-1.0, 1.0]:
				var kerb: Vector2 = crossing.at + crossing.along.orthogonal() * side * crossing.width / 2.0
				ends += 1
				joined += int(world.on_sidewalk(kerb, 1.0))
	check(ends > 20 and joined >= ends * 0.9, "crosswalks lead to a sidewalk (%d of %d ends)" % [joined, ends])
	var made := made_sidewalks(world)
	# Ways from the kerb have to reach onto a sidewalk, not stop short.
	var short := 0
	for join: Dictionary in made.filter(func(road: Dictionary) -> bool: return road.made == "join"):
		var end: Vector2 = join.points[-1]
		var inside_chunk := WorldMap.chunk_rect(WorldMap.chunk_of(end)).grow(-0.1).has_point(end)
		if inside_chunk and not made.any(func(road: Dictionary) -> bool: return road.made == "walk" and WorldMap._distance_to_line(end, road.points) <= road.width / 2.0 + 0.05):
			short += 1
	check(short == 0, "and the way there has no gap (%d)" % short)
	var spots := 0
	var in_walls := 0
	var on_streets := 0
	var in_water := 0
	for road: Dictionary in made:
		for i in range(1, road.points.size()):
			var steps := ceili(road.points[i - 1].distance_to(road.points[i]))
			for s in steps + 1:
				var spot: Vector2 = road.points[i - 1].lerp(road.points[i], float(s) / maxi(steps, 1))
				spots += 1
				in_walls += int(world.building_at(spot, SidewalkMaker.WIDTH * 0.45) >= 0)
				if road.made == "walk":
					in_water += int(world.in_water(spot))
					on_streets += int(streets.any(func(street: Dictionary) -> bool:
						return WorldMap._distance_to_line(spot, street.points) < street.width / 2.0 + 1.5))
	check(spots > 1000 and in_walls == 0, "they keep clear of buildings (%d of %d spots)" % [in_walls, spots])
	check(on_streets == 0, "they stay off the streets (%d)" % on_streets)
	check(in_water == 0, "and out of the water (%d)" % in_water)

	# A building read later, as from the next tile, pushes them back too.
	var walk: Dictionary = made.filter(func(road: Dictionary) -> bool: return road.made == "walk" and road.points[0].distance_to(road.points[1]) > 20.0)[0]
	var on := (walk.points[0] + walk.points[1] as Vector2) / 2.0
	check(world.on_sidewalk(on), "a spot on one is on a sidewalk")
	world._add_building(WorldMap._rect_polygon(Rect2(on, Vector2.ZERO).grow(4.0)))
	check(not world.on_sidewalk(on, 1.0), "and no longer once a building stands there")


func test_sidewalk_slabs() -> void:
	print("Sidewalk slabs lie side by side")
	var wide := SidewalkMaker.WIDTH
	var curve := PackedVector2Array()
	for i in 10:
		curve.append(Vector2(100, 0) + Vector2.from_angle(i * 0.17) * 30.0)
	var lines: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(0, 0), Vector2(40, 0), Vector2(40, 50)]), # a corner
		PackedVector2Array([Vector2(0, 100), Vector2(40, 100), Vector2(10, 140)]), # a sharp one
		curve,
		PackedVector2Array([Vector2(50, 0), Vector2(40, 0)]), # from the kerb to the corner
		PackedVector2Array([Vector2(20, 20), Vector2(20, 0)]), # ends on one
		PackedVector2Array([Vector2(0, 40), Vector2(60, 20)]), # crosses one at a slant
	]
	var chains: Array[Dictionary] = []
	for line in lines:
		chains.append({ "line": line, "made": false })
	var slabs := SidewalkSlabs.new()
	await slabs.lay(chains)
	check(overlap_of(slabs.pieces) < 0.1, "none lies on another (%.2f)" % overlap_of(slabs.pieces))
	var bare := 0
	for line in lines:
		for i in range(1, line.size()):
			for s in range(1, 40):
				var spot := line[i - 1].lerp(line[i], s / 40.0)
				bare += int(not slabs.pieces.any(func(piece: Dictionary) -> bool:
					return Geometry2D.offset_polygon(piece.outline, 0.02).any(func(grown: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(spot, grown))))
	check(bare == 0, "and there is no gap (%d spots)" % bare)
	var askew := 0
	var joints := 0
	for piece in slabs.pieces.filter(func(found: Dictionary) -> bool: return found.outline.size() == 4 and found.tag < 2.0 and absf(found.uvs[0].x) == 1.0):
		for i: int in [0, 2]:
			var joint: Vector2 = piece.outline[i + 1] - piece.outline[i]
			joints += 1
			askew += int(absf(joint.length() - wide) > 0.01 or absf(joint.normalized().dot((piece.outline[2] - piece.outline[1]).normalized())) > 0.01)
	check(joints > 10 and askew == 0, "joints run straight across (%d of %d do not)" % [askew, joints])
	check(slabs.pieces.any(func(piece: Dictionary) -> bool: return piece.bounds.is_equal_approx(Rect2(40, 0, 0, 0).grow(wide / 2.0))), "a corner is one square slab")

	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/zelienople_street_objects.json"))
	var world := WorldMap.new(40.7945, -80.1365)
	await world.add_tile(Vector2i(4544, 6155), tile, null, [], { "available": true, "street": rows })
	world.fixed = true
	var pieces: Array[Dictionary] = []
	for chunk: Vector2i in world._chunk_slabs:
		pieces.append_array(world.slabs_in(chunk))
	check(pieces.size() > 200 and overlap_of(pieces) < 1.0, "nor in a real town (%.2f over %d pieces)" % [overlap_of(pieces), pieces.size()])
	# Crosswalks at a corner lead straight onto the sidewalk of the other street.
	var square := 0
	var ends := 0
	for join: Dictionary in made_sidewalks(world).filter(func(road: Dictionary) -> bool: return road.made == "join"):
		ends += 1
		square += int(join.points.size() == 2)
	check(ends > 20 and square >= ends * 0.9, "ways from crosswalks are straight (%d of %d)" % [square, ends])


## How much ground is covered more than once.
func overlap_of(pieces: Array[Dictionary]) -> float:
	var twice := 0.0
	var grid := {}
	for i in pieces.size():
		var seen := {}
		for k in SidewalkMaker._near(grid, pieces[i].bounds):
			if seen.has(k) or not pieces[k].bounds.intersects(pieces[i].bounds):
				continue
			seen[k] = true
			for part in Geometry2D.intersect_polygons(pieces[i].outline, pieces[k].outline):
				twice += WorldMap._area(part)
		SidewalkMaker._file(grid, i, pieces[i].bounds.position, pieces[i].bounds.end)
	return twice


func test_driveways() -> void:
	print("Houses get driveways that join the street")
	var world := await fixture_world()
	var driveways := world.driveways_near(world.tile_rect_of(Vector2i(4544, 6155)))
	var houses := range(world.buildings.size()).filter(func(id: int) -> bool: return world.is_house(id)).size()
	print("     %d driveways for %d houses" % [driveways.size(), houses])
	check(driveways.size() > houses * 0.4 and driveways.size() < houses, "most houses with room get one")
	var loose := 0
	var in_walls := 0
	var overlapping := 0
	var overgrown := 0
	var blocked := 0
	var at_garage := 0
	for driveway in driveways:
		# A road just past the tile's edge comes with the next tile.
		var road_at: Vector2 = driveway.kerb - driveway.out * driveway.road.half * 1.2
		loose += int(world.tile_rect_of(Vector2i(4544, 6155)).has_point(road_at) and not world.on_street(driveway.points[0]))
		for id in world.buildings_near(driveway.bounds):
			in_walls += int(not Geometry2D.intersect_polygons(driveway.outline, world.buildings[id]).is_empty())
		for other in world.driveways_near(driveway.bounds):
			overlapping += int(other.house != driveway.house and not Geometry2D.intersect_polygons(driveway.outline, other.outline).is_empty())
		for tree: Dictionary in world.trees_near(driveway.bounds):
			overgrown += int(Geometry2D.is_point_in_polygon(tree.at, driveway.outline))
		# Someone can walk it from the kerb to its end.
		for i in 11:
			blocked += int(not world.is_open(driveway.kerb.lerp(driveway.points[1] - driveway.out * 0.7, i / 10.0), 0.5) and world.cars_near(driveway.bounds).is_empty())
		at_garage += int(world.garages.values().any(func(garage: Dictionary) -> bool:
			var off: Vector2 = garage.door_at - driveway.points[1]
			return garage.house == driveway.house and absf(off.cross(garage.out)) < garage.door_width / 2.0 and absf(off.dot(garage.out)) < 1.0))
	check(loose == 0, "every one reaches a road (%d do not)" % loose)
	check(in_walls == 0, "none runs into a building (%d)" % in_walls)
	check(overlapping == 0, "none overlaps another (%d)" % overlapping)
	check(overgrown == 0, "no tree grows on one (%d)" % overgrown)
	check(blocked == 0, "nothing stands in the way (%d spots)" % blocked)
	check(at_garage == driveways.size(), "every one ends at a garage door (%d of %d)" % [at_garage, driveways.size()])
	var asphalt := driveways.filter(func(driveway: Dictionary) -> bool: return driveway.paved == "asphalt").size()
	check(asphalt > driveways.size() * 0.25 and asphalt < driveways.size() * 0.55, "some are asphalt, most concrete (%d of %d)" % [asphalt, driveways.size()])

	# One read later, as from the next tile, wins.
	var on: Vector2 = (driveways[0].kerb + driveways[0].points[1]) / 2.0
	check(world._near_road(on, 0.0) and not world.on_street(on), "a driveway is no street for cars")
	world._add_building(WorldMap._rect_polygon(Rect2(on, Vector2.ZERO).grow(3.0)))
	check(not world.driveways_near(world.tile_rect_of(Vector2i(4544, 6155))).any(func(driveway: Dictionary) -> bool: return is_same(driveway, driveways[0])) \
			and not world._near_road(on, 0.0), "one is gone once a building stands on it")


## Houses on a street running east at z 0, given as [middle, size], and the
## driveways they get. `name` picks the luck.
## The lots below are drawn for a map 2.2 times life size, as it once was.
const MAP_DRAWN := WorldMap.SCALE / 2.2


func made_driveways(houses: Array, lanes: Array[Dictionary] = [], name := "a") -> Array[Dictionary]:
	return (await driveway_maker(houses, lanes, name)).driveways


func driveway_maker(houses: Array, lanes: Array[Dictionary] = [], name := "a") -> DrivewayMaker:
	var world := WorldMap.new()
	const K := MAP_DRAWN
	var names := {}
	for house: Array in houses:
		var id := world._add_building(WorldMap._rect_polygon(Rect2((house[0] - house[1] / 2.0) * K, house[1] * K)))
		names[id] = [name, id]
	var none: Array[PackedVector2Array] = []
	var streets: Array[Dictionary] = [{ "points": PackedVector2Array([Vector2(-200, 0), Vector2(200, 0)]), "half": 7.0 * K, "kind": "minor", "level": "" }]
	var scaled: Array[Dictionary] = []
	for lane in lanes:
		scaled.append(lane.merged({ "points": Transform2D(0.0, Vector2.ONE * K, 0.0, Vector2.ZERO) * (lane.points as PackedVector2Array), "half": lane.half * K }, true))
	var maker := DrivewayMaker.new()
	await maker.make(world, Rect2(-300, -300, 600, 600), names, none, streets, scaled, none)
	return maker


func test_driveway_rules() -> void:
	const K := MAP_DRAWN
	print("Driveways go where they make sense")
	var house := [Vector2(0, 40), Vector2(24, 18)]
	var with_one := 0
	var square := 0
	for i in 100:
		var made := await made_driveways([house], [], str(i))
		with_one += made.size()
		if not made.is_empty():
			square += int(absf(made[0].out.y) > 0.99 and is_equal_approx(made[0].kerb.y, 7.0 * K) and made[0].points[1].y > 25.0 * K)
	check(with_one > 75 and with_one < 98, "most houses get one, not all (%d of 100)" % with_one)
	check(square == with_one, "straight from the kerb to the house (%d)" % square)
	# A name whose luck gives it one.
	var lucky := ""
	for i in 100:
		if not (await made_driveways([house], [], str(i))).is_empty():
			lucky = str(i)
			break
	var lane: Array[Dictionary] = [{ "points": PackedVector2Array([Vector2(18, 0), Vector2(18, 45)]), "half": 4.5, "level": "", "service": "driveway" }]
	check((await made_driveways([house], lane, lucky)).is_empty(), "a house with a mapped driveway gets no other")
	check((await made_driveways([[Vector2(0, 17), Vector2(24, 18)], [Vector2(24, 17), Vector2(23, 18)], [Vector2(-24, 17), Vector2(23, 18)]], [], lucky)).all(func(driveway: Dictionary) -> bool: return driveway.house != 0),
			"nor does one right at the street, wall to wall with its neighbours")
	var behind := await driveway_maker([house, [Vector2(18, 75), Vector2(12, 12)]], [], lucky)
	check(behind.driveways.size() == 1 and behind.garages[0].building == 1 and behind.driveways[0].points[1].y > 67.0 * K, "it leads past the house to a garage behind")
	var alley: Array[Dictionary] = [{ "points": PackedVector2Array([Vector2(-200, 87), Vector2(200, 87)]), "half": 4.5, "level": "", "service": "alley" }]
	var at_alley := await driveway_maker([house, [Vector2(0, 75), Vector2(12, 12)]], alley, lucky)
	check(at_alley.driveways.is_empty() and at_alley.garages.size() == 1 and at_alley.garages[0].door_at.is_equal_approx(Vector2(0, 81) * K), "a garage right at an alley opens onto it and needs none")
	at_alley = await driveway_maker([house, [Vector2(0, 68), Vector2(12, 12)], [Vector2(20, 68), Vector2(12, 12)]], alley, lucky)
	check(at_alley.garages.size() == 2 and at_alley.driveways.size() == 2 and at_alley.driveways.all(func(driveway: Dictionary) -> bool: return driveway.road.sort == "alley"),
			"a home may have two there, and those further back get a short driveway")
	var inside := await driveway_maker([house], alley, lucky)
	check(inside.garages.size() == 1 and inside.garages[0].attached and inside.garages[0].building == 0, "without a building for it, the garage is in the house")
	var in_row := await driveway_maker([[Vector2(0, 40), Vector2(40, 22)], [Vector2(40, 36), Vector2(16, 14)]], [], lucky)
	check(in_row.outbuildings.is_empty(), "a small house in the row stays a house")
	# The luck to have one is there, but the house fills its lot.
	check((await driveway_maker([[Vector2(0, 40), Vector2(14, 12)], [Vector2(15, 40), Vector2(14, 60)], [Vector2(-15, 40), Vector2(14, 60)]], [], lucky)).garages.all(func(garage: Dictionary) -> bool: return garage.house != 0),
			"a house with room for no garage gets no driveway")
	var to_house: Array[Dictionary] = [{ "points": PackedVector2Array([Vector2(6, 0), Vector2(6, 28)]), "half": 4.5, "level": "", "service": "driveway" }]
	var mapped := await driveway_maker([[Vector2(0, 40), Vector2(28, 24)]], to_house, lucky)
	check(mapped.driveways.is_empty() and mapped.garages.size() == 1 and absf(mapped.garages[0].door_at.x - 6.0 * K) < mapped.garages[0].door_width / 2.0, "a mapped driveway to a house gets a garage at its end")
	check((await made_driveways([[Vector2(0, 170), Vector2(24, 18)]], [], lucky)).is_empty(), "nor does a house far from any street")


func test_garages() -> void:
	print("Garages have cars and doors")
	var world := await fixture_world()
	var garages: Array = world.garages.values()
	var in_house := garages.filter(func(garage: Dictionary) -> bool: return garage.attached)
	var closed := garages.filter(func(garage: Dictionary) -> bool: return garage.closed).size()
	print("     %d garages, %d in houses" % [garages.size(), in_house.size()])
	check(in_house.size() > 100 and garages.size() - in_house.size() > 100, "some in houses, some apart")
	check(closed > garages.size() * 0.4 and closed < garages.size() * 0.6, "about half are closed (%d)" % closed)
	var counts := [0, 0, 0]
	var astray := 0
	for garage: Dictionary in garages:
		counts[garage.cars.size()] += 1
		for car: Dictionary in garage.cars:
			astray += int(not Geometry2D.clip_polygons(car.outline, garage.shape).is_empty() or car.kind.begins_with("Crashed"))
		if garage.cars.size() == 2:
			astray += int(garage.room_for != 2 or not Geometry2D.intersect_polygons(garage.cars[0].outline, garage.cars[1].outline).is_empty())
	check(counts.min() > 20, "with no car, one or two (%s)" % [counts])
	check(astray == 0, "whole cars, inside and clear of each other (%d are not)" % astray)
	var no_room := 0
	var shut_in := 0
	var odd := 0
	for garage: Dictionary in in_house.slice(0, 120):
		var id: int = garage.building
		var doors := world.walls_of(id).filter(func(wall: Dictionary) -> bool: return wall.has("garage"))
		odd += int(doors.size() != 1 or doors[0].a.distance_to(doors[0].b) < garage.door_width + 0.6)
		odd += int(not world.walls_of(id).any(func(wall: Dictionary) -> bool: return wall.door and wall.front and not wall.has("garage")))
		var plan := world.plan_of(id)
		no_room += int(plan == null or plan.room_at(garage.door_at + garage.out * 2.0, 0).get("type", "") != "garage")
		shut_in += int(plan != null and not plan.levels[0].walls.any(func(wall: Dictionary) -> bool: return wall.door and WorldMap._distance_to_outline(wall.door_at, garage.shape) < 0.1))
	check(odd == 0, "each has a wall for its door, and the house a front door elsewhere (%d do not)" % odd)
	check(no_room == 0, "it is a room of its house (%d are not)" % no_room)
	check(shut_in <= 1, "with a door to the other rooms (%d have none)" % shut_in)

	var game := await new_game(7, world)
	for shut: bool in [true, false]:
		var garage: Dictionary = in_house.filter(func(g: Dictionary) -> bool: return g.closed == shut and g.cars.size() == 1)[0]
		var out := Vector3(garage.out.x, 0, garage.out.y)
		var door := Vector3(garage.door_at.x, 0, garage.door_at.y)
		await game.town.build_around(garage.door_at)
		await physics_frame
		var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
		for mask: int in [game.player.collision_mask, Player.HIT_MASK, Zombie.WALL_MASK]:
			var ray := PhysicsRayQueryParameters3D.create(door - out * 0.8 + Vector3.UP * Player.MUZZLE_HEIGHT, door + out * 0.8 + Vector3.UP * Player.MUZZLE_HEIGHT, mask)
			check(space.intersect_ray(ray).is_empty() != shut, "%s stops %s" % ["a closed door" if shut else "nothing in an open one", ["people", "bullets", "zombies' sight"][[game.player.collision_mask, Player.HIT_MASK, Zombie.WALL_MASK].find(mask)]])
		var path: PackedVector2Array = game.town.find_path(door - out * 1.2, door + out * 1.2)
		var length := 0.0
		for i in range(1, path.size()):
			length += path[i - 1].distance_to(path[i])
		check((length > 5.0) == shut, "zombies walk %s (%.1f)" % ["around by the house" if shut else "straight in", length])
	game.free()


func test_backyards() -> void:
	print("Houses that stand alone have backyards")
	var world := await fixture_world()
	var yards: Array = world.backyards.values()
	var houses := range(world.buildings.size()).filter(func(id: int) -> bool: return world.is_house(id)).size()
	var fenced := yards.filter(func(yard: Dictionary) -> bool: return yard.fences.any(func(fence: Dictionary) -> bool: return fence.kind != "railing"))
	var porches := yards.filter(func(yard: Dictionary) -> bool: return not yard.patio.is_empty() and yard.patio.porch).size()
	var patios := yards.filter(func(yard: Dictionary) -> bool: return not yard.patio.is_empty()).size() - porches
	var pools := yards.filter(func(yard: Dictionary) -> bool: return not yard.pool.is_empty())
	var gardens := yards.filter(func(yard: Dictionary) -> bool: return yard.things.any(func(thing: Dictionary) -> bool: return thing.kind.begins_with("Garden"))).size()
	print("     %d for %d houses: %d fences, %d patios, %d porches, %d pools, %d gardens" % [yards.size(), houses, fenced.size(), patios, porches, pools.size(), gardens])
	check(yards.size() > houses * 0.4 and yards.size() < houses * 0.9, "many houses have one, not all")
	check(fenced.size() > yards.size() * 0.5 and fenced.size() < yards.size() * 0.9 and patios > 50 and porches > 50 and gardens > 50, "with fences, patios, porches and gardens")
	check(pools.size() > 20 and pools.size() < yards.size() * 0.3, "and a pool now and then")
	var in_the_way := 0
	var no_door := 0
	var overlapping := 0
	var loose := 0
	var overgrown := 0
	for yard: Dictionary in yards:
		var room := Geometry2D.offset_polygon(yard.outline, -0.05)
		for id in world.buildings_near(yard.bounds):
			in_the_way += int(room.any(func(part: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(part, world.buildings[id]).is_empty()))
		for driveway in world.driveways_near(yard.bounds):
			in_the_way += int(room.any(func(part: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(part, driveway.outline).is_empty()))
		no_door += int(not world.walls_of(yard.house).any(func(wall: Dictionary) -> bool: return wall.door and wall.door_at.distance_to(yard.door_at) < 1.0 + wall.a.distance_to(wall.b) / 2.0))
		for chunk in WorldMap.chunks_in(yard.bounds):
			for other: Dictionary in world.backyards_in(chunk):
				overlapping += int(other.house != yard.house and room.any(func(part: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(part, other.outline).is_empty()))
		var around := Geometry2D.offset_polygon(yard.outline, 0.4)[0]
		for part: Array in [[yard.patio, "outline"], [yard.pool, "around"]]:
			if not part[0].is_empty():
				loose += int(not Geometry2D.clip_polygons(part[0][part[1]], around).is_empty())
				for tree: Dictionary in world.trees_near(yard.bounds):
					overgrown += int(Geometry2D.is_point_in_polygon(tree.at, part[0][part[1]]))
		for fence: Dictionary in yard.fences:
			for point: Vector2 in fence.points:
				loose += int(not Geometry2D.is_point_in_polygon(point, around))
		for thing: Dictionary in yard.things:
			loose += int(not Geometry2D.is_point_in_polygon(thing.at, yard.outline))
	check(in_the_way == 0, "no building or driveway in one (%d)" % in_the_way)
	check(overlapping == 0, "none overlaps another (%d)" % overlapping)
	check(no_door == 0, "every one has a door of its house on it (%d do not)" % no_door)
	check(loose == 0, "everything lies in its own yard (%d do not)" % loose)
	check(overgrown == 0, "no tree grows on a patio or in a pool (%d)" % overgrown)

	# Zombies must find their way in from the street, by the gate or through the house.
	var game := await new_game(7, world)
	var town: Town = game.town
	var middle := world.tile_rect_of(Vector2i(4544, 6155)).get_center()
	fenced.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.bounds.get_center().distance_to(middle) < b.bounds.get_center().distance_to(middle))
	var shut := 0
	for yard: Dictionary in fenced.slice(0, 8):
		var spot := open_spot_in(world, yard)
		# Or else the town takes down again what is far from the player.
		game.player.position = Vector3(spot.x, 0, spot.y)
		await town.build_around(spot)
		await frames(5)
		var street := world.start_near(world.bounds[yard.house].get_center())
		shut += int(not spot.is_finite() or not reachable(town, Vector3(street.x, 0, street.y), Vector3(spot.x, 0, spot.y)))
	check(shut == 0, "zombies can get into fenced ones (%d of 8 are shut)" % shut)
	var with_pool: Dictionary = pools.filter(func(yard: Dictionary) -> bool: return not yard.fences.is_empty())[0]
	var pool: Dictionary = with_pool.pool
	game.player.position = Vector3(pool.middle.x, 0, pool.middle.y) + Vector3.BACK * 20.0
	await town.build_around(pool.middle)
	await frames(3)
	var side: Vector2 = pool.along * (pool.half.x + 1.2)
	var up := Vector3.UP * 0.5
	var ray := PhysicsRayQueryParameters3D.create(Vector3(pool.middle.x - side.x, 0, pool.middle.y - side.y) + up, Vector3(pool.middle.x, 0, pool.middle.y) + up, game.player.collision_mask)
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	check(world.in_water(pool.middle) and not space.intersect_ray(ray).is_empty(), "nobody walks into a pool")
	ray.collision_mask = Player.HIT_MASK
	check(space.intersect_ray(ray).is_empty(), "but bullets fly over it")
	game.free()


## An open spot in a backyard, or INF.
func open_spot_in(world: WorldMap, yard: Dictionary) -> Vector2:
	var box: Rect2 = yard.bounds
	for x in range(1, 12):
		for y in range(1, 12):
			var spot := box.position + box.size * Vector2(x, y) / 12.0
			if Geometry2D.is_point_in_polygon(spot, yard.outline) and world.is_open(spot, 0.9):
				return spot
	return Vector2.INF


func test_fence_shapes() -> void:
	print("Fences are solid from every side")
	var picture := YardArt.PICTURE.get_image()
	if picture.is_compressed():
		picture.decompress()
	var line := PackedVector2Array([Vector2(3, 2), Vector2(9.3, 4), Vector2(9.0, 5.1), Vector2(9.1, 5.2)])
	for kind: String in YardArt.POSTS:
		var builder := MeshBuilder.new()
		YardArt.add_fence(builder, { "kind": kind, "tint": Color.WHITE, "points": line })
		var inside_out := 0
		var clear := 0
		var astray := 0
		var reach: float = (YardArt.PLACES[YardArt.POSTS[kind]].size.x + 2) * YardArt.PIXEL
		for i in range(0, builder.vertices.size(), 3):
			var a := builder.vertices[i]
			var facing := (builder.vertices[i + 2] - a).cross(builder.vertices[i + 1] - a).normalized()
			inside_out += int(facing.dot(builder.normals[i].normalized()) < 0.99)
			var spot := (builder.uvs[i] + builder.uvs[i + 1] + builder.uvs[i + 2]) / 3.0 * Vector2(YardArt.SHEET)
			# Only wire has holes in its picture.
			clear += int(picture.get_pixelv(Vector2i(spot)).a < 0.5 and not (kind == "chain" and Rect2(YardArt.PLACES.chain).has_point(spot)))
			for k in 3:
				var at := builder.vertices[i + k]
				astray += int(at.y < -0.001 or at.y > WorldMap.FENCE_SHAPES[kind][0] + 0.15 or WorldMap._distance_to_line(Vector2(at.x, at.z), line) > reach)
		check(builder.vertices.size() > 0 and builder.uv2s.size() == builder.vertices.size(), "a %s fence is built" % kind)
		check(inside_out == 0 and clear == 0 and astray == 0, "its sides face out, are painted and stay in line (%d, %d, %d)" % [inside_out, clear, astray])


func test_backyard_rules() -> void:
	print("Backyards lie where they make sense")
	var house := [Vector2(0, 40), Vector2(24, 18)]
	var with_one := 0
	var behind := 0
	for i in 60:
		var made := await made_backyards([house], str(i))
		with_one += made.size()
		for yard in made:
			behind += int(yard.door_at.is_equal_approx(Vector2(0, 49) * MAP_DRAWN) and yard.bounds.position.y > 48.0 * MAP_DRAWN)
	check(with_one > 40 and with_one < 60, "most houses get one, not all (%d of 60)" % with_one)
	check(behind == with_one, "behind the house, seen from the street (%d)" % behind)
	var in_row := 0
	var halfway := 0
	var pairs := 0
	for i in 20:
		in_row += (await made_backyards([[Vector2(-14, 40), Vector2(14, 18)], [Vector2(0, 40), Vector2(14, 18)], [Vector2(14, 40), Vector2(14, 18)]], str(i))).size()
		var two := await made_backyards([[Vector2(-15, 40), Vector2(20, 18)], [Vector2(15, 40), Vector2(20, 18)]], str(i))
		if two.size() == 2:
			pairs += 1
			halfway += int(two[0].bounds.end.x < 0.01 and two[1].bounds.position.x > -0.01)
			var along := 0
			for yard in two:
				for fence: Dictionary in yard.fences:
					along += int(fence.points.size() == 2 and absf(fence.points[0].x) < 0.1 and absf(fence.points[1].x) < 0.1 and absf(fence.points[0].y - fence.points[1].y) > 15.0)
			halfway -= int(along > 1)
	check(in_row == 0, "townhouses get none (%d)" % in_row)
	check(pairs > 5 and halfway == pairs, "neighbours share the ground and the fence between them (%d of %d)" % [halfway, pairs])


## Like made_driveways().
func made_backyards(houses: Array, name: String) -> Array[Dictionary]:
	var lots := await driveway_maker(houses, [], name)
	var maker := BackyardMaker.new()
	for garage in lots.garages:
		lots._world._add_garage(garage)
	await maker.make(lots._world, lots, Rect2(-300, -300, 600, 600), [])
	return maker.yards


func test_door_clues() -> void:
	# A 10 x 8 m house (real meters) north of an east-west road.
	var world := WorldMap.new(40.0, -80.0)
	world.fixed = true
	var k := WorldMap.SCALE
	var house := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 8), Vector2(0, 8)])
	for i in house.size():
		house[i] *= k
	world._add_building(house)
	world._add_road(PackedVector2Array([Vector2(-40, 20) * k, Vector2(50, 20) * k]), 6.0 * k, false)
	world._walls.resize(world.buildings.size())
	var id := world.buildings.size() - 1
	var doors := world.walls_of(id).filter(func(w: Dictionary) -> bool: return w.door)
	var front: Dictionary = doors.filter(func(w: Dictionary) -> bool: return w.door_at.y > 7.0 * k)[0] if doors.any(func(w: Dictionary) -> bool: return w.door_at.y > 7.0 * k) else {}
	check(not front.is_empty(), "with no clues, the front door faces the street")
	check(doors.any(func(w: Dictionary) -> bool: return w.door_at.y < 1.0 * k), "and a back door faces away from it")

	# A driveway ending at the east wall, near its north end.
	world._walls.fill(null)
	world._add_clue(Vector2(12, 2) * k, false)
	doors = world.walls_of(id).filter(func(w: Dictionary) -> bool: return w.door)
	var side: Array = doors.filter(func(w: Dictionary) -> bool: return w.door_at.x > 9.0 * k)
	check(side.size() == 1 and side[0].door_at.y < 4.0 * k, "a door goes where a driveway ends")

	# A marked entrance beats the guesses.
	world._walls.fill(null)
	world._add_clue(Vector2(0, 5) * k, true)
	doors = world.walls_of(id).filter(func(w: Dictionary) -> bool: return w.door)
	var west: Array = doors.filter(func(w: Dictionary) -> bool: return w.door_at.x < 1.0 * k)
	check(not west.is_empty() and absf(west[0].door_at.y - 5.0 * k) < 0.5 * k, "a marked entrance gets a door right there")
	check(doors[0].door_at.x < 1.0 * k or west.size() == 1, "and it is a door")

	# A big store gets a wide front entrance.
	var store := PackedVector2Array([Vector2(100, 0), Vector2(140, 0), Vector2(140, 30), Vector2(100, 30)])
	for i in store.size():
		store[i] *= k
	world._add_building(store)
	world._walls.resize(world.buildings.size())
	world._walls.fill(null)
	var store_doors := world.walls_of(world.buildings.size() - 1).filter(func(w: Dictionary) -> bool: return w.door)
	check(store_doors.size() >= 2, "a big store has more than one door (%d)" % store_doors.size())
	check(store_doors.any(func(w: Dictionary) -> bool: return w.door_width > WorldMap.DOOR_WIDTH), "and a wide front entrance")
	# The door is cut where it says, not at the wall's middle.
	for wall: Dictionary in world.walls_of(id):
		if wall.door:
			var lintel: Array = MapChunk.wall_pieces(wall).filter(func(p: Dictionary) -> bool: return p.lintel)
			check(lintel.size() == 1 and ((lintel[0].a + lintel[0].b) / 2.0).distance_to(wall.door_at) < 0.01, "the doorway is cut at the door's spot")
			break


func test_outdoors() -> void:
	var start := Time.get_ticks_msec()
	var world := await fixture_world()
	print("     reading the tile took %d ms" % (Time.get_ticks_msec() - start))
	var kinds := {}
	var water_chunks: Array[Vector2i] = []
	var trees := 0
	start = Time.get_ticks_msec()
	for chunk: Vector2i in world._chunk_areas:
		for area: Dictionary in world.areas_in(chunk):
			kinds[area.kind] = kinds.get(area.kind, 0) + 1
		if not world.water_in(chunk).is_empty():
			water_chunks.append(chunk)
		trees += world.trees_in(chunk).size()
	print("     areas %s, %d trees, %d chunks with water, worked out in %d ms" % [kinds, trees, water_chunks.size(), Time.get_ticks_msec() - start])
	check(kinds.has("wood") and kinds.has("grass") and kinds.has("water"), "woods, grass and water come from the map")
	check(trees > 100, "woods grow trees (%d)" % trees)
	# Trees stay off roads and out of buildings and water.
	var misplaced := 0
	for chunk: Vector2i in world._chunk_areas:
		for tree: Dictionary in world.trees_in(chunk):
			if world.building_at(tree.at, 1.0) >= 0 or world._near_road(tree.at, 0.5) or world.in_water(tree.at):
				misplaced += 1
	check(misplaced == 0, "trees grow clear of roads, buildings and water (%d misplaced)" % misplaced)
	var by_kind := {}
	var by_doors := 0
	for chunk: Vector2i in world._chunk_areas:
		for tree: Dictionary in world.trees_in(chunk):
			by_kind[tree.kind] = by_kind.get(tree.kind, 0) + 1
			for id in world.buildings_near(Rect2(tree.at, Vector2.ZERO).grow(6.0)):
				if world.walls_of(id).any(func(w: Dictionary) -> bool: return w.door and w.door_at.distance_to(tree.at) < 4.0):
					by_doors += 1
	print("     trees by kind: %s" % by_kind)
	check(by_kind.get("street", 0) > 100 and by_kind.get("yard", 0) > 100, "streets and yards have trees too")
	check(by_doors == 0, "no tree stands in front of a door (%d)" % by_doors)
	check(world.trees_in(Vector2i(3, 4)) == world.trees_in(Vector2i(3, 4)), "the same place grows the same trees")
	# Water blocks the way, but not where a road crosses it.
	var wet := Vector2.INF
	for chunk in water_chunks:
		for piece in world.water_in(chunk):
			var middle := WorldMap._middle(piece)
			if Geometry2D.is_point_in_polygon(middle, piece):
				wet = middle
	check(wet != Vector2.INF and not world.is_open(wet, 0.5), "water is not open ground")
	var bridged := 0
	for chunk in water_chunks:
		for road: Dictionary in world.roads_in(chunk):
			for point: Vector2 in road.points:
				for area: Dictionary in world.areas_in(chunk):
					if area.kind == "water" and Geometry2D.is_point_in_polygon(point, area.polygon) and not world.in_water(point):
						bridged += 1
	print("     %d road points cross water" % bridged)

	# A hole in an area is cut out, even one wholly inside a chunk.
	var ring := WorldMap.new()
	var square := PackedVector2Array([Vector2(0, 0), Vector2(60, 0), Vector2(60, 60), Vector2(0, 60)])
	var hole := PackedVector2Array([Vector2(20, 20), Vector2(40, 20), Vector2(40, 40), Vector2(20, 40)])
	var holes: Array[PackedVector2Array] = [hole]
	ring._add_area("water", square, holes, WorldMap._rect_polygon(Rect2(-100, -100, 300, 300)))
	check(ring.in_water(Vector2(10, 10)) and not ring.in_water(Vector2(30, 30)), "an island in a lake is dry land")

	# In the game: trees stop bullets, water stops the player.
	var game := await new_game(7, world)
	var town: Town = game.town
	var tree: Dictionary = {}
	var player_at := Vector2(game.player.global_position.x, game.player.global_position.z)
	for chunk: Vector2i in world._chunk_areas:
		for found: Dictionary in world.trees_in(chunk):
			if tree.is_empty() or found.at.distance_to(player_at) < tree.at.distance_to(player_at):
				tree = found
	check(not tree.is_empty(), "there are trees to find")

	if not tree.is_empty():
		start = Time.get_ticks_msec()
		await town.build_around(tree.at)
		check(town.is_built(Vector3(tree.at.x, 0, tree.at.y)), "the woods build (%d ms with settling)" % (Time.get_ticks_msec() - start))
		await physics_frame
		var at := Vector3(tree.at.x, 1.0, tree.at.y)
		var query := PhysicsRayQueryParameters3D.create(at + Vector3(4, 0, 0), at, Player.HIT_MASK)
		var hit: Dictionary = game.player.get_world_3d().direct_space_state.intersect_ray(query)
		check(not hit.is_empty() and Vector2(hit.position.x, hit.position.z).distance_to(tree.at) < 0.6, "a tree trunk stops bullets")
	# Building the busiest woods and water chunks must stay quick.
	var busy: Array = world._chunk_areas.keys()
	busy.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return world.trees_in(p).size() + world.water_in(p).size() * 20 > world.trees_in(q).size() + world.water_in(q).size() * 20)
	var worst := 0
	var worst_meshes := 0
	var worst_plants := 0
	for chunk: Vector2i in busy.slice(0, 12):
		# The game grows tree meshes ahead, over several idle frames.
		var ahead := Time.get_ticks_usec()
		while world.prepare_tree_meshes(chunk, Time.get_ticks_usec() + Town.BUILD_BUDGET_USEC):
			worst_meshes = maxi(worst_meshes, Time.get_ticks_usec() - ahead)
			ahead = Time.get_ticks_usec()
		# Plants are grown ahead too, over several frames.
		ahead = Time.get_ticks_usec()
		while world.prepare_plants(chunk, Time.get_ticks_usec() + Town.BUILD_BUDGET_USEC):
			var slice := Time.get_ticks_usec() - ahead
			worst_plants = maxi(worst_plants, slice)
			ahead = Time.get_ticks_usec()
		var timer := Time.get_ticks_usec()
		var piece := MapChunk.new()
		piece.build(world, chunk, town._materials, town.nav_maps)
		worst = maxi(worst, Time.get_ticks_usec() - timer)
		piece.release_navigation()
		piece.free()
	print("     slowest busy chunk built in %.1f ms, its trees made ahead in %.1f ms" % [worst / 1000.0, worst_meshes / 1000.0])
	check(worst_meshes < 16000, "a chunk's trees never hold up a frame")
	check(worst_plants < 16000, "low plants grow a bit each frame (%.1f ms at most)" % (worst_plants / 1000.0))
	game.free()


func test_overture() -> void:
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var plain := WorldMap.new(40.7945, -80.1365)
	await plain.add_tile(Vector2i(4544, 6155), tile)
	plain.fixed = true
	# Without fence data, no fences are made up but those around backyards.
	var made_up := 0
	for chunk: Vector2i in plain._chunk_areas:
		made_up += plain.fences_of(chunk).filter(func(fence: Dictionary) -> bool: return not fence.has("made")).size()
	check(made_up == 0, "with no fence data there are no fences (%d)" % made_up)

	# With Overture: facts for a mapped building, a traced building, a business, a fence.
	var world := WorldMap.new(40.7945, -80.1365)
	var house := -1
	for id in plain.buildings_near(Rect2(-200, -200, 400, 400)):
		if WorldMap._area(plain.buildings[id]) / 4.0 > 60.0 and WorldMap._area(plain.buildings[id]) / 4.0 < 200.0:
			house = id
			break
	var shop := (house + 7) % plain.buildings.size()
	var lon_lat := func(p: Vector2) -> Array:
		var ll := plain.to_lat_lon(p)
		return [ll.y, ll.x]
	var house_middle := WorldMap._middle(plain.buildings[house])
	# An empty spot for a building only imagery shows.
	var box := plain.tile_rect_of(Vector2i(4544, 6155))
	var empty := box.get_center()
	var tries := 0
	while not (plain.is_open(empty, 12.0) and box.grow(-20.0).has_point(empty)) and tries < 2000:
		empty = box.get_center() + Vector2.from_angle(tries * 2.4) * tries * 1.5
		tries += 1
	var traced := []
	for corner: Vector2 in [Vector2(-8, -6), Vector2(8, -6), Vector2(8, 6), Vector2(-8, 6), Vector2(-8, -6)]:
		traced.append(lon_lat.call(empty + corner))
	var fence_at := house_middle + Vector2(0, 30)
	var overture := { "available": true, "buildings": [
		{ "c": lon_lat.call(house_middle), "h": 7.5, "f": 2, "cl": "house", "st": "residential", "o": true },
		{ "c": lon_lat.call(empty), "g": { "type": "Polygon", "coordinates": [traced] } },
		{ "c": lon_lat.call(house_middle + Vector2(0.3, 0.3)), "g": { "type": "Polygon", "coordinates": [[lon_lat.call(house_middle + Vector2(-3, -3)), lon_lat.call(house_middle + Vector2(3, -3)), lon_lat.call(house_middle + Vector2(3, 3)), lon_lat.call(house_middle + Vector2(-3, 3)), lon_lat.call(house_middle + Vector2(-3, -3))]] } },
	], "places": [
		{ "c": lon_lat.call(WorldMap._middle(plain.buildings[shop])), "cl": "casual_eatery", "st": "food_and_drink", "n": "Test Diner" },
	], "fences": [
		{ "cl": "fence", "g": { "type": "LineString", "coordinates": [lon_lat.call(fence_at), lon_lat.call(fence_at + Vector2(10, 0))] } },
	] }
	await world.add_tile(Vector2i(4544, 6155), tile, null, [], overture)
	world.fixed = true
	check(world.buildings.size() == plain.buildings.size() + 1, "a building only imagery shows is added, one already mapped is not (%d more)" % (world.buildings.size() - plain.buildings.size()))
	var facts := world.facts_of(house)
	check(facts.floors == 2 and is_equal_approx(facts.height, 7.5) and world.use_of(house) == "house", "a mapped building gets its floors, height and use")
	check(world.facts_of(shop).name == "Test Diner" and world.use_of(shop) == "commercial", "a business makes its building commercial")
	var data_fences := []
	for chunk in WorldMap.chunks_in(Rect2(fence_at, Vector2.ZERO).grow(1.0)):
		data_fences.append_array(world.fences_of(chunk).filter(func(f: Dictionary) -> bool: return f.points.size() == 2 and f.points[0].distance_to(fence_at) < 0.5))
	check(data_fences.size() == 1, "fences from the map are kept")
	check(not world.is_open(fence_at + Vector2(5, 0), 0.5), "a fence is not open ground")
	await game_with_fences_check(world)


func test_medical() -> void:
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var plain := WorldMap.new(40.7945, -80.1365)
	await plain.add_tile(Vector2i(4544, 6155), tile)
	var homes: Array = range(plain.buildings.size()).filter(func(id: int) -> bool:
		return plain.is_house(id) and Geometry2D.is_point_in_polygon(WorldMap._middle(plain.buildings[id]), plain.buildings[id])).slice(0, 4)
	var spot := func(id: int) -> Array:
		var at := plain.to_lat_lon(WorldMap._middle(plain.buildings[id]))
		return [at.y, at.x]
	# The first has both, the second a clinic, the third is a hospital only the map knows.
	var world := WorldMap.new(40.7945, -80.1365)
	await world.add_tile(Vector2i(4544, 6155), tile, null, [], { "available": true, "buildings": [{ "c": spot.call(homes[2]), "cl": "hospital", "st": "medical", "o": true }] }, {},
			{ "available": true, "places": [
		{ "c": spot.call(homes[0]), "kind": "hospital", "type": "general", "n": "Test Hospital" },
		{ "c": spot.call(homes[0]), "kind": "clinic", "type": "clinic", "n": "Ward Clinic" },
		{ "c": spot.call(homes[1]), "kind": "clinic", "type": "urgent care", "n": "Test Clinic" },
	] })
	world.fixed = true
	var first := world.facts_of(homes[0])
	check(first.medical == "hospital" and first.name == "Test Hospital", "a building on the list is a hospital, even with a clinic in it")
	check(world.facts_of(homes[1]).medical == "clinic" and world.facts_of(homes[2]).medical == "hospital", "clinics and hospitals the map knows count too")
	check(homes.slice(0, 3).all(func(id: int) -> bool: return world.use_of(id) == "medical" and world.kind_of(id) == HouseRules.KIND_OF_USE.medical), "they are laid out as medical buildings, not houses")
	check(world.is_house(homes[3]) and world.facts_of(homes[3]).medical.is_empty(), "the house beside them stays a house")


func test_building_details() -> void:
	print("What is picked for a building counts instead of the map")
	var script := FileAccess.get_file_as_string("res://../backend/buildings.js")
	for field: String in BuildingDetails.FIELDS:
		var line := script.get_slice("\n  %s: { " % field, 1).get_slice("\n", 0)
		if BuildingDetails.FIELDS[field].has("values"):
			var values := Array(line.get_slice("values: [", 1).get_slice("]", 0).replace("'", "").split(", "))
			check(values == BuildingDetails.FIELDS[field].values.keys(), "the backend knows the same values of %s" % field)
		else:
			check(line.begins_with("%s: true" % BuildingDetails.FIELDS[field].keys()[0]), "the backend knows what %s is" % field)
		check(line.get_slice("shapes: ", 1).begins_with(str(BuildingDetails.FIELDS[field].shapes)), "and whether walls depend on it")
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var plain := await fixture_world()
	var homes: Array = range(plain.buildings.size()).filter(func(id: int) -> bool: return plain.is_house(id)).slice(0, 5)
	var bent := range(plain.buildings.size()).filter(func(id: int) -> bool: return not Geometry2D.is_point_in_polygon(WorldMap._middle(plain.buildings[id]), plain.buildings[id]))
	check(not bent.is_empty() and range(plain.buildings.size()).all(func(id: int) -> bool:
		return Geometry2D.is_point_in_polygon(plain._lon_lat(plain.place_of(id)), plain.buildings[id])), "a building is named by a point inside it, even if its middle is not (%d)" % bent.size())
	var shapes := { "available": true, "buildings": [{ "c": plain.place_of(homes[0]), "type": "church" }, { "c": plain.place_of(homes[4]), "type": "castle" }] }
	var details := { "available": true, "buildings": [{ "c": plain.place_of(homes[0]), "type": "church", "material": "blocks" },
			{ "c": plain.place_of(homes[1]), "material": "stucco" }, { "c": plain.place_of(homes[2]), "type": "school" }] }
	var overture := { "available": true, "buildings": [{ "c": plain.place_of(homes[0]), "cl": "detached", "st": "residential", "o": true }],
			"facades": [{ "c": plain.place_of(homes[1]), "mt": "brick" }, { "c": plain.place_of(homes[3]), "mt": "timber_framing" }] }
	var world := WorldMap.new(40.7945, -80.1365)
	await world.add_tile(Vector2i(4544, 6155), tile, null, [], overture, {}, {}, { "building_shapes": shapes, "building_details": details })
	world.fixed = true
	check(world.kind_of(homes[0]) == "church" and world.plan_of(homes[0]) != null and BuildingDetails.type_of(world, homes[0]) == "church", "a house made a church is laid out as one")
	check(world.facts_of(homes[0]).map_says == "detached", "what the map calls it is still known")
	check(BuildingDetails.material_of(world, homes[0]) == "blocks", "it has the walls picked for it")
	check(world.facts_of(homes[1]).facade == "brick" and BuildingDetails.material_of(world, homes[1]) == "stucco", "also where the map says otherwise")
	check(BuildingDetails.material_of(world, homes[3]) == "siding", "the map's material counts where nothing was picked")
	check(world.is_house(homes[2]) and world.awaits_rebuild(homes[2]) and not world.awaits_rebuild(homes[0]), "a type saved during a game waits for the next one")
	check(world.is_house(homes[4]) and not world.awaits_rebuild(homes[4]), "a type this build does not know is left alone")
	var with_garages: Array = plain.garages.keys().filter(func(id: int) -> bool: return plain.garages[id].attached).slice(0, 2)
	var rows := [{ "c": plain.place_of(with_garages[0]), "garage": "none", "floors": "three", "color": "red" }]
	var changed := WorldMap.new(40.7945, -80.1365)
	await changed.add_tile(Vector2i(4544, 6155), tile, null, [], {}, {}, {}, { "building_shapes": { "available": true, "buildings": rows }, "building_details": { "available": true, "buildings": rows } })
	changed.fixed = true
	check(not changed.garages.has(with_garages[0]) and changed.garages.has(with_garages[1]), "only the house told to have no garage lost it")
	check(changed.floors_of(with_garages[0]) == 3, "it has the floors picked for it")
	check(WallFinishes.outside_of(changed, with_garages[0]).color == BuildingDetails.PAINTS.red.color and WallFinishes.outside_of(changed, with_garages[0]).kind == WallFinishes.outside_of(plain, with_garages[0]).kind, "and the color, on the walls it had")
	# A house drawn by hand where the map has none, another on top of one it has, and one
	# traced from imagery where the first is.
	var ring := func(id: int, aside: Vector2) -> Array:
		return Array(plain.buildings[id]).map(func(point: Vector2) -> Array: return plain._lon_lat_of(point + aside))
	var aside := Vector2.ZERO
	while not plain._overlapping(PackedVector2Array(Array(plain.buildings[homes[0]]).map(func(point: Vector2) -> Vector2: return point + aside))).is_empty():
		aside.y += 5.0
	var spot: Array = plain._lon_lat_of(plain._lon_lat(plain.place_of(homes[0])) + aside)
	var drawn := { "available": true, "buildings": [{ "c": spot, "type": "house", "floors": "two", "outline": ring.call(homes[0], aside) },
			{ "c": plain.place_of(homes[1]), "floors": "three", "outline": ring.call(homes[1], Vector2(1, 1)) }] }
	var traced := { "available": true, "buildings": [{ "c": spot, "o": false, "g": { "type": "Polygon", "coordinates": [ring.call(homes[0], aside + Vector2(1, 1))] } }] }
	var filled := WorldMap.new(40.7945, -80.1365)
	await filled.add_tile(Vector2i(4544, 6155), tile, null, [], traced, {}, {}, { "building_shapes": drawn })
	filled.fixed = true
	check(filled.buildings.size() == plain.buildings.size() + 1, "a building the map lacks is added once, and none where it has one")
	var added := filled.buildings_near(Rect2(filled._lon_lat(spot), Vector2.ZERO))
	check(added.size() == 1 and filled.is_house(added[0]) and filled.floors_of(added[0]) == 2 and filled.front_door(added[0]).is_finite(), "it is a house like any other, with what was picked for it")
	check(filled.floors_of(homes[1]) == 3, "what was picked for one the map has by now still counts")
	# A building of the map that is really two, a hall and a church with stained glass in front.
	var whole := WorldMap.new(40.7945, -80.1365)
	whole.fixed = true
	whole._add_building(PackedVector2Array([Vector2(0, 0), Vector2(60, 0), Vector2(60, 30), Vector2(0, 30)]))
	var names := { 0: "the map's" }
	var corners := func(from: float, to: float) -> Array: return [Vector2(from, 0), Vector2(to, 0), Vector2(to, 30), Vector2(from, 30)].map(whole._lon_lat_of)
	var middle: Array = whole._lon_lat_of(Vector2(30, 15))
	var halves := { "buildings": [
			{ "c": whole._lon_lat_of(Vector2(15, 15)), "type": "school", "floors": "two", "windows": "plain", "outline": corners.call(0.0, 30.0), "part_of": middle },
			{ "c": whole._lon_lat_of(Vector2(45, 15)), "type": "church", "windows": "front", "door": whole._lon_lat_of(Vector2(45, 30)), "outline": corners.call(30.0, 60.0), "part_of": middle }] }
	whole._file_details(halves, whole._chunk_shapes)
	whole._add_missing_buildings(halves, names, [], Rect2(-100, -100, 300, 300))
	check(whole.buildings_near(Rect2(0, 0, 60, 30)).size() == 2 and names.size() == 2 and not names.has(0), "its parts take the place of the whole")
	check(whole.kind_of(1) == "school" and whole.floors_of(1) == 2 and whole.kind_of(2) == "church" and whole.floors_of(2) == 1, "each is what it was made")
	check(whole.windows_on(1, 0).all(func(window: Dictionary) -> bool: return window.kind != "pointed" and window.a.x < 29.0), "one has plain windows, and none where the other stands")
	var pointed := whole.windows_on(2, 0).filter(func(window: Dictionary) -> bool: return window.kind == "pointed")
	check(pointed.size() == 2 and pointed.all(func(window: Dictionary) -> bool: return absf(window.a.y - 30.0) < 0.1) and whole.windows_on(2, 0).size() > 4, "the other has stained glass in front and plain windows elsewhere")
	for type: String in BuildingDetails.TYPES:
		var one := WorldMap.new(40.7945, -80.1365)
		one._add_building(PackedVector2Array([Vector2(0, 0), Vector2(30, 0), Vector2(30, 24), Vector2(0, 24)]))
		one._file_details({ "buildings": [{ "c": one.place_of(0), "type": type }] }, one._chunk_shapes)
		one.fixed = true
		check(BuildingDetails.type_of(one, 0) == type, "%s is what it was made" % type)
		var kind := one.kind_of(0)
		check((BuildingDetails.TYPE_OF_KIND.get(kind) == type) or kind == HouseRules.KIND_OF_USE.medical and type in ["hospital", "clinic"] or kind.is_empty() and type in ["garage", "shed"], "and laid out as that (%s)" % kind)


func test_walkways() -> void:
	print("A door and walkways can be put where the real ones are")
	# A lot of 24 x 20 with a street 30 m south of it, and a sidewalk on the way there.
	var make := func(shape: Dictionary) -> WorldMap:
		var world := WorldMap.new(40.7945, -80.1365)
		world._add_building(PackedVector2Array([Vector2(0, 0), Vector2(24, 0), Vector2(24, 20), Vector2(0, 20)]))
		for field: String in ["door"]:
			if shape.has(field):
				shape[field] = world._lon_lat_of(shape[field])
		if shape.has("paths"):
			shape.paths = shape.paths.map(func(line: Array) -> Array: return line.map(world._lon_lat_of))
		world._file_details({ "buildings": [shape.merged({ "c": world.place_of(0) })] }, world._chunk_shapes)
		world.fixed = true
		return world
	var street := PackedVector2Array([Vector2(-60, 50), Vector2(80, 50)])
	var streets: Array[Dictionary] = [{ "points": street, "bounds": WorldMap._bounds_of(street).grow(10.0), "half": 5.0, "level": "" }]
	var walks: Array[PackedVector2Array] = [PackedVector2Array([Vector2(-60, 42), Vector2(80, 42)])]
	var none: Array[PackedVector2Array] = []
	var lay := func(world: WorldMap, beside: Array[PackedVector2Array]) -> Array[Dictionary]:
		var maker := WalkwayMaker.new()
		var spots: Array[Vector2] = [Vector2(12, 10)]
		await maker.make(world, spots, streets, beside)
		return maker.walkways
	var south: WorldMap = make.call({ "door": Vector2(6, 20.4), "walkway": "wide" })
	check(south.front_door(0).distance_to(Vector2(6, 20)) < 0.05, "the front door is where it was put")
	var made: Array[Dictionary] = await lay.call(south, walks)
	check(made.size() == 1 and made[0].points.size() == 2 and made[0].points[1].distance_to(Vector2(6, 42)) < 0.05, "the walkway goes straight to the sidewalk")
	check(is_equal_approx(made[0].width, 3.6 * WorldMap.SCALE), "and is as wide as was picked")
	made = await lay.call(south, none)
	check(made.size() == 1 and made[0].points[1].distance_to(Vector2(6, 46)) < 0.05, "without one, to just under the street")
	var east: WorldMap = make.call({ "door": Vector2(24, 10), "walkway": "narrow" })
	made = await lay.call(east, walks)
	check(made.size() == 1 and made[0].points.size() == 3 and absf(made[0].points[2].y - 42.0) < 0.05, "from a side door it turns towards the sidewalk")
	var pieces: Array = made[0].pieces
	check(pieces.size() == 2 and Geometry2D.intersect_polygons(pieces[0].outline, pieces[1].outline).all(func(bit: PackedVector2Array) -> bool: return WorldMap._area(bit) < 0.05), "and its pieces do not overlap")
	var north: WorldMap = make.call({ "door": Vector2(12, 0), "walkway": "wide" })
	check((await lay.call(north, walks)).is_empty(), "none goes through the building")
	check((await lay.call(make.call({ "door": Vector2(6, 20), "walkway": "none" }), walks)).is_empty(), "none is laid where none is wanted")
	made = await lay.call(make.call({ "paths": [[Vector2(-3, 0), Vector2(-3, 20)]] }), walks)
	check(made.size() == 1 and made[0].points[-1].distance_to(Vector2(-3, 42)) < 0.05, "a path drawn by hand goes on to the sidewalk")
	south._add_walkway((await lay.call(south, walks))[0])
	check(not south._room_for_tree(Vector2(6, 32), 0.5), "nothing grows on a walkway")
	south.save_details(0, south.shape_of(0).duplicate())
	check(not south.awaits_rebuild(0), "what is built needs no rebuild")
	south.save_details(0, south.shape_of(0).merged({ "walkway": "narrow" }, true))
	check(south.awaits_rebuild(0), "another walkway does")


func test_porches() -> void:
	print("Steps, columns, a steeple and stained glass fit any building")
	var make := func(size: Vector2, picked: Dictionary) -> WorldMap:
		var world := WorldMap.new(40.7945, -80.1365)
		world._add_building(WorldMap._rect_polygon(Rect2(Vector2.ZERO, size)))
		picked = picked.merged({ "wear": "kept", "c": world.place_of(0), "door": world._lon_lat_of(Vector2(size.x / 2.0, size.y)) })
		world._file_details({ "buildings": [picked] }, world._chunk_shapes)
		var porch := Porch.of(world, 0)
		if porch:
			world._add_porch(0, porch)
		world.fixed = true
		return world
	var world: WorldMap = make.call(Vector2(24, 20), { "type": "church", "steps": "brick", "columns": "four", "steeple": "green", "windows": "stained" })
	var porch := world.porch_of(0)
	var top := porch.height
	check(is_equal_approx(world.porch_height(Vector2(12, 21)), top) and top > 0.4, "one stands on top of the porch")
	check(world.porch_height(Vector2(12, 20)) == top and world.porch_height(Vector2(12, 18)) == 0.0, "also in the doorway, but not farther in")
	var last := top
	var even := true
	for i in 60:
		var here := world.porch_height(Vector2(12, 20.0 + i * 0.1))
		even = even and here <= last and last - here < 0.05
		last = here
	check(even and last == 0.0, "and the steps lead down to the ground")
	check(world.porch_height(Vector2(1, 23)) == 0.0, "beside it is the ground")
	var door: Dictionary = world.walls_of(0).filter(func(wall: Dictionary) -> bool: return wall.get("front", false))[0]
	check(is_equal_approx(door.door_top, MapChunk.DOOR_TOP + top), "the doorway is as much higher")
	check(porch.columns.size() == 4 and Array(porch.columns).all(func(at: Vector2) -> bool: return absf(at.x - 12.0) > porch.step_half + Porch.COLUMN), "no column stands before the steps")
	check(not world._room_for_tree(Vector2(12, 22), 0.2), "nothing grows on it")
	var windows := world.windows_on(0, 0)
	check(windows.size() >= 6 and windows.all(func(window: Dictionary) -> bool: return window.kind == "pointed"), "every window has stained glass (%d)" % windows.size())
	check(make.call(Vector2(24, 20), { "type": "church", "by_hand": true }).windows_on(0, 0).is_empty(), "without it a church set by hand has none")
	check(not make.call(Vector2(24, 20), { "type": "shop", "windows": "plain" }).windows_on(0, 0).is_empty(), "a shop can have plain ones")
	check(make.call(Vector2(24, 20), { "type": "house", "windows": "none" }).windows_on(0, 0).is_empty(), "and a house none")
	var high: float = BuildingDetails.CEILINGS.high.height
	var hall: WorldMap = make.call(Vector2(24, 34), { "type": "church", "floors": "one", "columns": "four", "windows": "stained", "ceiling": "high" })
	var plan := hall.plan_of(0)
	check(hall.walls_on(0, 0).all(func(wall: Dictionary) -> bool: return MapChunk.wall_pieces(wall).all(func(piece: Dictionary) -> bool: return piece.top == high)),
			"all walls of a church with a high ceiling go up to it")
	check(is_equal_approx(RoofMaker.new(hall, 0).walls_top(), high) and hall.porch_of(0).columns_high > Porch.COLUMNS_HIGH, "the roof lies on them, and its columns are higher")
	var kinds := hall.windows_on(0, 0).map(func(window: Dictionary) -> String:
		return "%s %s" % [plan.room_at((window.a + window.b) / 2.0 - window.out * 0.5, 0).get("type", ""), window.kind])
	check(kinds.has("assembly tall") and not kinds.has("assembly pointed") and kinds.all(func(kind: String) -> bool: return kind.begins_with("assembly") or not kind.ends_with("tall")),
			"the hall gets tall windows, and the rooms behind it usual ones (%s)" % [kinds])
	check(is_equal_approx(make.call(Vector2(24, 34), { "type": "church", "floors": "two", "ceiling": "high" }).wall_height(0), MapChunk.WALL_HEIGHT), "with a floor above there is no high ceiling")
	var odd := []
	for type: String in BuildingDetails.TYPES:
		for size: Vector2 in [Vector2(9, 7), Vector2(24, 20), Vector2(40, 60)]:
			for columns: String in BuildingDetails.COLUMNS:
				var other: WorldMap = make.call(size, { "type": type, "steps": "concrete", "columns": columns, "steeple": "gray" })
				var made := other.porch_of(0)
				var walls := MeshBuilder.new()
				var roofs := MeshBuilder.new()
				var roof := RoofMaker.new(other, 0)
				var finish := WallFinishes.outside_of(other, 0)
				if made == null or made.columns.size() != BuildingDetails.COLUMNS[columns].count or made.half > size.x / 2.0 + 0.2:
					odd.append([type, size, columns])
					continue
				made.draw(walls, roofs, roof, finish)
				var steps := walls.vertices.size()
				Steeple.draw(other, 0, walls, roof, finish)
				var highest := 0.0
				for corner in walls.vertices:
					highest = maxf(highest, corner.y if corner.is_finite() else INF)
				if walls.vertices.size() == steps or highest < roof.walls_top() + 8.0 or highest > 40.0 or walls.vertices.size() > 12000:
					odd.append([type, size, columns, highest, walls.vertices.size()])
	check(odd.is_empty(), "all of it fits every type and size (%s)" % [odd.slice(0, 4)])


func test_shop_fronts() -> void:
	print("Any building can look like one on a main street")
	# Its front, 24 wide, is 6 away from the middle of a street that is 10 wide.
	var make := func(picked: Dictionary) -> WorldMap:
		var world := WorldMap.new(40.7945, -80.1365)
		world._add_building(WorldMap._rect_polygon(Rect2(0, 0, 24, 20)))
		world._file_details({ "buildings": [picked.merged({ "wear": "kept", "c": world.place_of(0), "door": world._lon_lat_of(Vector2(12, 20)) })] }, world._chunk_shapes)
		world.fixed = true
		return world
	var world: WorldMap = make.call({ "type": "shop", "floors": "two", "shopfront": "black", "awning": "blue", "cornice": "stone", "windows": "arched", "window_sides": "front" })
	var low := world.windows_on(0, 0)
	check(low.size() >= 4 and low.all(func(window: Dictionary) -> bool: return window.kind.begins_with("display") and window.out.y > 0.99), "shop windows fill the front, and nothing the other walls (%d)" % low.size())
	var high := world.windows_on(0, 1)
	check(high.size() >= 4 and high.all(func(window: Dictionary) -> bool: return window.kind == "arched" and window.out.y > 0.99), "above them are arched ones (%d)" % high.size())
	var odd := []
	for type: String in ["shop", "offices", "church", "house"]:
		for shopfront: String in BuildingDetails.SHOPFRONTS:
			for awning: String in BuildingDetails.AWNINGS:
				for cornice: String in BuildingDetails.CORNICES:
					var other: WorldMap = make.call({ "type": type, "shopfront": shopfront, "awning": awning, "cornice": cornice, "by_hand": true })
					var walls := MeshBuilder.new()
					Frontage.draw(other, 0, walls, RoofMaker.new(other, 0), WallFinishes.outside_of(other, 0))
					var nothing := shopfront == "none" and awning == "none" and (cornice == "none" or RoofMaker.is_pitched(other, 0))
					if nothing != walls.vertices.is_empty() or walls.vertices.size() > 12000 or Array(walls.vertices).any(func(at: Vector3) -> bool: return not at.is_finite() or at.y < 0.0 or at.z > 22.5):
						odd.append([type, shopfront, awning, cornice, walls.vertices.size()])
	check(odd.is_empty(), "every shop front, awning and cornice fits (%s)" % [odd.slice(0, 4)])

	var street := PackedVector2Array([Vector2(-60, 29), Vector2(80, 29)])
	var streets: Array[Dictionary] = [{ "points": street, "bounds": WorldMap._bounds_of(street).grow(10.0), "half": 5.0, "level": "" }]
	var spots: Array[Vector2] = [Vector2(12, 10)]
	var none: Array[PackedVector2Array] = []
	var maker := WalkwayMaker.new()
	await maker.make(world, spots, streets, none)
	check(maker.pavements.size() == 1 and maker.pavements[0].pieces[0].bounds.position.y < 20.05 and absf(maker.pavements[0].pieces[0].bounds.end.y - 24.0 - WalkwayMaker.UNDER_ROAD) < 0.05, "the ground is paved from its front to just under the street")
	maker = WalkwayMaker.new()
	await maker.make(make.call({ "type": "house", "by_hand": true }), spots, streets, none)
	check(maker.pavements.is_empty(), "but not before a house")


func test_decorations() -> void:
	print("Buildings nobody set by hand get decorations that suit them")
	var world := await fixture_world()
	var again := await fixture_world()
	again.begin_run(5)
	var seen := {}
	var same := true
	for id in world.buildings.size():
		var look := world.look_of(id)
		same = same and look == again.look_of(id)
		for field: String in look:
			check(BuildingDetails.FIELDS.has(field), "%s can be picked" % field) if not BuildingDetails.FIELDS.has(field) else null
			if not look[field] is String or look[field] != "none":
				seen.get_or_add(world.kind_of(id), {})[field] = seen.get(world.kind_of(id), {}).get(field, 0) + 1
	check(same, "they are the same in every run")
	check(seen.get("shop", {}).get("shopfront", 0) > 3 and seen.shop.get("awning", 0) > 0 and seen.shop.get("cornice", 0) > 0, "shops have shop fronts, awnings and cornices (%s)" % [seen.get("shop")])
	check(["chimney", "gutters", "shutters", "window_units"].all(func(field: String) -> bool: return seen.get("house", {}).get(field, 0) > 20) and not seen.house.has("shopfront"),
			"houses have chimneys, gutters, shutters and air conditioners (%s)" % [seen.get("house")])
	var shop := range(world.buildings.size()).filter(func(id: int) -> bool: return world.kind_of(id) == "shop" and world.look_of(id).get("shopfront", "none") != "none")[0] as int
	var picked := WorldMap.new(world.lat, world.lon)
	picked._add_building(world.buildings[shop])
	picked._file_details({ "buildings": [{ "c": picked.place_of(0), "type": "shop", "by_hand": true }] }, picked._chunk_shapes)
	check(picked.look_of(0).get("shopfront", "none") == "none", "one set by hand only has what was picked")
	picked = WorldMap.new(world.lat, world.lon)
	picked._add_building(world.buildings[shop])
	picked._file_details({ "buildings": [{ "c": picked.place_of(0), "type": "church" }] }, picked._chunk_shapes)
	check(picked.look_of(0).get("windows", "none") != "none" and not picked.windows_on(0, 0).is_empty(), "churches have windows")


func test_wall_trim() -> void:
	print("Plain buildings can have loading doors, stone round the windows and air conditioners")
	var make := func(picked: Dictionary) -> WorldMap:
		var world := WorldMap.new(40.7945, -80.1365)
		world._add_building(WorldMap._rect_polygon(Rect2(0, 0, 40, 24)))
		world._file_details({ "buildings": [picked.merged({ "c": world.place_of(0), "door": world._lon_lat_of(Vector2(20, 24)), "by_hand": true })] }, world._chunk_shapes)
		world.fixed = true
		return world
	var drawn := func(world: WorldMap) -> MeshBuilder:
		var walls := MeshBuilder.new()
		WallTrim.draw(world, 0, walls, RoofMaker.new(world, 0))
		return walls
	var spot := func(at: Vector2) -> Array: return WorldMap.new(40.7945, -80.1365)._lon_lat_of(at)
	check((drawn.call(make.call({ "type": "office", "floors": "one", "windows": "office" })) as MeshBuilder).vertices.is_empty(), "without any there is nothing")
	var odd := []
	for type: String in ["office", "warehouse", "house"]:
		for floors: String in ["one", "two"]:
			for trim: String in BuildingDetails.TRIMS:
				for units: String in BuildingDetails.ROOF_UNITS:
					var world: WorldMap = make.call({ "type": type, "floors": floors, "windows": "office", "trim": trim, "roof_units": units })
					var walls: MeshBuilder = drawn.call(world)
					var nothing := (trim == "none" or trim == "edge" and RoofMaker.is_pitched(world, 0)) and (units == "none" or RoofMaker.is_pitched(world, 0))
					var box := Rect2(0, 0, 40, 24).grow(0.4)
					if nothing != walls.vertices.is_empty() or Array(walls.vertices).any(func(at: Vector3) -> bool: return not at.is_finite() or not box.has_point(Vector2(at.x, at.z))):
						odd.append([type, floors, trim, units, walls.vertices.size()])
	check(odd.is_empty(), "every trim and roof fits (%s)" % [odd.slice(0, 4)])

	var plain: WorldMap = make.call({ "type": "warehouse", "windows": "office" })
	var doors: WorldMap = make.call({ "type": "warehouse", "windows": "office", "loading_doors": [spot.call(Vector2(6, 24)), spot.call(Vector2(34, 24.6))], "service_doors": [spot.call(Vector2(0, 12))] })
	var places := WallTrim.doors_of(doors, 0, doors.look_of(0))
	check(places.size() == 3 and places[1].at.distance_to(Vector2(34, 24)) < 0.1 and places[1].out.y > 0.99 and places[2].out.x < -0.99, "loading doors and steel doors are on the walls they were put at")
	var windows := doors.windows_on(0, 0)
	check(windows.size() < plain.windows_on(0, 0).size() and windows.all(func(window: Dictionary) -> bool:
		return places.all(func(door: Dictionary) -> bool: return ((window.a + window.b) / 2.0).distance_to(door.at) > door.half)), "and no window is behind one")
	check(not (drawn.call(doors) as MeshBuilder).vertices.is_empty(), "they are drawn")


func test_house_trim() -> void:
	print("Houses and flats can have chimneys, gutters, shutters, fire escapes and air conditioners")
	var make := func(picked: Dictionary) -> WorldMap:
		var world := WorldMap.new(40.7945, -80.1365)
		world._add_building(WorldMap._rect_polygon(Rect2(0, 0, 30, 20)))
		world._file_details({ "buildings": [picked.merged({ "c": world.place_of(0), "door": world._lon_lat_of(Vector2(15, 20)), "by_hand": true })] }, world._chunk_shapes)
		world.fixed = true
		return world
	var drawn := func(world: WorldMap) -> PackedVector3Array:
		var walls := MeshBuilder.new()
		var roof := RoofMaker.new(world, 0)
		roof.draw(MeshBuilder.new(), MeshBuilder.new())
		HouseTrim.draw(world, 0, walls, roof)
		return walls.vertices
	var odd := []
	for wear: String in BuildingDetails.WEARS:
		for type: String in ["house", "apartments"]:
			var plain := { "type": type, "floors": "two", "wear": wear }
			if not drawn.call(make.call(plain)).is_empty():
				odd.append([wear, type, "nothing picked"])
			for one: Dictionary in [{ "chimney": "brick" }, { "chimney": "stone" }, { "gutters": "white" }, { "shutters": "black" }, { "fire_escape": "iron" }, { "window_units": "some" }]:
				var vertices: PackedVector3Array = drawn.call(make.call(plain.merged(one)))
				var pitched: bool = RoofMaker.is_pitched(make.call(plain), 0)
				var box := Rect2(0, 0, 30, 20).grow(1.6)
				if vertices.is_empty() and (pitched or not one.has("chimney")) and one.get("window_units", "") != "some" \
						or Array(vertices).any(func(at: Vector3) -> bool: return not at.is_finite() or not box.has_point(Vector2(at.x, at.z))):
					odd.append([wear, type, one, vertices.size()])
	check(odd.is_empty(), "each is drawn close to the building, however worn it is (%s)" % [odd.slice(0, 4)])
	var flats: WorldMap = make.call({ "type": "apartments", "floors": "three", "fire_escape": "iron" })
	var escape := HouseTrim.escape_of(flats, 0, flats.look_of(0))
	check(not escape.is_empty() and escape.out.y < -0.99, "a fire escape goes on the wall behind")
	check(Array(drawn.call(flats)).all(func(at: Vector3) -> bool: return at.y > 2.2), "and ends over people's heads")


func test_decay() -> void:
	print("Buildings are worn, and some have holes in their walls")
	var world := await fixture_world()
	var again := await fixture_world()
	again.begin_run(5)
	var levels := [0, 0, 0, 0]
	var same := true
	var holes := 0
	var in_kept := 0
	var in_the_way := 0
	for id in world.buildings.size():
		var wear := Decay.wear_of(world, id)
		levels[wear] += 1
		same = same and wear == Decay.wear_of(again, id)
		if id % 3 > 0:
			continue
		for level in mini(world.floors_seen(id), Decay.FLOORS):
			var windows := world.windows_on(id, level)
			for hole: Dictionary in windows.filter(func(window: Dictionary) -> bool: return window.look == "hole"):
				holes += 1
				in_kept += int(wear < 2)
				for other: Dictionary in windows:
					if other != hole and Windows.is_in_line(other, hole) and Geometry2D.get_closest_points_between_segments(hole.a, hole.b, other.a, other.b)[0].distance_to(Geometry2D.get_closest_points_between_segments(hole.a, hole.b, other.a, other.b)[1]) < 0.05:
						in_the_way += 1
				if level == 0 and world.front_door(id).distance_to((hole.a + hole.b) / 2.0) < (hole.a as Vector2).distance_to(hole.b) / 2.0 + 0.4:
					in_the_way += 1
	var ruins := range(again.buildings.size()).filter(func(id: int) -> bool: return not again.is_house(id) and Decay.wear_of(again, id) == 3 and WorldMap._area(again.buildings[id]) > 600.0 and again.has_door(id))
	var tower: int = ruins[0]
	again.facts_of(tower).floors = 9
	again.facts_of(tower)["class"] = "apartments"
	for made: Dictionary in [again._plans, again._drafts, again._windows]:
		made.erase(tower)
	var on_floor := range(again.floors_seen(tower)).map(func(level: int) -> int: return again.windows_on(tower, level).filter(func(window: Dictionary) -> bool: return window.look == "hole").size())
	check(on_floor.size() == 9 and on_floor.slice(0, Decay.FLOORS).max() > 0 and on_floor.slice(Decay.FLOORS).max() == 0, "a tower has holes only on its lowest floors (%s)" % [on_floor])
	check(same, "they are as worn in every run")
	check(levels.min() > world.buildings.size() * 0.05 and levels[1] == levels.max(), "from looked after to in ruins, and most only a little (%s)" % [levels])
	check(holes > 20 and in_kept == 0, "only damaged ones have holes in their walls (%d holes)" % holes)
	check(in_the_way == 0, "which keep clear of windows and doors (%d do not)" % in_the_way)
	for level in BuildingDetails.WEARS.size():
		var picked := WorldMap.new(world.lat, world.lon)
		picked._add_building(WorldMap._rect_polygon(Rect2(0, 0, 20, 14)))
		picked._file_details({ "buildings": [{ "c": picked.place_of(0), "wear": BuildingDetails.WEARS.keys()[level] }] }, picked._chunk_shapes)
		check(Decay.wear_of(picked, 0) == level, "wear %d can be picked for a building" % level)


func test_grounds() -> void:
	print("Parking, shelters, fences and things can be put around a building")
	var plain := await fixture_world()
	var near := range(plain.buildings.size()).filter(func(id: int) -> bool: return plain.is_house(id) and plain.bounds[id].get_center().length() < 90.0 and plain.building_at(plain._lon_lat(plain.place_of(id))) == id)
	var gone: int = near[0]
	# An open spot, for a lot of 30 by 14. There is none close by.
	var at := Vector2.INF
	for x in range(-400, 400, 10):
		for y in range(-400, 400, 10):
			var box := Rect2(x, y, 30, 14)
			if at == Vector2.INF and plain.buildings_near(box.grow(1.0)).is_empty() and not range(0, 31, 5).any(func(n: int) -> bool: return range(0, 15, 7).any(func(m: int) -> bool: return plain._near_road(Vector2(x + n, y + m), 0.5))):
				at = Vector2(x, y)
	check(at.is_finite(), "there is room to try it")
	var ring := func(box: Rect2) -> Array: return Array(WorldMap._rect_polygon(box)).map(plain._lon_lat_of)
	var line := func(a: Vector2, b: Vector2) -> Array: return [plain._lon_lat_of(at + a), plain._lon_lat_of(at + b)]
	var rows := [{ "c": plain.place_of(gone), "gone": true }, { "c": plain.place_of(near[1]), "lots": [ring.call(Rect2(at, Vector2(30, 14)))], "bays": [line.call(Vector2(0, 0), Vector2(24, 0))],
			"fences": { "screen": [line.call(Vector2(0, 14), Vector2(30, 14))] }, "canopies": [ring.call(Rect2(at + Vector2(22, 9), Vector2(7, 4)))],
			"objects": { "Dumpster": [plain._lon_lat_of(at + Vector2(4, 12)) + [90]] } }]
	check(rows.all(func(row: Dictionary) -> bool: return BuildingDetails.read(row).size() >= 1), "the game takes them")
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var world := WorldMap.new(40.7945, -80.1365)
	await world.add_tile(Vector2i(4544, 6155), tile, null, [], {}, {}, {}, { "building_shapes": { "available": true, "buildings": rows } })
	check(world.building_at(plain._lon_lat(plain.place_of(gone))) < 0, "a building that is not there any more is left out")
	var lots := {}
	var lines := {}
	var posts := 0
	var dumpster := {}
	for chunk in world.chunks_in(Rect2(at, Vector2(30, 14))):
		for lot in world.lots_in(chunk):
			lots[lot.bounds] = true
		for one in world.lot_lines_in(chunk):
			lines[one] = true
		for object: Dictionary in world._chunk_objects.get(chunk, []):
			posts += int(object.kind == "ShelterPost")
			if object.kind == "Dumpster" and object.at.distance_to(at + Vector2(4, 12)) < 0.1:
				dumpster = object
	check(lots.size() == 1 and lines.size() == floori(24.0 / Grounds.SPACE.x) + 1, "the lot has its parking spaces (%d lines)" % lines.size())
	check(lines.keys().all(func(one: PackedVector2Array) -> bool: return one[1].y > one[0].y + 5.0), "on the right of their line")
	check(posts >= 4 and not dumpster.is_empty(), "a shelter stands on posts, and a dumpster is where it was put")
	check(world._near_fence(at + Vector2(15, 14), 0.2), "the fence stands too")

	# What is made up for other buildings, all over the fixture.
	var kinds := {}
	var blocked := 0
	for chunk: Vector2i in plain._chunk_furniture_places:
		for place: Dictionary in plain._chunk_furniture_places[chunk]:
			if place.has("beside"):
				kinds[place.kind] = kinds.get(place.kind, 0) + 1
				blocked += int(plain.building_at(place.at) >= 0 or plain._near_road(place.at, 0.0))
	check(kinds.get("Dumpster", 0) > 5 and kinds.get("Pallets", 0) > 0 and blocked == 0, "shops and others get what suits them (%s, %d in the way)" % [kinds, blocked])
	kinds.clear()
	for n in 6:
		var school := WorldMap.new(40.7945, -80.1365 + n * 0.01)
		school._add_building(WorldMap._rect_polygon(Rect2(0, 0, 40, 24)))
		school._file_details({ "buildings": [{ "c": school.place_of(0), "type": "school", "door": school._lon_lat_of(Vector2(20, 24)) }] }, school._chunk_shapes)
		var made := Grounds.new()
		made.make_up(school, 0)
		for place in made.places:
			kinds[place.kind] = kinds.get(place.kind, 0) + 1
	check(kinds.get("FlagPole", 0) > 2 and kinds.get("PlaySet", 0) > 1 and kinds.get("Swings", 0) > 1, "schools get a flag and a playground (%s)" % kinds)


func test_church_parts() -> void:
	print("A church with steps, columns and stained glass in the game")
	var plain := await fixture_world()
	var near := func(id: int) -> float: return plain.bounds[id].get_center().length()
	var homes := range(plain.buildings.size()).filter(func(id: int) -> bool: return plain.is_house(id) and plain.front_door(id).is_finite() and near.call(id) < 60.0)
	homes.sort_custom(func(one: int, two: int) -> bool: return near.call(one) < near.call(two))
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var rows := homes.map(func(id: int) -> Dictionary: return { "c": plain.place_of(id), "type": "church", "door": plain._lon_lat_of(plain.front_door(id)),
			"steps": "brick", "columns": "two", "steeple": "white", "windows": "stained" })
	var world := WorldMap.new(40.7945, -80.1365)
	await world.add_tile(Vector2i(4544, 6155), tile, null, [], {}, {}, {}, { "building_shapes": { "available": true, "buildings": rows } })
	world.fixed = true
	var game := await new_game(7, world)
	game._clear_zombies()
	var town: Town = game.town
	var player: Player = game.player
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var ways := 0
	var walked := 0
	var solid := 0
	var railed := 0
	var glass := 0
	var wrong := 0
	var stopped := func(from: Vector3, to: Vector3, mask: int) -> bool: return not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask)).is_empty()
	for id: int in homes:
		var porch := world.porch_of(id)
		if porch == null or not town.chunks.has(world.owners[id]):
			continue
		ways += 1
		var foot := porch.spot(0.0, porch.deep + 2.0)
		var inside := porch.spot(0.0, -1.6)
		walked += int(reachable(town, Vector3(foot.x, 0, foot.y), Vector3(inside.x, 0, inside.y)))
		var at := func(t: float, s: float, height: float) -> Vector3: return Vector3(porch.spot(t, s).x, height, porch.spot(t, s).y)
		var column := porch.columns[0]
		var beside: float = (column - porch.at).dot(porch.along)
		solid += int(stopped.call(at.call(beside, porch.deep + 1.0, 2.0), at.call(beside, porch.deep - 1.0, 2.0), Player.HIT_MASK))
		railed += int(stopped.call(at.call(porch.half + 0.5, 1.2, 0.5), at.call(porch.half - 0.5, 1.2, 0.5), player.collision_mask))
		for window: Dictionary in world.windows_on(id, 0):
			var middle: Vector2 = (window.a + window.b) / 2.0
			if world.buildings_near(Rect2(middle, Vector2.ZERO).grow(0.6)).size() > 1:
				continue # a wall next door may be in the way
			var out := Vector3(window.out.x, 0, window.out.y) * 0.25
			var spot := Vector3(middle.x, 1.8, middle.y)
			# The corner of the hole beside the point is wall.
			var above := Vector3(window.a.x, 3.0, window.a.y).lerp(Vector3(middle.x, 3.0, middle.y), 0.2)
			glass += 1
			wrong += int(stopped.call(spot + out, spot - out, Player.HIT_MASK) != (window.look == "boarded"))
			wrong += int(stopped.call(spot + out, spot - out, Zombie.SIGHT_MASK) != (window.look != "broken"))
			wrong += int(not stopped.call(above + out, above - out, Player.HIT_MASK))
	check(ways >= 2 and walked == ways, "zombies find the way up the steps and in (%d of %d)" % [walked, ways])
	check(solid == ways and railed == ways, "columns stop bullets and railings people (%d, %d of %d)" % [solid, railed, ways])
	check(glass > 4 and wrong == 0, "bullets go through stained glass, and sight only where it is broken (%d wrong of %d)" % [wrong, glass])
	# Up the steps and through the door, on foot.
	var home: int = homes.filter(func(id: int) -> bool: return world.porch_of(id) != null and town.chunks.has(world.owners[id]))[0]
	var porch := world.porch_of(home)
	var start := porch.spot(0.0, porch.deep + 2.5)
	player.global_position = Vector3(start.x, 0, start.y)
	var highest := 0.0
	for i in 240:
		player.velocity = Vector3(-porch.out.x, 0, -porch.out.y) * 3.0
		player.move_and_slide()
		player.global_position.y = town.height_at(player.global_position)
		highest = maxf(highest, player.global_position.y)
		await physics_frame
		if (Vector2(player.global_position.x, player.global_position.z) - porch.at).dot(porch.out) < -1.7:
			break
	check(is_equal_approx(highest, porch.height) and player.global_position.y == 0.0 and town.active_building == home, "a player walks up, in, and down to the floor (%.2f)" % highest)
	game.free()


func test_building_page() -> void:
	print("The admin menu changes the building the player is in")
	var world := await fixture_world()
	var game := await new_game(7, world)
	game._clear_zombies()
	var town: Town = game.town
	var admin: AdminMenu = game.admin
	var page := admin.building
	game.settings.open()
	game.settings.show_admin(true)
	admin.show_category("Building")
	check(page.building < 0 and not page._picks.visible and page._title.text.begins_with("Go into a building"), "outdoors it asks to go into one")
	game.settings.close()
	var here := Vector2(game.player.global_position.x, game.player.global_position.z)
	var home := -1
	for id in world.buildings_near(Rect2(here, Vector2.ZERO).grow(60.0)):
		if world.is_house(id) and world.plan_of(id) and town.chunks.has(world.owners[id]) and (home < 0 or world.bounds[id].get_center().distance_to(here) < world.bounds[home].get_center().distance_to(here)):
			home = id
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	game.player.global_position = town.point_inside(rng, home)
	await frames(3)
	game.settings.open()
	game.settings.show_admin(true)
	check(page.building == home and page._picks.visible, "indoors it is about that building")
	var pressed := func(field: String) -> Array: return page.buttons[field].keys().filter(func(value: String) -> bool: return page.buttons[field][value].button_pressed)
	var was := BuildingDetails.material_of(world, home)
	check(pressed.call("type") == ["house"] and pressed.call("material") == [was], "with what it is now picked")
	check(not page.rebuild_button.visible and not page.back_buttons.type.visible, "and nothing to undo")
	await page.change("material", "blocks")
	check(admin._status.text.contains("online") and pressed.call("material") == [was], "without a backend nothing is saved, and it says so")
	admin._status.text = ""
	var stood: Vector3 = game.player.global_position
	var middle := world.bounds[home].get_center()
	game.player.global_position = Vector3(middle.x, 0, middle.y) + Vector3(100, 0, 0)
	await page.put_door()
	check(admin._status.text.contains("closer"), "a door cannot be put far from a wall")
	var by_wall: Vector2 = world.on_outline(home, middle).at
	game.player.global_position = Vector3(by_wall.x, 0, by_wall.y)
	await page.put_door()
	check(admin._status.text.contains("online"), "but it can at one")
	game.player.global_position = stood
	await frames(2)

	var chunk: MapChunk = town.chunks[world.owners[home]]
	var of_blocks := func() -> int:
		var arrays := chunk._drawn_walls.mesh.surface_get_arrays(0)
		var count := 0
		for i: int in arrays[Mesh.ARRAY_VERTEX].size():
			count += int(roundi(arrays[Mesh.ARRAY_TEX_UV][i].y) == home and roundi(arrays[Mesh.ARRAY_TEX_UV2][i].y) == WallFinishes.Kind.BLOCKS)
		return count
	var before: int = chunk._drawn_walls.mesh.surface_get_array_len(0)
	var solid := chunk.find_children("*", "CollisionShape3D", true, false).size()
	check(of_blocks.call() == 0, "it is not of blocks")
	world.save_details(home, { "material": "blocks", "type": "shop" })
	await town.repaint(home)
	page.refresh()
	check(of_blocks.call() > 0 and chunk._drawn_walls.mesh.surface_get_array_len(0) == before, "once picked, the same walls are of blocks, while the game is paused")
	check(chunk.find_children("*", "CollisionShape3D", true, false).size() == solid, "nothing solid is added")
	check(world.is_house(home) and pressed.call("type") == ["shop"] and page.rebuild_button.visible, "a new type waits for a rebuild")
	check(page.back_buttons.type.visible and page.back_buttons.material.visible, "and both can go back to the default")
	var asked := []
	page.rebuild_wanted.disconnect(admin.go_to.emit)
	page.rebuild_wanted.connect(func(lat: float, lon: float, _place: String) -> void: asked.append(world.from_lat_lon(lat, lon)))
	page.rebuild_button.pressed.emit()
	check(asked.size() == 1 and world.building_at(asked[0]) == home, "which starts a run at the building")
	game.settings.close()
	game.free()


func test_street_objects() -> void:
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/zelienople_street_objects.json"))
	var world := WorldMap.new(40.7925, -80.1364)
	# One of each kind the real tile lacks, and a lamp marked in the middle of Main Street.
	var spot := func(x: float, y: float) -> Array:
		var at := world.to_lat_lon(Vector2(x, y))
		return [at.y, at.x]
	rows.append_array([{ "cl": "street_lamp", "c": spot.call(4.0, 20.0) }, { "cl": "fire_hydrant", "c": spot.call(18.0, 60.0) },
			{ "cl": "post_box", "c": spot.call(20.0, 52.0) }, { "cl": "bus_stop", "sh": 1, "c": spot.call(-14.0, 25.0) }])
	await world.add_tile(Vector2i(4544, 6155), tile, null, [], { "available": true, "street": rows })
	world.fixed = true
	var objects := []
	var crossings := []
	for chunk: Vector2i in world._chunk_objects:
		objects.append_array(world.objects_in(chunk))
	for chunk: Vector2i in world._chunk_crossings:
		crossings.append_array(world.crossings_in(chunk))
	var of := func(kind: String) -> Array: return objects.filter(func(o: Dictionary) -> bool: return o.kind == kind)
	check(StreetObjects.KINDS.values().all(func(kind: String) -> bool: return not of.call(kind).is_empty()), "every kind of street object is placed")
	check(crossings.size() >= 10, "crosswalks are painted (%d)" % crossings.size())
	var streets := []
	for chunk: Vector2i in world._chunk_roads:
		streets.append_array(world.roads_in(chunk).filter(func(road: Dictionary) -> bool: return not road.footpath))
	var on_road := func(at: Vector2) -> bool:
		return streets.any(func(road: Dictionary) -> bool:
			for i in range(1, road.points.size()):
				if at.distance_to(Geometry2D.get_closest_point_to_segment(at, road.points[i - 1], road.points[i])) < road.width / 2.0:
					return true
			return false)
	check(not objects.any(func(o: Dictionary) -> bool: return on_road.call(o.at)), "none stands on a road")
	check(not objects.any(func(o: Dictionary) -> bool: return world.building_at(o.at, 0.2) >= 0), "or in a wall")
	check(crossings.all(func(c: Dictionary) -> bool: return on_road.call(c.at)), "crosswalks are all on roads")
	var overlaps := func(c: Dictionary, d: Dictionary) -> bool:
		return c != d and not Geometry2D.intersect_polygons(StreetObjects._crossing_outline(c.at, c.along, c.width / 2.0, 0.0),
				StreetObjects._crossing_outline(d.at, d.along, d.width / 2.0, 0.0)).is_empty()
	check(not crossings.any(func(c: Dictionary) -> bool: return crossings.any(overlaps.bind(c))), "and none is painted over another")
	for style: String in ["bars", "lines", "ladder"]:
		var paint := MeshBuilder.new()
		StreetObjects.paint_crossing(paint, { "at": Vector2.ZERO, "along": Vector2.UP, "width": 9.8, "lines": style == "lines", "ladder": style == "ladder" })
		var widest := 0.0
		for v in paint.vertices:
			widest = maxf(widest, absf(v.x))
		check(widest > 3.5 and widest < 4.9 - 0.4, "%s reach nearly from kerb to kerb and stay off the grass (%.1f m)" % [style, widest])
	# The lights where Main Street crosses: one for each way in, facing it.
	var junction := Vector2(-0.3, -8.0)
	var lights: Array = of.call("TrafficLight").filter(func(o: Dictionary) -> bool: return o.at.distance_to(junction) < 16.0)
	check(lights.size() == 4, "a junction with one marked point gets a light for each of its four ways in (%d)" % lights.size())
	check(lights.all(func(o: Dictionary) -> bool: return Vector2(0, -1).rotated(-o.turn).dot(o.at - junction) > 3.2), "and they face the drivers coming in")
	var trees := world.trees_near(Rect2(junction, Vector2.ZERO).grow(150.0))
	check(not trees.any(func(t: Dictionary) -> bool: return world._near_object(t.at, 0.6)), "trees leave room for them")
	var hidden := objects.filter(func(o: Dictionary) -> bool:
		return not StreetObjects.LOW.has(o.kind) and world.trees_near(Rect2(o.at, Vector2.ZERO).grow(8.0)).any(func(t: Dictionary) -> bool:
			return t.at.distance_to(o.at) < t.radius))
	check(hidden.is_empty(), "and no crown hides a sign or light (%d)" % hidden.size())
	var bare := await fixture_world()
	check(bare._chunk_objects.values().all(func(some: Array) -> bool: return some.all(func(o: Dictionary) -> bool: return not StreetObjects.KINDS.values().has(o.kind))) and bare._chunk_crossings.is_empty(), "without data, none are made up")

	var game := await new_game(7, world)
	var light: Dictionary = lights[0]
	var body: Node = game.town.chunks[WorldMap.chunk_of(light.at)].get_node("StreetObjectShapes")
	check(body.get_child_count() > 0 and game.town.chunks[WorldMap.chunk_of(light.at)].has_node("StreetObjects"), "chunks draw them and make them solid")
	var middle := Vector3(light.at.x, 1.0, light.at.y)
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var ray := func(mask: int) -> Dictionary:
		return space.intersect_ray(PhysicsRayQueryParameters3D.create(middle + Vector3(1.5, 0, 0), middle, mask))
	check(not ray.call(game.player.collision_mask).is_empty(), "they stop the player")
	check(ray.call(Player.HIT_MASK).is_empty(), "but not bullets")
	var path: PackedVector2Array = game.town.find_path(Vector3(light.at.x - 2.0, 0, light.at.y), Vector3(light.at.x + 2.0, 0, light.at.y))
	var nearest := INF
	for i in range(1, path.size()):
		nearest = minf(nearest, light.at.distance_to(Geometry2D.get_closest_point_to_segment(light.at, path[i - 1], path[i])))
	check(path.size() > 2 and nearest > 0.5, "and zombies walk around them (%.1f m)" % nearest)
	game.free()


func test_street_furniture() -> void:
	print("Benches and trash cans on city streets")
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/zelienople_street_objects.json"))
	# As the map has it, and with every building a shop or every one a house.
	var made := {}
	var intersections := 0
	for use: String in ["", "commercial", "house"]:
		var world := WorldMap.new(40.7925, -80.1364)
		var buildings := []
		if not use.is_empty():
			var plain := WorldMap.new(40.7925, -80.1364)
			await plain.add_tile(Vector2i(4544, 6155), tile)
			for outline in plain.buildings:
				var facts := { "c": lon_lat(world, WorldMap._middle(outline)), "o": true, "st": "residential" if use == "house" else use }
				if use == "house":
					facts.cl = "house"
				buildings.append(facts)
		await world.add_tile(Vector2i(4544, 6155), tile, null, [], { "available": true, "street": rows, "buildings": buildings })
		world.fixed = true
		var found := []
		for chunk: Vector2i in world._chunk_furniture_places:
			# Those beside a building are for test_grounds.
			found.append_array(world._street_furniture_in(chunk).filter(func(o: Dictionary) -> bool: return not o.has("beside")))
		made[use] = found
		if use != "commercial":
			continue
		var cans := found.filter(func(o: Dictionary) -> bool: return o.kind == "TrashCan")
		var street := StreetObjects.new()
		await street.place(world, [], tile, Vector2i(4544, 6155))
		var corners := street.junctions().filter(func(j: Dictionary) -> bool: return j.streets >= 3)
		intersections = corners.filter(func(j: Dictionary) -> bool: return StreetFurniture._in_city(world, j.at)).size()
		var with_can := corners.filter(func(j: Dictionary) -> bool: return cans.any(func(o: Dictionary) -> bool: return o.at.distance_to(j.at) < 32.0)).size()
		check(with_can > 3 and with_can < intersections * 0.6, "some city intersections have trash cans, but not most (%d of %d)" % [with_can, intersections])
		check(cans.all(func(o: Dictionary) -> bool: return corners.any(func(j: Dictionary) -> bool: return o.at.distance_to(j.at) < 40.0)), "and trash cans are only there")
		check(found.size() - cans.size() >= 5, "there are benches (%d)" % (found.size() - cans.size()))
		check(found.all(func(o: Dictionary) -> bool: return not world.on_street(o.at) and not world.on_sidewalk(o.at) and (o.kind == "TrashCan" or world.on_sidewalk(o.at, 4.0))), "none stands on a street or a sidewalk, and benches are beside one")
		check(not found.any(func(o: Dictionary) -> bool: return world.building_at(o.at, 1.5) >= 0 or world.near_door(o.at, 3.9)), "and clear of walls and doors")
		check(not found.any(func(o: Dictionary) -> bool: return world.trees_near(o.bounds.grow(1.0)).any(func(t: Dictionary) -> bool: return t.at.distance_to(o.at) < o.reach + 0.5)), "trees leave room for them")
		check(found.all(func(o: Dictionary) -> bool: return world.objects_near(o.bounds).has(o)), "and they are solid like other street objects")
	check(made.house.is_empty(), "none among houses")


func test_cars() -> void:
	print("Broken-down cars")
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/zelienople_street_objects.json"))
	var world := WorldMap.new(40.7925, -80.1364)
	await world.add_tile(Vector2i(4544, 6155), tile, null, [], { "available": true, "street": rows })
	world.fixed = true
	var start := Time.get_ticks_msec()
	var cars := []
	for chunk: Vector2i in world._chunk_car_places:
		# Those in garages have a test of their own.
		cars.append_array(world.cars_in(chunk).filter(func(car: Dictionary) -> bool: return world.building_at(car.at) < 0))
	print("     finding room for the tile's cars took %d ms" % (Time.get_ticks_msec() - start))
	check(cars.size() > 100, "cars stand about town (%d)" % cars.size())
	var kinds := cars.map(func(car: Dictionary) -> String: return car.kind)
	check(Cars.KINDS.keys().all(func(kind: String) -> bool: return kinds.has(kind)), "of every kind")
	var clean: Node = load("res://map/street/clean_cars.glb").instantiate()
	check(Cars.KINDS.keys().all(func(kind: String) -> bool:
		return kind.begins_with("Crashed") or (clean.has_node(kind) and clean.get_node(kind).get_child_count() == 4)), "each has a clean model with four wheels of its own")
	clean.free()
	var corners := []
	for car: Dictionary in cars:
		corners.append_array(car.outline)
	check(corners.all(func(at: Vector2) -> bool: return world.on_street(at)), "wholly on the streets")
	check(not corners.any(func(at: Vector2) -> bool: return world.building_at(at, 1.0) >= 0), "clear of buildings")
	check(not corners.any(func(at: Vector2) -> bool: return world.on_sidewalk(at)), "and of sidewalks")
	check(not cars.any(func(car: Dictionary) -> bool:
		return WorldMap.chunks_in(car.bounds.grow(10.0)).any(func(chunk: Vector2i) -> bool:
			return world.crossings_in(chunk).any(func(c: Dictionary) -> bool:
				var across: Vector2 = c.along.orthogonal() * c.width / 2.0
				return not Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([c.at - across, c.at + across]), car.outline).is_empty()))), "none blocks a crosswalk")
	check(not cars.any(func(car: Dictionary) -> bool: return world.is_open(car.at, 0.5)), "nobody is put inside one")
	check(not cars.any(func(car: Dictionary) -> bool: return not world.trees_near(car.bounds).filter(func(tree: Dictionary) -> bool:
		return Geometry2D.is_point_in_polygon(tree.at, car.outline)).is_empty()), "and no tree grows through one")

	var game := await new_game(7, world)
	var car: Dictionary = cars.filter(func(c: Dictionary) -> bool: return c.kind == "Sedan")[0]
	await game.town.build_around(car.at)
	await physics_frame
	var chunk: Node = game.town.chunks[WorldMap.chunk_of(car.at)]
	check(chunk.has_node("Cars") and chunk.has_node("CarShapes"), "chunks draw them and make them solid")
	var across := Vector2(1, 0).rotated(-car.turn)
	var side := Vector3(across.x, 0, across.y)
	var middle := Vector3(car.at.x, 0, car.at.y)
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var blocked := func(height: float, ahead: float, mask: int) -> bool:
		var at := middle + Vector3(side.z, 0, -side.x) * ahead + Vector3.UP * height
		return not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + side * 2.0, at - side * 2.0, mask)).is_empty()
	check(blocked.call(0.6, 0.0, game.player.collision_mask), "they stop the player")
	check(blocked.call(Player.MUZZLE_HEIGHT, -0.45, Player.HIT_MASK), "the cabin stops bullets")
	check(not blocked.call(Player.MUZZLE_HEIGHT, 2.4, Player.HIT_MASK), "which fly over the hood")
	check(not blocked.call(1.0, 0.0, Zombie.WALL_MASK), "and zombies see over them")
	var from := middle + side * 2.6
	var to := middle - side * 2.6
	var path: PackedVector2Array = game.town.find_path(from, to)
	check(path.size() > 2 and reachable(game.town, from, to), "zombies walk around them")
	var crossed := Geometry2D.intersect_polyline_with_polygon(path, car.outline)
	check(crossed.is_empty(), "and not through")
	game.free()


func game_with_fences_check(world: WorldMap) -> void:
	var game := await new_game(7, world)
	var town: Town = game.town
	var chunk_with: Vector2i = Vector2i(1 << 30, 0)
	var nearest := INF
	var here := Vector2(game.player.global_position.x, game.player.global_position.z)
	for chunk: Vector2i in world._chunk_areas:
		if not world.fences_of(chunk).is_empty() and Vector2(chunk).distance_to(Vector2(WorldMap.chunk_of(here))) < nearest:
			nearest = Vector2(chunk).distance_to(Vector2(WorldMap.chunk_of(here)))
			chunk_with = chunk
	var fence: Dictionary = world.fences_of(chunk_with)[0]
	var middle: Vector2 = (fence.points[0] + fence.points[1]) / 2.0
	await town.build_around(middle)
	await physics_frame
	var side: Vector2 = (fence.points[1] - fence.points[0]).orthogonal().normalized()
	var from := Vector3(middle.x + side.x * 2.0, 0.7, middle.y + side.y * 2.0)
	var query := PhysicsRayQueryParameters3D.create(from, Vector3(middle.x, 0.7, middle.y) - Vector3(side.x, 0, side.y) * 2.0, Player.HIT_MASK)
	check(game.player.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "bullets fly over fences")
	query.collision_mask = 0b10000
	check(not game.player.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "but people cannot walk through them")
	var drawn: MeshInstance3D = town.chunks[chunk_with].get_node_or_null("Yards")
	var corners: PackedVector3Array = drawn.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if drawn else PackedVector3Array()
	check(Array(corners).any(func(at: Vector3) -> bool: return at.y > 1.0 and Vector2(at.x, at.z).distance_to(fence.points[0]) < 0.3), "and the map's fences are drawn, board by board")
	game.free()


func test_house_plans() -> void:
	var world := await fixture_world()
	# The same town, for a run that starts about 400 m away.
	var moved := WorldMap.new(40.7970, -80.1330)
	await moved.add_tile(Vector2i(4544, 6155), await VectorTile.decode(FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf"), PackedStringArray(WorldMap.LAYERS)))
	moved.fixed = true
	var houses := 0
	var divided := 0
	var tall := 0
	var lacking := 0
	var too_many := 0
	var foyers := 0
	var cut_off := 0
	var rooms := 0
	var gaps := 0
	var holes := 0
	var open_corners := 0
	var stray := 0
	var uppers := 0
	var differs := 0
	var blocked_doors := 0
	for id in range(0, world.buildings.size(), 7):
		if not world.is_house(id):
			continue
		houses += 1
		var plan := world.plan_of(id)
		if plan == null:
			continue
		divided += 1
		tall += int(plan.levels.size() > 1)
		var types := {}
		for level in plan.levels.size():
			var floor_rooms: Array = plan.levels[level].rooms
			rooms += floor_rooms.size()
			for room: Dictionary in floor_rooms:
				types[room.type] = true
			cut_off += _rooms_cut_off(world, id, level)
			if level > 0:
				holes += _holes_in_walls(plan, level)
				# The walls seen from outside close into a ring, right above the ground floor's.
				var shell := world.shell_on(id, level)
				for i in shell.size():
					uppers += 1
					open_corners += int(shell[i - 1].b != shell[i].a)
					var middle: Vector2 = (shell[i].a + shell[i].b) / 2.0
					var off := WorldMap._distance_to_outline(middle, world.buildings[id])
					# Short ones are where a wing was cut off close to a corner.
					stray += int(off > 0.005 and off < 0.4 and shell[i].a.distance_to(shell[i].b) > 0.3)
		var counts := {}
		for level in plan.levels.size():
			for room: Dictionary in plan.levels[level].rooms:
				counts[room.type] = counts.get(room.type, 0) + 1
		foyers += counts.get("foyer", 0)
		# Storage is what is left over, so it may go past its limit.
		for type: String in counts:
			if type != "storage" and counts[type] > HouseRules.LIMITS.get(type, 1000):
				too_many += 1
		if not ["living", "kitchen", "bath", "main_bedroom"].all(func(type: String) -> bool: return types.has(type)):
			lacking += 1
		var covered := 0.0
		for room: Dictionary in plan.levels[0].rooms:
			covered += room.area
		if absf(covered * WorldMap.SCALE * WorldMap.SCALE / WorldMap._area(world.buildings[id]) - 1.0) > 0.03:
			gaps += 1
		for wall in world.walls_of(id):
			if wall.door and plan.levels[0].walls.any(func(inner: Dictionary) -> bool: return minf(inner.a.distance_to(wall.door_at), inner.b.distance_to(wall.door_at)) < wall.door_width / 2.0):
				blocked_doors += 1
		var again := moved.plan_of(id)
		if again == null or again.levels.size() != plan.levels.size() or again.levels[0].rooms.map(func(r: Dictionary) -> String: return r.type) != plan.levels[0].rooms.map(func(r: Dictionary) -> String: return r.type):
			differs += 1
	check(houses > 100 and divided >= houses * 0.95, "nearly every house gets rooms (%d of %d, %.1f rooms each)" % [divided, houses, float(rooms) / divided])
	check(tall > divided / 4 and tall < divided, "some have an upstairs (%d)" % tall)
	# In the whole town it is 13 of 985, all small houses of one floor. This sample holds 3 of them.
	check(lacking <= divided / 40, "houses have a living room, kitchen, bath and bedroom (%d lack one)" % lacking)
	check(too_many == 0, "and never more of a kind than a house may have (%d do)" % too_many)
	check(foyers > divided / 4, "many have a foyer (%d)" % foyers)
	check(cut_off <= rooms / 500, "rooms can be walked to from the hall (%d of %d cannot)" % [cut_off, rooms])
	check(open_corners == 0, "the outer walls upstairs all join at their corners (%d of %d do not)" % [open_corners, uppers])
	check(stray <= uppers / 50, "and stand exactly on the walls below (%d of %d are a little off)" % [stray, uppers])
	check(holes == 0, "upper floors are walled in all round (%d holes)" % holes)
	check(gaps <= divided / 50, "rooms fill the house (%d with gaps)" % gaps)
	check(blocked_doors <= divided / 50, "no inner wall ends in an outside doorway (%d do)" % blocked_doors)
	# Rounding tips a few close calls the other way.
	check(differs <= divided / 20, "a house has the same rooms wherever the run starts (%d differ)" % differs)


## Places at the edge of an upper floor with no wall.
func _holes_in_walls(plan: HousePlan, level: int) -> int:
	var holes := 0
	var walls: Array = plan.levels[level].walls
	for room: Dictionary in plan.levels[level].rooms:
		for part: PackedVector2Array in room.parts:
			for i in part.size():
				var a := part[i - 1]
				var b := part[i]
				for n in floori(a.distance_to(b)):
					var spot := a.lerp(b, (n + 0.5) / floori(a.distance_to(b)))
					var side := (b - a).orthogonal().normalized() * 0.08
					if plan.room_at(spot + side, level).is_empty() == plan.room_at(spot - side, level).is_empty():
						continue
					if not walls.any(func(wall: Dictionary) -> bool: return spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, wall.a, wall.b)) < 0.25):
						holes += 1
	return holes


## How many rooms on a floor no doorway leads to.
func _rooms_cut_off(world: WorldMap, id: int, level: int) -> int:
	return _cut_off(world.plan_of(id), level)


func _cut_off(plan: HousePlan, level: int) -> int:
	var rooms: Array = plan.levels[level].rooms
	var next_to := {}
	for wall: Dictionary in plan.levels[level].walls:
		if wall.door:
			var across: Vector2 = (wall.b - wall.a).orthogonal().normalized()
			var one := _room_beside(plan, level, wall.door_at, across)
			var two := _room_beside(plan, level, wall.door_at, -across)
			if one < 0 or two < 0:
				continue
			next_to.get_or_add(one, []).append(two)
			next_to.get_or_add(two, []).append(one)
	var first := 0
	for i in rooms.size():
		if rooms[i].type == "hall":
			first = i
			break
	var reached := { first: true }
	var queue := [first]
	while not queue.is_empty():
		for other: int in next_to.get(queue.pop_back(), []):
			if not reached.has(other):
				reached[other] = true
				queue.append(other)
	return rooms.filter(func(r: Dictionary) -> bool: return r.type != "stairs").size() - reached.size()


## The room on one side of a doorway. A sliver of floor right beside a slanted
## wall may belong to none, so this looks a bit further too.
func _room_beside(plan: HousePlan, level: int, door: Vector2, side: Vector2) -> int:
	for far: float in [0.3, 0.7, 1.1]:
		var room := plan.room_at(door + side * far, level)
		if not room.is_empty():
			return plan.levels[level].rooms.find(room)
	return -1


func test_other_buildings() -> void:
	# Every kind, on real outlines of every size, with as many floors as they can have.
	var world := await fixture_world()
	for kind: String in HouseRules.KINDS:
		var tried := 0
		var laid_out := 0
		var tall := 0
		var rooms := 0
		var cut_off := 0
		var gaps := 0
		var holes := 0
		for id in range(3, world.buildings.size(), 5):
			var area := WorldMap._area(world.buildings[id]) / (WorldMap.SCALE * WorldMap.SCALE)
			if area < 150.0 or not world.has_door(id):
				continue
			tried += 1
			var plan := HousePlan.new(world.buildings[id], world.walls_of(id), 1 + tried % 3, id, kind)
			while not plan.work():
				pass
			if plan.failed():
				continue
			laid_out += 1
			tall += int(plan.levels.size() == 1 + tried % 3)
			var covered := 0.0
			for level in plan.levels.size():
				rooms += plan.levels[level].rooms.size()
				cut_off += _cut_off(plan, level)
				holes += _holes_in_walls(plan, level) if level > 0 else 0
			for room: Dictionary in plan.levels[0].rooms:
				covered += room.area
			gaps += int(absf(covered / area - 1.0) > 0.03)
			if tried >= 45:
				break
		check(laid_out >= tried * 0.95 and rooms > laid_out * 3, "%s: rooms by size (%d of %d buildings, %.0f rooms each)" % [kind, laid_out, tried, float(rooms) / laid_out])
		check(tall >= laid_out * 0.9, "%s: stairs to every floor (%d of %d)" % [kind, tall, laid_out])
		check(cut_off <= rooms / 200 and holes == 0 and gaps <= laid_out / 20, "%s: all can be walked to and none have gaps (%d of %d cut off, %d holes, %d gaps)" % [kind, cut_off, rooms, holes, gaps])
	var small := range(world.buildings.size()).filter(func(id: int) -> bool: return WorldMap._area(world.buildings[id]) / (WorldMap.SCALE * WorldMap.SCALE) < 30.0 and world.use_of(id).is_empty())
	check(small.all(func(id: int) -> bool: return world.kind_of(id).is_empty()), "sheds and garages stay one space")


func test_windows() -> void:
	print("Houses have windows, in the rooms and places that suit them")
	var world := await fixture_world()
	var houses := 0
	var bare := 0
	var windows := 0
	var off_wall := 0
	var in_doors := 0
	var overlaps := 0
	var by_inner_walls := 0
	var into_houses := 0
	var dark := {}
	var rooms := 0
	var uppers := 0
	var lined_up := 0
	var hidden := 0
	var shelves := 0
	var paintings := 0
	var longest := 0
	var spent := 0
	for id in range(0, world.buildings.size(), 5):
		var plan := world.plan_of(id)
		if not world.is_house(id) or plan == null:
			continue
		houses += 1
		var before := Time.get_ticks_usec()
		var ground := world.windows_on(id, 0)
		longest = maxi(longest, Time.get_ticks_usec() - before)
		spent += Time.get_ticks_usec() - before
		bare += int(ground.size() < 3)
		for level in plan.levels.size():
			var here := world.windows_on(id, level)
			var walls := world.walls_on(id, level)
			var lit := {}
			for window: Dictionary in here:
				windows += 1
				var middle: Vector2 = (window.a + window.b) / 2.0
				var on := world.shell_on(id, level).filter(func(wall: Dictionary) -> bool:
					return [window.a, window.b].all(func(end: Vector2) -> bool: return Geometry2D.get_closest_point_to_segment(end, wall.a, wall.b).distance_to(end) < 0.01))
				off_wall += int(on.is_empty() or Geometry2D.is_point_in_polygon(middle + window.out * 0.3, world.buildings[id]) and level == 0)
				for wall in walls:
					if wall.door and wall.door_at.distance_to(middle) < (window.a.distance_to(window.b) + wall.door_width) / 2.0 and on.has(wall):
						in_doors += 1
					if not on.has(wall):
						var met: Variant = Geometry2D.segment_intersects_segment(window.a - window.out * 0.2, window.b - window.out * 0.2, wall.a, wall.b)
						by_inner_walls += int(met != null)
				for other: Dictionary in here:
					var apart: float = (window.a.distance_to(window.b) + other.a.distance_to(other.b)) / 2.0
					overlaps += int(other != window and window.out.dot(other.out) > 0.9 and ((other.a + other.b) / 2.0).distance_to(middle) < apart)
				into_houses += int(world.is_built_up(id, middle, window.out))
				lit[plan.room_at(middle - window.out * 0.4, level).get("type", "")] = true
				if level > 0:
					uppers += 1
					lined_up += int(ground.any(func(below: Dictionary) -> bool: return ((below.a + below.b) / 2.0).distance_to(middle) < 0.05))
			for room: Dictionary in plan.levels[level].rooms:
				if room.type in ["living", "main_bedroom", "bedroom", "kitchen", "dining", "family"]:
					rooms += 1
					dark[room.type] = dark.get(room.type, 0) + int(not lit.has(room.type))
			var furniture: Dictionary = world.furniture_of(id).levels[level]
			for piece: Dictionary in furniture.pieces:
				if piece.kind in ["Bookshelf", "BookshelfLow", "WallCabinet", "Hood"]:
					shelves += 1
					hidden += int(_before_window(piece.at, here, 0.9))
			for painting: Dictionary in furniture.paintings:
				paintings += 1
				hidden += int(_before_window(painting.at, here, 0.3))
	print("  a house took %.1f ms, and %.1f at most" % [spent / 1000.0 / houses, longest / 1000.0])
	check(houses > 100 and windows > houses * 6, "houses have windows (%.1f each in %d)" % [float(windows) / houses, houses])
	check(bare <= houses / 50, "nearly all have at least three on the ground floor (%d do not)" % bare)
	check(off_wall == 0, "all are on outer walls (%d are not)" % off_wall)
	check(in_doors == 0 and overlaps == 0, "none reaches into a doorway or another window (%d, %d)" % [in_doors, overlaps])
	check(by_inner_walls == 0, "no inner wall runs into one (%d)" % by_inner_walls)
	check(into_houses == 0, "none looks straight into the house next door (%d)" % into_houses)
	var without: int = dark.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0)
	# A garage takes up the front of many houses, and leaves less outer wall for the rest.
	check(without <= rooms / 10, "rooms people live in have one (%d of %d do not: %s)" % [without, rooms, dark])
	check(lined_up > uppers / 3, "many upstairs are right above one below (%d of %d)" % [lined_up, uppers])
	check(shelves > 100 and paintings > 50 and hidden == 0, "no bookshelf, cabinet or painting covers one (%d of %d)" % [hidden, shelves + paintings])


func test_through_windows() -> void:
	print("Bullets and sight go through windows, and people do not")
	var game := await new_game(7, await fixture_world())
	var town: Town = game.town
	var world: WorldMap = town.world
	var space: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	var zombie := keep_one_zombie(game)
	zombie.set_physics_process(false)
	await frames(2)
	var masks := { "bullets": Player.HIT_MASK, "sight": Zombie.SIGHT_MASK, "blows": Player.BLOW_MASK, "claws": Zombie.REACH_MASK, "people": game.player.collision_mask }
	var wrong := {}
	var counts := {}
	var covered := 0
	var filled := 0
	var walls := {}
	for chunk: MapChunk in town.chunks.values():
		for id in world.buildings_in(chunk.chunk):
			if world.owners[id] != chunk.chunk or not chunk.has_node("Walls"):
				continue
			if not walls.has(chunk):
				var drawn := chunk.find_children("*", "MeshInstance3D", false, false).filter(func(one: MeshInstance3D) -> bool: return one.material_override == town.walls_material)
				walls[chunk] = drawn[0].mesh.generate_triangle_mesh()
			for level in maxi(world.floors_seen(id), world.plan_of(id).levels.size() if world.plan_of(id) else 1):
				for window: Dictionary in world.windows_on(id, level):
					var kind: Dictionary = Windows.KINDS[window.kind]
					var middle: Vector2 = (window.a + window.b) / 2.0
					var at := Vector3(middle.x, level * HousePlan.FLOOR_HEIGHT + (kind.bottom + kind.top) / 2.0, middle.y)
					var out := Vector3(window.out.x, 0, window.out.y) * 0.25
					var along: Vector3 = Vector3(window.b.x - window.a.x, 0, window.b.y - window.a.y) / 2.0
					var hit: bool = not walls[chunk].intersect_segment(at + out, at - out).is_empty()
					covered += int(hit and window.open)
					# Just above, below and beside it the wall is whole.
					for off: Vector3 in [Vector3.UP * (kind.top - kind.bottom + 0.1) / 2.0, Vector3.DOWN * (kind.top - kind.bottom + 0.1) / 2.0, along * 1.05, along * -1.05] + ([Vector3.ZERO] if not window.open else []):
						filled += int(not walls[chunk].intersect_segment(at + off + out, at + off - out).is_empty())
						counts.around = counts.get("around", 0) + 1
					if level > 0 and not world.has_rooms_on(id, level):
						continue
					counts[window.look] = counts.get(window.look, 0) + 1
					for what: String in masks:
						var stopped := not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + out, at - out, masks[what])).is_empty()
						var stops: bool = what in ["blows", "claws", "people"] or window.look == "boarded" or what == "sight" and window.look == "blinds"
						if stopped != stops:
							wrong[what] = wrong.get(what, 0) + 1
	print("  ", counts)
	check(counts.size() == Windows.LOOKS.size() + 2 and counts.get("hole", 0) > 0, "there are windows of every look, and holes")
	check(covered == 0, "every open window is a hole in the wall as drawn (%d are not)" % covered)
	check(filled == counts.around, "and the wall is whole around them, and behind boards (%d of %d)" % [filled, counts.around])
	check(wrong.is_empty(), "bullets go through all but boards, sight not through blinds either, and blows, claws and people through none (%s)" % wrong)

	# Someone at a window, seen from outside.
	var found := {}
	for id in world.buildings_near(Rect2(Vector2(game.player.global_position.x, game.player.global_position.z), Vector2.ZERO).grow(60.0)):
		for window: Dictionary in world.windows_on(id, 0) if town.is_built(Vector3(world.bounds[id].get_center().x, 0, world.bounds[id].get_center().y)) else []:
			var middle: Vector2 = (window.a + window.b) / 2.0
			if window.look == "plain" and window.kind == "sash" and world.is_open(middle + window.out * 2.5, 0.9) and town.is_free_inside(id, 0, middle - window.out * 1.5, 0.7):
				found = { "in": middle - window.out * 1.5, "out": middle + window.out * 2.5, "id": id }
	check(not found.is_empty(), "a window with room on both sides")
	if not found.is_empty():
		var player: Player = game.player
		player.global_position = Vector3(found.out.x, 0, found.out.y)
		zombie.global_position = Vector3(found["in"].x, 0, found["in"].y)
		await frames(4)
		check(zombie._can_see(player), "a zombie indoors sees the player through it")
		check(not zombie._can_see(player, Zombie.REACH_MASK), "but cannot claw through it")
		see_first_person(game, true)
		var way := zombie.global_position - player.global_position
		player.look = Vector2(atan2(-way.x, -way.z), -0.05)
		var health := zombie.health
		await frames(3)
		player.shoot()
		check(zombie.health < health, "and the player shoots it through the glass")
		for i in 40:
			await frames(1)
			if town._nearby.has(found.id) and town._nearby[found.id].waits.is_empty():
				break
		check(town._nearby.has(found.id) and not town._nearby[found.id].drawn.is_empty(), "the rooms behind it are furnished before anyone goes in")
		see_first_person(game, false)
	game.free()


## True when something with its middle there is right in front of a window.
## A bookshelf on the next wall may stand right beside the glass, in the corner.
func _before_window(at: Vector2, windows: Array, deep: float) -> bool:
	return windows.any(func(window: Dictionary) -> bool:
		var off: Vector2 = (at - (window.a + window.b) / 2.0)
		return absf(off.dot(window.out)) < deep and absf(off.cross(window.out)) < window.a.distance_to(window.b) / 2.0 + 0.15)


func test_flats() -> void:
	# Blocks of flats on real outlines of every size and shape.
	var world := await fixture_world()
	var blocks := 0
	var tall := 0
	var homes := 0
	var lacking := 0
	var doors_wrong := 0
	var standard := 0
	var same_floors := 0
	var upstairs := 0
	var short_floors := 0
	var dark := 0
	var lived_in := 0
	var windows := 0
	var above := 0
	var windows_above := 0
	var misplaced := 0
	var slowest := 0
	for id in range(0, world.buildings.size()):
		var area := WorldMap._area(world.buildings[id]) / (WorldMap.SCALE * WorldMap.SCALE)
		if area < 330.0 or area > 3000.0 or not world.has_door(id) or blocks >= 30:
			continue
		var outer := world.walls_of(id)
		var plan := HousePlan.new(world.buildings[id], outer, 3, id, "flats")
		var done := false
		while not done:
			var from := Time.get_ticks_usec()
			done = plan.work()
			slowest = maxi(slowest, Time.get_ticks_usec() - from)
		if plan.failed():
			continue
		blocks += 1
		tall += int(plan.levels.size() == 3)
		var alike := {}
		var below := []
		for level in plan.levels.size():
			var rooms: Array = plan.levels[level].rooms
			var here := rooms.map(func(r: Dictionary) -> Array: return [r.type if r.get("home", 0) > 0 else "", r.get("home", 0)])
			var types := {}
			var ways_in := {}
			for room: Dictionary in rooms:
				if room.get("home", 0) > 0:
					var home: Dictionary = types.get_or_add(room.home, {})
					home[room.type] = home.get(room.type, 0.0) + room.area
			for wall: Dictionary in plan.levels[level].walls:
				if wall.door:
					var across: Vector2 = (wall.b - wall.a).orthogonal().normalized()
					var one := _room_beside(plan, level, wall.door_at, across)
					var two := _room_beside(plan, level, wall.door_at, -across)
					if one >= 0 and two >= 0 and rooms[one].get("home", 0) != rooms[two].get("home", 0):
						for home: int in [rooms[one].get("home", 0), rooms[two].get("home", 0)]:
							ways_in[home] = ways_in.get(home, 0) + 1
			homes += types.size()
			for home: int in types:
				lacking += int(not types[home].has("living") or not types[home].has("bath"))
				doors_wrong += int(ways_in.get(home, 0) != 1)
			if level == 0:
				# How many others have the same rooms, as good as the same size.
				for home: int in types:
					alike[home] = types.keys().filter(func(other: int) -> bool: return types[other].keys() == types[home].keys() and types[home].keys().all(func(type: String) -> bool: return absf(types[other][type] / types[home][type] - 1.0) < 0.08)).size()
			if level > 0:
				upstairs += 1
				same_floors += int(here.filter(func(r: Array) -> bool: return r[1] > 0) == below)
				short_floors += int(absf(WorldMap._area(plan.upper_outline) / WorldMap._area(world.buildings[id]) - 1.0) > 0.02)
			below = here.filter(func(r: Array) -> bool: return r[1] > 0)
			var walls: Array = outer if level == 0 else plan.levels[level].walls.filter(func(w: Dictionary) -> bool: return w.get("outer", false))
			for window: Dictionary in plan.windows[level]:
				windows += 1
				var middle: Vector2 = (window.a + window.b) / 2.0
				var on := walls.filter(func(w: Dictionary) -> bool: return Geometry2D.get_closest_point_to_segment(middle, w.a, w.b).distance_to(middle) < 0.01)
				misplaced += int(on.is_empty() or on.any(func(w: Dictionary) -> bool: return w.door and w.door_at.distance_to(middle) < w.door_width / 2.0 + window.a.distance_to(middle)))
				if level > 1:
					above += 1
					windows_above += int(plan.windows[level - 1].any(func(w: Dictionary) -> bool: return ((w.a + w.b) / 2.0).distance_to(middle) < 0.05))
			for room: Dictionary in rooms:
				if room.type in ["living", "bedroom", "main_bedroom"]:
					lived_in += 1
					dark += int(not plan.windows[level].any(func(w: Dictionary) -> bool: return room.parts.any(func(p: PackedVector2Array) -> bool: return WorldMap._distance_to_outline((w.a + w.b) / 2.0, p) < 0.4)))
		standard += int(alike.values().max() >= alike.size() * 0.4)
	check(blocks >= 20 and homes > blocks * 9, "big buildings can be blocks of flats (%d, %.0f homes each)" % [blocks, float(homes) / blocks])
	check(tall >= blocks * 0.95, "with stairs to every floor (%d)" % tall)
	check(lacking <= homes / 50, "homes have a living room and a bath (%d of %d do not)" % [lacking, homes])
	check(doors_wrong <= homes / 100, "and one door, onto the hallway (%d do not)" % doors_wrong)
	check(standard >= blocks * 0.8, "one standard home repeats along the hallway (in %d of %d)" % [standard, blocks])
	check(same_floors == upstairs and short_floors == 0, "every floor is the same as the one below, wings too (%d of %d, %d cut short)" % [same_floors, upstairs, short_floors])
	check(dark <= lived_in / 20, "living rooms and bedrooms have windows (%d of %d do not)" % [dark, lived_in])
	check(windows > homes * 2 and misplaced == 0, "windows are on outside walls, clear of doors (%d of %d are not)" % [misplaced, windows])
	check(windows_above >= above * 0.99, "and right above each other (%d of %d)" % [windows_above, above])
	# Small ones have one home on each floor, with its own kitchen and bath.
	var small := 0
	var whole := 0
	for id in range(0, world.buildings.size(), 7):
		var area := WorldMap._area(world.buildings[id]) / (WorldMap.SCALE * WorldMap.SCALE)
		if area < 80.0 or area > 180.0 or not world.has_door(id) or small >= 30:
			continue
		var plan := HousePlan.new(world.buildings[id], world.walls_of(id), 2, id, "flats")
		while not plan.work():
			pass
		if plan.failed() or plan.levels.size() < 2:
			continue
		small += 1
		whole += int(plan.levels.all(func(level: Dictionary) -> bool:
			return ["living", "kitchen", "bath", "main_bedroom"].all(func(type: String) -> bool:
				return level.rooms.any(func(room: Dictionary) -> bool: return room.type == type))))
	check(small >= 20 and whole >= small * 0.9, "small ones have a whole home on each floor (%d of %d)" % [whole, small])
	print("  slowest step of planning flats: %.1f ms" % (slowest / 1000.0))


func test_furniture() -> void:
	var world := await fixture_world()
	var wanted := {}
	var furnished := {}
	var in_walls := 0
	var in_doorways := 0
	var overlaps := 0
	var outside := 0
	var solids := 0
	var couches := {}
	var at_work := {}
	var extras := {}
	var rugs := {}
	var rugs_out := 0
	var paintings := {}
	var badly_hung := 0
	var vases := {}
	var rooms := 0
	var switches := 0
	var bad_switches := 0
	for id in range(0, world.buildings.size(), 11):
		var plan := world.plan_of(id)
		if plan == null:
			continue
		var furniture := world.furniture_of(id)
		for level in plan.levels.size():
			var walls := world.walls_on(id, level)
			var here: Array = furniture.levels[level].solids
			var outlines := here.map(func(s: Dictionary) -> PackedVector2Array: return Furniture.outline(s))
			var area_of := func(p: PackedVector2Array) -> float: return WorldMap._area(Transform2D(0.0, -p[0]) * p) # near zero, for accuracy
			solids += here.size()
			for i in here.size():
				for corner: Vector2 in outlines[i]:
					outside += int(not FurnitureRules.furnishes(plan.room_at(corner, level).get("type", "")))
				for wall in walls:
					for piece in MapChunk.wall_pieces(wall):
						if not piece.lintel and not Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([piece.a, piece.b]), outlines[i]).is_empty():
							in_walls += 1
					if wall.door and furniture.blocks(wall.door_at, level, MapChunk.AGENT_RADIUS) and _solid_near(here[i], wall.door_at):
						in_doorways += 1
				for j in i:
					# The nightstands and the bed between them overlap on purpose, and
					# the parts of a corner couch touch.
					if not (here[i].at.distance_to(here[j].at) < 1.1 * Furniture.SIZE) and Geometry2D.intersect_polygons(outlines[i], outlines[j]).any(func(p: PackedVector2Array) -> bool: return area_of.call(p) > 0.01):
						overlaps += 1
			for rug: Dictionary in furniture.levels[level].rugs:
				rugs[rug.kind] = rugs.get(rug.kind, 0) + 1
				var half: Vector2 = FurnitureRules.RUGS[rug.kind].size / FurnitureRules.RUG_PIXELS / 2.0 * Furniture.SIZE
				for corner in Furniture.outline({ "at": rug.at, "half": half, "turn": rug.turn }):
					rugs_out += int(not plan.room_at(corner, level).get("type", "") in ["living", "family", "bedroom", "main_bedroom"])
			for piece: Dictionary in furniture.levels[level].pieces:
				if piece.kind.begins_with("VaseFloor"):
					vases[piece.tint] = true
			rooms += plan.levels[level].rooms.filter(func(room: Dictionary) -> bool: return not room.type in FurnitureRules.NO_SWITCH).size()
			for switch: Dictionary in furniture.levels[level].switches:
				switches += 1
				var facing := Vector2(0, -1).rotated(-switch.turn)
				var foot: Vector2 = switch.at - facing * Furniture.PAINTING_OFF
				var beside := walls.any(func(wall: Dictionary) -> bool:
					if not wall.door or wall.door_at.distance_to(foot) > wall.get("door_width", WorldMap.DOOR_WIDTH) / 2.0 + 0.8:
						return false
					return MapChunk.wall_pieces(wall).any(func(piece: Dictionary) -> bool: return not piece.lintel and Geometry2D.get_closest_point_to_segment(foot, piece.a, piece.b).distance_to(foot) < 0.02))
				bad_switches += int(not beside)
			for painting: Dictionary in furniture.levels[level].paintings:
				paintings[painting.kind] = paintings.get(painting.kind, 0) + 1
				var out := Vector2(0, -1).rotated(-painting.turn)
				var side: Vector2 = out.orthogonal() * FurnitureRules.PAINTINGS[painting.kind].size.x / FurnitureRules.RUG_PIXELS / 2.0 * Furniture.SIZE
				# Its whole width is just in front of one solid piece of wall.
				var back: Vector2 = painting.at - out * Furniture.PAINTING_OFF
				var hangs := walls.any(func(wall: Dictionary) -> bool: return MapChunk.wall_pieces(wall).any(func(piece: Dictionary) -> bool:
					return not piece.lintel and [back - side, back + side].all(func(end: Vector2) -> bool: return Geometry2D.get_closest_point_to_segment(end, piece.a, piece.b).distance_to(end) < 0.02)))
				badly_hung += int(not hangs or out.y < 0.49)
			for piece: Dictionary in furniture.levels[level].pieces:
				if piece.kind in ["Lockers", "Workbench", "VendingMachine", "Crate", "FirstAidCabinet", "Dresser", "Wardrobe", "Safe", "TrashCan", "Washer", "WasherDryer"]:
					var what: String = piece.kind.trim_suffix("Dryer")
					at_work[what] = at_work.get(what, 0) + 1
			for room: Dictionary in plan.levels[level].rooms:
				if not FurnitureRules.furnishes(room.type) or room.type in ["garage", "storage", "stock", "laundry", "closet", "sunroom"]:
					continue # those have nothing that must be there
				wanted[room.type] = wanted.get(room.type, 0) + 1
				var inside: Array = furniture.levels[level].pieces.filter(func(p: Dictionary) -> bool: return room.parts.any(func(part: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p.at, part)))
				var kinds := inside.map(func(p: Dictionary) -> String: return p.kind)
				var all: String = " ".join(kinds)
				var whole := false
				match room.type:
					"living", "family": whole = all.contains("Tv") and all.contains("CouchSeat")
					"dining": whole = all.contains("Table") and (all.contains("Chair") or all.contains("StoolWood"))
					"bedroom", "main_bedroom": whole = all.contains("Bed") and all.contains("Cover") and all.contains("Nightstand")
					"half_bath", "bath", "ensuite": whole = all.contains("Toilet") and all.contains("Sink") and all.contains("Shower") == (room.type != "half_bath")
					"office": whole = all.contains("Desk") and all.contains("Computer") and all.contains("OfficeChair")
					"kitchen": whole = all.contains("Fridge") and all.contains("Stove") and all.contains("WorktopSink")
					"shop": whole = all.contains("SalesCounter") and all.contains("StoreShelf")
					"classroom": whole = all.contains("Desk")
					"meeting": whole = all.contains("Table") and all.contains("Chair")
					"assembly": whole = all.contains("PewSeat") and all.contains("Lectern")
					"foyer": whole = all.contains("Bench") or all.contains("ShoeRack") # the doors may leave no room for both
				for kind in ["Bookshelf", "Island", "Bench", "ShoeRack", "CoffeeTable", "TableRound", "Stool", "FloorLamp", "LampTable", "VaseFloor", "VaseTable", "Dishwasher", "Pantry", "CounterDrawer1", "WallCabinetCorner"]:
					if all.contains(kind):
						extras[kind + " in " + room.type] = extras.get(kind + " in " + room.type, 0) + 1
				furnished[room.type] = furnished.get(room.type, 0) + int(whole)
				if all.contains("Couch"):
					couches[" ".join(kinds.filter(func(k: String) -> bool: return k.begins_with("Couch")))] = true
	for type: String in wanted:
		# Some foyers have a door in every wall.
		check(furnished[type] >= wanted[type] * (0.75 if type == "foyer" else 0.9), "%s: %d of %d have all their furniture" % [type, furnished[type], wanted[type]])
	check(in_walls == 0 and outside == 0 and overlaps == 0, "furniture stands clear of walls and other furniture (%d in walls, %d outside, %d overlap, of %d)" % [in_walls, outside, overlaps, solids])
	check(in_doorways == 0, "and of doorways (%d in one)" % in_doorways)
	check(["Bookshelf in office", "Bookshelf in bedroom", "Bookshelf in living"].all(func(what: String) -> bool: return extras.get(what, 0) > 5) and extras.get("Island in kitchen", 0) > 2, "bookshelves and islands turn up where they may (%s)" % extras)
	check(["Bench in foyer", "ShoeRack in foyer", "CoffeeTable in living", "TableRound in dining", "Stool in bedroom", "FloorLamp in living", "LampTable in living", "VaseFloor in living", "VaseTable in dining"].all(func(what: String) -> bool: return extras.get(what, 0) > 5), "so do benches, shoe racks, coffee tables, round tables, stools, lamps and vases")
	check(at_work.size() == 10 and at_work.values().min() > 3, "lockers, workbenches, vending machines, crates, first-aid cabinets, dressers, wardrobes, safes, trash cans and washing machines turn up too (%s)" % at_work)
	print("     of %d kitchens, %d have a dishwasher, %d a pantry cupboard, %d drawers and %d a corner cabinet" % [wanted.kitchen, extras.get("Dishwasher in kitchen", 0), extras.get("Pantry in kitchen", 0),
			extras.get("CounterDrawer1 in kitchen", 0), extras.get("WallCabinetCorner in kitchen", 0)])
	check(extras.get("Dishwasher in kitchen", 0) > wanted.kitchen * 0.2 and extras.get("Pantry in kitchen", 0) > wanted.kitchen * 0.05 and extras.get("CounterDrawer1 in kitchen", 0) > wanted.kitchen * 0.5, "and dishwashers, pantries and drawers in kitchens")
	# Few kitchens are wide enough for one. The rest get a square table.
	check(extras.get("TableRound in kitchen", 0) > 0, "a round table fits in some kitchens")
	check(vases.size() == FurnitureRules.VASES.size(), "vases come in every color (%d)" % vases.size())
	check(switches >= rooms * 0.9 and bad_switches == 0, "nearly every room has a light switch on the wall by a doorway (%d of %d, %d badly placed)" % [switches, rooms, bad_switches])
	check(paintings.size() == 3 and paintings.values().min() > 20 and badly_hung == 0, "all three paintings hang on walls, away from doorways, where the camera sees them (%s, %d do not)" % [paintings, badly_hung])
	check(rugs.size() == 3 and rugs.values().min() > 20 and rugs_out == 0, "all three rugs lie within bedrooms and living rooms (%s, %d corners outside)" % [rugs, rugs_out])
	check(couches.size() >= 10, "couches come in many shapes (%d)" % couches.size())
	var again := await fixture_world()
	var same := true
	for id in range(0, world.buildings.size(), 97):
		if world.furniture_of(id):
			same = same and str(world.furniture_of(id).levels) == str(again.furniture_of(id).levels)
	check(same, "a house has the same furniture every time with one seed")
	again.begin_run(5)
	var moved := 0
	var houses := 0
	for id in range(0, world.buildings.size(), 97):
		if world.furniture_of(id):
			houses += 1
			moved += int(str(world.furniture_of(id).levels) != str(again.furniture_of(id).levels))
			same = same and str(world.plan_of(id).levels) == str(again.plan_of(id).levels)
	check(moved > houses * 0.9 and same, "and other furniture in the same rooms with another (%d of %d)" % [moved, houses])


## Garages, in houses and apart, and other rooms to keep things in.
func test_storage_furniture() -> void:
	var world := await fixture_world()
	var garages := { true: 0, false: 0 }
	var racks := { true: 0, false: 0 }
	var in_cars := 0
	var in_doorways := 0
	var outside := 0
	for id: int in world.garages:
		var garage: Dictionary = world.garages[id]
		if garages[garage.attached] >= 80:
			continue
		var furniture := world.furniture_of(id)
		if furniture == null:
			continue
		garages[garage.attached] += 1
		var here: Array = furniture.levels[0].pieces.filter(func(piece: Dictionary) -> bool: return piece.kind.begins_with("Rack") and Geometry2D.is_point_in_polygon(piece.at, garage.shape))
		racks[garage.attached] += int(not here.is_empty())
		for solid: Dictionary in furniture.levels[0].solids:
			var outline := Furniture.outline(solid)
			if not Geometry2D.is_point_in_polygon(solid.at, garage.shape):
				continue
			outside += int(not Geometry2D.clip_polygons(outline, garage.shape).is_empty())
			in_cars += int(garage.cars.any(func(car: Dictionary) -> bool: return not Geometry2D.intersect_polygons(car.outline, outline).is_empty()))
			in_doorways += int(furniture.blocks(garage.door_at, 0, garage.door_width / 2.0) and _solid_near(solid, garage.door_at))
	print("     racks in %d of %d garages in houses and %d of %d apart" % [racks[true], garages[true], racks[false], garages[false]])
	check(garages.values().min() > 50 and racks[true] > garages[true] * 0.4 and racks[false] > garages[false] * 0.4, "garages have metal racks, in houses and apart")
	check(in_cars == 0 and in_doorways == 0 and outside == 0, "clear of the cars, the door and the walls (%d, %d, %d)" % [in_cars, in_doorways, outside])

	# Whatever opens is a mesh of its own, and stands where the thing it belongs to does.
	var lone := []
	for piece: String in FurnitureRules.OPENS:
		Furniture.load_parts()
		if not Furniture._parts.has(piece):
			lone.append(piece)
			continue
		var closed: PackedVector3Array = Furniture._parts[piece][0]
		var open: PackedVector3Array = FurnitureRules.opened(piece) * closed
		var reach := func(points: PackedVector3Array) -> float: return Array(points).map(func(p: Vector3) -> float: return -p.z).max()
		# A lid opens upward instead.
		var height := func(points: PackedVector3Array) -> float: return Array(points).map(func(p: Vector3) -> float: return p.y).max()
		if reach.call(open) < reach.call(closed) + 0.15 and height.call(open) < height.call(closed) + 0.15:
			lone.append(piece)
	check(lone.is_empty(), "drawers and doors open towards whoever stands there, all but %s" % [lone])


func test_loot_highlight() -> void:
	print("Yellow highlight on what can be looted")
	Furniture.load_parts()
	Cars.load_parts()
	var known := FurnitureRules.LOOTABLE + FurnitureRules.OPENS.keys()
	check(known.all(func(kind: String) -> bool: return Furniture._parts.has(kind)), "everything that can be looted is a piece there is")
	var is_marked := func(uv2s: PackedVector2Array) -> bool: return Array(uv2s).all(func(mark: Vector2) -> bool: return mark.x >= 1.0 and mark.y >= 1.0)
	check(Furniture._parts.keys().all(func(kind: String) -> bool:
		var part: Array = Furniture._parts[kind]
		return known.has(kind) == (part.size() > 3) and (part.size() == 3 or part[3].size() == part[0].size() and part[4].size() == part[0].size() and is_marked.call(part[3]))), "and only that is marked")

	# A box of 2 by 1 by 1: each of its faces is two triangles.
	var box := BoxMesh.new()
	box.size = Vector3(2, 1, 1)
	var part := StreetObjects.read_part(box)
	var marks := Loot.marks(part)
	var least := func(first: int, at: Vector3) -> float:
		var away := Vector3.ZERO
		for k in 3:
			away += Vector3(marks[0][first + k].x - 1.0, marks[0][first + k].y - 1.0, marks[1][first + k] * Loot.FARTHEST) * at[k]
		return minf(minf(away.x, away.y), away.z)
	var wrong := 0
	for first in range(0, part[0].size(), 3):
		for at: Vector3 in [Vector3(0.8, 0.1, 0.1), Vector3(0.1, 0.8, 0.1), Vector3(0.1, 0.1, 0.8), Vector3(0.05, 0.9, 0.05), Vector3.ONE / 3.0]:
			var spot: Vector3 = part[0][first] * at.x + part[0][first + 1] * at.y + part[0][first + 2] * at.z
			# How far it is from the nearest edges of the box, along the face it is on.
			var gaps := [1.0 - absf(spot.x), 0.5 - absf(spot.y), 0.5 - absf(spot.z)]
			gaps.sort()
			var real: float = gaps[1]
			var told: float = least.call(first, at)
			# In a corner of the shorter side a line may start a little late.
			wrong += int(told < real - 0.001 or (real > 0.12 and absf(told - real) > 0.12))
	check(wrong == 0, "lines run along real edges, and not across a flat face (%d wrong)" % wrong)

	check(Cars.KINDS.keys().all(func(kind: String) -> bool: return Cars._parts.has(kind + "Trunk") and is_marked.call(Cars._parts[kind + "Trunk"][3])), "every kind of car has a trunk to loot")
	var car := Cars.stand("Sedan", Color.WHITE, Vector2.ZERO, Vector2.UP, 0)
	var lucky := _run_with(Containers.key_of("trunk", car.at))
	var arrays := Cars.mesh_of([car, car], null, {}, lucky).surface_get_arrays(0)
	var uv2s: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var lit := Array(uv2s).filter(func(mark: Vector2) -> bool: return mark.x > 0.5).size()
	check(uv2s.size() == arrays[Mesh.ARRAY_VERTEX].size() and lit == Cars._parts.SedanTrunk[0].size() * 2, "and nothing else of it is marked")
	for kind: String in Vehicle.KINDS:
		var vehicle := Vehicle.new(kind, Cars.stand(kind, Color.WHITE, Vector2.ZERO, Vector2.UP, 0), VehicleState.new(1, 1))
		var lid: MeshInstance3D = vehicle._model.get_node("Trunk")
		check(vehicle._wheels.size() == 4 and is_marked.call(lid.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]), "a working %s has one too" % kind)
		vehicle.free()


## The seed of a run in which this container can be looted.
func _run_with(key: String) -> int:
	var run := 0
	while not Containers.is_lootable(key, run):
		run += 1
	return run


## Every piece that is highlighted can be searched, and what it may hold makes sense.
func test_containers() -> void:
	print("What can be searched, and what is in it")
	var ids := Item.all().map(func(item: Item) -> String: return item.id)
	var kinds := LootRules.KINDS
	check(kinds.values().all(func(rule: Dictionary) -> bool: return rule.finds.keys().all(func(id: String) -> bool: return ids.has(id))), "everything to find is an item there is")
	check(kinds.values().all(func(rule: Dictionary) -> bool: return rule.room.x <= 5 and rule.room.y <= 6), "every container fits the panel")
	check(LootRules.FURNITURE.keys().all(func(piece: String) -> bool: return FurnitureRules.lootable(piece) and kinds.has(LootRules.FURNITURE[piece][0])), "every container is highlighted and has rules")
	var luck := same_luck()
	for kind: String in kinds:
		var found := {}
		var full := 0
		for i in 400:
			var room := LootRules.fill(kind, luck)
			full += int(not room.contents.is_empty())
			for item: Item in room.contents.values():
				found[item.id] = found.get(item.id, 0) + 1
		check(found.size() == kinds[kind].finds.size() and full == 400, "%s: never empty, and all of its things turn up %s" % [kind, found])

	var world := await fixture_world()
	var pieces := 0
	var stray := {}
	var keys := {}
	var twice := 0
	var seen := {}
	for id in mini(world.buildings.size(), 250):
		var furniture := world.furniture_of(id)
		for level in furniture.levels.size() if furniture else 0:
			var here := furniture.containers(level)
			for one in here:
				twice += int(keys.has(one.key))
				keys[one.key] = true
				seen[one.kind] = seen.get(one.kind, 0) + 1
			for i in furniture.levels[level].pieces.size():
				var kind: String = furniture.levels[level].pieces[i].kind
				if FurnitureRules.lootable(kind):
					pieces += 1
					if not furniture._container_of[level].has(i):
						stray[kind] = true
	print("     ", seen)
	var chosen := keys.keys().filter(func(key: String) -> bool: return Containers.is_lootable(key, 7))
	var next_run := keys.keys().filter(func(key: String) -> bool: return Containers.is_lootable(key, 8))
	print("     %d of %d can be looted, 1 in %.1f" % [chosen.size(), keys.size(), float(keys.size()) / chosen.size()])
	check(absf(float(keys.size()) / chosen.size() - LootRules.ONE_IN) < 2.0 and chosen != next_run, "about 1 in 15 can be looted, and others in the next run")
	check(pieces > 1000 and stray.is_empty(), "all %d lootable pieces belong to a container %s" % [pieces, stray.keys()])
	check(twice == 0, "no two containers are taken for the same one (%d of %d)" % [twice, keys.size()])

	# A cabinet with doors, before and after it is searched, and once it is empty.
	for id in 250:
		var furniture := world.furniture_of(id)
		var some: Array = furniture.containers(0).filter(func(one: Dictionary) -> bool: return one.kind == "drawers") if furniture else []
		if some.is_empty():
			continue
		var marked := func(searched: Dictionary) -> Array:
			var arrays := furniture.mesh_of(0, searched, _run_with(some[0].key)).surface_get_arrays(0)
			return [Array(arrays[Mesh.ARRAY_TEX_UV2]).filter(func(mark: Vector2) -> bool: return mark.x > 0.5).size(), arrays[Mesh.ARRAY_VERTEX]]
		var before: Array = marked.call({})
		var ajar: Array = marked.call({ some[0].key: false })
		var bare: Array = marked.call({ some[0].key: true })
		check(ajar[0] == before[0] and ajar[1] != before[1], "searched drawers stand open, still highlighted")
		check(bare[0] < before[0] and bare[1] == ajar[1], "and lose the highlight once they are empty")
		break


## A container near the player that takes something large, and a place to stand before it.
func _container_near(town: Town, from: Vector3) -> Array:
	var world := town.world
	for id in world.buildings_near(Rect2(from.x, from.z, 0, 0).grow(40.0)):
		var furniture := world.furniture_of(id) if town.chunks.has(world.owners[id]) else null
		for one in furniture.containers(0) if furniture else []:
			var middle := Vector3(one.at.x, world.ground.floor_of(id), one.at.y)
			for i in 12:
				var spot := middle + Vector3(1.1, 0, 0).rotated(Vector3.UP, i * TAU / 12.0)
				if town.is_free_inside(id, 0, Vector2(spot.x, spot.z), 0.5) \
						and Containers.around(spot, town, []).any(func(near: Dictionary) -> bool: return near.key == one.key):
					return [one, spot]
	return []


func test_searching() -> void:
	print("Searching furniture and trunks")
	var game := await new_game(7, await fixture_world())
	for zombie in game.horde.zombies():
		zombie.free()
	var player: Player = game.player
	var searching: Searching = game.searching
	var bag: Inventory = game.hud.inventory
	var buttons: ActionButtons = game.hud.actions
	var found := _container_near(game.town, player.global_position)
	if found.is_empty():
		check(false, "there is something to search near the start")
		return
	player.global_position = found[1]
	var to: Vector2 = found[0].at - Vector2(player.position.x, player.position.z)
	player.look = Vector2(atan2(-to.x, -to.y), -0.7)
	await frames(12)
	check(buttons.offered.has("search"), "in front of furniture there is a button to search it")
	player.first_person = true
	player.look.x = wrapf(player.look.x + PI, -PI, PI)
	searching._wait = 0
	await frames(2)
	check(searching.nearest.get("key") != found[0].key, "not with the back to it")
	player.look.x = wrapf(player.look.x + PI, -PI, PI)
	searching._wait = 0
	await frames(2)
	check(not searching.nearest.is_empty(), "looking at it again there is")

	var carried := player.belongings
	var key: String = searching.nearest.key
	var room := LootRules.empty(searching.nearest.kind)
	room.pockets = [Rect2i(0, 0, 5, 4)]
	room.stow(Belongings.new_item(load("res://items/canned_beans.tres")))
	room.stow(Belongings.new_item(load("res://items/water_bottle.tres")))
	room.stow(Belongings.new_item(load("res://items/hammer.tres")))
	searching._containers.opened[key] = room
	press_key(KEY_E, true)
	press_key(KEY_E, false)
	await frames(3)
	check(bag.is_open() and paused and carried.found == room, "E opens it, in the inventory")
	check(game.town.world.searched == { key: false }, "it now stands open")
	var cells := bag._slots.keys().filter(func(place: Vector3i) -> bool: return place.x == Belongings.FOUND)
	var panel := Rect2(bag._area.global_position, Vector2(Inventory.LEFT, Inventory.HEIGHT))
	check(cells.size() == 20 and cells.all(func(place: Vector3i) -> bool: return panel.encloses(bag._slots[place].get_global_rect())), "its room is in the left panel")
	check(not cells.any(func(place: Vector3i) -> bool: return bag._slots[place].get_global_rect().intersects(Rect2(bag._area.global_position + Inventory.TAKE_ALL.position, Inventory.TAKE_ALL.size))), "clear of the button")
	check(not carried.has("canned_beans") and carried.save().size() == Belongings.SLOTS and not JSON.stringify(carried.save()).contains("canned_beans"), "what is in it is not the player's yet")

	var middle := func(place: Vector3i) -> Vector2: return bag._slots[place].get_global_rect().get_center()
	var place_of := func(id: String) -> Vector3i:
		for corner in room.contents:
			if room.contents[corner].id == id:
				return Belongings.cell(Belongings.FOUND, corner)
		return Belongings.NOWHERE
	var tap_at := func(at: Vector2) -> void:
		touch(1, at, true)
		touch(1, at, false)
		await frames(2)
	await tap_at.call(middle.call(place_of.call("canned_beans")))
	check(carried.has("canned_beans") and place_of.call("canned_beans") == Belongings.NOWHERE, "a tap takes something")
	var beans: Vector3i = carried.find(carried.all().filter(func(item: Item) -> bool: return item.id == "canned_beans")[0])
	touch(1, middle.call(beans), true)
	drag(1, middle.call(Belongings.cell(Belongings.FOUND, Vector2i(4, 3))))
	touch(1, middle.call(Belongings.cell(Belongings.FOUND, Vector2i(4, 3))), false)
	await frames(2)
	check(not carried.has("canned_beans") and place_of.call("canned_beans") == Belongings.cell(Belongings.FOUND, Vector2i(4, 3)), "and dragging puts it back")
	for i in Belongings.HOTBAR_SLOTS:
		if carried.slots[i] == null:
			carried.slots[i] = Belongings.new_item(load("res://items/pocket_knife.tres") if i < 2 else load("res://items/bandaids.tres"))
	carried.slots[Belongings.slot_for("pants")] = null
	bag.refresh()
	await tap_at.call(middle.call(place_of.call("hammer")))
	check(place_of.call("hammer") != Belongings.NOWHERE and bag._words.text.contains("no room"), "without room it stays there, and the player is told")
	carried.slots[Belongings.slot_for("pants")] = Belongings.new_item(load("res://gear/jeans.tres"))
	carried.slots[Belongings.slot_for("backpack")] = Belongings.new_item(load("res://gear/backpack.tres"))
	bag.refresh()
	await tap_at.call(bag._area.global_position + Inventory.TAKE_ALL.get_center())
	check(room.contents.is_empty() and carried.has("hammer") and carried.has("water_bottle") and carried.has("canned_beans"), "one button takes all of it")
	check(game.town.world.searched == { key: true }, "it is empty now, and not highlighted")
	press_key(KEY_E, true)
	press_key(KEY_E, false)
	await frames(3)
	check(not bag.is_open() and not paused and carried.found == null and searching.opened.is_empty(), "E shuts it")
	bag.open()
	check(not bag._slots.keys().any(func(place: Vector3i) -> bool: return place.x == Belongings.FOUND) and bag._body.visible, "the inventory by itself shows the body as before")
	bag.close()

	# A car that broke down, and one that works.
	var wrecks: Array = game.town.world.cars_near(Rect2(player.position.x, player.position.z, 0, 0).grow(400.0)).filter(func(car: Dictionary) -> bool: return game.town.world.building_at(car.at) < 0)
	var to_loot := func(car: Dictionary) -> bool: return Containers.is_lootable(Containers.key_of("trunk", car.at), game.town.world.run_seed)
	var behind_it := func(car: Dictionary) -> Vector2:
		var back := Containers._back_of(car.kind, car.at, car.turn)
		return back + (back - car.at).normalized() * 0.8
	var opens := func(car: Dictionary) -> bool:
		var at: Vector2 = behind_it.call(car)
		return Containers.around(Vector3(at.x, game.town.world.ground.at(at), at.y), game.town, []).any(func(one: Dictionary) -> bool: return one.get("car") == car)
	var some: Array = wrecks.filter(to_loot)
	check(not some.is_empty() and some.size() < wrecks.size() / 5, "few cars on the street can be looted (%d of %d)" % [some.size(), wrecks.size()])
	check(some.all(opens), "their trunks can be searched from behind them")
	check(not wrecks.any(func(car: Dictionary) -> bool: return not to_loot.call(car) and opens.call(car)), "and those of the others cannot")
	var wreck: Dictionary = some[0]
	var stand: Vector2 = behind_it.call(wreck)
	var front: Vector2 = wreck.at * 2.0 - stand
	check(not Containers.around(Vector3(front.x, game.town.world.ground.at(front), front.y), game.town, []).any(func(one: Dictionary) -> bool: return one.get("car") == wreck), "but not from its front")
	var lock := 1
	while not Containers.is_lootable("vehicle %d" % lock, game.town.world.run_seed):
		lock += 1
	var car := Vehicle.new("Sedan", Cars.stand("Sedan", Color.WHITE, Vector2(5, 5), Vector2.UP, 0), VehicleState.new(2, lock))
	game.vehicles._add(car)
	var at_back := Containers._trunk_of(car) + car.global_basis.z * 0.8
	at_back.y = car.global_position.y
	var has_trunk := func() -> bool: return Containers.around(at_back, game.town, game.vehicles.all).any(func(one: Dictionary) -> bool: return one.has("vehicle"))
	check(not has_trunk.call(), "the trunk of a locked car is shut")
	car.state.unlock()
	check(has_trunk.call(), "and can be searched once its lock is picked")
	game.free()


func test_served_searching() -> void:
	print("The game server decides what is found")
	var server := await _new_server()
	var game := await _new_online_game(server)
	var player: Player = game.player
	var searching: Searching = game.searching
	var bag: Inventory = game.hud.inventory
	check(await wait_until(func() -> bool: return server.guests.size() == 1 and server.guests[0].body != null and server.town.is_built(player.global_position)), "the player is in")
	var guest: GameServer.Guest = server.guests[0]
	var me := guest.me
	var same := func() -> bool: return JSON.stringify(me.belongings.save()) == JSON.stringify(player.belongings.save())
	var found := _container_near(game.town, player.global_position)
	if found.is_empty():
		check(false, "there is something to search near the start")
		return
	var spot: Vector3 = found[1]
	guest.pose.at = spot
	guest.body.global_position = spot
	player.global_position = spot
	check(await wait_until(func() -> bool: return server.town.chunks.has(server.town.world.owners[server.town.building_at(spot)])), "the server has the building")
	var container: Dictionary = Containers.around(spot, game.town, []).filter(func(one: Dictionary) -> bool: return one.key == found[0].key)[0]
	var room := LootRules.empty(container.kind)
	room.pockets = [Rect2i(0, 0, 3, 2)]
	for id: String in ["canned_beans", "bandaids", "lock_pick"]:
		room.stow(Belongings.new_item(load("res://items/%s.tres" % id)))
	server.loot.containers.opened[container.key] = room
	searching.search(container)
	check(await wait_until(bag.is_open), "the server lets them open it")
	var theirs := func() -> Array: return player.belongings.found.contents.values().map(func(item: Item) -> String: return item.id) if player.belongings.found else []
	check(theirs.call() == ["canned_beans", "bandaids", "lock_pick"] and me.belongings.found == room, "and says what is in it")
	check(await wait_until(func() -> bool: return game.town.world.searched.get(container.key) == false), "it stands open for everyone")

	# A friend opens the same one. Their phone is only its connection.
	var friend := WebSocketPeer.new()
	friend.inbound_buffer_size = 1 << 18
	friend.connect_to_url("ws://127.0.0.1:%d" % server.port)
	await wait_until(func() -> bool: friend.poll(); return friend.get_ready_state() == WebSocketPeer.STATE_OPEN)
	friend.send(Wire.json(Wire.FromPhone.HELLO, { "build": Wire.build(), "key": "a friend's own key" }))
	friend.send(Wire.json(Wire.FromPhone.START, { "condition": player.vitals(), "carries": Belongings.new().save(), "hand": 0 }))
	var pose := Wire.Pose.new()
	pose.at = spot
	friend.send(Wire.moved(0, Time.get_ticks_msec(), 0, pose))
	var heard := {}
	var listen := func() -> void:
		friend.poll()
		while friend.get_available_packet_count() > 0:
			var message := friend.get_packet()
			if message[0] in [Wire.FromServer.FOUND, Wire.FromServer.SEARCHED, Wire.FromServer.CARRIED]:
				heard[int(message[0])] = Wire.read_json(message)
	check(await wait_until(func() -> bool: listen.call(); return heard.has(Wire.FromServer.SEARCHED) and server.guests.size() == 2 and server.guests[1].pose != null), "someone who joins hears what was searched")
	friend.send(Wire.json(Wire.FromPhone.SEARCH, { "kind": container.kind, "at": Wire.list(container.at), "count": 1 }))
	check(await wait_until(func() -> bool: listen.call(); return heard.has(Wire.FromServer.FOUND)) and heard[Wire.FromServer.FOUND].get("holds", []).size() == 3, "a friend can open the same one")
	var from := func(id: String) -> Vector3i: return Belongings.cell(Belongings.FOUND, player.belongings.found.contents.keys().filter(func(corner: Vector2i) -> bool: return player.belongings.found.contents[corner].id == id)[0])
	heard.clear()
	bag._take([from.call("canned_beans")])
	check(player.belongings.has("canned_beans") and await wait_until(func() -> bool: listen.call(); return me.belongings.has("canned_beans") and heard.has(Wire.FromServer.FOUND)) and me.version == 0 and same.call(), "taking something works at once, and the server agrees")
	check(heard[Wire.FromServer.FOUND].holds.size() == 2, "the friend sees it go")
	var other: ServerPlayer = server.guests[1].me
	var pick: Vector3i = from.call("lock_pick")
	friend.send(Wire.json(Wire.FromPhone.ACT, { "do": "take", "from": [pick.x, pick.y, pick.z], "version": 0 }))
	await frames(10)
	check(not other.belongings.has("lock_pick"), "what they did before they knew does not count")
	friend.send(Wire.json(Wire.FromPhone.ACT, { "do": "take", "from": [pick.x, pick.y, pick.z], "version": other.version }))
	check(await wait_until(func() -> bool: return theirs.call() == ["bandaids"]) and other.belongings.has("lock_pick") and bag.is_open(), "what they take now goes from the player's panel")
	check(same.call(), "and nobody has it twice")

	# The server puts right a phone that is wrong about what is there.
	player.belongings.found.stow(Belongings.new_item(load("res://items/canned_beans.tres")))
	bag._take([from.call("canned_beans")])
	check(await wait_until(func() -> bool: return player.belongings.all().filter(func(item: Item) -> bool: return item.id == "canned_beans").size() == 1 and theirs.call() == ["bandaids"] and same.call()), "what is not in it cannot be taken")
	bag._take([from.call("bandaids")])
	check(await wait_until(func() -> bool: return game.town.world.searched.get(container.key) == true) and same.call(), "the last thing goes, and it is not highlighted any more")
	bag.close()
	check(await wait_until(func() -> bool: return me.belongings.found == null), "shut here is shut there")

	heard.clear()
	var far := spot + Vector3(12, 0, 0)
	server.guests[1].pose.at = far
	friend.send(Wire.json(Wire.FromPhone.ACT, { "do": "turn", "from": [Belongings.FOUND, 0, 0], "version": other.version }))
	check(await wait_until(func() -> bool: return other.belongings.found == null), "walking away shuts it")
	friend.send(Wire.json(Wire.FromPhone.SEARCH, { "kind": container.kind, "at": Wire.list(container.at), "count": 2 }))
	check(await wait_until(func() -> bool: listen.call(); return heard.get(Wire.FromServer.FOUND, {}).has("refused")) and other.belongings.found == null, "and from there it does not open")
	for nonsense: Dictionary in [{ "kind": 3, "at": "here", "count": 1 }, { "kind": "trunk", "count": "x" }, { "at": [1, 2], "kind": [], "count": 2 }]:
		friend.send(Wire.json(Wire.FromPhone.SEARCH, nonsense))
	await frames(10)
	check(server.guests.size() == 2, "nonsense does no harm")
	game.link.close()
	game._go_alone()
	check(searching.link == null and searching._containers.is_empty(container.key), "someone who plays on alone finds it still empty")
	game.free()
	server.get_parent().free()


func test_church_furniture() -> void:
	print("Churches have pews that face a lectern and a cross")
	var world := await fixture_world()
	var churches := 0
	var seated := 0
	var crosses := 0
	var behind := 0
	var backwards := 0
	var badly_hung := 0
	var in_walls := 0
	var cut_off := 0
	var slowest := 0
	for id in range(3, world.buildings.size(), 5):
		var area := WorldMap._area(world.buildings[id]) / (WorldMap.SCALE * WorldMap.SCALE)
		if area < 150.0 or not world.has_door(id):
			continue
		var plan := HousePlan.new(world.buildings[id], world.walls_of(id), 1, id, "church")
		while not plan.work():
			pass
		if plan.failed():
			continue
		churches += 1
		var walls: Array = plan.levels[0].walls + (world.walls_of(id) as Array)
		var furniture := Furniture.new(plan, [walls], [[]], id)
		var done := false
		while not done:
			var before := Time.get_ticks_usec()
			done = furniture.work()
			slowest = maxi(slowest, Time.get_ticks_usec() - before)
		var pieces: Array = furniture.levels[0].pieces
		var ends := pieces.filter(func(p: Dictionary) -> bool: return p.kind == "PewEnd")
		var stands := pieces.filter(func(p: Dictionary) -> bool: return p.kind == "Lectern")
		if ends.size() < 8 or stands.size() != 1:
			continue
		seated += 1
		var stand: Dictionary = stands[0]
		var out := Vector2(0, -1).rotated(-stand.turn)
		backwards += int(ends.any(func(p: Dictionary) -> bool: return Vector2(0, -1).rotated(-p.turn).dot(-out) < 0.99 or (p.at - stand.at).dot(out) < 1.0))
		behind += int((world.front_door(id) - stand.at).dot(out) > 2.0)
		for cross: Dictionary in pieces.filter(func(p: Dictionary) -> bool: return p.kind == "Cross"):
			crosses += 1
			var side := out.orthogonal() * 0.44 * Furniture.SIZE
			var back: Vector2 = cross.at - out * MapChunk.WALL_THICKNESS / 2.0
			for end: Vector2 in [back - side, back + side]:
				badly_hung += int(not walls.any(func(wall: Dictionary) -> bool: return MapChunk.wall_pieces(wall).any(func(piece: Dictionary) -> bool:
					return not piece.lintel and Geometry2D.get_closest_point_to_segment(end, piece.a, piece.b).distance_to(end) < 0.05)))
		var solid_walls := []
		for wall: Dictionary in walls:
			solid_walls.append_array(MapChunk.wall_pieces(wall).filter(func(piece: Dictionary) -> bool: return not piece.lintel))
		for solid: Dictionary in furniture.levels[0].solids:
			var outline := Furniture.outline(solid)
			in_walls += int(solid_walls.any(func(piece: Dictionary) -> bool: return not Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([piece.a, piece.b]), outline).is_empty()))
		if seated % 9 == 1:
			cut_off += _pews_cut_off(plan, furniture, world.front_door(id), ends)
	check(churches >= 40 and seated >= churches * 0.9, "churches have a lectern and pews (%d of %d)" % [seated, churches])
	check(crosses >= seated * 0.9 and badly_hung == 0, "and a cross on a wall, clear of doorways (%d of %d, %d badly hung)" % [crosses, seated, badly_hung])
	check(backwards == 0 and behind >= seated * 0.75, "every pew faces the lectern, and most have the front door behind them (%d of %d)" % [behind, seated])
	check(in_walls == 0 and cut_off == 0, "none stand in a wall, and people can walk up to every pew (%d and %d)" % [in_walls, cut_off])
	for thing in ModelLibrary.things().filter(func(t: Dictionary) -> bool: return t.id in ["pew", "lectern", "wall_cross"]):
		var holes := _holes_in(ModelLibrary.pieces_of(thing, { "length": "2", "cushion": "yes", "books": "yes", "things": "yes" }))
		check(holes == 0, "nobody can see inside the %s or through it (%d of the views do)" % [thing.name.to_lower(), holes])
	print("  slowest step of furnishing a church: %.1f ms" % (slowest / 1000.0))


## How many looks at a thing from all round it, from near the floor to above it, meet the
## inside of a face first, or go right through between its foot and its top.
func _holes_in(pieces: Array) -> int:
	var points := PackedVector3Array()
	for piece: Dictionary in pieces:
		var place := Transform3D(Basis(Vector3.UP, piece.turn), piece.at)
		for surface: Dictionary in ModelLibrary.surfaces(piece.source, piece.mesh):
			points.append_array(place * (surface.vertices as PackedVector3Array))
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	var holes := 0
	var rng := same_luck()
	for i in 1500:
		var at := box.position + box.size * Vector3(rng.randf(), rng.randf(), rng.randf())
		var from := Vector3(0, box.position.y + rng.randf_range(0.3, 3.0), -4).rotated(Vector3.UP, rng.randf() * TAU)
		var out := (from - at).normalized()
		var nearest := INF
		var inside := false
		for n in range(0, points.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(from, -out, points[n], points[n + 1], points[n + 2])
			if hit is Vector3 and hit.y > 0.02 and from.distance_to(hit) < nearest:
				nearest = from.distance_to(hit)
				inside = (points[n + 2] - points[n]).cross(points[n + 1] - points[n]).dot(out) < 0.0
		holes += int(inside)
	# Straight through the middle, from the front.
	for i in range(1, 20):
		var from := Vector3(0.05, box.size.y * 0.8 * i / 20.0 + box.position.y, -4)
		var met := false
		for n in range(0, points.size(), 3):
			met = met or Geometry3D.ray_intersects_triangle(from, Vector3.BACK, points[n], points[n + 1], points[n + 2]) is Vector3
		holes += int(not met and from.y > 0.15)
	return holes


## How many pews nobody can sit down on, coming from the front door through the main room.
func _pews_cut_off(plan: HousePlan, furniture: Furniture, door: Vector2, ends: Array) -> int:
	const STEP := 0.1
	var room: Dictionary = plan.levels[0].rooms.filter(func(r: Dictionary) -> bool: return r.type == "assembly")[0]
	var open := {}
	var seen := {}
	var queue: Array[Vector2i] = []
	for part: PackedVector2Array in room.parts:
		for shape in Geometry2D.offset_polygon(part, -MapChunk.AGENT_RADIUS - MapChunk.WALL_THICKNESS / 2.0):
			var box := WorldMap._bounds_of(shape)
			for y in range(floori(box.position.y / STEP), ceili(box.end.y / STEP) + 1):
				for x in range(floori(box.position.x / STEP), ceili(box.end.x / STEP) + 1):
					var spot := Vector2(x, y) * STEP
					if Geometry2D.is_point_in_polygon(spot, shape) and not furniture.blocks(spot, 0, MapChunk.AGENT_RADIUS):
						open[Vector2i(x, y)] = true
	for cell: Vector2i in open:
		if queue.is_empty() or (Vector2(cell) * STEP).distance_to(door) < (Vector2(queue[0]) * STEP).distance_to(door):
			queue = [cell]
	seen[queue[0]] = true
	while not queue.is_empty():
		var here: Vector2i = queue.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if open.has(here + way) and not seen.has(here + way):
				seen[here + way] = true
				queue.append(here + way)
	return ends.filter(func(end: Dictionary) -> bool:
		var ahead := Vector2(0, -1).rotated(-end.turn)
		var before: Vector2 = end.at + ahead * (Furniture.PEW_DEPTH * Furniture.SIZE / 2.0 + MapChunk.AGENT_RADIUS + 0.12)
		return not seen.keys().any(func(cell: Vector2i) -> bool: return (Vector2(cell) * STEP).distance_to(before) < 0.15)).size()


static func _solid_near(solid: Dictionary, spot: Vector2) -> bool:
	return ((spot - solid.at).rotated(solid.turn).abs() - solid.half).max(Vector2.ZERO).length() < MapChunk.AGENT_RADIUS


## Looks at places along a building's outer walls where the roof is well above them,
## as it is over a gable: how many have no wall under the roof, and how many there are.
func _gables(world: WorldMap, id: int, roofs: MeshBuilder, walls: MeshBuilder) -> Vector2i:
	var found := Vector2i.ZERO
	for top in world.tops_of(id):
		if not top.above.is_empty():
			continue
		var wall_top: float = top.level * HousePlan.FLOOR_HEIGHT + MapChunk.WALL_HEIGHT
		var outline: PackedVector2Array = top.outline
		for i in outline.size():
			var length := outline[i - 1].distance_to(outline[i])
			var out := (outline[i] - outline[i - 1]).orthogonal().normalized() * 0.6
			for k in int(length):
				var at := outline[i - 1].lerp(outline[i], (k + 0.5) / length)
				var roof := wall_top
				for t in range(0, roofs.vertices.size(), 3):
					var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(at.x, 50.0, at.y), Vector3.DOWN, roofs.vertices[t], roofs.vertices[t + 1], roofs.vertices[t + 2])
					if hit:
						roof = maxf(roof, hit.y)
				if roof < wall_top + 0.7:
					continue
				found.y += 1
				var spot := Vector3(at.x, lerpf(wall_top, roof, 0.6), at.y)
				var across := Vector3(out.x, 0.0, out.y)
				var closed := false
				for t in range(0, walls.vertices.size(), 3):
					if Geometry3D.segment_intersects_triangle(spot - across, spot + across, walls.vertices[t], walls.vertices[t + 1], walls.vertices[t + 2]):
						closed = true
						break
				found.x += int(not closed)
	return found


## Roofs cover every building, follow its shape and get out of the way inside.
func test_roofs() -> void:
	var world := await fixture_world()
	var houses := 0
	var plain := 0
	var bare := 0
	var outside := 0
	var highest := 0.0
	var facing_down := 0
	var north := 0
	var gables := Vector2i.ZERO
	# Every ninth, and one whose walls are crooked.
	for id: int in range(0, world.buildings.size(), 9) + [26]:
		var maker := RoofMaker.new(world, id)
		var roofs := MeshBuilder.new()
		var walls := MeshBuilder.new()
		maker.draw(roofs, walls)
		if maker.cover != RoofMaker.Cover.GRAVEL:
			gables += _gables(world, id, roofs, walls)
		var outline := world.buildings[id]
		var spots := PackedVector2Array()
		for v in roofs.vertices:
			spots.append(Vector2(v.x, v.z))
			highest = maxf(highest, v.y)
			outside += int(not Geometry2D.is_point_in_polygon(spots[-1], outline) and WorldMap._distance_to_outline(spots[-1], outline) > 1.2)
		# Places inside that no slope is over.
		var box := world.bounds[id]
		for x in 6:
			for y in 6:
				var spot := box.position + box.size * (Vector2(x, y) + Vector2.ONE / 2.0) / 6.0
				if not Geometry2D.is_point_in_polygon(spot, outline):
					continue
				var covered := false
				for i in range(0, spots.size(), 3):
					# Two places, because one can fall right between two triangles.
					if Geometry2D.point_is_inside_triangle(spot, spots[i], spots[i + 1], spots[i + 2]) \
							or Geometry2D.point_is_inside_triangle(spot + Vector2(0.011, 0.017), spots[i], spots[i + 1], spots[i + 2]):
						covered = true
						break
				bare += int(not covered)
		for i in range(0, spots.size(), 3):
			var turned := (spots[i + 1] - spots[i]).cross(spots[i + 2] - spots[i])
			facing_down += int(roofs.normals[i].y > 0.1 and turned < -0.001)
		for block in maker.blocks:
			for end in 2:
				var out := Vector2.ZERO
				out[block.along] = 1.0 if end else -1.0
				north += int(block.ends[end] == RoofMaker.End.GABLE and block.lean == 0 and maker._to_world.basis_xform(out).y < -RoofMaker.NORTH)
		if world.kind_of(id) == "house":
			houses += 1
			plain += int(maker.blocks.size() < 2)
	check(houses > 80 and plain < houses * 0.1, "nearly every house's roof has a turn (%d of %d have none)" % [plain, houses])
	check(bare == 0, "no roof has a hole (%d)" % bare)
	check(gables.y > 500 and gables.x < gables.y * 0.01, "walls close every gable (%d of %d places are open)" % [gables.x, gables.y])
	check(outside == 0, "none sticks out far past its walls (%d corners)" % outside)
	check(highest < RoofMaker.HIGHEST + 0.2, "they stay well below the camera (%.1f m)" % highest)
	check(facing_down == 0, "the moon lights them (%d triangles face down)" % facing_down)
	check(north == 0, "no gable stands where it would hide the player (%d)" % north)

	# An L gets two ridges, with the wing's ending at the main one.
	var corner := PackedVector2Array([Vector2(0, 0), Vector2(40, 0), Vector2(40, 18), Vector2(14, 18), Vector2(14, 36), Vector2(0, 36)])
	var found := RoofMaker.rectangles(corner)
	check(found.size() == 2 and found[0].rect.is_equal_approx(Rect2(0, 0, 40, 18)) and found[1].rect.is_equal_approx(Rect2(0, 0, 14, 36)), "an L is made of two blocks")

	var game := await new_game(7, world)
	var town: Town = game.town
	var id := -1
	for other in world.buildings_near(Rect2(Vector2(game.player.global_position.x, game.player.global_position.z), Vector2.ZERO).grow(90.0)):
		if world.is_house(other) and world.plan_of(other):
			id = other
			break
	await town.build_around(world.bounds[id].get_center())
	check(town.chunks[world.owners[id]].has_node("Roofs"), "the game draws them")
	keep_one_zombie(game).set_physics_process(false)
	game.player.global_position = town.point_inside(same_luck(), id)
	game.player.reset_physics_interpolation()
	await frames(40)
	check(town.roofs_material.get_shader_parameter("reveal") == 1.0 and town.roofs_material.get_shader_parameter("active_building") == float(id), "and takes the roof off the house the player is in")
	game.free()


func test_furnished_house() -> void:
	var world := await fixture_world()
	var game := await new_game(7, world)
	var town: Town = game.town
	var player: Player = game.player
	var start := Vector2(player.global_position.x, player.global_position.z)
	var id := -1
	for other in world.buildings_near(Rect2(start, Vector2.ZERO).grow(90.0)):
		var found := world.plan_of(other)
		if found and found.levels.size() > 1 and not world.furniture_of(other).levels[1].solids.is_empty() and not world.furniture_of(other).levels[0].solids.is_empty():
			id = other
			break
	var furniture := world.furniture_of(id)
	check(town._furniture.all(func(drawn: MeshInstance3D) -> bool: return drawn.mesh == null), "outdoors no furniture is drawn, because roofs hide it")
	var zombie := keep_one_zombie(game)
	zombie.set_physics_process(false)
	player.max_health = 1.0e6
	player.health = 1.0e6
	# Both close by, or the house and the zombie can be taken away while the test waits.
	var corner := world.bounds[id].end + Vector2.ONE * 2.0
	player.global_position = Vector3(corner.x, 0, corner.y)
	zombie.global_position = player.global_position
	await town.build_around(world.bounds[id].get_center())
	check(world.floors_seen(id) == 2 and town.floors_material.get_shader_parameter("active_building") != float(id), "it stays closed while the player is outside")
	zombie.global_position = town.point_inside(same_luck(), id, 1)
	await frames(10)
	check(not zombie.visible, "and a zombie up there does not show")
	game.horde.spawn(zombie.global_position, RandomNumberGenerator.new())
	var newcomer: Zombie = get_nodes_in_group("zombies")[-1]
	check(not newcomer.visible, "not even in the frame it appears")
	newcomer.free()
	zombie.global_position = Vector3(999, 0, 999)
	for level: int in [0, 1]:
		var solid: Dictionary = furniture.levels[level].solids[0]
		var rng := RandomNumberGenerator.new()
		rng.seed = 11 + level
		var from := town.point_inside(rng, id, level)
		player.global_position = from
		await frames(40)
		check(town._furniture[level].visible and town._furniture[level].mesh != null and (level == 1 or not town._furniture[1].visible and not town._rugs[1].visible), "on floor %d its furniture shows, and nothing from above" % (level + 1))
		# Straight at something solid, from right beside it.
		var ahead := Vector2.ZERO
		for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var beside: Vector2 = solid.at + (way * (solid.half + Vector2.ONE * 0.8)).rotated(-solid.turn)
			if not furniture.blocks(beside, level, 0.6) and not town.near_wall(id, beside, 0.6, level):
				ahead = (solid.at - beside).normalized()
				player.global_position = Vector3(beside.x, level * HousePlan.FLOOR_HEIGHT, beside.y)
				break
		player.touch_mode = true
		player.move_stick = ahead
		await frames(60)
		player.move_stick = Vector2.ZERO
		check(ahead != Vector2.ZERO and not furniture.blocks(Vector2(player.global_position.x, player.global_position.z), level, 0.1), "the player cannot walk through it")
		var missed := 0
		var spots := 0
		var through := 0
		for i in 40:
			var a := town.point_inside(rng, id, level)
			var b := town.point_inside(rng, id, level)
			if not a.is_finite() or not b.is_finite():
				continue
			spots += 1
			missed += int(furniture.blocks(Vector2(a.x, a.z), level, 0.5))
			var path := town.find_path(a, b)
			missed += int(path.is_empty() or path[-1].distance_to(Vector2(b.x, b.z)) > 0.6)
			for n in range(1, path.size()):
				for step in 8:
					through += int(furniture.blocks(path[n - 1].lerp(path[n], step / 8.0), level, 0.3))
		check(spots > 30 and missed == 0 and through == 0, "zombies can get anywhere on it, around the furniture (%d of %d missed, %d through)" % [missed, spots, through])
	# Halls and rooms cross from one chunk into the next, so their navmeshes must
	# share every edge, or a house is cut in two.
	var edges := 0
	var unmatched := 0
	for at: Vector2i in town.chunks:
		for axis in 2:
			var other := at + (Vector2i.RIGHT if axis == 0 else Vector2i.DOWN)
			if town.chunks.has(other):
				var line := WorldMap.chunk_rect(other).position[axis]
				var here := _seam_edges(town.chunks[at], axis, line)
				var there := _seam_edges(town.chunks[other], axis, line)
				edges += here.size()
				unmatched += here.filter(func(edge: Vector2) -> bool: return not there.has(edge)).size()
	check(edges > 50 and unmatched == 0, "navmeshes of neighbouring chunks join everywhere (%d of %d edges do not)" % [unmatched, edges])
	game.free()


## The navmesh edges of a chunk that lie on one of its sides, as (from, to).
static func _seam_edges(chunk: MapChunk, axis: int, line: float) -> Array:
	var found := []
	var vertices := chunk.nav_polygon.get_vertices()
	for i in chunk.nav_polygon.get_polygon_count():
		var corners := chunk.nav_polygon.get_polygon(i)
		for k in corners.size():
			var a := vertices[corners[k - 1]]
			var b := vertices[corners[k]]
			# Slivers do not matter: nobody needs to cross exactly there.
			if a[axis] == line and b[axis] == line and a.distance_to(b) > 0.3:
				found.append(Vector2(minf(a[1 - axis], b[1 - axis]), maxf(a[1 - axis], b[1 - axis])))
	return found


## Whether there is floor to stand on at both sides of an edge that _seam_edges() found. A
## nook between furniture can end right behind it, and nobody needs to go there.
static func _goes_on(world: WorldMap, axis: int, line: float, edge: Vector2) -> bool:
	for side: float in [-0.15, 0.15]:
		var spot := Vector2.ONE * (edge.x + edge.y) / 2.0
		spot[axis] = line + side
		for id in world.buildings_near(Rect2(spot, Vector2.ZERO).grow(1.0)):
			if world.furniture_of(id) and world.furniture_of(id).blocks(spot, 0, MapChunk.AGENT_RADIUS):
				return false
			for wall in world.walls_on(id, 0):
				if MapChunk.wall_pieces(wall).any(func(piece: Dictionary) -> bool:
					return not piece.lintel and Geometry2D.get_closest_point_to_segment(spot, piece.a, piece.b).distance_to(spot) < MapChunk.WALL_THICKNESS / 2.0 + MapChunk.AGENT_RADIUS):
					return false
	return true


## Godot failed to bake these squares at the first try, which left zombies there
## without paths.
func test_no_empty_navmesh() -> void:
	var world := await fixture_world()
	world.begin_run(7)
	var town: Town = load("res://map/town.gd").new()
	root.add_child(town)
	for at: Vector2i in [Vector2i(-30, 1), Vector2i(-22, 9), Vector2i(-22, 10), Vector2i(-5, 8)]:
		var piece := MapChunk.new()
		piece.build(world, at, town._materials, town.nav_maps)
		check(piece.nav_polygon.get_polygon_count() > 10, "zombies have paths on square %s" % at)
		# It is baked in parts, and every edge between two of them must be there from both sides.
		var inner := 0
		var single := 0
		for along in 2:
			var found := _seam_edges(piece, along, WorldMap.chunk_rect(at).get_center()[along])
			inner += found.size()
			single += found.filter(func(edge: Vector2) -> bool: return found.count(edge) != 2 and _goes_on(world, along, WorldMap.chunk_rect(at).get_center()[along], edge)).size()
		check(inner > 0 and single == 0, "and its parts join (%d of %d edges do not)" % [single, inner])
		var edges := 0
		var unmatched := 0
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var other := MapChunk.new()
			other.build(world, at + way, town._materials, town.nav_maps)
			var axis := 0 if way.x else 1
			var line := WorldMap.chunk_rect(at + way.max(Vector2i.ZERO)).position[axis]
			MapChunk.join(piece, other, axis, line)
			var here := _seam_edges(piece, axis, line)
			var there := _seam_edges(other, axis, line)
			edges += here.size()
			unmatched += here.filter(func(edge: Vector2) -> bool: return not there.has(edge)).size()
			other.release_navigation()
			other.free()
		check(edges > 0 and unmatched == 0, "and can walk on to the squares around it (%d of %d edges do not join)" % [unmatched, edges])
		piece.release_navigation()
		piece.free()
	town.free()


func test_stairs() -> void:
	var world := await fixture_world()
	var game := await new_game(7, world)
	var town: Town = game.town
	var player: Player = game.player
	var here := Vector2(player.global_position.x, player.global_position.z)
	var id := -1
	for other in world.buildings_near(Rect2(here, Vector2.ZERO).grow(90.0)):
		var found := world.plan_of(other)
		if found and found.levels.size() > 1 and (id < 0 or world.bounds[other].get_center().distance_to(here) < world.bounds[id].get_center().distance_to(here)):
			id = other
	var plan := world.plan_of(id)
	var flight := plan.flight_from(0)
	var zombie := keep_one_zombie(game)
	zombie.set_physics_process(false)
	zombie.global_position = Vector3(999, 0, 999)
	var foot := HousePlan.stairs_end(flight, false)
	var top := HousePlan.stairs_end(flight, true)
	var up: Vector2 = flight.run.normalized()
	player.max_health = 1.0e6
	player.health = 1.0e6
	player.global_position = Vector3(foot.x, 0, foot.y)
	await town.build_around(foot)
	await frames(40)
	check(town.active_building == id and town.active_level == 0, "at the foot of the stairs, the ground floor shows")
	player.touch_mode = true
	player.move_stick = up
	var highest_step := 0.0
	var before := 0.0
	for i in 100:
		await physics_frame
		highest_step = maxf(highest_step, absf(player.global_position.y - before))
		before = player.global_position.y
		if Vector2(player.global_position.x, player.global_position.z).distance_to(top) < 0.4:
			break
	player.move_stick = Vector2.ZERO
	await frames(30)
	check(is_equal_approx(player.global_position.y, HousePlan.FLOOR_HEIGHT), "walking up the stairs leads to the next floor")
	check(highest_step < 0.2, "smoothly (%.2f m a step at most)" % highest_step)
	check(town.active_level == 1 and town.walls_material.get_shader_parameter("level") == 1.0, "and that floor shows")

	# From up here, walking about never leads off the floor or into the stairwell.
	var fell := false
	for i in 16:
		player.move_stick = Vector2.from_angle(TAU * i / 16.0)
		if absf(angle_difference(player.move_stick.angle(), (-up).angle())) < 1.6:
			continue
		await frames(25)
		fell = fell or player.global_position.y < HousePlan.FLOOR_HEIGHT - 0.01
	player.move_stick = Vector2.ZERO
	check(not fell and plan.room_at(Vector2(player.global_position.x, player.global_position.z), 1).get("type", "") != "", "walls and railings keep the player upstairs")

	# Zombies: every upstairs room is within reach, in and out.
	var outside := world.start_near(here)
	var street := Vector3(outside.x, 0, outside.y)
	var missed := 0
	var rooms: Array = plan.levels[1].rooms.filter(func(r: Dictionary) -> bool: return r.type != "stairs")
	for room: Dictionary in rooms:
		var biggest: PackedVector2Array = room.parts[0]
		for part: PackedVector2Array in room.parts:
			if WorldMap._area(part) > WorldMap._area(biggest):
				biggest = part
		var middle := WorldMap._middle(biggest)
		var spot := Vector3(middle.x, HousePlan.FLOOR_HEIGHT, middle.y)
		if not reachable(town, street, spot) or not reachable(town, spot, street):
			missed += 1
	check(missed == 0, "zombies can get to every upstairs room (%d of %d missed)" % [missed, rooms.size()])
	player.global_position = Vector3(top.x, HousePlan.FLOOR_HEIGHT, top.y)
	zombie.global_position = Vector3(top.x, 0, top.y) + Vector3(up.x, 0, up.y) * 0.2
	zombie.set_physics_process(true)
	await frames(30)
	check(zombie.state == Zombie.State.IDLE and not zombie.visible, "a zombie right below does not see the player through the floor, nor the other way round")
	zombie.global_position = street
	zombie.speed = 5.0
	zombie.alert()
	var health := player.health
	await frames(60 * 25)
	check(player.health < health and zombie.global_position.y > 2.0, "an awake one comes in from the street and up the stairs")
	# It is shot on the stairs, though the gun is held level.
	zombie.set_physics_process(false)
	var halfway: Vector2 = foot + (top - foot) * 0.5
	zombie.global_position = Vector3(halfway.x, HousePlan.FLOOR_HEIGHT * 0.5, halfway.y)
	player.global_position = Vector3(top.x, HousePlan.FLOOR_HEIGHT, top.y)
	await frames(12)
	player.aim_at(zombie.global_position)
	zombie.health = 1.0e6
	var zombie_health := zombie.health
	player.shoot()
	check(zombie.health < zombie_health, "a shot down the stairs hits")
	zombie.global_position = Vector3(999, 0, 999)

	# The zombie's last hit may still be pushing the player back.
	await frames(60)
	player.global_position = Vector3(top.x, HousePlan.FLOOR_HEIGHT, top.y)
	player.move_stick = -up
	await frames(100)
	player.move_stick = Vector2.ZERO
	await frames(30)
	check(player.global_position.y == 0.0 and town.active_level == 0 and town.walls_material.get_shader_parameter("level") == 0.0, "and the player walks back down")
	# A zombie left upstairs comes down after a player outside.
	zombie.global_position = Vector3(top.x, HousePlan.FLOOR_HEIGHT, top.y)
	player.global_position = street
	zombie.set_physics_process(true)
	health = player.health
	await frames(60 * 25)
	check(player.health < health, "a zombie upstairs comes down and out after the player")
	game.free()


func test_fade_in() -> void:
	var world := await fixture_world()
	var game := await new_game(7, world)
	var town: Town = game.town
	var player: Player = game.player
	game._clear_zombies()
	player.set_physics_process(false)
	var all_there := func(chunk: MapChunk) -> bool:
		return chunk._shown == 1.0 and chunk._fading.all(func(mesh: MeshInstance3D) -> bool: return mesh.get_instance_shader_parameter("faded_in") in [null, 1.0])
	check(town.chunks.size() >= 9 and town.chunks.values().all(all_there), "what is built before play is all there at once")

	# Walk on until other chunks are built, and look at each in the frame after.
	var fresh: Array[MapChunk] = []
	town.chunk_built.connect(func(chunk: Vector2i) -> void: fresh.append(town.chunks[chunk]))
	player.global_position += Vector3(WorldMap.CHUNK_SIZE * 2.0, 0.0, 0.0)
	var began := 0
	var looked := 0
	var fading := {}
	for i in 1200:
		await process_frame
		while looked < fresh.size():
			var chunk := fresh[looked]
			looked += 1
			began += int(chunk._shown < 0.2 and chunk.is_processing() and chunk._fading.all(func(mesh: MeshInstance3D) -> bool:
				return mesh.get_instance_shader_parameter("faded_in") == chunk._shown))
			for mesh in chunk._fading:
				fading[String(mesh.name)] = mesh.material_override
		if fresh.size() >= 3 and town._building == null and town._wanted.all(func(chunk: Vector2i) -> bool: return town.chunks.has(chunk)):
			break
	check(fresh.size() >= 3 and began == fresh.size(), "the small things of a chunk built during play start out thin (%d chunks)" % fresh.size())
	check(["Cars", "Yards", "Bushes", "Plants"].all(func(part: String) -> bool: return fading.has(part)), "cars, yard objects, bushes and plants")
	check(not fading.is_empty() and fading.values().all(func(material: ShaderMaterial) -> bool: return material.shader.code.contains("fade_in.gdshaderinc")), "all drawn by shaders that can leave pixels out")
	check(not ["PowerPoles", "Cables", "Walls", "Roofs", "Ground", "Roads", "Trunks", "Leaves"].any(func(part: String) -> bool: return fading.has(part)), "what the far view has too is there at once")
	await frames(ceili(MapChunk.FADE_IN * 60.0) + 5)
	check(fresh.all(all_there) and not fresh.any(func(chunk: MapChunk) -> bool: return chunk.is_processing()), "and after a moment all of it is there, and the chunk is at rest")

	# Power poles are in the far view, and the other street objects are not.
	var mixed := Vector2i(1 << 30, 0)
	var here := WorldMap.chunk_of(Vector2(player.global_position.x, player.global_position.z))
	for chunk: Vector2i in world._chunk_objects:
		var poles := world.poles_in(chunk).size()
		if poles > 0 and world._chunk_objects[chunk].size() > poles and world.chunk_ready(chunk) and (chunk - here).length_squared() < (mixed - here).length_squared():
			mixed = chunk
	if mixed.x < 1 << 30:
		await town.build_around(WorldMap.chunk_rect(mixed).get_center())
	if town.chunks.has(mixed):
		var built: MapChunk = town.chunks[mixed]
		var poles := world.poles_in(mixed)
		var others := world.objects_in(mixed).filter(func(object: Dictionary) -> bool: return not poles.has(object))
		check(built.get_node("PowerPoles").mesh.surface_get_array_len(0) == StreetObjects.mesh_of(poles).surface_get_array_len(0) \
				and built.get_node("StreetObjects").mesh.surface_get_array_len(0) == StreetObjects.mesh_of(others).surface_get_array_len(0), "power poles are drawn apart from the other street objects")
		check(built._fading.has(built.get_node("StreetObjects")) and not built._fading.has(built.get_node("PowerPoles")), "which fade in, and poles do not")
		var boxes := 0
		var boxes_fading := 0
		for chunk: MapChunk in town.chunks.values():
			for mesh: MeshInstance3D in chunk.find_children("*", "MeshInstance3D", false, false):
				if mesh.material_override == MapChunk.painted():
					boxes += 1
					boxes_fading += int(chunk._fading.has(mesh))
		check(MapChunk.painted().shader.code.contains("fade_in.gdshaderinc") and boxes_fading == boxes, "and so can walls, hedges and crates, where there are any (%d)" % boxes)
	else:
		check(false, "a chunk has power poles and other street objects")
	game.free()


func test_streaming() -> void:
	var world := await fixture_world()
	var game := await new_game(7, world)
	var town: Town = game.town
	var player: Player = game.player
	var zombie := keep_one_zombie(game)
	zombie.global_position = player.global_position + Vector3(20, 0, 0)
	zombie.set_physics_process(false)
	# Only a chasing zombie stays when its chunk goes; waiting ones are taken away.
	zombie.alert()
	var first := WorldMap.chunk_of(Vector2(player.global_position.x, player.global_position.z))

	# Paths cross from chunk to chunk. Try open spots either side of a chunk edge.
	var crossings := 0
	var tried := 0
	for row in range(1, 64, 1):
		var x_edge := float(first.x + 1) * WorldMap.CHUNK_SIZE
		var y_edge := float(first.y + 1) * WorldMap.CHUNK_SIZE
		var along := float(row)
		for pair: Array in [[Vector2(x_edge - 6.0, first.y * 64.0 + along), Vector2(x_edge + 6.0, first.y * 64.0 + along)],
				[Vector2(first.x * 64.0 + along, y_edge - 6.0), Vector2(first.x * 64.0 + along, y_edge + 6.0)]]:
			var a: Vector2 = pair[0]
			var b: Vector2 = pair[1]
			if world.is_open(a, 1.0) and world.is_open(b, 1.0):
				tried += 1
				if reachable(town, Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y)):
					crossings += 1
	check(tried >= 3 and crossings == tried, "zombies find paths across chunk edges (%d of %d)" % [crossings, tried])

	# Walk east for four chunks, through walls and all.
	player.set_physics_process(false)
	var slowest := 0
	var steps := 0
	var target := player.global_position + Vector3(WorldMap.CHUNK_SIZE * 4.0, 0, 0)
	while player.global_position.distance_to(target) > 2.0:
		player.global_position = player.global_position.move_toward(target, 0.25)
		steps += 1
		if steps > 2000:
			break
		var before := Time.get_ticks_usec()
		await process_frame
		slowest = maxi(slowest, Time.get_ticks_usec() - before)
	await frames(10)
	var now := WorldMap.chunk_of(Vector2(player.global_position.x, player.global_position.z))
	var around := true
	for x in range(-1, 2):
		for y in range(-1, 2):
			around = around and town.chunks.has(now + Vector2i(x, y))
	check(around, "chunks around the player are built as they walk")
	check(not town.chunks.has(first), "chunks far behind are freed (%d built)" % town.chunks.size())
	check(town.chunks.size() <= 25, "only a few chunks are kept")
	print("     slowest frame while walking: %.1f ms" % (slowest / 1000.0))
	check(zombie.frozen, "a chasing zombie left behind waits")
	player.set_physics_process(true)
	player.global_position = zombie.global_position + Vector3(-3, 0, 0)
	await frames(30)
	check(not zombie.frozen, "and wakes when the player comes back")
	game.free()


## Reading a tile a little each frame gives the same streets as reading it at once, and
## nothing worked out half way is kept.
func test_map_is_loaded() -> void:
	var town := Town.new()
	root.add_child(town)
	var loader := TileAtOnce.new()
	root.add_child(loader)
	for lost: bool in [false, true]:
		loader.lost = lost
		town.loader = null
		town.open(WorldMap.new(40.7945, -80.1365), loader)
		check(await town.read_around(Vector2.ZERO, 1.0) != lost, "a run learns that its map %s" % ("could not be loaded" if lost else "is loaded, however long clearing up takes"))
		await wait_until(func() -> bool: return not town._reading)
		loader.tile_loaded.disconnect(town._on_tile_loaded)
	town.free()
	loader.free()


func test_loading_screen() -> void:
	print("The loading screen")
	var game: Node3D = load("res://main/main.tscn").instantiate()
	game.run_seed = 7
	game.offline = true
	root.add_child(game)
	var screen: LoadingScreen = game._loading
	check(screen.is_visible_in_tree() and not game.started, "it covers the streets while they are built")
	var hud: Node = game.hud
	check(screen.get_index() > hud.message.get_index() and screen.get_index() < hud.turn_phone.get_index(), "and all but the word to turn the phone")
	screen.say("", 0.5)
	screen.say("", 0.2)
	check(screen._bar.value == 0.5, "its bar never goes back")
	if not game.started:
		await game.map_ready
	await frames(2)
	check(not is_instance_valid(screen), "it is gone once the run starts")
	var town: Town = game.town
	for chunk: Vector2i in town.chunks.keys():
		town.chunks[chunk].free()
		town.chunks.erase(chunk)
	var told: Array[float] = []
	await town.build_around(Vector2.ZERO, func(done: float) -> void: told.append(done))
	check(told.size() > 1 and told[-1] <= 1.0 and told[0] < told[-1], "building the streets says how far it is")
	check(town.is_built(Vector3.ZERO) and not town._hurrying, "and builds them")
	game.free()


## Gives every tile without a download.
class TileAtOnce extends MapLoader:
	var lost := false

	func request(at: Vector2i, _urgent := false) -> void:
		var bytes := PackedByteArray() if lost else FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
		tile_loaded.emit.call_deferred(at, bytes, not lost, {})


func test_read_in_steps() -> void:
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var at := Vector2i(4544, 6155)
	var worlds: Array[WorldMap] = []
	for steps: bool in [false, true]:
		var world := WorldMap.new(40.7945, -80.1365)
		var budget := FrameBudget.new(self, 0.2) if steps else null
		var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS), budget)
		var done := [false]
		var read := func() -> void:
			await world.add_tile(at, tile, budget)
			done[0] = true
		read.call()
		var waited := 0
		while not done[0]:
			waited += 1
			# Somebody looks at houses that are not finished yet.
			for id in mini(world.buildings.size(), 3):
				world.walls_of(id)
			await process_frame
		if steps:
			check(waited > 100, "a tile is read over many frames (%d)" % waited)
		world.fixed = true
		worlds.append(world)
	var same := func(what: Callable) -> bool: return var_to_bytes(what.call(worlds[0])) == var_to_bytes(what.call(worlds[1]))
	check(same.call(func(world: WorldMap) -> Variant: return world.buildings), "and has the same buildings")
	check(same.call(func(world: WorldMap) -> Variant: return [world._chunk_roads, world._chunk_areas, world._chunk_driveways]), "the same roads and lawns")
	check(same.call(func(world: WorldMap) -> Variant: return world._chunk_car_places), "the same cars")
	check(same.call(func(world: WorldMap) -> Variant: return range(3).map(func(id: int) -> Array: return world.walls_of(id))), "and the same doors, even where someone looked early")


func test_admin_menu() -> void:
	var game := await new_game()
	var settings: SettingsMenu = game.settings
	var admin: AdminMenu = game.admin
	check(not settings.is_open() and settings.open_button.is_visible_in_tree(), "the settings start closed, with the gear showing")
	var fonts := [admin._go, admin._status, game.hud.message].map(func(c: Control) -> String: return c.get_theme_font("font").get_font_name())
	check(fonts == ["Jersey 25", "Jersey 25", "Jersey 25"], "all text is in Jersey 25")
	var sizes := func() -> Array: return [admin._go, admin._info, game.hud.message, game.hud.credit].map(func(c: Control) -> int: return c.get_theme_font_size("font_size"))
	game.touch._set_touch_mode(false)
	check(sizes.call() == [15, 13, 20, 11], "a computer has its own sizes of text %s" % [sizes.call()])
	game.touch._set_touch_mode(true)
	check(sizes.call() == [19, 17, 26, 14], "and a phone gets larger ones at once %s" % [sizes.call()])
	game.touch._set_touch_mode(false)
	check(not (admin.get_theme_default_font() as FontFile).data.is_empty(), "whose file can be handed to the page")
	var minimap: Minimap = game.hud.get_node("Minimap")
	var screen := Rect2(Vector2.ZERO, game.hud.get_viewport().get_visible_rect().size)
	var map_rect := minimap.get_global_rect()
	check(screen.encloses(map_rect) and map_rect.position.x < 30.0 and map_rect.position.y < 30.0, "the minimap is in the top left")
	var gun_rect: Rect2 = game.hud.gun_panel.get_global_rect()
	var quick: Rect2 = game.hud.hotbar.get_global_rect()
	check(screen.encloses(gun_rect) and gun_rect.end.y <= quick.position.y and absf(gun_rect.get_center().x - quick.get_center().x) < 2, "gun readout centered above the hotbar")
	var gear_rect := settings.open_button.get_global_rect()
	check(gear_rect.position.x == map_rect.position.x and gear_rect.position.y >= map_rect.end.y and gear_rect.position.y < map_rect.end.y + 20.0, "and the gear just under it")
	check(game.town.chunks.values().any(func(c: MapChunk) -> bool: return c.minimap_mesh != null), "chunks bring their minimap drawing")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_QUOTELEFT
	key.pressed = true
	Input.parse_input_event(key)
	await frames(2)
	check(admin.is_visible_in_tree() and paused, "the ` key opens Admin and pauses the game")
	admin.show_category("Zombies")
	await frames(2)
	var preview := admin._pages["Zombies"].get_node("Appearance") as VBoxContainer
	check(preview.get_node("SubViewport") != null, "the admin zombie preview opens")
	preview.call("_next_outfit")
	preview.call("_next_damage")
	preview.call("_next_colour")
	preview.call("_next_type")
	admin.show_category("World")
	await frames(2)
	check(not preview.has_node("SubViewport"), "the hidden preview releases its stage")
	admin._update_info()
	check(admin._info.text.contains("Chunks built"), "it shows where you are")
	var geocoder := Geocoder.new()
	root.add_child(geocoder)
	var found: Dictionary = await geocoder.find(" 40.4406, -79.9959 ")
	check(found.ok and is_equal_approx(found.lat, 40.4406) and is_equal_approx(found.lon, -79.9959), "it takes lat, lon as typed")
	geocoder.free()
	var asked := []
	admin.go_to.disconnect(game._go_to)
	admin.go_to.connect(func(lat: float, lon: float, _place: String) -> void: asked.append(Vector2(lat, lon)))
	admin._field.text = "41.5, -80.25"
	admin._search()
	await process_frame
	check(asked == [Vector2(41.5, -80.25)], "Go sends the player there")
	settings.close()
	check(not admin.is_visible_in_tree() and not paused, "closing it unpauses")
	check(admin.category_buttons.size() == 7, "it has its categories")
	for title: String in admin.category_buttons:
		admin.category_buttons[title].pressed.emit()
		check(admin._pages.keys().all(func(p: String) -> bool: return admin._pages[p].visible == (p == title)), "%s shows its own rows only" % title)
	admin.show_category("Items")
	AdminMenu.invincible = true
	game.player.take_damage(50.0)
	check(game.player.health == game.player.max_health, "invincible stops damage")
	AdminMenu.invincible = false
	game._clear_zombies()
	await frames(1)
	check(get_nodes_of_type(game).is_empty(), "clear zombies removes them all")
	check(get_nodes_in_group("ragdolls").is_empty(), "without a heap of bodies")
	admin._force.value = 2.0
	check(Ragdoll.force_scale == 2.0, "the knockback slider changes the force")
	Ragdoll.force_scale = 1.0
	game.free()


## The rules of a lock, without a screen.
func test_lock_puzzle() -> void:
	var pins := 0
	var tolerance := INF
	for level in range(1, LockPuzzle.LEVELS.size() + 1):
		var rules := LockPuzzle.LEVELS[level - 1]
		check(rules.pins > pins and rules.tolerance < tolerance, "level %d is harder than the one before" % level)
		pins = rules.pins
		tolerance = rules.tolerance
		for lock_seed in 50:
			var lock := LockPuzzle.new(level, lock_seed)
			var sorted := lock.order.duplicate()
			sorted.sort()
			if sorted != range(pins) or lock.zone_from < 0.1 or lock.zone_to > 0.95:
				check(false, "level %d with seed %d can be picked" % [level, lock_seed])
	var lock := LockPuzzle.new(3, 7)
	var twin := LockPuzzle.new(3, 7)
	check(lock.needs == twin.needs and lock.order == twin.order and lock.zone_from == twin.zone_from, "a level and a seed always make the same lock")
	check(LockPuzzle.new(3, 8).needs != lock.needs, "another seed makes another")

	var right := (lock.zone_from + lock.zone_to) / 2.0
	var hold := func(pressure: float, pin: int, lift: float, seconds: float) -> void:
		for i in roundi(seconds * 60.0):
			lock.step(pressure, pin, lift, 1.0 / 60.0)
	var other := lock.order[1]
	hold.call(right, other, lock.needs[other], 0.5)
	check(lock.set_count == 0, "a pin that does not bind does not set")
	var first := lock.binding()
	hold.call(lock.zone_from - 0.05, first, lock.needs[first], 0.5)
	check(lock.set_count == 0, "nor does any without pressure on the wrench")
	hold.call(right, first, lock.needs[first], 0.05)
	check(lock.set_count == 0, "nor one only swept past the line")
	hold.call(right, first, lock.needs[first], 0.2)
	check(lock.set_count == 1 and lock.is_set(first) and lock.binding() == other, "held at the line it sets, and the next one binds")
	hold.call(right, -1, 0.0, 2.0)
	check(lock.set_count == 1, "it stays while the pressure does")
	hold.call(0.0, -1, 0.0, 0.5)
	check(lock.set_count == 0, "and drops without")
	hold.call(right, first, lock.needs[first], 0.2)
	hold.call(right, other, lock.needs[other] + lock.tolerance + 1.0, 0.3)
	check(lock.set_count == 1 and lock.strain > 0.2, "lifting past the line strains the pick")
	hold.call(right, other, lock.needs[other] + lock.tolerance + 1.0, 1.0)
	check(lock.set_count == 0, "until it slips, and every pin drops")
	hold.call(right, -1, 0.0, 2.0)
	check(lock.strain == 0.0, "the strain goes away")
	hold.call(right, first, lock.needs[first], 0.2)
	hold.call(lock.zone_to + 0.05, -1, 0.0, 1.5)
	check(lock.set_count == 0, "too much pressure makes it slip too")


## Where a point of an interaction's art is on the screen.
func on_panel(menu: InteractionMenu, at: Vector2) -> Vector2:
	return menu._panel.global_position + at * InteractionMenu.PIXEL


## Picking locks with two thumbs, with mouse and keyboard, and with keys alone.
func test_lock_picking() -> void:
	var game := await new_game()
	keep_one_zombie(game).set_physics_process(false)
	var player: Player = game.player
	var menu: InteractionMenu = game.interactions
	var ends := []
	menu.finished.connect(func(subject: Variant, solved: bool) -> void: ends.append([subject, solved]))
	game.touch._set_touch_mode(true)
	await tap(game.settings.open_button)
	await tap(game.settings.menu.settings_button)
	await tap(game.settings.admin_tab)
	game.admin.show_category("Minigames")
	await frames(2)
	await tap(game.admin.interaction_buttons["Lock 5"])
	await frames(2)
	check(menu.is_open() and not game.settings.is_open() and menu.current.puzzle.level == 5, "the admin menu opens a lock of the level picked")
	check(not paused and not game.touch.enabled and player.busy, "the game goes on, but the sticks are put away")
	var close := menu._close.get_global_rect()
	touch(0, close.get_center(), true)
	touch(0, close.get_center(), false)
	await frames(2)
	check(not menu.is_open() and ends == [[null, false]] and game.touch.enabled and not player.busy, "the cross closes it, which counts as left, and gives the sticks back")

	for level: int in [1, 5]:
		ends.clear()
		var lock := LockPicking.new(level, 3)
		menu.open(lock, "door", true)
		var puzzle := lock.puzzle
		var left := [Vector2(60, 500)] # in a list, for the function below to change
		var right := Vector2(root.get_visible_rect().size.x - 60, 500)
		var right_from := right
		touch(0, left[0], true)
		await frames(2)
		var pull := func(to: float) -> void:
			left[0].y -= (to - lock.pressure) * LockPicking.WRENCH_WAY * InteractionMenu.PIXEL
			drag(0, left[0])
			await frames(2)
		await pull.call((puzzle.zone_from + puzzle.zone_to) / 2.0)
		check(puzzle.is_holding(lock.pressure) and not puzzle.is_too_tight(lock.pressure), "the left thumb turns the wrench")
		for i in puzzle.order.size():
			var pin := puzzle.binding()
			touch(1, right_from, true)
			await frames(1)
			var from := lock.tip
			var to := Vector2(lock.pin_x(pin), LockPicking.REST_Y - puzzle.needs[pin])
			for corner: Vector2 in [Vector2(to.x, from.y), to]:
				right = right_from + (corner - from) / LockPicking.THUMB * InteractionMenu.PIXEL
				drag(1, right)
				await frames(1)
			await frames(12)
			touch(1, right, false)
			await frames(2)
			if puzzle.set_count != i + 1:
				check(false, "pin %d of level %d sets" % [i, level])
		check(puzzle.is_free() and lock.lift() == 0.0, "the right thumb sets every pin of level %d, and the pick sinks when let go" % level)
		await pull.call(LockPicking.OPEN_TURN + 0.1)
		check(menu.is_open() and ends.is_empty(), "turned all the way it opens, which stays to be seen")
		await frames(60)
		check(not menu.is_open() and ends == [["door", true]], "and then says once that this door was solved")
		touch(0, left[0], false)
		await frames(2)

	# With the mouse over the pick and keys for the wrench.
	TouchControls.last_touch_msec = -2000
	var lock := LockPicking.new(2, 4)
	menu.open(lock, null, false)
	var start := player.global_position
	var ammo := player.ammo
	var turn_to := func(to: float) -> void:
		press_key(KEY_W, true)
		while lock.pressure < to:
			await frames(1)
		press_key(KEY_W, false)
		await frames(1)
	await turn_to.call((lock.puzzle.zone_from + lock.puzzle.zone_to) / 2.0)
	await frames(30)
	check(lock.puzzle.is_holding(lock.pressure) and not lock.puzzle.is_too_tight(lock.pressure), "W turns the wrench, and it stays there")
	while not lock.puzzle.is_free():
		var before := lock.puzzle.set_count
		var pin := lock.puzzle.binding()
		var mouse := InputEventMouseMotion.new()
		mouse.position = root.get_final_transform() * on_panel(menu, Vector2(lock.pin_x(pin), LockPicking.REST_Y - lock.puzzle.needs[pin]))
		Input.parse_input_event(mouse)
		await frames(12)
		if lock.puzzle.set_count != before + 1:
			check(false, "the mouse sets a pin")
			break
	check(lock.puzzle.is_free(), "the mouse moves the pick")
	Input.action_press("shoot")
	await turn_to.call(LockPicking.OPEN_TURN)
	Input.action_release("shoot")
	check(player.global_position.distance_to(start) < 0.05 and player.ammo == ammo, "meanwhile the player neither walks nor shoots")
	await frames(60)
	check(not menu.is_open(), "and the lock opens")

	# The arrow keys move the pick, and Escape leaves.
	lock = LockPicking.new(1, 4)
	menu.open(lock, null, false)
	var from := lock.tip
	press_key(KEY_RIGHT, true)
	press_key(KEY_UP, true)
	await frames(20)
	press_key(KEY_RIGHT, false)
	press_key(KEY_UP, false)
	check(lock.tip.x > from.x + 5.0 and lock.tip.y < from.y - 5.0, "the arrow keys move the pick too")
	press_key(KEY_I, true)
	press_key(KEY_I, false)
	await frames(2)
	check(not game.hud.inventory.is_open(), "the inventory stays closed meanwhile")
	press_key(KEY_ESCAPE, true)
	press_key(KEY_ESCAPE, false)
	await frames(2)
	check(not menu.is_open(), "Escape closes it")
	menu.open(LockPicking.new(1, 4), "door", false)
	ends.clear()
	player.take_damage(1.0e6, "head")
	check(not menu.is_open() and ends == [["door", false]] and not game.touch.enabled, "so does dying")
	game.free()


func press_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


## Putting a key in and turning it, by touch, mouse and keyboard.
func test_car_key() -> void:
	var game := await new_game()
	keep_one_zombie(game).set_physics_process(false)
	var menu: InteractionMenu = game.interactions
	var ends := []
	menu.finished.connect(func(subject: Variant, solved: bool) -> void: ends.append([subject, solved]))
	for by: String in ["touch", "mouse"]:
		ends.clear()
		TouchControls.last_touch_msec = -2000
		var point := func(at: Vector2, down: Variant) -> void:
			var on_screen := on_panel(menu, at)
			if by == "touch":
				if down == null:
					drag(3, on_screen)
				else:
					touch(3, on_screen, down)
			else:
				var event: InputEventMouse = InputEventMouseMotion.new() if down == null else InputEventMouseButton.new()
				event.position = root.get_final_transform() * on_screen
				if down != null:
					event.button_index = MOUSE_BUTTON_LEFT
					event.pressed = down
				Input.parse_input_event(event)
			await frames(1)
		var key := CarKey.new()
		menu.open(key, "car", by == "touch")
		await point.call(Vector2(20, 180), true)
		await point.call(Vector2(60, 180), null)
		await point.call(Vector2(60, 180), false)
		check(key.key_at == CarKey.KEY_START, "%s: a drag beside the key leaves it" % by)
		await point.call(CarKey.KEY_START, true)
		await point.call(CarKey.KEY_START + Vector2(50, 20), null)
		check(not key.is_in and key.key_at.is_equal_approx(CarKey.KEY_START + Vector2(50, 20)), "%s: it follows a drag" % by)
		await point.call(CarKey.SLOT - CarKey.POINT, null)
		check(key.is_in, "%s: at the slot it goes in" % by)
		await point.call(CarKey.SLOT - CarKey.POINT, false)
		await frames(15)
		var round_to := func(angle: float) -> void:
			for i in 8:
				await point.call(CarKey.SLOT + Vector2.UP.rotated(angle * (i + 1) / 8.0) * 40.0, null)
		await point.call(CarKey.SLOT + Vector2.UP * 40.0, true)
		await round_to.call(CarKey.ON + 0.2)
		check(absf(key.turned - CarKey.ON - 0.2) < 0.05, "%s: moving round the ignition turns it" % by)
		await point.call(CarKey.SLOT, false)
		await frames(20)
		check(is_equal_approx(key.turned, CarKey.ON) and ends.is_empty(), "%s: let go before START, it springs back to ON" % by)
		await point.call(CarKey.SLOT + Vector2.UP * 40.0, true)
		await round_to.call(CarKey.START)
		check(key.is_cranking() and key.cranked < CarKey.CRANK_TIME, "%s: at START it cranks" % by)
		await frames(110)
		await point.call(CarKey.SLOT, false)
		check(not menu.is_open() and ends == [["car", true]], "%s: held there, the car starts" % by)

	ends.clear()
	var key := CarKey.new()
	menu.open(key, "car", false)
	press_key(KEY_D, true)
	for i in 300:
		await frames(1)
		if key.key_at.x >= CarKey.SLOT.x:
			break
	press_key(KEY_D, false)
	press_key(KEY_S, true)
	for i in 120:
		await frames(1)
		if key.is_in:
			break
	press_key(KEY_S, false)
	check(key.is_in, "WASD brings the key to the slot")
	press_key(KEY_D, true)
	await frames(180)
	press_key(KEY_D, false)
	await frames(2)
	check(ends == [["car", true]], "and D held starts the car")
	game.free()


## What a car allows, without a screen.
func test_vehicle_state() -> void:
	var car := VehicleState.new(2, 7)
	check(car.locked and not car.enter("a") and not car.start("a"), "a locked car lets nobody in and does not start")
	car.unlock()
	check(car.enter("a") and not car.enter("b"), "once picked it has room for one")
	check(not car.start("b") and car.start("a") and car.running and not car.start("a"), "whom alone can start it, once")
	car.leave("b")
	check(car.driver == "a", "nobody else can leave for them")
	car.leave("a")
	check(car.driver == null and car.running and car.enter("b"), "it runs on, and the next can get in")


## A locked car from the admin menu, up to starting it, with a thumb and with keys.
func test_vehicles() -> void:
	var game := await new_game(7, await fixture_world())
	game._clear_zombies()
	await frames(2)
	var player: Player = game.player
	var town: Town = game.town
	var vehicles: Vehicles = game.vehicles
	var buttons: ActionButtons = game.hud.actions
	var press := func(what: String) -> void:
		var at := buttons.global_position + buttons.rect_of(what).get_center()
		touch(2, at, true)
		await frames(1)
		touch(2, at, false)
		await frames(2)
	game.touch._set_touch_mode(true)
	await tap(game.settings.open_button)
	await tap(game.settings.menu.settings_button)
	await tap(game.settings.admin_tab)
	game.admin.show_category("Cars")
	await frames(2)
	await tap(game.admin.vehicle_buttons["Sedan"])
	check(vehicles.all.size() == 1 and game.admin._status.text.contains("sedan"), "the admin menu puts a car down")
	game.settings.close()
	var car: Vehicle = vehicles.all[0]
	var outline: PackedVector2Array = car.place.outline
	check(Array(outline).all(func(at: Vector2) -> bool: return town.world.on_street(at)), "on the street")
	check(car.distance_to(vehicles._player_spot()) > 1.0 and car.distance_to(vehicles._player_spot()) < Vehicles.FURTHEST, "near the player, but not on top")
	await frames(3)
	var ahead := Vector3(-sin(car.rotation.y), 0, -cos(car.rotation.y)) * 5.0
	var path := town.find_path(car.position - ahead, car.position + ahead)
	check(reachable(town, car.position - ahead, car.position + ahead) and range(1, path.size()).all(func(i: int) -> bool:
		return Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([path[i - 1], path[i]]), outline).is_empty()), "zombies find a way round it")
	for kind: String in Vehicle.KINDS:
		check(vehicles.spawn(kind, RandomNumberGenerator.new()), "there is room for a %s too" % kind)
	for i in vehicles.all.size():
		for other: Vehicle in vehicles.all.slice(i + 1):
			if not Geometry2D.intersect_polygons(vehicles.all[i].place.outline, other.place.outline).is_empty():
				check(false, "no two cars overlap")
	for other: Vehicle in vehicles.all.slice(1):
		other.unpark(town)
		other.free()
	vehicles.all.resize(1)

	await frames(2)
	if vehicles.nearest() == null:
		check(not buttons.visible, "away from the car there is no button")
	var beside := car.global_transform * Vector3(2.0, 0, 0)
	player.global_position = Vector3(beside.x, 0, beside.z)
	await frames(2)
	check(buttons.is_visible_in_tree() and buttons.offered == (["pick"] as Array[String]), "beside it there is one, for the lock")
	var area := buttons.get_global_rect()
	check(root.get_visible_rect().encloses(area) and not area.intersects(game.touch.sprint_button.get_global_rect()) and not area.intersects(game.hud.hotbar.get_global_rect()), "on the screen and clear of the others")
	await press.call("pick")
	check(not game.interactions.is_open() and game.hud.message.text.contains("lock pick"), "without a lock pick it only says what is missing")
	check(not player.fire_held and player.ammo == player.gun.magazine_size, "and pressing it does not aim or fire")
	var pick: Item = load("res://items/lock_pick.tres")
	check(game.admin.item_buttons.has("lock_pick"), "the admin menu has a lock pick")
	var where: Vector3i = game.hud.hotbar.give(pick)
	check(where.x >= Belongings.WEAPON_SLOTS and player.belongings.has("lock_pick"), "it goes in the hands, not in a weapon slot")
	player.belongings.move(where, Belongings.cell(Belongings.slot_for("pants"), Vector2i.ZERO))
	check(player.belongings.has("lock_pick"), "and also counts in a pocket")
	await press.call("pick")
	var lock := game.interactions.current as LockPicking
	check(lock != null and lock.puzzle.needs == LockPuzzle.new(car.state.lock_level, car.state.lock_seed).needs, "with one, the car's own lock opens")
	check(not buttons.visible, "the buttons go away meanwhile")
	game.interactions.close()
	await frames(2)
	check(car.state.locked, "leaving it leaves the car locked")
	await press.call("pick")
	game.interactions.current.solved.emit()
	await frames(60)
	check(not car.state.locked and buttons.offered == (["enter"] as Array[String]), "solving it unlocks the car")

	await press.call("enter")
	check(player.seated and not player.model.visible and vehicles.driven == car and not game.touch.enabled, "then the player can get in")
	check(buttons.offered == (["start", "leave"] as Array[String]) and buttons.is_visible_in_tree(), "and start it or get out")
	Input.action_press("move_up")
	Input.action_press("shoot")
	player.move_stick = Vector2.UP
	player.fire_held = true
	player.stagger(0.4, Vector3(6, 0, 0))
	await frames(30)
	check(player.global_position.distance_to(car.seat()) < 0.05 and player.ammo == player.gun.magazine_size, "seated, they do not walk, shoot or get pushed away")
	check(car.motion.speed == 0.0, "and the car does not drive before it is started")
	check(not game.sound._motor.playing, "entering a parked car does not start the engine sound")
	player.move_stick = Vector2.ZERO
	player.fire_held = false
	Input.action_release("move_up")
	Input.action_release("shoot")
	await press.call("start")
	check(game.interactions.current is CarKey, "the key opens the ignition")
	game.interactions.current.solved.emit()
	await frames(80)
	check(game.sound._motor.playing and game.sound._motor.stream.loop, "the engine idles after ignition")
	check(car.state.running and car._puffs.any(func(p: MeshInstance3D) -> bool: return p.visible), "turning it starts the car, which smokes")
	check(player.seated and player.driving and game.touch.enabled and buttons.offered == (["leave"] as Array[String]), "the player can drive it")
	await press.call("leave")
	check(not game.sound._motor.playing, "leaving the car stops the engine sound")
	check(not player.seated and player.model.visible and game.touch.enabled and car.distance_to(vehicles._player_spot()) > 0.45, "getting out puts them beside it")
	check(car.global_position.distance_to(Vector3(car.place.at.x, 0, car.place.at.y)) < 0.01 and town.world.parked == [car.place], "where the car is on the map again")

	# The same with keys.
	TouchControls.last_touch_msec = -2000
	press_key(KEY_E, true)
	press_key(KEY_E, false)
	await frames(3)
	check(player.seated and not player.touch_mode, "E gets in")
	press_key(KEY_F, true)
	press_key(KEY_F, false)
	await frames(3)
	check(not player.seated, "and F gets out")
	vehicles.use("enter")
	player.take_damage(1.0e6, "head")
	check(not player.seated and player.model.visible and vehicles.driven == null and not game.touch.enabled, "who dies in it is seen beside it")
	game.free()


## Pedals and steering, without a world.
func test_car_drive() -> void:
	for kind: String in Vehicle.KINDS:
		var car := CarDrive.new(kind)
		var went := 0.0
		for i in 600:
			car.step(1.0, 0.0, 1.0 / 60.0)
			went += car.speed / 60.0
		check(car.speed > car.top * 0.95 and car.speed <= car.top, "a %s gets to its top speed" % kind)
	var car := CarDrive.new("Sedan")
	car.speed = 20.0
	check(car.most_wheel() < 0.3, "a fast car turns less tightly")
	var steps := 0
	while car.speed > 0.0:
		car.step(-1.0, 0.0, 1.0 / 60.0)
		steps += 1
	check(steps < 60, "it brakes within a second")
	for i in 120:
		car.step(-1.0, 0.0, 1.0 / 60.0)
	check(car.speed == -CarDrive.REVERSE_TOP, "and then goes back")
	car.wheel = 0.3
	check(car.step(0.0, 1.0, 1.0 / 60.0) < 0.0, "the wheel turns it the other way in reverse")
	# A thumb that points somewhere gets the car there, from any way it stands.
	for back: bool in [false, true]:
		for degrees: int in range(-180, 180, 30):
			car = CarDrive.new("Sedan")
			var heading := deg_to_rad(degrees)
			for i in 360:
				var pedals := car.toward(wrapf(-heading, -PI, PI), 1.0, back)
				heading += car.step(pedals[0], pedals[1], 1.0 / 60.0)
			if absf(wrapf(heading - (PI if back else 0.0), -PI, PI)) > 0.05:
				check(false, "the stick turns it from %d degrees%s" % [degrees, " backwards" if back else ""])
	car = CarDrive.new("Sedan")
	for i in 300:
		var pedals := car.toward(0.0, 0.4, false)
		car.step(pedals[0], pedals[1], 1.0 / 60.0)
	check(car.speed > 5.0 and car.speed < 8.5, "pushed less far, it drives slower")


## A car on a real street, that is unlocked and has the player in it.
func _new_driver(game: Node3D, kind := "Sedan") -> Vehicle:
	var vehicles: Vehicles = game.vehicles
	# A place left to chance would now and then face something solid across the street.
	var luck := RandomNumberGenerator.new()
	luck.seed = 1
	vehicles.spawn(kind, luck)
	var car: Vehicle = vehicles.all[-1]
	car.state.unlock()
	car.state.enter(Vehicles.ALONE)
	vehicles._sit_in(car)
	car.state.start(Vehicles.ALONE)
	car.unpark(game.town)
	vehicles._update_driving()
	return car


## With thumbs and with keys, into walls, and over zombies.
func test_driving() -> void:
	var game := await new_game(7, await fixture_world())
	game._clear_zombies()
	await frames(2)
	var player: Player = game.player
	var town: Town = game.town
	var touch_controls: TouchControls = game.touch
	touch_controls._set_touch_mode(true)
	var car := _new_driver(game)
	await frames(2)
	check(town.world.parked.is_empty(), "a car that drives is no longer in the zombies' way")
	var start := car.global_position
	# The way with the most street ahead.
	var ahead := car.ahead()
	if not town.world.on_street(Vector2(start.x + ahead.x * 12.0, start.z + ahead.z * 12.0)):
		ahead = -ahead
		car.global_rotation.y += PI
	var way := Vector2(ahead.x, ahead.z)
	touch(0, Vector2(150, 400), true)
	drag(0, Vector2(150, 400) + way * 80.0)
	await frames(60)
	check(car.motion.speed > 5.0 and (car.global_position - start).normalized().dot(ahead) > 0.95, "the stick drives it where it points")
	check(player.global_position.distance_to(car.seat()) < 0.01 and not player.fire_held, "with the player in it")
	check(game.camera_rig._rise > 1.1 and game.camera_rig._lead.dot(ahead) > 1.0, "the camera looks ahead from higher up")
	check(not game.vehicles.possible().has("leave"), "nobody gets out at speed")
	var brake := touch_controls.sprint_button.get_global_rect().get_center()
	touch(1, brake, true)
	await frames(50)
	check(car.motion.speed < 0.0 and not player.sprinting, "the button brakes and then goes back")
	touch(1, brake, false)
	touch(0, Vector2(150, 400), false)
	await frames(120)
	check(car.motion.speed == 0.0, "let go, it rolls to a stop")
	touch(3, root.get_visible_rect().size * Vector2(0.7, 0.4), true)
	await frames(3)
	check(not player.fire_held and player.ammo == player.gun.magazine_size, "the right thumb does not aim or shoot")
	touch(3, root.get_visible_rect().size * Vector2(0.7, 0.4), false)
	await frames(2)

	# Keys turn the wheel, whichever way the car stands.
	touch_controls._set_touch_mode(false)
	var turn := car.global_rotation.y
	Input.action_press("move_up")
	Input.action_press("move_left")
	await frames(25)
	Input.action_release("move_left")
	Input.action_release("move_up")
	check(wrapf(car.global_rotation.y - turn, -PI, PI) > 0.05, "W and A drive it to the left")

	# Into a wall, from every side.
	var wall := _wall_beside(town)
	var into: Vector3 = (wall[1] - wall[0]).normalized()
	for degrees: float in [0.0, 25.0, 50.0, 75.0]:
		var toward := into.rotated(Vector3.UP, deg_to_rad(degrees))
		car.global_position = wall[0] - toward * 4.0
		car.global_position.y = 0.0
		car.global_rotation.y = atan2(-toward.x, -toward.z)
		if car.test_move(car.global_transform, Vector3.ZERO, null, 0.001, true):
			continue
		car.motion.speed = 18.0
		var inside := false
		for i in 60:
			car.drive(1.0, 0.0, 1.0 / 60.0, town)
			inside = inside or (car.global_position - wall[0]).dot(into) > 0.6
		check(not inside, "a wall stops it at %d degrees" % degrees)

	# Over zombies, slowly and fast.
	car.global_position = start
	car.global_rotation.y = atan2(-ahead.x, -ahead.z)
	for fast: bool in [false, true]:
		car.motion.speed = 14.0 if fast else 2.0
		var zombie := Horde.ZOMBIE.instantiate() as Zombie
		zombie.kind = Zombie.Kind.MALE
		game.horde.add(zombie, car.global_position + ahead * 3.4)
		var deaths := [0]
		zombie.died.connect(func() -> void: deaths[0] += 1)
		var before := car.motion.speed
		game.vehicles._run_over(1.0 / 60.0)
		if fast:
			check(deaths[0] == 1 and car.motion.speed < before and car.motion.speed > before * 0.8, "a fast car kills a zombie and hardly slows")
		else:
			check(deaths[0] == 0 and zombie.health == zombie.max_health and zombie.is_staggered(), "a slow one shoves it")
			zombie.free()
	var strong := Horde.ZOMBIE.instantiate() as Zombie
	strong.kind = Zombie.Kind.MUSCULAR_MALE
	game.horde.add(strong, car.global_position + ahead * 3.4)
	car.motion.speed = 12.0
	game.vehicles._run_over(1.0 / 60.0)
	var left := strong.health
	game.vehicles._run_over(1.0 / 60.0)
	check(left > 0.0 and left < strong.max_health and strong.health == left and car.motion.speed < 9.0, "a muscular one lives, is hit once, and costs much speed")
	strong.free()
	car.motion.speed = 0.0
	player.take_damage(1.0e6, "head")
	check(not player.seated and not player.driving and car.distance_to(Vector2(player.global_position.x, player.global_position.z)) > 0.4, "a driver who dies falls beside the car")
	Input.action_release("shoot")
	game.free()


## From the driver's seat.
func test_driving_in_first_person() -> void:
	var game := await new_game(7, await fixture_world())
	game._clear_zombies()
	await see_first_person(game)
	var player: Player = game.player
	var camera := root.get_camera_3d()
	var controls: TouchControls = game.touch
	controls._set_touch_mode(true)
	var car := _new_driver(game)
	await frames(3)
	await process_frame
	check(car.to_local(camera.global_position).distance_to(Cockpit.eyes_of("Sedan")) < 0.05, "the driver looks from the seat")
	check((-camera.global_basis.z).dot(car.ahead()) > 0.999 and car._cockpit != null, "along the hood, with the inside around them")
	var arms := car._cockpit._arms
	for turned: float in [0.0, 0.5, -0.5]:
		car._cockpit.steer(turned)
		for side: String in ["R", "L"]:
			var skeleton := arms._skeleton
			var hand: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + side))
			var fist := car._cockpit._wheel.to_local(hand * (PlayerModel.FIST * Vector3(1.0 if side == "R" else -1.0, 1, 1)))
			check(absf(Vector2(fist.x, fist.y).length() - Cockpit.WHEEL_RADIUS) < 0.02 and absf(fist.z) < 0.02, "hand %s holds the rim, steering %.1f" % [side, turned])
			var shoulder: Vector3 = (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("upper_arm_" + side))).origin
			check(camera.is_position_behind(shoulder) or not camera.is_position_in_frustum(shoulder), "and its shoulder is out of view")
	# The way with the most street ahead.
	var ahead := car.ahead()
	if not game.town.world.on_street(Vector2(car.position.x + ahead.x * 12.0, car.position.z + ahead.z * 12.0)):
		car.global_rotation.y += PI
	var turn := car.global_rotation.y
	var start := car.global_transform
	touch(0, Vector2(150, 400), true)
	drag(0, Vector2(150, 340))
	await frames(40)
	check(car.motion.speed > 4.0 and absf(wrapf(car.global_rotation.y - turn, -PI, PI)) < 0.02, "pushing up drives straight on, whichever way the car stands")
	drag(0, Vector2(190, 355))
	await frames(12)
	check(wrapf(car.global_rotation.y - turn, -PI, PI) < -0.03, "to the right turns right")
	touch(1, Vector2(700, 200), true)
	drag(1, Vector2(800, 200))
	await frames(3)
	await process_frame
	var aside: float = player.look.x
	check(aside < -0.4 and absf((-camera.global_basis.z).signed_angle_to(car.ahead(), Vector3.UP) + aside) < 0.05, "the other thumb looks around the car")
	car.global_transform = start # with the street ahead again
	drag(0, Vector2(150, 385))
	touch(1, Vector2(800, 200), false)
	await frames(180)
	check(absf(player.look.x) < 0.05, "and let go, the driver looks ahead again")
	drag(0, Vector2(150, 460))
	await frames(120)
	check(car.motion.speed < 0.0, "pulling down brakes, and then goes back")
	touch(0, Vector2(150, 460), false)
	car.motion.speed = 0.0
	game.vehicles.leave()
	await frames(3)
	await process_frame
	check(car._cockpit == null and player.car == null, "outside, the car is as it was")
	check(camera.global_position.distance_to(player.global_position + Vector3.UP * Player.EYE_HEIGHT) < 0.3 and (-camera.global_basis.z).dot(car.ahead()) > 0.99, "and the player still faces the way they sat")

	# The shader knows the glass by its colors.
	var maker: Dictionary = load("res://tools/make_cars.gd").get_script_constant_map()
	var code := FileAccess.get_file_as_string("res://map/street/car.gdshader")
	for hex: String in maker.GLASS + maker.SHINE:
		var color := Color(hex)
		check(code.contains("vec3(%d.0, %d.0, %d.0)" % [color.r8, color.g8, color.b8]), "%s goes clear from inside" % hex)
	check(Cockpit.CABINS.keys().all(func(kind: String) -> bool: return Vehicle.KINDS.has(kind)) and Cockpit.CABINS.size() == Vehicle.KINDS.size(), "every kind has a cabin")
	await see_first_person(game, false)
	game.free()


## The car as the game server has it, and how a friend sees it.
func test_driving_together() -> void:
	print("Driving together")
	var server := await _new_server()
	var game := await _new_online_game(server)
	var player: Player = game.player
	var link: GameLink = game.link
	var vehicles: Vehicles = game.vehicles
	await wait_until(func() -> bool: return server.guests[0].body != null and server.town.is_built(player.global_position))
	var luck := RandomNumberGenerator.new()
	luck.seed = 1 # as in _new_driver()
	check(vehicles.spawn("Sedan", luck) and vehicles.all.is_empty(), "the phone asks for a car")
	check(await wait_until(func() -> bool: return vehicles.all.size() == 1) and server.vehicles.cars.size() == 1, "and the server puts it down")
	var car: Vehicle = vehicles.all[0]
	var theirs: Vehicle = server.vehicles.cars.values()[0]
	check(theirs.global_position.distance_to(car.global_position) < 0.01 and server.town.world.parked.size() == 1, "in the same place, for zombies to walk round")
	# What the phone said before can still be on its way. The server then takes the player to
	# be back there, and the car is in the way here, so it has to be done again.
	var beside := vehicles._place_to_stand(car)
	var quiet := [0]
	check(await wait_until(func() -> bool:
		quiet[0] += 1
		if player.global_position.distance_to(beside) > 0.1 or server.guests[0].pose.at.distance_to(beside) > 0.1:
			player.global_position = beside
			server.guests[0].pose.at = beside
			quiet[0] = 0
		return quiet[0] > 30), "the player stands beside it")
	var put_back := link._put_back
	vehicles.use("enter")
	await frames(20)
	check(not player.seated, "nobody gets into a locked car")
	vehicles._on_finished(car, true)
	await frames(20)
	check(theirs.state.locked, "nor opens it without a lock pick")
	link.give(Vehicles.PICK)
	await wait_until(func() -> bool: return player.belongings.has(Vehicles.PICK))
	vehicles._on_finished(car, true)
	check(await wait_until(func() -> bool: return not car.state.locked), "the server unlocks it")
	vehicles.use("enter")
	check(await wait_until(func() -> bool: return player.seated) and server.guests[0].car == theirs, "and lets the player in")
	vehicles._on_finished(car, true)
	check(await wait_until(func() -> bool: return player.driving) and theirs.state.running and server.town.world.parked.is_empty(), "and start it")

	# Someone else joins and sees it.
	var friend := WebSocketPeer.new()
	friend.inbound_buffer_size = 1 << 18
	friend.connect_to_url("ws://127.0.0.1:%d" % server.port)
	await wait_until(func() -> bool: friend.poll(); return friend.get_ready_state() == WebSocketPeer.STATE_OPEN)
	friend.send(Wire.json(Wire.FromPhone.HELLO, { "build": Wire.build(), "key": "a friend's own key" }))
	friend.send(Wire.json(Wire.FromPhone.START, { "condition": player.vitals(), "carries": player.belongings.save(), "hand": 0 }))
	var heard := []
	check(await wait_until(func() -> bool:
		friend.poll()
		while friend.get_available_packet_count() > 0:
			var message := friend.get_packet()
			if message[0] == Wire.FromServer.CAR:
				heard.append(Wire.read_json(message))
		return not heard.is_empty()), "a friend who comes later is told of it")
	check(heard[0].driver == link.my_id and heard[0].running and heard[0].kind == "Sedan", "and who drives it")

	var ahead := car.ahead()
	if not game.town.world.on_street(Vector2(car.position.x + ahead.x * 12.0, car.position.z + ahead.z * 12.0)):
		Input.action_press("move_down")
	else:
		Input.action_press("move_up")
	var from := car.global_position
	await frames(90)
	Input.action_release("move_up")
	Input.action_release("move_down")
	await frames(150)
	check(car.global_position.distance_to(from) > 5.0 and link._put_back == put_back, "it drives without being held up")
	check(theirs.global_position.distance_to(car.global_position) < 0.3 and server.guests[0].body.global_position.distance_to(player.global_position) < 0.3, "and the server has it where it went")

	# Over a zombie of the server's.
	car.motion.speed = 0.0
	await frames(10)
	var zombie := Horde.ZOMBIE.instantiate() as Zombie
	zombie.set_meta("wanted", true)
	zombie.kind = Zombie.Kind.MALE
	server.combat.horde.add(zombie, theirs.global_position + theirs.ahead() * 2.9)
	zombie.set_physics_process(false)
	var id: int = server.combat._zombies.find_key(zombie)
	check(await wait_until(func() -> bool: return link._zombies.has(id)), "the phone sees a zombie of the server's")
	await frames(20)
	car.motion.speed = 14.0
	vehicles._run_over(1.0 / 60.0)
	car.motion.speed = 0.0
	check(not link._zombies.has(id), "it falls at once on the driver's phone")
	check(await wait_until(func() -> bool: return not is_instance_valid(zombie)), "and is dead for everyone")

	# No car gets through walls or across the map.
	var guest: GameServer.Guest = server.guests[0]
	var cheat := Wire.Pose.new()
	cheat.flags = Wire.Pose.SEATED
	cheat.at = guest.pose.at + Vector3(500, 0, 0)
	server._move(guest, cheat)
	check(theirs.global_position.distance_to(car.global_position) < 0.3, "a leap across the map is refused")
	check(await wait_until(func() -> bool: return link._put_back == put_back + 1) and player.driving, "and the driver is put back, in the car")

	vehicles.use("leave")
	check(not player.seated, "getting out needs no waiting")
	check(await wait_until(func() -> bool: return guest.car == null and server.town.world.parked.size() == 1), "and the server knows")
	await frames(20)
	check(link._put_back == put_back + 1 and guest.pose.at.distance_to(player.global_position) < 0.1, "where they stand")

	# A car someone else drives follows them. Then the server goes away.
	var told := theirs.tell()
	told.driver = 77
	told.running = true
	vehicles._on_told(told)
	var other := link._other(77)
	other.set_physics_process(false)
	other.global_position = car.seat() + ahead * 2.0
	other.global_rotation.y = car.global_rotation.y
	await frames(2)
	check(car.seat().distance_to(other.global_position) < 0.05 and not other.visible, "a friend's car goes where they go")
	check(not vehicles.possible().has("enter"), "and has no room for another")
	link._give_up("test")
	await frames(3)
	check(vehicles.link == null and vehicles.all.size() == 1 and car.state.driver == null, "alone, the car stays")
	friend.close()
	game.free()
	server.get_parent().free()


## Every way in and out of both sidebars has to work with thumbs, on any shape of screen.
func test_settings_by_touch() -> void:
	var before := root.size
	for shape: Vector2i in [Vector2i(2340, 1080), Vector2i(1334, 750), Vector2i(1440, 1080)]:
		root.size = shape
		var game := await new_game()
		game.touch._set_touch_mode(true)
		var settings: SettingsMenu = game.settings
		var admin: AdminMenu = game.admin
		var menu := settings.menu
		var screen: Rect2 = game.hud.get_viewport().get_visible_rect()
		var camera := root.get_camera_3d()
		var player_at := camera.unproject_position(game.camera_rig.global_position)
		await tap(settings.open_button)
		check(camera.unproject_position(game.camera_rig.global_position).is_equal_approx(player_at), "the settings do not move the view")
		check(menu.visible and not settings.settings.is_visible_in_tree() and paused and not game.touch.enabled, "a tap on the gear opens the small menu at %s" % shape)
		var middle := menu.get_global_rect()
		check(middle.get_center().distance_to(screen.get_center()) < 2.0 and middle.size.x < screen.size.x / 2.0 and middle.size.y < screen.size.y / 2.0, "in the middle of the screen")
		for button: Button in [menu.back_button, menu.settings_button]:
			check(button.get_global_rect().size.y >= 44.0, "with buttons big enough for a thumb")
		await tap_at(middle.position + Vector2(8, 8))
		check(menu.visible, "a tap between its buttons does nothing")
		await tap(menu.back_button)
		check(not settings.is_open() and not paused and game.touch.enabled, "Back to game closes it")
		await tap(settings.open_button)
		await tap_at(Vector2(200, 400))
		check(not settings.is_open() and not paused, "so does a tap on the game")
		await tap(settings.open_button)
		await tap(settings.open_button)
		check(not settings.is_open() and not paused, "and the gear")
		await tap(settings.open_button)
		await tap(menu.settings_button)
		check(settings.settings.is_visible_in_tree() and not menu.visible and not admin.is_visible_in_tree() and paused, "Settings opens the settings in its place")
		var first := settings.settings.get_global_rect()
		check(is_equal_approx(first.end.x, screen.end.x) and is_equal_approx(first.size.y, screen.size.y), "along the whole right edge")
		await tap(settings.admin_tab)
		first = settings.settings.get_global_rect()
		var second := admin.get_global_rect()
		check(is_equal_approx(second.end.x, screen.end.x) and is_equal_approx(second.size.y, screen.size.y) and is_equal_approx(first.end.x, second.position.x), "Admin opens to the right of them, and they move over")
		check(first.position.x > settings.open_button.get_global_rect().end.x + 100.0, "with some of the game still showing")
		check(camera.unproject_position(game.camera_rig.global_position).is_equal_approx(player_at), "and the view where it was")
		for way: Button in [settings.settings.close_button, admin.close_button]:
			var rect := way.get_global_rect()
			check(screen.encloses(rect) and rect.size.y >= 44.0 and rect.size.x >= 90.0, "a big Close button is on the screen")
		await tap(admin.close_button)
		check(settings.is_open() and not admin.is_visible_in_tree() and paused, "Admin's Close leaves the settings open")
		await tap(settings.settings.close_button)
		check(not settings.is_open() and not paused and game.touch.enabled, "their own Close goes back to the game")
		await tap(settings.open_button)
		await tap(menu.settings_button)
		await tap(settings.admin_tab)
		await tap(settings.open_button)
		check(not settings.is_open() and not admin.is_visible_in_tree() and not paused, "the gear closes both")
		await tap(settings.open_button)
		await tap(menu.settings_button)
		await tap_at(Vector2(200, 400))
		check(not settings.is_open() and not paused, "so does a tap on the game")
		await tap(settings.open_button)
		check(menu.visible, "the gear opens the small menu again")
		await tap(menu.settings_button)
		check(settings.settings.is_visible_in_tree() and not admin.is_visible_in_tree(), "and that the settings, without Admin")
		await tap_at(settings.settings.get_global_rect().position + Vector2(30, 300))
		check(settings.is_open(), "a tap between its buttons does nothing")
		settings.close()
		# A thumb resting on the stick takes the only finger Godot makes clicks from.
		touch(0, Vector2(100, 400), true)
		await frames(2)
		await tap(settings.open_button, 1)
		check(menu.visible, "it opens with a thumb on the stick")
		await tap(menu.back_button, 1)
		check(not settings.is_open(), "goes back")
		await tap(settings.open_button, 1)
		await tap(menu.settings_button, 1)
		check(settings.settings.is_visible_in_tree(), "and opens the settings")
		await tap(settings.admin_tab, 1)
		check(admin.is_visible_in_tree(), "Admin too")
		await tap(admin.close_button, 1)
		check(settings.is_open() and not admin.is_visible_in_tree(), "which closes")
		await tap(settings.settings.close_button, 1)
		check(not settings.is_open(), "and so do the settings")
		await tap(settings.open_button, 1)
		await tap_at(Vector2(200, 400), 1)
		check(not settings.is_open(), "or by a tap on the game")
		touch(0, Vector2(100, 400), false)
		await frames(2)
		check(game.player.move_stick == Vector2.ZERO, "and the thumb is not stuck on the stick")
		game.player.health = 0.0
		game.player.died.emit()
		await tap(settings.open_button)
		await tap(settings.open_button)
		check(not settings.is_open() and not game.touch.enabled, "the dead can open it, and get no sticks back")
		paused = false
		game.free()
	root.size = before


## Escape opens the small menu, unless something else is there for it to close.
func test_escape_menu() -> void:
	FirstPerson.wanted = true
	var game := await new_game()
	keep_one_zombie(game).set_physics_process(false)
	var settings: SettingsMenu = game.settings
	var escape := func() -> void:
		press_key(KEY_ESCAPE, true)
		press_key(KEY_ESCAPE, false)
		await frames(2)
	await escape.call()
	check(settings.menu.visible and paused, "Escape opens the menu and pauses the game")
	await escape.call()
	check(not settings.is_open() and not paused, "and closes it again")
	await escape.call()
	settings.menu.settings_button.pressed.emit()
	await escape.call()
	check(not settings.is_open() and not paused, "Escape goes back to the game from the settings too")
	game.hud.inventory.open()
	await escape.call()
	check(not game.hud.inventory.is_open() and not settings.is_open(), "with the inventory open it only closes that")
	game.interactions.open(CarKey.new(), null, false)
	await escape.call()
	check(not game.interactions.is_open() and not settings.is_open(), "and so with an interaction")
	# A browser takes the mouse back on Escape, and may or may not pass on the key.
	game.first_person._had_mouse = true
	await frames(2)
	check(settings.menu.visible and paused, "losing the mouse opens the menu")
	await escape.call()
	check(settings.menu.visible, "which the same press does not close")
	settings._mouse_lost_at -= SettingsMenu.SAME_PRESS
	await escape.call()
	check(not settings.is_open(), "but the next one does")
	game.free()
	FirstPerson.wanted = false


## Presses a button with a finger. Waits for drawn frames, which is when input arrives.
func tap(button: Control, index := 0) -> void:
	for i in 2:
		await process_frame # lets a menu that just opened lay itself out
	await tap_at(button.get_global_rect().get_center(), index)


func tap_at(at: Vector2, index := 0) -> void:
	for pressed: bool in [true, false]:
		touch(index, at, pressed)
		for i in 3:
			await process_frame


## Giving yourself items in the admin menu, and switching between them.
func test_items() -> void:
	var game := await new_game()
	var player: Player = game.player
	var bar: Hotbar = game.hud.hotbar
	var admin: AdminMenu = game.admin
	var kinds := Item.all()
	check(not kinds.is_empty() and admin.item_buttons.size() == kinds.size(), "the menu offers every item there is")
	check(player.items[1].id == "pocket_knife" and player.held == player.items[0] and player.held is Gun, "a run starts with a pocket knife in the second slot, and the gun in hand")
	player.items[1] = null
	var first := player.gun
	player.ammo = 3
	player.reload()
	game.settings.open()
	game.settings.show_admin(true)
	admin.show_category("Items")
	await process_frame
	await process_frame # lets the menu lay itself out
	var kind: Gun = kinds.filter(func(i: Item) -> bool: return i is Gun and i.type == "pistol")[-1]
	var button: Button = admin.item_buttons[kind.id]
	check(button.text == kind.name and button.size.y >= 44.0, "each has a button big enough for a thumb")
	check(game.hud.get_viewport().get_visible_rect().encloses(button.get_global_rect()), "on the screen")
	check(kinds.all(func(i: Item) -> bool:
		var drawn := i.icon.get_size() * AdminMenu.ITEM_SCALE
		var room: Vector2 = admin.item_buttons[i.id].get_node("Picture").size
		return i is Gear or (drawn.x <= room.x and drawn.y <= room.y)), "with weapons and tools all at one scale")
	check(admin.item_buttons.values().all(func(b: Button) -> bool:
		return b.get_global_rect().end.x <= admin.scroll.get_global_rect().end.x), "none cut off at the side")
	touch(0, button.get_global_rect().get_center(), true)
	await frames(2)
	touch(0, button.get_global_rect().get_center(), false)
	await frames(2)
	var second: Gun = player.items[1]
	check(second != null and second.id == kind.id and second != kind, "a tap puts a copy in the first empty slot")
	check(bar.selected == 1 and player.gun == second and player.ammo == second.magazine_size, "in hand and loaded")
	check(bar._slots[1].item == second and admin._status.text.contains("slot 2"), "the slot shows it, and the menu says where it went")
	game.settings.close()
	check(first.ammo == 3 and not player.is_reloading(), "changing guns breaks off the reload")
	await frames(2)
	check(game.hud.gun_panel.ammo.text == "%d / %d" % [second.ammo, second.magazine_size], "the panel shows the new gun")
	player.ammo = 0
	bar.select(0)
	check(player.gun == first and player.ammo == 3, "each gun keeps its own rounds")
	bar.select(1)
	check(player.is_reloading(), "an empty gun reloads when taken in hand")
	bar.select(2)
	check(not player.holding_gun and not player.is_reloading(), "an empty slot holds nothing")
	player.reload()
	check(not player.is_reloading(), "so there is nothing to reload")
	bar.select(0)
	var place := bar.give(kind)
	check(Belongings.is_cell(place) and player.belongings.at(place).id == kind.id and player.held == first, "with both weapon slots full, a gift goes in what is worn and the hand keeps what it has")
	var thing := Item.new()
	check(bar.give(thing) == Belongings.slot(2) and player.held == first, "something that is not a weapon goes in the first of the hands")
	bar.select(2)
	check(player.held == player.items[2] and not player.holding_gun, "it can be held, and does not fire")
	for i in 100:
		bar.give(thing)
	var full := player.belongings.all().size()
	check(bar.give(thing) == Belongings.NOWHERE and bar.give(kind) == Belongings.NOWHERE and player.belongings.all().size() == full, "once everything is full, a gift changes nothing")
	# The jeans, less a pistol; and the shirt and jeans, both hands and two weapons.
	check(full == 8 - 4 + 1 + 2 + 2 + 2, "every cell got used (%d)" % full)
	check(bar.give(load("res://gear/vest.tres")).x == Belongings.slot_for("vest") and player.belongings.worn().size() == 3, "gear is put on when its slot is free")
	check(Belongings.is_cell(bar.give(thing)), "and brings room")
	game.free()


func test_body_health() -> void:
	var body := BodyHealth.new()
	check(body.total() == 140.0 and body.most == {"head": 25.0, "torso": 50.0, "arms": 30.0, "legs": 35.0}, "the parts add up to 140")
	var hits := {"head": 0, "torso": 0, "arms": 0, "legs": 0}
	for i in 1000:
		hits[body.part_hit((i + 0.5) / 1000.0)] += 1
	check(hits == {"head": 100, "torso": 400, "arms": 350, "legs": 150}, "hits land as often as they should (%s)" % hits)
	body.hurt("arms", 100.0)
	check(body.left.arms == 0.0 and body.total() == 110.0, "an arm loses no more than it has")
	check(range(100).all(func(i: int) -> bool: return body.part_hit(i / 100.0) != "arms"), "and is not hit again")
	body.hurt("legs", 35.0)
	check(body.total() == 75.0, "losing the limbs does not kill")

	for part: String in ["head", "torso"]:
		var game := await new_game()
		game._clear_zombies()
		var player: Player = game.player
		var deaths := [0]
		player.died.connect(func() -> void: deaths[0] += 1)
		player.take_damage(1000.0, "arms")
		player.take_damage(1000.0, "legs")
		check(deaths[0] == 0 and player.health == 75.0, "the player lives on without arms and legs")
		player.take_damage(10.0, part)
		check(deaths[0] == 0, "a scratch to the %s is survived" % part)
		player.take_damage(60.0, part)
		check(deaths[0] == 1 and player.health == 0.0, "but losing the %s kills at once" % part)
		game.free()


## Without legs the player is slow, and without arms worse with every weapon.
func test_lost_limbs() -> void:
	var game := await new_game()
	game._clear_zombies()
	var player: Player = game.player
	player.touch_mode = true
	var gun := player.gun
	var steady := gun.max_stray()
	check(["move_speed", "melee_damage", "swing_speed", "accuracy"].all(func(a: String) -> bool: return player.body.keeps(a) == 1.0), "unhurt, nothing is worse")
	player.take_damage(20.0, "legs")
	player.take_damage(20.0, "arms")
	check(player.body.keeps("move_speed") == 1.0 and player.body.keeps("accuracy") == 1.0, "nor with limbs that are only hurt")

	var speeds := []
	for legs: float in [35.0, 0.0]:
		for sprint: bool in [false, true]:
			player.body.left.legs = legs
			player.global_position = Vector3.ZERO
			player.energy = player.max_energy
			player.sprint_held = sprint
			player.move_stick = Vector2.UP
			await frames(25)
			speeds.append(player.velocity.length())
			check(player.sprinting == (sprint and legs > 0.0), "with %d left in the legs, the player %s" % [legs, "sprints when asked" if player.sprinting else "does not sprint"])
			player.move_stick = Vector2.ZERO
			await frames(20)
	check(absf(speeds[2] / speeds[0] - 0.5) < 0.02, "without legs, walking is half as fast (%.1f and %.1f m/s)" % [speeds[0], speeds[2]])
	check(is_equal_approx(speeds[3], speeds[2]) and player.energy == player.max_energy, "and holding sprint changes nothing, nor uses energy")
	player.sprint_held = false

	player.items[1] = null
	game.hud.hotbar.give(load("res://items/hammer.tres"))
	var hammer: MeleeWeapon = player.held
	var times := []
	for arms: float in [30.0, 0.0]:
		player.body.left.arms = arms
		player.energy = player.max_energy
		player.fire_held = true
		await frames(2)
		player.fire_held = false
		var took := 0
		while player.is_swinging() and took < 600:
			await frames(1)
			took += 1
		times.append(took)
		var zombie := dummy(game, player.global_position - player.global_basis.z * 1.2)
		var full := zombie.health
		player.strike(hammer)
		var share := 1.0 if arms > 0.0 else 0.25
		check(is_equal_approx(full - zombie.health, hammer.damage * share), "with %d left in the arms, a blow does %d%% of its damage" % [arms, share * 100])
		zombie.free()
		await frames(3)
	check(absf(float(times[1]) / times[0] - 2.0) < 0.1, "without arms a swing takes twice as long (%d and %d frames)" % [times[0], times[1]])
	check(is_equal_approx(rad_to_deg(gun.max_stray(player.body.keeps("accuracy"))), (10.0 - gun.standing_accuracy / 2.0) * Gun.STRAY_PER_POINT) and gun.max_stray() == steady, "and the gun is half as accurate, but not for good")
	game.free()


func test_vitals() -> void:
	var game := await new_game()
	var player: Player = game.player
	var bars: VitalBars = game.hud.vital_bars
	keep_one_zombie(game).set_physics_process(false)
	var window := root.size
	# A wide phone, 16:9 and a tablet.
	for shape: Array in [[Vector2i(1170, 540), 4], [Vector2i(960, 540), 4], [Vector2i(960, 720), 4]]:
		root.size = shape[0]
		await process_frame
		await process_frame
		var rect := bars.get_global_rect()
		var screen := game.get_viewport().get_visible_rect()
		check(screen.encloses(rect) and absf(rect.get_center().x - screen.get_center().x) <= 1.0 and rect.position.y < 30.0, "the bars are at the top middle at %s" % shape[0])
		check(bars.cell("energy").position.y == 0.0 and (bars.cell("thirst").position.y == 0.0) == (shape[1] == 4), "%d to a row" % shape[1])
		for other: Control in [game.hud.gun_panel, game.settings.open_button, game.hud.get_node("Minimap")]:
			check(not rect.intersects(other.get_global_rect()), "clear of %s" % other.name)
	game.touch._set_touch_mode(true)
	await frames(2)
	var touch_rect := bars.get_global_rect()
	check(bars.cell("thirst").position.y > 0 and touch_rect.size.x < 110, "touch meters use two compact rows")
	check(touch_rect.position.y >= game.hud.get_node("Minimap").get_global_rect().end.y and not touch_rect.intersects(game.settings.open_button.get_global_rect()), "touch meters sit under the map and clear of settings")
	game.touch._set_touch_mode(false)
	root.size = window

	player.use_vitals({}, {})
	player.take_damage(10.0)
	check(is_equal_approx(bars.filled("health"), 1.0 - 9.6 / 140.0), "the health bar shows a hit, less the 4% that a T-shirt and jeans take off")
	await frames(60 * 6)
	check(absf(player.max_thirst - player.thirst - player.thirst_loss / 10.0) < 0.02, "thirst runs down with time")
	check(absf(player.max_hunger - player.hunger - player.hunger_loss / 10.0) < 0.02, "and so does hunger")
	check(player.thirst < player.hunger and bars.filled("thirst") < 1.0, "thirst faster")
	player.thirst = 0.001
	player.hunger = 0.001
	var health := player.health
	await frames(60)
	check(player.thirst == 0.0 and player.hunger == 0.0 and player.health == health, "running out does no harm for now")

	# The backend's file is outside the project, but beside it in the repository.
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../backend/vitals.json")))
	for part in BodyHealth.PARTS:
		check(rules.health[part].max == player.body.most[part] and rules.health[part].hit_chance == player.body.hit_chance[part] and rules.health[part].get("loses", {}) == player.body.loses.get(part, {}), "the game and the backend agree on the %s" % part)
	for id in Condition.VITALS.slice(1):
		check(rules[id].max == player.get("max_" + id), "the game and the backend agree on the most %s" % id)
	check(rules.thirst.loss_per_minute == player.thirst_loss and rules.hunger.loss_per_minute == player.hunger_loss, "and on how fast thirst and hunger go")

	var record := PlayerRecord.new()
	record.player = player
	game.add_child(record)
	var kept_rules := PlayerRecord._rules
	PlayerRecord._has_begun = false
	rules.hunger.max = 50
	record.read(JSON.stringify({ "vitals": rules, "saved": { "health": { "head": 40, "torso": 20, "arms": 0, "legs": 5 }, "energy": 30, "thirst": 20, "hunger": 80 } }))
	await record.begin()
	check(player.vitals() == { "health": { "head": 25.0, "torso": 20.0, "arms": 0.0, "legs": 5.0 }, "energy": 30.0, "thirst": 20.0, "hunger": 50.0 }, "a page load carries on from what was saved, within the limits")
	player.died.disconnect(record.save)
	await record.begin()
	check(player.health == 140.0 and player.thirst == 100.0 and player.hunger == 50.0, "the next run starts full")
	player.died.disconnect(record.save)
	PlayerRecord._has_begun = false
	record.read(JSON.stringify({ "vitals": rules, "saved": { "health": { "head": 0, "torso": 0, "arms": 0, "legs": 0 }, "energy": 30, "thirst": 20, "hunger": 10 } }))
	await record.begin()
	check(player.health == 140.0 and player.thirst == 100.0, "and so does a page load after dying")
	player.died.disconnect(record.save)
	PlayerRecord._has_begun = false
	record.read(JSON.stringify({ "vitals": rules, "saved": { "health": 40, "energy": 30, "thirst": 20, "hunger": 10 } }))
	await record.begin()
	check(player.health == 140.0 and player.energy == 100.0, "what was saved before health had parts starts afresh")
	player.died.disconnect(record.save)
	record.read("<html>")
	await record.begin()
	check(player.health == 140.0, "a broken answer is ignored")
	PlayerRecord._rules = kept_rules
	game.free()


func test_environment_sound() -> void:
	var game := await new_game()
	game._clear_zombies()
	var sound: GameSound = game.sound
	var player: Player = game.player
	check(not sound._wind.playing and not sound._wind.stream.loop, "wind starts with quiet and cannot loop")
	sound._gust_in = 0.0
	sound._weather(true, 1.0)
	check(not sound._wind.playing, "no gust starts under cover")
	sound._weather(false, 0.1)
	check(sound._wind.playing, "in the open a gust can start")
	sound._weather(true, 1.0)
	check(not sound._wind.playing and sound._gust_in >= 13.0, "a building cuts off the wind and another gust waits")
	var before := sound._step
	player.jump()
	await frames(10)
	check(sound._airborne and sound._step == before, "no step in midair")
	await frames(35)
	check(not sound._airborne and sound._step % 2 != before % 2, "a landing plays one footfall")
	player.crouching = true
	sound._stride = 2.0
	sound._previous = player.global_position + Vector3.RIGHT * 0.05
	sound._walk(true, 1.0 / 60.0)
	check(sound._close.back().stream in GameSound.FLOOR and sound._close.back().volume_db < -33.0, "a crouched step on the floor is quiet")
	game.free()


func test_shot_effects() -> void:
	var game := await new_game()
	var player: Player = game.player
	var trail: BulletTrail = player._trails[0]
	player.gun = player.gun.duplicate()
	player.gun.power = 1.0
	# Level and clear of the yard, so that nothing cuts the flight short.
	player.global_position = Vector3(0, 50, 0)
	player.set_physics_process(false)
	player.shoot()
	var way := -player.global_basis.z
	check(game.sound._close.back().stream == GameSound.SHOTS[player.gun.id], "the shot plays the held gun's own sound")
	var weak_flash := player.muzzle_flash.scale.x
	var weak_trail := trail.scale.x
	check(player.muzzle_flash.visible and trail.visible, "a shot flashes and sends off a trail")
	await process_frame
	await process_frame
	var before := trail.global_position
	await process_frame
	await process_frame
	var moved := trail.global_position - before
	check(moved.dot(way) > 1.0 and moved.length() < 6.0, "the trail flies ahead (%.1f m in two frames)" % moved.dot(way))
	check(trail.scale.z < BulletTrail.LENGTH + 0.01, "it is a short line, not a ray")
	await frames(6)
	await process_frame
	check(not player.muzzle_flash.visible and trail.visible, "the flash is over before the trail lands")
	await frames(20)
	await process_frame
	check(not trail.visible, "the trail goes away")
	player.gun.power = 10.0
	player.shoot()
	var strong: BulletTrail = player._trails[1]
	check(player.muzzle_flash.scale.x > weak_flash * 2.0, "more power makes a much bigger flash")
	check(strong.scale.x > weak_trail and strong.scale.x < weak_trail * 2.0, "and a slightly thicker trail")
	# The inventory and settings pause the game, but leave it in view behind them.
	paused = true
	await frames(30)
	await process_frame
	check(not player.muzzle_flash.visible and not strong.visible, "a pause leaves neither hanging in the air")
	paused = false
	for effect: Node in player._trails + [player.muzzle_flash]:
		effect.process_mode = Node.PROCESS_MODE_DISABLED
	for i in Player.TRAIL_COUNT:
		player.shoot()
	await frames(30)
	await process_frame
	check(not player.muzzle_flash.visible and not player._trails.any(func(t: BulletTrail) -> bool: return t.visible), "nor do they hang when their nodes get no _process()")
	game.free()


func test_blood() -> void:
	var game := await new_game()
	AdminMenu.invincible = true
	var player: Player = game.player
	var blood: Blood = game.blood
	player.touch_mode = true
	game._clear_zombies()
	await frames(150)
	check(Blood.current == blood and not blood.visible, "with no blood about, nothing is drawn")
	player.aim_at(player.global_position + Vector3.FORWARD)
	player.shoot()
	check(not blood.visible, "a miss draws none")

	var zombie := dummy(game, player.global_position + Vector3(0, 0, -1.3))
	zombie.health = 1.0e6
	await frames(1)
	var pieces := func(hit: Callable) -> int:
		var before := blood._next
		hit.call()
		return posmod(blood._next - before, Blood.PIECES)
	player.gun.power = 2.0
	var weak: int = pieces.call(player.shoot)
	player.gun.power = 9.0
	var strong: int = pieces.call(player.shoot)
	check(weak > 0 and weak <= 12 and blood.visible, "a zombie that is shot bleeds a little (%d pieces)" % weak)
	check(strong > weak * 1.8, "and more from a stronger gun (%d)" % strong)
	player.gun.power = 2.0
	var hammer: MeleeWeapon = load("res://items/hammer.tres").duplicate()
	check(pieces.call(player.strike.bind(hammer)) > weak, "a blow draws more than a pistol")
	var clock := blood._clock
	blood.hold(1.0)
	blood._process(0.05)
	check(blood._clock - clock < 0.01, "blood hangs in the air while a blow lands")
	blood.hold(0.0)

	zombie.health = 1.0
	var dying: int = pieces.call(player.shoot)
	check(dying > weak * 2, "a death bleeds more than a hit (%d)" % dying)
	var pools := blood._next_pool
	await frames(260)
	check(blood._next_pool == pools + 1, "and leaves a pool under the body")

	var wall := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(6, 3, 0.2)
	wall.add_child(box)
	game.add_child(wall)
	var at := Vector3(0, 50.0, 0)
	wall.global_position = at + Vector3(0, 0, -1.1)
	await frames(2)
	check(blood._room(at, Vector3.FORWARD, 3.0, 0.4) < 1.05, "spatter stops at a wall")
	check(blood._room(at, Vector3.BACK, 3.0, 0.4) == 3.0, "but not the other way")
	for i in 60:
		blood.death(at, Vector3.FORWARD)
	check(blood._next < Blood.PIECES, "a massacre uses the oldest places again")
	blood._clock = blood._over_at
	blood._process(0.05)
	check(not blood.visible, "in time it is all gone")
	AdminMenu.invincible = false
	game.free()


## Whatever holds a body up, it must not stay on its feet.
func test_ragdolls_fall_over() -> void:
	var game := await new_game()
	for zombie: Zombie in get_nodes_of_type(game):
		zombie.free()
	seed(11)
	# A slot just wide enough to stand in, too narrow to fall down in.
	var here := Vector3(0, 0, 4)
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var wall := StaticBody3D.new()
		var box := CollisionShape3D.new()
		box.shape = BoxShape3D.new()
		box.shape.size = Vector3(1.2, 4, 0.1) if side.x == 0.0 else Vector3(0.1, 4, 1.2)
		wall.add_child(box)
		game.add_child(wall)
		wall.global_position = here + side * 0.42 + Vector3.UP * 2.0
	await frames(2)
	for kind: Zombie.Kind in Zombie.Kind.values():
		var zombie := dummy(game, here, kind)
		await frames(2)
		zombie.take_damage(1.0e6, Vector3(3, 0, 1), here + Vector3.UP * 1.45)
		var ragdoll: Ragdoll = get_nodes_in_group("ragdolls")[-1]
		while ragdoll.falling:
			await frames(1)
		var skeleton := ragdoll._skeleton
		var head := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("head")).origin).y
		check(head < 0.88 and ragdoll._age < 5.5, "a body stuck between walls comes down (kind %d, head %.2f m up after %.1f s)" % [kind, head, ragdoll._age])
		ragdoll.free()
	game.free()


## Wide bodies used to end up sitting on their belly, or leaning on a wall. It takes
## many deaths to see one, from weak hits above all. Every machine works the falls out a
## little differently, and the model bends a little unlike its physics, so the limit
## leaves room above `Ragdoll.SITTING`. The sitting bodies were at 0.6 to 1.0.
func test_ragdolls_lie_down() -> void:
	var game := await new_game()
	for zombie: Zombie in get_nodes_of_type(game):
		zombie.free()
	var open := Vector3(-20, 0, 24)
	var by_wall := Vector3(-20, 0, 34)
	var wall := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(6, 4, 0.2)
	wall.add_child(box)
	game.add_child(wall)
	wall.global_position = by_wall + Vector3(0, 2, -0.65)
	await frames(2)
	for kind: Zombie.Kind in Zombie.Kind.values():
		var steepest := 0.0
		var highest := 0.0
		var longest := 0.0
		for i in 40:
			seed(i)
			var here := open if i % 2 else by_wall
			var zombie := dummy(game, here, kind)
			zombie.set_physics_process(false)
			var clips: AnimationPlayer = zombie.model.get_node("Model/AnimationPlayer")
			match i % 5:
				1: zombie.model.walk(2.6)
				2: zombie.model.run(4.0)
				3: clips.play("attack")
				4: clips.play("hit")
			clips.advance(randf() * clips.current_animation_length)
			var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
			zombie.take_damage(1.0e6, way * 1.5, here + Vector3.UP * 1.5)
			var ragdoll: Ragdoll = get_nodes_in_group("ragdolls")[-1]
			while ragdoll.falling:
				await frames(1)
			var skeleton := ragdoll._skeleton
			var head := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("head")).origin)
			var hips := ragdoll.lies_at()
			steepest = maxf(steepest, (head.y - hips.y) / head.distance_to(hips))
			highest = maxf(highest, head.y)
			longest = maxf(longest, ragdoll._age)
			ragdoll.free()
		check(steepest < 0.6 and highest < 0.83, "every body lies down (kind %d, steepest %.2f, highest head %.2f m, longest %.1f s)" % [kind, steepest, highest, longest])
	game.free()


## Beside a car or a crate they used to end up bent over it, still on their feet, since
## the head was low above the hood. Here everything is measured from the ground.
func test_ragdolls_leave_their_feet() -> void:
	var game := await new_game()
	for zombie: Zombie in get_nodes_of_type(game):
		zombie.free()
	var here := Vector3(-20, 0, 24)
	var crate := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	crate.add_child(box)
	game.add_child(crate)
	var standing := 0
	for tall: float in [0.75, 0.95, 1.1]:
		box.shape.size = Vector3(6, tall, 1.2)
		crate.global_position = here + Vector3(0, tall / 2.0, -1.1)
		await frames(2)
		for i in 40:
			seed(i)
			var zombie := dummy(game, here, (i % 2) as Zombie.Kind)
			zombie.set_physics_process(false)
			var clips: AnimationPlayer = zombie.model.get_node("Model/AnimationPlayer")
			clips.advance(randf() * clips.current_animation_length)
			var way := Vector3.FORWARD.rotated(Vector3.UP, randf_range(-1.2, 1.2))
			zombie.take_damage(1.0e6, way * [1.5, 2.5, 4.0, 6.0][i % 4], here + Vector3.UP * 1.45)
			var ragdoll: Ragdoll = get_nodes_in_group("ragdolls")[-1]
			while ragdoll.falling:
				await frames(1)
			var skeleton := ragdoll._skeleton
			var place := func(bone: String) -> Vector3: return skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
			var head: Vector3 = place.call("head")
			var hips: Vector3 = place.call("hips")
			var legs := INF
			for side: String in ["R", "L"]:
				var hip: Vector3 = place.call("thigh_" + side)
				var foot: Vector3 = place.call("foot_" + side)
				legs = minf(legs, (hip.y - foot.y) / hip.distance_to(foot))
			if legs > 0.7 or (head.y - hips.y) / head.distance_to(hips) > 0.7:
				standing += 1
			ragdoll.free()
	# Every machine works the falls out a little differently. It was 20, and is now 0 or 1.
	check(standing <= 4, "nobody dies on their feet beside a car or a crate (%d of 120)" % standing)
	game.free()


## One killed while getting up is folded further than its joints like. They used to spring
## back and throw it over the houses, or through the ground.
func test_ragdolls_from_any_pose() -> void:
	var game := await new_game()
	for zombie: Zombie in get_nodes_of_type(game):
		zombie.free()
	for kind: Zombie.Kind in [Zombie.Kind.MALE, Zombie.Kind.FAT_FEMALE, Zombie.Kind.MUSCULAR_MALE, Zombie.Kind.CRAWLER]:
		var flung := 0
		var highest := 0.0
		var deaths := 0
		for clip: String in Corpse.LYING + Corpse.SITTING + ["attack", "hit"]:
			for i in 8:
				seed(i)
				var zombie := dummy(game, Vector3(-20, 0, 24), kind)
				zombie.set_physics_process(false)
				var clips: AnimationPlayer = zombie.model.get_node("Model/AnimationPlayer")
				clips.play(clip)
				clips.seek(clips.current_animation_length * (i + 0.5) / 8.0, true)
				var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
				zombie.take_damage(1.0e6, way * 2.0, zombie.global_position + Vector3.UP)
				deaths += 1
				var ragdoll: Ragdoll = get_nodes_in_group("ragdolls")[-1]
				var top := 0.0
				while ragdoll.falling:
					await frames(1)
					var hips := ragdoll.lies_at().y
					top = maxf(top, hips)
					highest = maxf(highest, hips)
				if top > 2.0 or absf(ragdoll.lies_at().y) > 0.7:
					flung += 1
				ragdoll.free()
		check(flung == 0, "no body is flung away, whatever it was doing (kind %d, %d of %d, highest hips %.1f m)" % [kind, flung, deaths, highest])
	game.free()


func test_magazine() -> void:
	var game := await new_game()
	var player: Player = game.player
	var reload_frames := ceili(player.gun.reload_time * Engine.physics_ticks_per_second) + 2
	var panel: GunPanel = game.hud.gun_panel
	check(panel.visible and panel.gun_name.text == "Beretta 21A Bobcat", "the panel shows the gun")
	check(panel.ammo.text == "7 / 7", "and a full magazine")
	Input.action_press("shoot")
	await frames(2)
	Input.action_release("shoot")
	await frames(6)
	check(player.ammo == 6 and panel.ammo.text == "6 / 7", "a shot uses one round")
	Input.action_press("reload")
	await frames(2)
	Input.action_release("reload")
	check(player.is_reloading(), "R reloads early")
	await frames(reload_frames)
	check(player.ammo == 7 and not player.is_reloading(), "reloading fills the magazine")
	Input.action_press("shoot")
	while not player.is_reloading():
		await physics_frame
	check(player.ammo == 0, "it reloads by itself when empty")
	await frames(30)
	check(player.ammo == 0, "and cannot fire while reloading")
	Input.action_release("shoot")
	await frames(reload_frames - 30)
	check(player.ammo == 7, "then it is full again")
	player.ammo = 3
	touch(0, panel.get_global_rect().get_center(), true)
	await frames(2)
	check(player.is_reloading() and game.touch._fingers.is_empty(), "tapping the panel reloads without moving")
	touch(0, Vector2.ZERO, false)
	await frames(reload_frames)

	var button: ReloadButton = game.touch.reload_button
	touch(0, button.get_global_rect().get_center(), true)
	await frames(2)
	check(not player.is_reloading() and button.modulate.a < 1.0, "the reload button is faint and does nothing with a full magazine")
	touch(0, Vector2.ZERO, false)
	player.ammo = 3
	await frames(2)
	check(button.modulate.a == 1.0, "it lights up once a round is gone")
	touch(0, button.get_global_rect().get_center(), true)
	await frames(2)
	check(player.is_reloading() and game.touch._fingers.is_empty() and player.ammo == 3, "tapping it reloads without aiming or firing")
	touch(0, Vector2.ZERO, false)
	await frames(reload_frames)
	check(player.ammo == 7, "and fills the magazine")
	var screen := game.get_viewport().get_visible_rect()
	var place := button.get_global_rect()
	check(screen.encloses(place) and place.position.x > screen.size.x / 2.0, "it is on the right side")
	game.hud.actions.offer(["start", "leave"] as Array[String])
	for other: Control in [game.touch.sprint_button, game.hud.actions, game.settings.open_button, game.hud.gun_panel, game.hud.hotbar]:
		check(not place.intersects(other.get_global_rect()), "clear of %s" % other.name)
	game.hud.actions.offer([] as Array[String])
	await frames(2) # deliver the release here, or the next test's game gets it
	game.free()


func test_weapon_sizes() -> void:
	var bobcat: Gun = load("res://guns/bobcat.tres")
	var m1911: Gun = load("res://guns/m1911.tres")
	var hammer: MeleeWeapon = load("res://items/hammer.tres")
	check(absf(bobcat.real_length() - 0.125) < 0.005 and absf(m1911.real_length() - 0.216) < 0.005, "pistols are drawn at their real length")
	check(absf(hammer.real_length() - hammer.length) < 0.005, "the hammer's picture is as long as the hammer")
	var knife: MeleeWeapon = load("res://items/pocket_knife.tres")
	check(absf(knife.real_length() - knife.length) < 0.005, "and so is the pocket knife's")
	var room := ItemSlot.size_of(true, 1.0) - Vector2.ONE * 2.0 * ItemSlot.WEAPON_MARGIN
	for weapon: Item in [bobcat, m1911, hammer, knife]:
		var drawn := weapon.icon.get_size() * ItemSlot.WEAPON_SCALE
		check(drawn.x <= room.x and drawn.y <= room.y, "%s fits a weapon slot at the scale all share" % weapon.name)

	var game := await new_game()
	var model: PlayerModel = game.player.model
	for item: Item in Item.all():
		if not item.is_weapon():
			continue
		check(PlayerModel.WEAPONS.has(item.id), "%s has a model of its own" % item.name)
		model.hold(item)
		var in_hand: MeshInstance3D = model.get_node("Model/Skeleton3D/" + PlayerModel.WEAPONS[item.id])
		var box := in_hand.mesh.get_aabb().size
		var long := maxf(box.y, box.z) / PlayerModel.HELD_SCALE
		check(in_hand.visible and absf(long / item.real_length() - 1.0) < 0.08, "which is a quarter larger than life in the hand (%.3f m, really %.3f)" % [long, item.real_length()])
	game.free()


func test_gun_stats() -> void:
	# The backend's own file, so the copies the game falls back on cannot drift from it.
	var guns: Array = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../backend/guns.json")))
	var ids := []
	for stats: Dictionary in guns:
		ids.append(stats.id)
		var path := "res://guns/%s.tres" % stats.id
		check(ResourceLoader.exists(path), "the backend's %s is in the game" % stats.id)
		if ResourceLoader.exists(path):
			var gun: Gun = load(path)
			for key: String in stats:
				check(gun.get(key) == stats[key], "its %s is the same in both (%s, %s)" % [key, gun.get(key), stats[key]])
	for file in ResourceLoader.list_directory("res://guns"):
		if file.ends_with(".tres"):
			check(ids.has(file.get_basename()), "the game's %s is in the backend" % file.get_basename())

	var game := await new_game()
	var player: Player = game.player
	check(is_equal_approx(load("res://guns/m1911.tres").knockback(), 5.0), "the M1911 throws bodies at 5 m/s")
	var served := ServedStats.new()
	game.add_child(served)
	served.loaded.connect(player.refresh_gun)
	served.read("<html>Bad gateway</html>")
	check(player.gun.damage == 9.0 and player.ammo == 7, "a broken answer changes nothing")
	served.read('{"guns": [{"id": "bobcat", "name": "Test gun", "type": "rifle", "damage": 40, "magazine_size": 20, "power": 6, "standing_accuracy": 8, "moving_accuracy": 3, "vertical_recoil": 4, "horizontal_recoil": 2, "sway": 1.5, "ammo_type": ".308", "fire_interval": 0.1, "reload_time": 2.5, "hearing_range": 40}]}')
	await process_frame
	await process_frame # the first one comes before the panel redraws
	var gun := player.gun
	check(gun.name == "Test gun" and gun.type == "rifle" and gun.damage == 40.0 and gun.power == 6.0 and gun.standing_accuracy == 8.0 and gun.moving_accuracy == 3.0 and gun.vertical_recoil == 4.0 and gun.horizontal_recoil == 2.0 and gun.sway == 1.5 and gun.ammo_type == ".308" and gun.fire_interval == 0.1 and gun.reload_time == 2.5 and gun.hearing_range == 40.0, "the backend's stats are used")
	check(game.hud.gun_panel.ammo.text == "20 / 20", "a full magazine stays full at its new size")
	player.ammo = 15
	served.read('{"guns": [{"id": "bobcat", "damage": -5, "magazine_size": 10, "power": 99, "standing_accuracy": -3, "vertical_recoil": -1, "sway": 99, "reload_time": 0}]}')
	check(player.ammo == 10 and gun.damage == 40.0 and gun.power == 10.0 and gun.standing_accuracy == 1.0 and gun.moving_accuracy == 3.0 and gun.vertical_recoil == 0.0 and gun.sway == 5.0 and gun.reload_time == 2.5, "a smaller magazine holds less, and senseless numbers are not used")
	game.free()
	game = await new_game()
	check(game.player.gun.magazine_size == 10 and game.player.ammo == 10, "the next run starts with them")
	game.free()
	ServedStats._by_id = {}


func test_accuracy() -> void:
	var game := await new_game()
	AdminMenu.invincible = true
	game._clear_zombies()
	var player: Player = game.player
	player.set_physics_process(false)
	seed(11)
	# High above the yard, so that nothing else is in the way.
	player.global_position = Vector3(0, 50, 0)
	var hits := {}
	var landed := [0]
	player.fired.connect(func(_gun: Gun, _to: Vector3, hit: Zombie, _in_head: bool) -> void: landed[0] += int(hit != null))
	for far: float in [4.0, 20.0]:
		var zombie := dummy(game, Vector3(0, 50, -far))
		await frames(2)
		player.aim_at(zombie.global_position)
		for accuracy: float in [10.0, 6.0, 1.0]:
			player.gun.standing_accuracy = accuracy
			zombie.health = 1.0e6
			landed[0] = 0
			for i in 200:
				player.shoot()
			hits[[far, accuracy]] = landed[0]
		zombie.free()
	print("     hits out of 200 by [distance, accuracy]: %s" % hits)
	check(hits[[4.0, 10.0]] == 200 and hits[[20.0, 10.0]] == 200, "accuracy 10 never misses")
	check(hits[[4.0, 6.0]] == 200, "a pistol does not miss up close")
	check(hits[[20.0, 6.0]] < 190 and hits[[20.0, 6.0]] > 80, "but sometimes does from far off")
	check(hits[[20.0, 1.0]] < hits[[20.0, 6.0]] - 30, "and a less accurate gun misses more")
	AdminMenu.invincible = false
	game.free()


func test_headshots() -> void:
	var game := await new_game()
	game._clear_zombies()
	var player: Player = game.player
	player.set_physics_process(false)
	player.global_position = Vector3(0, 50, 0)
	var heads := [0]
	player.fired.connect(func(_gun: Gun, _to: Vector3, _zombie: Zombie, in_head: bool) -> void: heads[0] += int(in_head))
	seed(12)

	# From above, how far a shot strays up decides.
	var shares := {}
	for kind: Zombie.Kind in Zombie.Kind.values():
		for far: float in [4.0, 10.0]:
			var zombie := dummy(game, Vector3(0, 50, -far), kind)
			zombie.set_physics_process(false)
			await frames(3)
			player.aim_at(zombie.global_position)
			player.gun.standing_accuracy = 6.0
			zombie.health = 1.0e6
			heads[0] = 0
			var landed := 0
			var before := zombie.health
			for i in 200:
				player.shoot()
				landed += int(zombie.health < before)
				before = zombie.health
			shares[[Zombie.Kind.keys()[kind], far]] = heads[0]
			check(is_equal_approx(1.0e6 - zombie.health, player.gun.damage * (landed + heads[0] * 0.5)), "headshots do half as much again")
			make_exact(player.gun)
			heads[0] = 0
			player.shoot()
			check(heads[0] == 0, "a shot that does not stray hits the chest")
			zombie.free()
	print("     headshots out of 200 from above: %s" % shares)
	check(shares.values().all(func(count: int) -> bool: return count > 8 and count < 80), "some shots hit the head, of any kind of zombie")

	# Through the player's eyes, the crosshair decides.
	await see_first_person(game)
	player.touch_mode = false
	for kind: Zombie.Kind in Zombie.Kind.values():
		var zombie := dummy(game, Vector3(0, 50, -4), kind)
		zombie.set_physics_process(false)
		await frames(3)
		var eyes := player.global_position + Vector3.UP * Player.EYE_HEIGHT
		var radius := zombie.model.head_radius()
		for try: Array in [[Vector3.ZERO, true], [Vector3.UP * radius * 0.8, true], [Vector3.DOWN * radius * 1.3, false], [Vector3.RIGHT * radius * 1.3, false]]:
			var way := eyes.direction_to(zombie.model.head() + try[0])
			player.look = Vector2(atan2(-way.x, -way.z), asin(way.y))
			zombie.health = 1.0e6
			heads[0] = 0
			player.shoot()
			check(heads[0] == int(try[1]) and (not try[1] or is_equal_approx(1.0e6 - zombie.health, player.gun.damage * 1.5)),
				"%s: a shot %.2f m from the middle of its head %s" % [Zombie.Kind.keys()[kind], try[0].length(), "is a headshot" if try[1] else "is not"])
		zombie.free()
	await see_first_person(game, false)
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


func test_zombies_fill_the_map() -> void:
	var game := await new_game()
	var town: Town = game.town
	check(game.horde.populated.size() == town.chunks.size(), "every built chunk gets its zombies")
	var player_at: Vector3 = game.player.global_position
	var outdoors := get_nodes_of_type(game).filter(func(z: Zombie) -> bool: return town.building_at(z.global_position) < 0)
	check(outdoors.all(func(z: Zombie) -> bool: return z.global_position.distance_to(player_at) >= Horde.MIN_SPAWN_DISTANCE - 0.01), "none appear in sight of the player")
	check(not game.hud.has_node("Status") and not game.hud.has_node("Health"), "no wave, zombie or kill counters")
	# Leaving a chunk takes its waiting zombies away; coming back fills it again.
	var chunk: Vector2i = town.chunks.keys()[0]
	var in_chunk := func() -> int: return get_nodes_of_type(game).filter(func(z: Zombie) -> bool: return not z.is_queued_for_deletion() and WorldMap.chunk_of(Vector2(z.global_position.x, z.global_position.z)) == chunk).size()
	var before: int = in_chunk.call()
	game.horde.empty(chunk)
	check(in_chunk.call() == 0 and not game.horde.populated.has(chunk), "a chunk left behind is emptied")
	await frames(1)
	game.horde.populate(chunk)
	check(in_chunk.call() == before, "and filled again on the way back (%d)" % before)
	game.free()

	# The hotbar: two weapons and two hands.
	game = await new_game()
	var bar: Hotbar = game.hud.hotbar
	await frames(1)
	check(bar._slots.size() == 4 and bar._slots[0].item == game.player.gun and bar._slots[1].item == game.player.items[1] and game.player.items[1] is MeleeWeapon, "four slots, the gun in the first and a melee weapon in the second")
	var places := bar._slots.map(func(s: ItemSlot) -> Vector2: return s.position)
	for i in range(1, places.size()):
		check(places[i].y == places[0].y and places[i].x > bar._slots[i - 1].get_rect().end.x, "quick slots in one row with no overlap")
	var screen := game.get_viewport().get_visible_rect()
	check(absf(bar.get_global_rect().get_center().x - screen.get_center().x) < 2.0 and screen.end.y - bar.get_global_rect().end.y < 20.0, "at the bottom middle")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_2
	key.pressed = true
	Input.parse_input_event(key)
	await frames(2)
	check(bar.selected == 1 and not game.player.holding_gun, "2 picks the second slot, which holds nothing to fire")
	key.physical_keycode = KEY_1
	Input.parse_input_event(key)
	await frames(2)
	check(bar.selected == 0 and game.player.holding_gun, "1 takes the gun back")
	game.free()


## Opening the bag beside the hotbar and moving things about in it.
## Supplies are real items, and can be used in the same panel as the field dressing.
func test_survival_supplies() -> void:
	print("Survival supplies")
	var supplies := {
		"water_bottle": ["thirst", 35.0, Vector2i(1, 2)],
		"bandages": ["health", 15.0, Vector2i.ONE],
		"bandaids": ["health", 5.0, Vector2i.ONE],
		"canned_beans": ["hunger", 30.0, Vector2i.ONE],
		"bag_of_chips": ["hunger", 15.0, Vector2i(1, 2)],
	}
	var game := await new_game()
	var player: Player = game.player
	var bag: Inventory = game.hud.inventory
	var carried := player.belongings
	for id: String in supplies:
		var kind := load("res://items/%s.tres" % id) as Consumable
		check(kind != null and kind.icon != null and kind.icon.get_image().detect_alpha() != Image.ALPHA_NONE and not kind.is_weapon(), "%s has its own textured item" % id)
		check(kind.restores == supplies[id][0] and kind.amount == supplies[id][1] and kind.bag_size() == supplies[id][2], "%s has the right effect and size" % id)
		check(game.admin.item_buttons.has(id), "%s is available in the admin menu" % id)
		var me := ServerPlayer.new()
		var place := me.give(id)
		var restored := Belongings.new()
		restored.restore(JSON.parse_string(JSON.stringify(me.belongings.save())))
		check(place == Belongings.slot(2) and restored.at(place).id == id, "%s is given by the server and survives serialization" % id)

	bag.open()
	await frames(1)
	var use := func(id: String, target: Vector2, dragging: bool) -> void:
		var place: Vector3i = game.hud.hotbar.give(load("res://items/%s.tres" % id))
		bag.refresh()
		var start: Vector2 = bag._slots[place].get_global_rect().get_center()
		touch(1, start, true)
		if dragging:
			drag(1, target)
		touch(1, target if dragging else start, false)
		if not dragging:
			touch(1, target, true)
			touch(1, target, false)
		await frames(2)
	var hydration := bag._area.global_position + bag._resource_rect("thirst").get_center()
	var food := bag._area.global_position + bag._resource_rect("hunger").get_center()
	var arm: Vector2 = bag._area.global_position + bag._bars.arms.get_center()
	player.thirst = 30.0
	player.hunger = 60.0
	player.body.left.arms = 5.0
	await use.call("water_bottle", hydration, false)
	check(player.thirst == 65.0 and not carried.has("water_bottle"), "tap a bottle then hydration to drink it")
	await use.call("canned_beans", food, true)
	check(player.hunger == 90.0 and not carried.has("canned_beans"), "drag beans to food to eat them")
	await use.call("bag_of_chips", food, false)
	check(player.hunger == player.max_hunger and not carried.has("bag_of_chips"), "chips are consumed and hunger cannot exceed its maximum")
	await use.call("bandages", arm, true)
	check(player.body.left.arms == 20.0 and not carried.has("bandages"), "gauze heals only the chosen body part")
	await use.call("bandaids", arm, false)
	check(player.body.left.arms == 25.0 and not carried.has("bandaids"), "adhesive bandages heal a smaller amount")
	await use.call("water_bottle", food, true)
	check(player.thirst == 65.0 and carried.has("water_bottle"), "a wrong target cannot spend the bottle")
	player.thirst = player.max_thirst
	var water := carried.all().filter(func(item: Item) -> bool: return item.id == "water_bottle")[0] as Item
	check(not player.consume("thirst", carried.find(water)) and carried.has("water_bottle"), "a full vital does not waste supplies")
	var me := ServerPlayer.new()
	me.condition.thirst = 50.0
	var place := me.give("water_bottle")
	var told := { "do": "consume", "target": "thirst", "from": [float(place.x), float(place.y), float(place.z)], "version": float(me.version) }
	me.act(told)
	me.act(told)
	check(me.condition.thirst == 85.0 and not me.belongings.has("water_bottle") and me.version == int(told.version) + 1, "the server restores only once and refuses a repeated use")
	place = me.give("bag_of_chips")
	told.version = float(me.version)
	told.from = [float(place.x), float(place.y), float(place.z)]
	me.act(told)
	check(me.belongings.has("bag_of_chips") and me.condition.thirst == 85.0, "the server refuses the wrong type of supply")
	bag.close()
	await frames(1)
	game.free()


func test_inventory() -> void:
	var game := await new_game()
	var player: Player = game.player
	var carried := player.belongings
	var bar: Hotbar = game.hud.hotbar
	var bag: Inventory = game.hud.inventory
	var middle := func(place: Vector3i) -> Vector2: return bag._slots[place].get_global_rect().get_center()
	var pack := Belongings.slot_for("backpack")
	var in_pack := func(x: int, y: int) -> Vector3i: return Vector3i(pack, x, y)
	var pistol := player.gun
	check(carried.worn() == ["shirt", "pants"] and player.items[Belongings.slot_for("shirt")].id == "tshirt" and player.items[Belongings.slot_for("pants")].id == "jeans", "a run starts in only a T-shirt and jeans")
	player.items[1] = null
	bar.give(load("res://items/hammer.tres"))
	bar.give(Item.new())
	var hammer := player.items[1]
	var thing := player.items[2]
	await frames(2)
	check(bar.bag.get_global_rect().position.x > bar._slots[3].get_global_rect().end.x, "the bag is right of the slots")
	# The left thumb stays on the stick meanwhile.
	touch(0, Vector2(100, 400), true)
	drag(0, Vector2(100, 340))
	await frames(2)
	touch(1, bar.bag.get_global_rect().get_center(), true)
	await frames(2)
	touch(1, bar.bag.get_global_rect().get_center(), false)
	await frames(2)
	check(bag.is_open() and paused and player.move_stick == Vector2.ZERO, "a second finger on it opens the inventory, pauses and lets go of the stick")
	check(bag._words.text.is_empty(), "it does not explain itself")
	check(bag._slots.size() == 4 + 5 + 8, "it has the hotbar, five slots for gear, and the room in what is worn")
	var tap := func(at: Vector2) -> void:
		touch(1, at, true)
		touch(1, at, false)
		await frames(2)
	var bounds := bag._area.get_global_rect()
	await tap.call(middle.call(Belongings.slot(Belongings.slot_for("shirt"))))
	check(bag._storage == Belongings.slot_for("pants"), "a shirt without pockets leaves the jeans open")
	carried.add(load("res://gear/backpack.tres").duplicate())
	carried.add(load("res://gear/vest.tres").duplicate())
	bag._show_items()
	await frames(1)
	var rects := bag._slots.values().map(func(s: ItemSlot) -> Rect2: return s.get_global_rect())
	rects.append(bag._close.get_global_rect())
	check(not game.settings.open_button.is_visible_in_tree(), "the gear button goes away, as the inventory needs its place")
	var screen := root.get_visible_rect()
	check(rects.all(func(r: Rect2) -> bool: return screen.encloses(r) and rects.filter(func(o: Rect2) -> bool: return o.intersects(r)).size() == 1), "wearing everything, it fits the screen and nothing overlaps")
	var jeans_worn := player.items[Belongings.slot_for("pants")]
	player.items[Belongings.slot_for("pants")] = load("res://gear/cargo_pants.tres").duplicate()
	bag._show_items()
	await frames(1)
	rects = bag._slots.values().map(func(s: ItemSlot) -> Rect2: return s.get_global_rect())
	check(rects.all(func(r: Rect2) -> bool: return screen.encloses(r) and rects.filter(func(o: Rect2) -> bool: return o.intersects(r)).size() == 1), "and so it does with cargo pants, the highest")
	check(bag._summary.text.ends_with("0 / 49") and not bag._summary.get_global_rect().intersects(bag._close.get_global_rect()), "storage counts all pockets and leaves the close button clear")
	var pocket_at := func(x: int, y: int) -> Vector2: return bag._slots[Belongings.cell(Belongings.slot_for("pants"), Vector2i(x, y))].position
	check(pocket_at.call(2, 0).y == pocket_at.call(0, 0).y and pocket_at.call(0, 2).x == pocket_at.call(0, 0).x and pocket_at.call(2, 2) == Vector2(pocket_at.call(2, 0).x, pocket_at.call(0, 2).y), "whose four pockets make a square")
	player.items[Belongings.slot_for("pants")] = jeans_worn
	bag._show_items()
	await frames(1)
	await tap.call(middle.call(Belongings.slot(pack)))
	check(bag._storage == pack and bag._slots.size() == 9 + 25 and bag._area.get_global_rect() == bounds, "only the backpack opens and both cards stay fixed")
	check(bag._slots[in_pack.call(0, 0)].global_position.x > bag._body.get_global_rect().end.x, "with the body on the left")

	var drop := func(from: Vector3i, to: Vector3i) -> void:
		touch(1, middle.call(from), true)
		drag(1, middle.call(from).lerp(middle.call(to), 0.5))
		drag(1, middle.call(to))
		touch(1, middle.call(to), false)
		await frames(2)
	for kind in Item.all():
		if kind is Gun and kind.type == "pistol":
			check(kind.bag_size() == Vector2i(2, 2), "%s takes 2x2 cells" % kind.name)
	check(hammer.bag_size() == Vector2i(3, 1), "the hammer takes three in a row")
	var rifle: Item = load("res://guns/ruger1022.tres").duplicate()
	check(rifle.bag_size() == Vector2i(5, 2) and carried.fits(in_pack.call(0, 2), rifle, false), "a rifle takes 5x2 cells, which a backpack has room for")

	await drop.call(Belongings.slot(1), in_pack.call(1, 0))
	check(player.items[1] == null and carried.at(in_pack.call(0, 0)) == hammer and player.held == null, "dragging a weapon to the backpack takes it out of the hand")
	check(bar._slots[1].item == null, "and the hotbar shows that")
	check(not bag._slots[in_pack.call(1, 0)].visible and not bag._slots[in_pack.call(2, 0)].visible, "it is one slot of three cells")
	check(bag._summary.text.ends_with("4 / 41"), "storage counts the hammer and the starting dressing")
	await tap.call(middle.call(in_pack.call(0, 0)))
	check(hammer.turned and hammer.extent() == Vector2i(1, 3) and carried.find(hammer) == in_pack.call(0, 0), "a tap turns it")
	await tap.call(middle.call(in_pack.call(0, 0)))
	check(not hammer.turned, "and another turns it back")
	carried.move(in_pack.call(0, 0), in_pack.call(2, 4))
	await tap.call(middle.call(in_pack.call(2, 4)))
	check(hammer.turned and carried.find(hammer) == in_pack.call(2, 2), "at the bottom it moves up to have room to stand")
	var shirt := Belongings.slot_for("shirt")
	check(not carried.can_move(carried.find(hammer), Vector3i(shirt, 0, 0)), "a T-shirt has no room")
	var pants := Belongings.slot_for("pants")
	var jeans := carried.gear_in(pants)
	check(jeans.cells_of_room().all(func(c: Vector2i) -> bool: return not carried.fits(Belongings.cell(pants, c), hammer, false) and not carried.fits(Belongings.cell(pants, c), hammer, true)), "nor does it fit in jeans, whose pockets are 2x2")
	check(jeans.cells_of_room().filter(func(c: Vector2i) -> bool: return carried.fits(Belongings.cell(pants, c), pistol)).size() == 2, "a pistol fits in each pocket, but not across the two")
	var vest_slot := Belongings.slot(Belongings.slot_for("vest"))
	await drop.call(in_pack.call(2, 2), vest_slot)
	check(bag._storage == vest_slot.x and not bag._slots.has(in_pack.call(0, 0)), "dragging onto a vest switches the grid")
	check(carried.find(hammer).x == Belongings.slot_for("vest") and not hammer.turned, "in the vest, which is two cells high, it lies down by itself")
	await tap.call(middle.call(carried.find(hammer)))
	check(not hammer.turned and bag._words.text.contains("no room"), "and there is no room to turn it there")

	await drop.call(carried.find(hammer), Belongings.slot(3))
	check(player.items[3] == null and carried.find(hammer) != Belongings.NOWHERE, "a weapon does not go in the hands")
	await drop.call(Belongings.slot(2), Belongings.slot(1))
	check(player.items[2] == thing and player.items[1] == null, "nor anything else in a weapon slot")
	touch(1, middle.call(carried.find(hammer)), true)
	drag(1, middle.call(Belongings.slot(pack)))
	await frames(1)
	check(bag._storage == pack and carried.find(hammer).x == vest_slot.x, "hovering while dragging opens the pack before moving the hammer")
	var target_cell: Vector2 = middle.call(in_pack.call(1, 0))
	drag(1, target_cell)
	touch(1, target_cell, false)
	await frames(2)
	await drop.call(in_pack.call(0, 0), Belongings.slot(0))
	check(player.items[0] == hammer and carried.at(in_pack.call(0, 0)) == pistol, "dropping on a full slot swaps the two")
	check(carried.move(Belongings.slot(2), in_pack.call(3, 0)) and carried.move(in_pack.call(0, 0), in_pack.call(2, 0)), "a pistol dropped partly on a small thing")
	check(carried.at(in_pack.call(2, 0)) == pistol and carried.at(in_pack.call(0, 0)) == thing, "trades places with it")
	carried.gear_in(pack).contents[Vector2i(3, 3)] = Item.new()
	carried.gear_in(pack).contents[Vector2i(4, 3)] = Item.new()
	check(not carried.can_move(in_pack.call(2, 0), in_pack.call(3, 3)) and carried.at(in_pack.call(2, 0)) == pistol, "it cannot go where it would lie on two things")

	# Taking gear off.
	var backpack := carried.gear_in(pack)
	check(not carried.can_move(Belongings.slot(pack), in_pack.call(0, 0)), "a backpack does not go inside itself")
	await drop.call(Belongings.slot(pack), Belongings.slot(3))
	check(player.items[3] == backpack and backpack.contents.size() == 4 and not bag._slots.has(in_pack.call(0, 0)), "taken off, it keeps its things and its room is gone")
	check(not carried.fits(Belongings.slot(Belongings.slot_for("vest")), backpack), "it cannot be worn as something else")
	await drop.call(Belongings.slot(3), Belongings.slot(pack))
	await tap.call(middle.call(Belongings.slot(pack)))
	check(carried.at(in_pack.call(2, 0)) == pistol and bag._slots.has(in_pack.call(0, 0)), "put on again, all is where it was")
	var other: Gear = load("res://gear/backpack.tres").duplicate()
	player.items[2] = other
	check(carried.move(Belongings.slot(2), Belongings.slot(pack)) and player.items[2] == backpack, "another one swaps with it")
	carried.move(Belongings.slot(2), Belongings.slot(pack))
	player.items[2] = null
	bag._show_items()
	await drop.call(in_pack.call(2, 0), Belongings.slot(1))
	check(player.items[1] == pistol, "a pistol goes back in the hotbar")

	check(bag._inventory.visible and bag._body.visible and bag._bars.keys() == BodyHealth.PARTS, "health and gear share one panel")
	check(bag._bars.values().all(func(b: Rect2) -> bool: return Rect2(Vector2.ZERO, bag._area.size).encloses(b) and not bag._body.get_rect().intersects(b)), "body bars fit beside the character")
	check(bag._slots.values().all(func(slot: ItemSlot) -> bool: return slot.global_position.x >= bag._area.global_position.x + Inventory.RIGHT), "all equipment and storage are on the right")
	var medicine: Item = carried.all().filter(func(item: Item) -> bool: return item.id == "dressing")[0]
	await tap.call(middle.call(Belongings.slot(pants)))
	check(bag._storage == pants and bag._storage_name.text.ends_with("1 / 8") and bag._area.get_global_rect() == bounds, "jeans show their own capacity without resizing")
	var medicine_at: Vector2 = middle.call(carried.find(medicine))
	await tap.call(medicine_at)
	await tap.call(bag._area.global_position + bag._bars.head.get_center())
	check(carried.has("dressing"), "full health does not waste a dressing")
	player.body.left.arms = 0.0
	player.body.left.legs = 31.0
	await tap.call(medicine_at)
	await tap.call(bag._area.global_position + bag._bars.arms.get_center())
	check(player.body.left.arms == 20.0 and player.body.left.legs == 31.0 and not carried.has("dressing"), "treatment consumes one dressing and restores only the selected part")
	var dressing := player.take_item(load("res://items/dressing.tres"))
	bag.refresh()
	var target: Vector2 = bag._area.global_position + bag._bars.legs.get_center()
	touch(1, middle.call(dressing), true)
	drag(1, target)
	touch(1, target, false)
	await frames(2)
	check(player.body.left.legs == player.body.most.legs and not carried.has("dressing"), "dragging medicine onto a limb caps healing at its maximum")
	bar.select(1)
	touch(0, Vector2(100, 340), false)
	var way_out := bag._close.get_global_rect().get_center()
	touch(1, way_out, true)
	touch(1, way_out, false)
	await frames(2)
	check(not bag.is_open() and not paused and game.touch.enabled and player.touch_mode, "the cross closes it and play goes on")

	var key := InputEventKey.new()
	key.physical_keycode = KEY_I
	key.pressed = true
	Input.parse_input_event(key)
	await frames(2)
	check(bag.is_open(), "I opens it as well")
	game.settings.toggle()
	check(not bag.is_open() and paused, "the settings take its place")
	bag.open()
	check(not bag.is_open(), "and keeps it shut")
	game.settings.toggle()
	player.take_damage(1.0e6, "head")
	bag.open()
	check(not bag.is_open() and not paused, "the dead cannot open it")
	game.free()


func test_same_seed_same_arena() -> void:
	var layouts: Array = []
	for seed_value: int in [42, 42, 43]:
		var game := await new_game(seed_value)
		var layout: Array = game.town.world.crates.map(func(c: Dictionary) -> Rect2: return c.rect)
		layout.append_array(get_nodes_of_type(game).map(func(z: Zombie) -> Array: return [z.position, z.kind, z.walk, z.speed]))
		layout.append_array(get_nodes_in_group("corpses").map(func(c: Corpse) -> Array: return [c.position, c.kind, c.clip, c.rises]))
		layouts.append(layout)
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


## Goes over to first person, or back, without saving it on this computer.
func see_first_person(game: Node3D, on := true) -> void:
	FirstPerson.wanted = on
	game.first_person.refresh()
	await frames(3)
	await process_frame


func test_first_person() -> void:
	var game := await new_game()
	var player: Player = game.player
	var camera := root.get_camera_3d()
	var from_above := camera.global_transform
	var zombie := keep_one_zombie(game)
	zombie.set_physics_process(false)
	zombie.max_health = 1.0e6
	zombie.health = zombie.max_health
	player.global_position = Vector3.ZERO
	await see_first_person(game)
	player.global_position = Vector3(0, 0, -7.0) # just outside the front wall, which is north
	await frames(2)
	player.look = Vector2.ZERO
	game.first_person.face_open()
	check(absf(player.look.x) > 1.0, "a run does not begin facing a wall (%.1f)" % player.look.x)
	player.look = Vector2.ZERO
	player.global_position = Vector3.ZERO
	await frames(3)
	await process_frame
	check(camera.global_position.distance_to(player.global_position + Vector3.UP * Player.EYE_HEIGHT) < 0.3, "the camera is at the player's eyes")
	check(game.town.shows(zombie.global_position), "walls hide zombies now, and not the rule for closed buildings")

	player.look = Vector2(-PI / 2.0, 0.0) # east
	Input.action_press("move_up")
	await frames(20)
	Input.action_release("move_up")
	check(player.global_position.x > 1.0 and absf(player.global_position.z) < 0.1, "up on the keys walks the way the player looks")
	await frames(10)
	player.global_position = Vector3.ZERO
	await frames(3)
	await process_frame
	check((-camera.global_basis.z).dot(Vector3.RIGHT) > 0.99 and (-player.global_basis.z).dot(Vector3.RIGHT) > 0.99, "the camera and the body face there")

	# Shots go up and down with the crosshair.
	var landed := [Vector3.ZERO, null]
	player.fired.connect(func(_gun: Gun, to: Vector3, hit: Zombie, _in_head: bool) -> void:
		landed[0] = to
		landed[1] = hit)
	zombie.global_position = Vector3(3, 0, 0)
	await frames(2)
	player.look = Vector2(-PI / 2.0, 0.0)
	await frames(2)
	player.shoot()
	check(landed[1] == zombie, "a shot hits the zombie under the crosshair")
	player.look.y = 0.6
	await frames(2)
	player.shoot()
	check(landed[1] == null and landed[0].y > 5.0, "one over its head does not")
	player.look = Vector2(PI / 2.0, -0.8)
	await frames(2)
	player.shoot()
	check(absf(landed[0].y) < 0.01 and landed[0].x < -1.0, "and one at the ground ends there")
	check(player.model.muzzle().distance_to(camera.global_position) < 1.2, "the flash is at the gun in view")
	player.turn_head(Vector2(0, 100))
	check(is_equal_approx(player.look.y, -Player.MOST_PITCH), "the head does not turn over")

	# A click first catches the mouse.
	game.touch._set_touch_mode(false)
	player._cooldown = 0.0
	var ammo := player.ammo
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = root.get_final_transform() * Vector2(480, 200)
	click.pressed = true
	TouchControls.last_touch_msec = -1000
	Input.parse_input_event(click)
	await frames(6)
	check(player.ammo == ammo, "the click that catches the mouse does not fire")
	click = click.duplicate()
	click.pressed = false
	Input.parse_input_event(click)
	await frames(2)
	await process_frame
	check(player.trigger_free, "and the next one can")

	# Inside, a house stays whole.
	var town: Town = game.town
	player.global_position = Vector3(0, 0, -10)
	await frames(40)
	check(town.active_building == 0 and town.walls_material.get_shader_parameter("active_building") == -1.0, "a house stays whole around the player")
	check(town.roofs_material.get_shader_parameter("indoors") == 0.0, "but for eaves that hang into a room")
	check(get_nodes_in_group(MapChunk.CEILINGS).size() > 0 and get_nodes_in_group(MapChunk.CEILINGS).all(func(c: Node3D) -> bool: return c.visible), "and has ceilings")
	# The front wall is at z = -8, with the door in the middle.
	zombie.met = false
	zombie.global_position = Vector3(-6, 0, -5)
	player.global_position = Vector3(-6, 0, -10)
	player.look = Vector2(PI, 0)
	await frames(20)
	check(zombie.visible and not zombie.met, "a zombie behind a wall is not met")
	player.global_position = Vector3(-6, 0, -2)
	player.look = Vector2.ZERO
	await frames(20)
	check(zombie.met, "but one in plain view is")
	check(Minimap.shows(zombie), "and the minimap marks it")
	player.look = Vector2(PI, 0)
	await frames(20)
	check(Minimap.shows(zombie), "even behind the player's back")
	player.global_position = Vector3(-6, 0, -10)
	await frames(20)
	check(zombie.met and not Minimap.shows(zombie), "but not through a wall")
	var minimap: Minimap = game.hud.get_node("Minimap")
	player.look = Vector2(PI / 2.0, 0)
	await frames(3)
	await process_frame
	var ahead: Vector2 = minimap._from_middle(minimap._on_map(player) + Vector2.LEFT)
	check(ahead.normalized().distance_to(Vector2.UP) < 0.01, "looking west, west is at the top of the minimap (%s)" % ahead)

	player.global_position = Vector3.ZERO
	await see_first_person(game, false)
	await frames(60)
	check(camera.global_basis.is_equal_approx(from_above.basis) and is_equal_approx(camera.near, 4.0), "going back shows it from above again")
	check(not get_nodes_in_group(MapChunk.CEILINGS).any(func(c: Node3D) -> bool: return c.visible), "without ceilings")
	check(not game.first_person.environment.fog_enabled, "and without the haze")

	await see_first_person(game)
	player.take_damage(1000.0, "head")
	await frames(100)
	await process_frame
	check(camera.global_position.y < 0.6, "whoever dies sees it from the ground")
	await see_first_person(game, false)
	game.free()


## Swings and reloads reach far, which brought the shoulders right before the eyes.
func test_first_person_hides_the_shoulders() -> void:
	var game := await new_game()
	keep_one_zombie(game).set_physics_process(false)
	var player: Player = game.player
	var model := player.model
	var camera := root.get_camera_3d()
	player.global_position = Vector3.ZERO
	await see_first_person(game)
	player.set_physics_process(false) # it would end the swing or the reload
	var skeleton: Skeleton3D = model.get_node("Model/Skeleton3D")
	var ahead := [-INF]
	var reach := [0.0]
	model._joints.modification_processed.connect(func() -> void:
		var into := camera.get_camera_transform().affine_inverse() * skeleton.global_transform
		for side: String in ["R", "L"]:
			ahead[0] = maxf(ahead[0], -(into * skeleton.get_bone_global_pose(skeleton.find_bone("upper_arm_" + side)).origin).z)
		reach[0] = maxf(reach[0], -(into * skeleton.get_bone_global_pose(skeleton.find_bone("hand_R")).origin).z))
	# On a computer's screen, which is less wide than a phone's.
	var upward := tan(deg_to_rad(camera.fov / 2.0))
	for turn: Array in [["melee", 0.0, 0.0], ["melee", 0.0, -0.9], ["melee", 5.0, 0.9], ["knife", 0.0, 0.0], ["knife", 5.0, -0.9]]:
		var speed: float = turn[1]
		var tilt: float = turn[2]
		model.hold_kind(turn[0])
		player.look = Vector2(0.0, tilt)
		player.global_rotation.y = 0.0
		model.pitch = tilt
		model.velocity = Vector3.FORWARD * speed
		await frames(30)
		ahead[0] = -INF
		reach[0] = 0.0
		var seen := 0
		for i in 32:
			model.swing_at(i / 10.0 if i < 30 else -1.0)
			await physics_frame
			await process_frame
			var tip := camera.get_camera_transform().affine_inverse() * model._trail.tip.global_position
			seen += int(tip.z < 0.0 and absf(tip.y / tip.z) < upward and absf(tip.x / tip.z) < upward * 16.0 / 9.0)
		check(seen >= 28, "the %s stays on the screen for a whole swing (%d of 32, looking %.1f)" % [turn[0], seen, tilt])
		check(ahead[0] < CameraRig.EYES_NEAR and reach[0] > 0.2, "a swing leaves the shoulders nearer than the camera draws (speed %.0f, looking %.1f: %.2f m ahead, hand %.2f m)" % [speed, tilt, ahead[0], reach[0]])
	for turn: Array in [["gun", 0.0, 0.0], ["gun", 5.0, 0.0], ["gun", 0.0, -0.9], ["rifle", 0.0, 0.0], ["rifle", 5.0, 0.9]]:
		model.hold_kind(turn[0])
		player.look = Vector2(0.0, turn[2])
		model.pitch = turn[2]
		model.velocity = Vector3.FORWARD * turn[1]
		await frames(30)
		ahead[0] = -INF
		for i in 32:
			model.reload_at(i / 30.0 if i <= 30 else -1.0)
			await physics_frame
			await process_frame
		check(ahead[0] < CameraRig.EYES_NEAR, "so does reloading a %s (speed %.0f, looking %.1f: %.2f m ahead)" % [turn[0], turn[1], turn[2], ahead[0]])
	await see_first_person(game, false)
	game.free()


func test_held_supplies() -> void:
	print("Holding and using supplies")
	var game := await new_game()
	game._clear_zombies()
	var player: Player = game.player
	await see_first_person(game)
	player.look = Vector2.ZERO
	var skeleton: Skeleton3D = player.model.get_node("Model/Skeleton3D")
	var camera := root.get_camera_3d()
	var wrists := {}
	player.model._joints.modification_processed.connect(func() -> void:
		var into := camera.get_camera_transform().affine_inverse() * skeleton.get_global_transform_interpolated()
		for side in ["R", "L"]:
			wrists[side] = into * skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + side)).origin)
	for id: String in SupplyModels.IDS:
		var kind := load("res://items/%s.tres" % id) as Consumable
		player.put_item(2, kind)
		game.hud.hotbar.select(2)
		player.thirst = 10.0
		player.hunger = 10.0
		player.body.left.arms = 1.0
		await frames(24)
		var prop: Node3D = player.model._supplies[id]
		var meshes := prop.find_children("*", "MeshInstance3D", true, false)
		check(prop.visible and meshes.size() >= 2 and player.model._supply == id, "%s has a visible 3D prop" % id)
		var rest: Vector3 = wrists["R"]
		var primary := meshes[0] as MeshInstance3D
		var center := primary.global_transform * primary.get_aabb().get_center()
		check(camera.is_position_in_frustum(center), "%s is inside the first-person view at rest" % id)
		var target := SupplyUse.target_for(kind, player.condition)
		var before: float = player.body.left[target] if kind.restores == "health" else player.condition.get(target)
		Input.action_press("shoot")
		await frames(2)
		Input.action_release("shoot")
		check(player.supply_use.active(), "%s starts with the attack/use control" % id)
		await frames(roundi(kind.use_seconds * 60 * .45))
		var in_use: Vector3 = wrists["R"]
		check(player.supply_point() > .35 and player.supply_point() < .6 and player.items[2] != null, "%s is still held during its timed gesture" % id)
		check(in_use.distance_to(rest) > .035 and in_use.z < -.10 and in_use.y < .03, "%s moves the wrist in front of the camera" % id)
		if id == "water_bottle":
			check(not prop.get_node("Cap").visible, "the cap has come off")
		elif id == "canned_beans":
			check(prop.get_node("Lid").rotation.x < -1.0 and player.model._morsels[id].visible, "the lid opens and the spoon appears")
		elif id == "bag_of_chips":
			check(not prop.get_node("Seal").visible, "the bag opens")
		var middle: float = player.body.left[target] if kind.restores == "health" else player.condition.get(target)
		check(middle <= before, "%s has not restored anything yet" % id)
		game.hud.hotbar.select(0)
		await frames(2)
		check(not player.supply_use.active() and player.items[2] != null and not prop.visible, "%s can be interrupted without consuming it" % id)
		game.hud.hotbar.select(2)
		await frames(2)
		check(player.start_supply_use(), "%s can be used again" % id)
		await frames(ceili(kind.use_seconds * 60) + 5)
		var after: float = player.body.left[target] if kind.restores == "health" else player.condition.get(target)
		check(player.items[2] == null and player.held == null and not prop.visible and not player.supply_use.active(), "%s is spent only when finished" % id)
		check(after > before + kind.amount - 1.0, "%s restores its intended vital" % id)
	await see_first_person(game, false)
	game.free()
	var me := ServerPlayer.new()
	me.condition.thirst = 20.0
	var place := me.give("water_bottle")
	me.act({"do": "hold", "slot": float(place.x), "version": float(me.version)})
	me.act({"do": "start_supply", "target": "thirst", "version": float(me.version)})
	me.act({"do": "finish_supply", "version": float(me.version)})
	check(me.belongings.has("water_bottle") and me.condition.thirst == 20.0 and not me.supply_use.active(), "the server rejects an early finish")
	me.act({"do": "start_supply", "target": "thirst", "version": float(me.version)})
	me.pass_time(2.4, false, false)
	me.act({"do": "finish_supply", "version": float(me.version)})
	check(not me.belongings.has("water_bottle") and me.condition.thirst > 54.0, "the server completes a timed use once")
	var look := OtherPlayer.clean_look({"hand": "supply", "weapon": "water_bottle"})
	check(look.hand == "supply" and look.weapon == "water_bottle", "friends can see the held prop")


func test_first_person_grip() -> void:
	var game := await new_game()
	game._clear_zombies()
	var player: Player = game.player
	await see_first_person(game)
	player.look = Vector2.ZERO
	var model := player.model
	var skeleton: Skeleton3D = model.get_node("Model/Skeleton3D")
	# Measure the final pose while the modifier is active. The hand bone
	# carries the weapon, so the wrist angle must come from the palm.
	var bend := {}
	var barrel := [Vector3.ZERO]
	model._joints.modification_processed.connect(func() -> void:
		for side: String in ["R", "L"]:
			var palm := skeleton.get_bone_global_pose(skeleton.find_bone("palm_" + side))
			var elbow := skeleton.get_bone_global_pose(skeleton.find_bone("forearm_" + side))
			bend[side] = rad_to_deg(elbow.origin.direction_to(palm.origin).angle_to(-palm.basis.y))
		barrel[0] = -skeleton.get_bone_global_pose(skeleton.find_bone("hand_R")).basis.y)
	for id: String in Sights.PLACES:
		player.items[0] = Belongings.new_item(load("res://guns/%s.tres" % id))
		player.hold(0)
		player.gun.sway = 0.0
		await frames(36)
		for side: String in ["R", "L"]:
			check(bend[side] < 35.0, "%s held low, %s wrist bends %.1f degrees" % [id, side, bend[side]])
		Input.action_press("aim")
		await frames(30)
		for side: String in ["R", "L"]:
			check(bend[side] < 35.0, "%s aimed, %s wrist bends %.1f degrees" % [id, side, bend[side]])
		var before: Vector3 = barrel[0]
		var looking := player.look
		player.shoot()
		await frames(3)
		check(barrel[0].y > before.y + 0.01 and player.look.y > looking.y, "%s lifts off the sights, and the aim with it" % id)
		await frames(90)
		check(player.look.is_equal_approx(looking) and before.angle_to(barrel[0]) < 0.001, "%s settles back on target" % id)
		Input.action_release("aim")
		await frames(20)
	await see_first_person(game, false)
	game.free()


func test_first_person_reload() -> void:
	var game := await new_game()
	game._clear_zombies()
	await see_first_person(game)
	var player: Player = game.player
	var model := player.model
	var skeleton: Skeleton3D = model.get_node("Model/Skeleton3D")
	var slide := skeleton.find_bone("slide")
	var magazine := skeleton.find_bone("magazine")
	var right := skeleton.find_bone("hand_R")
	var left := skeleton.find_bone("hand_L")
	var travel := {}
	var camera := root.get_camera_3d()
	model._joints.modification_processed.connect(func() -> void:
		var grip := skeleton.get_bone_global_pose(right)
		var mag := skeleton.get_bone_global_pose(magazine)
		var into := camera.get_camera_transform().affine_inverse() * skeleton.get_global_transform_interpolated()
		travel.grip = into * grip.origin
		travel.out = mag.origin.distance_to(grip.origin)
		travel.in_hand = mag.origin.distance_to(skeleton.get_bone_global_pose(left).origin)
		travel.back = skeleton.get_bone_pose_position(slide).y)
	for id: String in Sights.PLACES:
		player.items[0] = Belongings.new_item(load("res://guns/%s.tres" % id))
		player.hold(0)
		await frames(25)
		player.ammo = 1
		player.reload()
		var duration := roundi(player.gun.reload_time * Engine.physics_ticks_per_second)
		var at_belt := false
		var pulled := 0.0
		var in_order := true
		var last_z: float = travel.grip.z
		var depth_travel := 0.0
		var leftmost := INF
		var rightmost := -INF
		var seated := -1
		var first_pull := -1
		for i in duration + 4:
			await physics_frame
			at_belt = at_belt or (travel.out > 0.25 and travel.in_hand < 0.16)
			# Accumulate the whole path to catch repeated bobbing even when
			# the hand ends up back where it began.
			depth_travel += absf(travel.grip.z - last_z)
			last_z = travel.grip.z
			if model._reload_point > 0.20 and model._reload_point < 0.53:
				leftmost = minf(leftmost, travel.grip.x)
				rightmost = maxf(rightmost, travel.grip.x)
			if at_belt and seated < 0 and travel.out < 0.001:
				seated = i
			if first_pull < 0 and travel.back > 0.001:
				first_pull = i
			pulled = maxf(pulled, travel.back)
			if travel.back > 0.001:
				in_order = in_order and at_belt and travel.out < 0.001
		check(depth_travel < 0.08, "%s makes one shallow draw and return (%.1f mm total)" % [id, depth_travel * 1000.0])
		check(rightmost - leftmost > 0.025, "%s keeps moving as the other hand changes magazines (%.1f mm)" % [id, (rightmost - leftmost) * 1000.0])
		check(at_belt, "%s carries the magazine to the belt" % id)
		check(seated >= 0 and first_pull - seated > duration * 0.10, "%s leaves a beat between seating and pulling" % id)
		check(pulled > 0.025 and in_order, "%s works the action after seating the magazine (%.1f mm)" % [id, pulled * 1000.0])
		check(travel.back < 0.001 and travel.out < 0.001 and not player.is_reloading(), "%s returns to battery on time" % id)
	player.ammo = 1
	player.reload()
	await frames(roundi(player.gun.reload_time * Engine.physics_ticks_per_second * 0.82))
	check(travel.back > 0.01, "the action is open when the gun is put away")
	player.items[0] = Belongings.new_item(load("res://guns/g19.tres"))
	player.hold(0)
	await frames(3)
	check(travel.back < 0.001 and travel.out < 0.001, "a gun drawn during a reload starts closed")
	await see_first_person(game, false)
	game.free()


## The arms go with the view and not with the chest, which turns later, the left hand
## stays on the gun, and a reload does not swing about with the legs.
func test_first_person_holds_steady() -> void:
	print("Steady arms in first person")
	var game := await new_game()
	game._clear_zombies()
	var player: Player = game.player
	await see_first_person(game)
	player.look = Vector2.ZERO
	await frames(3)
	var model := player.model
	var camera := root.get_camera_3d()
	var skeleton: Skeleton3D = model.get_node("Model/Skeleton3D")
	# As drawn: where the right hand is, seen from the camera, where it points, and where
	# the left one is, seen from it. Outside of this signal, the bones are as in the clips.
	var drawn := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	model._joints.modification_processed.connect(func() -> void:
		var into := camera.get_camera_transform().affine_inverse() * skeleton.get_global_transform_interpolated()
		var right := into * skeleton.get_bone_global_pose(skeleton.find_bone("hand_R"))
		var left := into * skeleton.get_bone_global_pose(skeleton.find_bone("hand_L"))
		drawn[0] = right.origin
		drawn[1] = -right.basis.y.normalized()
		drawn[2] = right.orthonormalized().affine_inverse() * left.origin)
	player.set_physics_process(false)
	for id: String in ["m1911", "ruger1022"]:
		model.hold(load("res://guns/%s.tres" % id))
		var still := []
		for case: Array in [["standing", 0.0, 0.0, 0.0, false], ["looking around", 0.0, 0.0, 1.0, false],
				["looking around on a walk", model.walk_speed, 0.0, 1.0, false], ["starting to run", model.run_speed, 0.0, 0.0, false],
				["shooting on the run", model.run_speed, 0.0, 0.0, true], ["stopping", 0.0, 0.0, 0.0, false]]:
			model.aiming = case[4]
			var moved := 0.0
			var turned := 0.0
			var slid := 0.0
			for i in 70:
				# Up to 9 radians a second.
				player.look = Vector2(sin(i * 0.1) * 1.5, sin(i * 0.07) * 0.5) * case[3]
				player.global_rotation.y = player.look.x
				model.pitch = player.look.y
				model.velocity = Vector3.FORWARD.rotated(Vector3.UP, player.look.x + case[2]) * case[1]
				await frames(1)
				await process_frame
				if case[0] == "standing":
					still = drawn.duplicate()
				moved = maxf(moved, drawn[0].distance_to(still[0]))
				turned = maxf(turned, rad_to_deg(drawn[1].angle_to(still[1])))
				slid = maxf(slid, drawn[2].distance_to(still[2]))
			if case[3] > 0.0:
				check(moved < 0.05 and turned < 4.0, "%s, the %s stays put on the screen (%.1f cm, %.1f degrees)" % [case[0], id, moved * 100.0, turned])
			check(slid < 0.005, "%s, the left hand stays on the %s (%.1f cm)" % [case[0], id, slid * 100.0])
		model.aiming = false
		# The same moments of a reload, standing and on the move.
		var stood := []
		for case: Array in [["standing", 0.0, 0.0], ["walking", model.walk_speed, 0.0], ["stepping sideways", model.walk_speed, PI / 2.0], ["running", model.run_speed, 0.0]]:
			player.look = Vector2.ZERO
			player.global_rotation.y = 0.0
			model.velocity = Vector3.FORWARD.rotated(Vector3.UP, case[2]) * case[1]
			await frames(30)
			var off := 0.0
			for i in 61:
				model.reload_at(i / 60.0)
				await frames(1)
				await process_frame
				if case[0] == "standing":
					stood.append(drawn[0])
				elif i > 10:
					off = maxf(off, drawn[0].distance_to(stood[i]))
			model.reload_at(-1.0)
			check(off < 0.03, "%s, a reload of the %s bobs little (%.1f cm)" % [case[0], id, off * 100.0])
	await see_first_person(game, false)
	game.free()


func test_sights() -> void:
	var game := await new_game()
	keep_one_zombie(game).set_physics_process(false)
	var player: Player = game.player
	var model := player.model
	var camera := root.get_camera_3d()
	player.global_position = Vector3.ZERO
	await see_first_person(game)
	player.touch_mode = false
	var skeleton: Skeleton3D = model.get_node("Model/Skeleton3D")
	# Where the two sights are on the screen, and how far ahead the shoulders are.
	var off := [0.0]
	var ahead := [-INF]
	model._joints.modification_processed.connect(func() -> void:
		if model.sights_shown() < 1.0 or not Sights.PLACES.has(model._weapon):
			return
		var into := camera.get_camera_transform().affine_inverse() * skeleton.get_global_transform_interpolated()
		var place: Dictionary = Sights.PLACES[model._weapon]
		for sight: Vector2 in [place.rear, place.front]:
			var at: Vector3 = Basis(Vector3.RIGHT, -PI / 2.0) * (place.at + Vector3(0, sight.y, sight.x) * Sights.MM)
			var seen := into * (skeleton.get_bone_global_pose(skeleton.find_bone("hand_R")) * at)
			off[0] = maxf(off[0], rad_to_deg(seen.angle_to(Vector3.FORWARD)))
		for side: String in ["R", "L"]:
			ahead[0] = maxf(ahead[0], -(into * skeleton.get_bone_global_pose(skeleton.find_bone("upper_arm_" + side)).origin).z))
	for id: String in PlayerModel.WEAPONS:
		check(Sights.PLACES.has(id) == ResourceLoader.exists("res://guns/%s.tres" % id), "only guns have sights: %s" % id)
	for id: String in Sights.PLACES:
		player.items[0] = Belongings.new_item(load("res://guns/%s.tres" % id))
		player.hold(0)
		player.gun.sway = 0.0
		Input.action_press("aim")
		await frames(30)
		off[0] = 0.0
		ahead[0] = -INF
		for tilt: float in [0.0, 0.9, -0.9]:
			player.look = Vector2(0.0, tilt)
			await frames(10)
			await process_frame
		check(off[0] < 0.3, "%s: the sights are in the middle of the screen, looking up and down (%.2f degrees off)" % [id, off[0]])
		Input.action_press("move_right")
		for i in 20:
			player.look.x += 0.05
			await physics_frame
			await process_frame
		Input.action_release("move_right")
		check(off[0] < 1.0, "%s: and while turning on the move (%.2f degrees off)" % [id, off[0]])
		check(ahead[0] < CameraRig.EYES_NEAR, "%s: without a shoulder in view (%.2f m ahead)" % [id, ahead[0]])
		player.look = Vector2.ZERO
		player.global_position = Vector3.ZERO
		Input.action_release("aim")
		await frames(20)
	check(player.sights == 0.0 and is_equal_approx(camera.fov, CameraRig.EYES_FOV), "letting go brings the gun down again")

	# What it changes.
	player.turn_head(Vector2(-0.1, 0.0))
	var turned := player.look.x
	Input.action_press("move_up")
	Input.action_press("sprint")
	await frames(20)
	var ran := player.velocity.length()
	check(player.sprinting, "the player sprints with the gun down")
	Input.action_press("aim")
	await frames(30)
	check(not player.sprinting and is_equal_approx(player.velocity.length(), player.speed * Player.SIGHTS_SPEED) and ran > player.speed, "but walks slowly behind the sights")
	Input.action_release("sprint")
	Input.action_release("move_up")
	check(camera.fov < CameraRig.EYES_FOV - 10.0, "things look nearer")
	player.look = Vector2.ZERO
	player.turn_head(Vector2(-0.1, 0.0))
	check(is_equal_approx(player.look.x * player.gun.zoom(), turned), "and the head turns as much slower")
	player.look = Vector2(0.0, 0.5)
	player.gun.standing_accuracy = 1.0
	var way := Vector3.FORWARD.rotated(Vector3.RIGHT, 0.5)
	var worst := [0.0]
	player.fired.connect(func(_gun: Gun, to: Vector3, _zombie: Zombie, _in_head: bool) -> void:
		worst[0] = maxf(worst[0], absf(asin((to - player.global_position - Vector3.UP * Player.EYE_HEIGHT).normalized().y) - asin(way.y))))
	await frames(2)
	for i in 200:
		player.shoot()
	var steady: float = worst[0]
	player.sights = 0.0
	for i in 200:
		player.shoot()
	check(steady < 0.0001 and worst[0] > 0.05, "no shot strays, whatever the gun's accuracy (%.4f, %.3f)" % [steady, worst[0]])

	# What brings the gun down.
	player.sights = 1.0
	player.ammo = 1
	player.reload()
	await frames(20)
	check(player.is_reloading() and player.sights == 0.0, "a reload brings the gun down")
	player._reload_left = 0.0
	await frames(20)
	check(player.sights == 1.0, "and up again after")
	player.hold(1)
	await frames(20)
	check(player.sights == 0.0, "a hammer has no sights")
	player.hold(0)
	await frames(20)
	player.take_damage(1000.0, "head")
	await frames(60)
	await process_frame
	check(is_equal_approx(camera.fov, CameraRig.EYES_FOV), "the dead look down no sights")
	Input.action_release("aim")
	await see_first_person(game, false)
	game.free()


func test_sway() -> void:
	var game := await new_game()
	var zombie := keep_one_zombie(game)
	zombie.set_physics_process(false)
	zombie.max_health = 1.0e6
	zombie.health = zombie.max_health
	var player: Player = game.player
	var model := player.model
	var camera := root.get_camera_3d()
	player.global_position = Vector3.ZERO
	await see_first_person(game)
	player.touch_mode = true
	player.aim_on = true
	player.gun.sway = 2.0
	player.gun.standing_accuracy = 1.0
	player.look = Vector2(0.0, 0.6)
	await frames(30)
	var skeleton: Skeleton3D = model.get_node("Model/Skeleton3D")
	var eyes := func() -> Vector3: return player.global_position + Vector3.UP * Player.EYE_HEIGHT
	# How far the shots are from where each sight is drawn, and from the middle.
	var off := [0.0]
	var out := [0.0]
	model._joints.modification_processed.connect(func() -> void:
		var way: Vector3 = eyes.call().direction_to(player._looked_to(eyes.call()))
		out[0] = maxf(out[0], rad_to_deg(way.angle_to(-camera.get_camera_transform().basis.z)))
		var place: Dictionary = Sights.PLACES[model._weapon]
		for sight: Vector2 in [place.rear, place.front]:
			var at: Vector3 = Basis(Vector3.RIGHT, -PI / 2.0) * (place.at + Vector3(0, sight.y, sight.x) * Sights.MM)
			var seen := skeleton.get_global_transform_interpolated() * (skeleton.get_bone_global_pose(skeleton.find_bone("hand_R")) * at)
			off[0] = maxf(off[0], rad_to_deg(way.angle_to(seen - camera.get_camera_transform().origin))))
	await frames(400)
	check(out[0] > 1.3 and out[0] <= 2.01, "the sights drift about, as far as the gun says (%.2f of 2 degrees)" % out[0])
	check(off[0] < 0.15, "and both stay on the spot that shots go to (%.2f degrees off)" % off[0])
	var landed := [Vector3.ZERO, null]
	player.fired.connect(func(_gun: Gun, to: Vector3, hit: Zombie, _in_head: bool) -> void:
		landed[0] = to
		landed[1] = hit)
	var aimed: Vector3 = eyes.call().direction_to(player._looked_to(eyes.call()))
	player.shoot()
	check(eyes.call().direction_to(landed[0]).angle_to(aimed) < 0.0005, "a shot goes right there")
	var still := player.max_sway()
	player.unsteady = 1.0
	check(is_equal_approx(player.max_sway(), still * Player.MOVING_SWAY), "walking makes it worse")
	player.unsteady = 0.0
	player.body.left.arms = 0.0
	check(is_equal_approx(player.max_sway(), still * 2.0), "and so do lost arms")
	# Thumbs get no help, or it would undo the sway.
	player.set_physics_process(false)
	player.sway = Vector2.ZERO
	player.look = Vector2.ZERO
	zombie.global_position = Vector3(0.65, 0, -8)
	await frames(2)
	player.shoot()
	check(landed[1] == null, "a shot beside a zombie misses it behind the sights")
	player.sights = 0.0
	player.gun.standing_accuracy = 10.0
	player.body.left.arms = 1.0
	player.shoot()
	check(landed[1] == zombie, "but the crosshair still helps a thumb")
	player.set_physics_process(true)
	player.aim_on = false
	await frames(30)
	check(player.sway == Vector2.ZERO, "with the gun down there is no sway")
	await see_first_person(game, false)
	game.free()


func test_sights_by_touch() -> void:
	var game := await new_game()
	keep_one_zombie(game).set_physics_process(false)
	var player: Player = game.player
	var button: AimButton = game.touch.aim_button
	game.touch._set_touch_mode(true)
	check(not button.visible, "the view from above has no button for the sights")
	await see_first_person(game)
	player.global_position = Vector3.ZERO
	check(button.visible, "first person has one")
	for other: Control in [game.touch.sprint_button, game.touch.reload_button, game.hud.hotbar, game.hud.gun_panel]:
		check(not button.get_global_rect().intersects(other.get_global_rect()), "clear of %s" % other.name)
	check(not button.get_global_rect().intersects(Rect2(game.touch.size + TouchControls.FIRE_AT, Vector2.ZERO).grow(TouchControls.FIRE_RADIUS)), "and of the fire button")
	var middle := button.get_global_rect().get_center()
	for on: bool in [true, false, true]:
		touch(1, middle, true)
		await frames(2)
		touch(1, middle, false)
		await frames(20)
		check(player.sights == float(on) and not player.fire_held, "a tap brings the gun %s" % ("up" if on else "down"))
	var sprint: Vector2 = game.touch.sprint_button.get_global_rect().get_center()
	touch(1, sprint, true)
	await frames(20)
	check(player.sights == 0.0, "sprinting brings it down")
	touch(1, sprint, false)
	await frames(2)
	check(not player.aim_on, "for good")
	player.aim_on = true
	game.hud.hotbar.select(1)
	await frames(2)
	touch(1, middle, true)
	await frames(2)
	touch(1, middle, false)
	await frames(2)
	check(not player.aim_on, "the button does nothing for a hammer")
	await see_first_person(game, false)
	game.free()


func test_unsteady_aim() -> void:
	var game := await new_game()
	keep_one_zombie(game).set_physics_process(false)
	var player: Player = game.player
	for id: String in Sights.PLACES:
		var each: Gun = load("res://guns/%s.tres" % id)
		check(each.max_stray(1.0, 1.0) > each.max_stray() * 1.7, "%s is a lot less accurate on the move" % id)
	player.gun.standing_accuracy = 8.0
	player.gun.moving_accuracy = 2.0
	await see_first_person(game)
	player.global_position = Vector3.ZERO
	await frames(30)
	var still := player.gun.max_stray()
	var moving := player.gun.max_stray(1.0, 1.0)
	check(is_equal_approx(moving, still * 4.0) and is_equal_approx(player.max_stray(), still), "standing still, shots stray little")
	Input.action_press("move_up")
	await frames(6)
	check(player.max_stray() > lerpf(still, moving, 0.2) and player.max_stray() < moving, "setting off does not spoil the aim at once")
	await frames(24)
	check(player.max_stray() > lerpf(still, moving, 0.98), "but within half a second")
	Input.action_press("sprint")
	await frames(20)
	check(player.sprinting and player.max_stray() <= moving, "sprinting makes it no worse than walking")
	Input.action_release("sprint")
	Input.action_release("move_up")
	await frames(6)
	check(player.max_stray() < lerpf(still, moving, 0.8) and player.max_stray() > still, "stopping steadies it")
	await frames(35)
	check(player.max_stray() < lerpf(still, moving, 0.03), "just as soon")

	# No shot leaves the circle, however far up the player looks.
	var landed := [Vector3.ZERO]
	player.fired.connect(func(_gun: Gun, to: Vector3, _zombie: Zombie, _in_head: bool) -> void: landed[0] = to)
	player.set_physics_process(false)
	for tilt: float in [0.0, 1.2]:
		player.unsteady = 1.0
		player.look = Vector2(0.0, tilt)
		var eyes := player.global_position + Vector3.UP * Player.EYE_HEIGHT
		var way := Vector3.FORWARD.rotated(Vector3.RIGHT, tilt)
		var most := Vector2.ZERO
		var worst := 0.0
		seed(3)
		for i in 300:
			player.shoot()
			var off: Vector3 = eyes.direction_to(landed[0])
			worst = maxf(worst, off.angle_to(way))
			most = most.max(Vector2(absf(off.x), absf(off.dot(way.cross(Vector3.RIGHT)))))
		check(worst <= moving + 0.001 and worst > moving * 0.9, "at a tilt of %.1f, shots fill the circle and stay in it (%.3f of %.3f)" % [tilt, worst, moving])
		check(most.x > moving * 0.8 and most.y > moving * 0.8, "as far across as up (%s)" % most)
	await see_first_person(game, false)
	game.free()


func test_recoil() -> void:
	var game := await new_game()
	keep_one_zombie(game).set_physics_process(false)
	var player: Player = game.player
	await see_first_person(game)
	player.global_position = Vector3.ZERO
	player.look = Vector2.ZERO
	player.gun.vertical_recoil = 4.0
	player.shoot()
	var top := 0.0
	for i in 10:
		await process_frame
		top = maxf(top, player.look.y)
	check(absf(rad_to_deg(top) - 4.0) < 0.05 and player.look.x == 0.0, "a shot makes the aim jump up (%.2f degrees)" % rad_to_deg(top))
	await frames(120)
	check(player.look == Vector2.ZERO, "and it settles back")

	player.gun.vertical_recoil = 0.0
	player.gun.horizontal_recoil = 3.0
	seed(4)
	var sides := Vector2.ZERO
	for i in 40:
		player.shoot()
		for j in 6:
			await process_frame
			sides = Vector2(minf(sides.x, player.look.x), maxf(sides.y, player.look.x))
		player.look = Vector2.ZERO
		player._thrown_off = Vector2.ZERO
	check(sides.x < -0.03 and sides.y > 0.03 and sides.x > -deg_to_rad(3.0) - 0.001 and sides.y < deg_to_rad(3.0) + 0.001, "or to either side (%s)" % sides)

	player.gun.vertical_recoil = 4.0
	player.gun.horizontal_recoil = 0.0
	player.shoot()
	await frames(4)
	player.turn_head(Vector2(0.0, player.look.y)) # down, to where it was
	check(absf(player.look.y) < 0.001, "the player can pull it down")
	await frames(60)
	check(absf(player.look.y) < 0.01, "and it does not settle below that")

	player.look = Vector2.ZERO
	player._thrown_off = Vector2.ZERO
	var single := deg_to_rad(4.0)
	for i in 6:
		player.shoot()
		await frames(13)
	check(player.look.y > single * 0.4, "firing fast leaves the aim high")
	await see_first_person(game, false)
	game.free()


func test_crosshair() -> void:
	var game := await new_game()
	keep_one_zombie(game).set_physics_process(false)
	var player: Player = game.player
	var eyes: FirstPerson = game.first_person
	player.gun.standing_accuracy = 6.0
	player.gun.moving_accuracy = 1.0
	await see_first_person(game)
	player.global_position = Vector3.ZERO
	player.look = Vector2.ZERO
	await frames(10)
	await process_frame
	var camera := root.get_camera_3d()
	var at := camera.unproject_position(camera.global_position + Vector3.FORWARD.rotated(Vector3.UP, player.max_stray()) * 10.0)
	var drawn := eyes._circle
	check(absf(absf(at.x - root.get_visible_rect().size.x / 2.0) - drawn) < 0.5, "the crosshair is as wide as shots can stray (%.1f)" % drawn)
	player.unsteady = 1.0
	player.set_physics_process(false)
	await process_frame
	await process_frame
	check(eyes._circle > drawn * 2.0, "and opens up on the move (%.1f)" % eyes._circle)
	player.holding_gun = false
	await process_frame
	await process_frame
	check(eyes._circle < drawn, "without a gun it is small")
	await see_first_person(game, false)
	game.free()


func test_fog_distance() -> void:
	var game := await new_game(7, await fixture_world())
	game._clear_zombies()
	await see_first_person(game)
	var town: Town = game.town
	var environment: Environment = game.first_person.environment
	var camera := root.get_camera_3d()
	await frames(20)
	check(is_equal_approx(environment.fog_depth_end, FirstPerson.FOG_SURE) and town.far.cells.is_empty(), "with the fog no farther than the chunks around the player, nothing is made for afar")
	check(FirstPerson.FOG_SURE < WorldMap.CHUNK_SIZE and FirstPerson.FOG_USUAL > FirstPerson.FOG_SURE and FirstPerson.FOG_USUAL <= FirstPerson.FOG_FARTHEST, "a new player sees far past them")
	game.settings.open_menu()
	game.settings.open()
	game.settings.fog_distance.value = game.settings.fog_distance.max_value
	check(FirstPerson._saved("view_distance", 0.0, FirstPerson.FOG_NEAREST, FirstPerson.FOG_FARTHEST) == FirstPerson.FOG_FARTHEST, "the slider's setting is saved on the device")
	var shown_too_far := false
	for i in 4000:
		await process_frame
		shown_too_far = shown_too_far or environment.fog_depth_end > maxf(town.far.built_to(), FirstPerson.FOG_SURE)
		if environment.fog_depth_end == FirstPerson.FOG_FARTHEST:
			break
	check(paused and environment.fog_depth_end == FirstPerson.FOG_FARTHEST, "the fog moves away behind the open settings")
	check(town.far.built_to() >= FirstPerson.FOG_FARTHEST and not shown_too_far, "never past what is made to be seen from afar (%d cells)" % town.far.cells.size())
	check(town.chunks.size() < 26, "which takes no more chunks than walking about does (%d)" % town.chunks.size())
	check(camera.far > FirstPerson.FOG_FARTHEST, "and the camera sees that far")
	check(game.horde.populated.keys().all(func(chunk: Vector2i) -> bool: return town.chunks.has(chunk)), "nobody is put where only the far view is")
	game.settings.fog_distance.value = game.settings.fog_distance.min_value
	for i in 900:
		await process_frame
		if environment.fog_depth_end == FirstPerson.FOG_NEAREST:
			break
	check(environment.fog_depth_end == FirstPerson.FOG_NEAREST and camera.far < FirstPerson.FOG_NEAREST + 2.0, "it comes close too, and nothing past it is drawn")
	game.settings.close()
	await frames(40)
	check(town.far.cells.is_empty(), "nor kept")
	FirstPerson.set_fog_distance(FirstPerson.FOG_USUAL)
	await frames(10)
	await see_first_person(game, false)
	check(camera.far > 1000.0 and town.far.reach == 0.0, "from above it draws as far as before, without the far view")
	FirstPerson.set_fog_distance(FirstPerson.FOG_SURE)
	game.free()


## The far view's own tests use the fog that a new player has.
func _see_far(game: Node3D, meters: float) -> void:
	FirstPerson.set_fog_distance(meters)
	for i in 4000:
		await process_frame
		if game.town.far.built_to() >= meters:
			break


func _rects_alike(one: Rect2, other: Rect2, within: float) -> bool:
	return one.position.distance_to(other.position) < within and one.end.distance_to(other.end) < within


## True when the far view's shaders are told of just the chunks that are built.
func _far_mask_is_right(town: Town) -> bool:
	var from: Vector2i = town.far.solid_material.get_shader_parameter("built_from")
	var rows: PackedInt32Array = town.far.solid_material.get_shader_parameter("built_rows")
	if [town.far.card_material, town.far.near_card_material, town.far.line_material].any(func(cards: ShaderMaterial) -> bool: return cards.get_shader_parameter("built_from") != from or cards.get_shader_parameter("built_rows") != rows):
		return false
	var told := 0
	for x in FarView.WINDOW:
		for y in FarView.WINDOW:
			var built := (rows[y] >> x) & 1 == 1
			if built != town.chunks.has(from + Vector2i(x, y)):
				return false
			told += int(built)
	return told == town.chunks.size()


## True when the cells near a spot have their buildings as plain shapes, and those far
## from it as cards alone.
func _far_shapes_are_right(far: FarView, spot: Vector2) -> bool:
	for cell: Vector2i in far.cells:
		var away := FarView._away(spot, cell)
		var solid: bool = far.cells[cell].solid
		if (away < FarView.FLAT_FROM and not solid) or (away > FarView.FLAT_FROM + FarView.SHAPES_PAST and solid):
			return false
		# Power poles and cables go with the shapes.
		if not solid and far.cells[cell].has_node("Lines"):
			return false
	return true


## How many corners of a far cell's plain shapes are walls or roofs.
func _far_walls_in(cell: FarCell) -> int:
	var walls := 0
	if cell.has_node("Solid"):
		for color: Color in cell.get_node("Solid").mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
			var kind := roundi(color.a * (FarLook.Kind.size() - 1))
			walls += int(kind == FarLook.Kind.WALL or kind == FarLook.Kind.ROOF)
	return walls


func test_far_view() -> void:
	var game := await new_game(7, await fixture_world())
	game._clear_zombies()
	await see_first_person(game)
	var town: Town = game.town
	var far := town.far
	var world: WorldMap = town.world
	var player: Player = game.player
	player.set_physics_process(false)
	await _see_far(game, FirstPerson.FOG_USUAL)
	var spot := Vector2(player.global_position.x, player.global_position.z)
	var wanted := FarView._cells_within(spot, FirstPerson.FOG_USUAL)
	check(wanted.size() > 4 and wanted.all(func(cell: Vector2i) -> bool: return far.cells.has(cell)), "the map is drawn from afar as far as the player wants to see (%d cells)" % far.cells.size())
	check(is_equal_approx(game.first_person.environment.fog_depth_end, FirstPerson.FOG_USUAL) or far.built_to() >= FirstPerson.FOG_USUAL, "and the fog can go that far")
	var standing := 0
	var shown := 0
	var trees := 0
	for cell: Vector2i in far.cells:
		shown += far.cells[cell].buildings
		trees += far.cells[cell].trees
		for chunk in FarCell.chunks_of(cell):
			for id in world.buildings_in(chunk):
				standing += int(world.owners[id] == chunk and world.buildings[id].size() >= 3)
	check(shown == standing and shown > 100, "with each of its buildings once (%d)" % shown)
	check(trees > 100, "and its trees (%d)" % trees)
	check(far.find_children("*", "CollisionObject3D", true, false).is_empty() and far.find_children("*", "NavigationRegion3D", true, false).is_empty(), "nothing of it is solid or walked on")
	var shadows := 0
	for drawn: MeshInstance3D in far.find_children("*", "MeshInstance3D", true, false):
		shadows += int(drawn.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	check(shadows == 0, "and nothing casts a shadow")

	# Far off a building is a flat card, and a plain shape only in the cells near the player.
	var near_cells := 0
	var flat_cells := 0
	var flat_walls := 0
	var card_corners := 0
	var cards := 0
	var materials_right := true
	for made: FarCell in far.cells.values():
		near_cells += int(made.solid)
		flat_cells += int(not made.solid)
		flat_walls += 0 if made.solid else _far_walls_in(made)
		cards += made.cards + made.trees
		card_corners += made.get_node("Cards").mesh.surface_get_array_len(0) if made.has_node("Cards") else 0
		if made.has_node("Cards"):
			materials_right = materials_right and made.get_node("Cards").material_override == (far.near_card_material if made.solid else far.card_material)
	check(_far_shapes_are_right(far, spot) and near_cells > 0 and flat_cells > near_cells, "only the cells near the player have their buildings as shapes (%d of %d)" % [near_cells, far.cells.size()])
	check(flat_walls == 0, "the others have no walls or roofs but on cards")
	check(card_corners == cards * 6 and cards > shown + trees, "every tree is a card, and every building one or more (%d cards)" % cards)
	check(materials_right and far.card_material.get_shader_parameter("flat_from") == 0.0 and far.near_card_material.get_shader_parameter("flat_from") == FarView.FLAT_FROM \
			and far.solid_material.get_shader_parameter("flat_from") == FarView.FLAT_FROM, "and a building is a shape or a card by the same line for both")

	# Power poles and their cables, near enough to be seen.
	var far_poles := 0
	var standing_poles := 0
	var far_cables := 0
	var line_corners := 0
	var line_triangles := 0
	var lost_lines := 0
	for made: FarCell in far.cells.values():
		if not made.solid:
			continue
		far_poles += made.poles
		var sticks := 0
		for chunk in FarCell.chunks_of(made.cell):
			standing_poles += world.poles_in(chunk).size()
			far_cables += world.cables_in(chunk).size()
			for pole: Dictionary in world.poles_in(chunk):
				sticks += PowerLines.sticks_of(pole).size()
			sticks += world.cables_in(chunk).size() * PowerLines.HOOKS.size() * FarCell.CABLE_PIECES
		if made.has_node("Lines"):
			var lines: Array = made.get_node("Lines").mesh.surface_get_arrays(0)
			line_corners += lines[Mesh.ARRAY_VERTEX].size()
			line_triangles += lines[Mesh.ARRAY_INDEX].size() / 3
			var in_cell := FarCell.chunks_of(made.cell)
			for owner: Vector2 in lines[Mesh.ARRAY_TEX_UV2]:
				lost_lines += int(not in_cell.has(Vector2i(owner)))
			lost_lines += int(made.get_node("Lines").material_override != far.line_material)
		# Two triangles for each straight piece.
		lost_lines += int(sticks * 2 != (made.get_node("Lines").mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3 if made.has_node("Lines") else 0))
	check(far_poles == standing_poles and far_poles > 10 and far_cables > 10, "the cells near the player have their power poles and cables (%d and %d)" % [far_poles, far_cables])
	check(lost_lines == 0 and line_triangles > 0 and line_corners < far_cables * 60, "as a few lines each, which say what chunk they are of (%d corners)" % line_corners)
	check(FarView.LINES_TO < FarView.FLAT_FROM and far.line_material.get_shader_parameter("gone_at") == FarView.LINES_TO, "and they are gone before the cells that have none")

	# What a cell holds.
	var here := FarCell.cell_of(WorldMap.chunk_of(spot))
	var arrays: Array = far.cells[here].get_node("Solid").mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var owners: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var chunks := FarCell.chunks_of(here)
	var strangers := 0
	var backwards := 0
	var kinds := {}
	var cut_windows := 0
	var windowed := 0
	for i in range(0, points.size(), 3):
		strangers += int(not chunks.has(Vector2i(owners[i])) or owners[i] != owners[i + 1] or owners[i] != owners[i + 2])
		backwards += int((points[i + 1] - points[i]).cross(points[i + 2] - points[i]).dot(normals[i]) > 1.0e-6)
		var kind := roundi(colors[i].a * (FarLook.Kind.size() - 1))
		kinds[kind] = true
		if kind == FarLook.Kind.WALL and uvs[i].x > FarCell.BLIND / 2.0:
			windowed += 1
			# Windows stand in the middle of a wall: as far from one end as from the other.
			var low := minf(uvs[i].x, minf(uvs[i + 1].x, uvs[i + 2].x))
			var high := maxf(uvs[i].x, maxf(uvs[i + 1].x, uvs[i + 2].x))
			cut_windows += int(absf(low + high - roundf(low + high)) > 0.001 or high - low < FarCell.NO_WINDOWS / FarCell.WINDOW_ROOM - 0.001)
	check(strangers == 0, "every corner of a cell says which of its chunks it belongs to")
	check(backwards == 0, "and every triangle faces the way it is lit from")
	# Not every cell has a park or a wood in it.
	for cell: FarCell in far.cells.values():
		for color: Color in cell.get_node("Solid").mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
			kinds[roundi(color.a * (FarLook.Kind.size() - 1))] = true
	check([FarLook.Kind.GROUND, FarLook.Kind.STRIP, FarLook.Kind.WALL, FarLook.Kind.ROOF].all(func(kind: int) -> bool: return kinds.has(kind)), "they hold land, roads, walls and roofs")
	check(windowed > 20 and cut_windows == 0, "no window is cut off at a corner (%d walls)" % (windowed / 2))

	# Built chunks are left out of it, in the frame that they come and go.
	check(_far_mask_is_right(town) and town.chunks.size() >= 9, "its shaders are told which chunks are built (%d)" % town.chunks.size())
	var before: Array = town.chunks.keys()
	player.global_position += Vector3(WorldMap.CHUNK_SIZE * 3.0, 0.0, WorldMap.CHUNK_SIZE)
	var always := true
	for i in 1200:
		await process_frame
		always = always and _far_mask_is_right(town)
		if far.built_to() >= FirstPerson.FOG_USUAL and town._building == null and town.chunks.has(WorldMap.chunk_of(Vector2(player.global_position.x, player.global_position.z)) + Vector2i.ONE):
			break
	check(always and town.chunks.keys() != before, "also in every frame of a walk into other chunks")
	check(far.built_to() >= FirstPerson.FOG_USUAL, "and the far view follows")
	# A cell that comes near gets its shapes, and one left behind keeps only its cards.
	var solid_before := {}
	for cell: Vector2i in far.cells:
		solid_before[cell] = far.cells[cell].solid
	player.global_position += Vector3(WorldMap.CHUNK_SIZE * 5.0, 0.0, 0.0)
	for i in 3000:
		await process_frame
		var at := Vector2(player.global_position.x, player.global_position.z)
		if far.built_to() >= FirstPerson.FOG_USUAL and far._making == null and _far_shapes_are_right(far, at):
			break
	spot = Vector2(player.global_position.x, player.global_position.z)
	var gained := 0
	var lost := 0
	var left_over := 0
	for cell: Vector2i in far.cells:
		gained += int(far.cells[cell].solid and solid_before.get(cell) == false)
		lost += int(not far.cells[cell].solid and solid_before.get(cell) == true)
		left_over += 0 if far.cells[cell].solid else _far_walls_in(far.cells[cell])
	check(_far_shapes_are_right(far, spot) and gained > 0 and lost > 0, "walking on makes shapes of the cards ahead, and cards of the shapes behind (%d and %d cells)" % [gained, lost])
	check(left_over == 0 and _far_mask_is_right(town), "and nothing of a shape is left where there are cards")

	# Stepping back lets go of nothing that is still near enough, and going on does.
	var seen := {}
	for cell in FarView._cells_within(spot, FirstPerson.FOG_USUAL):
		seen[cell] = far.cells.get(cell)
	await _see_far(game, FirstPerson.FOG_USUAL - FarView.KEEP_PAST / 2.0)
	await frames(5)
	check(not seen.is_empty() and seen.keys().all(func(cell: Vector2i) -> bool: return seen[cell] != null and far.cells.get(cell) == seen[cell]), "a little less far keeps what was seen")
	await _see_far(game, FirstPerson.FOG_SURE)
	await frames(5)
	check(far.cells.is_empty(), "and no farther than the chunks keeps none")
	await see_first_person(game, false)
	game.free()
	FirstPerson.set_fog_distance(FirstPerson.FOG_SURE)

	# A building is from afar what it is nearby, though nothing in it is planned by then.
	world = await fixture_world()
	var same_tops := 0
	var same_roofs := 0
	var winged := 0
	var pitched := 0
	var with_windows := 0
	var windows_alike := 0
	var counted := 0
	var planned := 0
	for id: int in range(0, world.buildings.size(), 9):
		var afar_tops := world.tops_from_afar(id)
		var afar := RoofMaker.new(world, id, afar_tops)
		planned += int(world._plans.has(id) or world._plans_for_now.has(id))
		var near_tops := world.tops_of(id)
		var near := RoofMaker.new(world, id)
		counted += 1
		winged += int(near_tops.size() > 1)
		var alike := afar_tops.size() == near_tops.size()
		for i in near_tops.size() if alike else 0:
			# Not point for point: which way the plan is turned moves a wall by a hand's
			# width, and cutting a wing off can leave a spike with nothing in it.
			var area := absf(WorldMap._area(near_tops[i].outline))
			alike = alike and afar_tops[i].level == near_tops[i].level and absf(absf(WorldMap._area(afar_tops[i].outline)) - area) < 0.02 * area + 0.1
		same_tops += int(alike)
		if near.cover != RoofMaker.Cover.GRAVEL:
			pitched += 1
			alike = afar.cover == near.cover and afar.cover_color() == near.cover_color() and afar.blocks.size() == near.blocks.size()
			for i in near.blocks.size() if alike else 0:
				var one := afar.blocks[i]
				var other := near.blocks[i]
				# A gable across the roof is over the front door, which planning the rooms can move.
				alike = alike and one.level == other.level and one.along == other.along and one.lean == other.lean and one.ends == other.ends \
						and absf(one.rise - other.rise) < 0.1 and _rects_alike(one.rect, other.rect, 1.2 if one.cross else 0.3)
			same_roofs += int(alike)
		var style: String = world.shape_of(id).get("windows", "")
		var from_afar := style != "none" and (FarCell.WINDOWED.has(world.kind_of(id)) or not style.is_empty())
		with_windows += int(from_afar)
		windows_alike += int(from_afar == world.windows_on(id, 0).any(func(window: Dictionary) -> bool: return window.look != "hole"))
	check(planned == 0, "the far view plans no rooms")
	check(winged > 10 and same_tops == counted, "a house has its lower wings from afar too (%d of %d, %d with wings)" % [same_tops, counted, winged])
	check(pitched > 20 and same_roofs == pitched, "and its roof (%d of %d)" % [same_roofs, pitched])
	check(with_windows > 20 and windows_alike >= counted * 0.9, "windows are on the buildings that have them (%d of %d)" % [windows_alike, counted])

	# What a building is as cards.
	var plain := FarCell._boxes_of(PackedVector2Array([Vector2(0, 0), Vector2(20, 0), Vector2(20, 10), Vector2(0, 10)]))
	check(plain.size() == 1 and plain[0].is_equal_approx(Rect2(0, 0, 20, 10)), "a part that is a box is one card")
	var bent := FarCell._boxes_of(PackedVector2Array([Vector2(0, 0), Vector2(30, 0), Vector2(30, 10), Vector2(10, 10), Vector2(10, 30), Vector2(0, 30)]))
	var covered_area := 0.0
	for box in bent:
		covered_area += box.get_area()
	check(bent.size() > 1 and covered_area < 30.0 * 30.0 * 0.75 and covered_area >= 500.0, "one with a bend in it is several, so that it is no block from afar (%d, %.0f of 500)" % [bent.size(), covered_area])

	# Its colors.
	var look := FarLook.new()
	var steps := 0
	while not look.work(Time.get_ticks_usec() + 3000):
		steps += 1
	check(look.ready and steps > 0, "the pictures are read for their colors a few at a time (%d steps)" % steps)
	var kept_color := FarLook.stored(Color(0.25, 0.64, 4.0), FarLook.Kind.ROOF)
	check(kept_color.is_equal_approx(Color(0.5, 0.8, 1.0, 0.6)), "a color is kept as its root, with what it is of")
	var round_trip := true
	for light: float in [0.0, 0.004, 0.05, 0.3, 0.8, 1.0]:
		round_trip = round_trip and absf(FarLook.light_of(FarLook.albedo_of(light)) - light) < 0.0005
	check(round_trip, "light and what a shader writes for it go both ways")
	var red := look.wall(WallFinishes.Kind.BRICK, Color("98563f"))
	var painted := look.wall(WallFinishes.Kind.PAINT, Color("98563f"))
	check(look.mortar > 0.05 and look.mortar < 0.5 and red.g > painted.g * 0.9 and red.r < painted.r * 1.2, "brick is seen with its mortar (%.2f of it)" % look.mortar)
	check(look.road.get_luminance() < look.sidewalk.get_luminance() and look.sidewalk.get_luminance() < look.driveway.get_luminance(), "roads are darker than sidewalks, and those than driveways")
	check(look.frame.get_luminance() > look.pane.get_luminance() * 1.5, "a window is a light frame around dark panes")


func test_first_person_by_touch() -> void:
	var game := await new_game()
	var player: Player = game.player
	var zombie := keep_one_zombie(game)
	zombie.set_physics_process(false)
	zombie.max_health = 1.0e6
	zombie.health = zombie.max_health
	await see_first_person(game)
	player.global_position = Vector3.ZERO
	player.look = Vector2.ZERO
	touch(0, Vector2(100, 400), true)
	drag(0, Vector2(100, 340))
	touch(1, Vector2(600, 200), true)
	drag(1, Vector2(700, 200))
	await frames(10)
	check(player.touch_mode and player.velocity.length() > 1.0, "the left thumb walks")
	check(player.look.x < -0.4 and player.look.y == 0.0, "the right one turns the head")
	check(player._cooldown < 0.0 and not player.fire_held, "without shooting")
	touch(1, Vector2(700, 200), false)
	touch(0, Vector2(100, 340), false)
	await frames(10)
	var turned := player.look.x
	var before := FirstPerson.look_speed
	game.settings.look_speed.value = 2.0
	check(FirstPerson._saved("look_speed", 1.0, FirstPerson.SLOWEST, FirstPerson.FASTEST) == 2.0, "the look speed is saved on the device")
	player.look = Vector2.ZERO
	touch(1, Vector2(600, 200), true)
	drag(1, Vector2(700, 200))
	await frames(2)
	check(is_equal_approx(player.look.x, turned * 2.0), "and twice as much turns twice as far")
	touch(1, Vector2(700, 200), false)
	FirstPerson.set_look_speed(before)

	player.global_position = Vector3.ZERO
	player.look = Vector2.ZERO
	zombie.global_position = Vector3(0.65, 0, -8) # the crosshair just misses it
	await frames(2)
	var fire: Vector2 = game.touch.size + TouchControls.FIRE_AT
	touch(1, fire, true)
	await frames(3)
	check(player.fire_held and zombie.health < zombie.max_health, "the button fires, and helps an imprecise thumb")
	drag(1, fire + Vector2(-50, 0))
	await frames(2)
	check(player.fire_held and player.look.x > 0.2, "sliding on turns the head while it fires")
	touch(1, fire, false)
	await frames(2)
	check(not player.fire_held, "letting go stops")
	game.touch._set_touch_mode(true)
	var button := Rect2(game.touch.size + TouchControls.FIRE_AT, Vector2.ZERO).grow(TouchControls.FIRE_RADIUS)
	for other: Control in [game.touch.sprint_button, game.touch.reload_button, game.hud.hotbar, game.hud.gun_panel]:
		check(not button.intersects(other.get_global_rect()), "the fire button is clear of %s" % other.name)
	await see_first_person(game, false)
	game.free()


func test_touch() -> void:
	var game := await new_game()
	keep_one_zombie(game).set_physics_process(false)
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
	# The left thumb is still down, so this tap is the second finger.
	touch(1, game.hud.hotbar._slots[2].get_global_rect().get_center(), true)
	await frames(2)
	check(game.hud.hotbar.selected == 2, "a second finger can pick a hotbar slot")
	touch(1, Vector2.ZERO, false)
	touch(0, Vector2.ZERO, false)
	await frames(2)
	player.take_damage(1.0e6, "head")
	await create_timer(PlayerModel.DYING_TIME + 0.7).timeout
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


## Removes all zombies but one, which is outdoors if any are.
func keep_one_zombie(game: Node3D) -> Zombie:
	var zombies := get_nodes_of_type(game)
	zombies.sort_custom(func(a: Zombie, b: Zombie) -> bool: return game.town.building_at(a.global_position) < game.town.building_at(b.global_position))
	for zombie: Zombie in zombies.slice(1):
		zombie.free()
	return zombies[0]


func get_nodes_of_type(game: Node) -> Array:
	return game.get_children().filter(func(n: Node) -> bool: return n is Zombie)


## Where a bone is, seen from the character: +X right, -Z ahead.
func bone_at(model: Node3D, bone: String) -> Vector3:
	var skeleton: Skeleton3D = model.get_node("Model/Skeleton3D")
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


## How far the feet travel sideways (x) and ahead (z) over a second.
func foot_travel(model: Node3D) -> Vector3:
	var low := Vector3.INF
	var high := -Vector3.INF
	for i in 60:
		await process_frame
		low = low.min(bone_at(model, "foot_R"))
		high = high.max(bone_at(model, "foot_R"))
	return high - low


func test_models() -> void:
	var game := await new_game()
	var player: Player = game.player
	player.touch_mode = false
	var zombie := keep_one_zombie(game)
	zombie.set_physics_process(false)
	zombie.global_position = Vector3(0, 0, 40)
	player.aim_at(player.global_position + Vector3.FORWARD)
	await frames(30)
	check((await foot_travel(player.model)).length() < 0.05, "standing, the player's feet stay put")
	Input.action_press("move_up")
	await frames(20)
	var travel := await foot_travel(player.model)
	check(travel.z > 0.5 and travel.x < 0.3, "walking ahead, the legs stride ahead (%s)" % travel)
	check(bone_at(player.model, "hand_R").z < -0.35 and bone_at(player.model, "hand_L").z < -0.35, "with both hands on the gun out in front")
	Input.action_release("move_up")
	Input.action_press("move_right")
	await frames(20)
	travel = await foot_travel(player.model)
	check(travel.x > 0.5 and travel.z < 0.4, "walking sideways, they stride sideways (%s)" % travel)
	Input.action_release("move_right")
	player.hold(2)
	await frames(2)
	check(not player.model.get_node("Model/Skeleton3D/Bobcat").visible, "an empty hotbar slot puts the gun away")

	# Headless runs draw nothing, so nothing counts as on screen.
	zombie.get_node("OnScreen").queue_free()
	zombie.model.process_mode = Node.PROCESS_MODE_INHERIT
	zombie.model.walk(2.5)
	await frames(20)
	travel = await foot_travel(zombie.model)
	check(travel.z > 0.4, "a zombie's legs walk (%s)" % travel)
	var clips: AnimationPlayer = zombie.model.get_node("Model/AnimationPlayer")
	zombie.set_physics_process(true)
	zombie.global_position = player.global_position + Vector3(0, 0, 20)
	zombie.hear(zombie.global_position + Vector3(6, 0, 0), 30.0)
	await frames(60)
	check(zombie.state == Zombie.State.INVESTIGATING and clips.assigned_animation.begins_with("walk_"), "it walks towards a gunshot")
	zombie._search_left = 0.0
	await frames(3)
	check(zombie.state == Zombie.State.IDLE and clips.assigned_animation == "idle", "and stands again once it gives up")
	zombie.alert()
	zombie.global_position = player.global_position + Vector3(0, 0, 1)
	await frames(50)
	check(clips.assigned_animation in ["attack", "attack_left"], "and claws at the player in reach")
	game.free()


## Pixels of a model's texture to each of its own meters.
func pixels_per_meter(instance: MeshInstance3D, texture: Texture2D) -> float:
	var arrays := instance.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var size := texture.get_size()
	var surface := 0.0
	var painted := 0.0
	for i in range(0, order.size(), 3):
		surface += (points[order[i + 1]] - points[order[i]]).cross(points[order[i + 2]] - points[order[i]]).length()
		painted += absf(((uvs[order[i + 1]] - uvs[order[i]]) * size).cross((uvs[order[i + 2]] - uvs[order[i]]) * size))
	return sqrt(painted / surface)


func test_pixel_size() -> void:
	print("Pixels are the same size on everything")
	# Shaders divide by it, so woods and tufts turn white if it is too small.
	var lights := [Town.GRASS, Town.ASPHALT, Town.CONCRETE].map(Town._average_light)
	check(lights.all(func(light: float) -> bool: return light > 0.02 and light < 0.5), "the ground's average brightness is right %s" % [lights])
	# Parts of models that are finer on purpose: name -> how many times as fine.
	var finer := {}
	var icon_detail := 1.0 / Item.METERS_PER_PIXEL / PlayerModel.HELD_SCALE / PixelSize.for_scale(ZombieModel.SCALE)
	for id: String in PlayerModel.WEAPONS:
		# Each icon pixel spans two texels on a firearm and one on a melee weapon.
		var density := 2.0 if Sights.PLACES.has(id) else 1.0
		finer[PlayerModel.WEAPONS[id]] = density * icon_detail
	var sizes := {
		"ground tiles": Town.GRASS.get_width() / float(Town.GRASS_TILES.x) / Town.GROUND_TILE,
		"roads": Town.ASPHALT.get_width() / Town.GROUND_TILE, "paths": Town.CONCRETE.get_width() / Town.GROUND_TILE,
		"plants": Town.PLANTS.get_width() / PlantBed.SHEET.x / PlantBed.PICTURE,
		"windows": Windows.PIXELS, "rugs": FurnitureRules.RUG_PIXELS / Furniture.SIZE,
	}
	for kind: String in Foliage.PLACES:
		var spray: Array = Foliage.clump(kind, 0) if kind != "needles" else Foliage.bough(3.0, 0)
		var across: float = absf(spray[2][1].x - spray[2][0].x) * Foliage.SHEET.x
		sizes[kind + " on trees"] = across / spray[0][0].distance_to(spray[0][1])
	for part: String in ["fence", "privacy", "picket", "chain", "railing"]:
		var place: Rect2i = YardArt.PLACES[part]
		sizes[part + " fences across"] = place.size.x / YardArt.PANEL
		sizes[part + " fences up"] = place.size.y / WorldMap.FENCE_SHAPES[part][0]
	var shared := FileAccess.get_file_as_string("res://map/pixel_size.gdshaderinc")
	sizes["what shaders draw"] = shared.get_slice("PIXELS_PER_UNIT = ", 1).to_float()
	# How many times its size each model is drawn.
	var models := { "res://player/player.glb": ZombieModel.SCALE, "res://map/houses/furniture.glb": Furniture.SIZE,
			"res://map/street/cars.glb": 1.0, "res://map/street/clean_cars.glb": 1.0, "res://map/street/street_objects.glb": 1.0 }
	for kind: Zombie.Kind in ZombieModel.BODIES:
		models[ZombieModel.BODIES[kind].resource_path] = ZombieModel.SCALE * ZombieModel.HEIGHTS[kind]
	for path: String in models:
		var scene: Node = load(path).instantiate()
		for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			# Those drawn by a shader of the game have no texture of their own, but it lies beside them.
			var material := part.mesh.surface_get_material(0) as BaseMaterial3D
			var texture: Texture2D = material.albedo_texture if material and material.albedo_texture else load(path.get_basename() + ".png")
			sizes["%s in %s" % [part.name, path.get_file()]] = pixels_per_meter(part, texture) / models[path]
			sizes["%s in %s" % [part.name, path.get_file()]] /= icon_detail if path.begins_with("res://zombies/") else finer.get(str(part.name), 1.0)
			# Their hands are finer than the rest of them.
			if path.ends_with("player.glb") and part.name in ["Body", "Woman"]:
				sizes.erase("%s in %s" % [part.name, path.get_file()])
		scene.free()
	var off := sizes.keys().filter(func(what: String) -> bool: return absf(sizes[what] / PixelSize.PER_UNIT - 1.0) > 0.05)
	check(sizes.size() > 60 and off.is_empty(), "%d kinds of thing have %.0f pixels to a unit%s" % [sizes.size(), PixelSize.PER_UNIT,
			"" if off.is_empty() else ", but not " + ", ".join(off.map(func(what: String) -> String: return "%s (%.1f)" % [what, sizes[what]]))])


func test_floors() -> void:
	print("Rooms have floors of boards, tiles and carpet")
	var unknown := RoomFloors.OF.keys().filter(func(type: String) -> bool: return not HouseRules.ROOMS.has(type))
	check(unknown.is_empty(), "every room with a floor of its own exists %s" % [unknown])
	var kinds := RoomFloors.Kind.size()
	check(Town.FLOORS.get_width() == Town.FLOORS.get_height() * kinds, "floors.png has a square for each of %d kinds" % kinds)
	var code: String = Town.FLOOR_SHADER.code
	check(code.contains("KINDS = %d.0" % kinds) and code.contains("VARIED[%d]" % kinds), "and the shader knows as many")
	var seen := {}
	var alike := true
	for place_seed in 40:
		for type: String in HouseRules.ROOMS:
			seen[RoomFloors.of(type, place_seed).kind] = true
		alike = alike and RoomFloors.of("bedroom", place_seed) == RoomFloors.of("main_bedroom", place_seed)
		alike = alike and RoomFloors.of("bedroom", place_seed) == RoomFloors.of("bedroom", place_seed)
	check(seen.size() == kinds - 1, "houses have every kind but plaster, which is for ceilings")
	check(alike, "the bedrooms of a house are alike")
	for type: String in ["bath", "half_bath", "ensuite"]:
		check(RoomFloors.of(type, 1).kind == RoomFloors.Kind.SMALL_TILES, "a room of type %s has small tiles" % type)
	var turned := PackedVector2Array([Vector2(0, 0), Vector2(6, 8), Vector2(2, 11), Vector2(-4, 3)])
	check(is_equal_approx(RoomFloors.direction_of(turned), Vector2(6, 8).angle()), "boards lie along the longest wall")


func test_wall_finishes() -> void:
	print("Buildings have walls of siding, brick, stucco and blocks")
	var kinds := WallFinishes.Kind.size()
	check(Town.WALLS.get_width() == Town.WALLS.get_height() * kinds, "walls.png has a square for each of %d kinds" % kinds)
	var code: String = Town.WALLS_SHADER.code
	check(code.contains("KINDS = %d.0" % kinds) and code.contains("VARIED[%d]" % kinds) and code.contains("BRICK = %d;" % WallFinishes.Kind.BRICK), "and the shader knows as many")
	var unknown := HouseRules.KIND_OF_USE.values() + HouseRules.KIND_OF_CLASS.values()
	unknown = unknown.filter(func(kind: String) -> bool: return not WallFinishes.OF.has(kind))
	check(unknown.is_empty(), "every kind of building has walls to choose from %s" % [unknown])
	var seen := {}
	for place_seed in 60:
		for building: String in WallFinishes.OF:
			seen[WallFinishes.outside(building, place_seed).kind] = true
	check(seen.size() == kinds - 1 and not seen.has(WallFinishes.Kind.PAINT), "every finish is used, and paint only inside")

	var square := PackedVector2Array([Vector2(0, 0), Vector2(8, 0), Vector2(8, 8), Vector2(0, 8)])
	var turned := square.duplicate()
	turned.reverse()
	check(WallFinishes.way_out(square[0], square[1], square) == Vector2.UP and WallFinishes.way_out(square[0], square[1], turned) == Vector2.UP,
			"the way out of a wall does not depend on which way round the outline goes")
	var walls := MeshBuilder.new()
	walls.add_box(square[0], square[1], 0.0, 3.0, 0.26, Vector2.ZERO, Vector2.ZERO)
	WallFinishes.finish(walls, 0, WorldMap.new(), -1, 0, square[0], square[1], Vector2.UP, { "kind": WallFinishes.Kind.BRICK, "color": Color.RED })
	var right := true
	for i in walls.vertices.size():
		right = right and (walls.uv2s[i].y == WallFinishes.Kind.BRICK) == (walls.normals[i].z < -0.5)
	check(right, "only the face to the outside is brick")


## Builds these buildings and measures the faces that lie in the same place, facing the
## same way, and look different: those flicker. Gives [how many walls a neighbour covers,
## the area that flickers, where].
func shared_walls_of(world: WorldMap, row: PackedInt32Array) -> Array:
	var chunk := MapChunk.new()
	for id in row:
		chunk._add_building(world, id)
		# One building at a time, as each is raised to its own floor once it is made.
		while not chunk._jobs.is_empty():
			(chunk._jobs.pop_front() as Callable).call()
	var walls: MeshBuilder = chunk._walls
	var shared := 0
	for id in row:
		for wall in world.walls_of(id):
			var out := WallFinishes.way_out(wall.a, wall.b, world.buildings[id])
			var partly: Array[Vector3] = []
			shared += int(not WallFinishes.covered_by_neighbours(world, id, 0, wall.a, wall.b, out, false, partly).is_empty() or not partly.is_empty())
	var by_plane := {}
	for i in range(0, walls.vertices.size(), 3):
		var normal := walls.normals[i]
		if absf(normal.y) < 0.5:
			var key := Vector3i(roundi(normal.x * 50.0), roundi(normal.z * 50.0), roundi(normal.dot(walls.vertices[i]) * 200.0))
			by_plane.get_or_add(key, []).append(i)
	var flickers := 0.0
	var where := []
	for faces: Array in by_plane.values():
		for i in faces.size():
			for j in i:
				var one: int = faces[i]
				var two: int = faces[j]
				if walls.colors[one] == walls.colors[two] and walls.uv2s[one].y == walls.uv2s[two].y:
					continue
				var along := walls.normals[one].cross(Vector3.UP)
				var flat := func(k: int) -> PackedVector2Array:
					return PackedVector2Array(Array(walls.vertices.slice(k, k + 3)).map(func(v: Vector3) -> Vector2: return Vector2(v.dot(along), v.y)))
				for part in Geometry2D.intersect_polygons(flat.call(one), flat.call(two)):
					var area := WorldMap._area(part)
					flickers += area
					if area > 0.05:
						where.append([walls.vertices[one], walls.uvs[one], walls.uvs[two], snappedf(area, 0.01)])
	chunk.free()
	return [shared, flickers, where.slice(0, 5)]


func test_shared_walls() -> void:
	print("Houses in a row share a wall, and neither shows on the other")
	var world := await fixture_world()
	# Four in a row, and one end of another row. Some have an upper floor or a flat roof.
	var row := world.buildings_near(Rect2(-102, -229, 10, 102))
	var found := shared_walls_of(world, row)
	check(found[0] >= 4, "some of these %d buildings share walls (%d)" % [row.size(), found[0]])
	# Outlines with steps smaller than a wall is thick leave slivers.
	check(found[1] < 1.5, "no two faces lie in the same place (%.2f m2) %s" % [found[1], found[2]])


func test_zombie_outfits() -> void:
	for kind: Zombie.Kind in ZombieModel.BODIES:
		var surfaces := {}
		for injury in ZombieModel.INJURIES:
			var damaged := ZombieModel.new()
			damaged.become(kind, 0, (injury + 1) * ZombieModel.UNDAMAGED_LOOKS - 1)
			var torso: MeshInstance3D = damaged.get_node("Model/Skeleton3D/Body")
			surfaces[torso.mesh] = true
			var arrays := torso.mesh.surface_get_arrays(0)
			var binds: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var is_leg := kind == Zombie.Kind.CRAWLER
			var visible := {}
			for bind in binds:
				visible[torso.skin.get_bind_name(bind)] = true
			var limb := "foot_" if is_leg else "hand_"
			check(visible.has(limb + "R") == (injury not in [ZombieModel.Injury.LOWER_RIGHT, ZombieModel.Injury.RIGHT]) and visible.has(limb + "L") == (injury != ZombieModel.Injury.LEFT),
				"kind %d damage %d keeps the expected extremities" % [kind, injury])
			damaged.attack(0, 0.4)
			var swing := "attack_left" if not is_leg and not visible.has("hand_R") else "attack"
			check(damaged._player.assigned_animation == swing, "the attack uses a remaining hand")
			damaged.free()
		check(surfaces.size() == ZombieModel.INJURIES, "every injury has a shared mesh for kind %d" % kind)
		var styles := {}
		for style in ZombieModel.CHOICES:
			var colours := {}
			for shade in ZombieModel.HAIR.size():
				var sample := ZombieModel.new()
				sample.become(kind, 0, shade * ZombieModel.OUTFITS + style * ZombieModel.CLOTHES)
				var hair: MeshInstance3D = sample.get_node("Model/Skeleton3D/Hair/Style")
				var tint := hair.material_override as StandardMaterial3D
				check(tint.albedo_color == ZombieModel.HAIR.values()[shade],
					"kind %d style %d uses the selected hair colour %d" % [kind, style, shade])
				styles[hair.mesh] = true
				colours[tint.albedo_color] = true
				sample.free()
			check(colours.size() == ZombieModel.CHOICES, "kind %d style %d takes five natural colours" % [kind, style])
		check(styles.size() == ZombieModel.CHOICES, "kind %d has five hairstyles" % kind)
		var combinations := {}
		var shared: Texture2D
		var valid := true
		for outfit in ZombieModel.OUTFITS:
			var model := ZombieModel.new()
			model.become(kind, 0, outfit)
			var body: MeshInstance3D = model.get_node("Model/Skeleton3D/Body")
			var paint := body.material_override as ShaderMaterial
			if outfit == 0:
				shared = paint.get_shader_parameter("clothes")
				var strides: PackedVector2Array = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
				var axes := {}
				for stride in strides:
					axes[stride.sign()] = true
				valid = axes.has(Vector2.RIGHT) and axes.has(Vector2.DOWN) and axes.has(Vector2.ONE) and axes.has(Vector2.ZERO)
			valid = valid and shared != null and shared == paint.get_shader_parameter("clothes")
			var head: BoneAttachment3D = model.get_node("Model/Skeleton3D/Hair")
			var piece: Mesh = head.get_node("Style").mesh
			valid = valid and head.bone_name == "head" and piece != null and piece.surface_get_material(0).albedo_texture != null
			combinations[[paint.get_shader_parameter("choices"), piece]] = true
			model.free()
		check(valid and combinations.size() == ZombieModel.OUTFITS and ZombieModel.CHOICES >= 5,
			"kind %d mixes %d outfits using shared textures" % [kind, combinations.size()])


func test_zombie_kinds() -> void:
	var game := await new_game()
	game._clear_zombies()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var seen := {}
	var outfits := {}
	var strong: Array[Zombie.Kind] = [Zombie.Kind.MUSCULAR_MALE, Zombie.Kind.MUSCULAR_FEMALE]
	var slowest := INF
	var fastest := 0.0
	var fastest_runner := 0.0
	var slowest_strong := INF
	var fastest_strong := 0.0
	var slowest_crawler := INF
	var galloping := 0
	var crawlers := 0
	var runners := 0
	var others := 0
	for i in 700:
		game.horde.spawn(Vector3(999, 0, 999), rng)
		var zombie: Zombie = game.get_child(-1)
		seen[[zombie.kind, zombie.walk]] = true
		outfits[zombie.outfit] = true
		if zombie.kind in strong:
			slowest_strong = minf(slowest_strong, zombie.run_speed if zombie.runs else 0.0)
			fastest_strong = maxf(fastest_strong, zombie.run_speed)
		elif zombie.kind == Zombie.Kind.CRAWLER:
			slowest_crawler = minf(slowest_crawler, zombie.speed)
			galloping += int(zombie.runs)
			crawlers += 1
		else:
			slowest = minf(slowest, zombie.speed)
			fastest = maxf(fastest, zombie.speed)
			fastest_runner = maxf(fastest_runner, zombie.run_speed)
			runners += int(zombie.runs)
			others += 1
		zombie.free()
	for stride: int in [1, ZombieModel.CHOICES, ZombieModel.CHOICES * ZombieModel.CHOICES, ZombieModel.CLOTHES, ZombieModel.OUTFITS]:
		var choices := {}
		for outfit: int in outfits:
			@warning_ignore("integer_division")
			choices[outfit / stride % ZombieModel.CHOICES] = true
		check(choices.size() == ZombieModel.CHOICES, "the horde uses every choice at stride %d" % stride)
	check(seen.size() == Zombie.Kind.size() * ZombieModel.WALKS.size(), "every kind turns up with every walk")
	check(slowest >= 2.17 and fastest <= 3.17 and fastest - slowest > 0.7, "at speeds of %.2f to %.2f m/s" % [slowest, fastest])
	check(runners > others * 0.08 and runners < others * 0.20, "some of them run (%d of %d)" % [runners, others])
	var muscular := 700 - others - crawlers
	check(muscular > 10 and muscular < 50, "muscular ones are rare (%d of 700)" % muscular)
	check(crawlers > 15 and crawlers < 60 and galloping > crawlers * 0.15 and galloping < crawlers * 0.6, "so are crawlers, some of which gallop (%d, %d)" % [crawlers, galloping])
	check(slowest_crawler > fastest_strong, "and even the slowest outruns every muscular one (%.2f and %.2f m/s)" % [slowest_crawler, fastest_strong])
	check(slowest_strong > fastest_runner + 0.5, "and all of them run, faster than any other on two legs (%.2f and %.2f m/s)" % [slowest_strong, fastest_runner])
	for kind in strong:
		var strongest := Zombie.type_of(kind)
		check(Zombie.TYPES.keys().all(func(other: Zombie.Kind) -> bool:
			var type := Zombie.type_of(other)
			return other in strong or (strongest.health > type.health * 1.3 and strongest.damage > type.damage * 1.15)),
			"a %s is stronger than the rest" % strongest.name.to_lower())

	var by_speed := Zombie.TYPES.keys().map(func(kind: Zombie.Kind) -> ZombieType: return Zombie.type_of(kind))
	by_speed.sort_custom(func(a: ZombieType, b: ZombieType) -> bool: return a.run_speed < b.run_speed)
	for i in range(1, by_speed.size()):
		check(by_speed[i].notice_range > by_speed[i - 1].notice_range, "a %s is faster than a %s and sees further" % [by_speed[i].name.to_lower(), by_speed[i - 1].name.to_lower()])

	var hits := {}
	for kind: Zombie.Kind in Zombie.Kind.values():
		for gun: String in ["bobcat", "m1911", "g19"]:
			hits[[kind, gun]] = ceili(Zombie.type_of(kind).health / load("res://guns/%s.tres" % gun).damage)
	check(hits.values() == [4, 2, 3, 2, 1, 2, 8, 4, 6, 5, 3, 4, 16, 8, 12, 12, 6, 9, 2, 1, 1], "women take fewer hits than men, fat zombies more than others and muscular ones the most, with any gun (%s)" % [hits.values()])

	# A foot on the ground must move back as fast as the zombie moves on, or it skates.
	for kind: Zombie.Kind in Zombie.Kind.values():
		# One more than there are walks, for running.
		for walk in ZombieModel.WALKS.size() + 1:
			var running := walk == ZombieModel.WALKS.size()
			var crawls := kind == Zombie.Kind.CRAWLER
			var pace := 5.0 if running or crawls else 2.5
			var model := ZombieModel.new()
			model.scale = Vector3.ONE * 1.1
			game.add_child(model)
			model.become(kind, 0 if running else walk)
			if walk == 0:
				var clips: AnimationPlayer = model.get_node("Model/AnimationPlayer")
				# The list in docs/zombies.md.
				var missing := (["idle", "scurry", "gallop"] if crawls else ["idle", "run"] + ZombieModel.WALKS.keys()).filter(func(clip: String) -> bool:
					return not clips.has_animation(clip) or clips.get_animation(clip).loop_mode == Animation.LOOP_NONE)
				check(missing.is_empty(), "%s has every animation (missing: %s)" % [Zombie.Kind.keys()[kind], missing])
				check(clips.has_animation("hit") and clips.get_animation("hit").loop_mode == Animation.LOOP_NONE, "and reels once when hit")
				var gets_up := (Corpse.LYING + Corpse.SITTING).all(func(clip: String) -> bool:
					return clips.has_animation(clip) and clips.get_animation(clip).loop_mode == Animation.LOOP_NONE)
				check(gets_up, "and can get up from every way a corpse lies")
				check(clips.has_animation("attack") and is_equal_approx(clips.get_animation("attack").length, 3.0), "and an attack with a second for each part")
			if running:
				model.run(pace)
			else:
				model.walk(pace)
			await frames(20)
			for foot: String in ["foot_R", "foot_L"] + (["hand_R", "hand_L"] if crawls else []):
				var places: Array[Vector3] = []
				for i in 90:
					await process_frame
					places.append(bone_at(model, foot) * model.get_node("Model/Skeleton3D").global_basis.get_scale().x)
				var lowest: float = places.map(func(p: Vector3) -> float: return p.y).min()
				var speeds: Array[float] = []
				for i in range(1, places.size()):
					if maxf(places[i].y, places[i - 1].y) < lowest + (0.03 if crawls else 0.004):
						speeds.append((places[i].z - places[i - 1].z) * 60.0)
				speeds.sort()
				var middle := speeds[speeds.size() / 2]
				check(absf(middle - pace) < pace * (0.15 if crawls else 0.12), "%s %s keeps its %s planted (%.2f m/s)" % [Zombie.Kind.keys()[kind], "run" if running else ZombieModel.WALKS.keys()[walk], foot, middle])
			model.free()
	game.free()


func test_zombie_stats() -> void:
	# The backend's own file, so the copies the game falls back on cannot drift from it.
	var listed: Array = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../backend/zombies.json")))
	var ids := listed.map(func(stats: Dictionary) -> String: return stats.id)
	check(ids == Zombie.TYPES.values().map(func(type: ZombieType) -> String: return type.id), "the game and the backend have the same types (%s)" % [ids])
	for stats: Dictionary in listed:
		var type: ZombieType = load("res://zombies/types/%s.tres" % stats.id)
		for key: String in stats:
			check(type.get(key) == stats[key], "the %s's %s is the same in both (%s, %s)" % [stats.id, key, type.get(key), stats[key]])

	var game := await new_game()
	game._clear_zombies()
	var player: Player = game.player
	player.max_health = 1000.0
	player.health = 1000.0
	for kind in Belongings.GEAR: # what is worn would take something off
		player.belongings.slots[Belongings.slot_for(kind)] = null
	var man := dummy(game, player.global_position + Vector3(3.0, 0, 0))
	man.take_damage(5.0)
	var served := ServedStats.new()
	game.add_child(served)
	served.loaded.connect(game._use_stats)
	served.read('{"zombies": [{"id": "man", "health": 100, "speed": 5, "speed_variation": 0, "damage": 3, "attack_interval": 0.4, "stagger": 0, "attack_range": 2, "share": 0}, {"id": "woman", "health": -1, "share": 0}, {"id": "fat_man", "share": 0}, {"id": "muscular_man", "share": 0}, {"id": "muscular_woman", "share": 0}, {"id": "crawler", "share": 0}]}')
	check(man.max_health == 100.0 and man.health == 95.0 and man.speed == 5.0, "a zombie already there takes the backend's stats, and stays as hurt as it was")
	check(Zombie.type_of(Zombie.Kind.FEMALE).health == 18.0, "senseless stats are not used")
	check(Zombie.TYPES[Zombie.Kind.MALE].health == 35.0, "and the game's own copy is left alone")
	var rng := RandomNumberGenerator.new()
	check(range(50).all(func(_i: int) -> bool: return Zombie.random_kind(rng) == Zombie.Kind.FAT_FEMALE), "types with a share of 0 never turn up")
	man.set_physics_process(true)
	man.alert()
	await frames(60 * 4)
	var lost := 1000.0 - player.health
	check(lost >= 18.0 and lost <= 30.0 and is_zero_approx(fmod(lost, 3.0)), "it hits as hard and as often as they say (%.0f in 4 s)" % lost)
	ServedStats._by_id = {}
	game.free()


func test_zombies_run() -> void:
	var game := await new_game()
	game._clear_zombies()
	var player: Player = game.player
	var runner := dummy(game, player.global_position + Vector3(12.0, 0, 0))
	runner.run_luck = 0.0
	runner.refresh_type()
	var walker := dummy(game, player.global_position + Vector3(12.0, 0, 3.0))
	walker.run_luck = 0.99
	walker.refresh_type()
	check(runner.runs and not walker.runs, "luck decides which zombies run")
	for zombie: Zombie in [runner, walker]:
		zombie.set_physics_process(true)
		zombie.model.process_mode = Node.PROCESS_MODE_INHERIT
		zombie.type.notice_range = 0.0
		zombie.hear(player.global_position, 30.0)
	await frames(60)
	var flat := func(zombie: Zombie) -> float: return Vector2(zombie.velocity.x, zombie.velocity.z).length()
	check(is_equal_approx(flat.call(runner), runner.speed), "one that runs still walks to a noise (%.2f m/s)" % flat.call(runner))
	var clips: AnimationPlayer = runner.model.get_node("Model/AnimationPlayer")
	check(clips.assigned_animation.begins_with("walk"), "with its walk")
	runner.alert()
	walker.alert()
	await frames(45)
	check(is_equal_approx(flat.call(runner), runner.run_speed) and clips.assigned_animation == "run", "and runs at the player (%.2f m/s)" % flat.call(runner))
	check(is_equal_approx(flat.call(walker), walker.speed), "while the others walk (%.2f m/s)" % flat.call(walker))
	game.free()


func test_crawlers() -> void:
	var game := await new_game()
	game._clear_zombies()
	var player: Player = game.player
	var there := player.global_position + Vector3(9.0, 0, 0)
	for gallops: bool in [false, true]:
		var crawler := dummy(game, there, Zombie.Kind.CRAWLER)
		crawler.run_luck = 0.0 if gallops else 0.99
		crawler.refresh_type()
		crawler.set_physics_process(true)
		crawler.model.process_mode = Node.PROCESS_MODE_INHERIT
		crawler.alert()
		await frames(40)
		var clips: AnimationPlayer = crawler.model.get_node("Model/AnimationPlayer")
		check(clips.assigned_animation == ("gallop" if gallops else "scurry"), "a crawler comes at the player on all fours (%s)" % clips.assigned_animation)
		check(bone_at(crawler.model, "head").y < 1.0, "with its head low")
		crawler.free()

	# Level shots and swings would pass over it.
	var crawler := dummy(game, player.global_position + Vector3(0, 0, -4.0), Zombie.Kind.CRAWLER)
	crawler.set_physics_process(false)
	player.look_at(crawler.global_position)
	await frames(2)
	var chest := crawler.global_position + Vector3.UP * Player.MUZZLE_HEIGHT
	check(crawler.hit_spot(chest).y < 1.0, "a hit on it shows on its back")
	check(crawler.hit_spot(crawler.global_position).is_equal_approx(crawler.global_position), "and one lower down stays where it is")
	var health := crawler.health
	player.shoot()
	check(crawler.health < health, "a level shot hits it")
	game.free()


func test_running_and_dying() -> void:
	var game := await new_game()
	var player: Player = game.player
	player.touch_mode = false
	game._clear_zombies()
	player.aim_at(player.global_position + Vector3.FORWARD)
	Input.action_press("move_up")
	await frames(20)
	var walk := await foot_travel(player.model)
	Input.action_press("sprint")
	await frames(30)
	var run := await foot_travel(player.model)
	check(run.z > walk.z + 0.1 and run.y > walk.y + 0.1, "sprinting takes longer, higher strides (%s, walking %s)" % [run, walk])
	check(bone_at(player.model, "hand_R").z > -0.42, "with the gun pulled in")
	Input.action_press("shoot")
	await frames(15)
	check(bone_at(player.model, "hand_R").z < -0.40, "which comes up to shoot")
	for action: String in ["shoot", "sprint", "move_up"]:
		Input.action_release(action)
	player.energy = player.max_energy
	await frames(40)

	player.take_damage(1.0e6, "head")
	await frames(30)
	check(not game.hud.panel.visible and game.state == game.State.DEAD, "the restart screen waits for the body to fall")
	await frames(60)
	check(game.hud.panel.visible, "and then appears")
	check(bone_at(player.model, "head").y < 0.4 and bone_at(player.model, "hips").y < 0.3, "the body lies flat")
	game.free()

	# Facing a wall, it turns to where there is room.
	game = await new_game()
	player = game.player
	game._clear_zombies()
	var wall := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(6, 3, 0.2)
	wall.add_child(box)
	game.add_child(wall)
	wall.global_position = player.global_position + Vector3(0, 1.5, -0.7)
	player.aim_at(player.global_position + Vector3.FORWARD)
	await frames(3)
	player.take_damage(1.0e6, "head")
	await frames(90)
	var head: Vector3 = player.model.to_global(bone_at(player.model, "head"))
	check(head.z > wall.global_position.z + 0.25, "a body does not fall into a wall (%.2f m from it)" % (head.z - wall.global_position.z))
	game.free()

	# On stairs, it lies along the slope.
	var world := await fixture_world()
	game = await new_game(7, world)
	player = game.player
	game._clear_zombies()
	var here := Vector2(player.global_position.x, player.global_position.z)
	for id in world.buildings_near(Rect2(here, Vector2.ZERO).grow(90.0)):
		var plan := world.plan_of(id)
		if plan == null or plan.levels.size() < 2:
			continue
		var flight := plan.flight_from(0)
		var foot := HousePlan.stairs_end(flight, false)
		var top := HousePlan.stairs_end(flight, true)
		var middle := (foot + top) / 2.0
		player.global_position = Vector3(middle.x, HousePlan.FLOOR_HEIGHT / 2.0, middle.y)
		await game.town.build_around(middle)
		await frames(10)
		# Across the stairs, where there is no room.
		var side := (top - foot).orthogonal()
		player.aim_at(player.global_position + Vector3(side.x, 0, side.y))
		player.take_damage(1.0e6, "head")
		await frames(90)
		var worst := 0.0
		for bone: String in ["head", "hips", "foot_R", "foot_L"]:
			var at: Vector3 = player.model.to_global(bone_at(player.model, bone))
			worst = maxf(worst, absf(at.y - game.town.height_at(at) - 0.18))
		check(worst < 0.3, "on stairs, the body lies along them (%.2f m off at most)" % worst)
		break
	game.free()


## The names of the player's meshes that show, but for what is in hand.
func shown_parts(player: Player) -> Array[String]:
	var parts: Array[String] = []
	for part in player.model.get_node("Model/Skeleton3D").find_children("*", "MeshInstance3D", false):
		if part.visible and not PlayerModel.WEAPONS.values().has(str(part.name)):
			parts.append(String(part.name))
	parts.sort()
	return parts


## What is worn shows on the body, and with nothing on there is only the body.
## The left hand takes the magazine out and brings a full one, at the pace of the gun.
func test_reloading() -> void:
	print("Reloading")
	var game := await new_game()
	var player: Player = game.player
	var model := player.model
	# As drawn: bone_at() does not see what PlayerJoints does.
	var parts := {}
	var skeleton: Skeleton3D = model.get_node("Model/Skeleton3D")
	for bone: String in ["magazine", "hand_R", "hand_L"]:
		parts[bone] = BoneAttachment3D.new()
		parts[bone].bone_name = bone
		model.get_node("Model/Skeleton3D").add_child(parts[bone])
	var drawn_at := func(bone: String) -> Vector3: return parts[bone].global_position / model.scale.x
	player.items[1] = load("res://guns/ruger1022.tres").duplicate()
	player.items[1].ammo = 10
	for slot in 2:
		player.hold(slot)
		await frames(20)
		var what := player.gun.name
		player.gun.reload_time = 2.0
		var apart: float = drawn_at.call("hand_R").distance_to(drawn_at.call("hand_L"))
		check(drawn_at.call("magazine").distance_to(drawn_at.call("hand_R")) < 0.01, "the magazine of the %s is in it" % what)
		player.ammo = 1
		player.reload()
		await frames(52) # a bit over 0.4 of the way
		check(game.sound._close.back().stream == preload("res://audio/release.wav"), "the magazine comes out with a click")
		check(drawn_at.call("magazine").distance_to(drawn_at.call("hand_L")) < 0.15 and drawn_at.call("magazine").distance_to(drawn_at.call("hand_R")) > 0.25, "halfway, it is in the left hand")
		check(drawn_at.call("hand_L").y < drawn_at.call("hand_R").y - 0.15, "which is down at the belt")
		await frames(38)
		check(game.sound._close.back().stream == preload("res://audio/insert.wav"), "the new magazine clicks in before the slide moves")
		check(player.is_reloading() and drawn_at.call("magazine").distance_to(drawn_at.call("hand_R")) < 0.01, "then a full one is in the gun")
		await frames(60)
		check(not player.is_reloading() and absf(drawn_at.call("hand_R").distance_to(drawn_at.call("hand_L")) - apart) < 0.02, "and both hands are back on it")
	# The fingers close around what is held, and let go of it.
	var bend := func(bone: String) -> float: return skeleton.get_bone_pose_rotation(skeleton.find_bone(bone)).get_angle()
	check(bend.call("middle2_R") > 1.0 and bend.call("middle2_L") > 0.5, "the fingers are closed around the rifle")
	player.hold(2)
	await frames(30)
	check(bend.call("middle2_R") < 0.7 and bend.call("middle2_L") < 0.7, "and hang open with nothing in hand")
	player.hold(1)
	await frames(10)
	# Another weapon in hand breaks it off.
	player.ammo = 1
	player.reload()
	await frames(45)
	player.hold(0)
	await frames(2)
	check(not player.is_reloading() and drawn_at.call("magazine").distance_to(drawn_at.call("hand_R")) < 0.01, "changing guns puts the magazine back at once")
	game.free()


func test_clothes() -> void:
	var was := PlayerModel.body
	PlayerModel.body = "man"
	var game := await new_game()
	var player: Player = game.player
	game._clear_zombies()
	await frames(3)
	var dressed := shown_parts(player)
	check(dressed == (["Body", "Boots", "Jeans", "Tshirt"] as Array[String]), "a run starts in a T-shirt and jeans (%s)" % [dressed])
	for kind in Belongings.GEAR:
		player.belongings.slots[Belongings.slot_for(kind)] = null
	await frames(3)
	check(shown_parts(player) == (["Body"] as Array[String]), "with everything off, there is only the body (%s)" % [shown_parts(player)])
	game.admin.body_buttons.woman.pressed.emit()
	check(shown_parts(player) == (["Woman"] as Array[String]), "the admin menu changes who the player is")
	check(PlayerModel._saved_body() == "woman", "and that is kept")

	player.set_physics_process(false)
	player.model.wear({ "pants": { "look": "jeans", "tint": Color.RED }, "shirt": { "look": "from the future", "tint": Color.GREEN } })
	check(shown_parts(player) == (["Boots", "Jeans", "Tshirt", "Woman"] as Array[String]), "jeans go with boots, and a shirt without a model of its own still covers the body")
	var skeleton: Node = player.model.get_node("Model/Skeleton3D")
	check(skeleton.get_node("Jeans").get_active_material(0).albedo_color == Color.RED, "clothes take their color")
	check(skeleton.get_node("Boots").get_active_material(0).albedo_color == Color.WHITE, "but the boots do not")
	player.model.wear({ "jacket": { "look": "jacket" }, "shirt": { "look": "tshirt" } })
	check(shown_parts(player).has("Jacket") and not shown_parts(player).has("Tshirt"), "nothing is drawn under a jacket")
	for slot: String in PlayerModel.LOOKS:
		check(Belongings.GEAR.has(slot), "clothes for the %s go in a slot there is" % slot)
	player.model.set_body(was)
	game.free()


## The arms suit what is in hand: a gun, a melee weapon or nothing.
func test_holding() -> void:
	var game := await new_game()
	var player: Player = game.player
	player.touch_mode = true
	game._clear_zombies()
	var skeleton: Node3D = player.model.get_node("Model/Skeleton3D")
	var hammer: Item = load("res://items/hammer.tres")
	check(hammer is MeleeWeapon and Item.all().any(func(item: Item) -> bool: return item.id == "hammer"), "the hammer is one of the items")
	player.items[1] = hammer
	for slot in 3:
		var what: String = ["a gun", "a hammer", "nothing"][slot]
		player.hold(slot)
		player.move_stick = Vector2.ZERO
		player.sprint_held = false
		await frames(30)
		check(skeleton.get_node("Bobcat").visible == (slot == 0) and skeleton.get_node("Hammer").visible == (slot == 1), "holding %s shows just that" % what)
		var right := bone_at(player.model, "hand_R")
		var left := bone_at(player.model, "hand_L")
		if slot == 0:
			check(right.distance_to(left) < 0.2, "a gun is held in both hands")
		else:
			check(left.x < -0.2 and left.y < 1.0 and right.x > 0.2, "holding %s, the arms are apart and the left one hangs" % what)
		if slot == 1:
			check(right.y > left.y + 0.05, "with the hammer held up in the right (%.2f m, the left %.2f)" % [right.y, left.y])
		for running: bool in [false, true]:
			player.energy = player.max_energy
			player.move_stick = Vector2.UP
			player.sprint_held = running
			await frames(40)
			var low := Vector3.INF
			var high := -Vector3.INF
			var opposite := 0.0
			for i in 60:
				await process_frame
				var hand := bone_at(player.model, "hand_L")
				low = low.min(hand)
				high = high.max(hand)
				opposite += (hand.z - bone_at(player.model, "hips").z + 0.1) * (bone_at(player.model, "foot_R").z - bone_at(player.model, "foot_L").z)
			var swing := high - low
			var gait := "running" if running else "walking"
			if slot > 0:
				check(swing.z > 0.15 and opposite > 0.0, "%s with %s, the free arm swings against the legs (%s)" % [gait, what, swing])
			elif running:
				check(swing.y < 0.03 and swing.x < 0.03, "running, the gun hardly bobs (%s)" % swing)
	# A rifle is held at the shoulder, with the left hand further along it.
	player.items[1] = load("res://guns/ruger1022.tres").duplicate()
	player.hold(1)
	player.move_stick = Vector2.ZERO
	player.sprint_held = false
	await frames(40)
	check(skeleton.get_node("Ruger1022").visible and not skeleton.get_node("Bobcat").visible and not skeleton.get_node("Hammer").visible, "holding a rifle shows just that")
	player.items[1] = load("res://items/pocket_knife.tres").duplicate()
	player.hold(1)
	await frames(3)
	check(PlayerModel.WEAPONS.values().filter(func(part: String) -> bool: return skeleton.get_node(part).visible) == ["Knife"], "holding a knife shows just that")
	player.items[1] = load("res://guns/ruger1022.tres").duplicate()
	player.items[1].ammo = 10 # or it would be reloading
	player.hold(1)
	await frames(40)
	var grip := bone_at(player.model, "hand_R")
	var ahead := bone_at(player.model, "hand_L")
	check(grip.y > 1.15 and ahead.z < grip.z - 0.1, "it is raised, with the left hand ahead of the right (%s, %s)" % [ahead, grip])
	player.energy = player.max_energy
	player.move_stick = Vector2.UP
	player.sprint_held = true
	await frames(60)
	check(bone_at(player.model, "hand_R").y < grip.y - 0.1, "and carried lower while sprinting")
	player.move_stick = Vector2.ZERO
	player.sprint_held = false
	player.items[1] = hammer
	# A shot needs a gun, and dying works with any grip.
	player.hold(1)
	player.move_stick = Vector2.ZERO
	player.fire_held = true
	var ammo := player.ammo
	await frames(20)
	check(player.ammo == ammo and not player.model.aiming, "a hammer does not shoot")
	player.take_damage(1.0e6, "head")
	await frames(90)
	check(bone_at(player.model, "head").y < 0.4, "and the player falls with it in hand")
	game.free()


## A zombie at a spot, already placed when it is added.
func dummy(game: Node3D, at: Vector3, kind := Zombie.Kind.MALE) -> Zombie:
	var zombie: Zombie = load("res://zombies/zombie.tscn").instantiate()
	zombie.kind = kind
	zombie.position = at
	zombie.town = game.town
	zombie.target = game.player
	game.add_child(zombie)
	return zombie


func test_melee() -> void:
	var game := await new_game()
	var player: Player = game.player
	player.touch_mode = true
	game._clear_zombies()
	await frames(2)
	player.items[1] = null
	game.hud.hotbar.give(load("res://items/hammer.tres"))
	var hammer: MeleeWeapon = player.held
	var ammo := player.ammo
	var here := player.global_position
	var front := dummy(game, here + Vector3(0, 0, -1.3))
	var behind := dummy(game, here + Vector3(0, 0, 1.5))
	var far := dummy(game, here + Vector3(0.3, 0, -3.5))
	var full := front.health
	player.fire_held = true
	await frames(2)
	player.fire_held = false
	check(player._swing == Player.Swing.WINDUP and is_equal_approx(player.energy, player.max_energy - hammer.energy_cost()), "the button starts a swing, which costs energy")
	await frames(int(hammer.windup_time() * 60.0) - 3)
	check(front.health == full, "winding up hurts nobody")
	await frames(12)
	check(is_equal_approx(front.health, full - hammer.damage), "the strike hits once")
	check(behind.health == full and far.health == full, "but not behind the player or out of reach")
	check(front.is_staggered() and front.model._player.assigned_animation == "hit", "the zombie reels")
	check(player._swing == Player.Swing.STRIKE or player._swing == Player.Swing.RECOVERY, "the player follows through")
	await frames(4)
	await frames(10)
	check(front.global_position.z < here.z - 1.6, "the blow pushes it back (%.2f m away)" % (here.z - front.global_position.z))
	var health := player.health
	behind.free()
	far.free()
	await frames(20)
	check(player.health == health, "a reeling zombie does not attack")
	await frames(20)
	check(not player.is_swinging() and not front.is_staggered() and front.state == Zombie.State.CHASING, "both recover, and the zombie comes on")
	check(front.health == full - hammer.damage, "one press is one swing")
	check(player.ammo == ammo, "no rounds are used")
	front.free()

	# Every way of attacking.
	var spot := dummy(game, player.global_position + Vector3(1.3, 0, 0), Zombie.Kind.FEMALE)
	player.aim_at(spot.global_position)
	player.fire_held = true
	await frames(2)
	player.fire_held = false
	await frames(38)
	check(not is_instance_valid(spot) or spot.health <= 0.0, "a tap on the button swings, and kills a woman")
	await frames(40)
	player.touch_mode = false
	Input.action_press("shoot")
	await frames(2)
	check(player.is_swinging(), "so does the mouse button")
	player.energy = player.max_energy
	var swings := 0
	var was := Player.Swing.WINDUP
	for i in 700:
		await physics_frame
		if player._swing == Player.Swing.WINDUP and was != player._swing:
			swings += 1
		was = player._swing
		if player.is_tired():
			break
	check(swings >= 4 and swings <= 9 and player.is_tired(), "holding it swings on until the player is tired (%d more)" % swings)
	while player.is_swinging():
		await physics_frame
	await frames(10)
	check(not player.is_swinging(), "who then has to rest")
	Input.action_release("shoot")
	await frames(2)
	player.energy = player.max_energy
	player.condition.tired = false

	# Changing items does not skip the recovery.
	Input.action_press("shoot")
	await frames(3)
	Input.action_release("shoot")
	var slot: int = game.hud.hotbar.selected
	player.hold(0)
	check(not player.is_swinging(), "changing items drops the swing")
	player.hold(slot)
	Input.action_press("shoot")
	await frames(5)
	check(not player.is_swinging(), "without a quicker next one")
	await frames(30)
	check(player.is_swinging(), "which comes in time")
	Input.action_release("shoot")
	while player.is_swinging():
		await physics_frame

	# Through a wall, and at a crowd.
	player.aim_at(player.global_position + Vector3.FORWARD)
	var crowd: Array[Zombie] = []
	for x: float in [-0.9, 0.0, 0.9]:
		crowd.append(dummy(game, player.global_position + Vector3(x, 0, -1.2)))
	var wall := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(6, 3, 0.1)
	wall.add_child(box)
	game.add_child(wall)
	wall.global_position = player.global_position + Vector3(0, 1.5, -0.6)
	await frames(1)
	check(player.strike(hammer) == 0, "a wall stops a swing")
	wall.free()
	await frames(1)
	check(player.strike(hammer) == 2 and crowd[1].health < crowd[1].max_health, "a hammer hits two of a crowd, and whoever is straight ahead")
	for zombie in crowd:
		zombie.health = zombie.max_health
	hammer.damage_type = "sharp"
	check(player.strike(hammer) == 3, "something sharp hits three")

	# Killed in the middle of a swing.
	Input.action_press("shoot")
	await frames(10)
	Input.action_release("shoot")
	player.take_damage(1.0e6, "head")
	await frames(90)
	check(not player.is_swinging() and bone_at(player.model, "head").y < 0.4, "dying ends a swing")
	game.free()


func test_zombie_attack() -> void:
	var game := await new_game()
	var player: Player = game.player
	player.max_health = 1000.0
	player.health = 1000.0
	game._clear_zombies()
	await frames(2)
	var here := player.global_position
	player.aim_at(here + Vector3.FORWARD)
	var man := dummy(game, here + Vector3(0, 0, -1.2))
	man.alert()
	man._reaction = 0.0
	await frames(3)
	var type := man.type
	var windup := type.attack_interval * Zombie.ATTACK_SHARES[Zombie.Attack.WINDUP]
	check(man._attack == Zombie.Attack.WINDUP and man.is_attacking(), "in reach, it winds up")
	await frames(int(windup * 60.0) - 6)
	check(player.health == 1000.0 and man._attack == Zombie.Attack.WINDUP, "being close to it does not hurt yet")
	player.sprint_held = true
	await frames(18)
	check(is_equal_approx(player.health, 1000.0 - type.damage * 0.96), "the strike does, once, less the 4% that a T-shirt and jeans take off")
	check(player.is_staggered() and player.global_position.z > here.z + 0.1, "it staggers the player, and pushes them back (%.2f m)" % (player.global_position.z - here.z))
	check(player.model._joints.jolt.length() > 0.3, "whose body shows it")
	var flash: HitFlash = game.hud.get_node("HitFlash")
	check(flash.visible and flash._paint.get_shader_parameter("from").is_equal_approx(Vector2.UP), "the screen turns red on the side it came from")
	check(game.blood.visible, "and the player bleeds")
	var ammo := player.ammo
	Input.action_press("shoot")
	await frames(5)
	check(player.ammo == ammo, "a staggered player cannot shoot")
	await frames(int(type.stagger * 60.0))
	check(not player.is_staggered() and player.ammo < ammo, "but can right after")
	Input.action_release("shoot")
	await frames(2)
	man.free()

	# Stepping away or aside in time.
	for step: Vector3 in [Vector3(0, 0, 1.2), Vector3(1.1, 0, -1.9)]:
		here = player.global_position
		var dodged := dummy(game, here + Vector3(0, 0, -1.2))
		dodged.alert()
		dodged._reaction = 0.0
		var health := player.health
		while dodged._attack != Zombie.Attack.STRIKE:
			await physics_frame
		player.global_position += step
		await frames(20)
		check(player.health == health and dodged._has_struck, "a strike misses a player who has moved by %s" % step)
		dodged.free()

	# Any hit that lands breaks it off.
	player._steady_left = 0.0
	for weapon: String in ["a shot", "a hammer"]:
		here = player.global_position
		player.aim_at(here + Vector3.FORWARD)
		var hit := dummy(game, here + Vector3(0, 0, -1.2), Zombie.Kind.FAT_MALE)
		hit.alert()
		hit._reaction = 0.0
		await frames(20)
		check(hit.is_attacking(), "a zombie winds up")
		var health := player.health
		if weapon == "a shot":
			make_exact(player.gun)
			player.shoot()
		else:
			player.strike(load("res://items/hammer.tres"))
		check(not hit.is_attacking() and hit.is_staggered() and hit.model._player.assigned_animation == "hit", "%s breaks off its attack" % weapon)
		await frames(45)
		check(player.health == health, "which never lands")
		hit.free()
	var calm := dummy(game, player.global_position + Vector3(0, 0, -4))
	calm.set_physics_process(false)
	player.shoot()
	check(calm.health < calm.max_health and not calm.is_staggered(), "a shot at one that is not attacking does not stagger it")
	calm.free()

	# A hit breaks off the player's swing too.
	player.hold(1)
	player.put_item(1, load("res://items/hammer.tres"))
	player.hold(1)
	player._cooldown = 0.0
	player.energy = player.max_energy
	Input.action_press("shoot")
	await frames(4)
	check(player.is_swinging(), "the player winds up")
	player.stagger(0.3, Vector3(0, 0, 3))
	check(not player.is_swinging(), "a hit breaks off the swing")
	Input.action_release("shoot")
	await frames(20)
	player.stagger(0.3, Vector3(0, 0, 3))
	check(not player.is_staggered(), "a second hit right after does not stagger again")
	check(flash.visible, "but it shows")
	await frames(45)
	check(not flash.visible, "for a moment")
	player.stagger(0.3, Vector3(0, 0, 3))
	check(player.is_staggered(), "a later one does")

	# How the types differ.
	var types := {}
	for kind: Zombie.Kind in Zombie.TYPES:
		types[kind] = Zombie.type_of(kind)
	for pair: Array in [[Zombie.Kind.MALE, Zombie.Kind.FEMALE], [Zombie.Kind.FAT_MALE, Zombie.Kind.FAT_FEMALE],
			[Zombie.Kind.FAT_MALE, Zombie.Kind.MALE], [Zombie.Kind.FAT_FEMALE, Zombie.Kind.FEMALE],
			[Zombie.Kind.MUSCULAR_MALE, Zombie.Kind.MUSCULAR_FEMALE]]:
		var heavy: ZombieType = types[pair[0]]
		var light: ZombieType = types[pair[1]]
		check(heavy.attack_interval > light.attack_interval and heavy.damage > light.damage and heavy.stagger > light.stagger,
			"a %s attacks slower and harder than a %s" % [heavy.name.to_lower(), light.name.to_lower()])
	game.free()


func test_gear_stats() -> void:
	var listed: Array = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../backend/gear.json")))
	var ids := []
	for stats: Dictionary in listed:
		ids.append(stats.id)
		var gear := load("res://gear/%s.tres" % stats.id) as Gear
		check(gear != null and gear.name == stats.name and gear.worn_as == stats.type and gear.protection == stats.protection, "the backend's %s is the same in the game" % stats.id)
	for item in Item.all():
		if item is Gear:
			check(ids.has(item.id), "the game's %s is in the backend" % item.id)

	# Each pocket is 2x2 and apart from the others, so two never hold one thing.
	for pair: Array in [["jeans", 2], ["cargo_pants", 4], ["tshirt", 0]]:
		var gear: Gear = load("res://gear/%s.tres" % pair[0])
		check(gear.pockets.size() == pair[1] and gear.pockets.all(func(p: Rect2i) -> bool: return p.size == Vector2i(2, 2)), "%s have %d pockets of 2x2" % [gear.name, pair[1]])
		check(not gear.cells_of_room().any(func(c: Vector2i) -> bool: return gear.encloses(c, Vector2i(3, 1)) or gear.encloses(c, Vector2i(1, 3))), "which do not connect")

	var game := await new_game()
	var player: Player = game.player
	check(player.belongings.protection() == 4.0, "a T-shirt and jeans take off 4%")
	player.belongings.slots[Belongings.slot_for("pants")] = null
	check(player.belongings.protection() == 1.0, "and the T-shirt alone 1%")

	# Colors.
	var seen := {}
	for i in 40:
		var shirt: Gear = Belongings.new_item(load("res://gear/tshirt.tres"))
		seen[shirt.tint] = true
		var jeans: Gear = Belongings.new_item(load("res://gear/jeans.tres"))
		check(jeans.tint.b >= jeans.tint.g and jeans.tint.g >= jeans.tint.r * 0.99, "jeans are blue to black (%s)" % jeans.tint.to_html(false))
		var cargo: Gear = Belongings.new_item(load("res://gear/cargo_pants.tres"))
		check(cargo.tint.s < 0.35 and cargo.tint.v < 0.55, "cargo pants are dark green, gray or black (%s)" % cargo.tint.to_html(false))
	check(seen.size() > 30, "T-shirts come in many colors")
	check(load("res://gear/tshirt.tres").tint == Color.WHITE, "and the original stays undyed")
	var worn: Gear = player.belongings.gear_in(Belongings.slot_for("shirt"))
	check(player.belongings.outfit()["shirt"] == {"look": "tshirt", "tint": worn.tint}, "the outfit names what is worn, and its color")

	var served := ServedStats.new()
	game.add_child(served)
	served.loaded.connect(player.refresh_gun)
	served.read('{"gear": [{"id": "tshirt", "protection": 5}]}')
	check(player.belongings.protection() == 5.0, "what is worn takes the backend's stats")
	ServedStats._by_id = {}
	game.free()


## What a run starts with beside the gun: weak and short, but quick.
func test_pocket_knife() -> void:
	var game := await new_game()
	var player: Player = game.player
	player.touch_mode = true
	game._clear_zombies()
	game.hud.hotbar.select(1)
	var knife: MeleeWeapon = player.held
	check(knife.id == "pocket_knife", "the second slot takes the knife in hand")
	await frames(2)
	var zombie := dummy(game, player.global_position + Vector3(0, 0, -1.2))
	var hits := 0
	var health := zombie.health
	player.fire_held = true
	for i in 60 * 5:
		await frames(1)
		if not is_instance_valid(zombie) or zombie.health < health:
			hits += 1
			if not is_instance_valid(zombie) or zombie.health <= 0.0:
				break
			health = zombie.health
	player.fire_held = false
	check(hits == ceili(35.0 / knife.damage) and player.health == player.max_health, "holding on stabs a lone zombie to death before it can hurt (%d hits)" % hits)
	check(player.energy > player.max_energy / 2.0, "with energy to spare (%d left)" % player.energy)
	var far := dummy(game, player.global_position - player.global_basis.z * (knife.reach() + Zombie.RADIUS + 0.1))
	check(player.strike(knife) == 0 and player.strike(load("res://items/hammer.tres")) == 1, "it misses what a hammer would still reach")
	far.free()
	game.free()


func test_melee_stats() -> void:
	var listed: Array = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../backend/melee.json")))
	var ids := []
	for stats: Dictionary in listed:
		ids.append(stats.id)
		var weapon := load("res://items/%s.tres" % stats.id) as MeleeWeapon
		check(weapon != null, "the backend's %s is in the game" % stats.id)
		for key: String in stats:
			check(weapon.get(key) == stats[key], "its %s is the same in both (%s, %s)" % [key, weapon.get(key), stats[key]])
	for item in Item.all():
		if item is MeleeWeapon:
			check(ids.has(item.id), "the game's %s is in the backend" % item.id)

	# How loud they are.
	var quietest_gun := INF
	var quietest_blunt := INF
	var loudest := {"blunt": 0.0, "sharp": 0.0}
	for item in Item.all():
		if item is Gun:
			quietest_gun = minf(quietest_gun, item.hearing_range)
		elif item is MeleeWeapon:
			loudest[item.damage_type] = maxf(loudest[item.damage_type], item.hearing_range)
			if item.damage_type == "blunt":
				quietest_blunt = minf(quietest_blunt, item.hearing_range)
	check(loudest.blunt < quietest_gun and loudest.sharp < quietest_blunt, "guns are louder than blunt weapons, and those than sharp ones")

	var hammer: MeleeWeapon = load("res://items/hammer.tres").duplicate()
	var sledge: MeleeWeapon = hammer.duplicate()
	sledge.use_stats({"power": 99.0, "length": 0.9, "weight": 4.5, "damage_type": "spongy", "damage": -1.0})
	check(sledge.damage == hammer.damage and sledge.damage_type == "blunt", "senseless stats are not used")
	check(sledge.reach() > hammer.reach(), "longer reaches further")
	check(sledge.windup_time() > hammer.windup_time() and sledge.recovery_time() > hammer.recovery_time() and sledge.energy_cost() > hammer.energy_cost(), "heavier is slower and more tiring")
	check(sledge.stagger_time() > hammer.stagger_time(), "and staggers for longer")
	check(sledge.power == 10.0 and sledge.push() > hammer.push() and sledge.knockback() > hammer.knockback(), "more power knocks back harder, up to 10")
	var gun: Gun = load("res://guns/m1911.tres").duplicate()
	gun.power = hammer.power
	check(is_equal_approx(hammer.knockback(), gun.knockback()), "and throws a body as a gun of the same power does")
	var blade: MeleeWeapon = hammer.duplicate()
	blade.use_stats({"damage_type": "sharp"})
	check(blade.stagger_time() < hammer.stagger_time() and blade.targets() > hammer.targets(), "sharp staggers less but cuts through more")
	var knife: MeleeWeapon = load("res://items/pocket_knife.tres")
	var seconds := func(weapon: MeleeWeapon) -> float: return weapon.windup_time() + weapon.strike_time() + weapon.recovery_time()
	check(knife.reach() < hammer.reach() and knife.damage < hammer.damage and seconds.call(knife) < 0.6 * seconds.call(hammer), "the knife is shorter, weaker and much faster than the hammer")
	check(knife.damage / seconds.call(knife) < hammer.damage / seconds.call(hammer), "but not the better one for it")
	for weapon: MeleeWeapon in [knife, hammer]:
		check(weapon.stagger_time() < 0.75 * seconds.call(weapon), "%s cannot hold a zombie still for good" % weapon.name)

	var game := await new_game()
	var player: Player = game.player
	player.put_item(1, load("res://items/hammer.tres"))
	var served := ServedStats.new()
	game.add_child(served)
	served.loaded.connect(player.refresh_gun)
	served.read('{"melee": [{"id": "hammer", "damage": 33, "power": 7, "weight": 2}]}')
	check(player.items[1].damage == 33.0 and player.items[1].power == 7.0 and player.items[1].weight == 2.0, "the backend's stats reach a weapon already carried")
	ServedStats._by_id = {}
	game.free()


## Degrees between where the player's gun points and `way`.
func gun_off(player: Player, way: Vector3) -> float:
	return rad_to_deg(player.model.facing().angle_to(way))


func test_turning() -> void:
	var game := await new_game()
	var player: Player = game.player
	game._clear_zombies()
	player.touch_mode = true
	player.move_stick = Vector2.UP
	await frames(60)
	check(gun_off(player, Vector3.FORWARD) < 3.0, "the body faces the way it walks")
	# Turn right round, as a thumb flicked across the stick does.
	player.move_stick = Vector2.DOWN
	var biggest := 0.0
	var before := player.model.facing()
	var took := 0
	for i in 60:
		await physics_frame
		biggest = maxf(biggest, rad_to_deg(before.angle_to(player.model.facing())))
		before = player.model.facing()
		if took == 0 and gun_off(player, Vector3.BACK) < 10.0:
			took = i
	check(biggest < 30.0, "turning round takes many small turns (%.0f degrees at most)" % biggest)
	check(took >= 9 and took <= 30, "and about a third of a second (%.2f s)" % (took / 60.0))
	player.move_stick = Vector2.ZERO
	await frames(30)

	# Standing still, the feet step round under the body.
	var joints: PlayerJoints = player.model._joints
	var steps := joints.steps
	await frames(30)
	check(joints.steps == steps, "standing still, the feet stay planted")
	player.aim_at(player.global_position + Vector3.FORWARD)
	await frames(60)
	check(joints.steps >= steps + 2, "turning on the spot takes steps (%d)" % (joints.steps - steps))
	check(gun_off(player, Vector3.FORWARD) < 3.0, "and ends facing the aim")

	# Shots go where the player aims at once, and the gun gets there right after.
	var zombie_at := player.global_position + Vector3(4, 0, 0)
	game.horde.spawn(zombie_at, RandomNumberGenerator.new())
	var zombie: Zombie = get_nodes_in_group("zombies")[-1]
	zombie.set_physics_process(false)
	zombie.max_health = 1.0e6
	zombie.health = 1.0e6
	for running: bool in [false, true]:
		player.fire_held = false
		player.move_stick = Vector2.LEFT if running else Vector2.ZERO
		player.sprint_held = running
		await frames(40)
		var from := player.global_position
		zombie.global_position = from + Vector3(4, 0, 0)
		var health := zombie.health
		player.ammo = 12
		player.aim_at(from + Vector3.RIGHT)
		player.fire_held = true
		await frames(2)
		check(zombie.health < health, "the first shot hits before the body has turned%s" % (", running the other way" if running else ""))
		await frames(9)
		check(gun_off(player, Vector3.RIGHT) < 15.0, "and the gun points there soon after (%.0f degrees off)" % gun_off(player, Vector3.RIGHT))
	game.free()


## Spawns a zombie at a spot and kills it with a shot from the player's gun.
func shoot_dead(game: Node3D, at: Vector3, power: float) -> Ragdoll:
	game.horde.spawn(at, RandomNumberGenerator.new())
	var zombie: Zombie = get_nodes_in_group("zombies")[-1]
	await frames(2)
	zombie.health = 1.0
	game.player.gun.power = power
	game.player.aim_at(at)
	game.player.shoot()
	return get_nodes_in_group("ragdolls")[-1]


func bodies_in(node: Node) -> int:
	return node.find_children("*", "PhysicsBody3D", true, false).size() + node.find_children("*", "Joint3D", true, false).size()


## How far `bone` is bent forward from its parent, in degrees. Knees go below 0.
func bend_of(ragdoll: Ragdoll, bone: String) -> float:
	var skeleton := ragdoll._skeleton
	var down := skeleton.get_bone_pose_rotation(skeleton.find_bone(bone)) * Vector3.DOWN
	return rad_to_deg(atan2(-down.z, -down.y))


func test_ragdolls() -> void:
	var game := await new_game()
	AdminMenu.invincible = true
	for zombie: Zombie in get_nodes_of_type(game):
		zombie.free()
	seed(5)
	var thrown := {}
	for power: float in [3.0, 7.0]:
		var from := Vector3(0, 0, -4)
		var ragdoll := await shoot_dead(game, from, power)
		check(ragdoll.falling and bodies_in(ragdoll) > 10, "a killed zombie becomes a physics body")
		check(get_nodes_of_type(game).all(func(z: Zombie) -> bool: return z.is_queued_for_deletion()), "and is no longer a zombie")
		var waited := 0
		while ragdoll.falling and waited < 300:
			await frames(1)
			waited += 1
		await frames(2)
		print("     thrown with power %d, it lay still after %.1f s" % [power, waited / 60.0])
		check(not ragdoll.falling and bodies_in(ragdoll) == 0, "once still, nothing of it is physical")
		var lies := ragdoll.lies_at()
		check(lies.y > 0.0 and lies.y < 0.45, "it lies on the ground (%.2f m up)" % lies.y)
		thrown[power] = from.z - lies.z
		ragdoll.free()
	check(thrown[7.0] > thrown[3.0] + 1.0, "more power throws it further (%.1f m, %.1f m)" % [thrown[3.0], thrown[7.0]])

	# Hard against the front wall of the house, which is at z = -8.
	var town: Town = game.town
	var wall := Vector3(-6, 0, -7.3)
	game.player.global_position = wall + Vector3(0, 0, 4)
	var stopped := await shoot_dead(game, wall, 10.0)
	await frames(120)
	check(town.building_at(stopped.lies_at()) < 0, "walls stop a body (%s, thrown from %s)" % [stopped.lies_at(), wall])

	stopped._age = Ragdoll.LIFETIME
	stopped._settle()
	await frames(int(Ragdoll.SINK_TIME * 60.0) + 10)
	check(not is_instance_valid(stopped), "in time it sinks away")
	AdminMenu.invincible = false
	game.free()


func test_ragdoll_limits() -> void:
	var game := await new_game()
	for zombie: Zombie in get_nodes_of_type(game):
		zombie.free()
	seed(9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var most_falling := 0
	var measured := 0
	var knees_wrong := 0
	var elbows_wrong := 0
	for i in Ragdoll.MAX_BODIES + 5:
		game.horde.spawn(Vector3(-20 + i % 5 * 3, 0, 20 + i / 5 * 3), rng)
		var zombie: Zombie = get_nodes_in_group("zombies")[-1]
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * 1.3)
		zombie.take_damage(1000.0, way * (2.0 + i % 4 * 3.0), zombie.global_position + Vector3.UP * 1.4)
		for step in 8:
			await process_frame
			var falling := get_nodes_in_group("ragdolls").filter(func(r: Ragdoll) -> bool: return r.falling)
			most_falling = maxi(most_falling, falling.size())
			for ragdoll: Ragdoll in falling:
				for side: String in ["R", "L"]:
					var knee := bend_of(ragdoll, "shin_" + side)
					var elbow := bend_of(ragdoll, "forearm_" + side)
					measured += 1
					# A crawler's knees fold further.
					var folded: float = ragdoll._model.joints.get("shin_R", Ragdoll.PARTS.shin_R[4])[0]
					knees_wrong += int(knee > 30.0 or knee < folded - 30.0)
					elbows_wrong += int(elbow < -30.0 or elbow > 165.0)
	# One or two more when all of them are still on their feet, as those are never stopped.
	check(most_falling >= Ragdoll.MAX_FALLING and most_falling <= Ragdoll.MAX_FALLING + 2, "only so many fall at once (%d)" % most_falling)
	check(get_nodes_in_group("ragdolls").size() <= Ragdoll.MAX_BODIES, "and only so many lie about (%d)" % get_nodes_in_group("ragdolls").size())
	# A hard hit can push a joint past its limit for a frame before it springs back.
	check(knees_wrong < measured * 0.01, "knees do not bend the wrong way (%d of %d)" % [knees_wrong, measured])
	check(elbows_wrong < measured * 0.01, "nor do elbows (%d of %d)" % [elbows_wrong, measured])
	game.free()


func test_ragdolls_on_stairs() -> void:
	var game := await new_game(7, await fixture_world())
	for zombie: Zombie in get_nodes_of_type(game):
		zombie.free()
	seed(3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var world: WorldMap = game.world
	var deaths := 0
	var odd: Array[String] = []
	var houses := 0
	for id in world.buildings.size():
		var plan := world.plan_of(id) if houses < 4 else null
		if plan == null or plan.stairs.is_empty():
			continue
		houses += 1
		var flight := plan.flight_from(0)
		var foot := HousePlan.stairs_end(flight, false, 0.0)
		var middle: Vector2 = foot + flight.run / 2.0
		var top := HousePlan.stairs_end(flight, true)
		await game.town.build_around(middle)
		for zombie: Zombie in get_nodes_of_type(game):
			zombie.free()
		for spot: Vector2 in [middle, top, middle, top, middle, top]:
			var height := HousePlan.FLOOR_HEIGHT * (0.5 if spot == middle else 1.0)
			game.horde.spawn(Vector3(spot.x, height, spot.y), rng)
			var zombie: Zombie = get_nodes_in_group("zombies")[-1]
			var before := Time.get_ticks_usec()
			zombie.take_damage(1000.0, Vector3(2, 0, 1).rotated(Vector3.UP, deaths * 1.3), zombie.global_position + Vector3.UP * 1.4)
			deaths += 1
			var took := (Time.get_ticks_usec() - before) / 1000.0
			check(absf(game.blood._floor_at(Vector3(spot.x, height + 1.4, spot.y)) - height) < 0.05, "its blood falls to the floor it was on")
			var ragdoll: Ragdoll = get_nodes_in_group("ragdolls")[-1]
			while ragdoll.falling:
				await frames(1)
			var lies := ragdoll.lies_at()
			var skeleton := ragdoll._skeleton
			var lowest := INF
			for bone: String in ["head", "chest", "hips", "shin_R", "shin_L"]:
				var at := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
				var under := plan.height_at(at)
				if spot == middle and plan.stairs.all(func(f: Dictionary) -> bool: return HousePlan.climb(f, Vector2(at.x, at.z)) < 0.0):
					# Hanging over the side of the stairs, it is above the floor they start from.
					under = 0.0
				lowest = minf(lowest, at.y - under)
			if absf(lies.y - plan.height_at(lies)) >= 0.7 or lowest <= -0.35:
				odd.append("%s: hips %.2f m up, %.2f above that, lowest %.2f, %.1f ms" % ["stairs" if spot == middle else "upstairs", lies.y, lies.y - plan.height_at(lies), lowest, took])
			ragdoll.free()
	# A few hang over the edge of the stairs, and which ones differs between machines.
	check(odd.size() <= 3, "killed on the stairs or upstairs, bodies lie on what is under them (all but %d of %d) %s" % [odd.size(), deaths, odd])
	check(houses == 4, "tried in %d houses" % houses)
	game.free()


## Dead zombies lie about where there is room, and sit with their backs to a wall.
func test_corpse_places() -> void:
	var game := await new_game(7, await fixture_world())
	var town: Town = game.town
	var world := town.world
	var clips := {}
	var bad: Array[String] = []
	var sitting := 0
	for x in range(-3, 4):
		for y in range(-3, 4):
			for place in CorpsePlaces.in_chunk(town, Vector2i(x, y)):
				clips[place.clip] = clips.get(place.clip, 0) + 1
				var home := world.building_at(place.at)
				var ahead := Vector2(-sin(place.turn), -cos(place.turn))
				if home < 0 and not world.is_open(place.at, CorpsePlaces.SITTING_ROOM):
					bad.append("%s stands in something at %s" % [place.clip, place.at])
				if place.clip in Corpse.LYING:
					if home >= 0 and town.near_wall(home, place.at, 1.0, place.level):
						bad.append("%s lies in a wall at %s" % [place.clip, place.at])
					continue
				sitting += 1
				# The wall's face must be right behind it, and nothing over its legs.
				var behind: Vector2 = place.at - ahead * (Corpse.WALL_GAP + MapChunk.WALL_THICKNESS / 2.0)
				var nearest := INF
				for id in world.buildings_near(Rect2(behind, Vector2.ZERO).grow(1.0)):
					for wall in world.walls_on(id, place.level):
						nearest = minf(nearest, behind.distance_to(Geometry2D.get_closest_point_to_segment(behind, wall.a, wall.b)))
				if nearest > 0.02:
					bad.append("%s has no wall behind it at %s" % [place.clip, place.at])
				if world.building_at(place.at + ahead * 0.7) != home:
					bad.append("%s has its legs through a wall at %s" % [place.clip, place.at])
	check(clips.size() == 5 and sitting > 5, "corpses turn up in every pose (%s)" % clips)
	check(bad.is_empty(), "each with room for itself, the sitting ones against a wall %s" % [bad])
	var spots := func() -> Array: return CorpsePlaces.in_chunk(town, Vector2i.ZERO).map(func(place: Dictionary) -> Vector2: return place.at)
	var first: Array = spots.call()
	check(first == spots.call(), "a chunk entered again has the same ones")
	world.run_seed += 1
	check(first != spots.call(), "and another seed has others")
	world.run_seed -= 1
	var corpses := get_nodes_in_group("corpses")
	var rising := corpses.filter(func(c: Corpse) -> bool: return c.rises)
	check(not rising.is_empty() and rising.size() < corpses.size(), "some of them can get up (%d of %d)" % [rising.size(), corpses.size()])
	var chunk := WorldMap.chunk_of(Vector2(corpses[0].position.x, corpses[0].position.z))
	game.horde.empty(chunk)
	check(corpses[0].is_queued_for_deletion(), "a chunk left behind loses its corpses")
	game.free()


func lay_corpse(game: Node3D, at: Vector3, clip: String, rises: bool) -> Corpse:
	var corpse := Corpse.new()
	corpse.clip = clip
	corpse.outfit = 588 + 3 * ZombieModel.OUTFITS + 4 * ZombieModel.UNDAMAGED_LOOKS
	corpse.place = [at, clip]
	corpse.position = at
	corpse.survivors = game.horde.survivors
	corpse.rises = rises
	corpse.woke.connect(game.horde.raise)
	game.add_child(corpse)
	return corpse


func test_corpses_rise() -> void:
	var game := await new_game()
	var player: Player = game.player
	AdminMenu.invincible = true
	game._clear_zombies()
	await frames(2)
	var living := func() -> Array: return get_nodes_in_group("zombies")
	for clip: String in Corpse.LYING + Corpse.SITTING:
		player.global_position = Vector3(0, 0, 12)
		var dead := lay_corpse(game, Vector3(2, 0, 0), clip, false)
		var corpse := lay_corpse(game, Vector3.ZERO, clip, true)
		var pose := bone_at(corpse.get_node("Visual"), "head")
		var hair: Mesh = corpse.get_node("Visual/Model/Skeleton3D/Hair/Style").mesh
		var tint: Material = corpse.get_node("Visual/Model/Skeleton3D/Hair/Style").material_override
		var clothes: Material = corpse.get_node("Visual/Model/Skeleton3D/Body").material_override
		check(pose.y < 1.1, "%s: it is down, its head %.2f m up" % [clip, pose.y])
		player.shoot()
		await frames(60)
		check(living.call().is_empty() and is_instance_valid(corpse), "from afar, and after a shot, it stays down and does not count as a zombie")
		player.global_position = Vector3(0, 0, 2.5)
		await frames(12)
		var zombies: Array = living.call()
		check(zombies.size() == 1 and not is_instance_valid(corpse), "it stirs when the player comes near")
		if zombies.size() != 1:
			continue
		var zombie: Zombie = zombies[0]
		check(zombie.model.get_node("Model/Skeleton3D/Hair/Style").material_override == tint, "its hair colour stays the same")
		check(zombie.model.get_node("Model/Skeleton3D/Hair/Style").mesh == hair, "it keeps its hairstyle when it rises")
		check(zombie.model.get_node("Model/Skeleton3D/Body").material_override == clothes, "it keeps its clothes when it rises")
		check(zombie.state == Zombie.State.RISING and not zombie.met, "but the minimap waits until it is up")
		zombie.stagger(0.5, Vector3.BACK)
		check(not zombie.is_staggered(), "a blow does not make it reel yet")
		await frames(int(zombie._rise_left * 60.0) + 2)
		check(zombie.state == Zombie.State.CHASING and zombie.met, "then it comes for the player")
		check(is_instance_valid(dead), "and one that is truly dead stays down")
		zombie.free()
		dead.free()

	# Killed halfway up.
	player.global_position = Vector3(0, 0, 2.5)
	lay_corpse(game, Vector3.ZERO, "rise_back", true)
	await frames(40)
	var rising: Zombie = living.call()[0]
	rising.take_damage(999.0, Vector3.FORWARD * 3.0)
	await frames(260)
	var ragdoll: Ragdoll = get_nodes_in_group("ragdolls")[-1]
	check(living.call().is_empty() and ragdoll.lies_at().y < 0.45, "one killed while getting up falls back (%.2f m up)" % ragdoll.lies_at().y)

	# Behind the front wall of the house, which is at z = -8.
	player.global_position = Vector3(-6, 0, -6.8)
	var behind := lay_corpse(game, Vector3(-6, 0, -9.5), "rise_side", true)
	behind.wake_range = Corpse.WAKE_RANGE.y
	await frames(60)
	check(is_instance_valid(behind), "one behind a wall does not notice the player")
	AdminMenu.invincible = false
	game.free()


## The minimap keeps quiet about zombies the player has not met.
func test_minimap_met() -> void:
	var original := root.size
	root.size = Vector2i(844, 390)
	var game := await new_game()
	var zombie := keep_one_zombie(game)
	var player: Player = game.player
	player.global_position = Vector3.ZERO
	zombie.global_position = Vector3(0, 0, -28) # north, off screen
	zombie.met = false
	await frames(30)
	check(not zombie.met, "a zombie off screen has not been met")
	zombie.hear(Vector3(0, 0, -28), 5.0)
	check(not zombie.met, "nor has one that only heard a shot")
	zombie.state = Zombie.State.IDLE
	zombie.global_position = Vector3(-6, 0, -9.5) # in the dark house
	await frames(30)
	check(not zombie.visible and not zombie.met, "nor one waiting in a dark house")
	zombie.global_position = Vector3(9, 0, 0)
	zombie.rotation.y = -PI / 2.0 # away from the player
	zombie._idle_turn = 0.0
	await frames(60)
	check(zombie.state == Zombie.State.IDLE and zombie.met, "one on screen has")
	zombie.global_position = Vector3(0, 0, -28)
	await frames(30)
	check(zombie.met, "and stays met when it is out of sight again")
	root.size = original
	game.free()


func test_minimap_doors() -> void:
	# The offline house has two doors outside and four between rooms.
	var game := await new_game()
	var marks := 0
	for chunk: MapChunk in game.town.chunks.values():
		marks += _door_marks(chunk).size()
	check(marks == 2, "the minimap marks outside doors, not those between rooms (%d)" % marks)
	game.free()

	game = await new_game(7, await fixture_world())
	var world: WorldMap = game.town.world
	var doors := 0
	var missed := 0
	for chunk: MapChunk in game.town.chunks.values():
		var at := _door_marks(chunk)
		for id in world.buildings_in(chunk.chunk):
			if world.owners[id] != chunk.chunk or not chunk.minimap_mesh:
				continue
			for wall in world.walls_of(id):
				if wall.door:
					doors += 1
					# A closed garage door is no way in.
					if at.any(func(mark: Vector2) -> bool: return mark.distance_to(wall.door_at) < 0.1) == wall.get("closed", false):
						missed += 1
	check(doors > 10 and missed == 0, "every door on a real street is marked where it is (%d doors, %d missed)" % [doors, missed])
	game.free()


## Opening the full map in every way there is, and moving about on it.
func test_full_map() -> void:
	FirstPerson.wanted = true
	var game := await new_game(7, await fixture_world())
	var map: FullMap = game.full_map
	var player: Player = game.player
	keep_one_zombie(game).set_physics_process(false)
	var here := Vector2(player.global_position.x, player.global_position.z)
	var press := func(key: Key) -> void:
		press_key(key, true)
		press_key(key, false)
		await frames(2)
	await press.call(KEY_M)
	check(map.is_open() and paused and not game.settings.open_button.visible, "M opens the full map, and the game waits")
	check(map.middle.distance_to(here) < 0.1, "with the player in the middle")
	await press.call(KEY_M)
	check(not map.is_open() and not paused and game.settings.open_button.visible, "M closes it")
	await press.call(KEY_M)
	await press.call(KEY_ESCAPE)
	check(not map.is_open() and not game.settings.is_open(), "Escape closes it, and opens no menu")

	var minimap: Control = game.hud.get_node("Minimap")
	var spot := minimap.get_global_rect().get_center()
	await tap_at(spot)
	check(map.is_open(), "a tap on the minimap opens it")
	await tap_at(map._close_button.get_global_rect().get_center())
	check(not map.is_open(), "and one on Close closes it")
	touch(0, Vector2(100, 400), true)
	await process_frame
	await tap_at(spot, 1)
	check(map.is_open(), "a tap opens it with a thumb on the stick too")
	touch(0, Vector2(100, 400), false)
	await process_frame

	var from := map.middle
	touch(0, Vector2(500, 300), true)
	drag(0, Vector2(400, 260))
	await process_frame
	var moved := map.middle - from
	check(moved.distance_to(Vector2(100, 40) / FullMap.PIXEL * map.meters) < 0.5, "a finger drags the map along (%s)" % moved)
	touch(1, Vector2(600, 260), true)
	await process_frame
	var under := map.middle + (Vector2(400, 260) - map.size / 2.0) / FullMap.PIXEL * map.meters
	var meters := map.meters
	drag(1, Vector2(700, 260))
	await process_frame
	check(is_equal_approx(map.meters, meters * 200.0 / 300.0), "two fingers zoom")
	check(map.on_screen(under).distance_to(Vector2(400, 260)) < 1.0, "and what is under them stays there")
	touch(0, Vector2.ZERO, false)
	touch(1, Vector2.ZERO, false)
	await wait_until(func() -> bool: return not map._drawing and map._sheets.values().all(func(sheet: Variant) -> bool: return sheet.cells.is_empty()))
	var sheet: Variant = map._sheets.values()[0]
	check(not sheet.layers[1].is_empty() and not sheet.layers[2].is_empty(), "it shows streets and buildings")
	map.middle = here + Vector2(5000, 0)
	await process_frame
	await process_frame
	check(map._find_button.visible, "far from the player there is a button to come back")
	await tap(map._find_button)
	check(map.middle.distance_to(here) < 1.0, "which does")
	map.close()

	# With the mouse. The game has to have let go of it, as it does for a menu.
	TouchControls.last_touch_msec = -1000
	game.settings.open_menu()
	await frames(2)
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = root.get_final_transform() * spot
		click.pressed = down
		Input.parse_input_event(click)
		await process_frame
	check(map.is_open() and not game.settings.is_open(), "a click on the minimap opens it from the menu")
	game.hud.inventory.open()
	check(not game.hud.inventory.is_open(), "the inventory stays closed behind it")
	player.was_hit.emit(Vector3.ZERO)
	check(not map.is_open(), "being hit closes it, for games that go on around it")
	game.interactions.open(CarKey.new(), null, false)
	map.open()
	check(not map.is_open(), "it does not open over an interaction")
	game.free()
	paused = false
	FirstPerson.wanted = false


## The full map downloads what the game has not read, and leaves the game's own world alone.
func test_full_map_far_away() -> void:
	var game := await new_game()
	var map: FullMap = game.full_map
	var world := WorldMap.new(40.7945, -80.1365)
	game.town.world = world
	var loader := OutlinesAtOnce.new()
	map.add_child(loader)
	map._loader = loader
	map._prepared = true
	loader.lost = true
	map.open()
	map.middle = Vector2.ZERO
	await frames(5)
	check(map._words.text.begins_with("Couldn't"), "it says when a part does not come")
	loader.lost = false
	map._failed.clear()
	var at := Vector2i(4544, 6155)
	var done := func() -> bool: return map._sheets.has(at) and map._sheets[at].cells.is_empty() and not map._drawing
	await wait_until(done)
	check(done.call() and world.buildings.is_empty(), "a tile the game has not read is drawn from a world of its own")
	check(map._sheets[at].source == null, "which is let go of afterwards")
	var full := await fixture_world()
	var light := WorldMap.new(40.7945, -80.1365)
	light.only_outlines = true
	await light.add_tile(at, await VectorTile.decode(FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf"), PackedStringArray(WorldMap.LAYERS)))
	check(light.bounds == full.bounds and not light._chunk_roads.is_empty(), "with the same buildings")
	game.free()
	paused = false


class OutlinesAtOnce extends MapLoader:
	var lost := false

	func outlines(_at: Vector2i) -> Dictionary:
		await get_tree().process_frame
		return { "ok": not lost, "bytes": PackedByteArray() if lost else FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf") }


## The middle of each door drawn on a chunk's part of the minimap.
func _door_marks(chunk: MapChunk) -> Array[Vector2]:
	var marks: Array[Vector2] = []
	if chunk.minimap_doors:
		var points: PackedVector2Array = chunk.minimap_doors.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		# Two triangles each.
		for i in range(0, points.size(), 6):
			var box := Rect2(points[i], Vector2.ZERO)
			for k in range(1, 6):
				box = box.expand(points[i + k])
			marks.append(box.get_center())
	return marks


## What is packed for sending comes out the same, and nonsense does no harm.
func test_wire() -> void:
	print("What phones and server send")
	var pose := Wire.Pose.new()
	pose.at = Vector3(-123.25, 3.5, 4000.75)
	pose.turn = -3.0
	pose.flags = Wire.Pose.AIMING | Wire.Pose.DEAD
	pose.swing = 1.5
	pose.reload = 0.25
	pose.supply = 0.64
	pose.lift = 0.5
	pose.lowered = 0.75
	var out := StreamPeerBuffer.new()
	Wire.put_pose(out, pose)
	check(out.data_array.size() == Wire.POSE_BYTES, "a pose takes %d bytes" % Wire.POSE_BYTES)
	out.seek(0)
	var same := Wire.get_pose(out)
	check(same.at == pose.at and absf(same.turn - pose.turn) < 0.001 and same.flags == pose.flags and absf(same.swing - 1.5) < 0.01 and absf(same.reload - 0.25) < 0.01 and absf(same.supply - 0.64) < 0.01 and absf(same.lift - 0.5) < 0.01 and absf(same.lowered - 0.75) < 0.01, "and comes out the same")
	check(Wire.read_json("x{nonsense".to_utf8_buffer()).is_empty() and Wire.read_json(PackedByteArray()).is_empty(), "nonsense is read as nothing")
	var look := OtherPlayer.clean_look({ "body": "dragon", "hand": 7, "weapon": "cannon", "outfit": { "shirt": { "look": "tshirt", "tint": "ff0000" }, "wings": {}, "vest": 3 } })
	check(look.body == "man" and look.hand == "empty" and look.weapon == "" and look.outfit.keys() == ["shirt"], "and so is a look that nobody can have")


## Two phones meet on a server in this same process, over a real connection.
func test_game_server() -> void:
	print("Playing together")
	var server := await _new_server()
	var game := await _new_online_game(server)
	var player: Player = game.player
	var link: GameLink = game.link
	# The second phone is only its connection.
	var friend := WebSocketPeer.new()
	friend.connect_to_url("ws://127.0.0.1:%d" % server.port)
	check(await wait_until(func() -> bool: friend.poll(); return friend.get_ready_state() == WebSocketPeer.STATE_OPEN), "both get in")
	friend.send(Wire.json(Wire.FromPhone.HELLO, { "build": Wire.build(), "key": "a friend's own key", "look": { "body": "woman", "hand": "melee", "outfit": { "shirt": { "look": "tshirt", "tint": "ff0000" } } } }))
	friend.send(Wire.json(Wire.FromPhone.START, { "condition": player.vitals(), "carries": player.belongings.save(), "hand": 0 }))
	var spot := player.global_position + Vector3(1.0, 0.0, 0.0)
	var say := func(at: Vector3, flags := 0, knows := 0) -> void:
		var pose := Wire.Pose.new()
		pose.at = at
		pose.flags = flags
		friend.send(Wire.moved(knows, Time.get_ticks_msec(), Time.get_ticks_msec(), pose))
	say.call(spot)
	check(await wait_until(func() -> bool: friend.poll(); return link.others.size() == 1 and link.others.values()[0].global_position.distance_to(spot) < 0.1), "the player sees the other one, where they are")
	var other: OtherPlayer = link.others.values()[0]
	check(other.model.shown_body == "woman" and other.model._mesh("Hammer").visible and other.model._mesh("Tshirt").get_active_material(0).albedo_color == Color.RED, "and as they look")
	check(player.model._mesh("Tshirt").get_active_material(0).albedo_color != Color.RED, "without changing clothes themselves")

	# Both walk. The server has the streets around both.
	check(await wait_until(func() -> bool: say.call(spot); friend.poll(); return server.town.is_built(spot)), "the server builds the streets around them")
	var from := player.global_position
	Input.action_press("move_up")
	for i in 30:
		spot += Vector3(0, 0, -0.05)
		say.call(spot)
		friend.poll()
		await physics_frame
	Input.action_release("move_up")
	await frames(20)
	check(player.global_position.distance_to(from) > 1.5 and link._put_back == 0, "the player walks without being held up")
	var mine: Array = server.guests.filter(func(guest: GameServer.Guest) -> bool: return guest.key == GameLink._key)
	check(mine[0].pose.at.distance_to(player.global_position) < 0.2, "and the server knows where to")
	check(await wait_until(func() -> bool: return other.global_position.distance_to(spot) < 0.1), "the other one is seen walking")

	# Nobody gets anywhere by just saying so.
	var theirs: GameServer.Guest = server.guests.filter(func(guest: GameServer.Guest) -> bool: return guest != mine[0])[0]
	var stood := theirs.pose.at
	say.call(stood + Vector3(500, 0, 0))
	check(await wait_until(func() -> bool: friend.poll(); return theirs.put_back == 1) and theirs.pose.at == stood, "a leap across the map is refused")
	say.call(stood + Vector3(0.1, 0, 0))
	await frames(5)
	friend.poll()
	check(theirs.pose.at == stood and theirs.put_back == 1, "what they sent before knowing that is ignored")
	server._put_back(mine[0])
	player.global_position += Vector3(0.5, 0, 0)
	check(await wait_until(func() -> bool: return link._put_back == 1) and player.global_position.distance_to(mine[0].pose.at) < 0.6, "the player goes back where the server says")
	var wall := _wall_beside(server.town)
	theirs.pose.at = wall[0]
	theirs.allowance = 50.0
	check(not server._can_walk(theirs, wall[1]), "nobody walks through a wall")
	check(server._can_walk(theirs, wall[0] + (wall[0] - wall[1]).normalized() * 0.2), "but away from it is fine")
	theirs.pose.at = stood
	theirs.body.global_position = stood

	# The admin menu's time is everyone's.
	check(absf(game.clock.hour() - server.clock.hour()) < 0.05, "both have the server's time")
	game.admin.hour_buttons.Midnight.pressed.emit()
	check(await wait_until(func() -> bool: friend.poll(); return server.clock.hour() < 0.1), "who changes the time changes it for the game")
	friend.send(Wire.json(Wire.FromPhone.TIME, { "hour": 15.0 }))
	check(await wait_until(func() -> bool: friend.poll(); return absf(game.clock.hour() - 15.0) < 0.1), "and for everyone in it")
	friend.send(Wire.json(Wire.FromPhone.TIME, { "hour": "late" }))
	friend.send(Wire.json(Wire.FromPhone.TIME, { "hour": 99 }))
	for i in 20:
		friend.poll()
		await physics_frame
	check(absf(server.clock.hour() - 15.0) < 0.1, "nonsense changes nothing")

	# Leaving, and coming back with the same key.
	say.call(stood, Wire.Pose.DEAD, 1)
	check(await wait_until(func() -> bool: friend.poll(); return other._dead), "someone who dies falls")
	friend.close()
	check(await wait_until(func() -> bool: friend.poll(); return link.others.is_empty()), "and is forgotten when they leave")
	link._socket.close()
	check(await wait_until(func() -> bool: return not link.is_open()), "a connection drops")
	check(await wait_until(func() -> bool: return link.is_open() and server.guests.size() == 1, 400), "and comes back by itself")

	# Another build has other walls.
	var old := WebSocketPeer.new()
	old.connect_to_url("ws://127.0.0.1:%d" % server.port)
	await wait_until(func() -> bool: old.poll(); return old.get_ready_state() == WebSocketPeer.STATE_OPEN)
	old.send(Wire.json(Wire.FromPhone.HELLO, { "build": "another", "key": "0123456789abcdef" }))
	check(await wait_until(func() -> bool: old.poll(); return old.get_ready_state() == WebSocketPeer.STATE_CLOSED), "a phone with another build is turned away")
	check(old.get_close_code() == Wire.CLOSE_OTHER_BUILD and old.get_close_reason() == "others", "and told why")
	check(not server.is_abandoned(), "the server runs on for those in it")
	game.free()
	server.get_parent().free()


## A game server on the test map, without zombies.
func _new_server() -> GameServer:
	var server_world := SubViewport.new() # with a physics world of its own
	server_world.own_world_3d = true
	server_world.process_mode = Node.PROCESS_MODE_ALWAYS # a menu on the phone does not stop it
	root.add_child(server_world)
	var server := GameServer.new()
	server_world.add_child(server)
	check(server.listen(), "the game server takes connections")
	server.combat.horde.spawned.connect(func(zombie: Zombie) -> void:
		if not zombie.has_meta("wanted"):
			zombie.free.call_deferred())
	var world := await fixture_world()
	world.begin_run(7) # as load_game() does
	server.use_world(world, 7)
	return server


## Stands between a phone and the server, and can hold up what they say, as a bad
## connection does.
class BadConnection extends Node:
	var stalls := false
	var port := 0
	var _listener := TCPServer.new()
	var _pairs := []
	var _to := 0

	func _init(to: int) -> void:
		_to = to
		process_mode = Node.PROCESS_MODE_ALWAYS
		_listener.listen(0, "127.0.0.1")
		port = _listener.get_local_port()

	func _physics_process(_delta: float) -> void:
		while _listener.is_connection_available():
			var there := StreamPeerTCP.new()
			there.connect_to_host("127.0.0.1", _to)
			_pairs.append([_listener.take_connection(), there])
		for pair: Array in _pairs:
			for end: StreamPeerTCP in pair:
				end.poll()
			if stalls or pair[1].get_status() == StreamPeerTCP.STATUS_CONNECTING:
				continue
			for i in 2:
				if pair[i].get_status() == StreamPeerTCP.STATUS_CONNECTED:
					if pair[i].get_available_bytes() > 0:
						pair[1 - i].put_data(pair[i].get_data(pair[i].get_available_bytes())[1])
				else:
					pair[1 - i].disconnect_from_host()


## A phone that plays there.
func _new_online_game(server: GameServer, port := server.port) -> Node3D:
	var game := await new_game(7, await fixture_world())
	for zombie in game.horde.zombies():
		zombie.free()
	GameLink._key = ""
	game.link = GameLink.new()
	game.link.time_told.connect(game.daylight.set_hour) # as main.gd does
	game.add_child(game.link)
	game.link.open_at("ws://127.0.0.1:%d" % port, game.player)
	check(await game.link.join(5.0), "the phone gets in")
	game.play_online()
	return game


## Only one of these keeps standing on the server.
func _serve_zombie(server: GameServer, at: Vector3, kind := Zombie.Kind.MALE) -> Zombie:
	var zombie: Zombie = Horde.ZOMBIE.instantiate()
	zombie.set_meta("wanted", true)
	zombie.outfit = 417 + 4 * ZombieModel.OUTFITS + 5 * ZombieModel.UNDAMAGED_LOOKS
	zombie.kind = kind
	server.combat.horde.add(zombie, at)
	return zombie


func test_served_zombies() -> void:
	print("Zombies from the game server")
	var server := await _new_server()
	var game := await _new_online_game(server)
	var player: Player = game.player
	var link: GameLink = game.link
	check(await wait_until(func() -> bool: return server.guests.size() == 1 and server.guests[0].body != null and server.town.is_built(player.global_position), 1500), "the server knows where the player is")
	var seen := func() -> Zombie:
		var all: Array = game.horde.zombies()
		return all[0] if all.size() == 1 else null

	# Showing them.
	# Some way ahead, with nothing between them.
	var ahead := Vector3(0, 0, -7)
	for i in 16:
		var way := Vector3(0, 0, -7).rotated(Vector3.UP, TAU * i / 16)
		var ray := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP, player.global_position + Vector3.UP + way * 1.3, Player.WALL_MASK)
		if player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			ahead = way
			break
	var zombie := _serve_zombie(server, player.global_position + ahead)
	zombie.type.notice_range = 0.0
	check(await wait_until(func() -> bool: return seen.call() != null), "a zombie on the server comes to the phone")
	var shown: Zombie = seen.call()
	check(shown.outfit == zombie.outfit, "the phone sees the same outfit as the server")
	check(shown.remote != null and shown.kind == zombie.kind and shown.global_position.distance_to(zombie.global_position) < 0.3, "of the same kind and in the same place")

	# Hitting them.
	player.aim_at(shown.global_position)
	player.gun.damage = 1.0 # the phone does not get to say how much
	player.shoot()
	var full := zombie.max_health
	check(shown.health == shown.max_health, "the phone does not decide what a shot does")
	check(await wait_until(func() -> bool: return zombie.health < full), "but the server does")
	check(is_equal_approx(full - zombie.health, server.guests[0].me.belongings.slots[0].damage), "with its own idea of the gun")
	check(zombie.state == Zombie.State.CHASING and zombie.target == server.guests[0].body, "and then it is after that player")
	check(await wait_until(func() -> bool: return shown.state == Zombie.State.CHASING and shown.met and shown.alert_mark.visible), "which the phone shows")
	check(await wait_until(func() -> bool: return shown.act == Zombie.Act.WALK, 600), "it comes walking")
	var stood := player.global_position
	check(await wait_until(func() -> bool: return player.health < player.max_health, 2400), "and hurts the player")
	check(shown.global_position.distance_to(zombie.global_position) < 0.8, "from where it is seen")
	check(await wait_until(player.is_staggered, 10), "who is staggered")
	var most := 0.0
	for i in 60:
		await frames(1)
		most = maxf(most, player.model._joints.jolt.length())
	check(most > 0.3, "and whose body shows it")
	var friend := link._other(99)
	link._hear_of(Wire.FromServer.STAGGERED, { "id": 99, "seconds": 0.5, "push": [0.0, 0.0, 4.0] })
	check(friend.model._reel_time == 0.5 and not player.is_staggered(), "a friend who is hit is seen to reel")
	link._forget(99)

	# Hitting it in the head. The phone says so, if that can be.
	zombie.health = 1.0e6
	var gun: Gun = server.guests[0].me.belongings.slots[0]
	for claim: Array in [[zombie.model.head(), true, 1.5], [zombie.model.head(), false, 1.0], [zombie.global_position + Vector3.UP * 0.5, true, 1.0]]:
		await frames(60)
		var before := zombie.health
		player.fired.emit(player.gun, Vector3(shown.global_position.x, claim[0].y, shown.global_position.z), shown, claim[1])
		check(await wait_until(func() -> bool: return zombie.health < before) and is_equal_approx(before - zombie.health, gun.damage * claim[2]),
			"a shot %.1f m up that the phone %s a headshot does x%.1f" % [claim[0].y - zombie.global_position.y, "calls" if claim[1] else "does not call", claim[2]])

	# Someone in the way of the one it is after.
	var blocker := StandIn.new()
	server.add_child(blocker)
	server.combat.horde.survivors.append(blocker)
	var hits := [0]
	blocker.hurt.connect(func(_damage: float) -> void: hits[0] += 1)
	blocker.global_position = zombie.global_position + Vector3(0, 0, 1.0)
	server.guests[0].body.global_position = zombie.global_position + Vector3(0, 0, 4.0)
	player.global_position = server.guests[0].body.global_position
	check(await wait_until(func() -> bool: return hits[0] > 0, 900), "it hits whoever stands in its way")
	server.combat.horde.survivors.erase(blocker)
	blocker.free()

	# What cannot be.
	var guest: GameServer.Guest = server.guests[0]
	var id: int = shown.remote.id
	var there := zombie.global_position + Vector3.UP
	check(server.combat._hit(guest, { "zombie": float(id), "at": Wire.list(there) }, 5.0) == zombie, "a fair hit counts")
	check(server.combat._hit(guest, { "zombie": float(id), "at": Wire.list(there + Vector3(5, 0, 0)) }, 30.0) == null, "one where the zombie is not does not")
	check(server.combat._hit(guest, { "zombie": 9999.0, "at": Wire.list(there) }, 30.0) == null, "nor one on nobody")
	check(server.combat._hit(guest, { "zombie": "x", "at": [1.0] }, 30.0) == null, "nor nonsense")
	guest.attack_time = ServerCombat.SAVED_UP
	var allowed := 0
	for i in 100:
		if server.combat._may_attack(guest):
			allowed += 1
			guest.attack_time -= 0.5
	check(allowed <= 5, "nobody shoots a hundred times at once")
	guest.attack_time = 1.0

	# Dying.
	zombie.take_damage(1e6, Vector3(0, 0, -5), there)
	check(await wait_until(func() -> bool: return game.horde.zombies().is_empty()), "it dies on the phone too")
	check(game.get_children().any(func(node: Node) -> bool: return node is Ragdoll), "and leaves a body there")

	# Far away ones are not told of.
	var far := _serve_zombie(server, player.global_position + Vector3(ServerCombat.FORGET + 20.0, 0, 0))
	await frames(20)
	check(game.horde.zombies().is_empty(), "a zombie far away is not the phone's business")
	far.global_position = player.global_position + Vector3(20, 0, 0)
	check(await wait_until(func() -> bool: return seen.call() != null), "until it comes near")
	far.global_position = player.global_position + Vector3(ServerCombat.FORGET + 20.0, 0, 0)
	check(await wait_until(func() -> bool: return game.horde.zombies().is_empty()), "and not once it is gone again")

	# Bodies that get up.
	var at := player.global_position + Vector3(0, 0, 4)
	for horde: Horde in [server.combat.horde, game.horde]:
		var luck := RandomNumberGenerator.new()
		horde._lay_corpse({ "place": ["test"], "clip": Corpse.LYING[0], "at": Vector2(at.x, at.z), "level": 0, "turn": 0.0, "luck": luck })
	var ours: Array = game.horde.corpses().filter(func(corpse: Corpse) -> bool: return corpse.place == ["test"])
	check(not ours.is_empty() and ours.all(func(corpse: Corpse) -> bool: return not corpse.rises), "bodies on the phone do not get up by themselves")
	server.combat.horde.raise(server.combat.horde.corpses().filter(func(corpse: Corpse) -> bool: return corpse.place == ["test"])[0])
	check(await wait_until(func() -> bool: return not game.horde.corpses().any(func(corpse: Corpse) -> bool: return corpse.place == ["test"])), "one that gets up there no longer lies here")

	# Menus.
	game.settings.open()
	check(paused and await wait_until(func() -> bool: return server.combat.horde.place.process_mode == Node.PROCESS_MODE_DISABLED), "a menu stops the zombies for someone alone")
	game.settings.close()
	check(not paused and await wait_until(func() -> bool: return server.combat.horde.place.process_mode != Node.PROCESS_MODE_DISABLED), "and they go on after it")

	# No connection.
	link._socket.close()
	check(await wait_until(func() -> bool: return link.holding) and paused, "the game stands still without the server")
	link._address = "ws://127.0.0.1:1"
	link._gone_for = GameLink.PATIENCE
	check(await wait_until(func() -> bool: return game.link == null) and not paused, "until it gives up")
	check(not game.horde.only_bodies and not game.horde.zombies().is_empty() and game.horde.zombies().all(func(one: Zombie) -> bool: return one.remote == null), "and then the phone has zombies of its own")
	game.free()
	server.get_parent().free()


## The phone goes on by itself while the server cannot be heard, nothing unseen hurts the
## player, and afterwards both agree again.
func test_bad_connection() -> void:
	print("A bad connection")
	var server := await _new_server()
	var line := BadConnection.new(server.port)
	root.add_child(line)
	var game := await _new_online_game(server, line.port)
	var player: Player = game.player
	var link: GameLink = game.link
	check(await wait_until(func() -> bool: return server.guests.size() == 1 and server.guests[0].body != null and server.town.is_built(player.global_position), 1500), "the player is in")
	var guest: GameServer.Guest = server.guests[0]
	# From where it can walk straight to the player, with nothing in the way of a shot. The
	# server needs a moment to know the ways.
	var ways := [Vector3.INF]
	await wait_until(func() -> bool:
		for i in 48:
			var to := Vector3(0, 0, -9 + i / 16).rotated(Vector3.UP, TAU * i / 16)
			var chest := player.global_position + Vector3.UP * Player.MUZZLE_HEIGHT
			var path := server.town.find_path(player.global_position + to, player.global_position)
			if path.size() == 2 and player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + to * 1.2, Player.WALL_MASK)).is_empty():
				ways[0] = to
				return true
		return false)
	var way: Vector3 = ways[0]
	check(way.is_finite(), "there is an open way to them")
	var zombie := _serve_zombie(server, player.global_position + way)
	zombie.max_health = 1e6
	zombie.health = 1e6
	zombie.target = guest.body
	zombie.alert()
	var seen := func() -> Zombie: return link._zombies.values()[0] if link._zombies.size() == 1 else null
	check(await wait_until(func() -> bool: return seen.call() != null and seen.call().act == Zombie.Act.WALK, 600), "a zombie comes")
	var shown: Zombie = seen.call()
	check(not shown.remote.alone and not guest.body.spared, "with a good connection the server moves it")

	line.stalls = true
	guest.body.take_damage(50.0)
	check(await wait_until(func() -> bool: return shown.remote.alone), "when the server falls silent the phone moves it")
	var from := shown.global_position
	await frames(30)
	check(shown.global_position.distance_to(from) > 0.3 and shown.global_position.distance_to(player.global_position) < from.distance_to(player.global_position), "it comes on by itself")
	check(await wait_until(func() -> bool: return guest.body.spared, 1500), "the server notices that the phone hears nothing")
	guest.body.take_damage(50.0)
	check(guest.me.condition.body.total() == guest.me.condition.body.most_in_all(), "and then nothing hurts the player, nor did what the phone has not heard of")
	var ammo := player.ammo
	var before := zombie.health
	player.fired.emit(player.gun, shown.global_position + Vector3.UP * 1.2, shown, false)
	line.stalls = false
	check(await wait_until(func() -> bool: return not link.is_on_its_own() and not shown.remote.alone), "the server is heard again")
	check(await wait_until(func() -> bool: return zombie.health < before) and ammo == player.ammo, "what was hit meanwhile counts")
	check(await wait_until(func() -> bool: return shown.global_position.distance_to(zombie.global_position) < 0.8), "the zombie goes to where the server has it")
	check(server.guests == [guest] and guest.put_back == 0 and not link.holding, "and nobody was put back")
	check(await wait_until(func() -> bool: return not guest.body.spared, 1500), "then the player can be hurt again")
	guest.catching_up = 1e6
	guest.me.mercy = 0.0
	await frames(2)
	check(not guest.body.spared, "nobody gets out of being hurt for long")
	guest.catching_up = 0.0

	zombie.global_position = guest.body.global_position + way
	line.stalls = true
	check(await wait_until(func() -> bool: return link.unsteady and game.hud.connection.visible), "a longer silence is shown")
	check(not paused, "while the game goes on")
	check(await wait_until(func() -> bool: return link.holding, 600) and paused and not game.hud.connection.visible and game.hud.message.text == game.WAITING, "until it stands still")
	line.stalls = false
	check(await wait_until(func() -> bool: return not link.holding and not paused, 600) and not game.hud.message.visible, "and goes on when the server is back")

	# Whatever got lost, they find out.
	check(await wait_until(func() -> bool: return seen.call() != null, 1500), "the zombie is there")
	var id: int = seen.call().remote.id
	link._zombies[id].free()
	link._zombies.erase(id)
	check(await wait_until(func() -> bool: return seen.call() != null, 3000) and seen.call().remote.id == id, "a zombie the phone does not know is introduced again")
	server.combat._zombies.erase(id)
	guest.zombies.erase(id)
	check(await wait_until(func() -> bool: return link._zombies.is_empty(), 3000), "and one the server does not speak of goes")
	guest = server.guests[0]
	guest.put_back += 1
	check(await wait_until(func() -> bool: return server.guests.size() == 1 and server.guests[0] != guest and server.guests[0].body != null, 6000), "a phone whose moves are ignored for good comes in anew")
	game.free()
	line.free()
	server.get_parent().free()


## The server's idea of what a player has, without a phone.
func test_server_player() -> void:
	print("What the server knows of a player")
	var phone := Belongings.new()
	phone.slots[0] = Belongings.new_item(load("res://guns/bobcat.tres"))
	phone.slots[1] = Belongings.new_item(load("res://items/hammer.tres"))
	var pants := Belongings.new_item(load("res://gear/cargo_pants.tres")) as Gear
	phone.slots[Belongings.slot_for("pants")] = pants
	phone.add(Belongings.new_item(load("res://items/pocket_knife.tres")))
	phone.slots[0].ammo = 2
	var sent: Variant = JSON.parse_string(JSON.stringify({ "carries": phone.save(), "hand": 0 }))
	var me := ServerPlayer.new()
	me.adopt({}, sent)
	var refusals := [0]
	me.refused.connect(func() -> void: refusals[0] += 1)
	check(JSON.stringify(me.belongings.save()) == JSON.stringify(phone.save()), "it has the same as the phone, colors and rounds too")
	check(me.belongings.all().size() == 4, "all of it")

	var shot := { "gun": "bobcat", "version": 0.0 }
	check(me.fire(shot) != null and me.fire(shot) != null and refusals[0] == 0, "it fires what is in the magazine")
	check(me.fire(shot) == null and refusals[0] == 1 and me.version == 1, "and no more, but says so")
	check(me.fire(shot) == null and refusals[0] == 1, "what the phone sent before it knew is ignored")
	shot.version = 1.0
	var gun: Gun = me.belongings.slots[0]
	me.pass_time(gun.reload_time - 0.1, false, false)
	check(me.fire(shot) != null and gun.ammo == gun.magazine_size - 1, "an empty gun reloads by itself")
	check(me.fire({ "gun": "m1911", "version": 1.0 }) == null, "nobody fires a gun they do not hold")

	me.act({ "do": "hold", "slot": 1.0, "version": 2.0 })
	check(me.land_blow({ "weapon": "hammer", "version": 2.0 }) == null, "nor hits without a swing")
	me.act({ "do": "swing", "version": 2.0 })
	check(me.condition.energy < me.condition.max_energy, "a swing costs energy")
	check(me.land_blow({ "weapon": "hammer", "version": 2.0 }) != null and me.land_blow({ "weapon": "hammer", "version": 2.0 }) == null, "and hits once")

	me.act({ "do": "move", "from": [1.0, -1.0, -1.0], "to": [2.0, -1.0, -1.0], "version": 2.0 })
	check(me.belongings.slots[1] != null and me.version == 3, "what does not fit is refused")
	me.act({ "do": "move", "from": [0.0, -1.0, -1.0], "to": [1.0, -1.0, -1.0], "version": 3.0 })
	check(me.belongings.slots[1] == gun and me._held == gun and me.version == 3, "two weapons change places, and the hand has the other")
	for nonsense: Variant in [{}, { "do": "move", "version": 3.0 }, { "do": "move", "from": "x", "to": [1.0], "version": 3.0 }, { "do": "hold", "slot": 1e9, "version": 3.0 }, { "do": "turn", "from": [99.0, 0.0, 0.0], "version": 3.0 }]:
		me.act(nonsense)
	check(me.belongings.all().size() == 4, "nonsense changes nothing")
	var medic := ServerPlayer.new()
	medic.condition.body.left.arms = 0.0
	medic.belongings.slots[2] = Belongings.new_item(load("res://items/dressing.tres"))
	var treatment := {"do": "treat", "part": "arms", "from": [2.0, -1.0, -1.0], "version": 0.0}
	medic.act(treatment)
	medic.act(treatment)
	check(medic.condition.body.left.arms == 20.0 and medic.belongings.slots[2] == null and medic.version == 1, "server consumes medicine and rejects a second use")
	var strange := Belongings.new()
	strange.restore([{ "id": "hammer" }, { "id": "no such thing" }, { "id": "bobcat" }, 5, { "id": "jeans" }, { "id": "vest", "holds": [["a"], [0.0, 0.0, { "id": "ruger1022", "turned": 3 }], [90.0, 0.0, { "id": "lock_pick" }]] }])
	check(strange.slots[1] == null and strange.slots[2] == null and strange.slots[4] == null, "and nobody comes in with what cannot be")

	me.take_damage(10.0)
	var health := me.condition.body.total()
	check(health < me.condition.body.most_in_all(), "it takes damage")
	me.act({ "do": "invincible", "on": true, "version": float(me.version) })
	me.take_damage(10.0)
	check(me.condition.body.total() == health, "unless it is invincible")


func test_served_items() -> void:
	print("Items and health from the game server")
	var server := await _new_server()
	var game := await _new_online_game(server)
	var player: Player = game.player
	var link: GameLink = game.link
	check(await wait_until(func() -> bool: return server.guests.size() == 1 and server.guests[0].body != null), "the player is in")
	var me: ServerPlayer = server.guests[0].me
	var same := func() -> bool: return JSON.stringify(me.belongings.save()) == JSON.stringify(player.belongings.save())
	check(same.call(), "the server knows what they carry")

	Input.action_press("shoot")
	await wait_until(func() -> bool: return player.ammo <= 3)
	Input.action_release("shoot")
	await frames(10)
	check(await wait_until(same) and me.version == 0, "it counts the shots, and agrees with the phone")
	player.reload()
	check(await wait_until(func() -> bool: return player.ammo == player.gun.magazine_size and same.call(), 400) and me.version == 0, "and the reload")

	check(player.move_item(Belongings.slot(1), Belongings.slot(0), false), "two weapons change places")
	game.hud.hotbar.select(0)
	check(await wait_until(func() -> bool: return same.call() and me._held is MeleeWeapon) and me.version == 0, "on the server too")
	Input.action_press("shoot")
	check(await wait_until(func() -> bool: return me.condition.energy < 100.0), "a swing costs energy there")
	Input.action_release("shoot")

	game._give_item(load("res://gear/vest.tres"))
	check(await wait_until(func() -> bool: return player.belongings.worn().has("vest")) and same.call(), "the admin menu's items come from the server")
	player.items[2] = Belongings.new_item(load("res://items/lock_pick.tres"))
	player.move_item(Belongings.slot(2), Belongings.slot(3), false)
	check(await wait_until(func() -> bool: return player.items[3] == null and player.items[2] == null) and same.call(), "what the server does not know of is gone")

	# JSON rounds the last digit of what armour leaves of a hit.
	var as_hurt := func() -> bool:
		return me.condition.body.left.keys().all(func(part: String) -> bool:
			return is_equal_approx(player.body.left[part], me.condition.body.left[part]))
	server.guests[0].body.take_damage(20.0)
	check(await wait_until(func() -> bool: return player.health < player.max_health and as_hurt.call()), "the server says where a hit landed")
	var injured: String = BodyHealth.PARTS.filter(func(part: String) -> bool: return player.body.left[part] < player.body.most[part])[0]
	var bag: Inventory = game.hud.inventory
	bag.open()
	var medicine: Item = player.belongings.all().filter(func(item: Item) -> bool: return item.id == "dressing")[0]
	check(player.treat(injured, player.belongings.find(medicine)), "the online player can apply their dressing")
	bag.close()
	check(await wait_until(func() -> bool: return same.call() and as_hurt.call() and not me.belongings.has("dressing")), "the server confirms treatment and consumption")
	server.guests[0].body.take_damage(10.0)
	await wait_until(func() -> bool: return player.health < player.max_health and as_hurt.call())
	me.condition.thirst = 40.0
	check(await wait_until(func() -> bool: return absf(player.thirst - 40.0) < 1.0), "and how thirsty they are")
	game._give_item(load("res://items/water_bottle.tres"))
	check(await wait_until(func() -> bool: return player.belongings.has("water_bottle")) and same.call(), "the online player receives a bottle from the server")
	var water: Item = player.belongings.all().filter(func(item: Item) -> bool: return item.id == "water_bottle")[0]
	check(player.consume("thirst", player.belongings.find(water)), "they can drink from the inventory")
	check(await wait_until(func() -> bool: return same.call() and player.thirst > 73.0 and absf(player.thirst - me.condition.thirst) < 1.0), "the server spends the bottle and restores hydration")

	var version := me.version
	link._socket.close()
	check(await wait_until(func() -> bool: return not link.is_open()), "after a dropped connection")
	player.condition.body.left = player.body.most.duplicate()
	player.items[0] = null
	check(await wait_until(func() -> bool: return link.is_open() and me.version > version and link._version == me.version, 600) and same.call(), "they have what they had")
	check(as_hurt.call(), "and are as hurt as they were")
	await wait_until(func() -> bool: return server.guests[0].body != null)
	for i in 20: # limbs can be hit first
		server.guests[0].body.take_damage(1e6)
	check(await wait_until(func() -> bool: return not player.is_alive()) and not server.guests[0].is_alive(), "and the server says when they die")
	ServedGame.go_on_to({})
	game.free()
	server.get_parent().free()


func test_served_supplies() -> void:
	print("Using held supplies online")
	var server := await _new_server()
	var game := await _new_online_game(server)
	var player: Player = game.player
	check(await wait_until(func() -> bool: return server.guests.size() == 1 and server.guests[0].body != null), "the player joins")
	var me: ServerPlayer = server.guests[0].me
	me.condition.thirst = 20.0
	check(await wait_until(func() -> bool: return player.thirst < 21.0), "the phone learns the vital")
	game._give_item(load("res://items/water_bottle.tres"))
	check(await wait_until(func() -> bool: return player.items[2] != null and player.items[2].id == "water_bottle"), "the bottle arrives in hand slot")
	game.hud.hotbar.select(2)
	await frames(5)
	var version := me.version
	check(player.start_supply_use(), "the phone starts the animation")
	check(await wait_until(func() -> bool: return me.supply_use.active()), "the server starts its own timer")
	check(await wait_until(func() -> bool: return me.belongings.slots[2] == null and player.items[2] == null and player.thirst > 54.0, 400), "both sides consume at completion")
	check(me.version == version and absf(player.thirst - me.condition.thirst) < 1.0, "no refusal or vital mismatch")
	ServedGame.go_on_to({})
	game.free()
	server.get_parent().free()


## Names, joining beside a friend, and coming back as the same person.
func test_getting_together() -> void:
	print("Getting together")
	check(PlayerName.clean("  Sam\n\t ") == "Sam" and PlayerName.clean("x".repeat(99)).length() == PlayerName.LONGEST and PlayerName.clean(5.0) == "", "a name fits over a head")
	var server := await _new_server()
	var game := await _new_online_game(server)
	var player: Player = game.player
	var link: GameLink = game.link
	check(not link.begins_at.is_finite() and not link.found_friends, "the first one begins where the game does")
	check(not game.settings.invite_button.disabled, "friends can be invited")
	check(await wait_until(func() -> bool: return server.guests[0].body != null and server.town.is_built(player.global_position), 1500), "the player is in")

	var heard := {}
	var friend: WebSocketPeer
	var enter := func(at: Vector3) -> WebSocketPeer:
		var phone := WebSocketPeer.new()
		phone.connect_to_url("ws://127.0.0.1:%d" % server.port)
		await wait_until(func() -> bool: phone.poll(); return phone.get_ready_state() == WebSocketPeer.STATE_OPEN)
		phone.send(Wire.json(Wire.FromPhone.HELLO, { "build": Wire.build(), "key": "a friend's own key", "look": { "name": "Sam" } }))
		phone.send(Wire.json(Wire.FromPhone.START, { "condition": player.vitals(), "carries": player.belongings.save(), "hand": 0 }))
		heard.clear()
		await wait_until(func() -> bool:
			phone.poll()
			while phone.get_available_packet_count() > 0:
				var message := phone.get_packet()
				if message[0] == Wire.FromServer.WELCOME:
					heard.merge(Wire.read_json(message))
			return not heard.is_empty())
		var pose := Wire.Pose.new()
		pose.at = at if at.is_finite() else Wire.place(heard.at)
		phone.send(Wire.moved(0, Time.get_ticks_msec(), Time.get_ticks_msec(), pose))
		return phone
	friend = await enter.call(Vector3.INF)
	var gap := Wire.place(heard.at).distance_to(player.global_position)
	check(heard.friends, "a friend hears that someone is there")
	check(gap > 1.0 and gap < 2.0, "a friend begins beside the player")
	check(await wait_until(func() -> bool: friend.poll(); return link.others.size() == 1 and server.guests.size() == 2 and server.guests[1].body != null), "and is there")
	check(link.others.values()[0]._label.text == "Sam", "with their name over their head")
	check(game.hud.message.text.begins_with("Sam joined you."), "and the player is told")

	# The page is loaded anew while the old connection still counts.
	var spot: Vector3 = server.guests[1].pose.at
	server.guests[1].me.condition.thirst = 33.0
	var again: WebSocketPeer = await enter.call(Vector3.INF)
	check(Wire.place(heard.at).distance_to(spot) < 0.01, "after a reload they are where they were")
	check(await wait_until(func() -> bool: again.poll(); friend.poll(); return server.guests.size() == 2 and server.guests[1].body != null and friend.get_ready_state() == WebSocketPeer.STATE_CLOSED), "once")
	check(friend.get_close_code() == Wire.CLOSE_REPLACED and server.guests[1].me.condition.thirst < 34.0, "and as they were")
	again.close()
	check(await wait_until(func() -> bool: again.poll(); return server.guests.size() == 1), "they leave")
	check(await wait_until(func() -> bool: return game.hud.message.text.begins_with("Sam left.")), "and the player is told that too")
	again = await enter.call(spot + Vector3(500.0, 0.0, 0.0))
	await wait_until(func() -> bool: again.poll(); return server.guests.size() == 2 and server.guests[1].put_back > 0)
	check(server.guests[1].body == null and server.guests[1].put_back == 1, "they cannot begin far from there")
	again.close()

	# The same player on another page.
	server.guests[0].socket.close(Wire.CLOSE_REPLACED)
	check(await wait_until(func() -> bool: return game.link == null, 600), "a page whose player went to another page goes on alone")
	check(game.settings.invite_button.disabled, "where nobody can be invited")
	ServedGame.go_on_to({})
	game.free()
	server.get_parent().free()


## When one of a group dies they watch, and the run ends with the last one.
func test_dying_together() -> void:
	print("Dying in a group")
	var server := await _new_server()
	var game := await _new_online_game(server)
	var player: Player = game.player
	var link: GameLink = game.link
	var friend := WebSocketPeer.new()
	var phones := [friend] # a lambda would keep to the first one
	friend.connect_to_url("ws://127.0.0.1:%d" % server.port)
	await wait_until(func() -> bool: friend.poll(); return friend.get_ready_state() == WebSocketPeer.STATE_OPEN)
	friend.send(Wire.json(Wire.FromPhone.HELLO, { "build": Wire.build(), "key": "a friend's own key", "look": {} }))
	friend.send(Wire.json(Wire.FromPhone.START, { "condition": player.vitals(), "carries": player.belongings.save(), "hand": 0 }))
	var spot := player.global_position + Vector3(3.0, 0.0, 0.0)
	var say := func(flags := 0) -> void:
		var pose := Wire.Pose.new()
		pose.at = spot
		pose.flags = flags
		phones[0].send(Wire.moved(0, Time.get_ticks_msec(), Time.get_ticks_msec(), pose))
	check(await wait_until(func() -> bool: say.call(); friend.poll(); return link.others.size() == 1), "a friend is there")
	var other: OtherPlayer = link.others.values()[0]

	game.settings.open()
	check(not paused and player.busy, "a menu does not stop the game for the two of them")
	game.settings.close()
	check(not player.busy, "and the player can go on after it")

	friend.send(Wire.json(Wire.FromPhone.SHOT, { "version": 0, "gun": player.gun.id, "to": Wire.list(player.global_position + Vector3.UP * 1.6) }))
	check(await wait_until(func() -> bool: friend.poll(); return other._flash.visible), "the friend's shot is seen")
	check(player.health == player.max_health, "and passes through the player")

	player.take_damage(1e6, "head")
	check(not player.is_alive() and await wait_until(func() -> bool: say.call(); friend.poll(); return game._watched == other), "the dead player watches the friend")
	check(game.camera_rig.target == other and game.town.player == other, "and sees the streets around them")
	await see_first_person(game)
	check(root.get_camera_3d().global_position.distance_to(other.global_position + Vector3.UP * Player.EYE_HEIGHT) < 0.4 and other.model.first_person, "in first person, through the friend's eyes")
	game.restart()
	check(not game._restarting and not game.hud.panel.visible, "there is no new run while the friend lives")

	# The friend's connection drops for a moment.
	friend.close()
	check(await wait_until(func() -> bool: friend.poll(); return link.others.is_empty()), "the friend is gone")
	await frames(20)
	check(game._watched == null and server.ended.is_empty() and game.camera_rig.target == player, "the run waits for them")
	check(root.get_camera_3d().global_position.distance_to(player.global_position) < 1.0, "and the view is where the player fell")
	friend = WebSocketPeer.new()
	phones[0] = friend
	friend.connect_to_url("ws://127.0.0.1:%d" % server.port)
	await wait_until(func() -> bool: friend.poll(); return friend.get_ready_state() == WebSocketPeer.STATE_OPEN)
	friend.send(Wire.json(Wire.FromPhone.HELLO, { "build": Wire.build(), "key": "a friend's own key", "look": {} }))
	friend.send(Wire.json(Wire.FromPhone.START, { "condition": player.vitals(), "carries": player.belongings.save(), "hand": 0 }))
	check(await wait_until(func() -> bool: say.call(); friend.poll(); return game._watched != null), "and they are watched again")
	say.call(Wire.Pose.DEAD)
	check(await wait_until(func() -> bool: friend.poll(); return not server.ended.is_empty() and game._over), "it ends when both are dead")
	check(await wait_until(func() -> bool: return game.hud.panel.visible, 600), "and then there can be a new one")
	ServedGame.go_on_to({})
	await see_first_person(game, false)
	game.free()
	server.get_parent().free()


## A spot against the outside of a house wall, and one straight through it.
func _wall_beside(town: Town) -> Array[Vector3]:
	for chunk: Vector2i in town.chunks:
		for id in town.world.buildings_in(chunk):
			# Its walls come with the chunk its middle is in.
			if town.world.owners[id] != chunk:
				continue
			for wall: Dictionary in town.world.walls_on(id, 0):
				for piece in MapChunk.wall_pieces(wall):
					var along: Vector2 = piece.b - piece.a
					if piece.lintel or along.length() < 3.0:
						continue
					var middle: Vector2 = (piece.a + piece.b) / 2.0
					var out := along.normalized().orthogonal()
					var a := middle + out * 0.9
					var b := middle - out * 0.9
					if town.is_built(Vector3(a.x, 0, a.y)) and town.is_built(Vector3(b.x, 0, b.y)):
						return [Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y)]
	return []


## Checks something every physics step until it is true. False when it never is.
func wait_until(done: Callable, steps := 240) -> bool:
	for i in steps:
		if done.call():
			return true
		# With the clock running, as connections do not care for --fixed-fps.
		OS.delay_msec(5)
		await physics_frame
	return false


## On the server, streets are built around everyone and go only when the last has left.
func test_several_players() -> void:
	print("Streets around several players")
	var town := Town.new()
	root.add_child(town)
	town.open(await fixture_world())
	var near := Node3D.new()
	var far := Node3D.new()
	root.add_child(near)
	root.add_child(far)
	far.position = Vector3(WorldMap.CHUNK_SIZE * 6.0, 0, 0)
	town.followed = [near, far]
	check(await wait_until(func() -> bool: return town.is_built(near.position) and town.is_built(far.position), 2000), "both have streets")
	town.followed = [far]
	await frames(30)
	check(not town.is_built(near.position) and town.is_built(far.position), "and one's go when they leave")
	town.free()
	near.free()
	far.free()


## A map tile's heights as the backend sends them (see backend/elevation.js). `height`
## gives the meters above sea level at a place in the tile, counted from 0 to 1 eastward
## and southward.
func heights_of(height: Callable) -> Dictionary:
	var values := []
	var last := 0
	for row in 129:
		for column in 129:
			var here := roundi(height.call(Vector2(column, row) / 128.0) * 100.0)
			values.append(float(here - last))
			last = here
	return { "available": true, "grid": 129, "values": values }


## The test tile on a hillside that rises to the east by about one in ten, with dips.
func hilly(place: Vector2) -> float:
	return 300.0 + 180.0 * place.x + 6.0 * sin(place.y * 60.0) + 3.0 * sin(place.x * 90.0)


func hill_world() -> WorldMap:
	var bytes := FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf")
	var tile: VectorTile = await VectorTile.decode(bytes, PackedStringArray(WorldMap.LAYERS))
	var flat := WorldMap.new(40.7945, -80.1365)
	var start := flat._tile_position_of(Vector2.ZERO) - Vector2(4544, 6155)
	var world := WorldMap.new(40.7945, -80.1365, hilly(start))
	await world.add_tile(Vector2i(4544, 6155), tile, null, [], {}, {}, {}, { "elevation": heights_of(hilly) })
	world.fixed = true
	return world


## The land has the heights the backend sends, and buildings stand level on it.
func test_hills() -> void:
	print("Hills")
	var flat := await fixture_world()
	check(flat.ground.is_level() and flat.ground.at(Vector2(30, 40)) == 0.0 and flat.ground.floor_of(0) == 0.0, "without heights the world is level, at 0")
	var unknown := WorldMap.new(40.7945, -80.1365)
	unknown.ground.add_tile(Vector2i(4544, 6155), heights_of(hilly))
	check(unknown.ground.is_level() and unknown.ground.rough_at(Vector2(30, 40)) == 0.0, "and so is one whose starting height nobody knows, whatever its tiles say")
	var world := await hill_world()
	var ground := world.ground
	check(not ground.is_level() and absf(ground.rough_at(Vector2.ZERO)) < 0.05, "heights are counted from the starting place (%.3f)" % ground.rough_at(Vector2.ZERO))
	# 100 m east in the game is 100 / 1.4 real meters, and the heights are drawn 1.4 times as big.
	var tile_width := world.tile_rect_of(Vector2i(4544, 6155)).size.x
	var rise := ground.rough_at(Vector2(100, 0)) - ground.rough_at(Vector2(-100, 0))
	var meant := (hilly(world._tile_position_of(Vector2(100, 0)) - Vector2(4544, 6155)) - hilly(world._tile_position_of(Vector2(-100, 0)) - Vector2(4544, 6155))) * WorldMap.SCALE
	check(absf(rise - meant) < 0.2 and rise > 10.0, "the land rises as the tile says, at the game's scale (%.1f m over 200 m, on a tile %.0f m wide)" % [rise, tile_width])
	var outside := world.tile_rect_of(Vector2i(4544, 6155)).end + Vector2(50, -300)
	var edge := Vector2(world.tile_rect_of(Vector2i(4544, 6155)).end.x, outside.y)
	check(absf(ground.rough_at(outside) - ground.rough_at(edge)) < 0.01, "past the last tile with heights the land goes on level, with no cliff")
	var pokes := 0
	var hangs := 0
	var seen := 0
	var uneven := 0
	var lowest_drop := 0.0
	for id in world.buildings.size():
		var outline := world.buildings[id]
		if outline.is_empty() or world.owners[id].length() > 3:
			continue
		seen += 1
		var floor_height := ground.floor_of(id)
		var drop := ground.drop_along(id)
		lowest_drop = maxf(lowest_drop, drop)
		var box := world.bounds[id]
		for i in 30:
			var spot := box.position + box.size * Vector2(fposmod(i * 0.37, 1.0), fposmod(i * 0.61, 1.0))
			if not Geometry2D.is_point_in_polygon(spot, outline):
				continue
			pokes += int(ground.at(spot) > floor_height + 0.001)
			uneven += int(ground.under(spot) != floor_height)
		for i in outline.size():
			hangs += int(ground.at(outline[i]) < floor_height - drop - 0.001)
	check(seen > 20 and pokes == 0, "the ground never comes up through a floor (%d places in %d buildings)" % [pokes, seen])
	check(hangs == 0, "walls reach down to the lowest ground along them (%.2f m at most)" % lowest_drop)
	check(uneven == 0, "a building's floor is at one height")
	# What lies on the ground is cut along its triangles.
	var builder := MeshBuilder.new()
	builder.add_strip(PackedVector2Array([Vector2(-37, 3), Vector2(41, 29), Vector2(60, 90)]), 3.0, 0.0)
	var corners := builder.vertices.size()
	ground.drape(builder)
	var off := 0.0
	var area := 0.0
	var tilted := 0
	for i in range(0, builder.vertices.size(), 3):
		var middle := (builder.vertices[i] + builder.vertices[i + 1] + builder.vertices[i + 2]) / 3.0
		off = maxf(off, absf(middle.y - ground.at(Vector2(middle.x, middle.z))))
		for k in 3:
			var at := builder.vertices[i + k]
			off = maxf(off, absf(at.y - ground.at(Vector2(at.x, at.z))))
		area += (builder.vertices[i + 1] - builder.vertices[i]).cross(builder.vertices[i + 2] - builder.vertices[i]).y / 2.0
		tilted += int(builder.normals[i].y < 0.9999)
	var plain := MeshBuilder.new()
	plain.add_strip(PackedVector2Array([Vector2(-37, 3), Vector2(41, 29), Vector2(60, 90)]), 3.0, 0.0)
	var meant_area := 0.0
	for i in range(0, plain.vertices.size(), 3):
		meant_area += (plain.vertices[i + 1] - plain.vertices[i]).cross(plain.vertices[i + 2] - plain.vertices[i]).y / 2.0
	check(off < 0.002 and builder.vertices.size() > corners, "a road laid on the hill lies on it everywhere (%.4f m off at most)" % off)
	check(absf(area - meant_area) < 0.01 * absf(meant_area) and builder.uvs.size() == builder.vertices.size() and tilted > 0, "and is as big as it was, and lit as the slope it lies on")


## A run on a hillside: people, cars and bullets all follow the land.
func test_hill_town() -> void:
	print("A town on a hill")
	var world := await hill_world()
	var game := await new_game(7, world)
	var town: Town = game.town
	var player: Player = game.player
	var ground := world.ground
	var here := Vector2(player.global_position.x, player.global_position.z)
	check(absf(player.global_position.y - ground.at(here)) < 0.01 and not town._ground.visible, "the player starts on the ground (%.2f m up)" % player.global_position.y)
	var space := player.get_world_3d().direct_space_state
	var missed := 0
	for i in 20:
		var spot := here + Vector2.from_angle(i * 1.3) * (4.0 + i * 2.0)
		if town.building_at(Vector3(spot.x, 0, spot.y)) >= 0:
			continue
		var height := ground.at(spot)
		for mask: int in [Player.HIT_MASK, Zombie.WALL_MASK, Ragdoll.FLOOR_LAYER]:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(spot.x, height + 30.0, spot.y), Vector3(spot.x, height - 30.0, spot.y), mask))
			missed += int(hit.is_empty() or absf(hit.position.y - height) > 0.02)
		var people := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(spot.x, height + 0.5, spot.y), Vector3(spot.x, height - 5.0, spot.y), 1))
		missed += int(not people.is_empty() and people.collider.name == "Ground")
	check(missed == 0, "the ground stops bullets, sight and falling bodies, but people do not bump into it")
	var chunk: MapChunk = town.chunks[WorldMap.chunk_of(here)]
	var off := 0.0
	var count := 0
	for called: String in ["Roads", "Sidewalks", "Land", "Ground", "RoadPaint", "Curbs"]:
		var drawn: MeshInstance3D = chunk.get_node_or_null(called)
		if drawn == null:
			continue
		var lifted := drawn.position.y
		var faces := drawn.mesh.get_faces()
		for i in range(0, faces.size(), 7):
			var at := faces[i]
			var above := at.y + lifted - ground.at(Vector2(at.x, at.z))
			off = maxf(off, -above if above < 0.0 else above - (CurbMaker.HEIGHT + 0.05 if called == "Curbs" else 0.03))
			count += 1
	check(count > 500 and off < 0.005, "roads, sidewalks, curbs and paint lie on the ground (%d corners, %.4f m off at most)" % [count, off])
	var home := -1
	for id in world.buildings_in(WorldMap.chunk_of(here)):
		if world.owners[id] == WorldMap.chunk_of(here) and world.plan_of(id) and absf(ground.floor_of(id)) > 0.5:
			home = id
			break
	check(home >= 0, "a house stands in the chunk")
	if home >= 0:
		var floor_height := ground.floor_of(home)
		var inside := town.point_inside(same_luck(), home)
		check(inside.is_finite() and is_equal_approx(inside.y, floor_height) and is_equal_approx(town.height_at(inside), floor_height), "inside a house, people stand on its floor (%.2f m up)" % floor_height)
		var walls: MeshInstance3D = chunk.find_children("*", "MeshInstance3D", false, false).filter(func(one: MeshInstance3D) -> bool: return one.material_override == town.walls_material)[0]
		var low := INF
		var bases := walls.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array
		var corners := walls.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var told := bases != null and bases.size() == corners.size()
		var wrong := 0
		for i in corners.size() if told else 0:
			var at := Vector2(corners[i].x, corners[i].z)
			if world.contains(home, at, 0.1):
				low = minf(low, corners[i].y)
				wrong += int(not is_equal_approx(bases[i], floor_height))
		check(told and wrong == 0, "its walls tell their shader how high its floor is")
		check(low < floor_height - ground.drop_along(home) + 0.001 and low > floor_height - ground.drop_along(home) - MapChunk.SKIRT - 0.01, "and reach into the ground (%.2f m below the floor)" % (floor_height - low))
		var wall_hit := false
		for i in 16:
			var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 16.0)
			wall_hit = wall_hit or not space.intersect_ray(PhysicsRayQueryParameters3D.create(inside + Vector3.UP, inside + Vector3.UP + way * 40.0, Player.WALL_MASK)).is_empty()
		check(wall_hit, "its walls are solid at that height")
	# Walking across the hill, the player stays on it.
	var astray := 0.0
	var climbed := Vector2(INF, -INF)
	for i in 240:
		Input.action_press("move_right")
		await physics_frame
		var at := player.global_position
		astray = maxf(astray, absf(at.y - town.height_at(at)))
		climbed = Vector2(minf(climbed.x, at.y), maxf(climbed.y, at.y))
	Input.action_release("move_right")
	check(astray < 0.01 and climbed.y - climbed.x > 0.2, "walking, the player follows the ground (%.2f m up and down)" % (climbed.y - climbed.x))
	var zombie := keep_one_zombie(game)
	var spot := town.open_point_in(same_luck(), WorldMap.chunk_of(here))
	zombie.global_position = spot
	await frames(20)
	var stands := zombie.global_position
	check(absf(spot.y - ground.at(Vector2(spot.x, spot.z))) < 0.001 and absf(stands.y - town.height_at(stands)) < 0.01, "zombies stand on it too")
	game.free()


## Streets are graded, and buildings stand by them.
func test_hill_streets() -> void:
	print("Streets on hills")
	var world := await hill_world()
	var ground := world.ground
	var pieces: Array[PackedVector2Array] = []
	var widths := PackedFloat32Array()
	for chunk in world.chunks_in(Rect2(-260, -260, 520, 520)):
		for road: Dictionary in world.roads_in(chunk):
			if road.footpath or road.slabs or road.made != "":
				continue
			for i in range(1, road.points.size()):
				pieces.append(PackedVector2Array([road.points[i - 1], road.points[i]]))
				widths.append(road.width)
	var spots := 0
	var tilted := 0
	var bent := 0
	var worst_tilt := 0.0
	var worst_bend := 0.0
	var steepest := 0.0
	var land_tilt := 0.0
	for i in pieces.size():
		var a := pieces[i][0]
		var b := pieces[i][1]
		var way := (b - a).normalized()
		var side := way.orthogonal()
		for step in int(a.distance_to(b) / 2.0):
			var spot := a + way * (step * 2.0 + 1.0)
			# Where another street comes near, the two have to give way to each other. This is
			# about a street on its own, where all the streets around are known.
			var alone := Rect2(-230, -230, 460, 460).has_point(spot)
			for other in pieces:
				var on := Geometry2D.get_closest_point_to_segment(spot, other[0], other[1])
				if on.distance_to(spot) < 25.0 and (absf((on - spot).dot(side)) > 1.0 or absf((other[1] - other[0]).normalized().dot(way)) < 0.95):
					alone = false
					break
			if not alone:
				continue
			var half := widths[i] / 2.0
			var middle := ground.at(spot)
			var tilt := maxf(absf(ground.at(spot + side * half) - middle), absf(ground.at(spot - side * half) - middle))
			var bend := absf(ground.at(spot + way) - 2.0 * middle + ground.at(spot - way))
			spots += 1
			tilted += int(tilt > 0.05)
			bent += int(bend > 0.04)
			worst_tilt = maxf(worst_tilt, tilt)
			worst_bend = maxf(worst_bend, bend)
			steepest = maxf(steepest, absf(ground.at(spot + way) - middle))
			land_tilt = maxf(land_tilt, absf(ground.rough_at(spot + side * half) - ground.rough_at(spot - side * half)))
	print("  %d spots, %d tilted, %d bent, worst %.2f and %.3f, steepest %.2f, land %.2f" % [spots, tilted, bent, worst_tilt, worst_bend, steepest, land_tilt])
	check(spots > 300 and steepest > 0.05 and land_tilt > 0.5, "streets climb, on land that falls away to the side (%d spots, %.0f cm a meter along, %.1f m across at most)" % [spots, steepest * 100.0, land_tilt])
	check(tilted == 0, "a street is level from side to side (%d of %d spots tilt by over 5 cm, %.2f m at most)" % [tilted, spots, worst_tilt])
	# The top of a hill bends a street too.
	check(bent <= spots / 50 and worst_bend < 0.15, "and smooth along its length (%d of %d spots bend by over 4 cm a meter, %.2f m at most)" % [bent, spots, worst_bend])
	var beside := 0
	var below := 0
	var dug := 0.0
	var steps := 0
	var highest_step := 0.0
	for id in world.buildings.size():
		var outline := world.buildings[id]
		if outline.is_empty() or world.owners[id].length() > 3:
			continue
		var street := ground._street_beside(world, id)
		if street > -INF:
			beside += 1
			below += int(ground.floor_of(id) < street)
			dug = maxf(dug, ground.rough_at(WorldMap._middle(outline)) - ground.floor_of(id))
		for other in world.buildings_near(world.bounds[id].grow(0.3)):
			if other > id and not world.buildings[other].is_empty() and WorldMap._distance_to_outline(world.buildings[other][0], outline) < 0.3:
				var step := absf(ground.floor_of(other) - ground.floor_of(id))
				steps += int(step > WallFinishes.STEP)
				highest_step = maxf(highest_step, step)
	check(beside > 20 and below == 0, "no building beside a street stands below it (%d of %d)" % [below, beside])
	check(dug <= Terrain.DIG + 0.001, "or is dug more than %.1f m into the hill behind (%.2f m)" % [Terrain.DIG, dug])
	check(steps > 0, "buildings that share a wall each have their own floor (%d pairs step, by %.2f m at most)" % [steps, highest_step])
	# The row of test_shared_walls, which here stands on a slope.
	var row := world.buildings_near(Rect2(-102, -229, 10, 102))
	var apart := 0.0
	for id in row:
		apart = maxf(apart, absf(ground.floor_of(id) - ground.floor_of(row[0])))
	var found := shared_walls_of(world, row)
	check(apart > 0.3 and found[0] >= 4, "a row on a slope steps (%.2f m between its floors), and its buildings still share walls (%d)" % [apart, found[0]])
	check(found[1] < 1.5, "where no two faces lie in the same place (%.2f m2) %s" % [found[1], found[2]])


## From afar the land has its hills too, and what stands on it stands on them.
func test_far_hills() -> void:
	print("Hills from afar")
	var world := await hill_world()
	var ground := world.ground
	var look := FarLook.new()
	while not look.work(Time.get_ticks_usec() + 100000):
		pass
	var at := FarCell.cell_of(WorldMap.chunk_of(Vector2.ZERO))
	var cell := FarCell.new()
	cell.start(world, at, look, true)
	while not cell.work(Time.get_ticks_usec() + 100000):
		pass
	var material := ShaderMaterial.new()
	cell.show_with(material, material, material, material)
	var arrays: Array = cell.get_node("Solid").mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var covered := 0.0
	var off := 0.0
	var lying := 0
	var hanging := 0
	var backwards := 0
	var afloat := 0
	var feet := 0
	var low := INF
	var high := -INF
	for i in range(0, points.size(), 3):
		backwards += int((points[i + 1] - points[i]).cross(points[i + 2] - points[i]).dot(normals[i]) > 1.0e-6)
		var kind := roundi(colors[i].a * (FarLook.Kind.size() - 1))
		for k in range(i, i + 3):
			var point := points[k]
			var land := ground.far_at(Vector2(point.x, point.z))
			if kind == FarLook.Kind.GROUND or kind == FarLook.Kind.STRIP or kind == FarLook.Kind.WATER:
				if point.y < land - 1.0:
					# The strips that hang from the sides of each chunk's ground.
					hanging += 1
					continue
				lying += 1
				off = maxf(off, maxf(land - point.y, point.y - land - FarCell.ROAD))
				low = minf(low, point.y)
				high = maxf(high, point.y)
			elif kind == FarLook.Kind.WALL and uvs[k].y < 0.0:
				feet += 1
				afloat += int(point.y > land + 0.001)
		# Bare ground is right on the land, and parks and woods a little over it.
		if kind == FarLook.Kind.GROUND and normals[i].y > 0.5 and absf(points[i].y - ground.far_at(Vector2(points[i].x, points[i].z))) < 0.001:
			covered += absf(Vector2(points[i + 1].x - points[i].x, points[i + 1].z - points[i].z).cross(Vector2(points[i + 2].x - points[i].x, points[i + 2].z - points[i].z))) / 2.0
	var whole := FarCell.rect_of(at).get_area()
	check(absf(covered - whole) < 1.0, "a far cell has ground under all of it (%.0f of %.0f square meters)" % [covered, whole])
	check(high - low > 10.0, "which rises and falls as the land does (%.1f m)" % (high - low))
	check(off < 0.001 and lying > 1000, "land and roads lie on it (%d corners, %.4f m off at most)" % [lying, off])
	check(hanging == 16 * 4 * 4 * 3, "the sides of each chunk's ground hang down, so that nothing gapes where chunks take over (%d corners)" % hanging)
	check(backwards == 0, "every triangle faces the way it is lit from")
	check(feet > 100 and afloat == 0, "walls reach down into the ground (%d corners)" % feet)
	var cards: Array = cell.get_node("Cards").mesh.surface_get_arrays(0)
	var spots: PackedVector3Array = cards[Mesh.ARRAY_VERTEX]
	var shades: PackedColorArray = cards[Mesh.ARRAY_COLOR]
	var corners: PackedVector2Array = cards[Mesh.ARRAY_TEX_UV]
	var box: PackedFloat32Array = cards[Mesh.ARRAY_CUSTOM0]
	var roof: PackedFloat32Array = cards[Mesh.ARRAY_CUSTOM1]
	var floors := {}
	for chunk in FarCell.chunks_of(at):
		for id in world.buildings_in(chunk):
			floors[snappedf(ground.floor_of(id), 0.001)] = true
	var trees_off := 0.0
	var trees := 0
	var homeless := 0
	var short := 0
	var buildings := 0
	for i in spots.size():
		var spot := spots[i]
		var land := ground.far_at(Vector2(spot.x, spot.z))
		if shades[i].a < 0.9:
			trees += 1
			trees_off = maxf(trees_off, absf(spot.y - land))
			continue
		buildings += 1
		homeless += int(not floors.has(snappedf(spot.y, 0.001)))
		if corners[i].y < 0.0:
			# The foot of a card: as far below the floor as its share of the card's height.
			short += int(spot.y + corners[i].y * (box[i * 4 + 3] + roof[i * 4]) > minf(land, spot.y - FarCell.FOOTING) + 0.001)
	check(trees > 100 and trees_off < 0.001, "trees stand on it (%d corners)" % trees)
	check(buildings > 100 and homeless == 0, "a building's cards stand as high as its floor (%d corners)" % buildings)
	check(short == 0, "and go on down from there into the ground")
	cell.free()


## A plateau with a valley 14 m deep running north to south, 120 m east of the start.
## Heights in real meters above the start, by the place in world units.
func valley(spot: Vector2) -> float:
	return -10.0 * (1.0 - smoothstep(40.0, 110.0, absf(spot.x - 120.0)))


## A small world for water and bridges: a river in the valley, a pond and a stream on
## the plateau, a street that crosses the river without the map calling it a bridge, one
## that the map says is a bridge across the whole valley, and a footbridge. With
## `hills` false the same on level land.
func river_world(hills := true) -> WorldMap:
	var tile := Vector2i(4544, 6155)
	var flat := WorldMap.new(40.7945, -80.1365)
	var box := flat.tile_rect_of(tile)
	var world := WorldMap.new(40.7945, -80.1365, 300.0 if hills else NAN)
	if hills:
		world.ground.add_tile(tile, heights_of(func(place: Vector2) -> float: return 300.0 + valley(box.position + place * box.size) / WorldMap.SCALE * WorldMap.SCALE))
	var all := WorldMap._rect_polygon(box)
	var river := PackedVector2Array([Vector2(95, -200), Vector2(145, -200), Vector2(145, 200), Vector2(95, 200)])
	await world._add_area("water", river, [], all)
	var pond := PackedVector2Array([Vector2(-41, 61), Vector2(-39.5, 60.5), Vector2(-39, 62), Vector2(-40.5, 62.4)])
	await world._add_area("water", pond, [], all)
	world._file_line(world._chunk_streams, PackedVector2Array([Vector2(-60, -150), Vector2(-58, 0), Vector2(-64, 150)]), { "width": 3.0, "deep": false }, 3.0)
	world._file_line(world._chunk_flows, PackedVector2Array([Vector2(120, -200), Vector2(120, 200)]), { }, Waters.FLOW_REACH)
	# A street along z = 0, which only the water makes a bridge.
	var street := PackedVector2Array([Vector2(-100, 0), Vector2(340, 0)])
	var parts := Bridges.split_at_water(street, [river], [WorldMap._bounds_of(river)])
	for k in parts.size():
		world._add_road(parts[k][0], 9.8, false, false, "", world.bridges.add(parts[k][0], 9.8, "minor", false, box, 100 + k) if parts[k][1] else -1)
	# One along z = 100 that the map marks as a bridge from rim to rim, cut by a tile's edge.
	world._add_road(PackedVector2Array([Vector2(-100, 100), Vector2(0, 100)]), 9.8, false)
	var half_way := Rect2(box.position, Vector2(120.0 - box.position.x, box.size.y))
	var west := world.bridges.add(PackedVector2Array([Vector2(0, 100), Vector2(120, 100)]), 9.8, "secondary", false, half_way, 7)
	world._add_road(PackedVector2Array([Vector2(0, 100), Vector2(120, 100)]), 9.8, false, false, "", west)
	var other_half := Rect2(Vector2(120, box.position.y), Vector2(box.end.x - 120.0, box.size.y))
	var east := world.bridges.add(PackedVector2Array([Vector2(120, 100), Vector2(240, 100)]), 9.8, "secondary", false, other_half, 5)
	world._add_road(PackedVector2Array([Vector2(120, 100), Vector2(240, 100)]), 9.8, false, false, "", east)
	world._add_road(PackedVector2Array([Vector2(240, 100), Vector2(340, 100)]), 9.8, false)
	# A footpath over the stream on a bridge of its own.
	world._add_road(PackedVector2Array([Vector2(-100, -60), Vector2(-66, -60)]), 2.5, true)
	world._add_road(PackedVector2Array([Vector2(-66, -60), Vector2(-52, -60)]), 2.5, true, false, "", world.bridges.add(PackedVector2Array([Vector2(-66, -60), Vector2(-52, -60)]), 2.5, "path", true, box, 9))
	world._add_road(PackedVector2Array([Vector2(-52, -60), Vector2(-20, -60)]), 2.5, true)
	# And a path that crosses it further south with no bridge.
	world._add_road(PackedVector2Array([Vector2(-100, 60), Vector2(-20, 60)]), 2.5, true)
	world._finish_tile(tile)
	world.fixed = true
	return world


## Water lies in the land, with banks, and streams can be waded.
func test_rivers() -> void:
	print("Rivers and streams")
	var world := await river_world()
	var ground := world.ground
	var waters := world.waters
	check(not ground.is_level() and absf(ground.rough_at(Vector2(120, 50)) + 14.0) < 0.3 and absf(ground.rough_at(Vector2(-60, 50))) < 0.05, "the test world has a valley 14 m deep (%.1f)" % ground.rough_at(Vector2(120, 50)))
	var chunk := WorldMap.chunk_of(Vector2(120, 30))
	var shapes := waters.shapes_in(chunk)
	check(shapes.deep.size() >= 1 and shapes.shallow.is_empty() and waters.wet_at(Vector2(120, 30)) and not waters.wet_at(Vector2(80, 30)), "a river is deep water")
	var level := waters.level_at(Vector2(120, 30), true)
	check(absf(level - (-14.0 - Waters.DROP)) < 0.3 and absf(waters.level_at(Vector2(120, 180), true) - level) < 0.05, "its top lies a little below the lowest land around it, and is level (%.2f)" % level)
	# The ground is cut away where the water is, and only there.
	var whole := ground.faces_of(chunk)
	var cut := waters.cut_ground(chunk, whole)
	var area := func(faces: PackedVector3Array) -> float:
		var total := 0.0
		for i in range(0, faces.size(), 3):
			total += absf((faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).y) / 2.0
		return total
	var wet_area := 0.0
	for outline: PackedVector2Array in shapes.deep:
		wet_area += WorldMap._area(outline)
	var in_water := 0
	var off := 0.0
	var turned := 0
	for i in range(0, cut.size(), 3):
		var middle := (cut[i] + cut[i + 1] + cut[i + 2]) / 3.0
		in_water += int(waters.wet_at(Vector2(middle.x, middle.z)))
		off = maxf(off, absf(middle.y - ground.at(Vector2(middle.x, middle.z))))
		turned += int((cut[i + 2] - cut[i]).cross(cut[i + 1] - cut[i]).y < 0.0)
	check(wet_area > 1000.0 and absf(area.call(whole) - area.call(cut) - wet_area) < 1.0 and in_water == 0, "the ground has a hole where the river is (%.0f of %.0f square meters)" % [wet_area, area.call(whole)])
	check(off < 0.002 and turned == 0, "and what is left of it is the same ground, facing up (%.4f m off)" % off)
	var shores := waters.shores_in(chunk)
	var along_edge := 0
	for i in range(0, shores.size(), 4):
		var mid: Vector2 = (shores[i] + shores[i + 1]) / 2.0
		along_edge += int(absf(mid.x - 95.0) > 0.01 and absf(mid.x - 145.0) > 0.01)
	check(shores.size() >= 8 and along_edge == 0, "banks run along its two sides, and not where one chunk's water meets the next (%d pieces)" % (shores.size() / 4))
	var built := waters.build(chunk)
	var lowest_bank := INF
	var highest_bank := -INF
	for corner: Vector3 in (built.banks as MeshBuilder).vertices:
		lowest_bank = minf(lowest_bank, corner.y)
		highest_bank = maxf(highest_bank, corner.y)
	var tops := (built.water as MeshBuilder).vertices
	check(tops.size() >= 6 and absf(tops[0].y - level) < 0.05 and lowest_bank < level - Waters.DEPTH and highest_bank > level + 0.3, "banks go from the land down to a bed under the water (from %.2f to %.2f, water at %.2f)" % [highest_bank, lowest_bank, level])
	var flow := (built.water as MeshBuilder).colors[0]
	check(absf(flow.r - 0.5) < 0.01 and flow.g > 0.75 and flow.b == 1.0, "the water knows which way the river flows")
	check(world.in_water(Vector2(120, 30)) and not world.is_open(Vector2(120, 30), 0.5), "nobody walks into a river")
	# A pond far smaller than a triangle of the ground.
	var pond_chunk := WorldMap.chunk_of(Vector2(-40, 61.5))
	var pond_cut := waters.cut_ground(pond_chunk, ground.faces_of(pond_chunk))
	var pond_area := WorldMap._area(waters.shapes_in(pond_chunk).deep[0])
	var pond_hole: float = area.call(ground.faces_of(pond_chunk)) - area.call(pond_cut)
	for outline: PackedVector2Array in waters.shapes_in(pond_chunk).shallow:
		pond_hole -= WorldMap._area(outline)
	check(pond_area > 1.0 and absf(pond_hole - pond_area) < 0.05, "a pond smaller than a triangle of ground is cut out of it too (%.1f of %.1f square meters)" % [pond_hole, pond_area])
	# The stream on the plateau.
	var wade := Vector2(-58.67, -50)
	var stream_chunk := WorldMap.chunk_of(wade)
	check(waters.in_stream(wade) and not world.in_water(wade) and waters.shapes_in(stream_chunk).deep.is_empty(), "a stream is shallow water, and nothing stops people there")
	var bed := waters.bed_at(wade)
	var top := waters.level_at(wade, false)
	check(absf(top - (ground.at(wade) - Waters.STREAM_DROP)) < 0.05 and absf(bed - (top - Waters.WADE)) < 0.01, "its bed is under the water, which is under the land (land %.2f, water %.2f, bed %.2f)" % [ground.at(wade), top, bed])
	var at_edge := waters.bed_at(wade + Vector2(1.45, 0))
	check(at_edge > bed + 0.3 and at_edge <= ground.at(wade + Vector2(1.45, 0)) + 0.001 and is_nan(waters.bed_at(wade + Vector2(3, 0))), "and comes up to the land at its sides (%.2f)" % at_edge)
	check(not waters.in_stream(Vector2(-60.4, 60)) and waters.in_stream(Vector2(-60.8, 70)), "under a path a stream runs in a pipe")
	check(waters.in_stream(Vector2(-59, -60)), "but under a bridge it runs on")
	check(not world._room_for_tree(wade + Vector2(1, 0), 0.5) and world._room_for_tree(wade + Vector2(12, 0), 0.5), "no tree grows in a stream")
	# A level world keeps its water flat on the ground.
	var level_world := await river_world(false)
	var flat_built := level_world.waters.build(chunk)
	check(level_world.ground.is_level() and not level_world.waters.sunk() and (flat_built.banks as MeshBuilder).vertices.is_empty()
			and (flat_built.water as MeshBuilder).vertices[0].y == 0.0 and is_nan(level_world.waters.bed_at(wade)), "without heights water lies flat on the ground, as it did")


## Roads cross water and valleys on decks.
func test_bridges() -> void:
	print("Bridges")
	var pond := PackedVector2Array([Vector2(10, -5), Vector2(20, -5), Vector2(20, 5), Vector2(10, 5)])
	var parts := Bridges.split_at_water(PackedVector2Array([Vector2(0, 0), Vector2(15, 0), Vector2(40, 0)]), [pond], [WorldMap._bounds_of(pond)])
	check(parts.size() == 3 and not parts[0][1] and parts[1][1] and not parts[2][1]
			and (parts[1][0][0] as Vector2).is_equal_approx(Vector2(10.0 - Bridges.BANK, 0)) and (parts[1][0][-1] as Vector2).is_equal_approx(Vector2(20.0 + Bridges.BANK, 0)), "a road that crosses water is a bridge from bank to bank")
	check(Bridges.split_at_water(PackedVector2Array([Vector2(0, 30), Vector2(40, 30)]), [pond], [WorldMap._bounds_of(pond)]).size() == 1, "and one that passes it by is none")
	var world := await river_world()
	var ground := world.ground
	var bridges := world.bridges
	var over_water := int(bridges.find(Vector2(120, 0)).y)
	check(bridges.find(Vector2(120, 0)) != Vector3.INF and absf(bridges.length(over_water) - (50.0 + 2.0 * Bridges.BANK)) < 0.1, "the street over the river got a deck (%.1f m long)" % bridges.length(over_water))
	# The two halves that a tile's edge cut are one bridge.
	var long := int(bridges.find(Vector2(60, 100)).y)
	check(long == int(bridges.find(Vector2(200, 100)).y) and absf(bridges.length(long) - 240.0) < 0.01 and bridges.span(long).open == [false, false] and bridges.span(long).key == 5,
			"a bridge cut by the edge of a map tile is put together again")
	var lone := Bridges.new(world)
	var cut_off := lone.add(PackedVector2Array([Vector2(0, 0), Vector2(64, 0)]), 8.0, "minor", false, Rect2(-100, -100, 164, 200), 1)
	check(lone.span(cut_off).open == [false, true] and lone.loose_ends(Vector2i(0, 0)).size() == 1 and lone.loose_ends(Vector2i(0, 0))[0].x > 64.0, "until then, its chunks wait for the tile that has the rest")
	var ends := bridges.ends(long)
	check(absf(ends.x) < 0.3 and absf(ends.y) < 0.3 and absf(bridges.deck_at(Vector2(120, 100)) - (ends.x + ends.y) / 2.0) < 0.001, "its deck runs straight from rim to rim (%.2f and %.2f)" % [ends.x, ends.y])
	check(ground.at(Vector2(120, 100)) < -12.0 and is_nan(bridges.deck_at(Vector2(120, 110))), "over a valley that stays as deep as it was (%.1f)" % ground.at(Vector2(120, 100)))
	check(is_nan(bridges.carries(Vector3(120, ground.at(Vector2(120, 100)), 100))) and bridges.carries(Vector3(120, ends.x - 0.5, 100)) == bridges.deck_at(Vector2(120, 100)), "someone under it is not on it")
	check(ground.under(Vector2(60, 100)) == bridges.deck_at(Vector2(60, 100)) and ground.road_at(Vector2(60, 100)) == ground.under(Vector2(60, 100)), "cars and whatever stands there are on the deck")
	# The land never comes up through a deck, and meets it at its ends.
	var poking := -INF
	for i in 241:
		for across: float in [-5.0, 0.0, 5.0]:
			var spot := Vector2(float(i), 100.0 + across)
			poking = maxf(poking, ground.at(spot) - bridges.deck_at(spot))
	check(poking < 0.0, "the land stays under the deck (%.3f)" % poking)
	check(absf(ground.at(Vector2(-3, 100)) - ends.x) < 0.1 and absf(ground.at(Vector2(243, 100)) - ends.y) < 0.1, "and the street meets it at both ends (%.3f and %.3f off)" % [ground.at(Vector2(-3, 100)) - ends.x, ground.at(Vector2(243, 100)) - ends.y])
	# What lies on a road lies on the deck.
	var road := MeshBuilder.new()
	road.add_strip(PackedVector2Array([Vector2(-40, 100), Vector2(280, 100)]), 4.0, 0.012)
	var before := 0.0
	for i in range(0, road.vertices.size(), 3):
		before += (road.vertices[i + 1] - road.vertices[i]).cross(road.vertices[i + 2] - road.vertices[i]).y / 2.0
	ground.drape(road, 0, false, true)
	var astray := 0.0
	var after := 0.0
	for i in range(0, road.vertices.size(), 3):
		after += (road.vertices[i + 1] - road.vertices[i]).cross(road.vertices[i + 2] - road.vertices[i]).y / 2.0
		var middle := (road.vertices[i] + road.vertices[i + 1] + road.vertices[i + 2]) / 3.0
		astray = maxf(astray, absf(middle.y - 0.012 - ground.under(Vector2(middle.x, middle.z))))
	check(astray < 0.01 and absf(after - before) < 0.01 * absf(before) and road.uvs.size() == road.vertices.size(), "a road is laid on the deck and on the land before it, all of it (%.4f m off)" % astray)
	var land := MeshBuilder.new()
	land.add_flat(PackedVector2Array([Vector2(100, 90), Vector2(110, 90), Vector2(110, 110), Vector2(100, 110)]), 0.0, Vector2.ZERO, Vector2.ZERO)
	ground.drape(land)
	check(land.vertices[0].y < -10.0, "a lawn under a bridge stays on the ground")
	# Each kind, and what they are made of.
	check(BridgeMaker.kind_of(world, long) == "girder" and BridgeMaker.kind_of(world, int(bridges.find(Vector2(-60, -60)).y)) == "plank", "a long road bridge stands on beams and piers, a footbridge is of wood")
	var kinds := {}
	for key in 40:
		var some := Bridges.new(world)
		kinds[BridgeMaker.kind_of_span({ "footpath": false, "kind": "minor", "key": key }, 50.0)] = true
		kinds[BridgeMaker.kind_of_span({ "footpath": false, "kind": "minor", "key": key }, 10.0)] = true
	check(kinds.has("truss") and kinds.has("girder") and kinds.has("slab") and BridgeMaker.kind_of_span({ "footpath": false, "kind": "motorway", "key": 1 }, 50.0) == "girder", "some longer bridges are steel trusses, short ones slabs, and motorways never trusses")
	var maker := BridgeMaker.new()
	var mid_chunk := WorldMap.chunk_of(Vector2(120, 100))
	maker.build(world, mid_chunk)
	var deck_height := bridges.deck_at(Vector2(120, 100))
	var lowest := INF
	for corner in maker.walls:
		lowest = minf(lowest, corner.y)
	check(maker.builder.vertices.size() > 300 and not maker.decks.is_empty() and lowest < ground.at(Vector2(120, 100)) - 1.0, "its piers stand in the valley, down into the riverbed (%.1f)" % lowest)
	check(maker.rails.size() >= 4 and maker.grounded.all(func(low: bool) -> bool: return not low) and (maker.rails[0][3] as float) > deck_height + 2.0, "and its sides keep people on it, but not out from under it")
	var end_maker := BridgeMaker.new()
	end_maker.build(world, WorldMap.chunk_of(Vector2(4, 100)))
	check(end_maker.grounded.has(true) and not BridgeMaker.barriers_near(world, Rect2(0, 90, 8, 20)).is_empty() and BridgeMaker.barriers_near(world, Rect2(110, 90, 20, 20)).is_empty(), "where the land is close under it, nobody gets under it, and zombies' paths know")
	var truss := BridgeMaker.new()
	truss._world = world
	truss._add_truss(long, mid_chunk)
	check(truss.builder.vertices.size() > 500, "a truss is built of bars (%d corners)" % truss.builder.vertices.size())
	var level_world := await river_world(false)
	check(level_world.bridges.deck_at(Vector2(120, 100)) == 0.0 and level_world.ground.under(Vector2(120, 100)) == 0.0, "on level land a deck is level with it")


## In the game: people walk over bridges and wade streams, and the chunks hold together.
func test_river_town() -> void:
	print("A town with a river")
	var world := await river_world()
	var game := await new_game(7, world)
	var town: Town = game.town
	var player: Player = game.player
	var ground := world.ground
	var deck := world.bridges.deck_at(Vector2(10, 100))
	player.global_position = Vector3(-20, ground.at(Vector2(-20, 100)), 100)
	await town.build_around(Vector2(-20, 100))
	await frames(5)
	var chunk: MapChunk = town.chunks[WorldMap.chunk_of(Vector2(10, 100))]
	check(chunk.get_node_or_null("Bridges") != null and chunk.get_node_or_null("Decks") != null and chunk.get_node_or_null("BridgeRails") != null, "a chunk draws its part of a bridge and makes it solid")
	# Walking east onto the bridge and out over the valley.
	var astray := 0.0
	for i in 600:
		Input.action_press("move_right")
		await physics_frame
		astray = maxf(astray, absf(player.global_position.y - town.height_at(player.global_position)))
	Input.action_release("move_right")
	var at := player.global_position
	check(at.x > 20.0 and absf(at.y - world.bridges.deck_at(Vector2(at.x, at.z))) < 0.01 and at.y > ground.at(Vector2(at.x, at.z)) + 1.0 and astray < 0.01,
			"the player walks out onto the bridge (%.1f m along, %.1f m above the land)" % [at.x, at.y - ground.at(Vector2(at.x, at.z))])
	# Sideways there is no way off it.
	for i in 240:
		Input.action_press("move_down")
		await physics_frame
	Input.action_release("move_down")
	check(absf(player.global_position.z - 100.0) < 9.8 / 2.0 + Bridges.SHOULDER and absf(player.global_position.y - deck) < 1.0, "and cannot step off its side (%.1f m from the middle)" % absf(player.global_position.z - 100.0))
	var space := player.get_world_3d().direct_space_state
	var spot := Vector3(player.global_position.x, 0, 100)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 20.0, spot + Vector3.DOWN * 5.0, Player.HIT_MASK))
	check(not hit.is_empty() and absf(hit.position.y - world.bridges.deck_at(Vector2(spot.x, 100))) < 0.05, "the deck stops bullets")
	# A zombie on the bridge stands on it too.
	var zombie := keep_one_zombie(game)
	zombie.global_position = Vector3(player.global_position.x + 3.0, deck, 100)
	await frames(20)
	check(absf(zombie.global_position.y - world.bridges.deck_at(Vector2(zombie.global_position.x, zombie.global_position.z))) < 0.05, "zombies stand on it too")
	zombie.free()
	# Wading the stream on the plateau.
	var wade := Vector2(-58.67, -50)
	player.global_position = Vector3(wade.x - 6.0, ground.at(wade - Vector2(6, 0)), wade.y)
	await town.build_around(wade)
	await frames(5)
	var stream_chunk: MapChunk = town.chunks[WorldMap.chunk_of(wade)]
	check(stream_chunk.get_node_or_null("Water") != null and stream_chunk.get_node_or_null("Banks") != null, "a chunk draws its water and banks")
	var deepest := INF
	for i in 300:
		Input.action_press("move_right")
		await physics_frame
		deepest = minf(deepest, player.global_position.y - ground.at(Vector2(player.global_position.x, player.global_position.z)))
	Input.action_release("move_right")
	check(player.global_position.x > wade.x + 3.0 and absf(deepest + Waters.STREAM_DROP + Waters.WADE) < 0.05, "the player wades through a stream (%.2f m down) and out the other side" % -deepest)
	var body := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(wade.x, 5, wade.y), Vector3(wade.x, -5, wade.y), Ragdoll.FLOOR_LAYER))
	check(not body.is_empty() and absf(body.position.y - world.waters.bed_at(wade)) < 0.05, "a body that falls in a stream lies on its bed")
	# The river stops people at its bank.
	await town.build_around(Vector2(90, 30))
	player.global_position = Vector3(86, ground.at(Vector2(86, 30)), 30)
	await frames(3)
	for i in 300:
		Input.action_press("move_right")
		await physics_frame
	Input.action_release("move_right")
	check(player.global_position.x < 95.5 and player.global_position.x > 90.0, "the river stops the player at its bank (at %.1f)" % player.global_position.x)
	game.free()

