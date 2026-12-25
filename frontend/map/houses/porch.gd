class_name Porch
extends RefCounted
## What stands in front of a building's front door: steps up to a landing with railings,
## columns that carry a gable, or both. BuildingDetails has them for single buildings.
## They fit any of them, whatever its size: a porch is as wide as its columns need, or as
## the wall allows. WorldMap.porch_of() finds a building's.
##
## The floor inside stays on the ground, so just behind the door two steps go down again.
## Doors with steps are cut that much higher (`door_top` of the wall).

## Heights and lengths are in world units.
const STEP_HIGH := 0.15
const STEP_DEEP := 0.42
const STEPS := 3
const INNER_STEP_DEEP := 0.34
## How far the landing goes on behind the wall's face, to stand on in the doorway.
const SILL := 0.22
const DEEP := 1.8
const DEEP_WITH_COLUMNS := 3.4
## From one column to the next, at most, and how thick they are.
const COLUMN_GAP := 4.2
const COLUMN := 0.27
const COLUMN_IN := 0.42
## Free on each side of the widest doorway.
const BESIDE_DOOR := 0.75
const RAIL_HIGH := 0.85
const RAIL_COLOR := Color("25272a")
const STONE := Color("aaa69a")
const BRICKS := Color("98563f")
## How high columns reach, if the wall behind goes up that far. Before a building with a high
## ceiling they are as much higher as its walls.
const COLUMNS_HIGH := 4.3
const BEAM := 0.55
const GABLE_STEEP := 0.5
const EAVES := 0.28
const GLASS_STEEP := 0.8
const GLASS := Color("86a3ad")

const FACE := MapChunk.WALL_THICKNESS / 2.0

## Where the door is on the middle line of the wall, and the ways along the wall and out.
var at: Vector2
var along: Vector2
var out: Vector2
## Half of how wide it is, how far it reaches from the wall, and how high one stands on it.
var half := 0.0
var deep := 0.0
var height := 0.0
var columns_high := COLUMNS_HIGH
var step_half := 0.0
var inner_half := 0.0
var bounds: Rect2
## All of it seen from above, with its steps.
var outline: PackedVector2Array
## The middles of its columns, and [from, to] of its railings.
var columns := PackedVector2Array()
var rails: Array[PackedVector2Array] = []

var _id: int
## The building it stands at.
var building: int:
	get:
		return _id
var _stone_steps := false
var _glass := false


## The porch that was picked for a building, or null. Like walkways, it needs a door
## that was put by hand, as others can move when more of the map comes in.
static func of(world: WorldMap, id: int) -> Porch:
	var shape := world.look_of(id)
	var steps: String = shape.get("steps", "none")
	var count: int = BuildingDetails.COLUMNS[shape.get("columns", "none")].count
	if not shape.has("door") or (steps == "none" and count == 0):
		return null
	var porch := Porch.new()
	porch._id = id
	porch._stone_steps = steps == "concrete"
	porch._glass = shape.get("columns", "none") == "glass"
	return porch if porch._fit(world, world._lon_lat(shape.door), steps != "none", count) else null


func _fit(world: WorldMap, door: Vector2, has_steps: bool, count: int) -> bool:
	var on_wall := world.on_outline(_id, door)
	at = on_wall.at
	out = on_wall.out
	along = Vector2(-out.y, out.x)
	var corners := world.buildings[_id]
	var room := minf(at.distance_to(corners[on_wall.edge]), at.distance_to(corners[on_wall.edge - 1])) + FACE
	var around_door := WorldMap.WIDE_DOOR / 2.0 + BESIDE_DOOR
	height = STEP_HIGH * STEPS if has_steps else 0.0
	columns_high = COLUMNS_HIGH + world.wall_height(_id) - MapChunk.WALL_HEIGHT
	half = minf(maxf((count - 1) * COLUMN_GAP / 2.0 + COLUMN_IN, around_door), room)
	if half < WorldMap.DOOR_WIDTH / 2.0 + 0.3:
		return false
	deep = DEEP_WITH_COLUMNS if count > 0 else DEEP
	step_half = minf(half, around_door)
	if count > 0:
		var gap := (half - COLUMN_IN) * 2.0 / (count - 1)
		step_half = minf(step_half, gap / 2.0 - COLUMN - 0.05)
		for i in count:
			columns.append(spot(gap * (i - (count - 1) / 2.0), deep - COLUMN_IN))
	inner_half = minf(WorldMap.WIDE_DOOR / 2.0 + 0.15, room - FACE * 3.0)
	outline = PackedVector2Array([spot(-half, FACE), spot(half, FACE), spot(half, deep)])
	if has_steps:
		var foot := deep + STEP_DEEP * (STEPS - 1)
		outline.append_array([spot(step_half, deep), spot(step_half, foot), spot(-step_half, foot), spot(-step_half, deep)])
		for side: float in [-1.0, 1.0]:
			rails.append(PackedVector2Array([spot(half * side, FACE), spot(half * side, deep - 0.06)]))
			if half - step_half > 0.2:
				rails.append(PackedVector2Array([spot(half * side, deep - 0.06), spot(step_half * side, deep - 0.06)]))
			rails.append(PackedVector2Array([spot(step_half * side, deep - 0.06), spot(step_half * side, foot)]))
	outline.append(spot(-half, deep))
	bounds = WorldMap._bounds_of(outline)
	for other in world.buildings_near(bounds):
		if other != _id and not Geometry2D.intersect_polygons(outline, world.buildings[other]).is_empty():
			return false
	return true


func spot(t: float, s: float) -> Vector2:
	return at + along * t + out * s


## The line through its middle, for what must keep clear of it.
func middle_line() -> PackedVector2Array:
	return PackedVector2Array([at, spot(0.0, deep + STEP_DEEP * (STEPS - 1) if height > 0.0 else deep)])


## How high someone at a spot stands on it, outside or just inside the door. Steps are
## climbed as a slope, like stairs.
func height_at(point: Vector2) -> float:
	if height <= 0.0:
		return 0.0
	var t := absf((point - at).dot(along))
	var s := (point - at).dot(out)
	if s > deep:
		return maxf(height * (1.0 - (s - deep) / (STEP_DEEP * STEPS)), 0.0) if t <= step_half else 0.0
	if s >= FACE:
		return height if t <= half else 0.0
	if t > inner_half:
		return 0.0
	return clampf(height * (1.0 - (-FACE - SILL - s) / (INNER_STEP_DEEP * STEPS)), 0.0, height)


## What a body can land on.
func solid() -> Array[Shape3D]:
	if height <= 0.0:
		return []
	var shapes: Array[Shape3D] = [HousePlan._slab(PackedVector2Array([spot(-half, 0.0), spot(half, 0.0), spot(half, deep), spot(-half, deep)]), func(_spot: Vector2) -> float: return height)]
	var foot := deep + STEP_DEEP * STEPS
	shapes.append(HousePlan._slab(PackedVector2Array([spot(-step_half, deep), spot(step_half, deep), spot(step_half, foot), spot(-step_half, foot)]),
			func(corner: Vector2) -> float: return height if (corner - at).dot(out) < foot - 0.1 else 0.0))
	return shapes


## Seen from above, what nobody walks through.
func obstacles() -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	for rail in rails:
		found.append(MapChunk._box_outline(rail[0], rail[1], 0.15))
	for column in columns:
		found.append(MapChunk._box_outline(column - along * COLUMN, column + along * COLUMN, COLUMN * 2.0))
	return found


# --- Drawing it ---

## Adds it to a chunk's meshes. `roof` is that of its building, which its own matches.
func draw(walls: MeshBuilder, roofs: MeshBuilder, roof: RoofMaker, finish: Dictionary) -> void:
	var parts := PartMaker.new(walls, at, out, Vector2(0, _id))
	if height > 0.0:
		_draw_steps(parts, finish)
		_draw_rails(parts)
	if _glass:
		_draw_glass_gable(parts, roof)
	elif not columns.is_empty():
		_draw_portico(parts, roofs, roof)


func _draw_steps(parts: PartMaker, finish: Dictionary) -> void:
	var bricks: Color = finish.color if finish.kind == WallFinishes.Kind.BRICK else BRICKS
	var slab := func(t: float, s: Vector2, top: float) -> void:
		if _stone_steps:
			parts.use(WallFinishes.Kind.STUCCO, STONE)
			parts.box(Vector2(-t, t), s, Vector2(0.0, top))
			return
		parts.use(WallFinishes.Kind.BRICK, bricks)
		parts.box(Vector2(-t, t), s, Vector2(0.0, top - 0.05))
		parts.use(WallFinishes.Kind.STUCCO, STONE)
		parts.box(Vector2(-t - 0.03, t + 0.03), Vector2(s.x, s.y + 0.03), Vector2(top - 0.05, top))
	slab.call(half, Vector2(FACE, deep), height)
	slab.call(inner_half, Vector2(-FACE - SILL, FACE + 0.02), height - 0.002)
	for i in range(1, STEPS):
		var top := height - STEP_HIGH * i
		slab.call(step_half, Vector2(deep, deep + STEP_DEEP * i), top)
	# Down again behind the door, facing the other way.
	parts.use(WallFinishes.Kind.STUCCO, STONE)
	for i in range(1, STEPS):
		parts.box(Vector2(-inner_half, inner_half), Vector2(-FACE - SILL - INNER_STEP_DEEP * i, -FACE - SILL), Vector2(0.0, height - STEP_HIGH * i))


func _draw_rails(parts: PartMaker) -> void:
	const BAR := 0.025
	for rail in rails:
		var way := rail[0].direction_to(rail[1])
		var line := PartMaker.new(parts.builder, rail[0], way.orthogonal(), parts.tag)
		var turned := 1.0 if line.along.dot(way) > 0.0 else -1.0
		line.use(WallFinishes.Kind.PAINT, RAIL_COLOR)
		var length := rail[0].distance_to(rail[1])
		var foot := height_at(rail[0].lerp(rail[1], 0.02) + (at - rail[0].lerp(rail[1], 0.02)).project(along) * 0.02)
		var drop := (height - STEP_HIGH - 0.02) if (rail[1] - at).dot(out) > deep else 0.0
		for above: float in [RAIL_HIGH, 0.12]:
			var thick := BAR * (1.4 if above == RAIL_HIGH else 1.0)
			line.box(Vector2(0.0, length * turned), Vector2(-thick, thick), Vector2(foot + above - thick * 2.0, foot + above), -drop)
		var bars := maxi(roundi(length / 0.3), 2)
		for i in bars + 1:
			var t := length * i / bars
			var thick := BAR * (1.6 if i == 0 or i == bars else 0.6)
			var low := foot - drop * i / bars
			line.box(Vector2(t - thick, t + thick) * turned, Vector2(-thick, thick), Vector2(maxf(low - 0.1, 0.0), low + RAIL_HIGH - 0.02))


## A steep gable of glass in a white steel frame, over the doors of newer offices.
func _draw_glass_gable(parts: PartMaker, roof: RoofMaker) -> void:
	var front := deep - COLUMN_IN
	var side := half - COLUMN_IN
	var low := minf(height + MapChunk.DOOR_TOP + 0.35, roof.walls_top() - 0.2)
	var rise := side * GLASS_STEEP
	const BAR := 0.09
	parts.use(WallFinishes.Kind.PAINT, PartMaker.WHITE)
	for way: float in [-1.0, 1.0]:
		parts.box(Vector2(side - BAR, side + BAR) * way, Vector2(front - BAR, front + BAR), Vector2(height, low))
		parts.box(Vector2(side - BAR, side + BAR) * way, Vector2(FACE, front + BAR), Vector2(low, low + BAR * 2.0))
	for s: float in [FACE + BAR, front]:
		parts.box(Vector2(-side, side), Vector2(s - BAR, s + BAR), Vector2(low, low + BAR * 1.9))
	# Panes on both slopes and in the gable, with bars over them, seen from both sides.
	var foot := low + BAR * 2.0
	parts.use(WallFinishes.Kind.PAINT, GLASS)
	var slopes := [[parts.place(-side, FACE, foot), parts.place(-side, front, foot), parts.place(0.0, front, foot + rise), parts.place(0.0, FACE, foot + rise)],
			[parts.place(side, FACE, foot), parts.place(side, front, foot), parts.place(0.0, front, foot + rise), parts.place(0.0, FACE, foot + rise)],
			[parts.place(-side, front, foot), parts.place(side, front, foot), parts.place(0.0, front, foot + rise)]]
	for from: Vector3 in [parts.place(0.0, FACE + 0.3, foot), parts.place(0.0, front + 20.0, foot + 40.0)]:
		for pane: Array in slopes:
			var corners: Array[Vector3] = []
			corners.assign(pane)
			parts.face(corners, from)
	parts.use(WallFinishes.Kind.PAINT, PartMaker.WHITE)
	var bars := maxi(roundi((front - FACE) / 0.85), 2)
	for i in bars + 1:
		var s := lerpf(FACE + 0.04, front + 0.04, float(i) / bars)
		for way: float in [-1.0, 1.0]:
			parts.box(Vector2(side * way, 0.0), Vector2(s - 0.04, s + 0.04), Vector2(foot - 0.05, foot + 0.05), rise)
	parts.box(Vector2(-0.06, 0.06), Vector2(FACE, front + 0.09), Vector2(foot + rise - 0.04, foot + rise + 0.08))
	for t: float in [-side * 0.5, 0.0, side * 0.5]:
		parts.box(Vector2(t - 0.035, t + 0.035), Vector2(front - 0.03, front + 0.03), Vector2(foot, foot + rise * (1.0 - absf(t) / side)))
	parts.box(Vector2(-side * 0.5, side * 0.5), Vector2(front - 0.03, front + 0.03), Vector2(foot + rise * 0.5 - 0.035, foot + rise * 0.5 + 0.035))


func _draw_portico(parts: PartMaker, roofs: MeshBuilder, roof: RoofMaker) -> void:
	var front := deep - COLUMN_IN
	var side := half - COLUMN_IN
	var wide := side + COLUMN + EAVES
	var rise := wide * GABLE_STEEP
	var top := height + columns_high + BEAM
	# Below the edge of the roof behind it, or against the gable there.
	var gable := roof.gable_over(at, out)
	var back := FACE - 0.05
	var walls_top := roof.walls_top()
	if not gable.is_empty():
		var off := absf((gable.middle - at).dot(along))
		rise = minf(rise, wide * gable.rise / gable.half * 0.98)
		top = minf(top, walls_top + maxf(gable.rise * (1.0 - (wide + off) / gable.half), 0.0) - 0.12)
	else:
		top = minf(top, walls_top)
		# Its ridge runs into the slope behind.
		back -= maxf(top + rise - walls_top, 0.0) / roof.steepness()
	var beam := top - BEAM
	parts.use(WallFinishes.Kind.PAINT, PartMaker.WHITE)
	for column in columns:
		var t := (column - at).dot(along)
		var middle := Vector2(t, front)
		parts.ring(middle, 4, Vector2.ONE * (COLUMN + 0.1), Vector2(height, height + 0.16))
		parts.ring(middle, 8, Vector2(COLUMN + 0.05, COLUMN), Vector2(height + 0.16, height + 0.3))
		parts.ring(middle, 8, Vector2(COLUMN, COLUMN * 0.84), Vector2(height + 0.3, beam - 0.24))
		parts.ring(middle, 8, Vector2(COLUMN * 0.84, COLUMN + 0.05), Vector2(beam - 0.24, beam - 0.12))
		parts.ring(middle, 4, Vector2.ONE * (COLUMN + 0.1), Vector2(beam - 0.12, beam))
	parts.box(Vector2(-side - COLUMN, side + COLUMN), Vector2(front - COLUMN, front + COLUMN), Vector2(beam, top))
	for way: float in [-1.0, 1.0]:
		parts.box(Vector2(side - COLUMN, side + COLUMN) * way, Vector2(FACE - 0.02, front - COLUMN), Vector2(beam, top))
	parts.box(Vector2(-side, side), Vector2(FACE - 0.02, front), Vector2(beam + 0.3, beam + 0.36))
	# The cornice stands out from the beam, and the gable stands on it.
	parts.box(Vector2(-wide, wide), Vector2(FACE, front + COLUMN + EAVES), Vector2(top - 0.1, top))
	parts.use(WallFinishes.Kind.SIDING, PartMaker.WHITE)
	var face := front + COLUMN
	parts.face([parts.place(-wide, face, top), parts.place(wide, face, top), parts.place(0.0, face, top + rise)] as Array[Vector3], parts.place(0.0, 0.0, top))
	_draw_round_window(parts, face, top + rise * 0.4, minf(rise * 0.2, 0.5))
	parts.use(WallFinishes.Kind.PAINT, PartMaker.WHITE)
	for way: float in [-1.0, 1.0]:
		parts.box(Vector2(wide * way, 0.0), Vector2(face - 0.02, face + EAVES), Vector2(top - 0.02, top + 0.16), rise)
	_draw_slopes(roofs, roof, wide + 0.06, top + 0.17, rise + 0.03, Vector2(back, face + EAVES + 0.04))


func _draw_round_window(parts: PartMaker, face: float, middle: float, radius: float) -> void:
	for ring: Array in [[radius * 1.3, 0.05, PartMaker.WHITE], [radius, 0.06, PartMaker.DARK]]:
		parts.use(WallFinishes.Kind.PAINT, ring[2])
		var corners: Array[Vector3] = []
		for i in 8:
			var way := Vector2.from_angle(TAU * (i + 0.5) / 8.0) * float(ring[0])
			corners.append(parts.place(way.x, face + ring[1], middle + way.y))
		parts.face(corners, parts.place(0.0, 0.0, middle))
	parts.use(WallFinishes.Kind.PAINT, PartMaker.WHITE)
	parts.box(Vector2(-0.025, 0.025), Vector2(face, face + 0.08), Vector2(middle - radius, middle + radius))
	parts.box(Vector2(-radius, radius), Vector2(face, face + 0.08), Vector2(middle - 0.025, middle + 0.025))


## The two slopes, covered like the building's own roof. `s` is where they begin and end.
func _draw_slopes(roofs: MeshBuilder, roof: RoofMaker, wide: float, low: float, rise: float, s: Vector2) -> void:
	var place := PartMaker.new(roofs, at, out, Vector2.ZERO)
	var slant := sqrt(wide * wide + rise * rise)
	var look := roof.look()
	for way: float in [-1.0, 1.0]:
		var normal := (place.place(way * rise, 0.0, wide) - place.place(0.0, 0.0, 0.0)).normalized()
		var corners := [[wide * way, s.x, low, 0.0], [wide * way, s.y, low, 0.0], [0.0, s.y, low + rise, slant], [0.0, s.x, low + rise, slant]]
		if way > 0.0:
			corners.reverse()
		var spots := corners.map(func(corner: Array) -> Vector3: return place.place(corner[0], corner[1], corner[2]))
		if (spots[1] - spots[0]).cross(spots[2] - spots[0]).dot(normal) > 0.0:
			corners.reverse()
			spots.reverse()
		roofs.color = look
		for i: int in [0, 1, 2, 0, 2, 3]:
			roofs.vertices.append(spots[i])
			roofs.normals.append(normal)
			roofs.colors.append(look)
			roofs.uvs.append(Vector2(1, _id))
			roofs.uv2s.append(Vector2(corners[i][1], corners[i][3]))
