class_name BackyardMaker
extends RefCounted
## Makes up the backyards of houses, a tile at a time: how far each reaches, and its
## fence, patio or porch, pool and garden. The map has none of these. All luck comes
## from PlaceSeed, so a yard is the same in every run and for every player. The rules,
## and what holds each one up:
##
## 1. Only houses that stand alone get one, and not all of them (CHANCE). Townhouses
##    and semi-detached houses touch their neighbours and get none (_stands_alone).
## 2. It lies behind the house, seen from the street, and has a door of the house on
##    it (_find_door). WorldMap.walls_of() puts the door there.
## 3. It keeps clear of other buildings, roads, sidewalks, driveways, garage doors and
##    water. Between two houses it ends halfway (_fit). What is left must be worth it
##    (LEAST).
## 4. Each part comes by chance, and only where there is room: a patio or a porch at
##    the door, then a pool, then a garden. A yard with none of them has a fence.
## 5. A fence always has a gate that leads somewhere, so nobody is shut in or out
##    (_find_gate). Neighbours share the fence between them (_add_fences).
## 6. People can walk round everything in it (WALK).
##
## It runs after DrivewayMaker, whose lists of what is where it uses. So driveways and
## garages have first pick of the lot.

const CHANCE := 0.85
const FENCE_CHANCE := 0.68
const PATIO_CHANCE := 0.8
## A patio lies in slabs. A porch has a floor of boards and a railing.
const PORCH_CHANCE := 0.45
const TABLE_CHANCE := 0.7
const POOL_CHANCE := 0.2
const MURKY_CHANCE := 0.55
const GARDEN_CHANCE := 0.4
## How likely each kind of fence is, and the colors it comes in.
const FENCES := { "privacy": 50, "picket": 25, "chain": 25 }
const FENCE_TINTS := {
	"privacy": [Color("d9b48c"), Color("b8b0a6"), Color("a87c58"), Color("e6d2b4")],
	"picket": [Color("ffffff"), Color("f2ead8"), Color("c9b79c")],
	"chain": [Color("ffffff")],
}
const PORCH_TINTS := [Color("d9b48c"), Color("b8b0a6"), Color("b5764f")]

## Sizes that go with the map grow with it. How far a yard reaches past the sides of
## its house and behind it, and the least width and depth it must have.
const ASIDE := 5.0 * WorldMap.SCALE
const DEPTH := Vector2(10.0, 18.0) * WorldMap.SCALE
const LEAST := Vector2(6.0, 4.5) * WorldMap.SCALE
const PATIO_WIDTH := Vector2(4.2, 6.2) * WorldMap.SCALE
const PATIO_DEPTH := Vector2(2.7, 3.8) * WorldMap.SCALE
## Pools, the biggest first, without the stone around them.
const POOLS := [Vector2(8.0, 4.0) * WorldMap.SCALE, Vector2(6.6, 3.5) * WorldMap.SCALE, Vector2(5.2, 3.0) * WorldMap.SCALE]

## The rest are world units, as people are. Wide enough to walk through.
const WALK := 1.4
const BUILDING_GAP := 1.1
const PATH_GAP := 0.5
const DRIVEWAY_GAP := 0.4
const ALLEY_GAP := 1.0
## From a street, whose sidewalk may be drawn in its verge.
const STREET_GAP := 3.2
const WATER_GAP := 1.0
## Kept free before a garage's door.
const GARAGE_WAY := 7.5
## Two buildings closer than this are one row.
const ALONE_GAP := 0.5 * WorldMap.SCALE
const GATE := 1.6
## Kept free on both sides of a gate.
const GATE_WAY := 1.8
## A fence this close along another is the same fence.
const SHARED := 0.7
## How far from the corner of the house its fence meets it. Doors keep further away.
const CORNER := 0.15
const RAILING_GAP := 1.8
## The stone around a pool.
const RIM := 0.7
const BED := Vector2(2.6, 1.2)
const TABLE_REACH := 1.4
const TREE_ROOM := 1.2
const LEAST_DOOR_WALL := 2.2

## Results: { "house": id, "name": what PlaceSeed calls that, "outline", "bounds", "door_at", "patio", "pool", "fences",
## "things" }.
## "patio" is empty or { "outline", "porch", "along", "corner", "tint", "tag" }.
## "pool" is empty or { "middle", "along", "half", "cut", "murky", "outline": the
## water, "around": with the stone }.
## "fences" are as WorldMap.fences_of() gives them, and "things" as objects_in() does.
var yards: Array[Dictionary] = []

var _world: WorldMap
var _lots: DrivewayMaker
var _inside: Rect2
var _fences: Array[PackedVector2Array] = []
var _fence_grid := {}
var _yard_grid := {}
## Ground kept free outside gates, which later yards may not take.
var _ways: Array[PackedVector2Array] = []
var _way_grid := {}
var _mapped_trees := {}

# About the yard being made. Its frame has the street towards -Y, and the house's own
# corner in the middle.
var _frame: Transform2D
var _house: PackedVector2Array
var _region: PackedVector2Array
## How much the wall with the door drops for each unit to the right: few are square.
var _slope := 0.0
var _box: Rect2
var _used: Array[Rect2] = []


func make(world: WorldMap, lots: DrivewayMaker, tile_rect: Rect2, fences: Array[PackedVector2Array], budget: FrameBudget = null) -> void:
	_world = world
	_lots = lots
	# So far inside the tile that nothing of the next one can be in the way, whichever
	# is read first.
	_inside = tile_rect.grow(-DrivewayMaker.TILE_GAP)
	for fence in fences:
		_file_fence(fence)
		if budget:
			await budget.check()
	for id in lots._homes:
		if budget:
			await budget.check()
		if not world.is_house(id):
			continue
		var name: Variant = lots._names[id]
		var rng := PlaceSeed.rng(name, "backyard")
		# Always drawn, so that what one part gets never changes the others.
		var luck := { "has": rng.randf() < CHANCE, "deep": lerpf(DEPTH.x, DEPTH.y, rng.randf()), "right": rng.randf() < 0.5,
				"fence": rng.randf() < FENCE_CHANCE, "patio": rng.randf() < PATIO_CHANCE, "pool": rng.randf() < POOL_CHANCE,
				"garden": rng.randf() < GARDEN_CHANCE }
		if luck.has and _inside.encloses(world.bounds[id]) and _stands_alone(id):
			_lay_out(id, name, luck)


# --- Where ---

func _stands_alone(id: int) -> bool:
	if ["semidetached_house", "terrace"].has(_world.facts_of(id).class):
		return false
	var outline := _world.buildings[id]
	var box := _world.bounds[id].grow(ALONE_GAP)
	var around := PackedVector2Array()
	for other in SidewalkMaker._near(_lots._home_grid, box):
		if other != id and box.intersects(_world.bounds[other]):
			if around.is_empty():
				around = Geometry2D.offset_polygon(outline, ALONE_GAP)[0]
			if not Geometry2D.intersect_polygons(around, _world.buildings[other]).is_empty():
				return false
	# Those of the next tile are not in that list.
	for n in SidewalkMaker._near(_lots._outline_grid, box):
		if not box.intersects(_lots._boxes[n]) or _lots._boxes[n] == _world.bounds[id]:
			continue
		if around.is_empty():
			around = Geometry2D.offset_polygon(outline, ALONE_GAP)[0]
		# A shed or a garage may touch it.
		if WorldMap._area(_lots._outlines[n]) > DrivewayMaker.GARAGE_AREA.y * WorldMap.SCALE * WorldMap.SCALE \
				and not Geometry2D.intersect_polygons(around, _lots._outlines[n]).is_empty():
			return false
	return true


func _lay_out(id: int, name: Variant, luck: Dictionary) -> void:
	var street := {}
	for road in _lots._roads_close(id):
		if road.sort == "street":
			street = road
	if street.is_empty():
		return
	var outline := _world.buildings[id]
	var out := DrivewayMaker._way_of_walls(outline, (_world.bounds[id].get_center() - street.on).normalized())
	_frame = Transform2D(out.orthogonal(), out, outline[0])
	_house = outline * _frame
	var door := _find_door(id)
	if not door.is_finite():
		return
	var limits := _fit(id, door, luck.deep)
	if not limits.has_area():
		return
	var returns := _shape(limits)
	if _region.is_empty() or not Geometry2D.is_point_in_polygon(door + Vector2(0, 1.0), _region):
		return
	var yard := { "house": id, "name": name, "outline": _frame * _region, "door_at": _frame * door, "patio": {}, "pool": {}, "fences": [], "things": [] }
	yard.bounds = WorldMap._bounds_of(yard.outline)
	_used = [Rect2(door - Vector2(GATE / 2.0, 0.5), Vector2(GATE, 3.0))]
	for chunk in WorldMap.chunks_in(yard.bounds):
		for tree: Dictionary in _world._chunk_mapped_trees.get(chunk, []):
			_used.append(Rect2((tree.at as Vector2) * _frame, Vector2.ZERO).grow(TREE_ROOM))
	var fenced := {}
	if luck.fence or not (luck.patio or luck.pool or luck.garden):
		fenced = _find_gate(returns, luck.right)
	if luck.patio:
		_add_patio(yard, door, PlaceSeed.rng(name, "patio"))
	if luck.pool:
		_add_pool(yard, PlaceSeed.rng(name, "pool"))
	if luck.garden:
		_add_garden(yard, PlaceSeed.rng(name, "garden"))
	if not fenced.is_empty():
		_add_fences(yard, returns, fenced, PlaceSeed.rng(name, "fence"))
	if yard.patio.is_empty() and yard.pool.is_empty() and yard.fences.is_empty() and yard.things.is_empty():
		return
	SidewalkMaker._file(_yard_grid, yards.size(), yard.bounds.position, yard.bounds.end)
	yards.append(yard)


## The middle of the longest wall at the back, where the door goes.
func _find_door(id: int) -> Vector2:
	var outline := _world.buildings[id]
	var garage: Dictionary = _world.garages.get(id, {})
	var longest := LEAST_DOOR_WALL
	var found := Vector2.INF
	for i in _house.size():
		var a := _house[i - 1]
		var b := _house[i]
		var length := a.distance_to(b)
		if length <= longest or absf(b.y - a.y) > length * 0.5 or Geometry2D.is_point_in_polygon((a + b) / 2.0 + Vector2(0, 0.3), _house):
			continue
		if not garage.is_empty() and garage.attached and GarageMaker.has_wall(garage, outline[i - 1], outline[i]):
			continue
		longest = length
		found = (a + b) / 2.0
		_slope = (b.y - a.y) / (b.x - a.x)
	return found


## The ground there is for a yard: a rectangle around the back of the house, cut back
## from one side or another until nothing is in the way. Empty when too little is left.
func _fit(id: int, door: Vector2, depth: float) -> Rect2:
	var house := WorldMap._bounds_of(_house)
	var low := Vector2(house.position.x - ASIDE, minf(_back_corner(true).y, _back_corner(false).y) - CORNER)
	var high := Vector2(house.end.x + ASIDE, house.end.y + depth)
	var reach := WorldMap._bounds_of(_frame * WorldMap._rect_polygon(Rect2(low, high - low)))
	# Halfway to the houses beside it and behind it.
	for other in SidewalkMaker._near(_lots._home_grid, reach.grow(ASIDE)):
		if other == id:
			continue
		var box := WorldMap._bounds_of(_world.buildings[other] * _frame)
		var beside := box.end.y > low.y - ASIDE and box.position.y < high.y
		if beside and box.position.x >= house.end.x:
			high.x = minf(high.x, (house.end.x + box.position.x) / 2.0)
		elif beside and box.end.x <= house.position.x:
			low.x = maxf(low.x, (house.position.x + box.end.x) / 2.0)
		elif box.position.y >= house.end.y:
			high.y = minf(high.y, (house.end.y + box.position.y) / 2.0)
	var limits := Rect2(low, high - low)
	for shape in _in_the_way(id, reach):
		for part in Geometry2D.intersect_polygons(shape * _frame, WorldMap._rect_polygon(limits)):
			var box := WorldMap._bounds_of(part)
			if not limits.intersects(box):
				continue
			# Cut where the most is left, with the door still on it.
			var best := Rect2()
			if door.x - box.end.x > WALK:
				best = Rect2(box.end.x, limits.position.y, limits.end.x - box.end.x, limits.size.y)
			if box.position.x - door.x > WALK:
				var left := Rect2(limits.position, Vector2(box.position.x - limits.position.x, limits.size.y))
				best = left if left.get_area() > best.get_area() else best
			if box.position.y - house.end.y > LEAST.y:
				var near := Rect2(limits.position, Vector2(limits.size.x, box.position.y - limits.position.y))
				best = near if near.get_area() > best.get_area() else best
			limits = best
			if limits.size.x < LEAST.x or limits.end.y - house.end.y < LEAST.y:
				return Rect2()
	if limits.size.x < LEAST.x or limits.end.y - house.end.y < LEAST.y:
		return Rect2()
	if not _inside.encloses(WorldMap._bounds_of(_frame * WorldMap._rect_polygon(limits))):
		return Rect2()
	return limits


## Everything a yard must keep off, with room around it.
func _in_the_way(id: int, reach: Rect2) -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	var near := reach.grow(BUILDING_GAP)
	for n in SidewalkMaker._near(_lots._outline_grid, near):
		if near.intersects(_lots._boxes[n]) and _lots._boxes[n] != _world.bounds[id]:
			found.append_array(Geometry2D.offset_polygon(_lots._outlines[n], BUILDING_GAP, Geometry2D.JOIN_MITER))
	for n in SidewalkMaker._near(_yard_grid, reach):
		if reach.intersects(yards[n].bounds):
			found.append(yards[n].outline)
	for n in SidewalkMaker._near(_way_grid, reach):
		found.append(_ways[n])
	for road in _lots._roads_near(reach.grow(20.0)):
		var gap: float = STREET_GAP if road.sort in ["street", "main"] else ALLEY_GAP
		found.append(_strip_around(road.a, road.b, road.half + gap))
	for n in SidewalkMaker._near(_lots._path_grid, reach.grow(SidewalkMaker.WIDTH)):
		found.append(_strip_around(_lots._paths[n][0], _lots._paths[n][1], SidewalkMaker.WIDTH / 2.0 + PATH_GAP))
	for n in SidewalkMaker._near(_lots._made_grid, reach):
		found.append_array(Geometry2D.offset_polygon(_lots.driveways[n].outline, DRIVEWAY_GAP))
	for building in _world.buildings_near(reach.grow(GARAGE_WAY)):
		if _world.garages.has(building):
			var garage: Dictionary = _world.garages[building]
			found.append(DrivewayMaker._strip(garage.door_at, garage.door_at - garage.out * GARAGE_WAY, garage.door_width / 2.0 + 0.3))
	for chunk in WorldMap.chunks_in(reach):
		for area: Dictionary in _world.areas_in(chunk):
			if area.kind == "water":
				found.append_array(Geometry2D.offset_polygon(area.polygon, WATER_GAP))
		for stream: Dictionary in _world.streams_in(chunk):
			found.append_array(Geometry2D.offset_polyline(stream.points, stream.width / 2.0 + WATER_GAP))
	return found


static func _strip_around(a: Vector2, b: Vector2, half: float) -> PackedVector2Array:
	var on := (b - a).normalized() * half
	return DrivewayMaker._strip(a - on, b + on, half)


## The corner where one side of the house meets its back.
func _back_corner(right: bool) -> Vector2:
	var side := WorldMap._bounds_of(_house)
	var found := Vector2(0, -INF)
	for corner in _house:
		var away := side.end.x - corner.x if right else corner.x - side.position.x
		if away < 1.5 * WorldMap.SCALE and corner.y > found.y:
			found = corner
	return found


## Works out the yard's shape: its limits without the house and without the ground
## beside it. Returns where its fence would run, each part as { "line", "out" }, with
## the way out of the yard.
func _shape(limits: Rect2) -> Array[Dictionary]:
	_box = limits
	_region = PackedVector2Array()
	var pieces: Array[PackedVector2Array] = [WorldMap._rect_polygon(limits)]
	var lines: Array[Dictionary] = []
	for right: bool in [false, true]:
		var x := limits.end.x if right else limits.position.x
		var inward := Vector2(-1.0 if right else 1.0, 0.0)
		var y := _back_corner(right).y - CORNER
		var wall := _hit(Vector2(x, y), inward)
		if not Geometry2D.is_point_in_polygon(Vector2(x, y), _house) and is_finite(wall):
			# Past the side of the house: a short piece joins the two.
			var on := Vector2(x, y) + inward * wall
			if wall > 0.1:
				lines.append({ "line": PackedVector2Array([Vector2(x, y), on]), "out": Vector2(0, -1), "sort": "front" })
			var beside := Rect2(Vector2(x, limits.position.y - 1.0), Vector2.ZERO).expand(Vector2(on.x + inward.x * 0.2, y))
			pieces = _without(pieces, WorldMap._rect_polygon(beside.expand(Vector2(x - inward.x, y))))
			lines.append({ "line": PackedVector2Array([Vector2(x, y), Vector2(x, limits.end.y)]), "out": -inward, "sort": "side" })
		else:
			var up := _hit(Vector2(x, limits.end.y), Vector2(0, -1))
			var from := limits.end.y - up if is_finite(up) else limits.position.y
			lines.append({ "line": PackedVector2Array([Vector2(x, from), Vector2(x, limits.end.y)]), "out": -inward, "sort": "side" })
	lines.append({ "line": PackedVector2Array([Vector2(limits.position.x, limits.end.y), limits.end]), "out": Vector2(0, 1), "sort": "back" })
	pieces = _without(pieces, _house)
	for piece in pieces:
		if not Geometry2D.is_polygon_clockwise(piece) and (_region.is_empty() or WorldMap._area(piece) > WorldMap._area(_region)):
			_region = piece
	return lines


static func _without(pieces: Array[PackedVector2Array], hole: PackedVector2Array) -> Array[PackedVector2Array]:
	var left: Array[PackedVector2Array] = []
	for piece in pieces:
		left.append_array(Geometry2D.clip_polygons(piece, hole))
	return left


## How far the house is from a spot in one direction, or INF.
func _hit(from: Vector2, way: Vector2) -> float:
	var nearest := INF
	for i in _house.size():
		var on: Variant = Geometry2D.segment_intersects_segment(from, from + way * 1000.0, _house[i - 1], _house[i])
		if on != null:
			nearest = minf(nearest, from.distance_to(on))
	return nearest


# --- What is in it ---

## True when a rectangle lies in the yard, `gap` clear of everything else in it.
func _has_room(place: Rect2, gap: float) -> bool:
	if not _box.encloses(place) or _used.any(func(other: Rect2) -> bool: return other.grow(gap).intersects(place)):
		return false
	var walk_round := WorldMap._rect_polygon(place.grow(gap))
	return Geometry2D.intersect_polygons(walk_round, _house).is_empty() and Geometry2D.clip_polygons(WorldMap._rect_polygon(place), _region).is_empty()


func _add_patio(yard: Dictionary, door: Vector2, rng: RandomNumberGenerator) -> void:
	var width := lerpf(PATIO_WIDTH.x, PATIO_WIDTH.y, rng.randf())
	var deep := lerpf(PATIO_DEPTH.x, PATIO_DEPTH.y, rng.randf())
	var porch := rng.randf() < PORCH_CHANCE
	var tint: Color = PORCH_TINTS[rng.randi() % PORCH_TINTS.size()]
	var tag := rng.randf_range(0.0, 97.0)
	var table := rng.randf() < TABLE_CHANCE
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var turn := rng.randf_range(-0.25, 0.25)
	width = minf(width, _box.size.x - 0.6)
	deep = minf(deep, _box.end.y - door.y - WALK)
	var left := clampf(door.x - width / 2.0, _box.position.x + 0.3, _box.end.x - 0.3 - width)
	var place := Rect2(left, door.y, width, deep)
	var against := WorldMap._rect_polygon(place)
	for i in 2:
		# A hair into the wall, which may run at a slant.
		against[i].y += (against[i].x - door.x) * _slope - 0.05
	var shapes := Geometry2D.intersect_polygons(against, _region)
	if shapes.is_empty() or Geometry2D.is_polygon_clockwise(shapes[0]) or WorldMap._area(shapes[0]) < place.get_area() * 0.75:
		return
	# Nothing may stand in its place already, as a tree does.
	if _used.slice(1).any(func(other: Rect2) -> bool: return other.intersects(place)):
		return
	yard.patio = { "outline": _frame * shapes[0], "porch": porch, "along": _frame.y, "corner": _frame * place.position, "tint": tint, "tag": tag }
	if porch:
		_add_railing(yard, place, door.x, tint)
	_used.append(place)
	if table and minf(door.x - place.position.x, place.end.x - door.x) > TABLE_REACH * 2.0 + 1.4 and deep > TABLE_REACH * 2.0 + 0.6:
		var at := Vector2(place.end.x - TABLE_REACH - 0.4 if side > 0.0 else place.position.x + TABLE_REACH + 0.4, place.end.y - TABLE_REACH - 0.4)
		_add_thing(yard, "PatioTable", at, turn)


## Around a porch, with a way out opposite the door.
func _add_railing(yard: Dictionary, place: Rect2, door: float, tint: Color) -> void:
	var gap := RAILING_GAP / 2.0
	var front := place.end.y - 0.1
	var ends := [place.position.x + 0.1, place.end.x - 0.1]
	var way := clampf(door, ends[0] + gap, ends[1] - gap)
	for i in 2:
		var line := PackedVector2Array([Vector2(ends[i], front), Vector2(way + (gap if i == 1 else -gap), front)])
		var up := _hit(line[0], Vector2(0, -1))
		line.insert(0, Vector2(ends[i], front - (up if up < place.size.y + 1.0 else place.size.y)))
		_put_fence(yard, _frame * line, "railing", tint)


func _add_pool(yard: Dictionary, rng: RandomNumberGenerator) -> void:
	var first := rng.randi_range(0, POOLS.size() - 1)
	var cut := rng.randf_range(0.6, 1.1) if rng.randf() < 0.45 else 0.0
	var murky := rng.randf() < MURKY_CHANCE
	var ladder := 1.0 if rng.randf() < 0.5 else -1.0
	var sides := [0.5, 0.1, 0.9] if rng.randf() < 0.5 else [0.5, 0.9, 0.1]
	for size: Vector2 in POOLS.slice(first):
		for turned: bool in [false, true]:
			var half := (Vector2(size.y, size.x) if turned else size) / 2.0
			var around := half + Vector2.ONE * RIM
			var room := _box.grow(-WALK - 0.1).grow_individual(-around.x, -around.y, -around.x, -around.y)
			if room.size.x < 0.0 or room.size.y < 0.0:
				continue
			for down: float in [0.5, 0.75, 1.0]:
				for along: float in sides:
					var middle := room.position + room.size * Vector2(along, down)
					var place := Rect2(middle - around, around * 2.0)
					if not _has_room(place, WALK):
						continue
					_used.append(place)
					var water := _cut_corners(half, cut)
					var rim := _cut_corners(around, cut + RIM * 0.6 if cut > 0.0 else 0.0)
					yard.pool = { "middle": _frame * middle, "along": _frame.x, "half": half, "cut": cut, "murky": murky,
							"outline": _frame * (Transform2D(0.0, middle) * water), "around": _frame * (Transform2D(0.0, middle) * rim) }
					# At one end, clear of the corners.
					var at := Vector2(ladder * half.x, 0.0) if half.x > half.y else Vector2(0.0, ladder * half.y)
					_add_thing(yard, "PoolLadder", middle + at, at.angle_to(Vector2(0, -1)))
					return


static func _cut_corners(half: Vector2, cut: float) -> PackedVector2Array:
	if cut <= 0.0:
		return WorldMap._rect_polygon(Rect2(-half, half * 2.0))
	return PackedVector2Array([Vector2(-half.x + cut, -half.y), Vector2(half.x - cut, -half.y), Vector2(half.x, -half.y + cut), Vector2(half.x, half.y - cut),
			Vector2(half.x - cut, half.y), Vector2(-half.x + cut, half.y), Vector2(-half.x, half.y - cut), Vector2(-half.x, -half.y + cut)])


## Raised beds in rows, in a corner at the back.
func _add_garden(yard: Dictionary, rng: RandomNumberGenerator) -> void:
	var columns := rng.randi_range(1, 3)
	var rows := rng.randi_range(1, 2)
	var right := rng.randf() < 0.5
	var kinds := []
	for i in 6:
		kinds.append(["GardenGreens", "GardenTomatoes", "GardenFlowers"][rng.randi_range(0, 2)])
	while columns > 0:
		var size := Vector2(columns, rows) * (BED + Vector2.ONE * WALK) - Vector2.ONE * WALK
		for on_right: bool in [right, not right]:
			var corner := Vector2(_box.end.x - 0.5 - size.x if on_right else _box.position.x + 0.5, _box.end.y - 0.5 - size.y)
			if not _has_room(Rect2(corner, size), WALK):
				continue
			for i in columns * rows:
				var middle := corner + BED / 2.0 + Vector2(i % columns, i / columns) * (BED + Vector2.ONE * WALK)
				_add_thing(yard, kinds[i], middle, 0.0)
			_used.append(Rect2(corner, size))
			return
		if rows > 1:
			rows -= 1
		else:
			columns -= 1


## Something with a model, turned by `turn` from facing the house.
func _add_thing(yard: Dictionary, kind: String, at: Vector2, turn: float) -> void:
	var spot := _frame * at
	var facing := -_frame.y
	var reach: float = StreetObjects.REACH[kind]
	yard.things.append({ "kind": kind, "at": spot, "turn": facing.angle_to(Vector2(0, -1)) + turn, "reach": reach, "bounds": Rect2(spot, Vector2.ZERO).grow(reach) })


# --- Its fence ---

## Where the gate goes: { "line": number of the part of the fence, "at" }, or nothing
## when none would lead anywhere.
func _find_gate(lines: Array[Dictionary], right: bool) -> Dictionary:
	var order := range(lines.size())
	if right:
		order.reverse()
	for sort: String in ["front", "back", "side"]:
		for n: int in order:
			var part := lines[n]
			if part.sort != sort:
				continue
			var a: Vector2 = part.line[0]
			var b: Vector2 = part.line[1]
			var length := a.distance_to(b)
			if length < GATE + 0.6:
				continue
			var least := (GATE / 2.0 + 0.3) / length
			for share: float in [0.5, 0.2, 0.8]:
				var at := a.lerp(b, clampf(share, least, 1.0 - least))
				var way := DrivewayMaker._strip(_frame * (at + part.out * 0.1), _frame * (at + part.out * GATE_WAY), GATE / 2.0)
				if not _leads_out(way):
					continue
				SidewalkMaker._file(_way_grid, _ways.size(), WorldMap._bounds_of(way).position, WorldMap._bounds_of(way).end)
				_ways.append(way)
				var inside: Vector2 = at - part.out * GATE_WAY
				var side: Vector2 = part.out.orthogonal() * GATE / 2.0
				_used.append(Rect2(at - side, Vector2.ZERO).expand(at + side).expand(inside - side).expand(inside + side))
				return { "line": n, "at": at }
	return {}


func _leads_out(way: PackedVector2Array) -> bool:
	var box := WorldMap._bounds_of(way)
	for n in SidewalkMaker._near(_lots._outline_grid, box):
		if DrivewayMaker._touch(way, _lots._outlines[n]):
			return false
	for n in SidewalkMaker._near(_yard_grid, box):
		if DrivewayMaker._touch(way, yards[n].outline):
			return false
	for n in SidewalkMaker._near(_fence_grid, box):
		if not Geometry2D.intersect_polyline_with_polygon(_fences[n], way).is_empty():
			return false
	for chunk in WorldMap.chunks_in(box):
		for area: Dictionary in _world.areas_in(chunk):
			if area.kind == "water" and DrivewayMaker._touch(way, area.polygon):
				return false
	return true


func _add_fences(yard: Dictionary, lines: Array[Dictionary], gate: Dictionary, rng: RandomNumberGenerator) -> void:
	var kind: String = Cars._pick(rng, FENCES)
	var tint: Color = FENCE_TINTS[kind][rng.randi() % FENCE_TINTS[kind].size()]
	var made: Array[PackedVector2Array] = []
	for n in lines.size():
		var a: Vector2 = lines[n].line[0]
		var b: Vector2 = lines[n].line[1]
		var parts: Array[PackedVector2Array] = [PackedVector2Array([a, b])]
		if n == gate.line:
			var half := (b - a).normalized() * GATE / 2.0
			parts = [PackedVector2Array([a, gate.at - half]), PackedVector2Array([gate.at + half, b])]
		for part in parts:
			for left in _not_shared(_frame * part):
				if left[0].distance_to(left[-1]) > 0.3:
					made.append(left)
	for line in made:
		_put_fence(yard, line, kind, tint)
		_file_fence(line)


## What is left of a line where no other fence runs right along it.
func _not_shared(line: PackedVector2Array) -> Array[PackedVector2Array]:
	var left: Array[PackedVector2Array] = [line]
	var way := (line[1] - line[0]).normalized()
	for n in SidewalkMaker._near(_fence_grid, WorldMap._bounds_of(line).grow(SHARED)):
		var other := _fences[n]
		if absf((other[1] - other[0]).normalized().dot(way)) < 0.97:
			continue
		var beside := DrivewayMaker._strip(other[0], other[1], SHARED)
		var still: Array[PackedVector2Array] = []
		for part in left:
			still.append_array(Geometry2D.clip_polyline_with_polygon(part, beside))
		left = still
	return left


static func _put_fence(yard: Dictionary, line: PackedVector2Array, kind: String, tint: Color) -> void:
	yard.fences.append({ "points": line, "kind": kind, "bounds": WorldMap._bounds_of(line), "tint": tint, "made": true })


func _file_fence(line: PackedVector2Array) -> void:
	for i in range(1, line.size()):
		if line[i - 1].distance_to(line[i]) > 0.05:
			SidewalkMaker._file(_fence_grid, _fences.size(), line[i - 1], line[i])
			_fences.append(PackedVector2Array([line[i - 1], line[i]]))
