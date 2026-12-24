class_name SwingTrail
extends MeshInstance3D
## The pale streak a melee weapon leaves through the air as it strikes. On a
## friend the weapon itself is only a few pixels, and this is what shows the swing.
## It is only for show.

## Seconds until a point of the streak has faded to nothing.
const TIME := 0.11
## How wide it is at the weapon, in meters. It narrows to a point behind.
const WIDTH := 0.16
const HEAD := Color(0.97, 0.97, 0.92)
const TAIL := Color(0.72, 0.76, 0.76)

## Where the end of the weapon is. The streak follows it.
var tip: Node3D
## How many times WIDTH it is. Less from up close, or it would hide the weapon.
var breadth := 1.0
## True while the weapon strikes.
var striking := false
## [where the tip was, which way the weapon pointed, how long ago in seconds], newest last.
var _points := []
var _shape := ImmediateMesh.new()


func _init() -> void:
	mesh = _shape
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Its points are places in the world, set every drawn frame.
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	for point: Array in _points:
		point[2] += delta
	_points = _points.filter(func(p: Array) -> bool: return p[2] < TIME)
	if striking:
		var at := tip.get_global_transform_interpolated()
		_points.append([at.origin, -at.basis.z.normalized(), 0.0])
	_shape.clear_surfaces()
	if _points.size() < 2:
		return
	_shape.surface_begin(Mesh.PRIMITIVE_TRIANGLES, MuzzleFlash.glow())
	for i in range(1, _points.size()):
		var a := _edges(_points[i - 1])
		var b := _edges(_points[i])
		for corner: Array in [[a, 0], [b, 0], [b, 1], [a, 0], [b, 1], [a, 1]]:
			_shape.surface_set_color(corner[0][2])
			_shape.surface_add_vertex(corner[0][corner[1]])
	_shape.surface_end()


## The two sides of the streak at a point, and then its color.
func _edges(point: Array) -> Array:
	var left: float = 1.0 - point[2] / TIME
	var side: Vector3 = point[1] * WIDTH * breadth / 2.0 * left
	return [point[0] - side, point[0] + side, TAIL.lerp(HEAD, left)]
