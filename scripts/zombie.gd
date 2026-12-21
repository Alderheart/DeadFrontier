class_name Zombie
extends CharacterBody3D

signal died

const ATTACK_RANGE := 1.3
const ATTACK_INTERVAL := 0.8

var target: Player
var max_health := 35.0
var speed := 2.5
var damage := 10.0
var health := 0.0
var _cooldown := 0.0

@onready var agent: NavigationAgent3D = $Agent


func _ready() -> void:
	add_to_group("zombies")
	health = max_health


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	if target == null or target.health <= 0.0:
		return
	if global_position.distance_to(target.global_position) <= ATTACK_RANGE:
		if _cooldown <= 0.0:
			_cooldown = ATTACK_INTERVAL
			target.take_damage(damage)
		return

	agent.target_position = target.global_position
	var direction := agent.get_next_path_position() - global_position
	direction.y = 0.0
	if direction.length() < 0.05:
		# No path yet (the navmesh syncs a frame late), so head straight there.
		direction = target.global_position - global_position
		direction.y = 0.0
	velocity = direction.normalized() * speed
	move_and_slide()
	look_at(global_position + direction)


func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health -= amount
	if health <= 0.0:
		died.emit()
		queue_free()
