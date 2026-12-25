class_name Town
extends Node3D
## Streams the world around the player, or on the game server around all of them. Map tiles are downloaded ahead of the
## player and read a little each frame. The world is built in square chunks:
## the ones around the player are kept built, a few milliseconds a frame,
## and chunks left far behind are freed. Seen from above,
## zombies in a building stay hidden until the player walks in.

const FADE_TIME := 0.25
## How far around the line of sight to the player things thin out, in meters.
const CLEAR_RADIUS := 1.7
## Stops flickering when the player stands in a doorway.
const EXIT_MARGIN := 0.5
## How much ground in front of the player's middle sight_angle() keeps in view.
const SIGHT_ROOM := 0.4
## Half the width of the player that it keeps in view. Less than the gap between
## the player's middle and a wall beside them, which hides nothing.
const SIGHT_WIDTH := 0.39
## Seeing the player from this height up will do beside a tall wall that runs up
## and down the screen.
const SHOULDERS := 1.6
## How far around the player the walls are kept, and how far the player may walk
## before they are looked up again.
const CLOSE_WALLS := 9.0
const CLOSE_WALLS_STEP := 3.0
## Chunks this many steps from the player's chunk are built. Whoever wants to see farther
## sees the far view past them (see FarView)...
const LOAD_RING := 1
## ...and kept until the player is this many steps farther away than that.
const KEEP_MORE := 1
## Tiles this close to the player are downloaded ahead of time.
const PREFETCH := 300.0
## Milliseconds a frame spent reading tiles while playing.
const READ_BUDGET_MS := 4.0
## ...and while the loading message is up.
const LOADING_BUDGET_MS := 100.0
## Microseconds a frame spent building chunks.
const BUILD_BUDGET_USEC := 3000
## Floors high up are built this many above and below somebody, and kept until they are one
## further away than that.
const FLOORS_AROUND := 1
const RETRY_TIME := 5.0
const MAX_FAILURES := 3
const WALLS_SHADER := preload("res://map/houses/building_walls.gdshader")
const FLOOR_SHADER := preload("res://map/houses/building_floor.gdshader")
const FLOORS := preload("res://map/houses/floors.png")
const WALLS := preload("res://map/houses/walls.png")
const ROOF_SHADER := preload("res://map/houses/roof.gdshader")
const ROOF_TILES := preload("res://map/houses/roof_tiles.png")
## A chunk was built, or taken down when the player moved away.
signal chunk_built(chunk: Vector2i)
signal chunk_freed(chunk: Vector2i)
## The same for a floor high up in a building (see UpperFloor).
signal floor_built(building: int, level: int)
signal floor_freed(building: int, level: int)

const CROWN_SHADER := preload("res://map/trees/tree_crown.gdshader")
const GROUND_SHADER := preload("res://map/ground/ground.gdshader")
## Grass tiles across and down in grass.png.
const GRASS_TILES := Vector2i(4, 2)
## About how wide a ground tile is. It is fitted to the map tile (see _anchor_ground).
const GROUND_TILE := 160.0 / PixelSize.PER_UNIT
const GRASS := preload("res://map/ground/grass.png")
const ASPHALT := preload("res://map/ground/asphalt.png")
const CONCRETE := preload("res://map/ground/concrete.png")
const SIDEWALK := preload("res://map/ground/sidewalk.png")
const SIDEWALK_SHADER := preload("res://map/ground/sidewalk.gdshader")
const FOLIAGE_SHADER := preload("res://map/trees/foliage.gdshader")
const LEAVES := preload("res://map/trees/leaves.png")
const BARK := preload("res://map/trees/bark.png")
const PLANT_SHADER := preload("res://map/plants/plants.gdshader")
const PLANTS := preload("res://map/plants/plants.png")
const STREET_OBJECT_SHADER := preload("res://map/street/street_object.gdshader")
const CABLE_SHADER := preload("res://map/street/cables.gdshader")
const WATER_SHADER := preload("res://map/water/water.gdshader")
const BRIDGE_SHADER := preload("res://map/bridges/bridge.gdshader")
const STREET_OBJECTS := preload("res://map/street/street_objects.png")
const POOL_SHADER := preload("res://map/yards/pool.gdshader")
const CAR_SHADER := preload("res://map/street/car.gdshader")
const CARS := preload("res://map/street/cars.png")
const WINDOWS_SHADER := preload("res://map/houses/windows.gdshader")
const GLASS_SHADER := preload("res://map/houses/window_glass.gdshader")
const WINDOWS := preload("res://map/houses/windows.png")
## How near a building has to be for its furniture to be seen through its windows.
const FURNISHED_TO := 28.0
const FURNITURE_SHADER := preload("res://map/houses/furniture.gdshader")
const FURNITURE := preload("res://map/houses/furniture.png")
const ROAD_PAINT_SHADER := preload("res://map/ground/road_paint.gdshader")
const CURB_SHADER := preload("res://map/ground/curb.gdshader")

var world: WorldMap
var loader: MapLoader
## The one whose screen this is. The game server has none.
var player: Node3D:
	set(value):
		player = value
		followed.clear()
		if value:
			followed.append(value)
## Seen through the player's eyes, a building stays whole around them: its upper
## floors and roof do not fade, it has ceilings, and walls hide whoever is behind them.
## Set by FirstPerson.
var first_person := false:
	set(value):
		first_person = value
		# From above, these thin out over the player.
		for material: ShaderMaterial in [crown_material, foliage_material]:
			material.set_shader_parameter("clear_view", not value)
		for material: ShaderMaterial in [street_objects_material, cars_material, yards_material]:
			material.set_shader_parameter("clear_radius", 0.001 if value else CLEAR_RADIUS)
		get_tree().set_group(MapChunk.CEILINGS, "visible", value)
		_set_active(_shown_building)
		roofs_material.set_shader_parameter("indoors", float(active_building) if value else -1.0)
		_hide_timer = 0.0
## Everyone whose surroundings are kept built.
var followed: Array[Node3D] = []
## The building the player is in, or -1.
var active_building := -1
## The floor being shown in it, counting from 0 at the ground.
var active_level := 0
var walls_material := ShaderMaterial.new()
var windows_material := ShaderMaterial.new()
var glass_material := ShaderMaterial.new()
var floors_material := ShaderMaterial.new()
var roofs_material := ShaderMaterial.new()
var crown_material := ShaderMaterial.new()
var foliage_material := ShaderMaterial.new()
var street_objects_material := ShaderMaterial.new()
var cars_material := ShaderMaterial.new()
var yards_material := ShaderMaterial.new()
## The zombies' navigation map. Each chunk adds its piece.
var nav_map := RID()
## The same for each floor number, starting with nav_map for the ground. Those of high
## floors are added as somebody gets there.
var nav_maps: Array[RID] = []
## Built chunks: Vector2i -> MapChunk.
var chunks := {}
## Built floors past HouseRules.OWN_FLOORS: Vector2i(building, floor) -> UpperFloor.
var upper_floors := {}
## What is drawn past them, out to the fog. FirstPerson says how far that is.
var far: FarView
## Tiles that downloaded but failed too often, counted as empty.
var skipped_tiles := 0

var _materials := {}
var _ground_materials: Array[ShaderMaterial] = []
var _to_read: Array = []
var _reading := false
var _read_ms := READ_BUDGET_MS
var _loaded_count := 0
var _reading_tile := Vector2i(1 << 30, 0)
var _failures := {}
var _retry_at := {}
var _wanted: Array[Vector2i] = []
## The chunk being built, if any.
var _building: MapChunk
## The floor being built high up, if any.
var _building_floor: UpperFloor
var _floors_timer := 0.0
## True while build_around() is at work, so that stream() does not build the same chunks.
var _hurrying := false
var _plan_timer := 0.0
var _planned_from: Array[Vector2i] = []
var _ground: MeshInstance3D
var _fade: Tween
var _reveal := 0.0
var _hide_timer := 0.0
var _level_fade: Tween
## The furniture of buildings nearby, seen through their windows in first person:
## building -> { "waits": what is still to do, twice each floor number, "drawn": [MeshInstance3D] }.
var _nearby := {}
var _nearby_timer := 0.0
## The furniture of the building the player is in, a mesh for each floor.
var _furniture: Array[MeshInstance3D] = []
## The rugs under it, which have a picture of their own.
var _rugs: Array[MeshInstance3D] = []
var _shown_level := 0
## The building the materials show open: active_building, once the one before has closed.
var _shown_building := -1
var _level_open := 1.0
## The walls around the player, for sight_angle(): { "a", "b", "top", "eaves", "across", "half" }, with a to the west,
## with the height of their tops.
var _close_walls: Array[Dictionary] = []
var _close_walls_at := Vector2.INF
var _close_walls_in := Vector2i(-1, -1)


func _ready() -> void:
	_nav_map_on(HouseRules.OWN_FLOORS - 1)
	nav_map = nav_maps[0]
	walls_material.shader = WALLS_SHADER
	walls_material.set_shader_parameter("pictures", WALLS)
	walls_material.set_shader_parameter("pictures_light", WALLS)
	walls_material.set_shader_parameter("floor_height", HousePlan.FLOOR_HEIGHT)
	windows_material.shader = WINDOWS_SHADER
	windows_material.set_shader_parameter("albedo_texture", WINDOWS)
	glass_material.shader = GLASS_SHADER
	glass_material.set_shader_parameter("albedo_texture", WINDOWS)
	floors_material.shader = FLOOR_SHADER
	floors_material.set_shader_parameter("pictures", FLOORS)
	floors_material.set_shader_parameter("pictures_light", FLOORS)
	roofs_material.shader = ROOF_SHADER
	roofs_material.set_shader_parameter("tiles", ROOF_TILES)
	roofs_material.set_shader_parameter("tiles_light", ROOF_TILES)
	roofs_material.set_shader_parameter("floor_height", HousePlan.FLOOR_HEIGHT)
	roofs_material.set_shader_parameter("wall_height", MapChunk.WALL_HEIGHT)
	_set_active(-1)
	_set_level(0)
	var asphalt := _ground_material(ASPHALT)
	asphalt.set_shader_parameter("ragged_edge", true)
	asphalt.set_shader_parameter("edge_width", 0.6)
	# Warmed a little against the cool night light, so it reads as grey.
	asphalt.set_shader_parameter("tint", Color(1.0, 0.95, 0.86))
	var paving := _ground_material(CONCRETE)
	paving.set_shader_parameter("ragged_edge", true)
	paving.set_shader_parameter("edge_width", 0.3)
	var land := _ground_material(GRASS, GRASS_TILES)
	land.set_shader_parameter("vertex_tint", true)
	for material: ShaderMaterial in [asphalt, paving]:
		material.set_shader_parameter("in_sun", true)
	var water := ShaderMaterial.new()
	water.shader = WATER_SHADER
	water.set_shader_parameter("deep_colour", WorldMap.AREA_COLORS.water)
	var trunk := ShaderMaterial.new()
	trunk.shader = CROWN_SHADER
	trunk.set_shader_parameter("albedo_texture", BARK)
	trunk.set_shader_parameter("brightest", _brightest(BARK))
	trunk.set_shader_parameter("texture_pixels", float(BARK.get_width()))
	trunk.set_shader_parameter("clear_view", false)
	crown_material.shader = CROWN_SHADER
	crown_material.set_shader_parameter("albedo_texture", LEAVES)
	crown_material.set_shader_parameter("texture_pixels", float(LEAVES.get_width()))
	crown_material.set_shader_parameter("brightest", _brightest(LEAVES))
	foliage_material.shader = FOLIAGE_SHADER
	foliage_material.set_shader_parameter("albedo_texture", Foliage.PICTURE)
	# Never seen, only its shadow.
	var leaf_shade := StandardMaterial3D.new()
	leaf_shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sidewalk := ShaderMaterial.new()
	sidewalk.shader = SIDEWALK_SHADER
	sidewalk.set_shader_parameter("slab_texture", SIDEWALK)
	# Lighter than sidewalks, to tell them apart where they cross.
	var driveway := sidewalk.duplicate()
	driveway.set_shader_parameter("tint", Color(2.3, 2.2, 2.0))
	street_objects_material.shader = STREET_OBJECT_SHADER
	street_objects_material.set_shader_parameter("albedo_texture", STREET_OBJECTS)
	yards_material.shader = STREET_OBJECT_SHADER
	yards_material.set_shader_parameter("albedo_texture", YardArt.PICTURE)
	var pools := ShaderMaterial.new()
	pools.shader = POOL_SHADER
	cars_material.shader = CAR_SHADER
	cars_material.set_shader_parameter("albedo_texture", CARS)
	for level in HouseRules.OWN_FLOORS:
		_furniture.append(_add_furnishing("Furniture%d" % level, FURNITURE))
		_rugs.append(_add_furnishing("Rugs%d" % level, Furniture.RUG_PICTURE))
		_rugs[level].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plants := ShaderMaterial.new()
	plants.shader = PLANT_SHADER
	plants.set_shader_parameter("albedo_texture", PLANTS)
	plants.set_shader_parameter("average", _average_light(GRASS))
	var road_paint := ShaderMaterial.new()
	road_paint.shader = ROAD_PAINT_SHADER
	var curb := ShaderMaterial.new()
	curb.shader = CURB_SHADER
	var cables := ShaderMaterial.new()
	cables.shader = CABLE_SHADER
	var bridges := ShaderMaterial.new()
	bridges.shader = BRIDGE_SHADER
	bridges.set_shader_parameter("albedo_texture", CONCRETE)
	bridges.set_shader_parameter("texture_pixels", float(CONCRETE.get_width()))
	bridges.set_shader_parameter("average", _average_light(CONCRETE))
	_materials = { "walls": walls_material, "windows": windows_material, "glass": glass_material, "floors": floors_material, "roofs": roofs_material, "asphalt": asphalt, "paving": paving,
			"land": land, "water": water, "bridges": bridges, "trunk": trunk, "crown": crown_material, "foliage": foliage_material, "leaf_shade": leaf_shade, "sidewalk": sidewalk, "driveway": driveway,
			"street_objects": street_objects_material, "cables": cables, "cars": cars_material, "road_paint": road_paint, "curb": curb, "plants": plants, "yards": yards_material, "pools": pools }

	far = FarView.new(self)
	add_child(far)
	# Drawn once before play like the others (see warm_up), though no chunk uses them.
	_materials["far"] = far.solid_material
	_materials["far_cards"] = far.card_material
	_materials["far_lines"] = far.line_material

	# The ground goes on forever. It is one big square that follows the player.
	_ground = MeshInstance3D.new()
	_ground.name = "Ground"
	_ground.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var plane := PlaneMesh.new()
	# Reaches past the farthest fog.
	plane.size = Vector2.ONE * (FarView.FARTHEST + 40.0) * 2.0
	var grass := _ground_material(GRASS, GRASS_TILES)
	plane.material = grass
	_ground_materials = [asphalt, paving, land, grass]
	_materials["ground"] = grass
	_ground.mesh = plane
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground)


## The navigation map of a floor number, made if it is the first time.
func _nav_map_on(level: int) -> RID:
	while nav_maps.size() <= level:
		var map := NavigationServer2D.map_create()
		NavigationServer2D.map_set_cell_size(map, MapChunk.NAV_CELL)
		# Chunks share their edges exactly (see MapChunk), and searching for
		# near-miss edges takes tens of milliseconds on every change.
		NavigationServer2D.map_set_use_edge_connections(map, false)
		NavigationServer2D.map_set_active(map, true)
		nav_maps.append(map)
	return nav_maps[level]


## The pixel-art ground material for a texture holding one or more tiles (see
## ground/ground.gdshader).
static func _ground_material(texture: Texture2D, tiles := Vector2i.ONE) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GROUND_SHADER
	material.set_shader_parameter("albedo_texture", texture)
	material.set_shader_parameter("texture_pixels", float(texture.get_width()) / tiles.x)
	material.set_shader_parameter("tiles", tiles)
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


## Lays the ground's tiles from the corner of the map tile the run starts in, and
## fits a whole number of them into it. Counted from the starting place instead,
## a patch of bare earth would move when a run starts down the road.
func _anchor_ground() -> void:
	var tile := Vector2i(world._tile_position_of(Vector2.ZERO).floor())
	var box := world.tile_rect_of(tile)
	var count := roundi(PlaceSeed._tile_width(tile.y) / GROUND_TILE)
	for material in _ground_materials:
		material.set_shader_parameter("corner", box.position)
		material.set_shader_parameter("tile_size", box.size / count)
		# Kept small, because a shader's numbers are coarse. The shader wraps them the same way.
		material.set_shader_parameter("first_cell", Vector2((tile * count) % 1024))


## A texture's average brightness, in the linear colour shaders work in.
static func _average_light(texture: Texture2D) -> float:
	var image := texture.get_image()
	var total := 0.0
	var read := 0
	# One pixel in 25 is plenty, and reading them all would hold up the start of a run.
	for y in range(0, image.get_height(), 5):
		for x in range(0, image.get_width(), 5):
			var c := image.get_pixel(x, y).srgb_to_linear()
			total += c.r * 0.3 + c.g * 0.59 + c.b * 0.11
			read += 1
	return total / read


func _exit_tree() -> void:
	for chunk: MapChunk in chunks.values():
		chunk.release_navigation()
	if _building:
		_building.release_navigation()
		_building.free()
	for floor_there: UpperFloor in upper_floors.values():
		floor_there.release_navigation()
	if _building_floor:
		_building_floor.release_navigation()
		_building_floor.free()
	for map in nav_maps:
		NavigationServer2D.free_rid(map)
	nav_maps.clear()
	nav_map = RID()


## Starts using a world. Tiles it lacks come from `tiles`, if given.
func open(map: WorldMap, tiles: MapLoader = null) -> void:
	world = map
	far.open()
	_anchor_ground()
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



## Builds the chunks nearest to a point now, and waits until zombies can find paths there.
## Any farther ones follow during play. A frame is drawn after each chunk, so that the loading
## screen moves and the browser gets to work on the shaders. `told` hears how much is done, up to 1.
func build_around(point: Vector2, told := Callable()) -> void:
	_hurrying = true
	if _building:
		_building.release_navigation()
		_building.free()
		_building = null
	var wanted := _chunks_wanted([WorldMap.chunk_of(point)], LOAD_RING)
	for i in wanted.size():
		if chunks.has(wanted[i]) or not world.chunk_ready(wanted[i]):
			continue
		_build(wanted[i])
		if told.is_valid():
			told.call(float(i + 1) / wanted.size())
		await get_tree().process_frame
	_hurrying = false
	await settle(point)


## Draws a speck with every material the map has, hidden under the ground. A
## browser prepares a material when it is first drawn, which can hold
## up the game for half a second, so this gets it over with before play starts.
func warm_up(point: Vector3) -> void:
	StreetObjects.load_parts()
	Cars.load_parts()
	Furniture.load_parts()
	var specks := Node3D.new()
	specks.position = point + Vector3.DOWN * 0.5
	var builder := MeshBuilder.new()
	builder.add_triangle(Vector3.ZERO, Vector3(0.05, 0, 0), Vector3(0, 0, 0.05), Vector3.UP, Vector2.ZERO, Vector2.ZERO)
	var speck := builder.commit()
	var all: Array = _materials.values()
	all.append_array([_furniture[0].material_override, _rugs[0].material_override, MapChunk.painted()])
	for material: Material in all:
		var drawn := MeshInstance3D.new()
		drawn.mesh = speck
		drawn.material_override = material
		# Drawn even where the camera does not look, as in first person.
		drawn.extra_cull_margin = WarmUp.EVERYWHERE
		specks.add_child(drawn)
	add_child(specks)
	for i in 3:
		await get_tree().process_frame
	specks.queue_free()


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
	stream(delta)


## Builds the map around everyone followed a little further.
func stream(delta: float) -> void:
	if world == null or followed.is_empty() or _hurrying:
		return
	# Where the land has heights, each chunk and far cell brings its own ground.
	_ground.visible = world.ground.is_level()
	if player:
		_ground.position = Vector3(snappedf(player.global_position.x, 8.0), 0, snappedf(player.global_position.z, 8.0))
	var here := chunks_followed()
	_plan_timer -= delta
	if here != _planned_from or _plan_timer <= 0.0:
		_plan(here)
	# First the floors around someone high up, who walks into the next one within seconds.
	_floors_timer -= delta
	if _floors_timer <= 0.0:
		_floors_timer = 0.1
		_drop_floors()
	if _build_floors(Time.get_ticks_usec() + BUILD_BUDGET_USEC):
		return
	# One chunk at a time, nearest first, a bit each frame so it never stalls the game.
	if _building == null:
		for wanted in _wanted:
			if not chunks.has(wanted) and world.chunk_ready(wanted):
				_building = MapChunk.new()
				_building.start(world, wanted, _materials, nav_maps)
				break
	var built := _building != null
	if built and _building.work(world, Time.get_ticks_usec() + BUILD_BUDGET_USEC):
		_add_chunk(_building)
		# It is built in the open, most often where the player is looking.
		_building.fade_in()
		_building = null
	# Otherwise get one chunk's trees and fences ready, out to a ring past the
	# chunks built, since building a chunk looks at its neighbours too.
	if not built:
		for chunk in here:
			if _prepare_around(chunk):
				return
		# With nothing left to do nearby, the frame's time goes to what is seen from afar.
		far.work(Time.get_ticks_usec() + FarView.BUILD_BUDGET_USEC)


## Gets one thing ready for chunks about to be built. False when all of it is.
func _prepare_around(chunk: Vector2i) -> bool:
	for x in range(-LOAD_RING - 1, LOAD_RING + 2):
		for y in range(-LOAD_RING - 1, LOAD_RING + 2):
			if world.prepare(chunk + Vector2i(x, y)):
				return true
	# Then the tree meshes of the chunks just past those built.
	for x in range(-LOAD_RING - 1, LOAD_RING + 2):
		for y in range(-LOAD_RING - 1, LOAD_RING + 2):
			var next := chunk + Vector2i(x, y)
			if not chunks.has(next) and (world.prepare_tree_meshes(next, Time.get_ticks_usec() + BUILD_BUDGET_USEC) or world.prepare_plants(next, Time.get_ticks_usec() + BUILD_BUDGET_USEC)):
				return true
	return false


## Works out which chunks to keep, frees the rest and asks for tiles.
func _plan(here: Array[Vector2i]) -> void:
	_planned_from = here
	_plan_timer = 0.25
	_wanted = _chunks_wanted(here)
	world.drop_greenery_beyond(here, LOAD_RING + 2)
	for chunk: Vector2i in chunks.keys():
		if WorldMap.steps_to_nearest(chunk, here) > LOAD_RING + KEEP_MORE and not _wanted.has(chunk):
			chunks[chunk].queue_free()
			chunks.erase(chunk)
			chunk_freed.emit(chunk)
	if loader == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var urgent := {}
	for chunk in _wanted:
		for at in world.tiles_needed(chunk):
			urgent[at] = true
	var tiles: Array = urgent.keys()
	for someone in followed:
		tiles.append_array(world.missing_tiles(Rect2(_spot_of(someone), Vector2.ZERO).grow(PREFETCH)))
	# Not urgent: the fog stays in front of what they hold until they are read.
	tiles.append_array(far.missing_tiles())
	for at: Vector2i in tiles:
		if not loader.is_waiting_for(at) and not _is_queued(at) and _retry_at.get(at, 0.0) <= now:
			loader.request(at, urgent.has(at))


## The chunks around those the players are in, nearest first, plus the chunks owning
## buildings that reach into them.
func _chunks_wanted(here: Array[Vector2i], ring := LOAD_RING) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var steps: Array[Vector2i] = []
	for x in range(-ring, ring + 1):
		for y in range(-ring, ring + 1):
			steps.append(Vector2i(x, y))
	steps.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	for step in steps:
		for chunk in here:
			if not result.has(chunk + step):
				result.append(chunk + step)
	for chunk in result.duplicate():
		for id in world.buildings_in(chunk):
			if not result.has(world.owners[id]):
				result.append(world.owners[id])
	return result


func _build(chunk: Vector2i) -> void:
	var node := MapChunk.new()
	node.build(world, chunk, _materials, nav_maps)
	_add_chunk(node)


func _add_chunk(node: MapChunk) -> void:
	add_child(node)
	chunks[node.chunk] = node
	for ceilings in node.find_children(MapChunk.CEILINGS, "", false, false):
		ceilings.visible = first_person
	_join_sides(node.chunk)
	chunk_built.emit(node.chunk)


## The floors past HouseRules.OWN_FLOORS that somebody is on or next to, those they are on
## first: [Vector2i(building, floor)].
func _floors_wanted(around := FLOORS_AROUND) -> Array[Vector2i]:
	var wanted: Array[Vector2i] = []
	for away in around + 1:
		for someone in followed:
			var id := building_at(someone.global_position)
			if id < 0 or world.floors_seen(id) <= HouseRules.OWN_FLOORS or not chunks.has(world.owners[id]):
				continue
			var plan := world.plan_of(id)
			if plan == null:
				continue
			var here := plan.level_at(someone.global_position.y - world.ground.floor_of(id))
			for level: int in [here + away, here - away]:
				if level >= HouseRules.OWN_FLOORS and level < plan.floors and not wanted.has(Vector2i(id, level)):
					wanted.append(Vector2i(id, level))
	return wanted


## Builds those floors until a time in microseconds. False when there was nothing to do.
func _build_floors(until: int) -> bool:
	if _building_floor == null:
		for at in _floors_wanted():
			if not upper_floors.has(at):
				_building_floor = UpperFloor.new()
				_building_floor.begin(world, at.x, at.y, _materials.merged({ "furniture": _furniture[0].material_override, "rugs": _rugs[0].material_override }), _nav_map_on(at.y))
				break
	if _building_floor == null:
		return false
	if _building_floor.work(world, until):
		var made := _building_floor
		_building_floor = null
		var at := Vector2i(made.building, made.level)
		add_child(made)
		upper_floors[at] = made
		for ceilings in made.find_children(MapChunk.CEILINGS, "", false, false):
			ceilings.visible = first_person
		_open_floors(at.x)
		floor_built.emit(at.x, at.y)
	return true


## Frees the floors that nobody is near any more, all of them with `all`.
func _drop_floors(all := false) -> void:
	if upper_floors.is_empty() and _building_floor == null:
		return
	var kept := [] as Array[Vector2i] if all else _floors_wanted(FLOORS_AROUND + 1)
	if _building_floor and not kept.has(Vector2i(_building_floor.building, _building_floor.level)):
		_building_floor.release_navigation()
		_building_floor.free()
		_building_floor = null
	for at: Vector2i in upper_floors.keys():
		if not kept.has(at):
			upper_floors[at].queue_free()
			upper_floors[at].release_navigation()
			upper_floors.erase(at)
			_open_floors(at.x)
			floor_freed.emit(at.x, at.y)
			world.forget_furniture_above(at.x, at.y)


## Takes away what stands in for the floors of a building that are built now, and puts it
## back for the others.
func _open_floors(building: int) -> void:
	var levels: Array[int] = []
	for at: Vector2i in upper_floors:
		if at.x == building:
			levels.append(at.y)
	levels.sort()
	if chunks.has(world.owners[building]):
		chunks[world.owners[building]].close_off(world, building, levels)
	# The shaders know one building and one stretch of floors, which is all that one player
	# needs. The game server draws nothing.
	if player == null or building_at(player.global_position) != building and walls_material.get_shader_parameter("opened") != float(building):
		return
	var low := 0.0
	var high := 0.0
	if not levels.is_empty():
		var here := roundi((player.global_position.y - world.ground.floor_of(building)) / HousePlan.FLOOR_HEIGHT)
		var first := 0
		for i in levels.size():
			if absi(levels[i] - here) < absi(levels[first] - here):
				first = i
		var last := first
		while first > 0 and levels[first - 1] == levels[first] - 1:
			first -= 1
		while last < levels.size() - 1 and levels[last + 1] == levels[last] + 1:
			last += 1
		low = MapChunk._wall_foot(levels[first])
		high = MapChunk._wall_foot(levels[last] + 1) if levels[last] + 1 < world.floors_seen(building) else INF
	for material: ShaderMaterial in [walls_material, windows_material]:
		material.set_shader_parameter("opened", -1.0 if levels.is_empty() else float(building))
		material.set_shader_parameter("opened_from_to", Vector2(low, high))


## Draws a building's walls anew, once something about how they look has changed. They are
## one mesh with those of its whole chunk, so all of these are made again, a bit each
## frame, also while the game is paused. Nothing solid changes. Floors high up are built
## again instead.
func repaint(id: int) -> void:
	_drop_floors(true)
	var chunk := world.owners[id]
	var spare := MapChunk.new()
	spare.start_walls(world, chunk)
	while not spare.work(world, Time.get_ticks_usec() + BUILD_BUDGET_USEC):
		await get_tree().process_frame
	if chunks.has(chunk):
		chunks[chunk].take_walls(spare)
	spare.free()


func _join_sides(chunk: Vector2i) -> void:
	for axis in 2:
		var step := Vector2i.RIGHT if axis == 0 else Vector2i.DOWN
		for first: Vector2i in [chunk - step, chunk]:
			if chunks.has(first) and chunks.has(first + step):
				MapChunk.join(chunks[first], chunks[first + step], axis, WorldMap.chunk_rect(first + step).position[axis])


## Makes zombies walk round a car that was not there before: one from Cars.stand().
func park(car: Dictionary) -> void:
	world.parked.append(car)
	_bake_around(car)


## Undoes park() for a car that drives off.
func unpark(car: Dictionary) -> void:
	world.parked.erase(car)
	_bake_around(car)


func _bake_around(car: Dictionary) -> void:
	var near: Array = chunks.keys().filter(func(chunk: Vector2i) -> bool:
		return WorldMap.chunk_rect(chunk).grow(MapChunk.nav_reach()).intersects(car.bounds))
	for chunk: Vector2i in near:
		chunks[chunk].bake_again(world, nav_maps[0])
	for chunk: Vector2i in near:
		_join_sides(chunk)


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
	var map := world # in case another is opened meanwhile
	await map.add_tile(job[0], tile, budget, job[2].get("entrances", []), job[2].get("overture", {}), job[2].get("canopy", {}), job[2].get("medical", {}), job[2])
	# In the same frame as the tile is finished, or read_around() takes it for a failure.
	_loaded_count += 1
	await map.clear_up(budget)
	for layer: Dictionary in tile.layers.values():
		await budget.empty(layer.features)
	for rows: Variant in job[2].get("overture", {}).values():
		await budget.empty(rows)
	_reading = false
	_reading_tile = Vector2i(1 << 30, 0)
	_plan_timer = 0.0
	_read_next()


static func _spot_of(someone: Node3D) -> Vector2:
	return Vector2(someone.global_position.x, someone.global_position.z)


## The chunks players are in, each once.
func chunks_followed() -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for someone in followed:
		var chunk := WorldMap.chunk_of(_spot_of(someone))
		if not found.has(chunk):
			found.append(chunk)
	return found


func _physics_process(delta: float) -> void:
	if player == null or world == null:
		return
	var inside := active_building
	if inside < 0 or not contains(inside, player.global_position, EXIT_MARGIN):
		inside = building_at(player.global_position)
	if inside != active_building:
		_enter(inside)
	var plan := world.plan_of(active_building) if active_building >= 0 else null
	var level := plan.level_at(player.global_position.y - world.ground.floor_of(active_building)) if plan else 0
	if level != active_level:
		_change_level(level)
	var player_drawn := player.get_global_transform_interpolated().origin
	crown_material.set_shader_parameter("player_pos", player_drawn)
	foliage_material.set_shader_parameter("player_pos", player_drawn)
	street_objects_material.set_shader_parameter("player_pos", player_drawn)
	cars_material.set_shader_parameter("player_pos", player_drawn)
	yards_material.set_shader_parameter("player_pos", player_drawn)

	_furnish_nearby(delta)
	_hide_timer -= delta
	if _hide_timer <= 0.0:
		_hide_timer = 0.1
		for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
			# The insides of closed buildings can be seen, but not who is in them.
			zombie.visible = shows(zombie.global_position)
			zombie.in_sight = zombie.visible and _in_sight(zombie)
			if zombie.in_sight and not zombie.met and _on_screen(zombie):
				zombie.meet()
			# Zombies left behind wait where they are until their chunk is back.
			zombie.frozen = not is_built(zombie.global_position)
		for ragdoll: Ragdoll in get_tree().get_nodes_in_group("ragdolls"):
			ragdoll.visible = shows(ragdoll.lies_at())
		for corpse: Corpse in get_tree().get_nodes_in_group("corpses"):
			corpse.visible = shows(corpse.global_position)


func _on_screen(zombie: Zombie) -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and camera.is_position_in_frustum(zombie.global_position + Vector3.UP)


## True when a zombie is not behind a wall or lost in the haze. It can be behind the player's back.
func _in_sight(zombie: Zombie) -> bool:
	if not first_person:
		return true
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var middle := zombie.global_position + Vector3.UP
	if camera.global_position.distance_to(middle) > camera.far * 0.7:
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, middle, Zombie.WALL_MASK)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## How steeply the camera, due south, must look down to see the player over the
## walls: an angle in radians, or 0 when none is in the way. Doorways are gaps,
## and walls running up and down the screen count only if they are tall and hide
## the player's head too, because Mark found any more tilting disorienting.
func sight_angle(feet: Vector3) -> float:
	var spot := Vector2(feet.x, feet.z)
	var inside := Vector2i(active_building, active_level)
	if inside != _close_walls_in or spot.distance_to(_close_walls_at) > CLOSE_WALLS_STEP:
		_close_walls_in = inside
		_close_walls_at = spot
		_find_close_walls(spot)
	var steepest := 0.0
	for wall in _close_walls:
		var a: Vector2 = wall.a - spot
		var b: Vector2 = wall.b - spot
		# A wall across the screen is in the way of the player's whole width, and
		# one up and down it only where it crosses straight in front.
		var width := SIGHT_WIDTH if wall.across else 0.0
		if a.x > width or b.x < -width:
			continue
		var above: float = wall.top - feet.y
		# The low wall round a flat roof does not make it tall.
		var tall := above > MapChunk.WALL_HEIGHT + RoofMaker.PARAPET + 0.01
		if above <= 0.0 or not (tall or wall.across):
			continue
		# Only the part of the wall south of that width.
		var length := maxf(b.x - a.x, 0.001)
		var south := minf(lerpf(a.y, b.y, clampf((-width - a.x) / length, 0.0, 1.0)),
				lerpf(a.y, b.y, clampf((width - a.x) / length, 0.0, 1.0)))
		if south < -wall.half:
			continue
		if wall.across:
			var angle := atan2(above, maxf(south - wall.half - wall.get("eaves", 0.0) - SIGHT_ROOM, 0.0))
			steepest = maxf(steepest, minf(angle, CameraRig.MOST_TILT if tall else CameraRig.LOW_WALL_TILT))
		else:
			var angle := atan2(above - SHOULDERS, maxf(south - wall.half, 0.0))
			steepest = maxf(steepest, minf(angle, CameraRig.LOW_WALL_TILT))
	return steepest


func _find_close_walls(spot: Vector2) -> void:
	_close_walls.clear()
	var area := Rect2(spot, Vector2.ZERO).grow(CLOSE_WALLS)
	for id in world.buildings_near(area):
		# The building the player is in shows one floor, and others all of them.
		var inside := id == active_building
		var pitched := RoofMaker.is_pitched(world, id)
		for level in range(active_level, active_level + 1) if inside else range(world.floors_seen(id)):
			for wall in world.walls_on(id, level) if inside else world.shell_on(id, level):
				if not area.intersects(Rect2(wall.a, Vector2.ZERO).expand(wall.b), true):
					continue
				for piece in MapChunk.wall_pieces(wall):
					if piece.lintel:
						continue
					var a: Vector2 = piece.a
					var b: Vector2 = piece.b
					var along := (b - a).normalized().abs()
					_close_walls.append({
						"a": a if a.x <= b.x else b,
						"b": b if a.x <= b.x else a,
						"top": world.ground.floor_of(id) + level * HousePlan.FLOOR_HEIGHT + piece.top + (0.0 if inside or pitched else RoofMaker.PARAPET),
						# How far the roof sticks out past it. Slopes behind the eaves are
						# flatter than the camera looks, so they hide nothing more.
						"eaves": RoofMaker.OVERHANG if pitched and not inside else 0.0,
						"across": along.x >= along.y,
						# Half its thickness, measured straight up the screen.
						"half": MapChunk.WALL_THICKNESS / 2.0 / maxf(along.x, 0.05),
					})


## True outdoors, and on the player's floor of the building they are in. In first person
## it is always true, as walls and ceilings hide the rest.
func shows(spot: Vector3) -> bool:
	if first_person:
		return true
	var home := building_at(spot)
	return home < 0 or (home == active_building and _reveal > 0.5 \
			and absf(spot.y - player.global_position.y) < HousePlan.FLOOR_HEIGHT * 0.7)


## True for a spot outdoors, and for one in the same building and on the same floor as
## someone standing at `feet`. Unlike shows(), it does not depend on whose screen it is.
func together(spot: Vector3, feet: Vector3) -> bool:
	var home := building_at(spot)
	return home < 0 or (home == building_at(feet) and absf(spot.y - feet.y) < HousePlan.FLOOR_HEIGHT * 0.7)


## True when the chunk under a point is built, and for one high up in a building its floor too.
func is_built(point: Vector3) -> bool:
	if not chunks.has(WorldMap.chunk_of(Vector2(point.x, point.z))):
		return false
	var home := building_at(point)
	if home < 0 or world.floors_seen(home) <= HouseRules.OWN_FLOORS:
		return true
	var level := roundi((point.y - world.ground.floor_of(home)) / HousePlan.FLOOR_HEIGHT)
	return level < HouseRules.OWN_FLOORS or upper_floors.has(Vector2i(home, level))


## The building at a point on the ground, or -1.
func building_at(point: Vector3, margin := 0.0) -> int:
	return world.building_at(Vector2(point.x, point.z), margin)


func contains(building: int, point: Vector3, margin := 0.0) -> bool:
	return world.contains(building, Vector2(point.x, point.z), margin)


## How high someone at a point stands: on the ground, an upper floor, the stairs or a porch.
func height_at(point: Vector3) -> float:
	var spot := Vector2(point.x, point.z)
	var home := building_at(point)
	if home < 0:
		# On a bridge, unless it is far overhead. In a stream, on its bed.
		var deck := world.bridges.carries(point)
		if not is_nan(deck):
			return deck
		var bed := world.waters.bed_at(spot)
		if not is_nan(bed):
			return bed
		return maxf(world.ground.at(spot), world.porch_top(spot))
	var plan := world.plan_of(home)
	var base := world.ground.floor_of(home)
	# A plan counts heights from its own ground floor.
	var up := point.y - base
	var height := base + (plan.height_at(Vector3(point.x, up, point.z)) if plan else 0.0)
	# Not for those on a floor above the door.
	return height if up > HousePlan.FLOOR_HEIGHT / 2.0 else maxf(height, world.porch_top(spot))


## The height that heights at a point are counted from: the ground floor of the building
## there, or the ground outdoors.
func base_at(point: Vector3) -> float:
	return world.ground.under(Vector2(point.x, point.z))


## What a body dying at a point can land on besides the ground: the stairs and
## upper floors of the house it is in, and porches. Each is made as if its building
## stood at 0: floor_heights_at() says how high it really stands.
func solid_floors_at(point: Vector3) -> Array[Shape3D]:
	var home := building_at(point)
	var plan := world.plan_of(home) if home >= 0 else null
	var floors: Array[Shape3D] = []
	if plan:
		floors.append_array(plan.solid_floors(plan.level_at(point.y - world.ground.floor_of(home))))
	for porch in world.porches_near(Rect2(point.x, point.z, 0, 0).grow(4.0)):
		floors.append_array(porch.solid())
	return floors


## How high the flat floor is that a body dying at a point falls on: the floor of the
## building it is in. On a hill it lies just under the ground, which has a shape of its
## own to land on (see MapChunk._add_ground()), and only catches what falls through that.
func fall_floor_at(point: Vector3) -> float:
	var home := building_at(point)
	if home >= 0 or world.ground.is_level():
		return world.ground.floor_of(home)
	var spot := Vector2(point.x, point.z)
	var lowest := world.ground.at(spot)
	for i in 8:
		lowest = minf(lowest, world.ground.at(spot + Vector2.from_angle(i * TAU / 8.0) * 3.0))
	return lowest - 0.05


## How high the building of each of solid_floors_at()'s shapes stands, in the same order.
func floor_heights_at(point: Vector3) -> PackedFloat32Array:
	var home := building_at(point)
	var plan := world.plan_of(home) if home >= 0 else null
	var heights := PackedFloat32Array()
	if plan:
		heights.resize(plan.solid_floors(plan.level_at(point.y - world.ground.floor_of(home))).size())
		heights.fill(world.ground.floor_of(home))
	for porch in world.porches_near(Rect2(point.x, point.z, 0, 0).grow(4.0)):
		for shape in porch.solid():
			heights.append(world.ground.floor_of(porch.building))
	return heights


## A path for a zombie, seen from above, up and down stairs if need be. Empty
## when there is none yet.
func find_path(from: Vector3, to: Vector3) -> PackedVector2Array:
	var path := PackedVector2Array()
	var at := Vector2(from.x, from.z)
	var goal := Vector2(to.x, to.z)
	var home := building_at(from)
	var goal_home := building_at(to)
	var plan := world.plan_of(home) if home >= 0 else null
	var goal_plan := world.plan_of(goal_home) if goal_home >= 0 else null
	# Plans count heights from their own ground floor.
	from.y -= world.ground.floor_of(home)
	to.y -= world.ground.floor_of(goal_home)
	var level := plan.level_at(from.y) if plan else 0
	var goal_level := goal_plan.level_at(to.y) if goal_plan else 0
	var goal_flight := goal_plan.flight_at(to) if goal_plan else {}
	var flight := plan.flight_at(from) if plan else {}
	if not flight.is_empty():
		if home == goal_home and is_same(flight, goal_flight):
			return PackedVector2Array([at, goal])
		# Finish the flight first, whichever way the goal is.
		var up := home == goal_home and to.y > from.y
		level = flight.level + int(up)
		path.append(at)
		at = HousePlan.stairs_end(flight, up)
	elif plan:
		var clear := plan.off_stairs(at, level)
		if clear.is_finite():
			path.append(at)
			at = clear
	if not goal_flight.is_empty():
		# Someone on the stairs is reached from the nearer end.
		var from_top: bool = home == goal_home and level > goal_flight.level
		goal_level = goal_flight.level + int(from_top)
	# Down to the ground first when the goal is outside or in another house.
	while level > 0 and (home != goal_home or level > goal_level):
		flight = plan.flight_from(level - 1)
		path.append_array(_walk(level, at, HousePlan.stairs_end(flight, true)))
		at = HousePlan.stairs_end(flight, false)
		level -= 1
	while level < goal_level:
		flight = goal_plan.flight_from(level)
		path.append_array(_walk(level, at, HousePlan.stairs_end(flight, false)))
		at = HousePlan.stairs_end(flight, true)
		level += 1
	if goal_flight.is_empty():
		path.append_array(_walk(level, at, goal))
	else:
		path.append_array(_walk(level, at, HousePlan.stairs_end(goal_flight, level > goal_flight.level)))
		path.append(goal)
	return path


func _walk(level: int, from: Vector2, to: Vector2) -> PackedVector2Array:
	if level >= nav_maps.size():
		return PackedVector2Array() # nobody has been up there yet
	return NavigationServer2D.map_get_path(nav_maps[level], from, to, true)


## A free point outdoors in a chunk, or INF when none turns up.
func open_point_in(rng: RandomNumberGenerator, chunk: Vector2i) -> Vector3:
	var rect := WorldMap.chunk_rect(chunk)
	for attempt in 30:
		var spot := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		if world.is_open(spot, 0.88):
			return Vector3(spot.x, world.ground.at(spot), spot.y)
	return Vector3.INF


## A free point on one floor of a building, `margin` clear of its walls, or INF when none turns up.
func point_inside(rng: RandomNumberGenerator, building: int, level := 0, margin := 0.77) -> Vector3:
	var rect := world.bounds[building]
	for attempt in 30:
		var spot := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		if is_free_inside(building, level, spot, margin):
			return Vector3(spot.x, world.ground.floor_of(building) + level * HousePlan.FLOOR_HEIGHT, spot.y)
	return Vector3.INF


## True when a spot on one floor of a building is `margin` clear of walls, stairs and furniture.
func is_free_inside(building: int, level: int, spot: Vector2, margin: float) -> bool:
	if not Geometry2D.is_point_in_polygon(spot, world.buildings[building]) or near_wall(building, spot, margin, level):
		return false
	var plan := world.plan_of(building)
	if level > 0 and plan.room_at(spot, level).is_empty():
		return false # over a part of the house that does not go up
	if level == 0 and world.garages.has(building) and world._near_car(spot, margin):
		return false
	var furniture := world.furniture_of(building, level)
	return furniture == null or not furniture.blocks(spot, level, margin - 0.1)


## True close to a wall or on the stairs.
func near_wall(building: int, spot: Vector2, margin: float, level := 0) -> bool:
	var plan := world.plan_of(building)
	if plan:
		for flight in plan.flights_at(maxi(level, 1)):
			var outline := HousePlan.stairs_outline(flight)
			if Geometry2D.is_point_in_polygon(spot, outline):
				return true
			# The navmesh keeps a little further from the stairs (see MapChunk._stairs_obstacle).
			for i in outline.size():
				if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, outline[i - 1], outline[i])) < margin + 0.2:
					return true
	for wall in world.walls_on(building, level):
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
	roofs_material.set_shader_parameter("indoors", float(building) if first_person else -1.0)
	roofs_material.set_shader_parameter("wall_height", world.wall_height(building) if building >= 0 else MapChunk.WALL_HEIGHT)


## Shows another floor of the house. A higher one fades in over the one below, and
## fades out again on the way down.
func _change_level(level: int) -> void:
	if _level_fade:
		_level_fade.kill()
	_level_fade = create_tween()
	if level > active_level:
		_set_level(level)
		_set_level_open(0.0)
		_level_fade.tween_method(_set_level_open, 0.0, 1.0, FADE_TIME)
	else:
		_level_fade.tween_method(_set_level_open, _level_open, 0.0, FADE_TIME)
		_level_fade.tween_callback(_set_level.bind(level))
		_level_fade.tween_callback(_set_level_open.bind(1.0))
	active_level = level


func _set_level(level: int) -> void:
	_shown_level = level
	for material: ShaderMaterial in [walls_material, windows_material, glass_material, floors_material, roofs_material]:
		material.set_shader_parameter("level", float(level))
	_show_furniture()


func _add_furnishing(called: String, picture: Texture2D) -> MeshInstance3D:
	var drawn := MeshInstance3D.new()
	drawn.name = called
	var material := ShaderMaterial.new()
	material.shader = FURNITURE_SHADER
	material.set_shader_parameter("albedo_texture", picture)
	drawn.material_override = material
	add_child(drawn)
	return drawn


## Furnishes the buildings around the player, nearest first, and one floor's furniture
## or rugs at a time, as each can take a phone several milliseconds. It also
## clears those left behind. Glass darkens before FURNISHED_TO (see window_glass.gdshader).
func _furnish_nearby(delta: float) -> void:
	_nearby_timer -= delta
	if _nearby_timer <= 0.0:
		_nearby_timer = 0.5
		var spot := _spot_of(player)
		var wanted := {}
		for id in world.buildings_near(Rect2(spot, Vector2.ZERO).grow(FURNISHED_TO)) if first_person else PackedInt32Array():
			var away := spot.distance_to(spot.clamp(world.bounds[id].position, world.bounds[id].end))
			# Never plan one just for this: its chunk does that first.
			if away < FURNISHED_TO and id != _shown_building and chunks.has(world.owners[id]) and world.furniture_of(id) != null:
				wanted[id] = away
		for id: int in _nearby.keys():
			if not wanted.has(id):
				for drawn: MeshInstance3D in _nearby[id].drawn:
					drawn.queue_free()
				_nearby.erase(id)
		for id: int in wanted:
			if not _nearby.has(id):
				_nearby[id] = { "waits": range(world.furniture_of(id).levels.size() * 2), "drawn": [], "furniture": {} }
			_nearby[id].away = wanted[id]
	var next := -1
	for id: int in _nearby:
		if not _nearby[id].waits.is_empty() and (next < 0 or _nearby[id].away < _nearby[next].away):
			next = id
	if next < 0:
		return
	var job: int = _nearby[next].waits.pop_front()
	var furniture := world.furniture_of(next)
	var rugs := job % 2 == 1
	var mesh := furniture.rugs_of(job / 2) if rugs else furniture.mesh_of(job / 2, world.searched, world.run_seed)
	if mesh:
		var drawn := _add_furnishing("Nearby", Furniture.RUG_PICTURE if rugs else FURNITURE)
		drawn.mesh = mesh
		drawn.position.y = world.ground.floor_of(next)
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_nearby[next].drawn.append(drawn)
		if not rugs:
			_nearby[next].furniture[job / 2] = drawn


## Someone searched something on this floor of a building. If it is not drawn now, it will be
## right when it is.
func redraw_furniture(building: int, level: int) -> void:
	if upper_floors.has(Vector2i(building, level)):
		upper_floors[Vector2i(building, level)].draw_furniture(world, _furniture[0].material_override)
		return
	var drawn: MeshInstance3D = null
	if building == _shown_building and level < _furniture.size():
		drawn = _furniture[level]
	elif _nearby.has(building):
		drawn = _nearby[building].furniture.get(level)
	if drawn:
		drawn.mesh = world.furniture_of(building).mesh_of(level, world.searched, world.run_seed)


## The same for the cars on the street around a spot.
func redraw_cars(spot: Vector2) -> void:
	for chunk in WorldMap.chunks_in(Rect2(spot, Vector2.ZERO).grow(5.0)):
		if chunks.has(chunk):
			chunks[chunk].redraw_cars(world)


## Shows the furniture of the floor shown and those below it, which can be seen
## where the house does not go up, and of those above while they fade away.
func _show_furniture() -> void:
	for level in _furniture.size():
		for drawn: MeshInstance3D in [_furniture[level], _rugs[level]]:
			var open := 1.0
			if first_person:
				# The floors between hide them. From high up there is no need to draw them at all.
				open = float(_shown_level <= level + 1)
			elif level > _shown_level:
				open = 1.0 - _reveal
			elif level == _shown_level and level > 0:
				open = _level_open
			drawn.visible = open > 0.0
			drawn.material_override.set_shader_parameter("level_open", open)


func _set_level_open(amount: float) -> void:
	_level_open = amount
	for material: ShaderMaterial in [walls_material, windows_material, glass_material, floors_material, roofs_material]:
		material.set_shader_parameter("level_open", amount)
	_show_furniture()


func _set_active(building: int) -> void:
	_shown_building = building
	for material: ShaderMaterial in [floors_material, walls_material, windows_material, glass_material, roofs_material]:
		material.set_shader_parameter("active_building", -1.0 if first_person else float(building))
	var furniture := world.furniture_of(building) if building >= 0 else null
	for level in _furniture.size():
		_furniture[level].mesh = furniture.mesh_of(level, world.searched, world.run_seed) if furniture else null
		_rugs[level].mesh = furniture.rugs_of(level) if furniture else null
		_furniture[level].position.y = world.ground.floor_of(building) if world else 0.0
		_rugs[level].position.y = _furniture[level].position.y
	_show_furniture()


func _set_open(amount: float) -> void:
	_reveal = amount
	for material: ShaderMaterial in [walls_material, windows_material, glass_material, floors_material, roofs_material]:
		material.set_shader_parameter("reveal", amount)
	_show_furniture()


## How open the building the player is in is, from 0 to 1.
func reveal_amount() -> float:
	return _reveal
