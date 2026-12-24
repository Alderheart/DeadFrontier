class_name MeshBuilder
extends RefCounted
## Collects triangles for one big mesh, so a phone draws many pieces at once.

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var uv2s := PackedVector2Array()
## The colour given to new triangles.
var color := Color.WHITE


func add_triangle(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, uv: Vector2, uv2: Vector2) -> void:
	vertices.append_array([a, b, c])
	for i in 3:
		normals.append(normal)
		colors.append(color)
		uvs.append(uv)
		uv2s.append(uv2)


## A triangle with its own UV at each corner.
func add_triangle_uvs(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	vertices.append_array([a, b, c])
	uvs.append_array([ua, ub, uc])
	for i in 3:
		normals.append(normal)
		colors.append(color)
		uv2s.append(Vector2.ZERO)


## A strip along a line on the ground, with rounded joints. UV.x runs from -1 to
## 1 across it and UV.y holds its half width, for shaders that soften its sides. With
## `even` they are told it is so wide that they leave the sides alone, and its joints
## are rounder, to fit a curb.
func add_strip(points: PackedVector2Array, half_width: float, height: float, even := false) -> void:
	var told := 1000.0 if even else half_width
	var corners := 20 if even else 10
	var at := func(p: Vector2) -> Vector3: return Vector3(p.x, height, p.y)
	for i in points.size():
		var middle := points[i]
		for k in corners:
			var p := middle + Vector2.from_angle(TAU * k / corners) * half_width
			var q := middle + Vector2.from_angle(TAU * (k + 1) / corners) * half_width
			add_triangle_uvs(at.call(middle), at.call(q), at.call(p), Vector3.UP, Vector2(0, told), Vector2(1, told), Vector2(1, told))
		if i > 0:
			var a := points[i - 1]
			var side := (middle - a).orthogonal().normalized() * half_width
			var left := Vector2(-1, told)
			var right := Vector2(1, told)
			add_triangle_uvs(at.call(a - side), at.call(middle - side), at.call(middle + side), Vector3.UP, left, left, right)
			add_triangle_uvs(at.call(a - side), at.call(middle + side), at.call(a + side), Vector3.UP, left, right, right)


## A path on the ground with mitred bends, for textures that follow it. UV.x
## runs from -1 to 1 across it and UV.y holds its half width; UV2.x is the
## distance along it and UV2.y is `tag`, the same for the whole path.
func add_path(line: PackedVector2Array, half_width: float, height: float, tag: float) -> void:
	if line.size() < 2:
		return
	# A step much shorter than the path is wide would smear its texture over the
	# whole bend. Both ends stay, since other paths meet them.
	var points := PackedVector2Array([line[0]])
	for i in range(1, line.size() - 1):
		if minf(line[i].distance_to(points[-1]), line[i].distance_to(line[-1])) > half_width * 0.6:
			points.append(line[i])
	points.append(line[-1])
	var count := points.size()
	var lefts := PackedVector2Array()
	var rights := PackedVector2Array()
	var alongs := PackedFloat32Array()
	var along := 0.0
	for i in count:
		if i > 0:
			along += points[i].distance_to(points[i - 1])
		var before := (points[i] - points[maxi(i - 1, 0)]).normalized()
		var after := (points[mini(i + 1, count - 1)] - points[i]).normalized()
		if i == 0:
			before = after
		if i == count - 1:
			after = before
		var side := (before + after).orthogonal().normalized()
		if side == Vector2.ZERO:
			side = before.orthogonal()
		# Pushed out at a bend so the sides stay parallel, up to a limit for sharp ones.
		var stretch := minf(1.0 / maxf(side.dot(before.orthogonal()), 0.01), 2.0)
		var left_at := points[i] - side * half_width * stretch
		var right_at := points[i] + side * half_width * stretch
		# The inside of a sharp bend can run backwards, folding the path over
		# itself. It waits at the corner instead.
		if i > 0 and (left_at - lefts[i - 1]).dot(before) < 0.0:
			left_at = lefts[i - 1]
		if i > 0 and (right_at - rights[i - 1]).dot(before) < 0.0:
			right_at = rights[i - 1]
		lefts.append(left_at)
		rights.append(right_at)
		alongs.append(along)
	var left := Vector2(-1, half_width)
	var right := Vector2(1, half_width)
	var at := func(p: Vector2) -> Vector3: return Vector3(p.x, height, p.y)
	for i in range(1, count):
		var t0 := Vector2(alongs[i - 1], tag)
		var t1 := Vector2(alongs[i], tag)
		_add_textured(at.call(lefts[i - 1]), at.call(lefts[i]), at.call(rights[i]), [left, left, right], [t0, t1, t1])
		_add_textured(at.call(lefts[i - 1]), at.call(rights[i]), at.call(rights[i - 1]), [left, right, right], [t0, t1, t0])


func _add_textured(a: Vector3, b: Vector3, c: Vector3, uv: Array, uv2: Array) -> void:
	vertices.append_array([a, b, c])
	for i in 3:
		normals.append(Vector3.UP)
		colors.append(color)
		uvs.append(uv[i])
		uv2s.append(uv2[i])


func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, uv: Vector2, uv2: Vector2) -> void:
	add_triangle(a, b, c, normal, uv, uv2)
	add_triangle(a, c, d, normal, uv, uv2)


## A flat shape lying on the ground at `height`.
func add_flat(outline: PackedVector2Array, height: float, uv: Vector2, uv2: Vector2) -> void:
	var triangles := Geometry2D.triangulate_polygon(outline)
	for i in range(0, triangles.size(), 3):
		var a := outline[triangles[i]]
		var b := outline[triangles[i + 1]]
		var c := outline[triangles[i + 2]]
		add_triangle(Vector3(a.x, height, a.y), Vector3(b.x, height, b.y), Vector3(c.x, height, c.y), Vector3.UP, uv, uv2)


## A flat shape on the ground with its own UVs at each corner. Its triangles face
## down as those of add_strip() do, and the materials of roads light both the same.
func add_flat_textured(outline: PackedVector2Array, height: float, corner_uvs: PackedVector2Array, corner_uv2s: PackedVector2Array) -> void:
	var triangles := Geometry2D.triangulate_polygon(outline)
	triangles.reverse()
	for i in triangles:
		vertices.append(Vector3(outline[i].x, height, outline[i].y))
		normals.append(Vector3.UP)
		colors.append(color)
		uvs.append(corner_uvs[i])
		uv2s.append(corner_uv2s[i])


## Upright sides all round an outline, with normals that face out of it.
func add_sides(outline: PackedVector2Array, height: float, uv: Vector2) -> void:
	var out := -1.0 if Geometry2D.is_polygon_clockwise(outline) else 1.0
	for i in outline.size():
		var a := outline[i - 1]
		var b := outline[i]
		var side := (b - a).orthogonal().normalized() * out
		add_quad(Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, height, b.y), Vector3(a.x, height, a.y), Vector3(side.x, 0, side.y), uv, Vector2.ZERO)


## A box standing on the line from a to b.
func add_box(a: Vector2, b: Vector2, bottom: float, top: float, thickness: float, uv: Vector2, uv2: Vector2) -> void:
	var along := (b - a).normalized()
	var side := along.orthogonal() * thickness / 2.0
	add_block([a + side, b + side, b - side, a - side], bottom, top, uv, uv2)


## Four corners on the ground, in order, raised into a solid. The first two are
## one long side. Ends that meet another block are best left open: a closed one
## shows as specks along the joint.
func add_block(corners: PackedVector2Array, bottom: float, top: float, uv: Vector2, uv2: Vector2, open_start := false, open_end := false) -> void:
	var along := (corners[1] - corners[0]).normalized()
	var side := along.orthogonal()
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for c: Vector2 in corners:
		low.append(Vector3(c.x, bottom, c.y))
		high.append(Vector3(c.x, top, c.y))
	add_quad(high[0], high[1], high[2], high[3], Vector3.UP, uv, uv2)
	var outward := [Vector3(side.x, 0, side.y), Vector3(along.x, 0, along.y), Vector3(-side.x, 0, -side.y), Vector3(-along.x, 0, -along.y)]
	for i in 4:
		if i == 1 and open_end or i == 3 and open_start:
			continue
		var j := (i + 1) % 4
		add_quad(low[i], low[j], high[j], high[i], outward[i].normalized(), uv, uv2)
	if bottom > 0.0:
		add_quad(low[3], low[2], low[1], low[0], Vector3.DOWN, uv, uv2)


## A block like add_block() makes, beside a doorway: the end at the door is closed
## only up to `door_top`, where the piece above the door begins. That piece shares
## its corners, so that nothing shows between the two.
func add_door_side(corners: PackedVector2Array, bottom: float, door_top: float, top: float, uv: Vector2, uv2: Vector2, door_at_start: bool, other_open: bool) -> void:
	var low: Array[Vector3] = []
	var middle: Array[Vector3] = []
	var high: Array[Vector3] = []
	for c in corners:
		low.append(Vector3(c.x, bottom, c.y))
		middle.append(Vector3(c.x, door_top, c.y))
		high.append(Vector3(c.x, top, c.y))
	var along := (corners[1] - corners[0]).normalized()
	for i in 4:
		var j := (i + 1) % 4
		var out := along.orthogonal() if i == 0 else along if i == 1 else -along.orthogonal() if i == 2 else -along
		var normal := Vector3(out.x, 0, out.y)
		if i % 2 == 1:
			if (i == 3) == door_at_start:
				add_quad(low[i], low[j], middle[j], middle[i], normal, uv, uv2)
			elif not other_open:
				add_quad(low[i], low[j], high[j], high[i], normal, uv, uv2)
		elif (i == 0) == door_at_start:
			# The door is at i, so this side has a corner more there.
			add_triangle(low[j], high[j], high[i], normal, uv, uv2)
			add_triangle(low[j], high[i], middle[i], normal, uv, uv2)
			add_triangle(low[j], middle[i], low[i], normal, uv, uv2)
		else:
			add_triangle(low[i], low[j], middle[j], normal, uv, uv2)
			add_triangle(low[i], middle[j], high[j], normal, uv, uv2)
			add_triangle(low[i], high[j], high[i], normal, uv, uv2)
	add_quad(high[0], high[1], high[2], high[3], Vector3.UP, uv, uv2)
	if bottom > 0.0:
		add_quad(low[3], low[2], low[1], low[0], Vector3.DOWN, uv, uv2)


## A block like add_block() makes, with holes right through its two long sides: each
## { "a", "b": the ends on its middle line, "bottom", "top" }, in order from the first
## corner. Its ends are closed up to the heights in `closed`, or open where that is
## `bottom`. Nothing lines the holes. Every corner is shared, so no specks show.
func add_pierced(corners: PackedVector2Array, bottom: float, top: float, holes: Array, closed: Vector2, uv: Vector2, uv2: Vector2) -> void:
	var along := (corners[1] - corners[0]).normalized()
	var out := along.orthogonal()
	var half := out * (corners[0] - corners[3]).dot(out) / 2.0
	# Upright lines from one end to the other, each with the heights that need a corner.
	var heights: Array[PackedFloat32Array] = []
	for end: float in [closed.x, closed.y]:
		heights.append(PackedFloat32Array([bottom, end, top]) if end > bottom and end < top else PackedFloat32Array([bottom, top]))
	for i in holes.size():
		for k in 2:
			heights.insert(1 + i * 2 + k, PackedFloat32Array([bottom, holes[i].bottom, holes[i].top, top]))
	for side: float in [1.0, -1.0]:
		var line := PackedVector2Array([corners[0] if side > 0.0 else corners[3]])
		for hole: Dictionary in holes:
			line.append_array([hole.a + half * side, hole.b + half * side])
		line.append(corners[1] if side > 0.0 else corners[2])
		var normal := Vector3(out.x, 0, out.y) * side
		for i in line.size() - 1:
			var left := i if side > 0.0 else i + 1
			var right := i + 1 if side > 0.0 else i
			if i % 2 == 0:
				_add_upright(line[left], heights[left], line[right], heights[right], normal, uv, uv2)
			else:
				var beside := heights[i]
				_add_upright(line[left], beside.slice(0, 2), line[right], beside.slice(0, 2), normal, uv, uv2)
				_add_upright(line[left], beside.slice(2), line[right], beside.slice(2), normal, uv, uv2)
	for i in 2:
		if closed[i] > bottom:
			var p := corners[3 if i == 0 else 1]
			var q := corners[0 if i == 0 else 2]
			var ends := PackedFloat32Array([bottom, closed[i]])
			_add_upright(p, ends, q, ends, Vector3(along.x, 0, along.y) * (i * 2 - 1), uv, uv2)
	var flat := func(height: float) -> Array: return Array(corners).map(func(c: Vector2) -> Vector3: return Vector3(c.x, height, c.y))
	var high: Array = flat.call(top)
	add_quad(high[0], high[1], high[2], high[3], Vector3.UP, uv, uv2)
	if bottom > 0.0:
		var low: Array = flat.call(bottom)
		add_quad(low[3], low[2], low[1], low[0], Vector3.DOWN, uv, uv2)


## The piece of an upright face between two upright lines, using all the heights of both.
func _add_upright(left: Vector2, lefts: PackedFloat32Array, right: Vector2, rights: PackedFloat32Array, normal: Vector3, uv: Vector2, uv2: Vector2) -> void:
	var i := 0
	var j := 0
	while i < lefts.size() - 1 or j < rights.size() - 1:
		var a := Vector3(left.x, lefts[i], left.y)
		var b := Vector3(right.x, rights[j], right.y)
		if i == lefts.size() - 1 or j < rights.size() - 1 and rights[j + 1] <= lefts[i + 1]:
			j += 1
			add_triangle(a, b, Vector3(right.x, rights[j], right.y), normal, uv, uv2)
		else:
			i += 1
			add_triangle(a, b, Vector3(left.x, lefts[i], left.y), normal, uv, uv2)


## Adds everything another builder holds.
func add_all(other: MeshBuilder) -> void:
	vertices.append_array(other.vertices)
	normals.append_array(other.normals)
	colors.append_array(other.colors)
	uvs.append_array(other.uvs)
	uv2s.append_array(other.uv2s)


## A flat side without UVs, for the many small ones of branches. Like add_piece(), it
## leaves out the second UV.
func add_side(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	vertices.append_array([a, b, c, a, c, d])
	for i in 6:
		normals.append(normal)
		colors.append(color)
		uvs.append(Vector2.ZERO)


## Adds a ready-made piece, moved and turned into place, in the present color. That is much
## quicker than adding its triangles one by one. It has no second UV, so a builder must
## hold only such pieces or none.
func add_piece(points: PackedVector3Array, directions: PackedVector3Array, places: PackedVector2Array, where: Transform3D) -> void:
	vertices.append_array(where * points)
	normals.append_array(Transform3D(where.basis, Vector3.ZERO) * directions)
	uvs.append_array(places)
	var tint := PackedColorArray()
	tint.resize(points.size())
	tint.fill(color)
	colors.append_array(tint)


func commit() -> ArrayMesh:
	if vertices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	# Shapes that only cast a shadow are points alone.
	if not normals.is_empty():
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	if not uv2s.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
