extends RefCounted
## Sculpts one flat-faced, skinned mesh and paints its pixel-art texture.
##
## Shapes are lofts: a stack of angular outlines joined by flat faces. Every face
## gets its own patch of the texture at the same pixels per meter, and `paint`
## colours each pixel from where it sits on the body.

const PADDING := 1

## For a model drawn at its own size. One drawn larger needs PixelSize.for_scale(). It
## counts for the faces added after it is set.
var pixels_per_meter := PixelSize.PER_UNIT
## The texture's width in pixels. No face may be wider.
var atlas_width := 128
## Lets `paint` leave holes, by giving colours with no alpha.
var see_through := false
## Makes the texture only as tall as it needs to be, instead of a power of two.
var any_height := false

## Optional horizontal copies of painted patches. Each registered painter takes
## a fourth argument, the copy index. UV2 holds its stride on the chosen axis.
var _variations := {}
var _faces: Array[Dictionary] = []


func vary(paint: Callable, count: int, axis: Vector2) -> void:
	_variations[paint] = {"count": count, "axis": axis}


## An outline with its corners cut off. `cut` is how much of each side they take.
static func octagon(y: float, half_width: float, front: float, back: float, x := 0.0, cut := 0.45) -> PackedVector3Array:
	var cx := half_width * (1.0 - cut)
	var cf := front * (1.0 - cut)
	var cb := back * (1.0 - cut)
	return PackedVector3Array([
		Vector3(x + cx, y, -front), Vector3(x + half_width, y, -cf), Vector3(x + half_width, y, cb), Vector3(x + cx, y, back),
		Vector3(x - cx, y, back), Vector3(x - half_width, y, cb), Vector3(x - half_width, y, -cf), Vector3(x - cx, y, -front)])


## A six-sided outline, for limbs. `centre` is its middle.
static func hexagon(centre: Vector3, half_width: float, half_depth: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for corner: Vector2 in [Vector2(0.5, -1), Vector2(1, 0), Vector2(0.5, 1), Vector2(-0.5, 1), Vector2(-1, 0), Vector2(-0.5, -1)]:
		points.append(centre + Vector3(corner.x * half_width, 0, corner.y * half_depth))
	return points


## Joins outlines with the same number of corners. Each ring is
## [outline, {bone index: weight}], or has an array of those, one for each corner.
## Paint takes (position, normal, noise 0 to 1).
func loft(rings: Array, paint: Callable, cap_start := true, cap_end := true) -> void:
	for i in range(1, rings.size()):
		var low: PackedVector3Array = rings[i - 1][0]
		var high: PackedVector3Array = rings[i][0]
		var middle := (_average(low) + _average(high)) / 2.0
		for k in low.size():
			var n := (k + 1) % low.size()
			_add_face([low[k], low[n], high[n], high[k]],
				[_bones_at(rings[i - 1], k), _bones_at(rings[i - 1], n), _bones_at(rings[i], n), _bones_at(rings[i], k)], middle, paint)
	for cap: Array in [[cap_start, 0, 1], [cap_end, -1, -2]]:
		if cap[0]:
			var outline: PackedVector3Array = rings[cap[1]][0]
			var weights := range(outline.size()).map(func(k: int) -> Dictionary: return _bones_at(rings[cap[1]], k))
			_add_face(Array(outline), weights, _average(rings[cap[2]][0]), paint)


static func _bones_at(ring: Array, corner: int) -> Dictionary:
	return ring[1][corner] if ring[1] is Array else ring[1]


## A pointed shard: an outline drawn to a tip.
func spike(outline: PackedVector3Array, tip: Vector3, bones: Dictionary, paint: Callable) -> void:
	var middle := (_average(outline) * 3.0 + tip) / 4.0
	for k in outline.size():
		_add_face([outline[k], outline[(k + 1) % outline.size()], tip], [bones, bones, bones], middle, paint)
	var weights := []
	weights.resize(outline.size())
	weights.fill(bones)
	_add_face(Array(outline), weights, tip, paint)


## One flat face with nothing behind it, seen only from the side away from `inside`.
func face(outline: PackedVector3Array, inside: Vector3, paint: Callable) -> void:
	var weights := []
	weights.resize(outline.size())
	weights.fill({})
	_add_face(Array(outline), weights, inside, paint)


## A flat plate standing on its edge, in the shape of `profile` seen from the side, whose
## points are (z, y). It may be hollowed, as a picture of a gun is. `middle` is where it is
## across, and its rims are cut off by `bevel`.
func plate(profile: PackedVector2Array, middle: float, half_width: float, bevel: float, bones: Dictionary, paint: Callable) -> void:
	var count := profile.size()
	var turning := -1.0 if Geometry2D.is_polygon_clockwise(profile) else 1.0
	var inner := PackedVector2Array()
	for i in count:
		var before := (profile[i] - profile[(i + count - 1) % count]).normalized()
		var after := (profile[(i + 1) % count] - profile[i]).normalized()
		var inward := (before + after).orthogonal().normalized() * turning
		inner.append(profile[i] - inward * bevel / maxf(absf(inward.dot(after.orthogonal())), 0.5))
	var at := func(p: Vector2, x: float) -> Vector3: return Vector3(middle + x, p.y, p.x)
	var triangles := Geometry2D.triangulate_polygon(inner)
	for way: float in [-1.0, 1.0]:
		var side: Array = Array(inner).map(func(p: Vector2) -> Vector3: return at.call(p, half_width * way))
		_add_face(side, _all_on(bones, count), side[0] - Vector3(way, 0, 0), paint, triangles)
		for i in count:
			var n := (i + 1) % count
			var rim: Array = [at.call(profile[i], (half_width - bevel) * way), at.call(profile[n], (half_width - bevel) * way),
				at.call(inner[n], half_width * way), at.call(inner[i], half_width * way)]
			# From the solid side of this edge, which may be a hollow one.
			var out := (profile[n] - profile[i]).orthogonal().normalized() * turning
			_add_face(rim, _all_on(bones, 4), (rim[0] + rim[1]) / 2.0 - Vector3(way, out.y, out.x), paint)
	for i in count:
		var n := (i + 1) % count
		var edge: Array = [at.call(profile[i], bevel - half_width), at.call(profile[n], bevel - half_width),
			at.call(profile[n], half_width - bevel), at.call(profile[i], half_width - bevel)]
		var out := (profile[n] - profile[i]).orthogonal().normalized() * turning
		_add_face(edge, _all_on(bones, 4), (edge[0] + edge[1]) / 2.0 - Vector3(0, out.y, out.x), paint)


static func _all_on(bones: Dictionary, corners: int) -> Array:
	var weights := []
	weights.resize(corners)
	weights.fill(bones)
	return weights


## Moves everything added since `from` (see `mark`), for parts drawn in their own space.
## Parts already moved are moved again, so a whole model can be tilted.
func transform_from(from: int, by: Transform3D) -> void:
	for face in _faces.slice(from):
		face.moved = by * face.get("moved", Transform3D())


## Leaves out the flat undersides below `height` of everything added since `from`,
## for things nobody can look under.
func drop_undersides(from: int, height: float) -> void:
	var kept := _faces.slice(from).filter(func(face: Dictionary) -> bool:
		return face.normal.y > -0.95 or face.points.any(func(p: Vector3) -> bool: return p.y > height))
	_faces.resize(from)
	_faces.append_array(kept)


func mark() -> int:
	return _faces.size()


## Returns {mesh: ArrayMesh, image: Image}.
func finish(noise_seed: int) -> Dictionary:
	var image := _pack_and_paint(noise_seed)
	return {"mesh": _mesh_of(_faces, Vector2(image.get_size()), true), "image": image}


## Like finish(), for several still models that share one texture. `starts` holds
## the mark() taken before each. Returns {meshes: Array[ArrayMesh], image: Image}.
func finish_apart(noise_seed: int, starts: Array[int]) -> Dictionary:
	var image := _pack_and_paint(noise_seed)
	var meshes: Array[ArrayMesh] = []
	for i in starts.size():
		var end := starts[i + 1] if i + 1 < starts.size() else _faces.size()
		meshes.append(_mesh_of(_faces.slice(starts[i], end), Vector2(image.get_size()), false))
	return {"meshes": meshes, "image": image}


static func _mesh_of(faces: Array[Dictionary], size: Vector2, skinned: bool) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var strides := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for face in faces:
		var by: Transform3D = face.get("moved", Transform3D())
		var triangles: PackedInt32Array = face.triangles
		for i in range(0, triangles.size(), 3):
			var corners := [triangles[i], triangles[i + 1], triangles[i + 2]]
			var a: Vector3 = face.points[corners[0]]
			var normal: Vector3 = (face.points[corners[2]] - a).cross(face.points[corners[1]] - a)
			if normal.length() < 1e-9:
				continue
			# Godot's front faces wind clockwise.
			if normal.dot(face.normal) < 0.0:
				corners.reverse()
				normal = -normal
			for c: int in corners:
				vertices.append(by * face.points[c])
				normals.append((by.basis * normal).normalized())
				uvs.append(face.uvs[c] / size)
				if face.has("stride"):
					strides.append(face.stride / size.x)
				if not skinned:
					continue
				var joined: Dictionary = face.weights[c]
				for slot in 4:
					bones.append(joined.keys()[slot] if slot < joined.size() else 0)
					weights.append(joined.values()[slot] if slot < joined.size() else 0.0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	if not strides.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = strides
	if skinned:
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _average(points: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for p in points:
		sum += p
	return sum / points.size()


## Stores a face, wound so that it looks away from `inside`. One that is not convex needs
## its `triangles`, as corners of `points`.
func _add_face(points: Array, weights: Array, inside: Vector3, paint: Callable, triangles := PackedInt32Array()) -> void:
	triangles = triangles.duplicate()
	var normal := Vector3.ZERO
	for i in range(1, points.size() - 1):
		normal += (points[i] - points[0]).cross(points[i + 1] - points[0])
	if normal.length() < 1e-9:
		return
	if normal.dot(_average(PackedVector3Array(points)) - inside) < 0.0:
		points.reverse()
		weights.reverse()
		normal = -normal
		for i in triangles.size():
			triangles[i] = points.size() - 1 - triangles[i]
	if triangles.is_empty():
		for i in range(1, points.size() - 1):
			triangles.append_array([0, i + 1, i])
	normal = normal.normalized()
	# Lay the patch out upright, so pixel rows run level around the body.
	var up := Vector3.UP if absf(normal.y) < 0.9 else Vector3.FORWARD
	var right := up.cross(normal).normalized()
	up = normal.cross(right)
	var low := Vector2.INF
	var high := -Vector2.INF
	var flat: Array[Vector2] = []
	for p: Vector3 in points:
		var at := Vector2(p.dot(right), -p.dot(up)) * pixels_per_meter
		flat.append(at)
		low = low.min(at)
		high = high.max(at)
	_faces.append({
		"points": points, "weights": weights, "paint": paint, "normal": normal, "triangles": triangles, "scale": pixels_per_meter,
		"right": right, "up": up, "flat": flat, "low": low,
		"depth": points[0].dot(normal), "size": Vector2i((high - low).ceil()) + Vector2i.ONE * PADDING * 2,
	})


func _pack_and_paint(noise_seed: int) -> Image:
	var order := range(_faces.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		return _faces[a].size.y > _faces[b].size.y or (_faces[a].size.y == _faces[b].size.y and a < b))
	var at := Vector2i.ZERO
	var row := 0
	for i: int in order:
		var size: Vector2i = _faces[i].size
		var face := _faces[i]
		if not _variations.is_empty():
			var copies: Dictionary = _variations.get(face.paint, {})
			face.stride = copies.get("axis", Vector2.ZERO) * size.x
			size.x *= copies.get("count", 1)
			assert(size.x <= atlas_width)
		if at.x + size.x > atlas_width:
			at = Vector2i(0, at.y + row)
			row = 0
		_faces[i].at = at
		at.x += size.x
		row = maxi(row, size.y)
	var image := Image.create(atlas_width, at.y + row if any_height else nearest_po2(at.y + row), false, Image.FORMAT_RGBA8 if see_through else Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = noise_seed
	for face in _faces:
		var uvs: Array[Vector2] = []
		for p: Vector2 in face.flat:
			uvs.append(p - face.low + Vector2(face.at) + Vector2.ONE * PADDING)
		face.uvs = uvs
		var copies: int = _variations.get(face.paint, {}).get("count", 0)
		for y in face.size.y:
			for x in face.size.x:
				var here: Vector2 = (Vector2(x, y) + Vector2.ONE * (0.5 - PADDING) + face.low) / face.scale
				var spot: Vector3 = face.right * here.x - face.up * here.y + face.normal * face.depth
				var pixel: Vector2i = face.at + Vector2i(x, y)
				var noise := rng.randf()
				if copies > 0:
					for copy in copies:
						image.set_pixelv(pixel, face.paint.call(spot, face.normal, noise, copy))
						pixel.x += face.size.x
				else:
					image.set_pixelv(pixel, face.paint.call(spot, face.normal, noise))
	return image
