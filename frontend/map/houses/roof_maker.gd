class_name RoofMaker
extends RefCounted
## Makes one building's roof from its outline. Only drawn: nothing collides with it.
##
## How a pitched roof is made:
## 1. Each part of the building that is open at the top (WorldMap.tops_of()) is cut
##    into blocks, which are rectangles: the biggest one first, then its wings.
## 2. Every block gets a roof of its own: two slopes with a gable or a hip at each
##    end, or one slope where it leans against a higher wall.
## 3. The blocks overlap, and what lies under another slope is simply not seen. That
##    makes the valleys where a wing turns off, without working them out.
## A house that is one plain rectangle gets a gable across its roof, unless it is
## small. Shops, offices, schools and big blocks of flats get flat roofs.
##
## It all depends only on the place and the outline, so everyone sees the same roof.

## How far a roof sticks out past the outer face of the wall. More would hide the
## windows under it, and players who stand behind the house.
const OVERHANG := 0.28
## How thick its edge looks.
const EDGE := 0.17
## The low wall round a flat roof.
const PARAPET := 0.35
## The color of the top of that wall.
const COPING := Color("9f9b92")
## How steep roofs are: meters up for each meter in.
const PITCH := Vector2(0.42, 0.62)
const CHURCH_PITCH := 0.85
## The most a roof rises above its walls, and the highest its ridge may be on a
## building of up to three floors. Taller ones only go by the first.
const MOST_RISE := 4.6
const HIGHEST := 15.4
## The most a roof over a low wing rises beside the wall of the next floor, with a
## ridge and as a single slope.
const WING_RISE := 2.0
const LEAN_RISE := 1.1
## A side that faces north by more than this never gets a gable. It would hide the
## players behind it, and the camera cannot see it anyway. That is from before the game
## was seen in first person, so churches, which are known by their gables, go without.
const NORTH := 0.35
## Smaller leftovers of an outline than this get no block of their own. Real meters.
const MIN_BLOCK_AREA := 3.0
const MIN_BLOCK_SIDE := 1.2
const MOST_BLOCKS := 7
## A plain house at least this long and wide gets a gable across its roof. Real meters.
const CROSS_GABLE_ROOM := Vector2(7.5, 5.0)
## How much steeper that gable is than the roof it is on, so that it stands out.
const CROSS_STEEPER := 1.7
## How far back from the end of its block a gable follows the wall, as a part of the
## block's length. Walls are not quite square, and corners can be cut off.
const GABLE_DEPTH := 0.35
## How far a crooked wall can stick out past the end of a block. World units.
const CROOKED := 0.8
## The most a block is made wider for them. More would lift the eaves off the rest of
## the wall, and leave a gap there.
const MOST_WIDER := 0.4
## A building with flats has a pitched roof up to this footprint. Real square meters.
const PITCHED_FLATS := 420.0

## What covers a roof, as houses/roof.gdshader numbers it.
enum Cover { SHINGLES, SLATES, CLAY, GRAVEL, TRIM }
## The colors each cover comes in.
const COLORS := {
	Cover.SHINGLES: [Color("4b4d52"), Color("5d5248"), Color("6b5140"), Color("52594f"), Color("6a665f"), Color("734a3c")],
	Cover.SLATES: [Color("525c67"), Color("5c5f64"), Color("56605a"), Color("625d5c")],
	Cover.CLAY: [Color("8c5a48"), Color("7d5243"), Color("97705a")],
}
const GRAVEL_COLOR := Color("8d8982")
const TRIM_COLOR := Color("a39c8e")

enum End { GABLE, HIP, OPEN }

## Every block, in the building's own frame and world units: { "level", "rect",
## "along": the axis its ridge runs on, "rise", "ends": [End, End], "lean": -1 or 1
## for a single slope that is high on that side, else 0, "cross": true for a gable
## put across a plain roof }
var blocks: Array[Dictionary] = []
var cover := Cover.GRAVEL

var _rng := RandomNumberGenerator.new()
var _world: WorldMap
var _id: int
## From the world to the building's frame, in which its walls run along the axes, and back.
var _frame: Transform2D
var _to_world: Transform2D
var _pitch := 0.5
var _hipped := false
var _hipped_wings := false
var _color := GRAVEL_COLOR
## What the shader adds to the number of its cover, for how worn it is (see Decay).
var _worn := 0.0
## Where the roof being drawn may be, in the frame, and the height of its walls.
var _mask: Array[PackedVector2Array] = []
## The outside of its walls, which gables stand on, and the floor above, which hides them.
var _faces: Array[PackedVector2Array] = []
var _above: PackedVector2Array
var _base := 0.0
var _uv := Vector2.ZERO
var _roofs: MeshBuilder
var _walls: MeshBuilder
## What the walls below are made of, for gables and the low walls round flat roofs.
var _finish := {}


## True for buildings with a sloping roof, and false for those with a flat one.
static func is_pitched(world: WorldMap, id: int) -> bool:
	var kind := world.kind_of(id)
	if world.floors_of(id) > HouseRules.OWN_FLOORS and not kind in ["house", "church"]:
		return false # towers are flat on top
	return kind in ["house", "church"] or kind.is_empty() \
			or (kind == "flats" and WorldMap._area(world.buildings[id]) / (WorldMap.SCALE * WorldMap.SCALE) < PITCHED_FLATS)


## `tops` are the parts to put a roof on, for the far view, which knows them without the
## floor plan (see WorldMap.tops_from_afar()). Left out, they are those of WorldMap.tops_of().
func _init(world: WorldMap, id: int, tops: Array[Dictionary] = []) -> void:
	_world = world
	_id = id
	var outline := world.buildings[id]
	var vote := Vector2.ZERO
	for i in outline.size():
		var along := outline[i] - outline[i - 1]
		vote += Vector2.from_angle(along.angle() * 4.0) * along.length()
	# From the building's own corner, since far from the origin numbers get coarse.
	_to_world = Transform2D(vote.angle() / 4.0, outline[0])
	_frame = _to_world.affine_inverse()
	if not is_pitched(world, id):
		return
	_rng.seed = hash([world._place_seed(id), "roof"])
	var kind := world.kind_of(id)
	var luck := _rng.randf()
	cover = Cover.SHINGLES if luck < 0.6 else (Cover.SLATES if luck < 0.86 else Cover.CLAY)
	_color = COLORS[cover][_rng.randi() % COLORS[cover].size()].lightened(_rng.randf_range(0.06, 0.2))
	_pitch = CHURCH_PITCH if kind == "church" else _rng.randf_range(PITCH.x, PITCH.y)
	var style := _rng.randf()
	_hipped = style < 0.45 and kind != "church"
	_hipped_wings = style < 0.2 and kind != "church"
	if tops.is_empty():
		tops = world.tops_of(id)
	for top: Dictionary in tops:
		_cut_blocks(top, top.level == tops[-1].level)


## Adds the roof to a chunk's meshes. What closes its gables goes with the walls.
func draw(roofs: MeshBuilder, walls: MeshBuilder) -> void:
	_roofs = roofs
	_walls = walls
	_finish = Decay.outside_of(_world, _id)
	_worn = Decay.wear_of(_world, _id) / 100.0
	_walls.color = _finish.color
	for top: Dictionary in _world.tops_of(_id):
		_base = walls_top(top.level)
		# It goes with the floor above, which fades away when the player comes in.
		_uv = Vector2(top.level + 1, _id)
		if cover == Cover.GRAVEL:
			_draw_flat(top)
			continue
		var shape: PackedVector2Array = _frame * (top.outline as PackedVector2Array)
		_mask = _room_for(shape, top.above)
		_above = _frame * (top.above as PackedVector2Array)
		_faces = Geometry2D.offset_polygon(shape, MapChunk.WALL_THICKNESS / 2.0, Geometry2D.JOIN_MITER)
		var bare: Array[PackedVector2Array] = [shape]
		for block in blocks:
			if block.level == top.level:
				_draw_block(block)
				bare = WorldMap._cut_out(bare, WorldMap._rect_polygon(block.rect))
		if not blocks.any(func(block: Dictionary) -> bool: return block.level == top.level):
			# Only a ledge, where the floor above stands back a little. It covers the
			# wall and has no eaves.
			for lid in Geometry2D.offset_polygon(shape, MapChunk.WALL_THICKNESS / 2.0, Geometry2D.JOIN_MITER):
				_add_slope(lid, Vector2.ZERO, 0.01, Vector2.DOWN, func(_a: Vector2, _b: Vector2) -> bool: return false)
			continue
		for piece in bare:
			# Slivers along the walls are under the eaves.
			for wide in Geometry2D.offset_polygon(piece, -0.12, Geometry2D.JOIN_MITER):
				# Beside a higher wall it is only a ledge.
				var eaves: bool = top.above.is_empty()
				for lid in Geometry2D.offset_polygon(wide, 0.12 + MapChunk.WALL_THICKNESS / 2.0 + (OVERHANG if eaves else 0.0), Geometry2D.JOIN_MITER):
					_add_slope(lid, Vector2.ZERO, 0.01, Vector2.DOWN, func(_a: Vector2, _b: Vector2) -> bool: return eaves)


# --- For what is built onto it ---

## Its color and cover, as its vertices carry them. Shingles for one that is flat.
func look() -> Color:
	return Color(COLORS[Cover.SHINGLES][0], Cover.SHINGLES / 10.0) if cover == Cover.GRAVEL else Color(_color, cover / 10.0)


## The color of what covers it, as `look` has it for all but a flat one.
func cover_color() -> Color:
	return _color


## Where in the world a point of the building's frame is, in which `blocks` are.
func in_world(point: Vector2) -> Vector2:
	return _to_world * point


## How high the walls of a floor are: those under the highest roof, unless another is asked for.
func walls_top(level := -1) -> float:
	if level < 0:
		level = _world.floors_seen(_id) - 1
	return level * HousePlan.FLOOR_HEIGHT + (_world.wall_height(_id) if level == 0 else MapChunk.WALL_HEIGHT)


## How many meters it climbs for each meter in.
func steepness() -> float:
	return _steepness(blocks[0]) if not blocks.is_empty() and not blocks[0].lean else 1.0


## The gable over a spot on a wall: { "middle": the spot right under its tip, "half": half
## its width, "rise" }, or nothing where there are eaves.
func gable_over(spot: Vector2, out: Vector2) -> Dictionary:
	var here := _frame * spot
	var way := _frame.basis_xform(out)
	for block in blocks:
		var axis: int = block.along
		var end := int(way[axis] > 0.0)
		var rect: Rect2 = block.rect
		var tip := rect.get_center()
		tip[axis] = (rect.end if end else rect.position)[axis]
		if block.lean or absf(way[axis]) < 0.9 or block.ends[end] != End.GABLE or absf(tip[axis] - here[axis]) > 1.5 \
				or absf(tip[1 - axis] - here[1 - axis]) > rect.size[1 - axis] / 2.0:
			continue
		return { "middle": _to_world * tip, "half": (rect.size[1 - axis] + MapChunk.WALL_THICKNESS) / 2.0, "rise": block.rise }
	return {}


## Where a steeple stands: { "at", "height", "sink": how far its foot goes down into the
## roof }. That is on the ridge, `back` behind the front wall, or on a flat roof.
func ridge_near(spot: Vector2, out: Vector2, back: float) -> Dictionary:
	if blocks.is_empty():
		return { "at": spot - out * back, "height": walls_top(), "sink": 0.1 }
	var block := blocks[0]
	for other in blocks:
		if other.level > block.level:
			block = other
	var axis: int = block.along
	var here := _frame * (spot - out * back)
	var rect: Rect2 = block.rect
	var at := rect.get_center()
	at[axis] = clampf(here[axis], minf(rect.position[axis] + back, at[axis]), maxf(rect.end[axis] - back, at[axis]))
	var height := walls_top(block.level)
	# Down to where the slopes are at its sides, however it is turned.
	return { "at": _to_world * at, "height": height + block.rise, "sink": minf(back * 1.2 * _steepness(block), block.rise) }


# --- From the outline to blocks ---

func _cut_blocks(top: Dictionary, highest: bool) -> void:
	var outline: PackedVector2Array = _frame * (top.outline as PackedVector2Array)
	var above: PackedVector2Array = _frame * (top.above as PackedVector2Array)
	var made: Array[Dictionary] = []
	var pitch := _pitch
	var most := minf(MOST_RISE, HIGHEST - walls_top(top.level)) if top.level < HouseRules.OWN_FLOORS else MOST_RISE
	for found in rectangles(outline):
		var rect: Rect2 = found.rect
		var fresh: Rect2 = found.fresh
		var axis := 0 if rect.size.x >= rect.size.y else 1
		var block := { "level": top.level, "rect": rect, "along": axis, "ends": [End.GABLE, End.GABLE], "lean": 0, "cross": false }
		var cap := most
		var wall := _side_against(rect, above)
		if wall != Vector2i.ZERO:
			var wall_axis := 0 if wall.x != 0 else 1
			if rect.size[1 - wall_axis] >= rect.size[wall_axis] * 0.8:
				block.along = 1 - wall_axis
				block.lean = wall[wall_axis]
				cap = LEAN_RISE
			else:
				block.along = wall_axis
				block.ends[int(wall[wall_axis] > 0)] = End.OPEN
				cap = WING_RISE
		elif not above.is_empty():
			cap = WING_RISE
		elif not made.is_empty():
			_turn_off(block, fresh, made)
			# As steep as the main roof, or it would show through its slopes.
			pitch = _steepness(made[0])
			cap = made[0].rise * 0.94
		var span: float = block.rect.size[1 - block.along] + MapChunk.WALL_THICKNESS
		block.rise = minf(span * pitch / (1.0 if block.lean else 2.0), cap)
		for end in 2:
			if block.ends[end] == End.GABLE and block.lean == 0:
				block.ends[end] = _end_of(block, end, _hipped if made.is_empty() else _hipped_wings, outline)
		made.append(block)
	if highest and made.size() == 1 and _world.kind_of(_id) == "house":
		_add_cross_gable(made)
	blocks.append_array(made)


## The rectangles that make up an outline whose walls run along the axes, biggest
## first: [{ "rect", "fresh": the part no earlier one covers }]. A wing's reaches
## through the blocks it is attached to as far as the outline allows. World units.
static func rectangles(outline: PackedVector2Array) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var real := Transform2D(0.0, Vector2.ONE / WorldMap.SCALE, 0.0, Vector2.ZERO) * outline
	var xs := HousePlan._lines(real, 0)
	var ys := HousePlan._lines(real, 1)
	var columns := xs.size() - 1
	var rows := ys.size() - 1
	var inside := []
	var free := []
	for row in rows:
		var line := PackedByteArray()
		for column in columns:
			var low := Vector2(xs[column], ys[row])
			var size := Vector2(xs[column + 1], ys[row + 1]) - low
			var hits := 0
			for sample: Vector2 in [Vector2(0.5, 0.5), Vector2(0.15, 0.15), Vector2(0.85, 0.15), Vector2(0.85, 0.85), Vector2(0.15, 0.85)]:
				hits += int(Geometry2D.is_point_in_polygon(low + size * sample, real))
			line.append(int(hits >= 3))
		inside.append(line)
		free.append(line.duplicate())
	while found.size() < MOST_BLOCKS:
		var best := Rect2i()
		var best_score := 0.0
		for top in rows:
			var open := PackedByteArray()
			open.resize(columns)
			open.fill(1)
			# The area not covered yet in each column, from `top` down.
			var fresh := PackedFloat32Array()
			fresh.resize(columns)
			for bottom in range(top, rows):
				var height := ys[bottom + 1] - ys[bottom]
				var start := -1
				var gain := 0.0
				for column in columns + 1:
					if column < columns:
						open[column] = open[column] & inside[bottom][column]
						fresh[column] += free[bottom][column] * height * (xs[column + 1] - xs[column])
					if column < columns and open[column]:
						if start < 0:
							start = column
							gain = 0.0
						gain += fresh[column]
					elif start >= 0:
						var size := Vector2(xs[column] - xs[start], ys[bottom + 1] - ys[top])
						# Of those that cover as much, the biggest.
						var score := gain + size.x * size.y * 0.001
						if gain >= MIN_BLOCK_AREA and score > best_score and minf(size.x, size.y) >= MIN_BLOCK_SIDE:
							best = Rect2i(start, top, column - start, bottom + 1 - top)
							best_score = score
						start = -1
		if best_score == 0.0:
			break
		var low := Vector2(INF, INF)
		var high := -low
		for row in range(best.position.y, best.end.y):
			for column in range(best.position.x, best.end.x):
				if free[row][column]:
					low = low.min(Vector2(xs[column], ys[row]))
					high = high.max(Vector2(xs[column + 1], ys[row + 1]))
					free[row][column] = 0
		var rect := Rect2(xs[best.position.x], ys[best.position.y], 0, 0).expand(Vector2(xs[best.end.x], ys[best.end.y]))
		found.append({ "rect": _reach_out(rect, real), "fresh": Rect2(low, high - low) })
	for one in found:
		for key: String in ["rect", "fresh"]:
			one[key] = Rect2(one[key].position * WorldMap.SCALE, one[key].size * WorldMap.SCALE)
	return found


## Moves a rectangle's sides out to the farthest of the corners each stands for, so
## that slightly slanted walls are still under it.
static func _reach_out(rect: Rect2, outline: PackedVector2Array) -> Rect2:
	var low := rect.position
	var high := rect.end
	var near := rect.grow(0.56)
	for point in outline:
		if not near.has_point(point):
			continue
		for axis in 2:
			if point[axis] < rect.position[axis] + 0.01:
				low[axis] = minf(low[axis], point[axis])
			elif point[axis] > rect.end[axis] - 0.01:
				high[axis] = maxf(high[axis], point[axis])
	return Rect2(low, high - low)


## The side of a rectangle that stands against a higher part of the building, as a
## step that way, or zero.
static func _side_against(rect: Rect2, above: PackedVector2Array) -> Vector2i:
	if above.is_empty():
		return Vector2i.ZERO
	var best := Vector2i.ZERO
	var most := 0.0
	for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var axis := 0 if way.x != 0 else 1
		var hits := 0
		for i in 9:
			var spot := rect.position + rect.size * (i + 0.5) / 9.0
			spot[axis] = (rect.end[axis] if way[axis] > 0 else rect.position[axis]) + way[axis] * 0.7
			hits += int(Geometry2D.is_point_in_polygon(spot, above))
		var length := rect.size[1 - axis] * hits / 9.0
		if hits >= 5 and length > most:
			most = length
			best = way
	return best


## How many meters a block with two slopes climbs for each meter in.
static func _steepness(block: Dictionary) -> float:
	return block.rise / (block.rect.size[1 - block.along] + MapChunk.WALL_THICKNESS) * 2.0


## Points a wing's ridge the way the wing sticks out, and ends it inside the block it
## turns off from: at that one's ridge, as any further it would come out on the other
## side, or just inside its end when both run the same way.
static func _turn_off(block: Dictionary, fresh: Rect2, made: Array[Dictionary]) -> void:
	var rect: Rect2 = block.rect
	var from := made[0]
	var most := 0.0
	for other in made:
		var shared: float = rect.grow(0.5).intersection(other.rect).get_area()
		if shared > most:
			most = shared
			from = other
	var before: Vector2 = from.rect.position - fresh.position
	var after: Vector2 = fresh.end - from.rect.end
	var axis := 0 if maxf(before.x, after.x) > maxf(before.y, after.y) else 1
	block.along = axis
	# Only as wide as what sticks out, unless that would leave a mere strip.
	if fresh.size[1 - axis] > MIN_BLOCK_SIDE * WorldMap.SCALE:
		rect.position[1 - axis] = maxf(rect.position[1 - axis], fresh.position[1 - axis] - 0.6)
		rect.size[1 - axis] = minf(block.rect.end[1 - axis], fresh.end[1 - axis] + 0.6) - rect.position[1 - axis]
	block.rect = rect
	if before[axis] > 0.6 and after[axis] > 0.6:
		return # it sticks out on both sides
	var low := before[axis] > after[axis]
	var inside: float = from.rect.get_center()[axis]
	if from.along == axis:
		var deep: float = minf(from.rect.size[1 - axis], from.rect.size[axis]) / 2.0
		inside = from.rect.position[axis] + deep if low else from.rect.end[axis] - deep
	if inside <= rect.position[axis] + 0.1 or inside >= rect.end[axis] - 0.1:
		return
	if low:
		rect.size[axis] = inside - rect.position[axis]
	else:
		rect.size[axis] = rect.end[axis] - inside
		rect.position[axis] = inside
	block.rect = rect
	block.ends[int(low)] = End.OPEN


## What an end of a block looks like.
func _end_of(block: Dictionary, end: int, hipped: bool, outline: PackedVector2Array) -> End:
	var rect: Rect2 = block.rect
	var out := Vector2.ZERO
	out[block.along] = 1.0 if end else -1.0
	var buried := 0
	for i in 5:
		var spot := rect.position + rect.size * (i + 0.5) / 5.0
		spot[block.along] = (rect.end if end else rect.position)[block.along] + out[block.along] * 0.9
		buried += int(Geometry2D.is_point_in_polygon(spot, outline))
	if buried == 5:
		return End.OPEN
	var north := _to_world.basis_xform(out).y < -NORTH and _world.kind_of(_id) != "church"
	return End.HIP if hipped or north else End.GABLE


## Gives a plain house's roof one turn: a lower gable from its ridge to one side, the
## front if it can.
func _add_cross_gable(made: Array[Dictionary]) -> void:
	var main := made[0]
	var rect: Rect2 = main.rect
	var axis: int = main.along
	var room := CROSS_GABLE_ROOM * WorldMap.SCALE
	if rect.size[axis] < room.x or rect.size[1 - axis] < room.y:
		return
	var at := rect.position[axis] + rect.size[axis] * (0.3 if _rng.randf() < 0.5 else 0.7)
	var side := 1 if _rng.randf() < 0.5 else -1
	for wall in _world.walls_of(_id):
		if wall.door and wall.get("front", false):
			var door: Vector2 = _frame * (wall.door_at as Vector2)
			var off := door - rect.get_center()
			if absf(off[1 - axis]) > rect.size[1 - axis] * 0.4:
				side = 1 if off[1 - axis] > 0.0 else -1
				at = door[axis]
	var out := Vector2.ZERO
	out[1 - axis] = side
	if _to_world.basis_xform(out).y < -NORTH:
		side = -side
	var width := minf(rect.size[axis] * _rng.randf_range(0.34, 0.46), rect.size[1 - axis] * 0.8)
	at = clampf(at, rect.position[axis] + width * 0.5 + 0.8, rect.end[axis] - width * 0.5 - 0.8)
	var low := Vector2.ZERO
	var high := Vector2.ZERO
	low[axis] = at - width / 2.0
	high[axis] = at + width / 2.0
	var ridge := rect.get_center()[1 - axis]
	low[1 - axis] = ridge if side > 0 else rect.position[1 - axis]
	high[1 - axis] = rect.end[1 - axis] if side > 0 else ridge
	made.append({ "level": main.level, "rect": Rect2(low, high - low), "along": 1 - axis, "lean": 0, "cross": true,
			"rise": minf((width + MapChunk.WALL_THICKNESS) / 2.0 * _steepness(main) * CROSS_STEEPER, main.rise * 0.94),
			"ends": [End.OPEN, End.GABLE] if side > 0 else [End.GABLE, End.OPEN] })


# --- From blocks to triangles ---

## Where a roof over a shape may be: a little past its walls, but not in the floor
## above or in a neighbour.
func _room_for(shape: PackedVector2Array, above: PackedVector2Array) -> Array[PackedVector2Array]:
	var room := Geometry2D.offset_polygon(shape, MapChunk.WALL_THICKNESS / 2.0 + OVERHANG, Geometry2D.JOIN_MITER)
	if not above.is_empty():
		room = WorldMap._cut_out(room, _frame * above)
	for other in _world.buildings_near(_world.bounds[_id].grow(OVERHANG * 2.0)):
		if other != _id:
			# Neighbours on the map can overlap a little. Both keep their whole roof.
			for part in Geometry2D.clip_polygons(_frame * _world.buildings[other], shape):
				room = WorldMap._cut_out(room, part)
	return room


func _draw_block(block: Dictionary) -> void:
	var rect: Rect2 = block.rect
	var axis: int = block.along
	if block.lean == 0 and not block.cross:
		rect = _over_crooked_sides(rect, axis)
	var half: float = (rect.size[1 - axis] + MapChunk.WALL_THICKNESS) / 2.0
	var middle := rect.get_center()[1 - axis]
	var rise: float = block.rise
	# A point `s` along the ridge and `t` to its side.
	var at := func(s: float, t: float) -> Vector2: return Vector2(s, middle + t) if axis == 0 else Vector2(middle + t, s)
	var up_side: Vector2 = at.call(0.0, 1.0) - at.call(0.0, 0.0)
	var up_end: Vector2 = at.call(1.0, 0.0) - at.call(0.0, 0.0)
	var from: float = rect.position[axis]
	var to: float = rect.end[axis]
	if block.lean:
		# Turned so that it climbs towards t = half.
		var climb := rise / (half * 2.0)
		var way: float = block.lean
		from -= MapChunk.WALL_THICKNESS / 2.0
		to += MapChunk.WALL_THICKNESS / 2.0
		var low: float = -way * (half + OVERHANG)
		_add_slope([at.call(from - OVERHANG, low), at.call(to + OVERHANG, low), at.call(to + OVERHANG, way * half), at.call(from - OVERHANG, way * half)],
				up_side * way * climb, -(up_side * way * climb).dot(at.call(0.0, -way * half)), up_side * way,
				func(a: Vector2, b: Vector2) -> bool: return minf(absf(a[1 - axis] - middle - way * half), absf(b[1 - axis] - middle - way * half)) > 0.02)
		for s: float in [from, to]:
			_add_gable(at.call(s, -way * half), at.call(s, way * half), at.call(s, way * half), rise, up_end * (1.0 if s == to else -1.0), (to - from) * GABLE_DEPTH)
		return
	var climb := rise / half
	# Where the eaves and the ridge end.
	var eaves := [from, to]
	var ridge := [from, to]
	var slopes := [0.0, 0.0]
	for end in 2:
		var out := 1.0 if end else -1.0
		var face: float = eaves[end] + out * MapChunk.WALL_THICKNESS / 2.0
		match block.ends[end]:
			End.GABLE:
				face += out * _wall_past(at.call(face, -half), at.call(face, half), up_end * out)
				eaves[end] = face + out * OVERHANG
				ridge[end] = eaves[end]
				_add_gable(at.call(face, -half), at.call(face, half), at.call(face, 0.0), rise, up_end * out, (to - from) * GABLE_DEPTH)
			End.HIP:
				# As steep as the sides, unless the two hips would pass each other.
				var length: float = to - from + MapChunk.WALL_THICKNESS
				var run := minf(half, length * (0.5 if block.ends[1 - end] == End.HIP else 0.8))
				ridge[end] = face - out * run
				eaves[end] = face + out * OVERHANG * run / half
				slopes[end] = rise / run
	var wide := half + OVERHANG
	var hidden: Array[float] = []
	for end in 2:
		if block.ends[end] == End.OPEN:
			hidden.append(eaves[end])
	# The edges to draw are the eaves and gables, not where two slopes meet.
	var is_edge := func(a: Vector2, b: Vector2) -> bool:
		if absf(a[1 - axis] - middle) < 0.01 or absf(b[1 - axis] - middle) < 0.01:
			var level_end: bool = absf(a[axis] - b[axis]) < 0.01
			if not level_end or hidden.any(func(s: float) -> bool: return absf(a[axis] - s) < 0.01):
				return false
			return true
		return not hidden.any(func(s: float) -> bool: return absf(a[axis] - s) < 0.01 and absf(b[axis] - s) < 0.01)
	for side: float in [-1.0, 1.0]:
		_close_eaves(at.call(ridge[1], side * half), at.call(ridge[1], 0.0), rise, up_end, ridge[1] - ridge[0], up_side * side)
		var way := -up_side * side * climb
		_add_slope([at.call(eaves[0], side * wide), at.call(eaves[1], side * wide), at.call(ridge[1], 0.0), at.call(ridge[0], 0.0)],
				way, rise - way.dot(at.call(0.0, 0.0)), -up_side * side, is_edge)
	for end in 2:
		if block.ends[end] != End.HIP:
			continue
		var way: Vector2 = up_end * (-1.0 if end else 1.0) * slopes[end]
		_add_slope([at.call(eaves[end], -wide), at.call(eaves[end], wide), at.call(ridge[end], 0.0)], way, rise - way.dot(at.call(ridge[end], 0.0)), way.normalized(), is_edge)
		for side: float in [-1.0, 1.0]:
			_add_cap(at.call(eaves[end], side * wide), at.call(ridge[end], 0.0), -OVERHANG * climb, rise)
	_add_cap(at.call(ridge[0], 0.0), at.call(ridge[1], 0.0), rise, rise)


## One flat slope over a shape in the frame. Its height above the walls is
## `climb`.dot(place) + `start`, and its rows of tiles run across `uphill`. Edges for
## which `is_edge` is true get a board along them.
func _add_slope(shape: PackedVector2Array, climb: Vector2, start: float, uphill: Vector2, is_edge: Callable) -> void:
	var tilt := sqrt(1.0 + climb.length_squared())
	var slant := _to_world.basis_xform(climb)
	var normal := Vector3(-slant.x, 1.0, -slant.y).normalized()
	var across := uphill.orthogonal()
	var place := func(p: Vector2) -> Vector3: return _place(p, climb.dot(p) + start)
	for room in _mask:
		for piece in Geometry2D.intersect_polygons(shape, room):
			var triangles := _triangles(piece)
			_roofs.color = Color(_color, cover / 10.0 + _worn)
			for i in range(0, triangles.size(), 3):
				var corners: Array[Vector3] = []
				var tiles: Array[Vector2] = []
				for k in 3:
					var p := triangles[i + k]
					corners.append(place.call(p))
					tiles.append(Vector2(p.dot(across), p.dot(uphill) * tilt))
				if (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal) > 0.0:
					corners.reverse()
					tiles.reverse()
				for k in 3:
					_put(corners[k], normal, tiles[k])
			_roofs.color = Color(TRIM_COLOR, Cover.TRIM / 10.0)
			var turned := -1.0 if Geometry2D.is_polygon_clockwise(piece) else 1.0
			for i in piece.size():
				var a := piece[i - 1]
				var b := piece[i]
				if a.distance_to(b) < 0.02 or not is_edge.call(a, b):
					continue
				var out := _to_world.basis_xform((b - a).orthogonal().normalized() * turned)
				var high_a: Vector3 = place.call(a)
				var high_b: Vector3 = place.call(b)
				_add_board(high_a, high_b, Vector3(out.x, 0.0, out.y))


## The corners of the triangles that fill a shape. Where a neighbour cut the roof, a
## shape can touch itself, and Godot then fills only some of it or nothing. A hair
## smaller, it no longer does.
static func _triangles(shape: PackedVector2Array) -> PackedVector2Array:
	var corners := PackedVector2Array()
	var filled := 0.0
	for i in Geometry2D.triangulate_polygon(shape):
		corners.append(shape[i])
	for i in range(0, corners.size(), 3):
		filled += absf((corners[i + 1] - corners[i]).cross(corners[i + 2] - corners[i])) / 2.0
	if absf(filled - WorldMap._area(shape)) < 0.05:
		return corners
	corners.clear()
	for piece in Geometry2D.offset_polygon(shape, -0.01):
		for i in Geometry2D.triangulate_polygon(piece):
			corners.append(piece[i])
	return corners


## The board along an edge of the roof, which hangs down from it.
func _add_board(a: Vector3, b: Vector3, out: Vector3) -> void:
	var drop := Vector3.DOWN * EDGE
	for corners: Array in [[a, b, b + drop], [a, b + drop, a + drop]]:
		if (corners[1] - corners[0] as Vector3).cross(corners[2] - corners[0]).dot(out) > 0.0:
			corners.reverse()
		for corner: Vector3 in corners:
			_put(corner, out, Vector2.ZERO)


## The row of bent tiles over a ridge or hip, from one height above the walls to another.
func _add_cap(a: Vector2, b: Vector2, low: float, high: float) -> void:
	const WIDTH := 0.17
	_roofs.color = Color(_color.darkened(0.12), cover / 10.0 + _worn)
	for part in _kept(a, b, low, high):
		var side := (part.b - part.a as Vector2).orthogonal().normalized() * WIDTH
		var length: float = part.a.distance_to(part.b)
		for way: float in [-1.0, 1.0]:
			var top_a := _place(part.a, part.low + 0.09)
			var top_b := _place(part.b, part.high + 0.09)
			var foot_a := _place(part.a + side * way, part.low + 0.01)
			var foot_b := _place(part.b + side * way, part.high + 0.01)
			var normal := (top_b - top_a).cross(foot_a - top_a).normalized()
			if normal.y < 0.0:
				normal = -normal
			for corners: Array in [[[top_a, 0.0, 0.0], [top_b, length, 0.0], [foot_b, length, WIDTH]], [[top_a, 0.0, 0.0], [foot_b, length, WIDTH], [foot_a, 0.0, WIDTH]]]:
				if (corners[1][0] - corners[0][0] as Vector3).cross(corners[2][0] - corners[0][0]).dot(normal) > 0.0:
					corners.reverse()
				for corner: Array in corners:
					# Tiles along it, one after the other, each showing its lower edge.
					_put(corner[0], normal, Vector2(corner[2], corner[1]))


## The parts of a sloping line that are over the building. A block can reach past
## the outline, where a corner of the building is cut off: [{ "a", "b", "low", "high" }]
func _kept(a: Vector2, b: Vector2, low: float, high: float) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	var length := a.distance_to(b)
	if length < 0.1:
		return parts
	for room in _mask:
		for line in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), room):
			var from := line[0]
			var to := line[-1]
			if from.distance_to(a) > to.distance_to(a):
				from = line[-1]
				to = line[0]
			if from.distance_to(to) > 0.1:
				parts.append({ "a": from, "b": to, "low": lerpf(low, high, from.distance_to(a) / length), "high": lerpf(low, high, to.distance_to(a) / length) })
	return parts


## A place in the frame, at a height above the walls, in the world.
func _place(p: Vector2, height: float) -> Vector3:
	var spot := _to_world * p
	return Vector3(spot.x, _base + height, spot.y)


func _put(at: Vector3, normal: Vector3, tile: Vector2) -> void:
	_roofs.vertices.append(at)
	_roofs.normals.append(normal)
	_roofs.colors.append(_roofs.color)
	_roofs.uvs.append(_uv)
	_roofs.uv2s.append(tile)


## A block made wide enough for crooked walls along its sides. The tops of those would
## stick out through the low edge of the roof.
func _over_crooked_sides(rect: Rect2, axis: int) -> Rect2:
	var walls := rect.grow(MapChunk.WALL_THICKNESS / 2.0)
	var across := Vector2.DOWN if axis == 0 else Vector2.RIGHT
	var low := minf(_wall_past(walls.position, walls.end - across * walls.size, -across), MOST_WIDER)
	var high := minf(_wall_past(walls.position + across * walls.size, walls.end, across), MOST_WIDER)
	return Rect2(rect.position - across * low, rect.size + across * (low + high))


## How far the walls go on past the end of a block, from corner a to b. A block ends
## where most of a crooked wall is, and its roof has to cover all of it.
func _wall_past(a: Vector2, b: Vector2, out: Vector2) -> float:
	var most := 0.0
	var ends := PackedVector2Array([a, b, b + out * CROOKED, a + out * CROOKED])
	for face in _faces:
		var turned := -1.0 if Geometry2D.is_polygon_clockwise(face) else 1.0
		for i in face.size():
			if (face[i] - face[i - 1]).orthogonal().normalized().dot(out) * turned < 0.7:
				continue
			for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([face[i - 1], face[i]]), ends):
				for point in part:
					most = maxf(most, (point - a).dot(out))
	return most


## The bit of wall under a gable, whose corners are a and b where the roof meets the
## walls. It stands on the building's own walls, up to `depth` behind the line from a
## to b, or on that line where another part of the building goes on past it.
func _add_gable(a: Vector2, b: Vector2, peak: Vector2, rise: float, out: Vector2, depth: float) -> void:
	for foot: Vector2 in [a, b]:
		if foot.distance_to(peak) < 0.1:
			continue
		for face in _faces:
			var turned := -1.0 if Geometry2D.is_polygon_clockwise(face) else 1.0
			for i in face.size():
				var normal := (face[i] - face[i - 1]).orthogonal().normalized() * turned
				if normal.dot(out) > -0.2:
					_add_gable_piece(face[i - 1], face[i], foot, peak, rise, out, normal, depth)
			for part in Geometry2D.offset_polygon(face, -0.25):
				for line in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([foot, peak]), part):
					_add_gable_piece(line[0], line[-1], foot, peak, rise, out, out, 0.1)


## The bit of wall between a side of the building and the eaves, where the wall stands
## further in than most of that side. `foot` and `peak` are the ends of the slope at one
## end of its ridge, and `depth` how far it goes back from there.
func _close_eaves(foot: Vector2, peak: Vector2, rise: float, out: Vector2, depth: float, side: Vector2) -> void:
	if depth < 0.1:
		return
	for face in _faces:
		var turned := -1.0 if Geometry2D.is_polygon_clockwise(face) else 1.0
		for i in face.size():
			var normal := (face[i] - face[i - 1]).orthogonal().normalized() * turned
			# The board along the eaves hides a small gap.
			var inward := maxf((foot - face[i]).dot(side), (foot - face[i - 1]).dot(side))
			if normal.dot(side) > 0.7 and inward * rise / foot.distance_to(peak) > EDGE:
				_add_gable_piece(face[i - 1], face[i], foot, peak, rise, out, normal, depth)


## The part of a wall from `one` to `two` that is under one slope of a gable, which
## climbs from its foot to its peak.
func _add_gable_piece(one: Vector2, two: Vector2, foot: Vector2, peak: Vector2, rise: float, out: Vector2, normal: Vector2, depth: float) -> void:
	var width := foot.distance_to(peak)
	var up := (peak - foot) / width
	var ends := PackedVector2Array([foot - out * depth, foot + out * 0.15, peak + out * 0.15, peak - out * depth])
	var facing := _to_world.basis_xform(normal)
	for under in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([one, two]), ends):
		# Neighbours do not cut it as they cut the roof, or it would be open above a lower one.
		var parts: Array[PackedVector2Array] = [under]
		if not _above.is_empty():
			parts = Geometry2D.clip_polyline_with_polygon(under, _above)
		for part in parts:
			var low := (part[0] - foot).dot(up) / width * rise
			var high := (part[-1] - foot).dot(up) / width * rise
			if part[0].distance_to(part[-1]) < 0.02 or maxf(low, high) < 0.05:
				continue
			var corners: Array[Vector3] = [_place(part[0], -0.1), _place(part[-1], -0.1), _place(part[-1], high), _place(part[0], low)]
			var way := Vector3(facing.x, 0.0, facing.y)
			if (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(way) > 0.0:
				corners.reverse()
			var start := _walls.vertices.size()
			_walls.add_quad(corners[0], corners[1], corners[2], corners[3], way, _uv, Vector2(0.0, _finish.kind))
			# It stands above the outer face of the wall, half a wall outside its middle.
			var middle := -facing * MapChunk.WALL_THICKNESS / 2.0
			WallFinishes.finish(_walls, start, _world, _id, int(_uv.x), _to_world * part[0] + middle, _to_world * part[-1] + middle, facing, _finish)


## A flat roof with a low wall round it.
func _draw_flat(top: Dictionary) -> void:
	var outline: PackedVector2Array = top.outline
	_roofs.color = Color(_color, cover / 10.0 + _worn)
	var triangles := Geometry2D.triangulate_polygon(outline)
	# Clear of the tops of the walls.
	var height := _base + 0.06
	for i in range(0, triangles.size(), 3):
		var corners: Array[Vector2] = [outline[triangles[i]], outline[triangles[i + 1]], outline[triangles[i + 2]]]
		if (corners[1] - corners[0]).cross(corners[2] - corners[0]) < 0.0:
			corners.reverse()
		for corner in corners:
			_put(Vector3(corner.x, height, corner.y), Vector3.UP, _frame * corner)
	for i in outline.size():
		var one := WorldMap.corner_miter(outline, i - 1 if i > 0 else outline.size() - 1)
		var two := WorldMap.corner_miter(outline, i)
		var a := outline[i - 1]
		var b := outline[i]
		if a.distance_to(b) > 0.001:
			_draw_parapet(a, b, one, two, outline)


## The low wall round a flat roof, along one side of it. `one` and `two` go from its ends
## to its corners, and `outline` is that of the roof, as a wing below reaches further out.
## Left out where a taller house stands against it.
func _draw_parapet(a: Vector2, b: Vector2, one: Vector2, two: Vector2, outline: PackedVector2Array) -> void:
	var level := int(_uv.x)
	var out := WallFinishes.way_out(a, b, outline)
	var along := (b - a).normalized()
	var side := along.orthogonal() * MapChunk.WALL_THICKNESS / 2.0
	var length := a.distance_to(b)
	# Measured from b if that is the end it starts from.
	var backwards := along.dot(Vector2(-out.y, out.x)) < 0.0
	for gap in WallFinishes.gaps_between(WallFinishes.covered_by_neighbours(_world, _id, level, a, b, out)):
		var ends := Vector2(-gap.y, -gap.x) if backwards else gap
		var from := maxf(ends.x, 0.0)
		var to := minf(ends.y, length)
		if to - from < 0.01:
			continue
		var corners := PackedVector2Array([a + along * from + side, a + along * to + side, a + along * to - side, a + along * from - side])
		if from == 0.0:
			corners[0] = a + one
			corners[3] = a - one
		if to == length:
			corners[1] = b + two
			corners[2] = b - two
		var start := _walls.vertices.size()
		_walls.add_block(corners, _base - 0.1, _base + PARAPET, _uv, Vector2(0.0, _finish.kind), true, true)
		for j in range(start, _walls.vertices.size()):
			var normal := _walls.normals[j]
			if normal.y > 0.5:
				# The same stone on top everywhere, since two houses in a row share one such wall.
				_walls.colors[j] = COPING
				_walls.uv2s[j].y = WallFinishes.Kind.STUCCO
			elif normal.dot(Vector3(out.x, 0.0, out.y)) < -0.5:
				# Not down into the room below, over the paint there.
				_walls.vertices[j].y = maxf(_walls.vertices[j].y, _base)
		WallFinishes.finish(_walls, start, _world, _id, level, a, b, out, _finish, true)
