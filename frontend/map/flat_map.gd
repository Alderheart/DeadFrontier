class_name FlatMap
extends RefCounted
## Draws parts of the world flat, as colored triangles in world meters, for the minimap
## and the full map. A color's alpha says what a thing is: see MapChunk's MINIMAP_ constants.

const CIRCLE_POINTS := 10

static var _circle := _make_circle()

var points := PackedVector2Array()
var colors := PackedColorArray()


static func _make_circle() -> PackedVector2Array:
	var made := PackedVector2Array()
	for i in CIRCLE_POINTS:
		made.append(Vector2.from_angle(TAU * i / CIRCLE_POINTS))
	return made


func add(outline: PackedVector2Array, color: Color) -> void:
	for index in Geometry2D.triangulate_polygon(outline):
		points.append(outline[index])
		colors.append(color)


func add_circle(middle: Vector2, radius: float, color: Color) -> void:
	for i in range(2, CIRCLE_POINTS):
		for corner: Vector2 in [_circle[0], _circle[i - 1], _circle[i]]:
			points.append(middle + corner * radius)
			colors.append(color)


func add_line(line: PackedVector2Array, width: float, color: Color) -> void:
	for i in range(1, line.size()):
		var side := (line[i] - line[i - 1]).orthogonal().normalized() * width / 2.0
		for corner: Vector2 in [line[i - 1] - side, line[i] - side, line[i] + side, line[i - 1] - side, line[i] + side, line[i - 1] + side]:
			points.append(corner)
			colors.append(color)


## Lawns, woods and water.
func add_ground(world: WorldMap, chunk: Vector2i) -> void:
	var water := Color(WorldMap.AREA_COLORS.water.lightened(0.08), MapChunk.MINIMAP_WATER)
	for area: Dictionary in world.areas_in(chunk):
		if not WorldMap.HIDDEN_AREAS.has(area.kind):
			add(area.polygon, water if area.kind == "water" else Color(WorldMap.AREA_COLORS[area.kind].lightened(0.08), MapChunk.MINIMAP_AREA))
	for stream: Dictionary in world.streams_in(chunk):
		add_line(stream.points, stream.width, water)


func add_roads(world: WorldMap, chunk: Vector2i) -> void:
	for road: Dictionary in world.roads_in(chunk):
		var color := MapChunk.MINIMAP_PATH if road.footpath else MapChunk.MINIMAP_ROAD
		add_line(road.points, road.width, color)
		# A round joint at each point, so bends and junctions leave no notch.
		for point: Vector2 in road.points:
			add_circle(point, road.width / 2.0, color)


## The buildings whose middle is in the chunk.
func add_buildings(world: WorldMap, chunk: Vector2i) -> void:
	for id in world.buildings_in(chunk):
		if world.owners[id] == chunk:
			add(world.buildings[id], Color(MapChunk.MINIMAP_USES.get(world.use_of(id), MapChunk.MINIMAP_BUILDING), MapChunk.MINIMAP_ROOF))


## What was added, or null when that is nothing.
func mesh() -> ArrayMesh:
	if points.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made
