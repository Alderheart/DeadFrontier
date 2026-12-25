class_name YardArt
extends RefCounted
## Draws backyards: fences and railings, the floors of patios and porches, and pools.
## All but the pool's water share yard.png, so that a chunk draws them at once.
## tools/make_textures.gd paints that picture in the places given here.

const PICTURE := preload("res://map/yards/yard.png")
## In pixels, so a place's size says how big it is in the world (see PixelSize).
const SHEET := Vector2i(186, 270)
const PLACES := {
	"privacy": Rect2i(0, 0, 80, 56), "picket": Rect2i(81, 0, 80, 36), "railing": Rect2i(81, 37, 80, 30), "chain": Rect2i(0, 57, 80, 45),
	"wood_top": Rect2i(81, 68, 80, 9), "picket_top": Rect2i(81, 111, 80, 9), "steel_top": Rect2i(81, 121, 80, 7), "fence": Rect2i(81, 129, 80, 47),
	"stone_side": Rect2i(81, 83, 80, 3), "stone": Rect2i(81, 87, 80, 23), "boards": Rect2i(0, 104, 80, 80),
	"wood_post": Rect2i(162, 0, 7, 60), "picket_post": Rect2i(170, 0, 7, 40), "steel_post": Rect2i(178, 0, 5, 48),
	"screen": Rect2i(0, 185, 80, 80), "black_top": Rect2i(81, 185, 80, 7), "black_post": Rect2i(162, 185, 5, 84),
}
## What the upper sides of each kind of fence are painted with, and how much its posts
## stand out above it.
const TOPS := { "fence": "wood_top", "privacy": "wood_top", "picket": "picket_top", "chain": "steel_top", "screen": "black_top", "railing": "wood_top" }
## The kinds of fence that are drawn here. "fence" is any that the map marks.
const POSTS := { "fence": "wood_post", "privacy": "wood_post", "picket": "picket_post", "chain": "steel_post", "screen": "black_post", "railing": "wood_post" }
const POST_OVER := { "fence": 0.08, "privacy": 0.08, "picket": 0.06, "chain": 0.08, "screen": 0.06, "railing": 0.1 }
## What each picture covers from left to right, in world units.
const PANEL := 2.4
## One pixel of the pictures, which is also what the parts of fences are measured in.
const PIXEL := PANEL / 80.0
## Every board, picket and baluster has this much of the picture, in pixels, with the gap after it.
const BOARD := 10
const FLOOR_HEIGHT := 0.02
const RIM_HEIGHT := 0.1
const SLAB := 2.3


## Panels that have been built, by kind and how many boards wide, as [points, normals, uvs].
## There are only a few dozen, and copying one is far quicker than building it.
static var _panels := {}


## A length of fence: posts, and panels between them. Every board is solid, because
## people look down on fences from close by.
static func add_fence(builder: MeshBuilder, fence: Dictionary) -> void:
	builder.color = fence.get("tint", Color.WHITE)
	var points: PackedVector2Array = fence.points
	var post: float = PLACES[POSTS[fence.kind]].size.x * PIXEL
	var started := false
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var length := a.distance_to(b)
		if length < 0.05:
			continue
		var along := (b - a) / length
		var out := along.orthogonal()
		# A bend has one post, not one for each side of it.
		if not started:
			_add_panel(builder, fence.kind, 0, Transform3D(Basis(Vector3(along.x, 0, along.y), Vector3.UP, Vector3(-out.x, 0, -out.y)), Vector3(a.x, 0, a.y)))
			started = true
		var count := maxi(1, ceili((length - 0.01) / (PANEL + post)))
		var room := length / count - post
		# Boards are made a little wider or narrower, so that whole ones fill the room.
		var boards := clampi(roundi(room / (BOARD * PIXEL)), 1, 80 / BOARD)
		for n in count:
			var from := a + along * (length / count * n + post / 2.0)
			var to := a + along * (length / count * (n + 1))
			if room > 0.1:
				var wide := along * room / (boards * BOARD * PIXEL)
				_add_panel(builder, fence.kind, boards, Transform3D(Basis(Vector3(wide.x, 0, wide.y), Vector3.UP, Vector3(-out.x, 0, -out.y)), Vector3(from.x, 0, from.y)))
			if i < points.size() - 1 or n < count - 1 or not b.is_equal_approx(points[0]):
				_add_panel(builder, fence.kind, 0, Transform3D(Basis(Vector3(along.x, 0, along.y), Vector3.UP, Vector3(-out.x, 0, -out.y)), Vector3(to.x, 0, to.y)))
	# Pieces come without a second UV, but the porches and pools beside them have one.
	builder.uv2s.resize(builder.vertices.size())
	builder.color = Color.WHITE


## A panel this many boards wide, or a post for none.
static func _add_panel(builder: MeshBuilder, kind: String, boards: int, where: Transform3D) -> void:
	var called := [kind, boards]
	if not _panels.has(called):
		var made := MeshBuilder.new()
		if boards == 0:
			_build_post(made, kind)
		else:
			_build_panel(made, kind, boards)
		_panels[called] = [made.vertices, made.normals, made.uvs]
	var panel: Array = _panels[called]
	builder.add_piece(panel[0], panel[1], panel[2], where)


## Builds a panel along X from 0. Its boards face -Z, and the rails they are nailed to +Z.
static func _build_panel(into: MeshBuilder, kind: String, boards: int) -> void:
	var tall: float = WorldMap.FENCE_SHAPES[kind][0] / PIXEL
	var wide := float(boards * BOARD)
	match kind:
		"privacy", "fence":
			# The gaps between boards are painted, but each has its corners cut off.
			_add_upright(into, kind, [Vector2(0, 0), Vector2(0, tall - 2), Vector2(wide, tall - 2), Vector2(wide, 0)], -2.0, 0.0, 0.0, tall)
			for i in boards:
				var x := float(i * BOARD)
				_add_upright(into, kind, [Vector2(x, tall - 2), Vector2(x + 2, tall), Vector2(x + 8, tall), Vector2(x + 10, tall - 2)], -2.0, 0.0, 0.0, tall, 3)
			for y: float in [tall - 13, 12.0]:
				_add_rail(into, "wood_top", wide, y, y + 4, 0.0, 2.0)
		"picket":
			for i in boards:
				# Half the gap comes before each, so that both ends of a panel look alike.
				var x := i * BOARD + 1.5
				_add_upright(into, kind, [Vector2(x, 0), Vector2(x, tall - 3.5), Vector2(x + 3.5, tall), Vector2(x + 7, tall - 3.5), Vector2(x + 7, 0)], -2.0, 0.0, 1.5, tall, 4)
			for y: float in [tall - 14, tall - 30]:
				_add_rail(into, "picket_top", wide, y, y + 4, 0.0, 2.0)
		"railing":
			for i in boards:
				var x := i * BOARD + 3.5
				_add_upright(into, kind, [Vector2(x, 6), Vector2(x, tall - 3), Vector2(x + 3, tall - 3), Vector2(x + 3, 6)], -1.5, 1.5, 3.5, tall, -1)
			_add_rail(into, "wood_top", wide, tall - 3, tall, -2.5, 2.5)
			_add_rail(into, "wood_top", wide, 4, 7, -1.5, 1.5)
		"chain":
			# Wire has no thickness to speak of. The rail hides the edge of it.
			_add_upright(into, kind, [Vector2(0, 0), Vector2(0, tall - 1), Vector2(wide, tall - 1), Vector2(wide, 0)], 0.0, 0.0, 0.0, tall)
			_add_rail(into, "steel_top", wide, tall - 2, tall, -1.0, 1.0)
		"screen":
			# The same, taller and black, with slats woven in that nobody sees through.
			_add_upright(into, kind, [Vector2(0, 0), Vector2(0, tall - 1), Vector2(wide, tall - 1), Vector2(wide, 0)], 0.0, 0.0, 0.0, tall)
			for y: float in [tall, 5.0]:
				_add_rail(into, "black_top", wide, y - 2, y, -1.0, 1.0)


## Something flat that stands along X, by its outline from the lower left corner up and
## round to the lower right one, from `front` to `back`. All in pixels. The picture covers it
## as if painted on, moved right by `shift`. Its edges are closed from the lower left
## corner on, `edges` of them, or all but the lowest for -1.
static func _add_upright(into: MeshBuilder, part: String, outline: Array, front: float, back: float, shift: float, tall: float, edges := 0) -> void:
	var low := Vector2(PLACES[part].position) + Vector2(-shift, PLACES[part].size.y)
	var rows: float = PLACES[part].size.y / tall
	var on := func(p: Vector2) -> Vector2: return low + Vector2(p.x, -p.y * rows)
	var away := outline.map(func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, front))
	_add_face(into, _turned_over(away), _turned_over(outline.map(on)))
	if back > front:
		_add_face(into, outline.map(func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, back)), outline.map(on))
	var top := Vector2(PLACES["picket_top" if part == "picket" else "wood_top"].position)
	for i in (edges if edges >= 0 else outline.size() - 1):
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[i + 1]
		var corners := [Vector3(a.x, a.y, front), Vector3(b.x, b.y, front), Vector3(b.x, b.y, back), Vector3(a.x, a.y, back)]
		var deep := back - front
		if is_equal_approx(a.x, b.x):
			# The side of a board is as weathered as the strip of its front beside it.
			var side := Vector2(deep if a.y < b.y else -deep, 0)
			_add_face(into, corners, [on.call(a), on.call(b), on.call(b) + side, on.call(a) + side])
		else:
			_add_face(into, corners, [top + Vector2(a.x, 0), top + Vector2(b.x, 0), top + Vector2(b.x, deep), top + Vector2(a.x, deep)])


## A rail along a whole panel. Its ends are inside the posts.
static func _add_rail(into: MeshBuilder, part: String, wide: float, low: float, high: float, front: float, back: float) -> void:
	var top := Vector2(PLACES[part].position)
	# The corners of its cross-section, going round.
	var round := [Vector2(low, front), Vector2(high, front), Vector2(high, back), Vector2(low, back)]
	for i in 4:
		var a: Vector2 = round[i]
		var b: Vector2 = round[(i + 1) % 4]
		var across := a.distance_to(b)
		_add_face(into, [Vector3(0, a.x, a.y), Vector3(wide, a.x, a.y), Vector3(wide, b.x, b.y), Vector3(0, b.x, b.y)],
				[top + Vector2(0, across), top + Vector2(wide, across), top + Vector2(wide, 0), top])


## A square post around the origin, under a cap that comes to a low point.
static func _build_post(into: MeshBuilder, kind: String) -> void:
	var place := Rect2(PLACES[POSTS[kind]])
	var half := place.size.x / 2.0
	var tall: float = (WorldMap.FENCE_SHAPES[kind][0] + POST_OVER[kind]) / PIXEL
	var cap := Rect2(Vector2(PLACES[TOPS[kind]].position), Vector2.ONE * (place.size.x + 2.0))
	var over := half + 1.0
	var eaves := tall - 3.0
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI / 2.0)
		var at := func(x: float, y: float, z: float) -> Vector3: return turn * Vector3(x, y, z)
		_add_face(into, [at.call(-half, 0, half), at.call(-half, eaves, half), at.call(half, eaves, half), at.call(half, 0, half)],
				[Vector2(place.position.x, place.end.y), place.end - Vector2(place.size.x, eaves), place.end - Vector2(0, eaves), place.end])
		_add_face(into, [at.call(-over, eaves, over), at.call(-over, eaves + 2, over), at.call(over, eaves + 2, over), at.call(over, eaves, over)],
				[cap.position + Vector2(0, 2), cap.position, cap.position + Vector2(cap.size.x, 0), cap.position + Vector2(cap.size.x, 2)])
		_add_face(into, [at.call(-over, eaves + 2, over), at.call(0, tall + 1, 0), at.call(over, eaves + 2, over)],
				[Vector2(cap.position.x, cap.end.y), cap.get_center(), cap.end])
	_add_face(into, [Vector3(-over, eaves, -over), Vector3(-over, eaves, over), Vector3(over, eaves, over), Vector3(over, eaves, -over)],
			[cap.position, cap.position + Vector2(0, cap.size.y), cap.end, cap.position + Vector2(cap.size.x, 0)])


static func _turned_over(corners: Array) -> Array:
	var turned := corners.duplicate()
	turned.reverse()
	return turned


## A flat face with no dents, facing whoever sees its corners go round clockwise. Corners and their
## places in the picture are in pixels.
static func _add_face(into: MeshBuilder, corners: Array, places: Array) -> void:
	var normal := Vector3.ZERO
	for i in range(2, corners.size()):
		normal += (corners[i] - corners[0]).cross(corners[i - 1] - corners[0])
	normal = normal.normalized()
	for i in range(2, corners.size()):
		into.add_triangle_uvs(corners[0] * PIXEL, corners[i - 1] * PIXEL, corners[i] * PIXEL, normal,
				places[0] / Vector2(SHEET), places[i - 1] / Vector2(SHEET), places[i] / Vector2(SHEET))


## `share` is how much of the picture's width is used.
static func _add_side(builder: MeshBuilder, a: Vector2, b: Vector2, bottom: float, top: float, out: Vector2, part: String, share: float) -> void:
	var box := _place(part, share)
	var normal := Vector3(out.x, 0, out.y)
	var low_a := Vector3(a.x, bottom, a.y)
	var low_b := Vector3(b.x, bottom, b.y)
	var high_a := Vector3(a.x, top, a.y)
	var high_b := Vector3(b.x, top, b.y)
	var foot := Vector2(box.position.x, box.end.y)
	var over := Vector2(box.end.x, box.position.y)
	builder.add_triangle_uvs(low_a, low_b, high_b, normal, foot, box.end, over)
	builder.add_triangle_uvs(low_a, high_b, high_a, normal, foot, over, box.position)


static func _add_top(builder: MeshBuilder, corners: Array, height: float, part: String, share: float) -> void:
	var box := _place(part, share)
	var at := corners.map(func(p: Vector2) -> Vector3: return Vector3(p.x, height, p.y))
	var over := Vector2(box.end.x, box.position.y)
	var under := Vector2(box.position.x, box.end.y)
	builder.add_triangle_uvs(at[0], at[1], at[2], Vector3.UP, box.position, over, box.end)
	builder.add_triangle_uvs(at[0], at[2], at[3], Vector3.UP, box.position, box.end, under)


static func _place(part: String, share := 1.0) -> Rect2:
	var place := Rect2(PLACES[part])
	return Rect2(place.position / Vector2(SHEET), Vector2(place.size.x * share, place.size.y) / Vector2(SHEET))


## A porch's floor of boards, a square of the picture at a time.
static func add_boards(builder: MeshBuilder, patio: Dictionary) -> void:
	builder.color = patio.tint
	var frame := Transform2D((patio.along as Vector2).orthogonal(), patio.along, patio.corner)
	var shape: PackedVector2Array = (patio.outline as PackedVector2Array) * frame
	var box := WorldMap._bounds_of(shape)
	var picture := _place("boards")
	var low := Vector2i((box.position / PANEL).floor())
	var high := Vector2i((box.end / PANEL).ceil())
	for x in range(low.x, high.x):
		for y in range(low.y, high.y):
			var corner := Vector2(x, y) * PANEL
			for piece in Geometry2D.intersect_polygons(shape, WorldMap._rect_polygon(Rect2(corner, Vector2.ONE * PANEL))):
				var triangles := Geometry2D.triangulate_polygon(piece)
				for i in range(0, triangles.size(), 3):
					var at: Array[Vector3] = []
					var uvs: Array[Vector2] = []
					for k in 3:
						var spot := piece[triangles[i + k]]
						var on := frame * spot
						at.append(Vector3(on.x, FLOOR_HEIGHT, on.y))
						uvs.append(picture.position + (spot - corner) / PANEL * picture.size)
					builder.add_triangle_uvs(at[0], at[1], at[2], Vector3.UP, uvs[0], uvs[1], uvs[2])
	builder.color = Color.WHITE


## A patio's floor of slabs, in rows, for ground/sidewalk.gdshader.
static func add_slabs(builder: MeshBuilder, patio: Dictionary) -> void:
	var along: Vector2 = patio.along
	var frame := Transform2D(along.orthogonal(), along, patio.corner)
	var shape: PackedVector2Array = (patio.outline as PackedVector2Array) * frame
	var box := WorldMap._bounds_of(shape)
	var count := maxi(1, roundi(box.size.x / SLAB))
	var width := box.size.x / count
	for n in count:
		var left := box.position.x + n * width
		for piece in Geometry2D.intersect_polygons(shape, WorldMap._rect_polygon(Rect2(left, box.position.y - 1.0, width, box.size.y + 2.0))):
			var uvs := PackedVector2Array()
			var uv2s := PackedVector2Array()
			for spot in piece:
				uvs.append(Vector2((spot.x - left) / width * 2.0 - 1.0, width / 2.0))
				uv2s.append(Vector2(spot.y, patio.tag + n))
			builder.add_flat_textured(frame * piece, 0.0, uvs, uv2s)


## The stone around a pool.
static func add_rim(builder: MeshBuilder, pool: Dictionary) -> void:
	var inner: PackedVector2Array = pool.outline
	var outer: PackedVector2Array = pool.around
	for i in outer.size():
		var j := (i + 1) % outer.size()
		var count := maxi(1, roundi(outer[i].distance_to(outer[j]) / PANEL))
		var share := minf(1.0, outer[i].distance_to(outer[j]) / count / PANEL)
		for n in count:
			var from := float(n) / count
			var to := float(n + 1) / count
			var p := outer[i].lerp(outer[j], from)
			var q := outer[i].lerp(outer[j], to)
			_add_top(builder, [p, q, inner[i].lerp(inner[j], to), inner[i].lerp(inner[j], from)], RIM_HEIGHT, "stone", share)
			_add_side(builder, p, q, 0.0, RIM_HEIGHT, (q - p).orthogonal().normalized(), "stone_side", share)


## The water of some pools. Each vertex carries its place in the pool, and what
## yards/pool.gdshader needs to work out the walls and floor under it.
static func water_of(pools: Array, ground: Terrain = null) -> ArrayMesh:
	if pools.is_empty():
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var halves := PackedVector2Array()
	var facts := PackedFloat32Array()
	for pool: Dictionary in pools:
		var frame := Transform2D(pool.along, (pool.along as Vector2).orthogonal() * -1.0, pool.middle)
		var outline: PackedVector2Array = pool.outline
		var height := RIM_HEIGHT * 0.6 + (ground.at(pool.middle) if ground else 0.0)
		for index in Geometry2D.triangulate_polygon(outline):
			vertices.append(Vector3(outline[index].x, height, outline[index].y))
			normals.append(Vector3.UP)
			uvs.append(outline[index] * frame)
			halves.append(pool.half)
			facts.append_array([pool.along.angle(), pool.cut, float(pool.murky), 0.0])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = halves
	arrays[Mesh.ARRAY_CUSTOM0] = facts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh
