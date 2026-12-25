class_name Loot
## Marks what can be looted, for map/loot.gdshaderinc to highlight in yellow: a light tint,
## and a line along every real edge. The marks are part of the meshes, so a highlight
## costs no draw call of its own.
##
## A mark is how far each corner of a triangle is from that triangle's three sides. The
## shader gets that for every pixel, and draws the line where it is close to one. The first
## two go in UV2, one higher than they are, and the third in the alpha of the vertex color.
## Whatever leaves both alone is not highlighted.

## The longest distance an alpha can hold. The shader has it too.
const FARTHEST := 4.0
## Edges shorter than this get no line, nor do sides thinner than THIN, or handles and
## wires would be yellow all over. In world units.
const SHORT := 0.2
const THIN := 0.07


## The marks for a part as StreetObjects.read_parts() gives it, drawn `size` times as big:
## [uv2s, alphas].
static func marks(part: Array, size := 1.0) -> Array:
	var points: PackedVector3Array = part[0]
	var normals: PackedVector3Array = part[1]
	var sides := {}
	for i in points.size():
		sides.get_or_add(_side(points, i), []).append(i)
	# For the side that starts at each corner: whether it gets a line, and the same side of
	# the other triangle, if any, that makes up one flat face with this one.
	var lined: Array[bool] = []
	var across := PackedInt32Array()
	for i in points.size():
		var length := points[i].distance_to(points[_next(i)]) * size
		across.append(-1)
		for other: int in sides[_side(points, i)]:
			if other / 3 != i / 3 and normals[other].dot(normals[i]) > 0.98:
				across[i] = other
		lined.append(across[i] < 0 and length > SHORT and _from_side(points, i, points[_next(_next(i))]) * size > THIN)
	var uv2s := PackedVector2Array()
	var alphas := PackedFloat32Array()
	for first in range(0, points.size(), 3):
		var from := [-1, -1, -1]
		for k in 3:
			if lined[first + k]:
				from[k] = first + k
			elif across[first + k] >= 0:
				# Where two triangles meet, the longer line of the other one runs on into this one,
				# or it would taper off in the corner.
				var next := _next(across[first + k])
				var longest := 0.0
				for side: int in [next, _next(next)]:
					var length := points[side].distance_to(points[_next(side)])
					if lined[side] and length > longest:
						longest = length
						from[k] = side
		for corner in 3:
			var away := PackedFloat32Array([FARTHEST, FARTHEST, FARTHEST])
			for k in 3:
				if from[k] >= 0:
					away[k] = maxf(0.0, _from_side(points, from[k], points[first + corner]) * size)
			uv2s.append(Vector2(away[0], away[1]) + Vector2.ONE)
			alphas.append(minf(away[2] / FARTHEST, 1.0))
	return [uv2s, alphas]


## How far a point is from the line along the side that starts at a corner.
static func _from_side(points: PackedVector3Array, corner: int, point: Vector3) -> float:
	var along := (points[_next(corner)] - points[corner]).normalized()
	return along.cross(point - points[corner]).length()


## A copy of a mesh with its marks, for things that are drawn on their own.
static func marked(mesh: Mesh) -> ArrayMesh:
	var part := StreetObjects.read_part(mesh)
	var made := marks(part)
	var builder := MeshBuilder.new()
	builder.vertices = part[0]
	builder.normals = part[1]
	builder.uvs = part[2]
	builder.uv2s = made[0]
	for alpha: float in made[1]:
		builder.colors.append(Color(1, 1, 1, alpha))
	return builder.commit()


static func _next(corner: int) -> int:
	return corner - 2 if corner % 3 == 2 else corner + 1


## The side of a triangle that starts at a corner, the same from both of its ends.
static func _side(points: PackedVector3Array, corner: int) -> Array:
	var a := Vector3i((points[corner] * 1000.0).round())
	var b := Vector3i((points[_next(corner)] * 1000.0).round())
	return [a, b] if a < b else [b, a]
