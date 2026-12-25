class_name DrivewayMaker
extends RefCounted
## Makes up the driveways the map lacks, and gives them and the mapped ones their
## garages, a tile at a time. Which houses get what comes from PlaceSeed. The rules,
## and what holds each one up:
##
## 1. Only houses get one, and not all of them (CHANCE). A house that the map gives
##    a driveway or a car park keeps that one alone (_is_served). Flats get one only
##    to a garage that the map shows. One can be told to have none (BuildingDetails).
## 2. It always ends at the door of a garage, and that is never a building the map
##    lacks. It is a small building near the home if a driveway can reach it
##    (_sort_small, _to_garage), and otherwise a room of the house (GarageMaker.fit).
##    A house with neither gets no driveway.
## 3. A garage right at an alley needs no driveway, and neither does its house.
##    A mapped driveway that ends at its house gets a garage there if one fits
##    (_at_mapped_driveway).
## 4. It always reaches a street, or an alley where that is nearer, and meets it
##    close to square (_reach_road). Never a highway or a path.
## 5. It is straight, runs the way the house's walls do and is long enough for a
##    car (SHORTEST).
## 6. It keeps clear of buildings, fences, water, street objects, mapped trees,
##    crosswalks and other driveways (_is_clear). It may cross a sidewalk, but not lie along one, nor run past a
##    house that stands closer to the street (_passes_a_house).
## 7. It does not come out at a corner (_is_clear_of_corners).
##
## Where nothing fits, as between houses wall to wall, there is none. Made-up
## trees and plants come later and keep off it, as off any road.

## Streets that driveways come out on.
const STREETS := ["minor", "tertiary", "secondary", "primary"]
const CHANCE := 0.88
## Sizes that go with the map grow with it. The others are world units.
const WIDTH := 3.0 * WorldMap.SCALE
## Between two houses to a garage behind them, where there is no room for more. A car
## is 2.7 wide.
const NARROW := 3.3
const NARROW_GAP := 0.3
## A car is about 7 long. Counted from the kerb.
const SHORTEST := 8.0
const LONGEST := 45.0 * WorldMap.SCALE
## A garage may stand closer to its alley than a car is long. Closer than this,
## it opens right onto it.
const SHORTEST_TO_GARAGE := 3.0
## This close to an alley a garage needs no driveway, and this close it can do without.
const AT_ALLEY := 4.0
const BACK_FROM_ALLEY := 9.0
const WALL_GAP := 0.5
const FENCE_GAP := 0.3
const OBJECT_GAP := 0.4
const DRIVEWAY_GAP := 1.0
const TREE_GAP := 1.2
const CROSSING_GAP := 1.3
## Between the side of a driveway and the kerb of a side street.
const CORNER_GAP := 4.5
## A garage this close to a house is that house's. City lots are long and narrow, with
## the garage at the far end by the alley.
const GARAGE_REACH := 32.0 * WorldMap.SCALE
const ALLEY_GARAGE_REACH := 45.0 * WorldMap.SCALE
const ALLEY_NEAR := 8.0 * WorldMap.SCALE
## Real square meters. Anything smaller is a shed, unless the map calls it a garage, and
## one that it does may be a shared one, and bigger.
const GARAGE_AREA := Vector2(18.0, 110.0)
const SMALL_GARAGE_AREA := 12.0
const SHARED_GARAGE_AREA := 250.0
const GARAGE_CLASSES := ["garage", "garages", "carport"]
## A home is this much bigger than its garage, and than one so big that it may well be
## a small house.
const HOME_TO_GARAGE := 1.2
const HOME_TO_BIG_GARAGE := 1.6
const BIG_GARAGE := 60.0
## And this much closer to the street, or the two stand side by side.
const BEHIND_HOME := 5.0 * WorldMap.SCALE
## This close to the edge of the tile, a building traced from imagery may give way to one
## of the next tile, which may be read before or after.
const TILE_GAP := WorldMap.TRACED_REACH
## A mapped driveway that ends this close to a house ends at it.
const MAPPED_END_REACH := 4.0 * WorldMap.SCALE
## Another house this close to a driveway's side is one it would run past.
const PAST_HOUSE := 6.0 * WorldMap.SCALE
## A mapped driveway or car park lane this close to a house serves it.
const SERVED_REACH := 7.0 * WorldMap.SCALE
## How far a street may turn from the way the house faces, as the sine of the angle.
const MOST_SKEW := 0.4
## A door set back further than this from the front of a garage is out of its reach.
const MOST_SLOPE := 0.9
## How far a driveway runs on under the edge of the street, which is ragged.
const UNDER_ROAD := 1.0
## How much wider it is at the kerb on each side, and over what length.
const FLARE := 0.9
const FLARE_LENGTH := 2.0
## Where to look for a street first.
const NEAR := 25.0 * WorldMap.SCALE

## Results: { "points": the line down the middle from the street to the house,
## "width", "outline", "bounds", "paved": "concrete" or "asphalt", "tag": a number for
## its slabs, "house": id, and what _reach_road() adds }.
var driveways: Array[Dictionary] = []
## Garages as GarageMaker makes them, and "house": the house each is for, "building":
## the id of the building it is or is part of, and "name": what PlaceSeed calls that.
var garages: Array[Dictionary] = []
## Small buildings that belong to a home nearby. They are never homes themselves,
## whether or not they became garages.
var outbuildings := PackedInt32Array()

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
## Houses, and flats too.
var _homes := PackedInt32Array()
var _home_grid := {}
## The same, by the middle of each alone.
var _middle_grid := {}
## Home -> the small buildings that are its garages, or its sheds if no car gets there.
var _garages := {}
var _made_grid := {}
## Building -> what _roads_close() found.
var _close := {}
var _budget: FrameBudget
var _names := {}
## The alleys among the roads, in a grid of their own: there are few, and houses look
## far for one.
var _alley_grid := {}
## Ends of mapped driveways: { "at", "way": from the road to there }.
var _ends: Array[Dictionary] = []


## `names` holds the tile's own buildings: id -> its name for PlaceSeed. `streets`
## and `lanes` are as WorldMap.add_tile() reads them, and `paths` the lines of
## footpaths and sidewalks, made up or not.
func make(world: WorldMap, tile_rect: Rect2, names: Dictionary, edge_buildings: Array[PackedVector2Array], streets: Array[Dictionary],
		lanes: Array[Dictionary], paths: Array[PackedVector2Array], budget: FrameBudget = null) -> void:
	_world = world
	_inside = tile_rect
	_budget = budget
	_names = names
	for street in streets:
		if _budget:
			await _budget.check()
		if street.level != "tunnel":
			_file_road(street.points, street.half, "street" if STREETS.has(street.kind) and street.level != "bridge" else "main")
	for lane in lanes:
		if _budget:
			await _budget.check()
		if lane.level != "tunnel":
			_file_road(lane.points, lane.half, "alley" if lane.service == "alley" else "lane")
			if lane.service == "driveway" and lane.points.size() > 1:
				_ends.append({ "at": lane.points[-1], "way": (lane.points[-1] - lane.points[-2]).normalized() })
				_ends.append({ "at": lane.points[0], "way": (lane.points[0] - lane.points[1]).normalized() })
	for path in paths:
		for i in range(1, path.size()):
			SidewalkMaker._file(_path_grid, _paths.size(), path[i - 1], path[i])
			_paths.append(PackedVector2Array([path[i - 1], path[i]]))
		if _budget:
			await _budget.check()
	for outline in edge_buildings:
		_file_outline(outline)
		if _budget:
			await _budget.check()
	var small := PackedInt32Array()
	for id: int in names:
		_file_outline(world.buildings[id])
		if world._traced.has(id) and not tile_rect.grow(-TILE_GAP).encloses(world.bounds[id]):
			continue # it is gone again if the next tile has one in its place
		if _is_garage_sized(id):
			small.append(id)
		elif world.is_house(id) or world.kind_of(id) == "flats":
			_add_home(id)
		if _budget:
			await _budget.check()
	await _sort_small(small)
	for id in _homes:
		if _budget:
			await _budget.check()
		var rng := PlaceSeed.rng(names[id], "driveway")
		# Always drawn, so that what one house gets never changes its other luck.
		var luck := { "has": rng.randf() < CHANCE, "right": rng.randf() < 0.5,
				"paved": "concrete" if rng.randf() < 0.6 else "asphalt", "tag": rng.randf_range(0.0, 97.0) }
		if world.shape_of(id).get("garage", "") == "none":
			continue
		if _is_served(id):
			_at_mapped_driveway(id, luck)
		elif not _at_mapped_alley_garage(id, luck) and luck.has:
			_serve(id, luck)


# --- Choosing ---

## Gives a house the first garage and driveway that fit.
func _serve(id: int, luck: Dictionary) -> void:
	var outline := _world.buildings[id]
	var middle := _world.bounds[id].get_center()
	var roads := _roads_close(id)
	for building: int in _garages.get(id, []):
		if _serve_garage(building, id, luck):
			return
	if not _world.is_house(id):
		return # flats have no garage among their rooms
	for road in roads:
		if GarageMaker.fit(outline, _way_of_walls(outline, (middle - road.on).normalized()), luck.right, _lay_to_room.bind(id, luck)):
			return


## Lays a driveway to a small building that stands apart, and makes it a garage. `sort`
## is the only kind of road it may come from, if given.
func _serve_garage(building: int, id: int, luck: Dictionary, sort := "") -> bool:
	var outline := _world.buildings[building]
	var ways: Array[Vector2] = []
	for road in _roads_close(building) + _roads_close(id):
		var out := _way_of_walls(outline, (_world.bounds[building].get_center() - road.on).normalized())
		if (sort.is_empty() or road.sort == sort) and not ways.any(func(other: Vector2) -> bool: return other.dot(out) > 0.99):
			ways.append(out)
	for out in ways:
		var garage := GarageMaker.apart(outline, out)
		if garage.is_empty() or _slope(garage) > MOST_SLOPE:
			continue
		garage.building = building
		for found in _to_garage(garage, _world.buildings[id]):
			if _lay(found, garage, id, luck):
				return true
	return false


## Adds a driveway and the garage it leads to if there is room for them.
func _lay(found: Dictionary, garage: Dictionary, id: int, luck: Dictionary) -> bool:
	var driveway := _reach_road(found.end, garage.out, found.half, SHORTEST if garage.attached else SHORTEST_TO_GARAGE)
	if driveway.is_empty() or not _is_clear(driveway, found.get("gap", WALL_GAP)) or _passes_a_house(driveway, id):
		return false
	driveway.paved = luck.paved
	driveway.tag = luck.tag
	driveway.house = id
	SidewalkMaker._file(_made_grid, driveways.size(), driveway.bounds.position, driveway.bounds.end)
	driveways.append(driveway)
	_add_garage(garage, id)
	return true


func _add_garage(garage: Dictionary, id: int) -> void:
	garage.house = id
	garage.name = _names[garage.building]
	GarageMaker.fill(garage, garage.name)
	garages.append(garage)


## Up to a garage in the house, as wide as its door or else for one car.
func _lay_to_room(garage: Dictionary, id: int, luck: Dictionary) -> bool:
	garage.building = id
	var end: Vector2 = garage.door_at - garage.out * _slope(garage)
	for half: float in [garage.door_width / 2.0, WIDTH / 2.0]:
		# The house may stand further forward right beside the garage.
		if half <= garage.door_width / 2.0 and _lay({ "end": end, "half": half, "gap": GarageMaker.DOOR_SIDE - 0.1 }, garage, id, luck):
			return true
	return false


## How far in front of the middle of its door a driveway stops, to stay clear of the
## wall, which may run at a slant.
static func _slope(garage: Dictionary) -> float:
	return absf(DrivewayMaker._span(garage.shape, garage.out).x - garage.door_at.dot(garage.out)) + 0.05


## Gives a mapped garage its door towards the closest road of a sort, with no driveway.
func _open_garage(building: int, id: int, sort: String) -> bool:
	var middle := _world.bounds[building].get_center()
	var nearest := INF
	var on := Vector2.ZERO
	for road in _roads_near(_world.bounds[building].grow(SERVED_REACH)):
		if road.sort == sort:
			var spot := Geometry2D.get_closest_point_to_segment(middle, road.a, road.b)
			if spot.distance_to(middle) < nearest:
				nearest = spot.distance_to(middle)
				on = spot
	if nearest == INF:
		return false
	var garage := GarageMaker.apart(_world.buildings[building], _way_of_walls(_world.buildings[building], (middle - on).normalized()))
	if garage.is_empty():
		return false
	garage.building = building
	_add_garage(garage, id)
	return true


## Opens a home's garages that stand at the alley: a building of flats may have
## several. One a little way back gets a short driveway, if its neighbours leave room
## for that. True if it has any.
func _at_mapped_alley_garage(id: int, luck: Dictionary) -> bool:
	var opened := false
	for building: int in _garages.get(id, []):
		if _opens_on_alley(building, AT_ALLEY) and _open_garage(building, id, "alley"):
			opened = true
		elif _opens_on_alley(building, BACK_FROM_ALLEY) and (_serve_garage(building, id, luck, "alley") or _open_garage(building, id, "alley")):
			opened = true
	return opened


## A garage for a house with a mapped driveway: one that stands apart beside it, or
## a room in the house where the driveway ends.
func _at_mapped_driveway(id: int, luck: Dictionary) -> void:
	if _at_mapped_alley_garage(id, luck) or _garages.get(id, []).any(func(building: int) -> bool: return _open_garage(building, id, "lane")) or not _world.is_house(id):
		return
	var outline := _world.buildings[id]
	for end in _ends:
		if not _world.bounds[id].grow(MAPPED_END_REACH).has_point(end.at) or WorldMap._distance_to_outline(end.at, outline) > MAPPED_END_REACH:
			continue
		var out := _way_of_walls(outline, end.way)
		if out.dot(end.way) < 0.8:
			continue
		var at_end := func(garage: Dictionary) -> bool:
			var off: Vector2 = garage.door_at - end.at
			if absf(off.cross(out)) > garage.door_width / 2.0 or absf(off.dot(out)) > MAPPED_END_REACH:
				return false
			garage.building = id
			_add_garage(garage, id)
			return true
		if GarageMaker.fit(outline, out, luck.right, at_end):
			return


## The nearest place on a street and on an alley, nearest first, seen from the
## middle of a building.
func _roads_close(id: int) -> Array[Dictionary]:
	if _close.has(id):
		return _close[id]
	var middle := _world.bounds[id].get_center()
	var best := {}
	# Most stand near a street, and looking far takes long.
	for look: Array in [[NEAR, _road_grid, false], [LONGEST + 20.0, _road_grid, false], [LONGEST + 20.0, _alley_grid, true]]:
		var reach: float = look[0]
		if best.has("street") and (best.has("alley") or not look[2]):
			continue
		for n in SidewalkMaker._near(look[1], Rect2(middle, Vector2.ZERO).grow(reach)):
			var road := _roads[n]
			if road.sort != "street" and road.sort != "alley":
				continue
			var on := Geometry2D.get_closest_point_to_segment(middle, road.a, road.b)
			var away := on.distance_to(middle)
			if away > 0.1 and away < reach and (not best.has(road.sort) or away < best[road.sort].away):
				best[road.sort] = { "on": on, "away": away, "sort": road.sort }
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


## Up to a garage that stands apart, at the middle of its door, or else as far to
## one side as it takes to get past the house.
func _to_garage(garage: Dictionary, house: PackedVector2Array) -> Array[Dictionary]:
	var across: Vector2 = garage.out.orthogonal()
	var sides := _span(house, across)
	var end: Vector2 = garage.door_at - garage.out * _slope(garage)
	var middle := end.dot(across)
	var found: Array[Dictionary] = [{ "end": end, "half": maxf(garage.door_width / 2.0 + 0.3, WIDTH / 2.0) }]
	for half: float in [WIDTH / 2.0, NARROW / 2.0]:
		var gap := WALL_GAP if half > NARROW / 2.0 else NARROW_GAP
		var past := half + gap + 0.05
		for at: float in [middle, sides.y + past, sides.x - past]:
			if absf(at - middle) < garage.door_width / 2.0:
				found.append({ "end": end + across * (at - middle), "half": half, "gap": gap })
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


func _is_clear(driveway: Dictionary, gap := WALL_GAP) -> bool:
	var line: PackedVector2Array = driveway.points
	var shape: PackedVector2Array = driveway.outline
	var box: Rect2 = driveway.bounds
	var with_room := _strip(line[0], line[1], driveway.half + gap)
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
	for chunk in WorldMap.chunks_in(box):
		if _world.walkways_in(chunk).any(func(walkway: Dictionary) -> bool: return _touch(shape, walkway.outline)):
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
		if object.has("made"):
			continue # a power pole of a neighbouring tile, which may be read later just as well
		if WorldMap._distance_to_line(object.at, line) < driveway.half + FLARE + object.reach + OBJECT_GAP:
			return false
	return true


## True when a driveway would run past another house on its way to the street.
func _passes_a_house(driveway: Dictionary, id: int) -> bool:
	var out: Vector2 = driveway.out
	var front := _span(_world.buildings[id], out).x
	var beside := _strip(driveway.kerb, driveway.points[1], driveway.half + PAST_HOUSE)
	for other in SidewalkMaker._near(_home_grid, WorldMap._bounds_of(beside)):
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

func _add_home(id: int) -> void:
	_homes.append(id)
	SidewalkMaker._file(_home_grid, id, _world.bounds[id].position, _world.bounds[id].end)
	var middle := _world.bounds[id].get_center()
	SidewalkMaker._file(_middle_grid, id, middle, middle)


## True for a building that may be a garage. Sheds count too: from above, a small
## building beside a house may be either.
func _is_garage_sized(id: int) -> bool:
	var real_area := WorldMap._area(_world.buildings[id]) / (WorldMap.SCALE * WorldMap.SCALE)
	var kind: String = _world.facts_of(id).class
	var sure := GARAGE_CLASSES.has(kind)
	if real_area < (SMALL_GARAGE_AREA if sure else GARAGE_AREA.x) or real_area > (SHARED_GARAGE_AREA if sure else GARAGE_AREA.y):
		return false
	if not sure and (not ["", "outbuilding", "residential"].has(_world.use_of(id)) or not ["", "residential"].has(kind)):
		return false
	var size := _span(_world.buildings[id], _way_of_walls(_world.buildings[id], Vector2.RIGHT))
	return size.y - size.x > WIDTH


## Tells garages from small houses, and finds whose they are. A garage has a bigger
## home close by. Unless the map calls it a garage, or it stands with its back to a
## street and at an alley, that home is also closer to a street than it is, as a small
## house among bigger ones stands in their row.
func _sort_small(small: PackedInt32Array) -> void:
	var areas := {}
	# The biggest first, as a small house may have a garage too, and those that the map
	# calls garages last.
	var sure := {}
	# Lists sort by what they start with, many times faster than with a function.
	var order: Array[Array] = []
	for id in small:
		if _budget:
			await _budget.check()
		areas[id] = WorldMap._area(_world.buildings[id])
		if GARAGE_CLASSES.has(_world.facts_of(id).class):
			sure[id] = true
		order.append([int(sure.has(id)), -areas[id], id])
	order.sort()
	var bigger := func(home: int, area: float) -> bool:
		if not areas.has(home):
			areas[home] = WorldMap._area(_world.buildings[home])
		return areas[home] > area
	for entry in order:
		if _budget:
			await _budget.check()
		var id: int = entry[2]
		var middle := _world.bounds[id].get_center()
		var area: float = areas[id]
		var by_alley := false
		for n in SidewalkMaker._near(_alley_grid, _world.bounds[id].grow(ALLEY_NEAR)):
			by_alley = by_alley or Geometry2D.get_closest_point_to_segment(middle, _roads[n].a, _roads[n].b).distance_to(middle) < ALLEY_NEAR + _roads[n].half
		var behind: bool = sure.has(id) or by_alley and _roads_close(id)[0].sort == "alley"
		area *= 0.8 if sure.has(id) else HOME_TO_GARAGE if area < BIG_GARAGE * WorldMap.SCALE * WorldMap.SCALE else HOME_TO_BIG_GARAGE
		var owner := -1
		# Most are close to their home, and looking far takes long.
		for reach: float in [GARAGE_REACH / 2.0, GARAGE_REACH, ALLEY_GARAGE_REACH] if by_alley else [GARAGE_REACH / 2.0, GARAGE_REACH]:
			var nearest := reach
			for home in SidewalkMaker._near(_middle_grid, Rect2(middle, Vector2.ZERO).grow(reach)):
				var away := _world.bounds[home].get_center().distance_to(middle)
				if away < nearest and bigger.call(home, area) and (behind or _to_street(home) < _to_street(id) - BEHIND_HOME) \
						and not _is_road_between(middle, _world.bounds[home].get_center()):
					nearest = away
					owner = home
			if owner >= 0:
				break
		if owner >= 0:
			_garages.get_or_add(owner, []).append(id)
			outbuildings.append(id)
		elif _world.is_house(id) or _world.kind_of(id) == "flats":
			_add_home(id)
	# In the order of the map, as two of one size can swap places above.
	for home: int in _garages:
		_garages[home].sort()


func _is_road_between(a: Vector2, b: Vector2) -> bool:
	for n in SidewalkMaker._near(_road_grid, Rect2(a, Vector2.ZERO).expand(b)):
		if _roads[n].sort != "lane" and Geometry2D.segment_intersects_segment(a, b, _roads[n].a, _roads[n].b) != null:
			return true
	return false


func _to_street(id: int) -> float:
	for road in _roads_close(id):
		if road.sort == "street":
			return road.away
	return INF


## True for a garage that stands within reach of the edge of an alley.
func _opens_on_alley(garage: int, reach: float) -> bool:
	var outline := _world.buildings[garage]
	for road in _roads_near(_world.bounds[garage].grow(reach + 6.0)):
		if road.sort == "alley":
			for corner in outline:
				if Geometry2D.get_closest_point_to_segment(corner, road.a, road.b).distance_to(corner) < road.half + reach:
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
			if sort == "alley":
				SidewalkMaker._file(_alley_grid, _roads.size(), points[i - 1], points[i])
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
