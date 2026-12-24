class_name BulletTrail
extends MeshInstance3D
## A short line that flies from the gun to where a shot landed. It is only for
## show: the shot has already hit by the time this sets off.
##
## Each one is reused for many shots. Building a new mesh for every shot caused
## hitches on phones.

## In meters a second. Far slower than a real bullet, or nobody would see it move.
const SPEED := 90.0
## In meters, from its tip to the end of its tail.
const LENGTH := 2.2
## How thick it is for a gun of power 1 and one of power 10, in meters. Kept close
## together, because no trail should look thick.
const THINNEST := 0.05
const THICKEST := 0.085
const HEAD := Color(1.0, 0.96, 0.78)
const TAIL := Color(1.0, 0.62, 0.2)

static var _shape: ArrayMesh

var _from := Vector3.ZERO
var _to := Vector3.ZERO
## How far the tip has come. It goes on past the target until the tail is in too.
var _flown := 0.0
var _drawn := false


func _init() -> void:
	if not _shape:
		_shape = _make_shape()
	mesh = _shape
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	# It is moved every drawn frame, so physics must not smooth it again.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


static func thickness(power: float) -> float:
	return remap(clampf(power, 1.0, 10.0), 1.0, 10.0, THINNEST, THICKEST)


func fly(from: Vector3, to: Vector3, power: float) -> void:
	if from.distance_to(to) < 0.1:
		return
	_from = from
	_to = to
	# It starts already out of the barrel, so that even a shot at something right
	# in front is seen.
	_flown = LENGTH
	_drawn = false
	look_at_from_position(from, to)
	var thick := thickness(power)
	scale = Vector3(thick, thick, 1.0)
	_place()
	show()
	# Not _process(): see "Trails move on a signal" in docs/decisions.md. This also
	# comes while a menu pauses the game, which stays in view behind it.
	if not get_tree().process_frame.is_connected(_move):
		get_tree().process_frame.connect(_move)


func _move() -> void:
	# The first frame shows it where it starts, however slow the device is.
	if _drawn:
		_flown += SPEED * get_process_delta_time()
	_drawn = true
	if _flown - LENGTH >= _from.distance_to(_to):
		hide()
		get_tree().process_frame.disconnect(_move)
	else:
		_place()


func _place() -> void:
	var way := _from.direction_to(_to)
	var tip := minf(_flown, _from.distance_to(_to))
	var tail := maxf(_flown - LENGTH, 0.0)
	global_position = _from + way * tip
	scale.z = maxf(tip - tail, 0.01)


## One meter long and one thick, with its tip at the origin and its tail running
## back to a point.
static func _make_shape() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3.ZERO
	var end := Vector3(0, 0, 1)
	for i in 4:
		var a := _corner(i)
		var b := _corner(i + 1)
		for point: Array in [[tip, HEAD], [a, HEAD], [b, HEAD], [a, HEAD], [end, TAIL], [b, HEAD]]:
			tool.set_color(point[1])
			tool.add_vertex(point[0])
	tool.set_material(MuzzleFlash.glow())
	return tool.commit()


## The widest part, just behind the tip.
static func _corner(i: int) -> Vector3:
	var side := Vector2.from_angle(TAU * i / 4.0) * 0.5
	return Vector3(side.x, side.y, 0.12)
