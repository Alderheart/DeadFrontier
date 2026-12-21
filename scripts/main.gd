extends Node3D
## Runs one roguelike run: waves of idle zombies to hunt down, an upgrade pick between waves,
## and permadeath. Everything random comes from `rng`, so a seed replays a run.

const ZOMBIE := preload("res://scenes/zombie.tscn")
## Far enough that zombies do not appear on screen.
const MIN_SPAWN_DISTANCE := 17.0

enum State { FIGHTING, UPGRADING, DEAD }

## 0 picks a random seed.
@export var run_seed := 0

var rng := RandomNumberGenerator.new()
var state := State.FIGHTING
var wave := 0
var kills := 0
var alive := 0
var offers: Array[Dictionary] = []
var _restarting := false

@onready var arena: Arena = $Arena
@onready var player: Player = $Player
@onready var hud: Hud = $Hud
@onready var touch: TouchControls = $Hud/Touch
@onready var camera: Camera3D = $CameraRig/Camera


func _ready() -> void:
	get_window().size_changed.connect(_fit_screen)
	touch.touch_mode_changed.connect(_fit_screen.unbind(1))
	_fit_screen()
	if run_seed == 0:
		run_seed = randi_range(1, 999_999)
	rng.seed = run_seed
	arena.generate(rng)
	arena.house.player = player
	player.health_changed.connect(hud.set_health)
	player.died.connect(_on_player_died)
	hud.upgrade_chosen.connect(choose_upgrade)
	hud.restart_pressed.connect(restart)
	hud.set_health(player.health, player.max_health)
	hud.gun_panel.player = player
	start_wave()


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
	# Some wait in the dark house, unless the player is there to see them appear.
	var indoors: Array[Vector3] = []
	if not arena.house.contains(player.position, 1.0):
		indoors = arena.house.shuffled_cells(rng).slice(0, 2 + wave)
	for i in 5 + wave * 3:
		if i < indoors.size():
			_spawn_zombie(indoors[i])
		else:
			_spawn_zombie(arena.random_open_point(rng, player.position, MIN_SPAWN_DISTANCE))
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
