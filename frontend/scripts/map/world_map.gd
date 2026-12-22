class_name WorldMap
extends RefCounted
## The whole world, in meters, as far as it has been read. X runs east and Z runs
## south, with the chosen place at the origin. Map tiles are read in as the
## player travels, and the world is cut into square chunks for building.
##
## Buildings and roads come from OpenStreetMap vector tiles. An offline world is
## a small walled yard with one house instead.

const ZOOM := 14
## Real places are drawn this many times bigger than life, so buildings and
## streets look roomy next to the player. Sizes below are real meters unless
## they say otherwise.
const SCALE := 2.0
const CHUNK_SIZE := 64.0
## Tiles this far around a chunk must be read before it is built, so buildings
## crossing into it and the roads their doors face are known.
const CHUNK_MARGIN := 40.0
const DOOR_WIDTH := 2.1
## Shorter walls cannot hold a doorway.
const MIN_DOOR_WALL := 3.0
## Bigger buildings get a second door.
const SECOND_DOOR_AREA := 250.0
## Sheds and kiosks smaller than this are left out.
const MIN_BUILDING_AREA := 15.0
## Building outlines come rounded to about half a meter. This straightens them.
const SIMPLIFY := 0.35
## How far from a building a door looks for a road to face.
const ROAD_SEARCH := 30.0
const ROAD_WIDTHS := {
	"motorway": 14.0, "trunk": 12.0, "primary": 10.0, "secondary": 9.0, "tertiary": 8.0,
	"minor": 7.0, "service": 4.5, "track": 3.0, "path": 2.0, "raceway": 8.0, "busway": 7.0,
}
const FOOTPATHS := ["path", "track"]
## Where these end at a building, there is likely a door: driveways, and paths
## that people walk ("path" class subclasses).
const DOOR_PATHS := ["footway", "path", "steps", "pedestrian"]
## A marked entrance this close to a wall puts the door there. Real meters.
const ENTRANCE_REACH := 1.5
## A driveway or path ending this close to a wall puts a door there. Real meters.
const PATH_END_REACH := 6.0
## Houses this big get a back door. Real square meters.
const BACK_DOOR_AREA := 40.0
## Buildings this big get a wide front entrance. Real square meters.
const BIG_ENTRANCE_AREA := 600.0
const WIDE_DOOR := 3.4
const CREDIT := "© OpenStreetMap contributors, OpenFreeMap"
const LAYERS := ["building", "transportation"]

## Latitude and longitude of the origin.
var lat := 0.0
var lon := 0.0
var credit := CREDIT
## True when no more tiles will come, so missing ones count as empty.
var fixed := false
## Nobody leaves this area. Unlimited on a real map.
var limits := Rect2(-1.0e7, -1.0e7, 2.0e7, 2.0e7)

## One outline per building, as points on the ground. A building's index is its id.
var buildings: Array[PackedVector2Array] = []
var bounds: Array[Rect2] = []
## The chunk that builds each building: the one holding its middle.
var owners: Array[Vector2i] = []
## { "rect": Rect2, "height": float, "color": Color }
var crates: Array[Dictionary] = []

## Each building's walls, as { "a", "b", "door": bool, "building": int }, worked
## out when first needed. Null until then.
var _walls: Array = []
## Chunk -> ids of buildings that reach into it.
var _chunk_buildings := {}
## Chunk -> road pieces cut to fit it: { "points", "width", "footpath" }.
var _chunk_roads := {}
## Chunk -> ids of crates that reach into it.
var _chunk_crates := {}
## Chunk -> door clues: { "point": Vector2, "entrance": bool }.
var _chunk_clues := {}
## Tiles read so far.
var _tiles := {}


func _init(at_lat := 0.0, at_lon := 0.0) -> void:
	lat = at_lat
	lon = at_lon


## A small walled yard with one house and crates, for when no map can load.
static func offline_yard(rng: RandomNumberGenerator) -> WorldMap:
	var world := WorldMap.new()
	world.fixed = true
	world.credit = ""
	world.limits = Rect2(-30, -30, 60, 60)
	var plan := FileAccess.get_file_as_string("res://scripts/map/offline_house.txt")
	world._add_plan(plan, Vector2(-5.2, -14.5)) # front wall at z -8, front door at x 0
	var taken: Array[Rect2] = [world.bounds[0]]
	for i in 55:
		var size := Vector2(rng.randf_range(1.0, 3.0), rng.randf_range(1.0, 3.0))
		var height := rng.randf_range(1.0, 1.8)
		for attempt in 30:
			var middle := Vector2(rng.randf_range(-26, 26), rng.randf_range(-26, 26))
			var rect := Rect2(middle - size / 2.0, size)
			# Crates stay apart, so they never close off a pocket of the map.
			if middle.length() >= 4.0 and not taken.any(func(other: Rect2) -> bool: return other.grow(1.6).intersects(rect, true)):
				taken.append(rect)
				world._add_crate(rect, height, Color("7a5c3a").darkened(fmod(absf(middle.x * 7.3 + middle.y * 3.1), 0.35)))
				break
	# Low walls around the yard, so the ones nearest the camera do not hide the action.
	for side: float in [-1.0, 1.0]:
		world._add_crate(Rect2(side * 30.5 - 0.5, -31, 1, 62), 1.0, Color("5c5a55"))
		world._add_crate(Rect2(-30, side * 30.5 - 0.5, 60, 1), 1.0, Color("5c5a55"))
	return world


# --- Chunks and tiles ---

static func chunk_of(point: Vector2) -> Vector2i:
	return Vector2i((point / CHUNK_SIZE).floor())


static func chunk_rect(chunk: Vector2i) -> Rect2:
	return Rect2(Vector2(chunk) * CHUNK_SIZE, Vector2.ONE * CHUNK_SIZE)


## Every chunk that overlaps a rectangle.
static func chunks_in(rect: Rect2) -> Array[Vector2i]:
	var low := chunk_of(rect.position)
	var high := chunk_of(rect.end)
	var result: Array[Vector2i] = []
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			result.append(Vector2i(x, y))
	return result


## The tiles covering a rectangle, as Vector2i(x, y) at ZOOM.
func tiles_for(rect: Rect2) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if fixed:
		return result
	var low := Vector2i(_tile_position_of(rect.position).floor())
	var high := Vector2i(_tile_position_of(rect.end).floor())
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			result.append(Vector2i(x, y))
	return result


## Tiles a rectangle needs that have not been read yet.
func missing_tiles(rect: Rect2) -> Array[Vector2i]:
	return tiles_for(rect).filter(func(at: Vector2i) -> bool: return not _tiles.has(at))


func has_tile(at: Vector2i) -> bool:
	return fixed or _tiles.has(at)


## True once a chunk can be built.
func chunk_ready(chunk: Vector2i) -> bool:
	return missing_tiles(chunk_rect(chunk).grow(CHUNK_MARGIN)).is_empty()


## Counts a tile that could not be loaded as empty land.
func skip_tile(at: Vector2i) -> void:
	_tiles[at] = true


## Reads the buildings and roads of one tile into the world.
## `entrances` holds doors marked in OpenStreetMap as [lat, lon, kind], if known.
func add_tile(at: Vector2i, tile: VectorTile, budget: FrameBudget = null, entrances: Array = []) -> void:
	if _tiles.has(at):
		return
	var tile_rect := tile_rect_of(at)
	var tile_polygon := _rect_polygon(tile_rect)
	if tile.layers.has("building"):
		var layer: Dictionary = tile.layers.building
		var extent := float(layer.extent)
		for feature: Dictionary in layer.features:
			for ring: PackedVector2Array in feature.parts:
				if not VectorTile.is_outer_ring(ring):
					continue # courtyards are left open
				# Tiles overlap at the edges. Keep each building in one tile only.
				var middle := _middle(ring) / extent
				if middle.x < 0.0 or middle.y < 0.0 or middle.x >= 1.0 or middle.y >= 1.0:
					continue
				var outline := PackedVector2Array()
				for point in ring:
					outline.append(_to_meters(Vector2(at) + point / extent))
				outline = _tidy(outline)
				if outline.size() >= 3 and _area(outline) >= MIN_BUILDING_AREA * SCALE * SCALE:
					_add_building(outline)
			if budget:
				await budget.check()
	if tile.layers.has("transportation"):
		var layer: Dictionary = tile.layers.transportation
		var extent := float(layer.extent)
		for feature: Dictionary in layer.features:
			var kind: String = str(feature.props.get("class", ""))
			if feature.shape != VectorTile.Shape.LINE or not ROAD_WIDTHS.has(kind):
				continue
			var leads_to_door: bool = (kind == "service" and str(feature.props.get("service", "")) == "driveway") \
					or (kind == "path" and DOOR_PATHS.has(str(feature.props.get("subclass", ""))))
			for line: PackedVector2Array in feature.parts:
				var points := PackedVector2Array()
				for point in line:
					points.append(_to_meters(Vector2(at) + point / extent))
				if leads_to_door:
					for end in [points[0], points[-1]]:
						if tile_rect.has_point(end):
							_add_clue(end, false)
				# Each tile keeps only its own part of a road, then each chunk its own.
				for piece in Geometry2D.intersect_polyline_with_polygon(points, tile_polygon):
					if piece.size() >= 2:
						_add_road(piece, ROAD_WIDTHS[kind] * SCALE, FOOTPATHS.has(kind))
			if budget:
				await budget.check()
	for entrance: Array in entrances:
		var spot := _to_meters(tile_position(float(entrance[0]), float(entrance[1])))
		if tile_rect.has_point(spot):
			_add_clue(spot, true)
	# Only now, so nothing builds on a half-read tile.
	_tiles[at] = true


func _add_building(outline: PackedVector2Array) -> int:
	var id := buildings.size()
	var rect := _bounds_of(outline)
	buildings.append(outline)
	bounds.append(rect)
	owners.append(chunk_of(_middle(outline)))
	_walls.append(null)
	for chunk in chunks_in(rect):
		if not _chunk_buildings.has(chunk):
			_chunk_buildings[chunk] = PackedInt32Array()
		_chunk_buildings[chunk].append(id)
	return id


func _add_road(points: PackedVector2Array, width: float, footpath: bool) -> void:
	for chunk in chunks_in(_bounds_of(points)):
		for piece in Geometry2D.intersect_polyline_with_polygon(points, _rect_polygon(chunk_rect(chunk))):
			if piece.size() >= 2:
				if not _chunk_roads.has(chunk):
					_chunk_roads[chunk] = []
				_chunk_roads[chunk].append({ "points": piece, "width": width, "footpath": footpath })


func _add_clue(point: Vector2, entrance: bool) -> void:
	var chunk := chunk_of(point)
	if not _chunk_clues.has(chunk):
		_chunk_clues[chunk] = []
	_chunk_clues[chunk].append({ "point": point, "entrance": entrance })


func _clues_near(rect: Rect2) -> Array:
	var found := []
	for chunk in chunks_in(rect):
		for clue: Dictionary in _chunk_clues.get(chunk, []):
			if rect.has_point(clue.point):
				found.append(clue)
	return found


func _add_crate(rect: Rect2, height: float, color: Color) -> void:
	crates.append({ "rect": rect, "height": height, "color": color })
	for chunk in chunks_in(rect):
		if not _chunk_crates.has(chunk):
			_chunk_crates[chunk] = PackedInt32Array()
		_chunk_crates[chunk].append(crates.size() - 1)


## Adds a building from a text floor plan. "+" marks grid corners 2 m apart.
## Between them, "-" and "|" are walls, "D" is a doorway and a space is open.
## North is the top line.
func _add_plan(plan: String, middle: Vector2) -> void:
	const CELL := 2.6 # roomy enough for a doorway
	var lines := plan.strip_edges().split("\n")
	var size := Vector2(lines[0].length() - 1, lines.size() - 1) / 2.0 * CELL
	var corner := middle - size / 2.0
	var id := _add_building(_rect_polygon(Rect2(corner, size)))
	var walls: Array[Dictionary] = []
	for row in lines.size():
		for column in lines[row].length():
			var symbol := lines[row][column]
			if symbol == "+" or symbol == " ":
				continue
			var at := corner + Vector2(column, row) * CELL / 2.0
			var half_step := Vector2(0, CELL / 2.0) if column % 2 == 0 else Vector2(CELL / 2.0, 0)
			walls.append({ "a": at - half_step, "b": at + half_step, "door": symbol == "D", "building": id })
	_walls[id] = walls


# --- Looking things up ---

## Ids of buildings whose bounds overlap a rectangle.
func buildings_near(rect: Rect2) -> PackedInt32Array:
	var found := PackedInt32Array()
	for chunk in chunks_in(rect):
		for id in _chunk_buildings.get(chunk, PackedInt32Array()):
			if bounds[id].intersects(rect, true) and not found.has(id):
				found.append(id)
	return found


## Ids of buildings that reach into a chunk.
func buildings_in(chunk: Vector2i) -> PackedInt32Array:
	return _chunk_buildings.get(chunk, PackedInt32Array())


func roads_in(chunk: Vector2i) -> Array:
	return _chunk_roads.get(chunk, [])


func crates_near(rect: Rect2) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var seen := {}
	for chunk in chunks_in(rect):
		for id in _chunk_crates.get(chunk, PackedInt32Array()):
			if not seen.has(id) and crates[id].rect.intersects(rect, true):
				seen[id] = true
				found.append(crates[id])
	return found


## The building at a point on the ground, or -1.
func building_at(point: Vector2, margin := 0.0) -> int:
	for id in buildings_in(chunk_of(point)):
		if contains(id, point, margin):
			return id
	return -1


func contains(id: int, point: Vector2, margin := 0.0) -> bool:
	if not bounds[id].grow(margin).has_point(point):
		return false
	var outline := buildings[id]
	return Geometry2D.is_point_in_polygon(point, outline) or (margin > 0.0 and _distance_to_outline(point, outline) < margin)


## True when a spot is outdoors, with `margin` meters to spare.
func is_open(spot: Vector2, margin: float) -> bool:
	if not limits.grow(-margin).has_point(spot):
		return false
	var around := Rect2(spot, Vector2.ZERO).grow(margin)
	for id in buildings_near(around):
		if contains(id, spot, margin):
			return false
	return crates_near(around).is_empty()


## A building's walls, as { "a", "b", "door", "building" }, plus "door_at" and
## "door_width" on walls with a door. Doors go, best first:
## 1. where OpenStreetMap marks an entrance,
## 2. where a driveway or footpath ends at the building,
## 3. on a long wall facing the nearest road.
## Houses also get a back door, and big buildings a wide front entrance and a
## second door.
func walls_of(id: int) -> Array[Dictionary]:
	if _walls[id] != null:
		return _walls[id]
	var outline := buildings[id]
	var real_area := _area(outline) / (SCALE * SCALE)
	# Each clue speaks for the one wall it is nearest.
	var clues := _clues_near(bounds[id].grow(PATH_END_REACH * SCALE))
	for found: Dictionary in clues:
		var nearest := INF
		for i in outline.size():
			var away := Geometry2D.get_closest_point_to_segment(found.point, outline[i - 1], outline[i]).distance_to(found.point)
			if away < nearest:
				nearest = away
				found.edge = i
	var choices: Array[Dictionary] = []
	for i in outline.size():
		var a := outline[i - 1]
		var b := outline[i]
		var length := a.distance_to(b)
		if length < MIN_DOOR_WALL:
			continue
		var normal := (b - a).orthogonal().normalized()
		var outside: Variant = _outside_point(id, (a + b) / 2.0, normal)
		if outside == null:
			continue
		var door_at := (a + b) / 2.0
		var clue := 0.0
		for found: Dictionary in clues:
			if found.edge != i:
				continue
			var on_wall := Geometry2D.get_closest_point_to_segment(found.point, a, b)
			var away: float = on_wall.distance_to(found.point) / SCALE
			var strength: float = (1000.0 - away) if found.entrance and away < ENTRANCE_REACH else \
					(100.0 - away) if not found.entrance and away < PATH_END_REACH else 0.0
			if strength > clue:
				clue = strength
				door_at = on_wall
		choices.append({ "edge": i, "score": length * 0.3 - _distance_to_road(outside) + clue,
				"clue": clue, "at": door_at, "normal": normal })
	choices.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.score > q.score)
	var picked: Array[Dictionary] = []
	var free_wall := func(choice: Dictionary) -> bool:
		return picked.all(func(other: Dictionary) -> bool: return other.edge != choice.edge)
	if not choices.is_empty():
		picked.append(choices[0])
	# Every other wall with its own clue gets a door too.
	for choice in choices.slice(1):
		if choice.clue > 0.0 and picked.size() < 4:
			picked.append(choice)
	# A back door, facing away from the front.
	if picked.size() == 1 and real_area >= BACK_DOOR_AREA:
		for choice in choices.slice(1):
			if choice.normal.dot(picked[0].normal) < -0.5:
				picked.append(choice)
				break
	# Big buildings get a second way in wherever is next best.
	if picked.size() < 2 and real_area >= SECOND_DOOR_AREA:
		for choice in choices.slice(1):
			if free_wall.call(choice):
				picked.append(choice)
				break
	var walls: Array[Dictionary] = []
	for i in outline.size():
		var wall := { "a": outline[i - 1], "b": outline[i], "door": false, "building": id }
		for n in picked.size():
			if picked[n].edge == i:
				var a: Vector2 = wall.a
				var b: Vector2 = wall.b
				var length := a.distance_to(b)
				var width := WIDE_DOOR if n == 0 and real_area >= BIG_ENTRANCE_AREA and length >= WIDE_DOOR + 1.0 else DOOR_WIDTH
				# Kept whole on the wall, clear of the corners.
				var along := clampf((picked[n].at - a).dot((b - a) / length), width / 2.0 + 0.3, length - width / 2.0 - 0.3)
				wall.door = true
				wall.door_at = a + (b - a) / length * along
				wall.door_width = width
		walls.append(wall)
	_walls[id] = walls
	return walls


func has_door(id: int) -> bool:
	return walls_of(id).any(func(wall: Dictionary) -> bool: return wall.door)


## A point just outside the building beside a wall, or null if that spot is in
## another building or out of bounds.
func _outside_point(id: int, middle: Vector2, normal: Vector2) -> Variant:
	for side: float in [1.0, -1.0]:
		var point := middle + normal * side * 1.2
		if Geometry2D.is_point_in_polygon(point, buildings[id]):
			continue
		if not limits.grow(-1.0).has_point(point):
			return null
		for other in buildings_near(Rect2(point, Vector2.ZERO)):
			if other != id and Geometry2D.is_point_in_polygon(point, buildings[other]):
				return null
		return point
	return null


func _distance_to_road(point: Vector2) -> float:
	var best := 1.0e6
	for chunk in chunks_in(Rect2(point, Vector2.ZERO).grow(ROAD_SEARCH)):
		for road: Dictionary in roads_in(chunk):
			if road.footpath:
				continue
			var points: PackedVector2Array = road.points
			for i in range(1, points.size()):
				best = minf(best, point.distance_to(Geometry2D.get_closest_point_to_segment(point, points[i - 1], points[i])))
	return best


## Where to put the player near a point: on the nearest road, clear of buildings,
## or else the nearest open ground.
func start_near(near: Vector2) -> Vector2:
	var best := INF
	var start := near
	for chunk in chunks_in(Rect2(near, Vector2.ZERO).grow(CHUNK_SIZE)):
		for road: Dictionary in roads_in(chunk):
			var points: PackedVector2Array = road.points
			for i in range(1, points.size()):
				var steps := ceili(points[i - 1].distance_to(points[i]) / 2.0)
				for s in steps + 1:
					var spot := points[i - 1].lerp(points[i], float(s) / steps)
					var cost := spot.distance_to(near) + (20.0 if road.footpath else 0.0)
					if cost < best and is_open(spot, 1.5):
						best = cost
						start = spot
	if best < CHUNK_SIZE:
		return start
	# No road close by, so look outwards in rings for open ground.
	for ring in range(0, 40):
		var steps := maxi(1, ring * 6)
		for s in steps:
			var spot := near + Vector2.from_angle(TAU * s / steps) * ring * 1.5
			if is_open(spot, 1.5):
				return spot
	return near


# --- Places and shapes ---

## Where a point in meters is, in tile units at ZOOM.
func _tile_position_of(point: Vector2) -> Vector2:
	var point_lon := lon + point.x / SCALE / (111320.0 * cos(deg_to_rad(lat)))
	var point_lat := lat - point.y / SCALE / 110574.0
	return tile_position(point_lat, point_lon)


## A tile's area in meters. Tile edges run north-south and east-west, so it is a rectangle.
func tile_rect_of(at: Vector2i) -> Rect2:
	var north_west := _to_meters(Vector2(at))
	var south_east := _to_meters(Vector2(at + Vector2i.ONE))
	return Rect2(north_west, south_east - north_west)


static func tile_position(point_lat: float, point_lon: float) -> Vector2:
	var n := float(1 << ZOOM)
	var lat_rad := deg_to_rad(point_lat)
	return Vector2((point_lon + 180.0) / 360.0 * n, (1.0 - asinh(tan(lat_rad)) / PI) / 2.0 * n)


func _to_meters(at_tile: Vector2) -> Vector2:
	var n := float(1 << ZOOM)
	var point_lon := at_tile.x / n * 360.0 - 180.0
	var point_lat := rad_to_deg(atan(sinh(PI * (1.0 - 2.0 * at_tile.y / n))))
	return Vector2((point_lon - lon) * 111320.0 * cos(deg_to_rad(lat)), (lat - point_lat) * 110574.0) * SCALE


## Latitude and longitude of a point in meters.
func to_lat_lon(point: Vector2) -> Vector2:
	return Vector2(lat - point.y / SCALE / 110574.0, lon + point.x / SCALE / (111320.0 * cos(deg_to_rad(lat))))


## Drops the repeated last point, near-duplicate points and wobbles.
static func _tidy(outline: PackedVector2Array) -> PackedVector2Array:
	if outline.size() > 1 and outline[0].distance_to(outline[-1]) < 0.01:
		outline.remove_at(outline.size() - 1)
	var changed := true
	while changed and outline.size() > 3:
		changed = false
		for i in outline.size():
			var before := outline[i - 1]
			var here := outline[i]
			var after := outline[(i + 1) % outline.size()]
			var off_line := here.distance_to(Geometry2D.get_closest_point_to_segment(here, before, after))
			if here.distance_to(before) < 0.4 * SCALE or off_line < SIMPLIFY * SCALE:
				outline.remove_at(i)
				changed = true
				break
	return outline


static func _distance_to_outline(spot: Vector2, outline: PackedVector2Array) -> float:
	var best := INF
	for i in outline.size():
		best = minf(best, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, outline[i - 1], outline[i])))
	return best


static func _area(outline: PackedVector2Array) -> float:
	var twice := 0.0
	for i in outline.size():
		twice += outline[i - 1].cross(outline[i])
	return absf(twice) / 2.0


static func _middle(points: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for point in points:
		sum += point
	return sum / points.size()


static func _bounds_of(points: PackedVector2Array) -> Rect2:
	var rect := Rect2(points[0], Vector2.ZERO)
	for point in points:
		rect = rect.expand(point)
	return rect


static func _rect_polygon(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
