extends Node3D
## Runs one roguelike run on a real place: waves of idle zombies to hunt down, an
## upgrade pick between waves, and permadeath. Everything random comes from `rng`,
## so a seed replays a run on the same map.

const ZOMBIE := preload("res://scenes/zombie.tscn")
## Far enough that zombies do not appear on screen.
const MIN_SPAWN_DISTANCE := 23.0

enum State { FIGHTING, UPGRADING, DEAD }

## 0 picks a random seed.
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
var state := State.FIGHTING
var wave := 0
var kills := 0
var alive := 0
var offers: Array[Dictionary] = []
var _restarting := false
var started := false
var admin: AdminMenu

signal map_ready

@onready var town: Town = $Town
@onready var player: Player = $Player
@onready var hud: Hud = $Hud
@onready var touch: TouchControls = $Hud/Touch


func _ready() -> void:
	get_window().size_changed.connect(_fit_screen)
	touch.touch_mode_changed.connect(_fit_screen.unbind(1))
	var minimap := Minimap.new()
	minimap.name = "Minimap"
	minimap.town = town
	minimap.player = player
	hud.add_child(minimap)
	hud.move_child(minimap, 0)
	admin = AdminMenu.new()
	admin.name = "Admin"
	hud.add_child(admin)
	admin.open_button.visible = true
	admin.info = _admin_info
	admin.go_to.connect(_go_to)
	admin.clear_wave.connect(_clear_wave)
	admin.opened_changed.connect(_fit_screen.unbind(1))
	touch.blockers.append(admin.open_button)
	_fit_screen()
	if run_seed == 0:
		run_seed = randi_range(1, 999_999)
	rng.seed = run_seed
	player.set_physics_process(false)
	if world == null and not offline:
		world = await _load_world()
	if world == null:
		world = WorldMap.offline_yard(rng)
		town.open(world)
	elif town.world == null:
		town.open(world)
	var start := world.start_near(Vector2.ZERO)
	await town.build_around(start)
	town.player = player
	player.position = Vector3(start.x, 0, start.y)
	player.reset_physics_interpolation()
	hud.set_credit(world.credit)
	$CameraRig.global_position = player.position
	player.set_physics_process(true)
	player.health_changed.connect(hud.set_health)
	player.died.connect(_on_player_died)
	hud.upgrade_chosen.connect(choose_upgrade)
	hud.restart_pressed.connect(restart)
	hud.set_health(player.health, player.max_health)
	hud.gun_panel.player = player
	start_wave()
	started = true
	map_ready.emit()


## Downloads the tiles around the starting place. Null when that fails.
func _load_world() -> WorldMap:
	hud.show_message("Loading the map...")
	var place := next_place if next_place.is_finite() else _location_from_page()
	var map := _last_world
	if map == null or map.lat != place.x or map.lon != place.y:
		map = WorldMap.new(place.x, place.y)
	var loader := MapLoader.new()
	loader.name = "MapLoader"
	add_child(loader)
	town.open(map, loader)
	var ok: bool = await loader.prepare()
	if ok:
		# Enough for the chunks around wherever the start ends up.
		ok = await town.read_around(Vector2.ZERO, WorldMap.CHUNK_SIZE * 2.5 + WorldMap.CHUNK_MARGIN)
	if not ok:
		loader.queue_free()
		town.loader = null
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


func _clear_wave() -> void:
	if state != State.FIGHTING:
		return
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		zombie.take_damage(1.0e9)


func _admin_info() -> String:
	if not started:
		return "Loading..."
	var here := Vector2(player.global_position.x, player.global_position.z)
	var at := world.to_lat_lon(here)
	return "At %.5f, %.5f    Chunks built %d    Buildings known %d    %d fps" % [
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
	get_tree().paused = upright or (admin != null and admin.is_open())
	hud.turn_phone.visible = upright
	hud.key_help.visible = not player.touch_mode and wave <= 1


func start_wave() -> void:
	wave += 1
	# Some wait in dark buildings, out of sight.
	var indoors := town.random_indoor_points(rng, 2 + wave, player.position)
	for i in 5 + wave * 3:
		if i < indoors.size():
			_spawn_zombie(indoors[i])
		else:
			_spawn_zombie(town.random_open_point(rng, player.position, MIN_SPAWN_DISTANCE))
	state = State.FIGHTING
	touch.enabled = true
	player.can_fire = true
	hud.key_help.visible = not player.touch_mode and wave == 1
	_update_hud()


func choose_upgrade(index: int) -> void:
	if state != State.UPGRADING or index >= offers.size():
		return
	Upgrades.apply(offers[index].id, player)
	hud.hide_upgrades()
	start_wave()


func _spawn_zombie(at: Vector3) -> void:
	alive += 1
	var zombie: Zombie = ZOMBIE.instantiate()
	zombie.target = player
	zombie.town = town
	zombie.max_health = 30.0 + wave * 5.0
	zombie.speed = minf(rng.randf_range(2.2, 3.2) + wave * 0.1, 5.0) * 0.9
	zombie.position = at
	zombie.died.connect(_on_zombie_died)
	add_child(zombie)
	zombie.reset_physics_interpolation()


func _on_zombie_died() -> void:
	alive -= 1
	kills += 1
	_update_hud()
	if state == State.FIGHTING and alive == 0:
		state = State.UPGRADING
		player.can_fire = false
		touch.enabled = false
		offers = Upgrades.roll(rng, 3)
		hud.show_upgrades(offers)


func _on_player_died() -> void:
	state = State.DEAD
	touch.enabled = false
	hud.show_game_over(wave, kills, run_seed)


func _update_hud() -> void:
	hud.set_status(wave, alive, kills)
