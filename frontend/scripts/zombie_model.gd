class_name ZombieModel
extends Node3D
## Animates a zombie's body. A VisibleOnScreenEnabler3D in the scene stops this
## while it is off screen, so a full map of zombies costs a phone little.

## How far one loop of the walk carries the body, in meters. The feet are
## planted for 0.52 of the loop and pass over 0.7 m, drawn 1.1 times life size.
const WALK_LENGTH := 0.7 / 0.52 * 1.1
const BLEND_TIME := 0.2

@onready var _player: AnimationPlayer = $Model/AnimationPlayer


func _ready() -> void:
	_player.play("idle")
	# So that a crowd does not sway in step.
	_player.seek(randf() * _player.current_animation_length)


func idle() -> void:
	_play("idle", 1.0)


func walk(speed: float) -> void:
	_play("walk", speed / WALK_LENGTH)


func is_walking() -> bool:
	return _player.assigned_animation == "walk"


func attack() -> void:
	_play("attack", 1.0)


func _play(clip: String, pace: float) -> void:
	if _player.assigned_animation != clip:
		_player.play(clip, BLEND_TIME)
	_player.speed_scale = pace
