class_name FarCell
extends Node3D
## One square of the far view (see FarView): all that stands on SIZE by SIZE chunks, as
## two meshes. "Solid" holds roads, water and land as flat patches. "Cards" holds what is
## flat and stands up: a card for each tree and for each part of a building, which
## far_cards.gdshader turns to the camera.
##
## A cell near the player is `solid`: its buildings are in "Solid" too, as bare walls under
## a plain roof. A card that faces the camera looks wrong from close by, when the player
## walks past it. Which of the two is drawn goes by how far off a building's chunk is
## (FarView.FLAT_FROM). The other cells have the cards alone, and that is most of them.
## A solid cell also has "Lines": its power poles and their cables, which are too thin to
## be seen from farther off.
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
## A part with a flat roof whose outline fills less of the box around it than this is
## several cards, one for each of this many strips of it. An L is then not seen as a block.
const BOXY := 0.8
const STRIPS := 3
## The corners of a card: which side, and foot or top.
## How far the edges of a chunk's ground hang down, where the world has hills.
const GROUND_SKIRT := 6.0
## How far below the lowest ground at its corners a building's walls reach.
const FOOTING := 0.3
## Straight pieces that a cable is drawn in: PowerLines.PIECES would be wasted this far off.
const CABLE_PIECES := 3
const CORNERS: Array[Vector2] = [Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(-1.0, 0.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]

var cell: Vector2i
## Whether its buildings are there as plain shapes too, and not as cards alone.
var solid := false
## How many buildings, trees and cards of buildings it shows, for whoever measures.
var buildings := 0
var trees := 0
var cards := 0
var poles := 0

var _look: FarLook
var _jobs: Array[Callable] = []
## What is being made: the flat ground with or without buildings on it, and the cards,
## which are made once.
var _solid: MeshBuilder
var _solid_next := false
var _cards: MeshBuilder
## What a card's vertices carry besides (see far_cards.gdshader). Trees have nothing here.
var _box := PackedFloat32Array()
var _roof := PackedFloat32Array()
var _roof_color := PackedByteArray()
## Power poles and cables as lines for far_lines.gdshader, and which of their corners
## make its triangles. Only a `solid` cell has them.
var _lines: MeshBuilder
var _line_corners := PackedInt32Array()
## How far a card reaches from the one spot that all its vertices are at.
var _reach := TREE_REACH
## The chunk whose things are being added, as vertices carry it.
var _owner := Vector2.ZERO
## How high the floor of the building being added is, and how far its walls go on down
## from there to reach the ground, which is not level under it (see Terrain).
var _ground := 0.0
var _drop := 0.0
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


## Gets ready to make a cell, with its buildings as plain shapes too if it is to be
## `solid`. Call work() until it returns true, then show_with().
func start(world: WorldMap, at: Vector2i, look: FarLook, with_shapes: bool) -> void:
	cell = at
	name = "Far%d_%d" % [at.x, at.y]
	_look = look
	_cards = MeshBuilder.new()
	_plan(world, with_shapes)


## Gets ready to make "Solid" again, with the buildings or without. What is shown stays
## as it is until work() returns true and show_with() is called.
func remake(world: WorldMap, with_shapes: bool) -> void:
	_plan(world, with_shapes)


## Drops what remake() began.
func cancel() -> void:
	_jobs.clear()
	_solid = null
	_lines = null


func _plan(world: WorldMap, with_shapes: bool) -> void:
	_jobs.clear()
	_solid = MeshBuilder.new()
	_solid_next = with_shapes
	_lines = MeshBuilder.new() if with_shapes else null
	_line_corners = PackedInt32Array()
	poles = 0
	for chunk in chunks_of(cell):
		if with_shapes:
			_jobs.append(_add_lines.bind(world, chunk))
		_jobs.append(_add_ground.bind(world, chunk))
		_jobs.append(_add_land.bind(world, chunk))
		_jobs.append(_add_roads.bind(world, chunk))
		if _cards:
			_jobs.append(_add_trees.bind(world, chunk))
		for id in world.buildings_in(chunk):
			if world.owners[id] == chunk and world.buildings[id].size() >= 3:
				if _cards or with_shapes or _has_steeple(world, id):
					_jobs.append(_add_building.bind(world, id, with_shapes))


## Makes more of it until a time in microseconds. True once all is made.
func work(until: int) -> bool:
	while not _jobs.is_empty():
		_jobs.pop_front().call()
		if Time.get_ticks_usec() >= until:
			break
	return _jobs.is_empty()


## Puts what was made on the screen, in place of what was there. `near_cards` is for a
## cell whose buildings are also there as plain shapes.
func show_with(shapes: Material, far_cards: Material, near_cards: Material, lines: Material) -> void:
	solid = _solid_next
	_put("Solid", _solid.commit() if _solid else null, shapes, 0.0)
	_solid = null
	# Its lines are widened on the screen, by less than a meter.
	_put("Lines", _commit_lines(), lines, 1.0)
	_lines = null
	if _cards:
		_put("Cards", _commit_cards(), far_cards, _reach)
		_cards = null
	var drawn: MeshInstance3D = get_node_or_null("Cards")
	if drawn:
		drawn.material_override = near_cards if solid else far_cards


func _put(part: String, mesh: ArrayMesh, material: Material, reach: float) -> void:
	var drawn: MeshInstance3D = get_node_or_null(part)
	if mesh == null:
		if drawn:
			drawn.free()
		return
	if drawn == null:
		drawn = MeshInstance3D.new()
		drawn.name = part
		# The sun's shadows end long before the far view begins.
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(drawn)
	drawn.mesh = mesh
	drawn.material_override = material
	drawn.extra_cull_margin = reach


func _commit_cards() -> ArrayMesh:
	if _cards.vertices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _cards.vertices
	arrays[Mesh.ARRAY_NORMAL] = _cards.normals
	arrays[Mesh.ARRAY_COLOR] = _cards.colors
	arrays[Mesh.ARRAY_TEX_UV] = _cards.uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _cards.uv2s
	arrays[Mesh.ARRAY_CUSTOM0] = _box
	arrays[Mesh.ARRAY_CUSTOM1] = _roof
	arrays[Mesh.ARRAY_CUSTOM2] = _roof_color
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
			| (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT))
	_box = PackedFloat32Array()
	_roof = PackedFloat32Array()
	_roof_color = PackedByteArray()
	return mesh


func _commit_lines() -> ArrayMesh:
	if _lines == null or _line_corners.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _lines.vertices
	arrays[Mesh.ARRAY_NORMAL] = _lines.normals
	arrays[Mesh.ARRAY_COLOR] = _lines.colors
	arrays[Mesh.ARRAY_TEX_UV] = _lines.uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _lines.uv2s
	arrays[Mesh.ARRAY_INDEX] = _line_corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_line_corners = PackedInt32Array()
	return mesh


# --- Power lines ---

## The power poles of a chunk and the cables it draws, as MapChunk has them, but each a
## thick line (see far_lines.gdshader). They stand on the far view's ground.
func _add_lines(world: WorldMap, chunk: Vector2i) -> void:
	_owner = Vector2(chunk)
	for pole: Dictionary in world.poles_in(chunk):
		poles += 1
		var rise := Vector3.UP * world.ground.far_at(pole.at)
		for stick in PowerLines.sticks_of(pole):
			_add_line(PackedVector3Array([stick[0] + rise, stick[1] + rise]), stick[2], stick[3])
	for cable in world.cables_in(chunk):
		var lines := PowerLines.hang(cable[0], cable[1], Vector2(world.ground.far_at(cable[0].at), world.ground.far_at(cable[1].at)), CABLE_PIECES)
		for i in lines.size():
			_add_line(lines[i], PowerLines.HOOKS[i][2], PowerLines.Stick.CABLE)


## A line through some points, half as thick as told, with two corners at each point.
func _add_line(points: PackedVector3Array, half: float, stick: PowerLines.Stick) -> void:
	var first := _lines.vertices.size()
	var made_of := 0.0 if stick == PowerLines.Stick.CABLE else (1.0 if stick == PowerLines.Stick.CAN else 0.5)
	var upright := 1.0 if stick == PowerLines.Stick.POST or stick == PowerLines.Stick.CAN else 0.0
	for i in points.size():
		# The same at a point for the pieces on both sides of it, so that they meet.
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		for side: float in [-1.0, 1.0]:
			_lines.vertices.push_back(points[i])
			_lines.normals.push_back(way)
			_lines.colors.push_back(Color(made_of, upright, 0.0))
			_lines.uvs.push_back(Vector2(side, half))
			_lines.uv2s.push_back(_owner)
		if i > 0:
			var at := first + i * 2
			_line_corners.append_array([at - 2, at, at + 1, at - 2, at + 1, at - 1])


# --- The ground ---

## The bare ground of a chunk, where the world has hills. A level world has one plane
## under all of it (see Town), and needs none here.
func _add_ground(world: WorldMap, chunk: Vector2i) -> void:
	if world.ground.is_level():
		return
	_owner = Vector2(chunk)
	_solid.color = FarLook.stored(_look.ground, FarLook.Kind.GROUND)
	var faces := world.ground.faces_of(chunk, true, GROUND_SKIRT)
	for i in range(0, faces.size(), 3):
		var normal := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).normalized()
		_tri(faces[i], faces[i + 1], faces[i + 2], normal, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)


func _add_land(world: WorldMap, chunk: Vector2i) -> void:
	_owner = Vector2(chunk)
	var from := _solid.vertices.size()
	for area: Dictionary in world.areas_in(chunk):
		if WorldMap.HIDDEN_AREAS.has(area.kind):
			continue
		var water: bool = area.kind == "water"
		_solid.color = _look.water if water else _look.land(WorldMap.AREA_COLORS[area.kind])
		_add_flat(area.polygon, WATER if water else LAND)
	_solid.color = _look.water
	for stream: Dictionary in world.streams_in(chunk):
		_add_strip(stream.points, stream.width / 2.0, WATER)
	world.ground.drape(_solid, from, true)


func _add_roads(world: WorldMap, chunk: Vector2i) -> void:
	_owner = Vector2(chunk)
	var from := _solid.vertices.size()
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
	world.ground.drape(_solid, from, true, true)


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

static func _has_steeple(world: WorldMap, id: int) -> bool:
	return BuildingDetails.STEEPLES.get(world.look_of(id).get("steeple", "none"), BuildingDetails.STEEPLES.none).color.a > 0.0


## A building: its cards if those are being made, and its plain shape if asked for.
func _add_building(world: WorldMap, id: int, with_shape: bool) -> void:
	_owner = Vector2(world.owners[id])
	# Where the building's floor is. The world is level for now, and whoever gives it
	# hills only has to say so here: shapes and cards both stand on this.
	_ground = world.ground.floor_of(id)
	_drop = 0.0
	if not world.ground.is_level():
		for corner in world.buildings[id]:
			_drop = maxf(_drop, _ground - world.ground.far_at(corner))
		_drop += FOOTING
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
	if _cards:
		buildings += 1
		_add_building_cards(roof, tops, walls, covered, rows if windows else 0.0)
	if with_shape:
		# Each part is a box of its own, from the ground up. Where a low wing stands
		# against the house, what they share is inside one of the two and not seen.
		for top: Dictionary in tops:
			var base := roof.walls_top(top.level)
			_solid.color = walls
			# A flat roof lies behind a low wall, which here is the wall itself going on up.
			_add_walls(top.outline, base + (RoofMaker.PARAPET if flat else 0.0), windows, rows)
			_solid.color = covered
			# Under a pitched roof this closes whatever its blocks leave open.
			_add_flat(top.outline, _ground + base + (0.06 if flat else 0.0))
		for block in roof.blocks:
			_add_roof_block(roof, block, walls)
	if _has_steeple(world, id):
		# Seen from far off more than anything else of a town, so it is the one detail
		# here. It is thin, and stays a shape however far off it is.
		var parts := MeshBuilder.new()
		Steeple.draw(world, id, parts, roof, finish)
		_take_walls(parts)


## The cards of a building: one for each block of its roof, with the walls under it, and
## one for each part that has no block, which is a box.
func _add_building_cards(roof: RoofMaker, tops: Array[Dictionary], walls: Color, covered: Color, rows: float) -> void:
	var corner := roof.in_world(Vector2.ZERO)
	var frame := Transform2D(roof.in_world(Vector2.RIGHT) - corner, roof.in_world(Vector2.DOWN) - corner, corner)
	var flat := roof.cover == RoofMaker.Cover.GRAVEL
	for block in roof.blocks:
		var rect: Rect2 = block.rect
		var axis: int = block.along
		var half_length: float = (rect.size[axis] + MapChunk.WALL_THICKNESS) / 2.0
		var half_width: float = (rect.size[1 - axis] + MapChunk.WALL_THICKNESS) / 2.0
		var more := 0
		var short := [0.0, 0.0]
		for end in 2:
			if block.lean == 0 and block.ends[end] == RoofMaker.End.GABLE:
				more |= 1 << end
			elif block.lean == 0 and block.ends[end] == RoofMaker.End.HIP:
				# As FarCell._add_roof_block() has it.
				short[end] = minf(half_width, half_length * 2.0 * (0.5 if block.ends[1 - end] == RoofMaker.End.HIP else 0.8))
		if block.lean != 0:
			# The shader counts left and right of the ridge's way, and across a block
			# whose ridge runs along the frame's other axis that is the other way round.
			more |= 4 if (block.lean > 0) == (axis == 0) else 8
		_add_card(frame * rect.get_center(), frame[axis], half_length, half_width, roof.walls_top(block.level), block.rise,
				short, more, -1.0 if block.cross else rows, walls, covered)
	for top: Dictionary in tops:
		if roof.blocks.any(func(block: Dictionary) -> bool: return block.level == top.level):
			continue
		var height := roof.walls_top(top.level) + (RoofMaker.PARAPET if flat else 0.0)
		for rect in _boxes_of(frame.affine_inverse() * (top.outline as PackedVector2Array)):
			_add_card(frame * rect.get_center(), frame.x, rect.size.x / 2.0, rect.size.y / 2.0, height, 0.0, [0.0, 0.0], 0, rows, walls, covered)


## The boxes that an outline is from afar, with its walls along the axes: the one around
## it, or one around each strip of it where that leaves too much out.
static func _boxes_of(outline: PackedVector2Array) -> Array[Rect2]:
	var around := _around(outline)
	var boxes: Array[Rect2] = [around]
	if absf(WorldMap._area(outline)) >= around.get_area() * BOXY:
		return boxes
	boxes.clear()
	var axis := 0 if around.size.x >= around.size.y else 1
	for i in STRIPS:
		var strip := around
		strip.position[axis] += around.size[axis] * i / STRIPS
		strip.size[axis] = around.size[axis] / STRIPS
		for piece in Geometry2D.intersect_polygons(outline, WorldMap._rect_polygon(strip)):
			if not Geometry2D.is_polygon_clockwise(piece):
				boxes.append(_around(piece))
	if boxes.is_empty():
		boxes.append(around)
	return boxes


static func _around(points: PackedVector2Array) -> Rect2:
	var around := Rect2(points[0], Vector2.ZERO)
	for point in points:
		around = around.expand(point)
	return around


## One card: a box with its middle at a spot, `half_length` along `way` and `half_width`
## across it, with walls up to `walls_top` and a roof that rises `rise` above them. What
## the rest is, far_cards.gdshader says.
func _add_card(middle: Vector2, way: Vector2, half_length: float, half_width: float, walls_top: float, rise: float, short: Array,
		more: int, rows: float, walls: Color, covered: Color) -> void:
	cards += 1
	_reach = maxf(_reach, maxf(half_length + half_width, maxf(walls_top + rise, _drop)))
	# The shader takes UV.y times the card's height as the height above the floor, so
	# below zero the card goes on down to the ground.
	var foot := -_drop / maxf(walls_top + rise, 0.01)
	for corner in CORNERS:
		_cards.vertices.push_back(Vector3(middle.x, _ground, middle.y))
		_cards.normals.push_back(Vector3.UP)
		_cards.colors.push_back(Color(walls.r, walls.g, walls.b, 1.0))
		_cards.uvs.push_back(Vector2(corner.x, corner.y if corner.y > 0.0 else foot))
		_cards.uv2s.push_back(_owner)
		_box.append_array([way.angle(), half_length, half_width, walls_top])
		_roof.append_array([rise, short[0], short[1], rows])
		_roof_color.append_array([roundi(covered.r * 255.0), roundi(covered.g * 255.0), roundi(covered.b * 255.0), more])


## The outside of the walls around an outline, from the ground up. Its insides are not
## drawn, so of two houses in a row only what stands out is seen. `rows` is how many
## rows of windows there are to each FLOOR_HEIGHT of wall. UV.y is the height above the
## ground as the windows count it, by which the shader also darkens the foot of the wall.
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
		# Below the floor UV.y is below zero, and the shader leaves windows out there.
		var low := _ground - _drop
		var high := _ground + top
		var foot := -_drop * rows
		_tri(Vector3(a.x, low, a.y), Vector3(b.x, low, b.y), Vector3(b.x, high, b.y), normal, Vector2(from, foot), Vector2(to, foot), Vector2(to, top * rows))
		_tri(Vector3(a.x, low, a.y), Vector3(b.x, high, b.y), Vector3(a.x, high, a.y), normal, Vector2(from, foot), Vector2(to, top * rows), Vector2(from, top * rows))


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
		return Vector3(spot.x, _ground + height, spot.y)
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
			_tri(at.call(s, -way * half, base), at.call(s, way * half, base), at.call(s, way * half, base + rise), out, Vector2(BLIND, base), Vector2(BLIND, base), Vector2(BLIND, base + rise))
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
				_tri(at.call(flush, -half, base), at.call(flush, half, base), at.call(flush, 0.0, base + rise), way, Vector2(BLIND, base), Vector2(BLIND, base), Vector2(BLIND, base + rise))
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
## that they would have from afar. They are not marked as walls, so they are never
## left out for a card.
func _take_walls(parts: MeshBuilder) -> void:
	var up := Vector3(0.0, _ground, 0.0)
	for i in range(0, parts.vertices.size() - 2, 3):
		_solid.color = _look.wall(int(parts.uv2s[i].y + 0.5), parts.colors[i])
		_solid.color.a = 1.0
		var a := parts.vertices[i] + up
		var b := parts.vertices[i + 1] + up
		var c := parts.vertices[i + 2] + up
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
		var foot := Vector3(tree.at.x, world.ground.far_at(tree.at), tree.at.y)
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
		for corner in CORNERS:
			_cards.vertices.push_back(foot)
			_cards.normals.push_back(Vector3.UP)
			_cards.colors.push_back(_cards.color)
			_cards.uvs.push_back(Vector2(corner.x * half, corner.y * high))
			_cards.uv2s.push_back(_owner)
			_box.append_array([0.0, 0.0, 0.0, 0.0])
			_roof.append_array([0.0, 0.0, 0.0, 0.0])
			_roof_color.append_array([0, 0, 0, 0])
