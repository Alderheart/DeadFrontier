class_name FarCell
extends Node3D
## One square of the far view (see FarView): all that stands on SIZE by SIZE chunks, as
## two meshes. One holds the buildings as bare walls under a plain roof, and roads, water
## and land as flat patches. The other holds a card for each tree, which far_trees.gdshader
## turns to the camera.
##
## Every vertex carries the chunk it belongs to in UV2. The shaders leave out those of
## chunks that are built in full, so nothing is drawn twice and nothing is missing
## (see far_hidden.gdshaderinc).
##
## It is made from the map alone: outlines, floors, kinds and colors. No rooms are drawn
## up, which takes milliseconds a building. So a house here has the walls and the roof
## that it has nearby, lower wings and all (see WorldMap.tops_from_afar()), but its
## windows are a pattern and not where its rooms are.

## Chunks to a side.
const SIZE := 4
## How high each flat thing lies, in the order that MapChunk stacks them. They are a
## centimeter apart: from afar the screen cannot tell less, and they would flicker.
const LAND := 0.01
const WATER := 0.02
const DRIVEWAY := 0.03
const FOOTPATH := 0.04
const SIDEWALK := 0.05
const ROAD := 0.06
## How much wall there is to a window, and the shortest wall that has one.
const WINDOW_ROOM := 3.8
const NO_WINDOWS := 2.4
## The kinds of building that have windows whatever was picked for them (see
## WorldMap.windows_on()).
const WINDOWED := ["house", "flats"]
## What far.gdshader takes in UV.x for a wall without windows.
const BLIND := -10.0
## The kinds of tree, in the order of their pictures in far_trees.png.
const SPECIES := ["oak", "maple", "pine", "birch", "elm", "poplar"]
## How much wider and higher than its tree a card is, as the pictures are.
const TREE_ROOM := 1.08
## How far a card reaches past the foot of its tree, which is all the mesh knows of.
const TREE_REACH := 16.0
## A corner sharper than this is not drawn to a point where a road bends.
const SHARPEST_MITER := 2.0

var cell: Vector2i
## How many buildings and trees it shows, for whoever measures.
var buildings := 0
var trees := 0

var _look: FarLook
var _jobs: Array[Callable] = []
var _solid := MeshBuilder.new()
var _cards := MeshBuilder.new()
## The chunk whose things are being added, as vertices carry it.
var _owner := Vector2.ZERO
var _rng := RandomNumberGenerator.new()


static func cell_of(chunk: Vector2i) -> Vector2i:
	return Vector2i(floori(chunk.x / float(SIZE)), floori(chunk.y / float(SIZE)))


static func rect_of(at: Vector2i) -> Rect2:
	return Rect2(Vector2(at) * SIZE * WorldMap.CHUNK_SIZE, Vector2.ONE * SIZE * WorldMap.CHUNK_SIZE)


static func chunks_of(at: Vector2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for x in SIZE:
		for y in SIZE:
			found.append(at * SIZE + Vector2i(x, y))
	return found


## True once the tiles under a cell and around it have been read, as its chunks need them.
static func is_ready(world: WorldMap, at: Vector2i) -> bool:
	return world.missing_tiles(rect_of(at).grow(WorldMap.CHUNK_MARGIN)).is_empty()


## Gets ready to make a cell. Call work() until it returns true, then show().
func start(world: WorldMap, at: Vector2i, look: FarLook) -> void:
	cell = at
	name = "Far%d_%d" % [at.x, at.y]
	_look = look
	for chunk in chunks_of(at):
		_jobs.append(_add_land.bind(world, chunk))
		_jobs.append(_add_roads.bind(world, chunk))
		_jobs.append(_add_trees.bind(world, chunk))
		for id in world.buildings_in(chunk):
			if world.owners[id] == chunk:
				_jobs.append(_add_building.bind(world, id))


## Makes more of it until a time in microseconds. True once all is made.
func work(until: int) -> bool:
	while not _jobs.is_empty():
		_jobs.pop_front().call()
		if Time.get_ticks_usec() >= until:
			break
	return _jobs.is_empty()


## Puts what was made on the screen.
func show_with(solid: Material, cards: Material) -> void:
	for part: Array in [["Solid", _solid, solid, 0.0], ["Trees", _cards, cards, TREE_REACH]]:
		var mesh: ArrayMesh = part[1].commit()
		if mesh == null:
			continue
		var drawn := MeshInstance3D.new()
		drawn.name = part[0]
		drawn.mesh = mesh
		drawn.material_override = part[2]
		# The sun's shadows end long before the far view begins.
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drawn.extra_cull_margin = part[3]
		add_child(drawn)
	_solid = null
	_cards = null


# --- The ground ---

func _add_land(world: WorldMap, chunk: Vector2i) -> void:
	_owner = Vector2(chunk)
	for area: Dictionary in world.areas_in(chunk):
		if WorldMap.HIDDEN_AREAS.has(area.kind):
			continue
		var water: bool = area.kind == "water"
		_solid.color = _look.water if water else _look.land(WorldMap.AREA_COLORS[area.kind])
		_add_flat(area.polygon, WATER if water else LAND)
	_solid.color = _look.water
	for stream: Dictionary in world.streams_in(chunk):
		_add_strip(stream.points, stream.width / 2.0, WATER)


func _add_roads(world: WorldMap, chunk: Vector2i) -> void:
	_owner = Vector2(chunk)
	for road: Dictionary in world.roads_in(chunk):
		var height := ROAD
		_solid.color = _look.road
		if road.made == "porch":
			continue
		elif road.made == "driveway" or road.made == "walkway":
			height = DRIVEWAY
			if road.made == "walkway" or road.driveway.paved != "asphalt":
				_solid.color = _look.driveway
		elif road.slabs:
			height = SIDEWALK
			_solid.color = _look.sidewalk
		elif road.footpath:
			height = FOOTPATH
			_solid.color = _look.footpath
		_add_strip(road.points, road.width / 2.0, height)


## A flat shape lying at some height, facing up.
func _add_flat(outline: PackedVector2Array, height: float) -> void:
	var corners := Geometry2D.triangulate_polygon(outline)
	for i in range(0, corners.size(), 3):
		var a := outline[corners[i]]
		var b := outline[corners[i + 1]]
		var c := outline[corners[i + 2]]
		_tri(Vector3(a.x, height, a.y), Vector3(b.x, height, b.y), Vector3(c.x, height, c.y), Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)


## A flat strip along a line, mitered where it bends. UV.x runs from -1 to 1 across
## it, by which the shader tells how thin it is on the screen.
func _add_strip(points: PackedVector2Array, half_width: float, height: float) -> void:
	var lefts := PackedVector3Array()
	var rights := PackedVector3Array()
	for i in points.size():
		var before := (points[i] - points[i - 1]).normalized() if i > 0 else Vector2.ZERO
		var after := (points[i + 1] - points[i]).normalized() if i + 1 < points.size() else Vector2.ZERO
		var along := (before + after).normalized()
		if along == Vector2.ZERO:
			along = before if before != Vector2.ZERO else Vector2.RIGHT
		# Wider at a bend, so that both sides stay as far apart as on the straight.
		var side := along.orthogonal() * half_width * minf(1.0 / maxf(absf(along.dot(after if after != Vector2.ZERO else before)), 0.01), SHARPEST_MITER)
		lefts.append(Vector3(points[i].x - side.x, height, points[i].y - side.y))
		rights.append(Vector3(points[i].x + side.x, height, points[i].y + side.y))
	var left := Vector2(-1.0, 0.0)
	var right := Vector2(1.0, 0.0)
	for i in range(1, points.size()):
		_tri(lefts[i - 1], lefts[i], rights[i], Vector3.UP, left, left, right)
		_tri(lefts[i - 1], rights[i], rights[i - 1], Vector3.UP, left, right, right)


# --- Buildings ---

func _add_building(world: WorldMap, id: int) -> void:
	if world.buildings[id].size() < 3:
		return
	buildings += 1
	_owner = Vector2(world.owners[id])
	var finish := WallFinishes.outside_of(world, id)
	var tops := world.tops_from_afar(id)
	var roof := RoofMaker.new(world, id, tops)
	var flat := roof.cover == RoofMaker.Cover.GRAVEL
	var walls := _look.wall(finish.kind, finish.color)
	var covered := _look.roof(roof.cover, roof.cover_color())
	var look := world.look_of(id)
	var style: String = look.get("windows", "")
	var windows: bool = style != "none" and (WINDOWED.has(world.kind_of(id)) or not style.is_empty() or look.get("shopfront", "none") != "none")
	# A hall with a high ceiling has one row of windows too, higher ones.
	var rows := MapChunk.WALL_HEIGHT / world.wall_height(id)
	# Each part is a box of its own, from the ground up. Where a low wing stands
	# against the house, what they share is inside one of the two and not seen.
	for top: Dictionary in tops:
		var base := roof.walls_top(top.level)
		_solid.color = walls
		# A flat roof lies behind a low wall, which here is the wall itself going on up.
		_add_walls(top.outline, base + (RoofMaker.PARAPET if flat else 0.0), windows, rows)
		_solid.color = covered
		# Under a pitched roof this closes whatever its blocks leave open.
		_add_flat(top.outline, base + (0.06 if flat else 0.0))
	for block in roof.blocks:
		_add_roof_block(roof, block, walls)
	if BuildingDetails.STEEPLES.get(look.get("steeple", "none"), BuildingDetails.STEEPLES.none).color.a > 0.0:
		# Seen from far off more than anything else of a town, so it is the one detail here.
		var parts := MeshBuilder.new()
		Steeple.draw(world, id, parts, roof, finish)
		_take_walls(parts)


## The outside of the walls around an outline, from the ground up. Its insides are not
## drawn, so of two houses in a row only what stands out is seen. `rows` is how many
## rows of windows there are to each FLOOR_HEIGHT of wall.
func _add_walls(outline: PackedVector2Array, top: float, windows: bool, rows: float) -> void:
	var area := 0.0
	for i in outline.size():
		area += outline[i - 1].cross(outline[i])
	for i in outline.size():
		var a := outline[i - 1]
		var b := outline[i]
		var length := a.distance_to(b)
		if length < 0.02:
			continue
		var out := (b - a).orthogonal() / length * signf(area)
		var normal := Vector3(out.x, 0.0, out.y)
		# UV.x counts windows along the wall, one to each WINDOW_ROOM. As many as fit
		# stand in the middle of it, so none is cut off at a corner. UV.y is the height
		# as the windows count it.
		var from := BLIND
		var to := BLIND
		if windows and length >= NO_WINDOWS:
			var room := length / WINDOW_ROOM
			from = (maxf(roundf(room), 1.0) - room) / 2.0
			to = from + room
		_tri(Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y), Vector3(b.x, top, b.y), normal, Vector2(from, 0.0), Vector2(to, 0.0), Vector2(to, top * rows))
		_tri(Vector3(a.x, 0.0, a.y), Vector3(b.x, top, b.y), Vector3(a.x, top, a.y), normal, Vector2(from, 0.0), Vector2(to, top * rows), Vector2(from, top * rows))


## One block of a pitched roof (see RoofMaker): two slopes, and at each end a gable of
## the wall's color, a hip or nothing. Or one slope, where it leans against a higher
## wall. The roof's color is the present one.
func _add_roof_block(roof: RoofMaker, block: Dictionary, walls: Color) -> void:
	var covered := _solid.color
	var rect: Rect2 = block.rect
	var axis: int = block.along
	var base := roof.walls_top(block.level)
	var half: float = (rect.size[1 - axis] + MapChunk.WALL_THICKNESS) / 2.0
	var middle := rect.get_center()[1 - axis]
	var rise: float = block.rise
	if half <= 0.0:
		return
	# A point `s` along the ridge and `t` to its side, at some height.
	var at := func(s: float, t: float, height: float) -> Vector3:
		var spot := roof.in_world(Vector2(s, middle + t) if axis == 0 else Vector2(middle + t, s))
		return Vector3(spot.x, height, spot.y)
	if block.lean != 0:
		# It climbs towards the wall that it leans on, and its eaves hang past the other.
		var way: float = block.lean
		var eave := base - rise / (half * 2.0) * RoofMaker.OVERHANG
		var from := rect.position[axis] - MapChunk.WALL_THICKNESS / 2.0 - RoofMaker.OVERHANG
		var to := rect.end[axis] + MapChunk.WALL_THICKNESS / 2.0 + RoofMaker.OVERHANG
		var outer := -way * (half + RoofMaker.OVERHANG)
		_slope(at.call(from, outer, eave), at.call(to, outer, eave), at.call(to, way * half, base + rise))
		_slope(at.call(from, outer, eave), at.call(to, way * half, base + rise), at.call(from, way * half, base + rise))
		_solid.color = walls
		for end in 2:
			# The wall under each end of it, which stands on the outline as walls here do.
			var s := rect.end[axis] if end else rect.position[axis]
			var out: Vector3 = (at.call(s + 1.0, 0.0, 0.0) - at.call(s, 0.0, 0.0)) * (1.0 if end else -1.0)
			_tri(at.call(s, -way * half, base), at.call(s, way * half, base), at.call(s, way * half, base + rise), out, Vector2(BLIND, 0.0), Vector2(BLIND, 0.0), Vector2(BLIND, 0.0))
		_solid.color = covered
		return
	# As low as the eaves hang past the wall.
	var low := base - rise / half * RoofMaker.OVERHANG
	var wide := half + RoofMaker.OVERHANG
	var eaves := [rect.position[axis], rect.end[axis]]
	var ridge := [rect.position[axis], rect.end[axis]]
	for end in 2:
		var out := 1.0 if end else -1.0
		var face: float = eaves[end] + out * MapChunk.WALL_THICKNESS / 2.0
		match block.ends[end]:
			RoofMaker.End.GABLE:
				eaves[end] = face + out * RoofMaker.OVERHANG
				ridge[end] = eaves[end]
				_solid.color = walls
				# The wall here has no thickness and stands on the outline, so the
				# gable does too, or a gap would show between them.
				var flush: float = face - out * MapChunk.WALL_THICKNESS / 2.0
				var way: Vector3 = (at.call(flush + out, 0.0, 0.0) - at.call(flush, 0.0, 0.0)).normalized()
				_tri(at.call(flush, -half, base), at.call(flush, half, base), at.call(flush, 0.0, base + rise), way, Vector2(BLIND, 0.0), Vector2(BLIND, 0.0), Vector2(BLIND, 0.0))
				_solid.color = covered
			RoofMaker.End.HIP:
				# As steep as the sides, unless the two hips would pass each other.
				var length: float = rect.size[axis] + MapChunk.WALL_THICKNESS
				var run := minf(half, length * (0.5 if block.ends[1 - end] == RoofMaker.End.HIP else 0.8))
				ridge[end] = face - out * run
				eaves[end] = face + out * RoofMaker.OVERHANG * run / half
				_slope(at.call(eaves[end], -wide, low), at.call(eaves[end], wide, low), at.call(ridge[end], 0.0, base + rise))
	for side: float in [-1.0, 1.0]:
		var top_from: Vector3 = at.call(ridge[0], 0.0, base + rise)
		var top_to: Vector3 = at.call(ridge[1], 0.0, base + rise)
		_slope(at.call(eaves[0], side * wide, low), at.call(eaves[1], side * wide, low), top_to)
		_slope(at.call(eaves[0], side * wide, low), top_to, top_from)


## A piece of a roof, facing up whichever way its corners go round.
func _slope(a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1.0e-8:
		return
	normal = normal.normalized()
	_tri(a, b, c, normal if normal.y > 0.0 else -normal, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)


## Adds triangles made for a chunk's walls (see building_walls.gdshader), in the color
## that they would have from afar.
func _take_walls(parts: MeshBuilder) -> void:
	for i in range(0, parts.vertices.size() - 2, 3):
		_solid.color = _look.wall(int(parts.uv2s[i].y + 0.5), parts.colors[i])
		var a := parts.vertices[i]
		var b := parts.vertices[i + 1]
		var c := parts.vertices[i + 2]
		_tri(a, b, c, parts.normals[i], Vector2(BLIND, 0.0), Vector2(BLIND, 0.0), Vector2(BLIND, 0.0))


## Adds a triangle whose front faces `normal`, in the present color, for the present chunk.
func _tri(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	# The side seen is the one that the corners go round clockwise.
	if (b - a).cross(c - a).dot(normal) > 0.0:
		var corner := b
		b = c
		c = corner
		var uv := ub
		ub = uc
		uc = uv
	_solid.vertices.push_back(a)
	_solid.vertices.push_back(b)
	_solid.vertices.push_back(c)
	_solid.uvs.push_back(ua)
	_solid.uvs.push_back(ub)
	_solid.uvs.push_back(uc)
	for i in 3:
		_solid.normals.push_back(normal)
		_solid.colors.push_back(_solid.color)
		_solid.uv2s.push_back(_owner)


# --- Trees ---

## A card for each tree, as wide and as high as the tree. Every corner of a card is at
## the foot of its tree, and UV says how far from there the shader is to move it.
func _add_trees(world: WorldMap, chunk: Vector2i) -> void:
	_owner = Vector2(chunk)
	for tree: Dictionary in world.trees_in(chunk):
		var species := SPECIES.find(tree.get("species", "maple"))
		if species < 0:
			continue
		trees += 1
		var foot := Vector3(tree.at.x, 0.0, tree.at.y)
		var half: float = tree.radius * TREE_ROOM
		var high: float = tree.height * TREE_ROOM
		# The same draws as TreeKit.build() makes for the tree's own color.
		var recipe: Dictionary = TreeKit.SPECIES[SPECIES[species]]
		_rng.seed = tree.get("seed", hash(tree.at))
		_rng.randf()
		var tint: Color = recipe.tint.lightened(_rng.randf_range(-0.08, 0.08))
		tint.h += _rng.randf_range(-0.025, 0.02)
		# Half is the color of the picture, so that a tree can be lighter than it too.
		var shade := Color(tint.r / recipe.tint.r, tint.g / recipe.tint.g, tint.b / recipe.tint.b) * 0.5
		# Every other tree is its picture the other way round.
		var turned: int = tree.get("seed", 0) & 1
		_cards.color = Color(shade.r, shade.g, shade.b, (species * 2 + turned + 0.5) / 16.0)
		for corner: Vector2 in [Vector2(-half, 0.0), Vector2(half, 0.0), Vector2(half, high), Vector2(-half, 0.0), Vector2(half, high), Vector2(-half, high)]:
			_cards.vertices.push_back(foot)
			_cards.normals.push_back(Vector3.UP)
			_cards.colors.push_back(_cards.color)
			_cards.uvs.push_back(corner)
			_cards.uv2s.push_back(_owner)
