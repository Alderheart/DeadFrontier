class_name CameraRig
extends Node3D
## Follows the target. The child camera looks straight north and
## 65 degrees down, so the map's grid lines up with the screen.

@export var target: Node3D
@export var follow_speed := 8.0

## How far left of the player the middle of the view is, in meters.
var view_shift := 0.0

@onready var camera: Camera3D = $Camera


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


## Draws the player part of the way across the screen, from 0 at the left edge to
## 1 at the right. This slides the picture and leaves the camera above the player.
## Moving the camera aside would make walking north drift sideways on screen.
func place_player(across: float) -> void:
	var screen := Vector2(get_window().size)
	var shift := (across - 0.5) * 2.0 # from the middle, in half screens
	var half_height := tan(deg_to_rad(camera.fov) / 2.0)
	var half_width := half_height * screen.x / maxf(screen.y, 1.0)
	view_shift = shift * half_width * camera.position.length()
	if is_zero_approx(shift):
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		return
	camera.projection = Camera3D.PROJECTION_FRUSTUM
	camera.size = half_height * 2.0 * camera.near
	camera.frustum_offset = Vector2(-shift * half_width * camera.near, 0)
