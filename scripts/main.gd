extends Node3D
## Runs one roguelike run: waves of zombies, an upgrade pick between waves,
## and permadeath. Everything random comes from `rng`, so a seed replays a run.

const ZOMBIE := preload("res://scenes/zombie.tscn")
const SPAWN_INTERVAL := 0.6
const MIN_SPAWN_DISTANCE := 11.0

enum State { FIGHTING, UPGRADING, DEAD }

## 0 picks a random seed.
@export var run_seed := 0

var rng := RandomNumberGenerator.new()
var state := State.FIGHTING
var wave := 0
var kills := 0
var alive := 0
var to_spawn := 0
var offers: Array[Dictionary] = []
var _spawn_timer := 0.0

@onready var arena: Arena = $Arena
@onready var player: Player = $Player
@onready var hud: Hud = $Hud


func _ready() -> void:
	if run_seed == 0:
		run_seed = randi_range(1, 999_999)
	rng.seed = run_seed
	arena.generate(rng)
	player.health_changed.connect(hud.set_health)
	player.died.connect(_on_player_died)
	hud.upgrade_chosen.connect(choose_upgrade)
	hud.set_health(player.health, player.max_health)
	start_wave()


func _physics_process(delta: float) -> void:
	if state != State.FIGHTING or to_spawn == 0:
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = SPAWN_INTERVAL
		_spawn_zombie()


func _unhandled_input(event: InputEvent) -> void:
	if state == State.DEAD and event.is_action_pressed("restart"):
		get_tree().reload_current_scene()


func start_wave() -> void:
	wave += 1
	to_spawn = 3 + wave * 3
	_spawn_timer = 1.0
	state = State.FIGHTING
	_update_hud()


func choose_upgrade(index: int) -> void:
	if state != State.UPGRADING or index >= offers.size():
		return
	Upgrades.apply(offers[index].id, player)
	hud.hide_upgrades()
	start_wave()


func _spawn_zombie() -> void:
	to_spawn -= 1
	alive += 1
	var zombie: Zombie = ZOMBIE.instantiate()
	zombie.target = player
	zombie.max_health = 30.0 + wave * 5.0
	zombie.speed = minf(rng.randf_range(2.2, 3.2) + wave * 0.1, 5.0)
	zombie.position = arena.random_edge_point(rng, player.position, MIN_SPAWN_DISTANCE)
	zombie.died.connect(_on_zombie_died)
	add_child(zombie)


func _on_zombie_died() -> void:
	alive -= 1
	kills += 1
	_update_hud()
	if state == State.FIGHTING and alive == 0 and to_spawn == 0:
		state = State.UPGRADING
		offers = Upgrades.roll(rng, 3)
		hud.show_upgrades(offers)


func _on_player_died() -> void:
	state = State.DEAD
	hud.show_game_over(wave, kills, run_seed)


func _update_hud() -> void:
	hud.set_status(wave, alive + to_spawn, kills)
