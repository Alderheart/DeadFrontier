class_name Town
extends Node3D
## Streams the world around the player. Map tiles are downloaded ahead of the
## player and read a little each frame. The world is built in square chunks:
## the ones around the player are kept built, one new chunk a frame at most,
## and chunks left far behind are freed. Building insides stay dark until the
## player walks in.

const FADE_TIME := 0.25
## Stops flickering when the player stands in a doorway.
const EXIT_MARGIN := 0.5
## Chunks this many steps from the player's chunk are built...
const LOAD_RING := 1
## ...and kept until the player is this many steps away.
const KEEP_RING := 2
## Tiles this close to the player are downloaded ahead of time.
const PREFETCH := 300.0
## Milliseconds a frame spent reading tiles while playing.
const READ_BUDGET_MS := 4.0
## ...and while the loading message is up.
const LOADING_BUDGET_MS := 100.0
const RETRY_TIME := 5.0
const MAX_FAILURES := 3
const WALLS_SHADER := preload("res://shaders/building_walls.gdshader")
const DARKNESS_SHADER := preload("res://shaders/building_darkness.gdshader")
## A chunk was built, or taken down when the player moved away.
signal chunk_built(chunk: Vector2i)
signal chunk_freed(chunk: Vector2i)

const CROWN_SHADER := preload("res://shaders/tree_crown.gdshader")
const GROUND_SHADER := preload("res://shaders/ground.gdshader")
const GRASS := preload("res://textures/grass.png")
const ASPHALT := preload("res://textures/asphalt.png")
const CONCRETE := preload("res://textures/concrete.png")
const SIDEWALK := preload("res://textures/sidewalk.png")
const SIDEWALK_SHADER := preload("res://shaders/sidewalk.gdshader")
const LEAVES := preload("res://textures/leaves.png")
const BARK := preload("res://textures/bark.png")
const STREET_OBJECT_SHADER := preload("res://shaders/street_object.gdshader")
const STREET_OBJECTS := preload("res://models/street_objects.png")
const ROAD_PAINT_SHADER := preload("res://shaders/road_paint.gdshader")

var world: WorldMap
var loader: MapLoader
var player: Node3D
## The building the player is in, or -1.
var active_building := -1
var walls_material := ShaderMaterial.new()
var crown_material := ShaderMaterial.new()
var darkness_material := ShaderMaterial.new()
var street_objects_material := ShaderMaterial.new()
## The zombies' navigation map. Each chunk adds its piece.
var nav_map := RID()
## Built chunks: Vector2i -> MapChunk.
var chunks := {}
## Tiles that downloaded but failed too often, counted as empty.
var skipped_tiles := 0

var _materials := {}
var _to_read: Array = []
var _reading := false
var _read_ms := READ_BUDGET_MS
var _loaded_count := 0
var _reading_tile := Vector2i(1 << 30, 0)
var _failures := {}
var _retry_at := {}
var _wanted: Array[Vector2i] = []
var _plan_timer := 0.0
var _planned_from := Vector2i(1 << 30, 0)
var _ground: MeshInstance3D
var _fade: Tween
var _cut := 0.0
var _reveal := 0.0
var _hide_timer := 0.0


func _ready() -> void:
	nav_map = NavigationServer2D.map_create()
	NavigationServer2D.map_set_cell_size(nav_map, MapChunk.NAV_CELL)
	# Chunks share their edges exactly (see MapChunk), and searching for
	# near-miss edges takes tens of milliseconds on every change.
	NavigationServer2D.map_set_use_edge_connections(nav_map, false)
	NavigationServer2D.map_set_active(nav_map, true)
	walls_material.shader = WALLS_SHADER
	darkness_material.shader = DARKNESS_SHADER
	_set_active(-1)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.4, 0.29, 0.2)
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	var asphalt := _ground_material(ASPHALT)
	asphalt.set_shader_parameter("ragged_edge", true)
	asphalt.set_shader_parameter("edge_width", 0.6)
	# Warmed a little against the cool night light, so it reads as grey.
	asphalt.set_shader_parameter("tint", Color(1.0, 0.95, 0.86))
	var paving := _ground_material(CONCRETE)
	paving.set_shader_parameter("ragged_edge", true)
	paving.set_shader_parameter("edge_width", 0.3)
	var land := _ground_material(GRASS)
	land.set_shader_parameter("vertex_tint", true)
	var water := StandardMaterial3D.new()
	water.albedo_color = WorldMap.AREA_COLORS.water
	water.roughness = 0.15
	water.metallic_specular = 0.8
	water.cull_mode = BaseMaterial3D.CULL_DISABLED
	var trunk := ShaderMaterial.new()
	trunk.shader = CROWN_SHADER
	trunk.set_shader_parameter("albedo_texture", BARK)
	trunk.set_shader_parameter("brightest", _brightest(BARK))
	trunk.set_shader_parameter("tile_size", 1.5)
	trunk.set_shader_parameter("clear_view", false)
	crown_material.shader = CROWN_SHADER
	crown_material.set_shader_parameter("albedo_texture", LEAVES)
	crown_material.set_shader_parameter("brightest", _brightest(LEAVES))
	var sidewalk := ShaderMaterial.new()
	sidewalk.shader = SIDEWALK_SHADER
	sidewalk.set_shader_parameter("slab_texture", SIDEWALK)
	street_objects_material.shader = STREET_OBJECT_SHADER
	street_objects_material.set_shader_parameter("albedo_texture", STREET_OBJECTS)
	var road_paint := ShaderMaterial.new()
	road_paint.shader = ROAD_PAINT_SHADER
	_materials = { "walls": walls_material, "darkness": darkness_material, "wood": wood, "asphalt": asphalt, "paving": paving,
			"land": land, "water": water, "trunk": trunk, "crown": crown_material, "sidewalk": sidewalk,
			"street_objects": street_objects_material, "road_paint": road_paint }

	# The ground goes on forever. It is one big square that follows the player.
	_ground = MeshInstance3D.new()
	_ground.name = "Ground"
	_ground.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2(240, 240)
	plane.material = _ground_material(GRASS)
	_ground.mesh = plane
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground)


## The pixel-art ground material for a texture (see shaders/ground.gdshader).
static func _ground_material(texture: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GROUND_SHADER
	material.set_shader_parameter("albedo_texture", texture)
	material.set_shader_parameter("texture_pixels", float(texture.get_width()))
	material.set_shader_parameter("average", _average_light(texture))
	return material


## A texture's brightest pixel, as stored (not turned into linear colour).
static func _brightest(texture: Texture2D) -> float:
	var image := texture.get_image()
	var most := 0.0
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			most = maxf(most, c.r * 0.3 + c.g * 0.59 + c.b * 0.11)
	return most


## A texture's average brightness, in the linear colour shaders work in.
static func _average_light(texture: Texture2D) -> float:
	var image := texture.get_image()
	var total := 0.0
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y).srgb_to_linear()
			total += c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	return total / (image.get_width() * image.get_height())


func _exit_tree() -> void:
	for chunk: MapChunk in chunks.values():
		chunk.release_navigation()
	if nav_map.is_valid():
		NavigationServer2D.free_rid(nav_map)
		nav_map = RID()


## Starts using a world. Tiles it lacks come from `tiles`, if given.
func open(map: WorldMap, tiles: MapLoader = null) -> void:
	world = map
	loader = tiles
	if loader:
		loader.tile_loaded.connect(_on_tile_loaded)


## Downloads and reads the tiles within `reach` of a point, before play starts.
## False when none of them could be loaded.
func read_around(point: Vector2, reach: float) -> bool:
	var needed := world.tiles_for(Rect2(point, Vector2.ZERO).grow(reach))
	var had := needed.filter(func(at: Vector2i) -> bool: return world.has_tile(at))
	if had.size() == needed.size():
		return true
	if loader == null:
		return false
	_read_ms = LOADING_BUDGET_MS
	var loaded_before := _loaded_count
	for at in needed:
		if not world.has_tile(at):
			_failures[at] = MAX_FAILURES - 1 # no retries while the player waits
			loader.request(at, true)
	while not needed.all(func(at: Vector2i) -> bool: return world.has_tile(at)):
		await get_tree().process_frame
	_read_ms = READ_BUDGET_MS
	return not had.is_empty() or _loaded_count > loaded_before



## Builds every chunk around a point now, and waits until zombies can find paths there.
func build_around(point: Vector2) -> void:
	for chunk in _chunks_wanted(WorldMap.chunk_of(point)):
		if not chunks.has(chunk) and world.chunk_ready(chunk):
			_build(chunk)
	await settle(point)


## Waits for the navigation server to take on new chunks, which it does over a
## few physics steps.
func settle(point: Vector2) -> void:
	var last := -1
	var steady := 0
	for i in 300:
		await get_tree().physics_frame
		var iteration := NavigationServer2D.map_get_iteration_id(nav_map)
		steady = steady + 1 if iteration == last else 0
		last = iteration
		if steady >= 3 and iteration > 0 and NavigationServer2D.map_get_path(nav_map, point, point + Vector2(0.5, 0), true).size() > 0:
			return


func _process(delta: float) -> void:
	if world == null or player == null:
		return
	var here := _player_spot()
	_ground.position = Vector3(snappedf(here.x, 8.0), 0, snappedf(here.y, 8.0))
	var chunk := WorldMap.chunk_of(here)
	_plan_timer -= delta
	if chunk != _planned_from or _plan_timer <= 0.0:
		_plan(chunk)
	# One chunk a frame, nearest first, so building never stalls the game for long.
	var built := false
	for wanted in _wanted:
		if not chunks.has(wanted) and world.chunk_ready(wanted):
			_build(wanted)
			built = true
			break
	# Otherwise get one chunk's trees and fences ready, out to a ring past the
	# chunks built, since building a chunk looks at its neighbours too.
	if not built:
		for x in range(-LOAD_RING - 1, LOAD_RING + 2):
			for y in range(-LOAD_RING - 1, LOAD_RING + 2):
				if world.prepare(chunk + Vector2i(x, y)):
					return


## Works out which chunks to keep, frees the rest and asks for tiles.
func _plan(here: Vector2i) -> void:
	_planned_from = here
	_plan_timer = 0.25
	_wanted = _chunks_wanted(here)
	for chunk: Vector2i in chunks.keys():
		var away: Vector2i = (chunk - here).abs()
		if maxi(away.x, away.y) > KEEP_RING and not _wanted.has(chunk):
			chunks[chunk].queue_free()
			chunks.erase(chunk)
			chunk_freed.emit(chunk)
	if loader == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var urgent := {}
	for chunk in _wanted:
		for at in world.missing_tiles(WorldMap.chunk_rect(chunk).grow(WorldMap.CHUNK_MARGIN)):
			urgent[at] = true
	var tiles: Array = urgent.keys()
	tiles.append_array(world.missing_tiles(Rect2(_player_spot(), Vector2.ZERO).grow(PREFETCH)))
	for at: Vector2i in tiles:
		if not loader.is_waiting_for(at) and not _is_queued(at) and _retry_at.get(at, 0.0) <= now:
			loader.request(at, urgent.has(at))


## The chunks around the player's chunk, nearest first, plus the chunks owning
## buildings that reach into them.
func _chunks_wanted(here: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for x in range(-LOAD_RING, LOAD_RING + 1):
		for y in range(-LOAD_RING, LOAD_RING + 1):
			result.append(here + Vector2i(x, y))
	result.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - here).length_squared() < (b - here).length_squared())
	for chunk in result.duplicate():
		for id in world.buildings_in(chunk):
			if not result.has(world.owners[id]):
				result.append(world.owners[id])
	return result


func _build(chunk: Vector2i) -> void:
	var node := MapChunk.new()
	node.build(world, chunk, _materials, nav_map)
	add_child(node)
	chunks[chunk] = node
	chunk_built.emit(chunk)


func _is_queued(at: Vector2i) -> bool:
	return at == _reading_tile or _to_read.any(func(job: Array) -> bool: return job[0] == at)


func _on_tile_loaded(at: Vector2i, bytes: PackedByteArray, ok: bool, extras: Dictionary = {}) -> void:
	if world.has_tile(at) or _is_queued(at):
		return
	if not ok:
		_failures[at] = _failures.get(at, 0) + 1
		if _failures[at] >= MAX_FAILURES:
			world.skip_tile(at)
			skipped_tiles += 1
		else:
			_retry_at[at] = Time.get_ticks_msec() / 1000.0 + RETRY_TIME
		return
	_to_read.append([at, bytes, extras])
	_read_next()


## Reads downloaded tiles one at a time, a few milliseconds a frame.
func _read_next() -> void:
	if _reading or _to_read.is_empty():
		return
	_reading = true
	var job: Array = _to_read.pop_front()
	_reading_tile = job[0]
	var budget := FrameBudget.new(get_tree(), _read_ms)
	var tile: VectorTile = await VectorTile.decode(job[1], PackedStringArray(WorldMap.LAYERS), budget)
	budget.usec = int(_read_ms * 1000.0)
	await world.add_tile(job[0], tile, budget, job[2].get("entrances", []), job[2].get("overture", {}))
	_loaded_count += 1
	_reading = false
	_reading_tile = Vector2i(1 << 30, 0)
	_plan_timer = 0.0
	_read_next()


func _player_spot() -> Vector2:
	return Vector2(player.global_position.x, player.global_position.z)


func _physics_process(delta: float) -> void:
	if player == null or world == null:
		return
	var inside := active_building
	if inside < 0 or not contains(inside, player.global_position, EXIT_MARGIN):
		inside = building_at(player.global_position)
	if inside != active_building:
		_enter(inside)
	walls_material.set_shader_parameter("player_xz", _player_spot())
	var player_drawn := player.get_global_transform_interpolated().origin
	crown_material.set_shader_parameter("player_pos", player_drawn)
	street_objects_material.set_shader_parameter("player_pos", player_drawn)
	var camera := get_viewport().get_camera_3d()
	if camera:
		walls_material.set_shader_parameter("to_camera", Vector2(camera.global_basis.z.x, camera.global_basis.z.z).normalized())

	_hide_timer -= delta
	if _hide_timer <= 0.0:
		_hide_timer = 0.1
		for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
			# Darkness hides zombies already. This also hides their "!" marks.
			var home := building_at(zombie.global_position)
			zombie.visible = home < 0 or (home == active_building and _reveal > 0.5)
			# Zombies left behind wait where they are until their chunk is back.
			zombie.frozen = not is_built(zombie.global_position)


## True when the chunk under a point is built.
func is_built(point: Vector3) -> bool:
	return chunks.has(WorldMap.chunk_of(Vector2(point.x, point.z)))


## The building at a point on the ground, or -1.
func building_at(point: Vector3, margin := 0.0) -> int:
	return world.building_at(Vector2(point.x, point.z), margin)


func contains(building: int, point: Vector3, margin := 0.0) -> bool:
	return world.contains(building, Vector2(point.x, point.z), margin)


## A path for a zombie, as points on the ground. Empty when there is none yet.
func find_path(from: Vector3, to: Vector3) -> PackedVector2Array:
	return NavigationServer2D.map_get_path(nav_map, Vector2(from.x, from.z), Vector2(to.x, to.z), true)


## A free point outdoors in a chunk, or INF when none turns up.
func open_point_in(rng: RandomNumberGenerator, chunk: Vector2i) -> Vector3:
	var rect := WorldMap.chunk_rect(chunk)
	for attempt in 30:
		var spot := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		if world.is_open(spot, 0.8):
			return Vector3(spot.x, 0, spot.y)
	return Vector3.INF


## A free point inside a building, clear of its walls, or INF when none turns up.
func point_inside(rng: RandomNumberGenerator, building: int) -> Vector3:
	var rect := world.bounds[building]
	for attempt in 30:
		var spot := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		if Geometry2D.is_point_in_polygon(spot, world.buildings[building]) and not near_wall(building, spot, 0.7):
			return Vector3(spot.x, 0, spot.y)
	return Vector3.INF


func near_wall(building: int, spot: Vector2, margin: float) -> bool:
	for wall in world.walls_of(building):
		if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, wall.a, wall.b)) < margin:
			return true
	return false


func _enter(building: int) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	if active_building >= 0:
		# Close up the building being left before opening the next one.
		_fade.tween_method(_set_open, _reveal, 0.0, FADE_TIME * _reveal)
	_fade.tween_callback(_set_active.bind(building))
	if building >= 0:
		_fade.tween_method(_set_open, 0.0, 1.0, FADE_TIME)
	active_building = building


func _set_active(building: int) -> void:
	walls_material.set_shader_parameter("active_building", float(building))
	darkness_material.set_shader_parameter("active_building", float(building))


func _set_open(amount: float) -> void:
	_reveal = amount
	_cut = amount
	walls_material.set_shader_parameter("cut", amount)
	darkness_material.set_shader_parameter("reveal", amount)


## How open the building the player is in is, from 0 to 1.
func reveal_amount() -> float:
	return _reveal
