class_name AimLine
extends MeshInstance3D
## A thin dashed line from the gun to where a shot would land. It shows while the
## aim stick turns the player without firing.

const SHADER := preload("res://guns/aim_line.gdshader")
## In meters: two pixels of the ground's textures.
const WIDTH := 0.1

static var _shape: PlaneMesh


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
