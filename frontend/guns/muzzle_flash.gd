class_name MuzzleFlash
extends MeshInstance3D
## The burst of light at the end of the barrel. It stays with the gun, and grows
## with the gun's power.

const TIME := 0.06
## How far it reaches for a gun of power 1 and one of power 10, in meters.
const SMALLEST := 0.45
const BIGGEST := 1.6
const INNER := Color(1.0, 0.97, 0.8)
const MIDDLE := Color(1.0, 0.8, 0.32)
const OUTER := Color(1.0, 0.5, 0.13)
## Spikes around the long one in the middle.
const SIDE_SPIKES := 5

static var _shape: ArrayMesh
static var _glow: StandardMaterial3D

var _size := 0.0
var _left := 0.0


func _init() -> void:
	if not _shape:
		_shape = _make_shape()
	mesh = _shape
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func size_for(power: float) -> float:
	return remap(clampf(power, 1.0, 10.0), 1.0, 10.0, SMALLEST, BIGGEST)


func flash(at: Vector3, way: Vector3, power: float, times := 1.0) -> void:
	_size = size_for(power) * times
	_left = TIME
	look_at_from_position(at, at + way)
	# Rolled at random, so that no two shots in a row look the same.
	rotate_object_local(Vector3.FORWARD, randf() * TAU)
	scale = Vector3.ONE * _size
	# Or it would slide over from where the last shot left it.
	reset_physics_interpolation()
	show()
	# For the same reasons as in BulletTrail.
	if not get_tree().process_frame.is_connected(_burn):
		get_tree().process_frame.connect(_burn)


func _burn() -> void:
	# Taken off after drawing, so that it shows for a frame on a slow device too.
	if _left <= 0.0:
		hide()
		get_tree().process_frame.disconnect(_burn)
		return
	_left -= get_process_delta_time()


## The unlit material that the flash and the bullet trail share.
static func glow() -> StandardMaterial3D:
	if not _glow:
		_glow = StandardMaterial3D.new()
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.vertex_color_use_as_albedo = true
		_glow.vertex_color_is_srgb = true
		_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glow


## One meter long, pointing ahead from the barrel at the origin.
static func _make_shape() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_spike(tool, Vector3.FORWARD, 1.0, 0.15)
	for i in SIDE_SPIKES:
		var out := Vector3.UP.rotated(Vector3.FORWARD, TAU * i / SIDE_SPIKES)
		# Every other one is shorter, for a ragged edge.
		_add_spike(tool, Vector3.FORWARD + out * 1.1, 0.42 if i % 2 else 0.6, 0.1)
	tool.set_material(glow())
	return tool.commit()


## A four-sided spike in three flat bands of colour, palest at the barrel.
static func _add_spike(tool: SurfaceTool, way: Vector3, length: float, radius: float) -> void:
	way = way.normalized()
	var side := way.cross(Vector3.RIGHT if absf(way.x) < 0.5 else Vector3.UP).normalized()
	# How far along each ring is, how wide, and the colour from there on.
	var rings := [[0.0, 0.5, INNER], [0.3, 1.0, INNER], [0.5, 0.72, MIDDLE], [0.75, 0.36, OUTER], [1.0, 0.0, OUTER]]
	for r in rings.size() - 1:
		tool.set_color(rings[r][2])
		for i in 4:
			var a := side.rotated(way, TAU * i / 4.0) * radius
			var b := side.rotated(way, TAU * (i + 1) / 4.0) * radius
			var near: Vector3 = way * length * rings[r][0]
			var far: Vector3 = way * length * rings[r + 1][0]
			var near_width: float = rings[r][1]
			var far_width: float = rings[r + 1][1]
			for point: Vector3 in [near + a * near_width, far + a * far_width, far + b * far_width,
					near + a * near_width, far + b * far_width, near + b * near_width]:
				tool.add_vertex(point)
