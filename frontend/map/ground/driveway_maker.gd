class_name DrivewayMaker
extends RefCounted
## Makes up the driveways the map lacks, a tile at a time. Which houses get one,
## on which side and of what comes from PlaceSeed. The rules, and what holds
## each one up:
##
## 1. Only houses get one, and not all of them (CHANCE). A house that the map
##    gives a driveway or a car park keeps that one alone (_is_served).
## 2. It always reaches a street, or an alley where that is nearer, and meets it
##    close to square (_reach_road). Never a highway or a path.
## 3. It leads to the house's own garage if one stands apart from it (_to_garage).
##    A garage right at an alley needs none, and neither does its house. Or else
##    it leads to a wing that sticks out towards the street, which is mostly a
##    garage (_to_wing), or along a side of the house (_beside), or up to its
##    front (_before).
## 4. It is straight, runs the way the house's walls do and is long enough for a
##    car (SHORTEST).
## 5. It keeps clear of buildings, fences, water, street objects, mapped trees,
##    crosswalks and other driveways (_is_clear). It may cross a sidewalk, but
##    not lie along one, nor run past a house that stands closer to the street
##    (_passes_a_house).
## 6. It does not come out at a corner (_is_clear_of_corners).
##
## Where nothing fits, as between houses wall to wall, there is none. Made-up
## trees and plants come later and keep off it, as off any road.

## Streets that driveways come out on.
const STREETS := ["minor", "tertiary", "secondary", "primary"]
const CHANCE := 0.88
## Sizes that go with the map grow with it. The others are world units.
const WIDTH := 3.0 * WorldMap.SCALE
## In front of a garage or a wide house, there may be room for two cars.
const DOUBLE_WIDTH := 5.0 * WorldMap.SCALE
const DOUBLE_CHANCE := 0.4
## A car is about 7 long. Counted from the kerb.
const SHORTEST := 10.0
const LONGEST := 45.0 * WorldMap.SCALE
## A garage may stand closer to its alley than a car is long. Closer than this,
## it opens right onto it.
const SHORTEST_TO_GARAGE := 3.0
const WALL_GAP := 0.7
const FENCE_GAP := 0.3
const OBJECT_GAP := 0.4
const DRIVEWAY_GAP := 1.5
const TREE_GAP := 1.2
const CROSSING_GAP := 2.0
## Between the side of a driveway and the kerb of a side street.
const CORNER_GAP := 7.0
## A garage this close to a house is that house's.
const GARAGE_REACH := 25.0 * WorldMap.SCALE
## Real square meters.
const GARAGE_AREA := Vector2(15.0, 75.0)
## A wing this wide that sticks out this far is taken for a garage.
const WING_WIDTH := Vector2(4.0, 10.0) * WorldMap.SCALE
const WING_OUT := 1.5 * WorldMap.SCALE
## Another house this close to a driveway's side is one it would run past.
const PAST_HOUSE := 6.0 * WorldMap.SCALE
## A mapped driveway or car park lane this close to a house serves it.
const SERVED_REACH := 7.0 * WorldMap.SCALE
## How far a street may turn from the way the house faces, as the sine of the angle.
const MOST_SKEW := 0.4
## How far a driveway runs on under the edge of the street, which is ragged.
const UNDER_ROAD := 1.6
## How much wider it is at the kerb on each side, and over what length.
const FLARE := 1.3
const FLARE_LENGTH := 3.0
## Where to look for a street first.
const NEAR := 25.0 * WorldMap.SCALE

## Results: { "points": the line down the middle from the street to the house,
## "width", "outline", "bounds", "paved": "concrete" or "asphalt", "tag": a number for
## its slabs, "house": id, "garage": id of the garage it leads to, or -1, and what
## _reach_road() adds }.
var driveways: Array[Dictionary] = []

var _world: WorldMap
var _inside: Rect2
## Outlines of the buildings that reach into the tile, and the numbers of those in
## each cell. Only those the tile itself has, so that it does not matter which
## tiles were read before.
var _outlines: Array[PackedVector2Array] = []
var _boxes: Array[Rect2] = []
var _outline_grid := {}
## Pieces of roads: { "a", "b", "half", "sort" }, where `sort` is "street" or
## "alley" for those that driveways come out on, or else "main" or "lane".
var _roads: Array[Dictionary] = []
var _road_grid := {}
## [a, b] of pieces of sidewalks and paths. There are many more of these.
var _paths: Array[PackedVector2Array] = []
var _path_grid := {}
var _houses := PackedInt32Array()
var _house_grid := {}
## House -> its garages that stand apart.
var _garages := {}
var _made_grid := {}
## Building -> what _roads_close() found.
var _close := {}
var _budget: FrameBudget


## `names` holds the tile's own buildings: id -> its name for PlaceSeed. `streets`
## and `lanes` are as WorldMap.add_tile() reads them, and `paths` the lines of
## footpaths and sidewalks, made up or not.
func make(world: WorldMap, tile_rect: Rect2, names: Dictionary, edge_buildings: Array[PackedVector2Array], streets: Array[Dictionary],
		lanes: Array[Dictionary], paths: Array[PackedVector2Array], budget: FrameBudget = null) -> void:
	_world = world
	_inside = tile_rect
	_budget = budget
	for street in streets:
		if street.level != "tunnel":
			_file_road(street.points, street.half, "street" if STREETS.has(street.kind) and street.level != "bridge" else "main")
	for lane in lanes:
		if lane.level != "tunnel":
			_file_road(lane.points, lane.half, "alley" if lane.service == "alley" else "lane")
	for path in paths:
		for i in range(1, path.size()):
			SidewalkMaker._file(_path_grid, _paths.size(), path[i - 1], path[i])
			_paths.append(PackedVector2Array([path[i - 1], path[i]]))
	for outline in edge_buildings:
		_file_outline(outline)
	var small := PackedInt32Array()
	for id: int in names:
		_file_outline(world.buildings[id])
		if _is_garage_sized(id):
			small.append(id)
		elif world.is_house(id):
			_add_house(id)
		if _budget:
			await _budget.check()
	await _sort_small(small)
	for id in _houses:
		if _budget:
			await _budget.check()
		var rng := PlaceSeed.rng(names[id], "driveway")
		# Always drawn, so that what one house gets never changes its other luck.
		var luck := { "has": rng.randf() < CHANCE, "right": rng.randf() < 0.5, "double": rng.randf() < DOUBLE_CHANCE,
				"depth": rng.randf_range(0.25, 0.75), "paved": "concrete" if rng.randf() < 0.6 else "asphalt", "tag": rng.randf_range(0.0, 97.0) }
		if luck.has and not _is_served(id):
			_serve(id, luck)


# --- Choosing ---

## Gives a house the first driveway that fits.
func _serve(id: int, luck: Dictionary) -> void:
	var outline := _world.buildings[id]
	var middle := _world.bounds[id].get_center()
	var roads := _roads_close(id)
	for garage: int in _garages.get(id, []):
		var ways: Array[Vector2] = []
		for road in _roads_close(garage) + roads:
			var out := _way_of_walls(_world.buildings[garage], (_world.bounds[garage].get_center() - road.on).normalized())
			if not ways.any(func(other: Vector2) -> bool: return other.dot(out) > 0.99):
				ways.append(out)
		for out in ways:
			for found in _to_garage(garage, outline, out):
				if _lay(found, out, id, luck):
					return
		if _opens_on_alley(garage):
			return
	for road in roads:
		var out := _way_of_walls(outline, (middle - road.on).normalized())
		var across := out.orthogonal() # to the right, seen from the street
		if not luck.right:
			across = -across
		for found in _to_wing(outline, out) + _beside(outline, out, across, luck.depth) + _before(outline, out, across, luck.double):
			if _lay(found, out, id, luck):
				return


## Adds a driveway if there is room for it.
func _lay(found: Dictionary, out: Vector2, id: int, luck: Dictionary) -> bool:
	var garage: int = found.get("garage", -1)
	var driveway := _reach_road(found.end, out, found.half, SHORTEST if garage < 0 else SHORTEST_TO_GARAGE)
	if driveway.is_empty() or not _is_clear(driveway) or _passes_a_house(driveway, id):
		return false
	driveway.paved = luck.paved
	driveway.tag = luck.tag
	driveway.house = id
	driveway.garage = garage
	SidewalkMaker._file(_made_grid, driveways.size(), driveway.bounds.position, driveway.bounds.end)
	driveways.append(driveway)
	return true


## The nearest place on a street and on an alley, nearest first, seen from the
## middle of a building.
func _roads_close(id: int) -> Array[Dictionary]:
	if _close.has(id):
		return _close[id]
	var middle := _world.bounds[id].get_center()
	var best := {}
	# Most stand near a street, and looking far takes long.
	for reach: float in [NEAR, LONGEST + 20.0]:
		for n in SidewalkMaker._near(_road_grid, Rect2(middle, Vector2.ZERO).grow(reach)):
			var road := _roads[n]
			if road.sort != "street" and road.sort != "alley":
				continue
			var on := Geometry2D.get_closest_point_to_segment(middle, road.a, road.b)
			var away := on.distance_to(middle)
			if away > 0.1 and away < reach and (not best.has(road.sort) or away < best[road.sort].away):
				best[road.sort] = { "on": on, "away": away, "sort": road.sort }
		if best.has("street"):
			break
	var found: Array[Dictionary] = []
	found.assign(best.values())
	found.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.away < q.away)
	_close[id] = found
	return found


## The direction of the house's walls that comes closest to `way`.
static func _way_of_walls(outline: PackedVector2Array, way: Vector2) -> Vector2:
	# Every wall says how the house is turned, the long ones loudest.
	var turned := Vector2.ZERO
	for i in outline.size():
		var wall := outline[i] - outline[i - 1]
		turned += Vector2.from_angle(wall.angle() * 4.0) * wall.length()
	var turn := turned.angle() / 4.0
	return Vector2.from_angle(turn + roundf((way.angle() - turn) / (PI / 2.0)) * PI / 2.0)


## Up to a garage that stands apart, at its middle, or else as far to one side as
## it takes to get past the house.
func _to_garage(garage: int, house: PackedVector2Array, out: Vector2) -> Array[Dictionary]:
	var across := out.orthogonal()
	var size := _span(_world.buildings[garage], across)
	var sides := _span(house, across)
	var front := out * (_span(_world.buildings[garage], out).x - WALL_GAP - 0.05)
	var middle := (size.x + size.y) / 2.0
	var half := clampf((size.y - size.x) / 2.0 - 0.5, WIDTH / 2.0, DOUBLE_WIDTH / 2.0)
	var found: Array[Dictionary] = [{ "end": across * middle + front, "half": half, "garage": garage }]
	var past := WIDTH / 2.0 + WALL_GAP + 0.05
	for at: float in [middle, sides.y + past, sides.x - past]:
		if absf(at - middle) < (size.y - size.x) / 2.0:
			found.append({ "end": across * at + front, "half": WIDTH / 2.0, "garage": garage })
	return found


## Up to the middle of a wing in front of the rest of the house.
func _to_wing(outline: PackedVector2Array, out: Vector2) -> Array[Dictionary]:
	var across := out.orthogonal()
	var front := _span(outline, out).x
	var sides := _span(outline, across)
	var wing := Vector2(INF, -INF)
	for part in Geometry2D.intersect_polygons(outline, _strip(across * (sides.x - 1.0) + out * (front + WING_OUT / 2.0), across * (sides.y + 1.0) + out * (front + WING_OUT / 2.0), WING_OUT / 2.0)):
		var span := _span(part, across)
		wing = Vector2(minf(wing.x, span.x), maxf(wing.y, span.y))
	var width := wing.y - wing.x
	if width < WING_WIDTH.x or width > WING_WIDTH.y or width > (sides.y - sides.x) * 0.7:
		return []
	return [{ "end": across * (wing.x + wing.y) / 2.0 + out * (front - WALL_GAP - 0.05), "half": minf(width - 1.0, DOUBLE_WIDTH) / 2.0 }]


## Along one side of the house or the other, to somewhere behind its front.
func _beside(outline: PackedVector2Array, out: Vector2, across: Vector2, depth: float) -> Array[Dictionary]:
	var sides := _span(outline, across)
	var deep := _span(outline, out)
	var end := out * lerpf(deep.x, deep.y, depth)
	var aside := WIDTH / 2.0 + WALL_GAP + 0.05
	return [{ "end": end + across * (sides.y + aside), "half": WIDTH / 2.0 }, { "end": end + across * (sides.x - aside), "half": WIDTH / 2.0 }]


## Up to the front wall, near one end of it or the other.
func _before(outline: PackedVector2Array, out: Vector2, across: Vector2, double: bool) -> Array[Dictionary]:
	var sides := _span(outline, across)
	var found: Array[Dictionary] = []
	for half: float in [DOUBLE_WIDTH / 2.0, WIDTH / 2.0]:
		if half > WIDTH / 2.0 and (not double or sides.y - sides.x < DOUBLE_WIDTH * 2.0):
			continue
		for at: float in [sides.y - half - 0.5, sides.x + half + 0.5]:
			# The front can step back, so it stops at the wall it would really meet.
			var front := INF
			for strip in Geometry2D.intersect_polygons(outline, _strip(across * at - out * 1.0e4, across * at + out * 1.0e4, half)):
				front = minf(front, _span(strip, out).x)
			if front < INF:
				found.append({ "end": across * at + out * (front - WALL_GAP - 0.05), "half": half })
	return found


## Runs a driveway from its end back to the first road. Empty if that is not one
## it may come out on, or it would be too long, short or slanting.
func _reach_road(end: Vector2, out: Vector2, half: float, shortest: float) -> Dictionary:
	var far := end - out * (LONGEST + 20.0)
	var nearest := INF
	var hit := {}
	for road in _roads_near(Rect2(end, Vector2.ZERO).expand(far)):
		var on: Variant = Geometry2D.segment_intersects_segment(end, far, road.a, road.b)
		if on != null and end.distance_to(on) < nearest:
			nearest = end.distance_to(on)
			hit = road
	if hit.is_empty() or (hit.sort != "street" and hit.sort != "alley"):
		return {}
	var way: Vector2 = (hit.b - hit.a).normalized()
	if absf(way.dot(out)) > MOST_SKEW:
		return {}
	var square := absf(way.cross(out))
	var kerb: Vector2 = end - out * (nearest - hit.half / square)
	if nearest <= hit.half / square:
		return {}
	var length: float = kerb.distance_to(end)
	if length < shortest or length > LONGEST:
		return {}
	# Both corners must get under the road, though it runs at a slant.
	var under := UNDER_ROAD + half * absf(way.dot(out)) / square
	var start: Vector2 = kerb - out * minf(under, hit.half / square)
	if not _inside.has_point(start) or not _inside.has_point(end):
		return {}
	var side := out.orthogonal() * half
	var flare := out.orthogonal() * (half + FLARE)
	var flare_length := minf(FLARE_LENGTH, length * 0.7)
	var bend: Vector2 = kerb + out * flare_length
	var shape := PackedVector2Array([start - flare, kerb - flare, bend - side, end - side, end + side, bend + side, kerb + flare, start + flare])
	# "kerb" is where it meets the road, "road", and "out" the way from there.
	return { "points": PackedVector2Array([start, end]), "width": half * 2.0, "outline": shape, "bounds": WorldMap._bounds_of(shape),
			"road": hit, "kerb": kerb, "half": half, "out": out }


# --- Room ---

func _is_served(id: int) -> bool:
	var outline := _world.buildings[id]
	for road in _roads_near(_world.bounds[id].grow(SERVED_REACH)):
		if road.sort != "lane":
			continue
		for i in outline.size():
			var ends := Geometry2D.get_closest_points_between_segments(outline[i - 1], outline[i], road.a, road.b)
			if ends[0].distance_to(ends[1]) < SERVED_REACH:
				return true
	return false


func _is_clear(driveway: Dictionary) -> bool:
	var line: PackedVector2Array = driveway.points
	var shape: PackedVector2Array = driveway.outline
	var box: Rect2 = driveway.bounds
	var with_room := _strip(line[0], line[1], driveway.half + WALL_GAP)
	var room_box := WorldMap._bounds_of(with_room)
	for n in SidewalkMaker._near(_outline_grid, room_box):
		if room_box.intersects(_boxes[n]) and not Geometry2D.intersect_polygons(with_room, _outlines[n]).is_empty():
			return false
	var apart := _strip(line[0], line[1], driveway.half + FLARE + DRIVEWAY_GAP)
	for n in SidewalkMaker._near(_made_grid, box.grow(DRIVEWAY_GAP)):
		if _touch(apart, driveways[n].outline):
			return false
	if not _is_clear_of_corners(driveway):
		return false
	for fence: Dictionary in _world.fences_near(box.grow(1.0)):
		if not Geometry2D.intersect_polyline_with_polygon(fence.points, _strip(line[0], line[1], driveway.half + FENCE_GAP)).is_empty():
			return false
	for chunk in WorldMap.chunks_in(box.grow(5.0)):
		for area: Dictionary in _world.areas_in(chunk):
			if area.kind == "water" and _touch(with_room, area.polygon):
				return false
		for stream: Dictionary in _world.streams_in(chunk):
			if not Geometry2D.intersect_polyline_with_polygon(stream.points, _strip(line[0], line[1], driveway.half + stream.width / 2.0)).is_empty():
				return false
		for tree: Dictionary in _world._chunk_mapped_trees.get(chunk, []):
			if WorldMap._distance_to_line(tree.at, line) < driveway.half + TREE_GAP:
				return false
		for crossing: Dictionary in _world.crossings_in(chunk):
			var over: Vector2 = crossing.along.orthogonal() * (crossing.width / 2.0 + CROSSING_GAP)
			if _touch(shape, _strip(crossing.at - over, crossing.at + over, StreetObjects.CROSSING_DEPTH / 2.0 + CROSSING_GAP)):
				return false
	for object: Dictionary in _world.mapped_objects_near(box.grow(OBJECT_GAP)):
		if WorldMap._distance_to_line(object.at, line) < driveway.half + FLARE + object.reach + OBJECT_GAP:
			return false
	return true


## True when a driveway would run past another house on its way to the street.
func _passes_a_house(driveway: Dictionary, id: int) -> bool:
	var out: Vector2 = driveway.out
	var front := _span(_world.buildings[id], out).x
	var beside := _strip(driveway.kerb, driveway.points[1], driveway.half + PAST_HOUSE)
	for other in SidewalkMaker._near(_house_grid, WorldMap._bounds_of(beside)):
		if other != id and _span(_world.buildings[other], out).y < front + 2.0 and _touch(beside, _world.buildings[other]):
			return true
	return false


## True when no other road runs through a driveway or meets the street close to
## it, and no path runs along it.
func _is_clear_of_corners(driveway: Dictionary) -> bool:
	var line: PackedVector2Array = driveway.points
	var mouth: Dictionary = driveway.road
	var out: Vector2 = driveway.out
	var street: Vector2 = (mouth.b - mouth.a).normalized()
	var lengthwise := _strip(driveway.kerb, line[1], driveway.half + SidewalkMaker.WIDTH / 2.0)
	for n in SidewalkMaker._near(_path_grid, driveway.bounds.grow(SidewalkMaker.WIDTH)):
		if absf((_paths[n][1] - _paths[n][0]).normalized().dot(out)) > 0.75:
			# Its end may touch, as where a crosswalk's way in passes by.
			for part in Geometry2D.intersect_polyline_with_polygon(_paths[n], lengthwise):
				if part[0].distance_to(part[-1]) > 2.0:
					return false
	for road in _roads_near(driveway.bounds.grow(CORNER_GAP + 8.0)):
		if is_same(road, mouth):
			continue
		var way: Vector2 = (road.b - road.a).normalized()
		var ends := Geometry2D.get_closest_points_between_segments(line[0], line[1], road.a, road.b)
		var gap: float = ends[0].distance_to(ends[1]) - road.half - driveway.half
		# The same street goes on in other pieces, which may bend a little.
		if absf(way.dot(street)) > 0.85 and absf((road.a - driveway.kerb).dot(street.orthogonal())) < mouth.half * 2.5:
			# It may not bend back across the driveway.
			if WorldMap._distance_to_line(line[1], PackedVector2Array([road.a, road.b])) < road.half + 1.0:
				return false
			continue
		if gap < CORNER_GAP:
			return false
	return true


# --- Looking things up ---

func _add_house(id: int) -> void:
	_houses.append(id)
	SidewalkMaker._file(_house_grid, id, _world.bounds[id].position, _world.bounds[id].end)


## Sheds count too: from above, a small building beside a house may be either.
func _is_garage_sized(id: int) -> bool:
	var real_area := WorldMap._area(_world.buildings[id]) / (WorldMap.SCALE * WorldMap.SCALE)
	if real_area < GARAGE_AREA.x or real_area > GARAGE_AREA.y or not ["", "outbuilding", "residential"].has(_world.use_of(id)):
		return false
	var size := _span(_world.buildings[id], _way_of_walls(_world.buildings[id], Vector2.RIGHT))
	return size.y - size.x > WIDTH


## Tells garages from small houses: a garage has a bigger house close by, which
## stands closer to a street.
func _sort_small(small: PackedInt32Array) -> void:
	var owners := {}
	for id in small:
		var middle := _world.bounds[id].get_center()
		var area := WorldMap._area(_world.buildings[id])
		var nearest := GARAGE_REACH
		for house in SidewalkMaker._near(_house_grid, Rect2(middle, Vector2.ZERO).grow(GARAGE_REACH)):
			var away := _world.bounds[house].get_center().distance_to(middle)
			if away < nearest and WorldMap._area(_world.buildings[house]) > area * 1.2 and _to_street(house) < _to_street(id):
				nearest = away
				owners[id] = house
		if _budget:
			await _budget.check()
	for id in small:
		if owners.has(id):
			_garages.get_or_add(owners[id], []).append(id)
		elif _world.is_house(id):
			_add_house(id)


func _to_street(id: int) -> float:
	for road in _roads_close(id):
		if road.sort == "street":
			return road.away
	return INF


## True for a garage too close to an alley for a driveway between them.
func _opens_on_alley(garage: int) -> bool:
	var outline := _world.buildings[garage]
	for road in _roads_near(_world.bounds[garage].grow(10.0)):
		if road.sort == "alley":
			for corner in outline:
				if Geometry2D.get_closest_point_to_segment(corner, road.a, road.b).distance_to(corner) < road.half + SHORTEST_TO_GARAGE + 1.0:
					return true
	return false


func _file_outline(outline: PackedVector2Array) -> void:
	var box := WorldMap._bounds_of(outline)
	SidewalkMaker._file(_outline_grid, _outlines.size(), box.position, box.end)
	_outlines.append(outline)
	_boxes.append(box)


func _file_road(points: PackedVector2Array, half: float, sort: String) -> void:
	for i in range(1, points.size()):
		if points[i - 1].distance_to(points[i]) > 0.05:
			SidewalkMaker._file(_road_grid, _roads.size(), points[i - 1], points[i])
			_roads.append({ "a": points[i - 1], "b": points[i], "half": half, "sort": sort })


func _roads_near(rect: Rect2) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var seen := {}
	for n in SidewalkMaker._near(_road_grid, rect):
		if not seen.has(n):
			seen[n] = true
			found.append(_roads[n])
	return found


static func _touch(one: PackedVector2Array, other: PackedVector2Array) -> bool:
	return WorldMap._bounds_of(one).intersects(WorldMap._bounds_of(other)) and not Geometry2D.intersect_polygons(one, other).is_empty()


## How far a shape reaches along a direction: from x to y.
static func _span(outline: PackedVector2Array, way: Vector2) -> Vector2:
	var span := Vector2(INF, -INF)
	for point in outline:
		span = Vector2(minf(span.x, point.dot(way)), maxf(span.y, point.dot(way)))
	return span


static func _strip(a: Vector2, b: Vector2, half: float) -> PackedVector2Array:
	var side := (b - a).normalized().orthogonal() * half
	return PackedVector2Array([a - side, b - side, b + side, a + side])
