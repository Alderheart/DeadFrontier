extends Node3D
## Follows the target. The child camera holds the fixed isometric angle.

@export var target: Node3D
@export var follow_speed := 8.0


func _process(delta: float) -> void:
	if target:
		global_position = global_position.lerp(target.global_position, 1.0 - exp(-follow_speed * delta))
