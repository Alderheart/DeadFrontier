class_name StandIn
extends Survivor
## A player on the game server: as big as them, where their phone says they are, for
## zombies to go after. Their health is still kept on their phone, so what happens to
## them is passed on.

signal hurt(damage: float)
signal staggered(seconds: float, push: Vector3)

## The player's layer, which zombies do not walk through.
const LAYER := 0b10

var alive := true
## While true nothing hurts them: see GameServer.Guest.is_out_of_touch().
var spared := false


func _init() -> void:
	var shape := CollisionShape3D.new()
	shape.shape = preload("res://player/player_shape.tres")
	shape.position.y = shape.shape.height / 2.0
	add_child(shape)
	collision_layer = LAYER


func is_alive() -> bool:
	return alive


func take_damage(amount: float, _part := "") -> void:
	if not spared:
		hurt.emit(amount)


func stagger(seconds: float, push: Vector3) -> void:
	if not spared:
		staggered.emit(seconds, push)
