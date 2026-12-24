class_name PartMaker
extends RefCounted
## Draws solid, flat-faced parts of buildings into a chunk's meshes, in a frame of their
## own: `t` along a wall, `s` out of it, and height from the ground. Porch and Steeple are
## made with it, and so can others be: chimneys, awnings, signs.

const WHITE := Color("dcd8cc")
const DARK := Color("1b1d20")

var builder: MeshBuilder
var at: Vector2
var along: Vector2
var out: Vector2
## The floor the parts count as, and the building's number, as walls carry them.
var tag := Vector2.ZERO
var _made := Vector2.ZERO


func _init(into: MeshBuilder, origin: Vector2, facing: Vector2, floor_and_building: Vector2) -> void:
	builder = into
	at = origin
	out = facing
	along = Vector2(-out.y, out.x)
	tag = floor_and_building


## What the parts made next are of.
func use(kind: WallFinishes.Kind, color: Color) -> void:
	_made = Vector2(0.0, kind)
	builder.color = color


func place(t: float, s: float, height: float) -> Vector3:
	var spot := at + along * t + out * s
	return Vector3(spot.x, height, spot.y)


## A flat shape with its corners in order, seen from the side that `from` is not on.
func face(corners: Array[Vector3], from: Vector3) -> void:
	var normal := (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
	if normal.dot(corners[0] - from) < 0.0:
		normal = -normal
	else:
		corners = corners.duplicate()
		corners.reverse() # Godot wants them clockwise
	for i in range(2, corners.size()):
		builder.add_triangle(corners[0], corners[i - 1], corners[i], normal, tag, _made)


## An upright box, or one that leans with `rise`, how much higher its far end is in t.
func box(t: Vector2, s: Vector2, height: Vector2, rise := 0.0) -> void:
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for corner: Vector2 in [Vector2(t.x, s.x), Vector2(t.y, s.x), Vector2(t.y, s.y), Vector2(t.x, s.y)]:
		var up := rise if corner.x == t.y else 0.0
		low.append(place(corner.x, corner.y, height.x + up))
		high.append(place(corner.x, corner.y, height.y + up))
	_close(low, high)


## A solid with `sides` flat sides round a middle, from one radius and height to another.
## A radius reaches to the middle of a side, so four sides make a square twice as wide.
func ring(middle: Vector2, sides: int, radius: Vector2, height: Vector2) -> void:
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for i in sides:
		var way := Vector2.from_angle(TAU * (i + 0.5) / sides) / cos(PI / sides)
		low.append(place(middle.x + way.x * radius.x, middle.y + way.y * radius.x, height.x))
		high.append(place(middle.x + way.x * radius.y, middle.y + way.y * radius.y, height.y))
	_close(low, high)


func _close(low: Array[Vector3], high: Array[Vector3]) -> void:
	var middle := Vector3.ZERO
	for i in low.size():
		middle += (low[i] + high[i]) / (low.size() * 2.0)
	if low[0].y > 0.0:
		face(low, middle)
	face(high, middle)
	for i in low.size():
		var j := (i + 1) % low.size()
		face([low[i], low[j], high[j], high[i]], middle)
