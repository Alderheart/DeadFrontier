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
## Latitude and longitude of the map's middle. A page address can override it
## with ?lat=...&lon=...
@export var location := Vector2(40.7945, -80.1365) # Zelienople, Pennsylvania
## Meters from the middle of the map to each edge.
@export var map_half_size := 60.0
## Skips downloading, for tests. Set `map` to use a ready-made map instead.
@export var offline := false
var map: MapData

# A restart reuses the map instead of loading it again.
static var _last_map: MapData
static var _last_place := Vector2.INF

var rng := RandomNumberGenerator.new()
var state := State.FIGHTING
var wave := 0
var kills := 0
var alive := 0
var offers: Array[Dictionary] = []
var _restarting := false
var started := false

signal map_ready

@onready var town: Town = $Town
@onready var player: Player = $Player
@onready var hud: Hud = $Hud
@onready var touch: TouchControls = $Hud/Touch


func _ready() -> void:
	get_window().size_changed.connect(_fit_screen)
	touch.touch_mode_changed.connect(_fit_screen.unbind(1))
	_fit_screen()
	if run_seed == 0:
		run_seed = randi_range(1, 999_999)
	rng.seed = run_seed
	player.set_physics_process(false)
	if map == null and not offline:
		hud.show_message("Loading the map...")
		var loader := MapLoader.new()
		add_child(loader)
		var place := _location_from_page()
		map = _last_map if place == _last_place else await loader.load_area(place.x, place.y, map_half_size)
		if map:
			_last_map = map
			_last_place = place
		loader.queue_free()
		if map == null:
			hud.show_message("Couldn't load the map, so this is the offline one.", 4.0)
		else:
			hud.show_message("")
	if map == null:
		map = MapData.offline(rng)
	town.build(map)
	town.player = player
	player.position = Vector3(map.start.x, 0, map.start.y)
	hud.set_credit(map.credit)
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


func _location_from_page() -> Vector2:
	if not OS.has_feature("web"):
		return location
	var lat: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('lat')")
	var lon: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('lon')")
	if lat is String and lon is String and lat.is_valid_float() and lon.is_valid_float():
		return Vector2(lat.to_float(), lon.to_float())
	return location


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
	get_tree().paused = upright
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
	zombie.max_health = 30.0 + wave * 5.0
	zombie.speed = minf(rng.randf_range(2.2, 3.2) + wave * 0.1, 5.0)
	zombie.position = at
	zombie.died.connect(_on_zombie_died)
	add_child(zombie)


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
