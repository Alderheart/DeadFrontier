class_name AimLine
extends MeshInstance3D
## A thin line from the gun to where a shot would land. It shows while the
## aim stick turns the player without firing.
##
## The player's aim jumps: from pixel to pixel of a thumb's movement, and onto a
## zombie with aim assist. The line turns after it smoothly instead, and is there
## within about a tenth of a second.

const SHADER := preload("res://guns/aim_line.gdshader")
## In meters: about one pixel of the ground's textures.
const WIDTH := 0.05
## How quickly it turns to the aim: higher is quicker.
const TURN := 22.0

static var _shape: PlaneMesh

var _yaw := 0.0


func _init() -> void:
	if not _shape:
		# One meter long, running ahead from the origin. Stretched to fit.
		_shape = PlaneMesh.new()
		_shape.size = Vector2.ONE
		_shape.center_offset = Vector3(0, 0, -0.5)
		_shape.material = ShaderMaterial.new()
		_shape.material.shader = SHADER
	mesh = _shape
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true


func _notification(what: int) -> void:
	# The player cannot hide it while the game is paused, and the game stays in
	# view behind the inventory.
	if what == NOTIFICATION_PAUSED:
		hide()


## Turns towards the aim and returns the way the line now points. Call it every
## physics step while aiming, before point().
func turn_to(way: Vector3, delta: float) -> Vector3:
	var wanted := atan2(way.x, way.z)
	_yaw = lerp_angle(_yaw, wanted, 1.0 - exp(-TURN * delta)) if visible else wanted
	return way.rotated(Vector3.UP, angle_difference(wanted, _yaw))


## Call this every physics step while aiming, and hide() when done.
func point(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.1:
		hide()
		return
	look_at_from_position(from, to)
	scale = Vector3(WIDTH, 1.0, length)
	if not visible:
		show()
		# Or it would sweep over from where it was last seen.
		reset_physics_interpolation()
