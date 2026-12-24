class_name YardArt
extends RefCounted
## Draws backyards: fences and railings, the floors of patios and porches, and pools.
## All but the pool's water share yard.png, so that a chunk draws them at once.
## tools/make_textures.gd paints that picture in the places given here.

const PICTURE := preload("res://map/yards/yard.png")
## In pixels, so a place's size says how big it is in the world (see PixelSize).
const SHEET := Vector2i(186, 184)
const PLACES := {
	"privacy": Rect2i(0, 0, 80, 56), "picket": Rect2i(81, 0, 80, 36), "railing": Rect2i(81, 37, 80, 30), "chain": Rect2i(0, 57, 80, 45),
	"wood_top": Rect2i(81, 68, 80, 5), "picket_top": Rect2i(81, 74, 80, 4), "steel_top": Rect2i(81, 79, 80, 3),
	"stone_side": Rect2i(81, 83, 80, 3), "stone": Rect2i(81, 87, 80, 23), "boards": Rect2i(0, 104, 80, 80),
	"wood_post": Rect2i(162, 0, 7, 60), "picket_post": Rect2i(170, 0, 7, 40), "steel_post": Rect2i(178, 0, 5, 48),
}
## The top of each kind of fence, and how much its posts stand out above it.
const TOPS := { "privacy": "wood_top", "picket": "picket_top", "chain": "steel_top", "railing": "wood_top" }
const POSTS := { "privacy": "wood_post", "picket": "picket_post", "chain": "steel_post", "railing": "wood_post" }
const POST_OVER := { "privacy": 0.08, "picket": 0.06, "chain": 0.08, "railing": 0.1 }
## What each picture covers from left to right, in world units.
const PANEL := 2.4
const FLOOR_HEIGHT := 0.02
const RIM_HEIGHT := 0.1
const SLAB := 2.3


## A length of fence in panels, with a post at both ends of each.
static func add_fence(builder: MeshBuilder, fence: Dictionary) -> void:
	builder.color = fence.tint
	var height: float = WorldMap.FENCE_SHAPES[fence.kind][0]
	var thickness: float = WorldMap.FENCE_SHAPES[fence.kind][1]
	var points: PackedVector2Array = fence.points
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var length := a.distance_to(b)
		if length < 0.05:
			continue
		var along := (b - a) / length
		var out := along.orthogonal()
		var side := out * thickness / 2.0
		var count := maxi(1, roundi(length / PANEL))
		var share := minf(1.0, length / count / PANEL)
		for n in count:
			var p := a.lerp(b, float(n) / count)
			var q := a.lerp(b, float(n + 1) / count)
			_add_side(builder, p + side, q + side, 0.0, height, out, fence.kind, share)
			_add_side(builder, q - side, p - side, 0.0, height, -out, fence.kind, share)
			_add_top(builder, [p + side, q + side, q - side, p - side], height, TOPS[fence.kind], share)
			_add_post(builder, p, along, height + POST_OVER[fence.kind], thickness, fence.kind)
		_add_post(builder, b, along, height + POST_OVER[fence.kind], thickness, fence.kind)
	builder.color = Color.WHITE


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


static func _add_post(builder: MeshBuilder, at: Vector2, along: Vector2, height: float, thickness: float, kind: String) -> void:
	var half := maxf(thickness / 2.0 + 0.03, 0.06)
	var on := along * half
	var side := along.orthogonal() * half
	var top: String = TOPS[kind]
	var corners := [at - on + side, at + on + side, at + on - side, at - on - side]
	_add_top(builder, corners, height, top, half * 2.0 / PANEL)
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		_add_side(builder, a, b, 0.0, height, [side, on, -side, -on][i].normalized(), POSTS[kind], 1.0)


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
static func water_of(pools: Array) -> ArrayMesh:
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
		for index in Geometry2D.triangulate_polygon(outline):
			vertices.append(Vector3(outline[index].x, RIM_HEIGHT * 0.6, outline[index].y))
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
