extends Node3D
## Follows the target. The child camera looks straight north and
## 65 degrees down, so the map's grid lines up with the screen.

@export var target: Node3D
@export var follow_speed := 8.0


func _ready() -> void:
	# Moved every drawn frame here, so physics must not smooth it again.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	if target:
		# The player moves 60 times a second, but screens can draw faster. Follow
		# where it is drawn this frame, not where physics last left it, or it
		# shakes against the background and looks blurry.
		var at := target.get_global_transform_interpolated().origin
		global_position = global_position.lerp(at, 1.0 - exp(-follow_speed * delta))
