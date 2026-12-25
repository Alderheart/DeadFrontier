class_name PlantBed
extends RefCounted
## The low plants of one chunk: tufts of grass, flowers and bushes. They are made
## up, not from the map data, and are only for show: people, bullets and sight
## all pass through them, so nothing else has to know where they stand.
##
## They grow in patches a few meters wide, each with its own PlaceSeed, so a place
## has the same plants in every run. A tuft or a flower is one flat picture that
## leans back to face the steep camera. Bushes are angular clumps.
## Call work() until it returns true.

## Ground -> how plants grow on it: the chance that a patch has grass and the most
## tufts in it, how many of them are tall, the chances of flowers and of a bush,
## and the color of the ground, which the grass takes on.
const GROUNDS := {
	"lawn": { "grass": 0.65, "tufts": 5, "tall": 0.25, "flowers": 0.035, "bush": 0.03, "color": GRASS_COLOR },
	"grass": { "grass": 0.85, "tufts": 6, "tall": 0.5, "flowers": 0.09, "bush": 0.04, "color": WorldMap.AREA_COLORS.grass },
	"park": { "grass": 0.7, "tufts": 4, "tall": 0.2, "flowers": 0.08, "bush": 0.05, "color": WorldMap.AREA_COLORS.park },
	"wood": { "grass": 0.7, "tufts": 5, "tall": 0.6, "flowers": 0.03, "bush": 0.16, "color": WorldMap.AREA_COLORS.wood },
}
## Ground that no area on the map covers shows grass.png as it is painted, and so do
## the plants on it. The alpha tells the shader.
const GRASS_COLOR := Color(1, 1, 1, 0)
## Kinds of area that decide the ground, the one drawn on top first.
const AREAS := ["wood", "park", "grass"]
## How wide a patch is, and how far its plants stray outside it. World units.
const PATCH := 4.0
const STRAY := 1.2
## People plant bushes along their houses: how close counts, and how many times likelier.
const BY_HOUSE := 3.5
const BY_HOUSE_MORE := 4.0
const DOOR_GAP := 4.0
## Kinds of bush: radius, height for each unit of radius, clumps, and leaves.
const BUSHES := [
	{ "radius": [0.6, 0.95], "height": 1.3, "clumps": 1, "leaves": Color("376b22") },
	{ "radius": [0.5, 0.75], "height": 1.2, "clumps": 3, "leaves": Color("44802c") },
	{ "radius": [0.45, 0.6], "height": 2.0, "clumps": 1, "leaves": Color("3a6426") },
	{ "radius": [0.5, 0.7], "height": 1.1, "clumps": 2, "leaves": Color("4d7a26") },
]
## Furthest a bush of several clumps reaches from its middle, in radii.
const BUSH_REACH := 1.75
## The pictures in plants.png: columns and rows, and which rows hold what. Each
## column of a flower row holds a kind of flower.
const SHEET := Vector2(8, 4)
const SHORT_ROW := 0
const TALL_ROW := 1
const FLOWER_ROWS := [2, 3]
## Pictures are this wide and high, and lean back this far from upright.
const PICTURE := 1.0
const LEAN := deg_to_rad(48.0)
## Half a picture, so no blade hangs over a road.
const CLEAR := 0.55
## Roads are looked up in squares this wide.
const CELL := 8.0

## Where each plant stands.
var tufts := PackedVector2Array()
var flowers := PackedVector2Array()
var bushes := PackedVector2Array()
## The pictures, for plants.gdshader, and the bushes, for the tree crown shader.
var pictures := MeshBuilder.new()
var leaves := MeshBuilder.new()
## True once all are grown.
var done := false

## Only set during work(), because the world holds beds too.
var _world: WorldMap
var _box: Rect2
var _patches: Array[Dictionary] = []
var _next := -1
## Cell -> parts of roads and streams that reach into it: [from, to, half width].
var _lines := {}
var _wet := false
var _yards := false
## Chunk -> its areas that decide the ground.
var _areas := {}


func _init(chunk: Vector2i) -> void:
	_box = WorldMap.chunk_rect(chunk)


## Grows plants until a time in microseconds. True once all are done.
func work(world: WorldMap, until: int) -> bool:
	if done:
		return true
	_world = world
	if _next < 0:
		_start()
	while _next < _patches.size():
		_grow(_patches[_next])
		_next += 1
		if Time.get_ticks_usec() >= until:
			break
	_world = null
	if _next < _patches.size():
		return false
	_patches.clear()
	_lines.clear()
	done = true
	return true


func _start() -> void:
	_next = 0
	var around := _box.grow(STRAY)
	_patches = PlaceSeed.squares(_world, around, PATCH)
	for chunk in WorldMap.chunks_in(_box.grow(20.0)):
		for road: Dictionary in _world.roads_in(chunk):
			_add_line(road.points, road.width / 2.0)
		for stream: Dictionary in _world.streams_in(chunk):
			_add_line(stream.points, stream.width / 2.0)
	for chunk in WorldMap.chunks_in(around):
		_wet = _wet or not _world.water_in(chunk).is_empty()
		_yards = _yards or not _world.backyards_in(chunk).is_empty() or not _world.lots_in(chunk).is_empty()


func _add_line(points: PackedVector2Array, half: float) -> void:
	for i in range(1, points.size()):
		var reach := Rect2(points[i - 1], Vector2.ZERO).expand(points[i]).grow(half + 2.0).intersection(_box)
		if not reach.has_area():
			continue
		var low := Vector2i((reach.position / CELL).floor())
		var high := Vector2i((reach.end / CELL).floor())
		for x in range(low.x, high.x + 1):
			for y in range(low.y, high.y + 1):
				_lines.get_or_add(Vector2i(x, y), []).append([points[i - 1], points[i], half])


## Draws a patch's luck first and looks for room after, so that what is in the
## way of one plant never changes the others.
func _grow(patch: Dictionary) -> void:
	var rng := PlaceSeed.rng(patch.place, "plants")
	var middle: Vector2 = patch.corner + patch.size / 2.0
	var ground: Dictionary = GROUNDS[_ground_at(middle)]
	if rng.randf() < ground.grass:
		for i in rng.randi_range(1, ground.tufts):
			var spot := _near(middle, rng)
			var row := TALL_ROW if rng.randf() < ground.tall else SHORT_ROW
			var column := rng.randi_range(0, int(SHEET.x) - 1)
			var light := rng.randf_range(0.85, 1.0)
			var size := rng.randf_range(0.8, 1.15)
			if _has_room(spot, CLEAR):
				tufts.append(spot)
				draw_picture(spot, row, column, size, Color(ground.color * light, ground.color.a), i % 2 == 1)
	if rng.randf() < ground.flowers:
		var kind := rng.randi_range(0, int(SHEET.x) - 1)
		var heart := _near(middle, rng)
		for i in rng.randi_range(2, 5):
			var spot := heart + Vector2(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.9, 0.9))
			var row: int = FLOWER_ROWS[rng.randi() % FLOWER_ROWS.size()]
			var size := rng.randf_range(0.8, 1.05)
			if _has_room(spot, CLEAR):
				flowers.append(spot)
				draw_picture(spot, row, kind, size, ground.color, i % 2 == 1)
	var luck := rng.randf()
	if luck < ground.bush * BY_HOUSE_MORE:
		var spot := _near(middle, rng)
		if luck < ground.bush or _world.building_at(spot, BY_HOUSE) >= 0:
			_add_bush(spot, rng)


func _near(middle: Vector2, rng: RandomNumberGenerator) -> Vector2:
	var most := PATCH / 2.0 + STRAY
	return middle + Vector2(rng.randf_range(-most, most), rng.randf_range(-most, most))


func _ground_at(spot: Vector2) -> String:
	var chunk := WorldMap.chunk_of(spot)
	if not _areas.has(chunk):
		var found := _world.areas_in(chunk).filter(func(area: Dictionary) -> bool: return AREAS.has(area.kind))
		found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return AREAS.find(a.kind) < AREAS.find(b.kind))
		_areas[chunk] = found
	for area: Dictionary in _areas[chunk]:
		if Geometry2D.is_point_in_polygon(spot, area.polygon):
			return area.kind
	return "lawn"


## True when a plant of this chunk can stand here, off roads, sidewalks, water
## and buildings.
func _has_room(spot: Vector2, margin: float) -> bool:
	if not _box.has_point(spot) or not _world.limits.has_point(spot):
		return false
	for line: Array in _lines.get(Vector2i((spot / CELL).floor()), []):
		if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, line[0], line[1])) < line[2] + margin:
			return false
	var around := Rect2(spot, Vector2.ZERO).grow(margin)
	for id in _world.buildings_near(around):
		if _world.contains(id, spot, margin):
			return false
	if _yards and _world._near_yard_floor(spot, margin):
		return false
	return _world.crates_near(around).is_empty() and not (_wet and _world.in_water(spot, margin))


func draw_picture(spot: Vector2, row: int, column: int, size: float, color: Color, flipped: bool) -> void:
	var half := PICTURE * size / 2.0
	var foot := Vector3(spot.x, 0.02 + _ground_under(spot), spot.y)
	var top := foot + Vector3(0, cos(LEAN), -sin(LEAN)) * PICTURE * size
	var side := Vector3(half, 0, 0)
	var left := column / SHEET.x
	var right := (column + 1) / SHEET.x
	if flipped:
		var swap := left
		left = right
		right = swap
	var high := row / SHEET.y
	var low := (row + 1) / SHEET.y
	pictures.color = color
	# Lit like the ground it grows from.
	pictures.add_triangle_uvs(foot - side, top - side, top + side, Vector3.UP, Vector2(left, low), Vector2(left, high), Vector2(right, high))
	pictures.add_triangle_uvs(foot - side, top + side, foot + side, Vector3.UP, Vector2(left, low), Vector2(right, high), Vector2(right, low))


func _add_bush(spot: Vector2, rng: RandomNumberGenerator) -> void:
	var recipe: Dictionary = BUSHES[rng.randi() % BUSHES.size()]
	var radius := rng.randf_range(recipe.radius[0], recipe.radius[1])
	var reach := radius * (BUSH_REACH if recipe.clumps > 1 else 1.15)
	if not _has_room(spot, reach) or _world._near_fence(spot, reach) or _world._near_object(spot, reach) or _world.near_door(spot, DOOR_GAP):
		return
	for tree: Dictionary in _world.trees_near(Rect2(spot, Vector2.ZERO).grow(reach + WorldMap.TRUNK_RADIUS)):
		if tree.at.distance_to(spot) < reach + WorldMap.TRUNK_RADIUS:
			return
	bushes.append(spot)
	draw_bush(spot, recipe, radius, rng)


func draw_bush(spot: Vector2, recipe: Dictionary, radius: float, rng: RandomNumberGenerator) -> void:
	var color: Color = recipe.leaves.lightened(rng.randf_range(-0.06, 0.08))
	var turn := rng.randf() * TAU
	for i: int in recipe.clumps:
		var out := Vector2.ZERO
		if recipe.clumps > 1:
			out = Vector2.from_angle(turn + TAU * i / recipe.clumps) * radius * 0.6
		var size := radius * (rng.randf_range(0.8, 1.0) if i > 0 else 1.0)
		_add_clump(spot + out, size, size * recipe.height, turn + i, color, rng)


## One clump of leaves: flat faces between a narrow foot, a wide waist and a
## smaller top, each corner nudged so no two look alike.
func _add_clump(middle: Vector2, radius: float, height: float, turn: float, color: Color, rng: RandomNumberGenerator) -> void:
	const SIDES := 7
	var from := leaves.vertices.size()
	var rings: Array[PackedVector3Array] = []
	for ring: Vector2 in [Vector2(0.75, 0.0), Vector2(1.0, 0.45), Vector2(0.6, 0.88)]:
		var points := PackedVector3Array()
		for i in SIDES:
			# Each ring is turned a bit against the last, for faces at many angles.
			var out := Vector2.from_angle(turn + TAU * (i + rings.size() * 0.5) / SIDES) * radius * ring.x * rng.randf_range(0.85, 1.12)
			var up := height * (ring.y + (rng.randf_range(-0.08, 0.08) if ring.y > 0.0 else 0.0))
			points.append(Vector3(middle.x + out.x, up, middle.y + out.y))
		rings.append(points)
	var centre := Vector3(middle.x, height * 0.4, middle.y)
	var peak := Vector3(middle.x, height, middle.y)
	for i in SIDES:
		var j := (i + 1) % SIDES
		for level in 2:
			leaves.color = color.lightened(rng.randf_range(-0.05, 0.05)) if level else color.darkened(0.12)
			TreeKit._face(leaves, rings[level][i], rings[level][j], rings[level + 1][i], centre)
			TreeKit._face(leaves, rings[level][j], rings[level + 1][j], rings[level + 1][i], centre)
		leaves.color = color.lightened(rng.randf_range(0.0, 0.08))
		TreeKit._face(leaves, rings[2][i], rings[2][j], peak, centre)
	Terrain.lift(leaves, from, _ground_under(middle))


## How high the ground is where a plant grows. 0 for one drawn without a world, as for
## the model library.
func _ground_under(spot: Vector2) -> float:
	return _world.ground.at(spot) if _world else 0.0
