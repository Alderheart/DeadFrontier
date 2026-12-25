class_name Frontage
## What makes a building look like one on a main street: the frame and sign board round its
## shop windows, a roof over the sidewalk, and a cornice along the top of its front wall.
## BuildingDetails has them for single buildings, and Decorations gives them to others.
## They fit a front of any length. The shop windows themselves are among Windows.
##
## The front is every wall in line with the one that the front door is in. Nothing here is
## in anyone's way: it all hangs higher than people reach, or lies flat on the wall.

const FACE := MapChunk.WALL_THICKNESS / 2.0
## How far the frame stands out from the wall, and how high its parts are. World units.
const FRAME_OUT := 0.07
const POST := 0.26
const SIGN := Vector2(2.92, 3.62)
const LEDGE := 0.1
## How much what lies over something else sticks out past it.
const LONGER := 0.01
## A sloping awning, from the wall down to its edge, with the strip hanging from that.
const AWNING_TOP := 3.66
const AWNING_EDGE := 2.95
const AWNING_OUT := 1.5
const STRIP := 0.22
const RIB_EVERY := 0.6
## A flat one, and what it hangs on.
const CANOPY := Vector2(2.98, 3.14)
const CANOPY_OUT := 1.7
const ROD_EVERY := 2.6
const ROD_UP := 1.5
## How much higher the front wall is than the low wall round the rest of the roof.
const RAISED := 0.55
const STONE := Color("cfcabd")
## From one of the small blocks under a cornice to the next.
const TOOTH := 0.44


## True for a building that looks like one on a main street, which has pavement up to it.
static func is_on_main_street(look: Dictionary) -> bool:
	return look.get("shopfront", "none") != "none" or look.get("awning", "none") != "none" or look.get("cornice", "none") != "none"


## Adds it to the walls of a chunk, on a building with this `roof` and `finish`.
static func draw(world: WorldMap, id: int, walls: MeshBuilder, roof: RoofMaker, finish: Dictionary) -> void:
	var look := world.look_of(id)
	var shopfront: String = look.get("shopfront", "none")
	var awning: String = look.get("awning", "none")
	var cornice: String = look.get("cornice", "none")
	if RoofMaker.is_pitched(world, id):
		cornice = "none"
	if shopfront == "none" and awning == "none" and cornice == "none":
		return
	for front in fronts_of(world, id):
		if shopfront != "none":
			_draw_frame(_parts(walls, front, Vector2(0, id)), world, id, front, BuildingDetails.SHOPFRONTS[shopfront].color)
		if awning == "flat":
			_draw_canopy(_parts(walls, front, Vector2(0, id)), front, BuildingDetails.AWNINGS.flat.color, roof.walls_top())
		elif awning != "none":
			_draw_awning(_parts(walls, front, Vector2(0, id)), front, BuildingDetails.AWNINGS[awning].color)
		if cornice != "none":
			_draw_cornice(_parts(walls, front, Vector2(world.floors_seen(id), id)), front, roof.walls_top(), cornice, finish)


## The walls in front, as { "a", "b", "out", "length", "ends": how far what
## is on them reaches, "doors": [from, to] of each doorway }, both measured from a. `a` is on the left of someone who looks out.
static func fronts_of(world: WorldMap, id: int) -> Array[Dictionary]:
	var walls := world.walls_of(id)
	var found: Array[Dictionary] = []
	var with_door := walls.filter(func(wall: Dictionary) -> bool: return wall.get("front", false))
	for wall in walls if not with_door.is_empty() else ([] as Array[Dictionary]):
		if not Windows.is_in_line(with_door[0], wall):
			continue
		var out := WallFinishes.way_out(wall.a, wall.b, world.buildings[id])
		var along := Vector2(-out.y, out.x)
		var a: Vector2 = wall.a if (wall.b - wall.a).dot(along) > 0.0 else wall.b
		var b: Vector2 = wall.b if a == wall.a else wall.a
		if a.distance_to(b) < 1.0 or world.is_built_up(id, (a + b) / 2.0, out):
			continue
		var doors: Array[Vector2] = []
		if wall.door:
			var at: float = (wall.door_at - a).dot(along)
			var half: float = wall.get("door_width", WorldMap.DOOR_WIDTH) / 2.0
			doors.append(Vector2(at - half, at + half))
		var length := a.distance_to(b)
		# Round the corner, but not over the front of a shop next door.
		var ends := Vector2(0.0, length)
		if world.building_at(a - along * 0.4 - out * 0.4) < 0:
			ends.x -= FACE
		if world.building_at(b + along * 0.4 - out * 0.4) < 0:
			ends.y += FACE
		found.append({ "a": a, "b": b, "out": out, "length": length, "ends": ends, "doors": doors })
	return found


static func _parts(walls: MeshBuilder, front: Dictionary, tag: Vector2) -> PartMaker:
	return PartMaker.new(walls, front.a, front.out, tag)


## Boards round the shop windows and doorways: posts between them, a panel under each
## window, and a board for a sign over them all.
static func _draw_frame(parts: PartMaker, world: WorldMap, id: int, front: Dictionary, color: Color) -> void:
	var along := parts.along
	var high: float = Windows.KINDS.display.top
	var low: float = Windows.KINDS.display.bottom
	var out := FACE + FRAME_OUT
	var ends: Vector2 = front.ends
	# Everything with glass or a doorway in it, from left to right, as [from, to, is a door].
	var open := []
	for door: Vector2 in front.doors:
		open.append([door.x, door.y, true])
	for window: Dictionary in world.windows_on(id, 0):
		if absf((window.a - front.a).dot(front.out)) < 0.1 and window.kind.begins_with("display"):
			var from: float = (window.a - front.a).dot(along)
			var to: float = (window.b - front.a).dot(along)
			if maxf(from, to) > 0.0 and minf(from, to) < front.length:
				open.append([minf(from, to), maxf(from, to), false])
	open.sort()
	parts.use(WallFinishes.Kind.STUCCO, color)
	for one: Array in open:
		if not one[2]:
			parts.box(Vector2(one[0], one[1]), Vector2(FACE, out), Vector2(0.0, low - Windows.SILL_HEIGHT))
	var from := ends.x
	for i in open.size() + 1:
		var to: float = open[i][0] if i < open.size() else ends.y
		# A long stretch of bare wall between them stays as it is, with a post at each end.
		if to - from > 1.6:
			parts.box(Vector2(from, from + POST), Vector2(FACE, out), Vector2(0.0, SIGN.x))
			parts.box(Vector2(to - POST, to), Vector2(FACE, out), Vector2(0.0, SIGN.x))
		elif to - from > 0.02:
			parts.box(Vector2(from, to), Vector2(FACE, out), Vector2(0.0, SIGN.x))
		if i < open.size():
			parts.box(Vector2(open[i][0], open[i][1]), Vector2(FACE, out), Vector2(high, SIGN.x))
			from = open[i][1]
	parts.box(ends, Vector2(FACE, out + 0.03), SIGN)
	parts.use(WallFinishes.Kind.STUCCO, color.lightened(0.18))
	# A little longer than the board, so no two faces lie in the same place.
	ends += Vector2(-LONGER, LONGER)
	parts.box(ends, Vector2(FACE, out + LEDGE), Vector2(SIGN.y, SIGN.y + 0.08))
	parts.box(ends, Vector2(FACE + LONGER, out + LEDGE * 0.6), Vector2(SIGN.x - 0.05, SIGN.x + 0.02))


## Sheet metal that slopes down to the street, with ribs, and closed at both ends.
static func _draw_awning(parts: PartMaker, front: Dictionary, color: Color) -> void:
	var t: Vector2 = front.ends
	var s := Vector2(FACE, FACE + AWNING_OUT)
	var inside := parts.place((t.x + t.y) / 2.0, s.x + 0.3, AWNING_EDGE)
	parts.use(WallFinishes.Kind.STUCCO, color)
	parts.face([parts.place(t.x, s.x, AWNING_TOP), parts.place(t.y, s.x, AWNING_TOP), parts.place(t.y, s.y, AWNING_EDGE), parts.place(t.x, s.y, AWNING_EDGE)] as Array[Vector3], inside)
	parts.box(t, Vector2(s.y - 0.03, s.y), Vector2(AWNING_EDGE - STRIP, AWNING_EDGE))
	for end: float in [t.x, t.y]:
		parts.face([parts.place(end, s.x, AWNING_TOP), parts.place(end, s.y, AWNING_EDGE), parts.place(end, s.y, AWNING_EDGE - STRIP), parts.place(end, s.x, AWNING_EDGE - STRIP)] as Array[Vector3], inside)
	parts.use(WallFinishes.Kind.STUCCO, color.lightened(0.12))
	var ribs := maxi(roundi((t.y - t.x) / RIB_EVERY), 1)
	var off := Vector3(0.0, 0.04, 0.0)
	for i in ribs + 1:
		var at := lerpf(t.x + 0.02, t.y - 0.02, float(i) / ribs)
		var top := parts.place(at, s.x, AWNING_TOP) + off
		var edge := parts.place(at, s.y, AWNING_EDGE) + off
		for side: float in [-0.03, 0.03]:
			var way := Vector3(parts.along.x, 0.0, parts.along.y) * side
			parts.face([top, edge, edge + way - off, top + way - off] as Array[Vector3], inside)


## A flat roof on rods that go up to the wall.
static func _draw_canopy(parts: PartMaker, front: Dictionary, color: Color, walls_top: float) -> void:
	var t: Vector2 = front.ends
	parts.use(WallFinishes.Kind.STUCCO, color)
	parts.box(t, Vector2(FACE, FACE + CANOPY_OUT), CANOPY)
	parts.box(Vector2(t.x - 0.03, t.y + 0.03), Vector2(FACE, FACE + CANOPY_OUT + 0.04), Vector2(CANOPY.y - 0.04, CANOPY.y + 0.04))
	parts.use(WallFinishes.Kind.STUCCO, PartMaker.DARK)
	var up := minf(CANOPY.y + ROD_UP, walls_top + RoofMaker.PARAPET - 0.1)
	var rods := maxi(roundi(front.length / ROD_EVERY), 1)
	for i in rods:
		var at: float = front.length * (i + 0.5) / rods
		var far := FACE + CANOPY_OUT - 0.25
		# Two crossed strips, so it shows from every side.
		for thick: Vector2 in [Vector2(0.025, 0.0), Vector2(0.0, 0.025)]:
			parts.face([parts.place(at - thick.x, FACE, up - thick.y), parts.place(at + thick.x, FACE, up + thick.y),
					parts.place(at + thick.x, far, CANOPY.y + thick.y), parts.place(at - thick.x, far, CANOPY.y - thick.y)] as Array[Vector3], parts.place(at - 1.0, 0.0, 0.0))


## A front wall that goes on above the roof, with a ledge on top of it, a band under that,
## and a row of small blocks between them.
static func _draw_cornice(parts: PartMaker, front: Dictionary, walls_top: float, kind: String, finish: Dictionary) -> void:
	var ends: Vector2 = front.ends
	var foot := walls_top + RoofMaker.PARAPET
	var top := foot + RAISED
	var stone := kind == "stone"
	parts.use(finish.kind, finish.color)
	parts.box(ends, Vector2(-FACE, FACE + 0.02), Vector2(foot - 0.02, top))
	if stone:
		parts.use(WallFinishes.Kind.STUCCO, STONE)
	else:
		parts.use(finish.kind, finish.color.darkened(0.12))
	var over := ends + Vector2(-LONGER, LONGER)
	var under := top - (0.34 if stone else 0.22)
	parts.box(over, Vector2(-FACE - LONGER, FACE + (0.3 if stone else 0.16)), Vector2(under, top))
	if stone:
		parts.box(over, Vector2(FACE, FACE + 0.16), Vector2(under - 0.14, under))
		parts.box(over, Vector2(FACE - LONGER, FACE + 0.05), Vector2(under - 0.7, under - 0.14))
	else:
		parts.box(over, Vector2(FACE, FACE + 0.1), Vector2(under - 0.52, under - 0.4))
	var teeth := maxi(roundi((ends.y - ends.x) / TOOTH), 1)
	var wide := TOOTH * (0.42 if stone else 0.5)
	var hang := Vector2(under - 0.14 - 0.16, under - 0.14) if stone else Vector2(under - 0.24, under)
	for i in teeth:
		var at := lerpf(ends.x, ends.y, (i + 0.5) / teeth)
		parts.box(Vector2(at - wide / 2.0, at + wide / 2.0), Vector2(FACE, FACE + 0.13), hang)
	if not stone:
		# The same cap as the rest of the roof's edge has.
		parts.use(WallFinishes.Kind.STUCCO, RoofMaker.COPING)
		parts.box(Vector2(ends.x - 0.03, ends.y + 0.03), Vector2(-FACE - 0.03, FACE + 0.2), Vector2(top, top + 0.07))
