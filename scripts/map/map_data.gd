class_name MapData
extends RefCounted
## Everything a map is made of, in meters. X runs east and Z runs south, with the
## map's middle at the origin. Built from real map tiles, or offline from a plan.

const ZOOM := 14
const DOOR_WIDTH := 1.6
## Shorter walls cannot hold a doorway.
const MIN_DOOR_WALL := 2.6
## Bigger buildings get a second door.
const SECOND_DOOR_AREA := 250.0
## The map grows by up to this much to fit buildings near its edge whole.
const MAX_GROWTH := 25.0
## Sheds and kiosks smaller than this are left out.
const MIN_BUILDING_AREA := 15.0
## Building outlines come rounded to about half a meter. This straightens them.
const SIMPLIFY := 0.35
const ROAD_WIDTHS := {
	"motorway": 14.0, "trunk": 12.0, "primary": 10.0, "secondary": 9.0, "tertiary": 8.0,
	"minor": 7.0, "service": 4.5, "track": 3.0, "path": 2.0, "raceway": 8.0, "busway": 7.0,
}
const FOOTPATHS := ["path", "track"]
const CREDIT := "© OpenStreetMap contributors, OpenFreeMap"

var half_size := 30.0
## One outline per building, as points on the ground.
var buildings: Array[PackedVector2Array] = []
## { "a": Vector2, "b": Vector2, "door": bool, "building": int }
var walls: Array[Dictionary] = []
## { "points": PackedVector2Array, "width": float, "footpath": bool }
var roads: Array[Dictionary] = []
## { "rect": Rect2, "height": float }
var crates: Array[Dictionary] = []
var start := Vector2.ZERO
var credit := ""


## Builds a square map, `half_size` meters each way from a point on Earth.
## `tiles` holds { "x": int, "y": int, "tile": VectorTile } at ZOOM.
static func from_tiles(tiles: Array[Dictionary], lat: float, lon: float, half: float) -> MapData:
	var data := MapData.new()
	data.half_size = half
	data.credit = CREDIT
	var wanted := Rect2(-half, -half, half * 2.0, half * 2.0)
	var largest := wanted.grow(MAX_GROWTH - 3.0)
	var roads := []
	for entry in tiles:
		var tile: VectorTile = entry.tile
		var to_meters := func(point: Vector2, extent: int) -> Vector2:
			return _to_meters(Vector2(entry.x, entry.y) + point / extent, lat, lon)
		var own_area := Rect2(0, 0, 1, 1)
		if tile.layers.has("building"):
			var layer: Dictionary = tile.layers.building
			for feature: Dictionary in layer.features:
				for ring: PackedVector2Array in feature.parts:
					if not VectorTile.is_outer_ring(ring):
						continue # courtyards are left open
					# Tiles overlap at the edges. Keep each building in one tile only.
					if not own_area.has_point(_middle(ring) / layer.extent):
						continue
					var outline := PackedVector2Array()
					for point in ring:
						outline.append(to_meters.call(point, layer.extent))
					outline = _tidy(outline)
					if outline.size() >= 3 and _area(outline) >= MIN_BUILDING_AREA \
							and wanted.has_point(_middle(outline)) and largest.encloses(_bounds_of(outline)):
						data.buildings.append(outline)
						# Grow the map to fit the building whole, with room to walk around it.
						var reach := _bounds_of(outline).grow(3.0)
						data.half_size = maxf(data.half_size, maxf(maxf(-reach.position.x, reach.end.x), maxf(-reach.position.y, reach.end.y)))
		if tile.layers.has("transportation"):
			var layer: Dictionary = tile.layers.transportation
			for feature: Dictionary in layer.features:
				var kind: String = str(feature.props.get("class", ""))
				if feature.shape != VectorTile.Shape.LINE or not ROAD_WIDTHS.has(kind):
					continue
				for line: PackedVector2Array in feature.parts:
					var points := PackedVector2Array()
					for point in line:
						points.append(to_meters.call(point, layer.extent))
					roads.append({ "points": points, "width": ROAD_WIDTHS[kind], "footpath": FOOTPATHS.has(kind) })
	# Now that the map's size is known, keep the parts of roads on it.
	var edge := _rect_polygon(Rect2(-data.half_size, -data.half_size, data.half_size * 2.0, data.half_size * 2.0))
	for road: Dictionary in roads:
		for piece in Geometry2D.intersect_polyline_with_polygon(road.points, edge):
			if piece.size() >= 2:
				data.roads.append({ "points": piece, "width": road.width, "footpath": road.footpath })
	data._add_building_walls()
	data._choose_start()
	return data


## The tiles that cover a square around a point, as Vector2i(x, y) at ZOOM.
static func tiles_around(lat: float, lon: float, half: float) -> Array[Vector2i]:
	var meters_per_tile := 40075016.7 * cos(deg_to_rad(lat)) / (1 << ZOOM)
	var middle := _tile_position(lat, lon)
	var reach := Vector2.ONE * half / meters_per_tile
	var low := Vector2i((middle - reach).floor())
	var high := Vector2i((middle + reach).floor())
	var result: Array[Vector2i] = []
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			result.append(Vector2i(x, y))
	return result


## A small walled yard with one house and crates, for when no map can load.
static func offline(rng: RandomNumberGenerator) -> MapData:
	var data := MapData.new()
	data.half_size = 30.0
	var plan := FileAccess.get_file_as_string("res://scripts/map/offline_house.txt")
	data._add_plan(plan, Vector2(-4, -13))
	var taken: Array[Rect2] = [_bounds_of(data.buildings[0])]
	for i in 55:
		var size := Vector2(rng.randf_range(1.0, 3.0), rng.randf_range(1.0, 3.0))
		var height := rng.randf_range(1.0, 1.8)
		for attempt in 30:
			var middle := Vector2(rng.randf_range(-26, 26), rng.randf_range(-26, 26))
			var rect := Rect2(middle - size / 2.0, size)
			# Crates stay apart, so they never close off a pocket of the map.
			if middle.length() >= 4.0 and not taken.any(func(other: Rect2) -> bool: return other.grow(1.6).intersects(rect, true)):
				taken.append(rect)
				data.crates.append({ "rect": rect, "height": height })
				break
	return data


## Adds a building from a text floor plan. "+" marks grid corners 2 m apart.
## Between them, "-" and "|" are walls, "D" is a doorway and a space is open.
## North is the top line.
func _add_plan(plan: String, middle: Vector2) -> void:
	const CELL := 2.0
	var lines := plan.strip_edges().split("\n")
	var size := Vector2(lines[0].length() - 1, lines.size() - 1) / 2.0 * CELL
	var corner := middle - size / 2.0
	var index := buildings.size()
	buildings.append(_rect_polygon(Rect2(corner, size)))
	for row in lines.size():
		for column in lines[row].length():
			var symbol := lines[row][column]
			if symbol == "+" or symbol == " ":
				continue
			var at := corner + Vector2(column, row) * CELL / 2.0
			var half_step := Vector2(0, CELL / 2.0) if column % 2 == 0 else Vector2(CELL / 2.0, 0)
			walls.append({ "a": at - half_step, "b": at + half_step, "door": symbol == "D", "building": index })


## Doors go on long outside walls, facing the nearest road where possible.
func _add_building_walls() -> void:
	for index in buildings.size():
		var outline := buildings[index]
		var choices: Array[Dictionary] = []
		for i in outline.size():
			var a := outline[i - 1]
			var b := outline[i]
			var length := a.distance_to(b)
			if length < MIN_DOOR_WALL:
				continue
			var outside: Variant = _outside_point(index, (a + b) / 2.0, (b - a).orthogonal().normalized())
			if outside != null:
				choices.append({ "edge": i, "score": length * 0.3 - _distance_to_road(outside) })
		choices.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.score > q.score)
		var doors: Array = choices.slice(0, 2 if _area(outline) >= SECOND_DOOR_AREA else 1).map(func(c: Dictionary) -> int: return c.edge)
		for i in outline.size():
			walls.append({ "a": outline[i - 1], "b": outline[i], "door": doors.has(i), "building": index })


## A point just outside the building beside a wall, or null if that spot is in
## another building or off the map.
func _outside_point(index: int, middle: Vector2, normal: Vector2) -> Variant:
	for side: float in [1.0, -1.0]:
		var point := middle + normal * side * 1.2
		if Geometry2D.is_point_in_polygon(point, buildings[index]):
			continue
		if absf(point.x) > half_size - 1.0 or absf(point.y) > half_size - 1.0:
			return null
		for other in buildings.size():
			if other != index and Geometry2D.is_point_in_polygon(point, buildings[other]):
				return null
		return point
	return null


func _distance_to_road(point: Vector2) -> float:
	var best := 1.0e9
	for road in roads:
		if road.footpath:
			continue
		var points: PackedVector2Array = road.points
		for i in range(1, points.size()):
			best = minf(best, point.distance_to(Geometry2D.get_closest_point_to_segment(point, points[i - 1], points[i])))
	return best


## Starts the player on the road nearest the middle, clear of buildings.
func _choose_start() -> void:
	var best := INF
	for road in roads:
		var points: PackedVector2Array = road.points
		for i in range(1, points.size()):
			var steps := ceili(points[i - 1].distance_to(points[i]) / 2.0)
			for s in steps + 1:
				var spot := points[i - 1].lerp(points[i], float(s) / steps)
				var cost := spot.length() + (20.0 if road.footpath else 0.0)
				if cost < best and is_open(spot, 1.5):
					best = cost
					start = spot


## True when a spot on the map is outdoors, with `margin` meters to spare.
func is_open(spot: Vector2, margin: float) -> bool:
	if absf(spot.x) > half_size - margin or absf(spot.y) > half_size - margin:
		return false
	for outline in buildings:
		if Geometry2D.is_point_in_polygon(spot, outline) or _distance_to_outline(spot, outline) < margin:
			return false
	for crate in crates:
		if crate.rect.grow(margin).has_point(spot):
			return false
	return true


static func _distance_to_outline(spot: Vector2, outline: PackedVector2Array) -> float:
	var best := INF
	for i in outline.size():
		best = minf(best, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, outline[i - 1], outline[i])))
	return best


static func _tile_position(lat: float, lon: float) -> Vector2:
	var n := float(1 << ZOOM)
	var lat_rad := deg_to_rad(lat)
	return Vector2((lon + 180.0) / 360.0 * n, (1.0 - asinh(tan(lat_rad)) / PI) / 2.0 * n)


static func _to_meters(tile_position: Vector2, lat: float, lon: float) -> Vector2:
	var n := float(1 << ZOOM)
	var point_lon := tile_position.x / n * 360.0 - 180.0
	var point_lat := rad_to_deg(atan(sinh(PI * (1.0 - 2.0 * tile_position.y / n))))
	return Vector2((point_lon - lon) * 111320.0 * cos(deg_to_rad(lat)), (lat - point_lat) * 110574.0)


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
			if here.distance_to(before) < 0.4 or off_line < SIMPLIFY:
				outline.remove_at(i)
				changed = true
				break
	return outline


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
