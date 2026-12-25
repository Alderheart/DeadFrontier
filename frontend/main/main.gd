extends Node3D
## Runs one roguelike run on a real place, with permadeath. Zombies wait about
## the streets and in the buildings, filling in as the map builds around the
## player. Everything random comes from the run's seed, so a seed replays a run
## on the same map.

enum State { PLAYING, DEAD }

## 0 takes the seed of the backend's game, or a random one without a backend.
@export var run_seed := 0
## Latitude and longitude where a run starts. A page address can override it
## with ?lat=...&lon=..., and the admin menu can send the player anywhere.
@export var location := Vector2(36.143413, -82.418815) # Erwin, Tennessee, before the church
## Skips downloading, for tests. Set `world` to use a ready-made world instead.
@export var offline := false
var world: WorldMap

## Where the next run starts, once the admin menu has picked a place.
static var next_place := Vector2.INF
# A restart reuses the world read so far instead of loading it again.
static var _last_world: WorldMap

var rng := RandomNumberGenerator.new()
var state := State.PLAYING
var horde := Horde.new()
var _restarting := false
var started := false
var settings: SettingsMenu
var interactions: InteractionMenu
var full_map: FullMap
var vehicles: Vehicles
var searching: Searching
var sound := GameSound.new()
var admin: AdminMenu
## The backend's game this is, or empty when the player is on their own.
var game_id := ""
## What time of day it is, the same for everyone in the game.
var clock: DayClock
var daylight: Daylight
var first_person := FirstPerson.new()

## The connection to the game server, which runs the zombies, or null for a player on
## their own.
var link: GameLink
## Who the dead player sees, or null.
var _watched: OtherPlayer
## True once everyone in the game is dead, or the player was alone in it.
var _over := false
## Covers the screen until the run starts.
var _loading := LoadingScreen.new()
## What went wrong while loading, to be read once the screen is uncovered.
var _trouble := ""
## True if the player came to a game that was there already, by its address.
var _came_by_link := false

## While the game stands still because the game server is silent.
const WAITING := "Waiting for the connection..."
## How long the start of a run waits for the game server, in seconds. It may have to start,
## but does so while the map loads.
const JOINING_TIME := 10.0
## How long someone who came by a link waits to hear where their friends are, before
## building the streets at the start instead. A game that is running answers at once.
const ASKING_TIME := 3.0
## The longest wait for the browser to prepare shaders, in seconds. Play begins without
## those that take longer, and what they draw shows up later.
const SHADER_TIME := 30.0
## A run that starts this close to a door put there by hand begins looking at it.
const FACE_DOOR_WITHIN := 40.0
## The dead need not wait for the server's word longer than this, in seconds, if there is
## nobody to watch.
const OVER_AFTER := 40.0

signal map_ready

@onready var town: Town = $Town
@onready var player: Player = $Player
@onready var blood: Blood = $Blood
@onready var hud: Hud = $Hud
@onready var touch: TouchControls = $Hud/Touch
@onready var camera_rig: CameraRig = $CameraRig


func _ready() -> void:
	var unlocked := AdminKey.take_from_page()
	get_window().size_changed.connect(_fit_screen)
	touch.touch_mode_changed.connect(_fit_screen.unbind(1))
	touch.style_changed.connect(_fit_screen)
	var minimap := Minimap.new()
	minimap.name = "Minimap"
	minimap.town = town
	minimap.player = player
	hud.add_child(minimap)
	hud.move_child(minimap, 0)
	first_person.town = town
	first_person.player = player
	first_person.rig = camera_rig
	first_person.touch = touch
	first_person.environment = $Environment.environment
	first_person.changed.connect(_fit_screen)
	hud.add_child(first_person)
	hud.move_child(first_person, 0)
	var flash := HitFlash.new()
	hud.add_child(flash)
	hud.move_child(flash, 0)
	player.was_hit.connect(flash.show_hit)
	hud.actions = ActionButtons.new()
	hud.actions.name = "Actions"
	hud.actions.player = player
	hud.add_child(hud.actions)
	touch.blockers.append(hud.actions)
	interactions = InteractionMenu.new()
	interactions.name = "Interactions"
	interactions.opened_changed.connect(_on_interaction_toggled)
	hud.add_child(interactions)
	full_map = FullMap.new()
	full_map.town = town
	full_map.player = player
	full_map.minimap = minimap
	full_map.can_open = _can_open_map
	full_map.opened_changed.connect(_on_map_toggled)
	full_map.back_clicked.connect(first_person.catch_mouse)
	# Only happens with others there, as the game waits otherwise.
	player.was_hit.connect(full_map.close.unbind(1))
	hud.add_child(full_map)
	# After the interactions, so that it still counts the fingers on the screen.
	settings = SettingsMenu.new()
	settings.name = "Settings"
	settings.footsteps_changed.connect(sound.set_footsteps)
	hud.add_child(settings)
	admin = settings.admin
	admin.building.town = town
	admin.info = _admin_info
	admin.go_to.connect(_go_to)
	admin.clear_zombies.connect(_clear_zombies)
	admin.item_picked.connect(_give_item)
	admin.interaction_picked.connect(_try_interaction)
	admin.vehicle_picked.connect(_spawn_vehicle)
	admin.body_picked.connect(player.model.set_body)
	settings.opened_changed.connect(_on_settings_toggled)
	settings.back_clicked.connect(first_person.catch_mouse)
	first_person.mouse_lost.connect(settings.on_mouse_lost)
	hud.inventory.opened_changed.connect(_on_inventory_toggled)
	touch.blockers.append(settings.open_button)
	touch.blockers.append(hud.hotbar)
	touch.blockers.append(touch.sprint_button)
	touch.blockers.append(touch.reload_button)
	touch.blockers.append(touch.aim_button)
	touch.blockers.append(touch.jump_button)
	touch.blockers.append(touch.crouch_button)
	hud.add_child(_loading)
	hud.move_child(_loading, hud.turn_phone.get_index())
	_loading.say("Loading the map...", 0.0)
	_fit_screen()
	first_person.refresh()
	player.set_physics_process(false)
	if not offline:
		# Not waited for: it runs beside the map download, which takes longer.
		var stats := ServedStats.new()
		stats.name = "ServedStats"
		add_child(stats)
		stats.loaded.connect(_use_stats)
		stats.fetch()
	var record := PlayerRecord.new()
	record.name = "PlayerRecord"
	record.player = player
	add_child(record)
	if not offline:
		record.fetch()
	if world == null and not offline:
		world = await _load_world()
	if run_seed == 0:
		run_seed = _random_seed()
	rng.seed = run_seed
	if clock == null:
		clock = DayClock.new(run_seed)
	daylight = Daylight.new()
	daylight.name = "Daylight"
	daylight.clock = clock
	daylight.sun = $Sun
	daylight.sky = $Environment.environment
	daylight.sky_material = first_person.sky_material
	add_child(daylight)
	admin.clock = clock
	admin.hour_picked.connect(_set_hour)
	if world == null:
		world = WorldMap.offline_yard(rng)
		world.begin_run(run_seed)
		town.open(world)
	elif town.world == null:
		world.begin_run(run_seed)
		town.open(world)
	full_map.game_id = game_id
	if not game_id.is_empty():
		link = GameLink.new()
		link.name = "GameLink"
		link.said.connect(hud.show_message)
		link.time_told.connect(daylight.set_hour)
		add_child(link)
		link.open(game_id, player)
	var start := world.start_near(Vector2.ZERO)
	var begins_at := Vector3(start.x, world.ground.under(start), start.y)
	if link and _came_by_link:
		_loading.say("Joining the game...", 0.3)
		# Asked first, so that nobody builds the streets at the start only to leave them.
		if await link.join(ASKING_TIME) and link.begins_at.is_finite():
			begins_at = link.begins_at
			start = Vector2(begins_at.x, begins_at.z)
			await _read_around(start)
	await _build_around(start)
	town.player = player
	player.town = town
	blood.town = town
	blood.player = player
	player.position = begins_at
	player.reset_physics_interpolation()
	hud.set_credit(world.credit)
	camera_rig.global_position = player.position
	camera_rig.town = town
	_loading.say("Preparing the picture...", 0.8)
	await town.warm_up(player.position)
	await record.begin()
	if link and not link.is_open():
		_loading.say("Joining the game...", 0.8)
		if not await link.join(JOINING_TIME):
			_drop_link()
	if link and link.begins_at.is_finite():
		await _begin_at(link.begins_at)
	await _wait_for_shaders()
	await get_tree().physics_frame # until the walls around the player can be felt
	first_person.face_open()
	var door := world.picked_door_near(start, FACE_DOOR_WITHIN)
	if door.is_finite():
		first_person.face(door)
	player.set_physics_process(true)
	player.died.connect(_on_player_died)
	hud.restart_pressed.connect(restart)
	hud.vital_bars.player = player
	hud.gun_panel.player = player
	hud.hotbar.player = player
	hud.inventory.hotbar = hud.hotbar
	hud.inventory.player = player
	vehicles = Vehicles.new()
	vehicles.name = "Vehicles"
	vehicles.player = player
	vehicles.town = town
	vehicles.hud = hud
	vehicles.interactions = interactions
	vehicles.camera_rig = camera_rig
	searching = Searching.new()
	searching.name = "Searching"
	searching.player = player
	searching.town = town
	searching.hud = hud
	searching.vehicles = vehicles
	searching.interactions = interactions
	vehicles.searching = searching
	add_child(searching)
	add_child(vehicles)
	vehicles.begin()
	searching.begin(run_seed)
	add_child(sound)
	sound.begin(player, interactions, vehicles, hud.inventory)
	vehicles.seated_changed.connect(first_person.refresh)
	vehicles.seated_changed.connect(_on_seated)
	player.belongings_replaced.connect(func() -> void:
		hud.hotbar.select(hud.hotbar.selected)
		hud.inventory.refresh())
	horde.spawned.connect(sound.hear_zombie)
	horde.name = "Horde"
	horde.town = town
	horde.run_seed = run_seed
	horde.survivors.append(player)
	horde.place = self
	horde.view_shift = camera_rig.view_shift
	add_child(horde)
	if link:
		play_online()
	horde.begin()
	if not player.touch_mode:
		hud.key_help.show()
		get_tree().create_timer(20.0).timeout.connect(hud.key_help.hide)
	if not _trouble.is_empty():
		hud.show_message(_trouble, 6.0)
	elif unlocked:
		hud.show_message("This device can change buildings now.", 6.0)
	_loading.queue_free()
	started = true
	map_ready.emit()


## The server knows the player, or a friend is somewhere already.
func _begin_at(at: Vector3) -> void:
	var there := Vector2(at.x, at.z)
	if not town.is_built(at):
		await _read_around(there)
		await _build_around(there)
	player.position = at
	player.reset_physics_interpolation()
	camera_rig.global_position = at


## Reads enough for the chunks around a place. False when that fails.
func _read_around(place: Vector2) -> bool:
	return await town.read_around(place, WorldMap.CHUNK_SIZE * 2.5 + WorldMap.CHUNK_MARGIN)


func _build_around(place: Vector2) -> void:
	await town.build_around(place, func(done: float) -> void:
		_loading.say("Building the streets...", 0.3 + 0.5 * done))


## Until the browser has every shader that was drawn with so far, so that nothing is
## missing from the first picture. See web/late_shaders.js.
func _wait_for_shaders() -> void:
	var until := Time.get_ticks_msec() + SHADER_TIME * 1000.0
	var most := 1
	var ready_for := 0
	while ready_for < 2 and Time.get_ticks_msec() < until:
		var left := WarmUp.shaders_waiting()
		most = maxi(most, left)
		ready_for = ready_for + 1 if left == 0 else 0
		_loading.say("Preparing the picture...", 1.0 - 0.2 * left / most)
		await get_tree().process_frame


## From now on the zombies are the game server's.
func play_online() -> void:
	horde.only_bodies = true
	link.others_changed.connect(_on_others_changed)
	link.held.connect(_on_held)
	link.gave_up.connect(_go_alone)
	link.watching.connect(_watch)
	link.ended.connect(_on_everyone_died)
	link.given.connect(_on_given)
	link.friend_fired.connect(sound.shot_at)
	link.friend_struck.connect(sound.blow_at)
	link.came.connect(func(other: OtherPlayer) -> void: _say_of_friends("%s joined you." % other.called))
	link.went.connect(func(other: OtherPlayer) -> void: _say_of_friends("%s left." % other.called))
	vehicles.play_online(link)
	searching.play_online(link)
	link.start(horde)
	settings.can_invite(true)
	if link.found_friends:
		_say_of_friends("You are playing with friends.")


## Not over what a dead player reads.
func _say_of_friends(what: String) -> void:
	if state != State.PLAYING or link.holding:
		return
	if PlayerName.get_own().is_empty():
		what += " Pick a name under the gear, so that they see who you are."
	hud.show_message(what, 6.0)


func _drop_link() -> void:
	link.close()
	link.queue_free()
	link = null
	hud.connection.hide()
	settings.can_invite(false)


## The game server is gone for good, so the zombies are this phone's.
func _go_alone() -> void:
	_drop_link()
	_watch(null)
	horde.take_over()
	vehicles.go_alone()
	searching.go_alone()
	_fit_screen()
	if state == State.DEAD:
		_show_game_over()


func _on_held() -> void:
	if link.holding:
		hud.show_message(WAITING)
	elif state == State.PLAYING and hud.message.text == WAITING:
		hud.show_message("")
	hud.connection.visible = link.unsteady and not link.holding
	_fit_screen()


func _on_others_changed() -> void:
	if _watched and not link.others.values().has(_watched):
		_watch(null)
	_fit_screen()


## Shows what someone else sees, or the player's own surroundings again.
func _watch(other: OtherPlayer) -> void:
	_watched = other
	var seen: Node3D = other if other else player
	town.player = seen
	blood.player = seen
	camera_rig.target = seen
	first_person.refresh()
	hud.get_node("Minimap").player = seen
	if other:
		hud.show_message("You died. You see what %s sees until everyone is dead." % other.called.replace(OtherPlayer.NAMELESS, "a friend"))


## Everyone goes on to the same game. Someone who came once it was over does so at once.
func _on_everyone_died(next: Dictionary) -> void:
	ServedGame.go_on_to(next)
	if state == State.DEAD:
		_show_game_over()
	elif not _restarting:
		_restarting = true
		get_tree().paused = false
		get_tree().reload_current_scene.call_deferred()


func _random_seed() -> int:
	return randi_range(1, 999_999)


## Starts or joins a game and downloads the tiles around its starting place. Null when that fails.
func _load_world() -> WorldMap:
	var place := next_place if next_place.is_finite() else _location_from_page()
	var game := ServedGame.new()
	game.name = "ServedGame"
	add_child(game)
	var served := await game.begin(place)
	if run_seed == 0:
		run_seed = game.run_seed if served else _random_seed()
	# Not from `place`, which is a little off as a Vector2.
	var lat := game.lat if served else float(place.x)
	var lon := game.lon if served else float(place.y)
	game_id = game.id if served else ""
	_came_by_link = game.came_by_link
	if game.missed_link:
		_trouble = "Couldn't reach the game in the link, so this is a new one."
	_loading.say("Loading the map...", 0.1)
	clock = DayClock.new(run_seed, game.age)
	var map := _last_world
	var height := game.ground if served else NAN
	# NAN is how both say that the height is not known, and it never equals itself.
	var same_height := map != null and (map.ground.datum == height or (is_nan(map.ground.datum) and is_nan(height)))
	if map == null or map.lat != lat or map.lon != lon or not same_height or (served and not game.same_map):
		map = WorldMap.new(lat, lon, height)
	map.begin_run(run_seed)
	var loader := MapLoader.new()
	loader.name = "MapLoader"
	add_child(loader)
	town.open(map, loader)
	var ok: bool = await loader.prepare(game.id)
	if ok:
		# Enough for the chunks around wherever the start ends up.
		ok = await _read_around(Vector2.ZERO)
	if not ok:
		loader.queue_free()
		town.loader = null
		game_id = "" # the others are on other streets
		_trouble = "Couldn't load the map, so this is the offline one."
		return null
	_last_world = map
	return map


func _location_from_page() -> Vector2:
	if not OS.has_feature("web"):
		return location
	var lat: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('lat')")
	var lon: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('lon')")
	if lat is String and lon is String and lat.is_valid_float() and lon.is_valid_float():
		return Vector2(lat.to_float(), lon.to_float())
	return location


func _page_has(key: String) -> bool:
	return OS.has_feature("web") and JavaScriptBridge.eval("new URLSearchParams(location.search).has('%s')" % key) == true


## Starts a new run at a place picked in the admin menu.
func _go_to(lat: float, lon: float, _place: String) -> void:
	next_place = Vector2(lat, lon)
	ServedGame.go_on_to({})
	if OS.has_feature("web"):
		# So a page reload comes back to the same place.
		JavaScriptBridge.eval("""(() => {
			const query = new URLSearchParams(location.search);
			query.set('lat', '%.6f');
			query.set('lon', '%.6f');
			history.replaceState(null, '', '?' + query.toString().replace('admin=', 'admin'));
		})()""" % [lat, lon])
	get_tree().paused = false
	_restarting = true
	get_tree().reload_current_scene()


func _clear_zombies() -> void:
	if link:
		link.clear_zombies()
	else:
		horde.clear()


## Changes the time for everyone in the game.
func _set_hour(hour: float) -> void:
	daylight.set_hour(hour)
	if link:
		link.set_hour(hour)


func _give_item(item: Item) -> void:
	if not started:
		admin.say("Wait until the map has loaded.")
		return
	if link:
		link.give(item.id)
	else:
		_say_given(hud.hotbar.give(item))


## The game server gave the player something.
func _on_given(place: Vector3i) -> void:
	if place != Belongings.NOWHERE and place.x < Belongings.WEAPON_SLOTS:
		hud.hotbar.select(place.x)
	_say_given(place)


func _say_given(place: Vector3i) -> void:
	if place == Belongings.NOWHERE:
		admin.say("There is no room for that in what you are wearing.")
		return
	var given := player.belongings.at(place).name
	if Belongings.is_cell(place):
		admin.say("%s is in your %s." % [given, player.items[place.x].name.to_lower()])
	elif place.x < Belongings.WEAPON_SLOTS:
		admin.say("%s is in slot %d, in your hand." % [given, place.x + 1])
	elif place.x < Belongings.HOTBAR_SLOTS:
		admin.say("%s is in slot %d." % [given, place.x + 1])
	else:
		admin.say("You are wearing the %s." % given.to_lower())


## Opens one from the admin menu, about nothing in the world.
func _try_interaction(make: Callable) -> void:
	if not started or state == State.DEAD:
		admin.say("Wait until the map has loaded." if not started else "Not while you are dead.")
		return
	settings.close()
	interactions.open(make.call(), null, player.touch_mode)


## The game goes on, with the player's hands full.
func _on_interaction_toggled(open: bool) -> void:
	_fit_screen()
	_update_touch()
	# What the panel covers, or what cannot be used meanwhile.
	for part: Control in [hud.gun_panel, hud.hotbar, hud.key_help]:
		part.modulate.a = 0.0 if open else 1.0
	settings.open_button.visible = not open


## The sticks are only there while the player can use them.
func _update_touch() -> void:
	touch.enabled = state != State.DEAD and (not player.seated or player.driving) and not interactions.is_open() and not hud.inventory.is_open() and not settings.is_open() and not full_map.is_open()


## In or out of a car, or it has started.
func _on_seated() -> void:
	_update_touch()
	_fit_screen()
	if player.driving and not player.touch_mode:
		hud.show_message("W to drive, S to brake and reverse, A and D to steer", 6.0)


## Puts a locked car near the player, from the admin menu.
func _spawn_vehicle(kind: String) -> void:
	if not started or state == State.DEAD:
		admin.say("Wait until the map has loaded." if not started else "Not while you are dead.")
		return
	var luck := RandomNumberGenerator.new()
	var made := vehicles.spawn(kind, luck)
	admin.say("A locked %s stands near you." % Vehicle.KINDS[kind].to_lower().replace("suv", "SUV") if made else "There is no room for a car near you.")


func _on_inventory_toggled(open: bool) -> void:
	if open:
		full_map.close()
	# Lets go of the sticks, as the game will not see the thumbs leave them.
	_update_touch()
	# The inventory has no background, so these would show through between its slots.
	for part: Control in [hud.get_node("Minimap"), hud.gun_panel, hud.vital_bars, hud.hotbar, hud.get_node("Pointer"), hud.message, hud.key_help, hud.actions]:
		part.modulate.a = 0.0 if open else 1.0
	settings.open_button.visible = not open
	_fit_screen()


func _can_open_map() -> bool:
	return started and state != State.DEAD and not interactions.is_open() and not hud.inventory.is_open() \
			and not hud.turn_phone.visible and not (link != null and link.holding)


func _on_map_toggled(open: bool) -> void:
	if open:
		settings.close()
	settings.open_button.visible = not open
	_update_touch()
	_fit_screen()


func _on_settings_toggled(open: bool) -> void:
	if open:
		hud.inventory.close()
		full_map.close()
	_update_touch()
	_fit_screen()


func _admin_info() -> String:
	if not started:
		return "Loading..."
	var here := Vector2(player.global_position.x, player.global_position.z)
	var at := world.to_lat_lon(here)
	return "At %.5f, %.5f\nChunks built %d\nBuildings known %d\n%d fps" % [
		at.x, at.y, town.chunks.size(), world.buildings.size(), Engine.get_frames_per_second()]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		restart()


func restart() -> void:
	if state == State.DEAD and not _restarting and (link == null or _over):
		_restarting = true
		get_tree().reload_current_scene()


## The game is landscape only. A web page cannot turn an iPhone's screen, so a
## phone held upright pauses the game and asks the player to turn it. A computer
## window may be any shape.
func _fit_screen() -> void:
	var window := get_window()
	var upright := player.touch_mode and window.size.y > window.size.x
	if upright and full_map != null:
		full_map.close()
	var in_menu := upright or (settings != null and settings.is_open()) or hud.inventory.is_open() or (full_map != null and full_map.is_open())
	# With others there, the game goes on around someone in a menu.
	var together := link != null and not link.others.is_empty()
	get_tree().paused = (in_menu and not together) or (link != null and link.holding)
	player.busy = in_menu or (interactions != null and interactions.is_open())
	hud.turn_phone.visible = upright
	camera_rig.place_player(touch.player_at())
	horde.view_shift = camera_rig.view_shift
	if player.touch_mode:
		hud.key_help.hide()


## The backend's stats can arrive once the run is under way.
func _use_stats() -> void:
	player.refresh_gun()
	get_tree().call_group("zombies", "refresh_type")


func _on_player_died() -> void:
	state = State.DEAD
	interactions.close()
	full_map.close()
	vehicles.leave()
	_update_touch()
	if link == null:
		_show_game_over()
		return
	# The server says when everyone is dead, or who to watch until then.
	await get_tree().create_timer(OVER_AFTER, false).timeout
	if _watched == null:
		_show_game_over()


func _show_game_over() -> void:
	if _over:
		return
	_over = true
	ServedGame.leave_page() # until then a reload comes back to watch
	hud.show_message("")
	# Let the body hit the ground first. R restarts at once, for the impatient.
	get_tree().create_timer(PlayerModel.DYING_TIME, false).timeout.connect(hud.show_game_over.bind(run_seed))
