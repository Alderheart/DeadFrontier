extends Node3D
## Runs one roguelike run on a real place, with permadeath. Zombies wait about
## the streets and in the buildings, filling in as the map builds around the
## player. Everything random comes from the run's seed, so a seed replays a run
## on the same map.

const ZOMBIE := preload("res://zombies/zombie.tscn")
## From the middle of the view. Far enough to be past the corners of a wide phone.
const MIN_SPAWN_DISTANCE := 26.0
## Indoors they are out of sight, so they may be closer.
const MIN_INDOOR_DISTANCE := 10.0
## Zombies waiting in each built chunk, outdoors, on average. The part after the
## point is the chance of one more.
const OUTDOOR_ZOMBIES := 1.65
## The chance that each floor of a building with a door has a zombie on it.
const INDOOR_CHANCE := 0.44
## No more than this many at once, so a phone keeps up.
const MAX_ZOMBIES := 50

enum State { PLAYING, DEAD }

## 0 takes the seed of the backend's game, or a random one without a backend.
@export var run_seed := 0
## Latitude and longitude where a run starts. A page address can override it
## with ?lat=...&lon=..., and the admin menu can send the player anywhere.
@export var location := Vector2(40.7945, -80.1365) # Zelienople, Pennsylvania
## Skips downloading, for tests. Set `world` to use a ready-made world instead.
@export var offline := false
var world: WorldMap

## Where the next run starts, once the admin menu has picked a place.
static var next_place := Vector2.INF
# A restart reuses the world read so far instead of loading it again.
static var _last_world: WorldMap

var rng := RandomNumberGenerator.new()
var state := State.PLAYING
## Chunks that have had their zombies put in. Leaving a chunk empties it, so
## coming back finds it filled again.
var populated := {}
## Places of dead zombies that got up. They are not found lying there again.
var risen := {}
var _restarting := false
var started := false
var settings: SettingsMenu
var interactions: InteractionMenu
var vehicles: Vehicles
var admin: AdminMenu
## The backend's game this is, or empty when the player is on their own.
var game_id := ""
## What time of day it is, the same for everyone in the game.
var clock: DayClock
var daylight: Daylight

signal map_ready

@onready var town: Town = $Town
@onready var player: Player = $Player
@onready var blood: Blood = $Blood
@onready var hud: Hud = $Hud
@onready var touch: TouchControls = $Hud/Touch
@onready var camera_rig: CameraRig = $CameraRig


func _ready() -> void:
	get_window().size_changed.connect(_fit_screen)
	touch.touch_mode_changed.connect(_fit_screen.unbind(1))
	touch.style_changed.connect(_fit_screen)
	var minimap := Minimap.new()
	minimap.name = "Minimap"
	minimap.town = town
	minimap.player = player
	hud.add_child(minimap)
	hud.move_child(minimap, 0)
	hud.actions = ActionButtons.new()
	hud.actions.name = "Actions"
	hud.actions.player = player
	hud.add_child(hud.actions)
	touch.blockers.append(hud.actions)
	interactions = InteractionMenu.new()
	interactions.name = "Interactions"
	interactions.opened_changed.connect(_on_interaction_toggled)
	hud.add_child(interactions)
	# After the interactions, so that it still counts the fingers on the screen.
	settings = SettingsMenu.new()
	settings.name = "Settings"
	hud.add_child(settings)
	admin = settings.admin
	admin.info = _admin_info
	admin.go_to.connect(_go_to)
	admin.clear_zombies.connect(_clear_zombies)
	admin.item_picked.connect(_give_item)
	admin.interaction_picked.connect(_try_interaction)
	admin.vehicle_picked.connect(_spawn_vehicle)
	admin.body_picked.connect(player.model.set_body)
	settings.touch_style_picked.connect(touch.set_style)
	settings.resized_sidebars.connect(_fit_screen)
	settings.opened_changed.connect(_on_settings_toggled)
	hud.inventory.opened_changed.connect(_on_inventory_toggled)
	touch.blockers.append(settings.open_button)
	touch.blockers.append(hud.hotbar)
	touch.blockers.append(touch.sprint_button)
	_fit_screen()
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
	add_child(daylight)
	admin.clock = clock
	admin.hour_picked.connect(daylight.set_hour)
	if world == null:
		world = WorldMap.offline_yard(rng)
		world.begin_run(run_seed)
		town.open(world)
	elif town.world == null:
		world.begin_run(run_seed)
		town.open(world)
	var start := world.start_near(Vector2.ZERO)
	await town.build_around(start)
	town.player = player
	player.town = town
	blood.town = town
	blood.player = player
	player.position = Vector3(start.x, 0, start.y)
	player.reset_physics_interpolation()
	hud.set_credit(world.credit)
	camera_rig.global_position = player.position
	camera_rig.town = town
	await record.begin()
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
	add_child(vehicles)
	vehicles.begin()
	vehicles.seated_changed.connect(_update_touch)
	town.chunk_built.connect(_populate)
	town.chunk_freed.connect(_empty)
	var built: Array = town.chunks.keys()
	built.sort()
	for chunk: Vector2i in built:
		_populate(chunk)
	if not player.touch_mode:
		hud.key_help.show()
		get_tree().create_timer(20.0).timeout.connect(hud.key_help.hide)
	started = true
	if not game_id.is_empty():
		var link := GameLink.new()
		link.name = "GameLink"
		link.said.connect(hud.show_message)
		add_child(link)
		link.open(game_id, player)
	map_ready.emit()


func _random_seed() -> int:
	return randi_range(1, 999_999)


## Starts or joins a game and downloads the tiles around its starting place. Null when that fails.
func _load_world() -> WorldMap:
	hud.show_message("Loading the map...")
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
	clock = DayClock.new(run_seed, game.age)
	var map := _last_world
	if map == null or map.lat != lat or map.lon != lon or (served and not game.same_map):
		map = WorldMap.new(lat, lon)
	map.begin_run(run_seed)
	var loader := MapLoader.new()
	loader.name = "MapLoader"
	add_child(loader)
	town.open(map, loader)
	var ok: bool = await loader.prepare(game.id)
	if ok:
		# Enough for the chunks around wherever the start ends up.
		ok = await town.read_around(Vector2.ZERO, WorldMap.CHUNK_SIZE * 2.5 + WorldMap.CHUNK_MARGIN)
	if not ok:
		loader.queue_free()
		town.loader = null
		game_id = "" # the others are on other streets
		hud.show_message("Couldn't load the map, so this is the offline one.", 4.0)
		return null
	_last_world = map
	hud.show_message("")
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
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		# Without bodies, since dozens falling at once would stall a phone.
		zombie.queue_free()
	# Those that would have got up are now as dead as the rest.
	for corpse: Corpse in get_tree().get_nodes_in_group("corpses"):
		corpse.rises = false
		corpse.set_physics_process(false)


func _give_item(item: Item) -> void:
	if not started:
		admin.say("Wait until the map has loaded.")
		return
	var place := hud.hotbar.give(item)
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
	player.busy = open
	_update_touch()
	# What the panel covers, or what cannot be used meanwhile.
	for part: Control in [hud.gun_panel, hud.hotbar, hud.key_help]:
		part.modulate.a = 0.0 if open else 1.0
	settings.open_button.visible = not open


## The sticks are only there while the player can use them.
func _update_touch() -> void:
	touch.enabled = state != State.DEAD and not player.is_occupied() and not hud.inventory.is_open() and not settings.is_open()


## Puts a locked car near the player, from the admin menu.
func _spawn_vehicle(kind: String) -> void:
	if not started or state == State.DEAD:
		admin.say("Wait until the map has loaded." if not started else "Not while you are dead.")
		return
	var luck := RandomNumberGenerator.new()
	var made := vehicles.spawn(kind, luck)
	admin.say("A locked %s stands near you." % Vehicle.KINDS[kind].to_lower().replace("suv", "SUV") if made else "There is no room for a car near you.")


func _on_inventory_toggled(open: bool) -> void:
	# Lets go of the sticks, as the game will not see the thumbs leave them.
	_update_touch()
	# The inventory has no background, so these would show through between its slots.
	for part: Control in [hud.get_node("Minimap"), hud.gun_panel, hud.vital_bars, hud.hotbar, hud.get_node("Pointer"), hud.message, hud.key_help, hud.actions]:
		part.modulate.a = 0.0 if open else 1.0
	settings.open_button.visible = not open
	_fit_screen()


func _on_settings_toggled(open: bool) -> void:
	if open:
		hud.inventory.close()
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
	if state == State.DEAD and not _restarting:
		_restarting = true
		get_tree().reload_current_scene()


## The game is landscape only. A web page cannot turn an iPhone's screen, so a
## phone held upright pauses the game and asks the player to turn it. A computer
## window may be any shape.
func _fit_screen() -> void:
	var window := get_window()
	var upright := player.touch_mode and window.size.y > window.size.x
	get_tree().paused = upright or (settings != null and settings.is_open()) or hud.inventory.is_open()
	hud.turn_phone.visible = upright
	# In the middle of what the sidebars leave free.
	var free := 1.0 - settings.covered() / touch.size.x if settings else 1.0
	camera_rig.place_player(touch.player_at() * free)
	if player.touch_mode:
		hud.key_help.hide()


## Puts zombies in a newly built chunk: a few outdoors, out of the player's
## sight, and some waiting in dark buildings.
func _populate(chunk: Vector2i) -> void:
	if populated.has(chunk) or state == State.DEAD:
		return
	populated[chunk] = true
	var chunk_rng := RandomNumberGenerator.new()
	chunk_rng.seed = hash([run_seed, chunk])
	var spots: Array[Vector3] = []
	var outdoors := int(OUTDOOR_ZOMBIES) + int(chunk_rng.randf() < fmod(OUTDOOR_ZOMBIES, 1.0))
	for attempt in outdoors * 6:
		var spot := town.open_point_in(chunk_rng, chunk)
		if spot.is_finite() and _out_of_view(spot):
			spots.append(spot)
			if spots.size() == outdoors:
				break
	for id in world.buildings_in(chunk):
		if world.owners[id] != chunk or not world.has_door(id) or town.contains(id, player.global_position, 2.0):
			continue
		var plan := world.plan_of(id)
		for level in plan.levels.size() if plan else 1:
			if chunk_rng.randf() >= INDOOR_CHANCE:
				continue
			var spot := town.point_inside(chunk_rng, id, level)
			if spot.is_finite() and spot.distance_to(player.global_position) >= MIN_INDOOR_DISTANCE:
				spots.append(spot)
	var room := MAX_ZOMBIES - get_tree().get_nodes_in_group("zombies").size()
	for spot in spots.slice(0, maxi(room, 0)):
		_spawn_zombie(spot, chunk_rng)
	for place in CorpsePlaces.in_chunk(town, chunk):
		_lay_corpse(place)


## Puts a dead zombie at one of CorpsePlaces, and decides whether it can get up.
func _lay_corpse(place: Dictionary) -> void:
	if risen.has(place.place):
		return
	var corpse := Corpse.new()
	corpse.place = place.place
	corpse.clip = place.clip
	corpse.position = Vector3(place.at.x, place.level * HousePlan.FLOOR_HEIGHT, place.at.y)
	corpse.rotation.y = place.turn
	corpse.target = player
	var fate: RandomNumberGenerator = place.luck
	corpse.kind = Zombie.random_kind(fate)
	# Never right where the run starts, before the player has looked around.
	corpse.rises = fate.randf() < Corpse.RISE_CHANCE and corpse.position.distance_to(player.global_position) > MIN_INDOOR_DISTANCE
	corpse.wake_range = fate.randf_range(Corpse.WAKE_RANGE.x, Corpse.WAKE_RANGE.y)
	corpse.wake_delay = fate.randf_range(Corpse.WAKE_DELAY.x, Corpse.WAKE_DELAY.y)
	corpse.woke.connect(_raise)
	corpse.visible = town.shows(corpse.position)
	add_child(corpse)


## Swaps a corpse for a zombie in the same pose, which gets up.
func _raise(corpse: Corpse) -> void:
	risen[corpse.place] = true
	var fate := PlaceSeed.rng([run_seed, corpse.place], "risen")
	_spawn_zombie(corpse.position, fate, corpse)
	corpse.queue_free()
	corpse.hide()


## True when a spot outdoors is too far away to be on screen. The player is not
## always drawn in the middle, so it also measures from the middle of the view.
func _out_of_view(spot: Vector3) -> bool:
	var middle := player.global_position + Vector3.LEFT * camera_rig.view_shift
	return minf(spot.distance_to(player.global_position), spot.distance_to(middle)) >= MIN_SPAWN_DISTANCE


## Takes away the zombies in a chunk left behind. Chasing ones follow on.
func _empty(chunk: Vector2i) -> void:
	populated.erase(chunk)
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		if zombie.state != Zombie.State.CHASING and WorldMap.chunk_of(Vector2(zombie.global_position.x, zombie.global_position.z)) == chunk:
			zombie.queue_free()
	for corpse: Corpse in get_tree().get_nodes_in_group("corpses"):
		if WorldMap.chunk_of(Vector2(corpse.position.x, corpse.position.z)) == chunk:
			corpse.queue_free()


## The backend's stats can arrive once the run is under way.
func _use_stats() -> void:
	player.refresh_gun()
	get_tree().call_group("zombies", "refresh_type")


## Of a kind of its own, or getting up as `corpse` if given.
func _spawn_zombie(at: Vector3, from: RandomNumberGenerator, corpse: Corpse = null) -> void:
	var zombie: Zombie = ZOMBIE.instantiate()
	zombie.target = player
	zombie.town = town
	zombie.pace = from.randf_range(-1.0, 1.0)
	zombie.kind = Zombie.random_kind(from)
	zombie.walk = from.randi() % ZombieModel.WALKS.size()
	zombie.run_luck = from.randf()
	if corpse:
		zombie.kind = corpse.kind
		zombie.rises_with = corpse.clip
		zombie.rises_facing = corpse.rotation.y
	zombie.position = at
	# From the first frame, or it would be seen for a moment in a closed building.
	zombie.visible = town.shows(at)
	add_child(zombie)
	zombie.reset_physics_interpolation()


func _on_player_died() -> void:
	state = State.DEAD
	ServedGame.leave_page()
	interactions.close()
	vehicles.leave()
	_update_touch()
	# Let the body hit the ground first. R restarts at once, for the impatient.
	get_tree().create_timer(PlayerModel.DYING_TIME, false).timeout.connect(hud.show_game_over.bind(run_seed))
