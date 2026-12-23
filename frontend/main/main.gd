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
var horde := Horde.new()
var _restarting := false
var started := false
var settings: SettingsMenu
var interactions: InteractionMenu
var admin: AdminMenu
## The backend's game this is, or empty when the player is on their own.
var game_id := ""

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
	horde.name = "Horde"
	horde.town = town
	horde.run_seed = run_seed
	horde.survivors.append(player)
	horde.place = self
	horde.view_shift = camera_rig.view_shift
	add_child(horde)
	horde.begin()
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
	horde.clear()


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
	touch.enabled = not open and state != State.DEAD
	# What the panel covers, or what cannot be used meanwhile.
	for part: Control in [hud.gun_panel, hud.hotbar, hud.key_help]:
		part.modulate.a = 0.0 if open else 1.0
	settings.open_button.visible = not open


func _on_inventory_toggled(open: bool) -> void:
	# Lets go of the sticks, as the game will not see the thumbs leave them.
	touch.enabled = not open
	# The inventory has no background, so these would show through between its slots.
	for part: Control in [hud.get_node("Minimap"), hud.gun_panel, hud.vital_bars, hud.hotbar, hud.get_node("Pointer"), hud.message, hud.key_help]:
		part.modulate.a = 0.0 if open else 1.0
	settings.open_button.visible = not open
	_fit_screen()


func _on_settings_toggled(open: bool) -> void:
	if open:
		hud.inventory.close()
	# For the same reason as above. The dead have no sticks to get back.
	touch.enabled = not open and state != State.DEAD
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
	horde.view_shift = camera_rig.view_shift
	if player.touch_mode:
		hud.key_help.hide()


## The backend's stats can arrive once the run is under way.
func _use_stats() -> void:
	player.refresh_gun()
	get_tree().call_group("zombies", "refresh_type")


func _on_player_died() -> void:
	state = State.DEAD
	ServedGame.leave_page()
	interactions.close()
	touch.enabled = false
	# Let the body hit the ground first. R restarts at once, for the impatient.
	get_tree().create_timer(PlayerModel.DYING_TIME, false).timeout.connect(hud.show_game_over.bind(run_seed))
