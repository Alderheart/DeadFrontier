class_name MapChunk
extends Node3D
## One square of the world: its roads, the buildings and crates whose middles
## are in it, their colliders, and the zombies' navmesh for the square.
## Everything of one kind is merged into one mesh, so a phone draws a chunk in a
## few draw calls.

const WALL_HEIGHT := 3.8
const WALL_THICKNESS := 0.26
const DOOR_TOP := 2.8
## Of a closed garage door, which is set back in its wall.
const SHUT_DOOR_THICKNESS := 0.1
const PANE_THICKNESS := 0.04
const WALL_LAYER := 9 # world, plus house walls for zombie sight
## Water stops the player and zombies, but not bullets.
const WATER_LAYER := 16
## Windows stop people, and with the first of these also claws and blows, but not
## bullets. Zombies cannot see through blinds.
const PANE_LAYER := 0b1_0000_0000
const BLINDS_LAYER := 0b10_0000_0000
const AGENT_RADIUS := 0.54
## The navmesh is baked a little past the chunk's edges, then cut back to them,
## so neighbouring navmeshes meet edge to edge.
const NAV_BORDER := 1.0
const NAV_CELL := 0.05
## A chunk's navmesh is baked in this many parts along each side, one at a time, since
## the whole at once would hold up the game.
const NAV_PARTS := 2
const PAINTED_SHADER := preload("res://map/painted.gdshader")
## Seconds that fade_in() takes.
const FADE_IN := 0.8
## How often to try a bake, and how much further from walls each new try keeps.
const NAV_TRIES := 6
const NAV_NUDGE := 0.01
const EDGE_SNAP := 0.03
## Points on a chunk's edge this close together are the same point.
const EDGE_REACH := 0.2
const WALLS_AT_ONCE := 40
const STEPS := 11
const RAIL_HEIGHT := 0.8
const RAIL_THICKNESS := 0.1
const RAIL_COLOR := Color("9a7a55")
const CEILING_COLOR := Color(0.72, 0.7, 0.66)
## The name and group of a chunk's ceilings, which Town shows only in first person.
const CEILINGS := "Ceilings"
## The land stops bullets, which no other layer of it does without stopping more.
const LAND_LAYER := 0b1000_0000
## The ground stops bullets and zombies' sight, and falling bodies land on it. People
## do not touch it: they stand at Town.height_at().
const GROUND_LAYER := LAND_LAYER | Zombie.WALL_MASK | Ragdoll.FLOOR_LAYER
## How far outer walls go into the ground, below the lowest place along them.
const SKIRT := 0.3
## Added to the floor in UV.x of what stands in for a floor high up while nobody is there.
## The shaders leave that out where the real floor is built (see Town._open_floors()).
const EMPTY := 0.25
## How many floors of windows such a building gets in one job.
const FLOORS_AT_ONCE := 4

static var _painted: ShaderMaterial

var chunk: Vector2i
var nav_region := RID()
var nav_polygon: NavigationPolygon
## Navmeshes of upper floors.
var upper_regions: Array[RID] = []
## Building -> what keeps people and bullets out of its floors past HouseRules.OWN_FLOORS.
var _closed := {}
## The chunk drawn flat for the minimap, in world meters (x, z).
var minimap_mesh: ArrayMesh
## The outside doors of its buildings, apart from the rest so the minimap can
## draw them over the ground of neighbouring chunks.
var minimap_doors: ArrayMesh
## Where its bushes stand, on the map.
var bushes := PackedVector2Array()


var _jobs: Array[Callable] = []
## The parts of the navmesh made so far: Vector2i(column, row) -> NavigationPolygon.
var _nav_parts := {}
var _walls := MeshBuilder.new()
var _windows := MeshBuilder.new()
var _glass := MeshBuilder.new()
var _floors := MeshBuilder.new()
var _roofs := MeshBuilder.new()
var _ceilings := MeshBuilder.new()
var _wall_body: StaticBody3D
var _panes_body: StaticBody3D
var _blinds_body: StaticBody3D
var _rail_body: StaticBody3D
var _furniture_body: StaticBody3D
var _plants: PlantBed
var _drawn_walls: MeshInstance3D
## The meshes that fade_in() brings in, and how much of them is there, from 0 to 1.
var _fading: Array[MeshInstance3D] = []
var _shown := 1.0
## The height of the floor of the building being made. It is made as if it stood at 0:
## what stops people in it hangs on bodies at that height, and what is drawn of it is
## raised once all of it is there (see _raise()).
var _floor := 0.0
## How far its outer walls reach below its floor, to the ground.
var _skirt := 0.0
## What Waters.build() made of this chunk's water.
var _water := {}


## Gets ready to build a chunk. Call work() until it returns true.
func start(world: WorldMap, at: Vector2i, materials: Dictionary, nav_maps: Array[RID]) -> void:
	chunk = at
	name = "Chunk%d_%d" % [at.x, at.y]
	_plants = world.take_plants(chunk)
	_jobs = [_add_ground.bind(world, materials), _add_land.bind(world, materials), _add_roads.bind(world, materials), _add_curbs.bind(world, materials), _add_sidewalks.bind(world, materials), _add_bridges.bind(world, materials), _add_trees.bind(world, materials), _add_plants.bind(materials),
			_add_fences.bind(world), _add_yards.bind(world, materials), _add_street_objects.bind(world, materials), _add_cables.bind(world, materials), _add_cars.bind(world, materials), _add_crates.bind(world)]
	for id in world.buildings_in(chunk):
		if world.owners[id] == chunk:
			_jobs.append(_add_building.bind(world, id))
	_jobs.append(_finish_buildings.bind(materials))
	for part in _nav_places():
		_jobs.append(_bake_part.bind(world, part))
	_jobs.append(_add_navigation.bind(nav_maps[0]))
	_jobs.append(_add_upper_navigation.bind(world, nav_maps))
	_jobs.append(_add_minimap.bind(world))


## Gets ready to make only the walls, for take_walls() of the chunk that stands there.
func start_walls(world: WorldMap, at: Vector2i) -> void:
	chunk = at
	_wall_body = _add_body("Walls", WALL_LAYER) # it goes with this chunk, unused
	for id in world.buildings_in(chunk):
		if world.owners[id] == chunk:
			_jobs.append(_stand_on.bind(world, id, false))
			_jobs.append_array(_wall_jobs(world, id))


## Swaps the walls it shows for those of a chunk made with start_walls().
func take_walls(from: MapChunk) -> void:
	if _drawn_walls:
		_drawn_walls.mesh = from._walls.commit()


## Everything that draws walls of a building.
func _wall_jobs(world: WorldMap, id: int) -> Array[Callable]:
	var plan := world.plan_of(id)
	var jobs: Array[Callable] = []
	for level in plan.levels.size() if plan else 1:
		jobs.append(_add_walls.bind(world, id, level, 0))
	var floors := world.floors_seen(id)
	for level in range(1, mini(floors, HouseRules.OWN_FLOORS)):
		if not world.has_rooms_on(id, level):
			jobs.append(_add_shell.bind(world, id, level))
	if floors > HouseRules.OWN_FLOORS:
		jobs.append(_add_empty_walls.bind(world, id))
		for level in range(HouseRules.OWN_FLOORS, floors, FLOORS_AT_ONCE):
			jobs.append(_add_empty_trim.bind(world, id, level))
	jobs.append(_add_roof.bind(world, id)) # with its gables, steeple, shop front and porch
	return jobs


## Builds until a time in microseconds, so a big chunk is spread over a few
## frames. True once all is built.
func work(world: WorldMap, until: int) -> bool:
	# The navmesh needs the houses of neighbouring chunks that reach in here too.
	if not world.plan_houses(world.buildings_near(WorldMap.chunk_rect(chunk).grow(NAV_BORDER + AGENT_RADIUS * 2.0 + 1.0)), until):
		return false
	# What lies on the ground reaches into the chunks around, so their ground is needed too.
	for x in range(-1, 2):
		for y in range(-1, 2):
			if not world.ground.prepare(chunk + Vector2i(x, y), until):
				return false
	if _plants and not _plants.work(world, until):
		return false
	while not _jobs.is_empty():
		_jobs.pop_front().call()
		if Time.get_ticks_usec() >= until:
			break
	return _jobs.is_empty()


## Builds all of a chunk at once.
func build(world: WorldMap, at: Vector2i, materials: Dictionary, nav_maps: Array[RID]) -> void:
	start(world, at, materials, nav_maps)
	while not work(world, Time.get_ticks_usec() + 1_000_000):
		pass


func _exit_tree() -> void:
	release_navigation()


func release_navigation() -> void:
	if nav_region.is_valid():
		NavigationServer2D.free_rid(nav_region)
		nav_region = RID()
	for region in upper_regions:
		NavigationServer2D.free_rid(region)
	upper_regions.clear()


## The solid parts of a wall: two pieces beside a doorway and a lintel over it,
## or one piece. { "a", "b", "bottom", "top", "lintel" }, with ends stretched
## so walls meeting at a corner leave no gap: by "reach" if the wall has it (see
## WorldMap.corner_reach()), or else by half its thickness.
static func wall_pieces(wall: Dictionary) -> Array[Dictionary]:
	var a: Vector2 = wall.a
	var b: Vector2 = wall.b
	var length := a.distance_to(b)
	var pieces: Array[Dictionary] = []
	var high: float = wall.get("top", WALL_HEIGHT)
	# Outer walls have to join up, however short.
	if length < (0.001 if wall.has("miters") else 0.05):
		return pieces
	var along := (b - a) / length
	var reach: Vector2 = wall.get("reach", Vector2.ONE * WALL_THICKNESS / 2.0)
	var start := a - along * reach.x
	var end := b + along * reach.y
	var width: float = wall.get("door_width", WorldMap.DOOR_WIDTH)
	if wall.door and length < width + 0.2:
		width = WorldMap.DOOR_WIDTH
	if wall.door and length >= width + 0.2:
		# The door goes where the map says, kept whole on the wall.
		var wanted: Vector2 = wall.get("door_at", (a + b) / 2.0)
		var along_at := clampf((wanted - a).dot(along), width / 2.0 + 0.1, length - width / 2.0 - 0.1)
		var middle := a + along * along_at
		var gap := along * width / 2.0
		var door_top: float = wall.get("door_top", DOOR_TOP)
		pieces.append({ "a": start, "b": middle - gap, "bottom": 0.0, "top": high, "lintel": false, "first": true })
		pieces.append({ "a": middle + gap, "b": end, "bottom": 0.0, "top": high, "lintel": false, "last": true })
		pieces.append({ "a": middle - gap, "b": middle + gap, "bottom": door_top, "top": high, "lintel": true })
		if wall.get("closed", false):
			pieces.append({ "a": middle - gap, "b": middle + gap, "bottom": 0.0, "top": door_top, "lintel": false, "shut": true })
	else:
		pieces.append({ "a": start, "b": end, "bottom": 0.0, "top": high, "lintel": false, "first": true, "last": true })
	return pieces


## The corners of a wall's piece as drawn. The ends of an outer wall are cut at a
## slant, to meet the next wall at exactly the same points.
static func _drawn_corners(wall: Dictionary, piece: Dictionary) -> PackedVector2Array:
	var p: Vector2 = piece.a
	var q: Vector2 = piece.b
	# The same for every piece of a wall, so those around a doorway share their points.
	var along: Vector2 = (wall.b - wall.a).normalized()
	# Inner walls are a little thinner. Upstairs some lie along an outer one, and their
	# face would flicker through the outside of it.
	var side := along.orthogonal() * (WALL_THICKNESS / 2.0 - (0.0 if wall.has("miters") else 0.01))
	var corners := PackedVector2Array([p + side, q + side, q - side, p - side])
	if not wall.has("miters") and not piece.lintel:
		# An inner wall is told to reach the outer face of the wall it ends at. It stops in
		# the middle, or its end shows through there, or in the house next door. Never
		# beside a doorway, where it would leave a slot next to the piece above the door.
		var back := along * WALL_THICKNESS / 2.0
		if piece.get("first", false):
			corners[0] += back
			corners[3] += back
		if piece.get("last", false):
			corners[1] -= back
			corners[2] -= back
	elif not piece.lintel:
		var a: Vector2 = wall.a
		var b: Vector2 = wall.b
		if piece.get("first", false):
			corners[0] = a + wall.miters[0]
			corners[3] = a - wall.miters[0]
		if piece.get("last", false):
			corners[1] = b + wall.miters[1]
			corners[2] = b - wall.miters[1]
	return corners


## Gets ready to make a building: its floor, and with `solid` bodies of its own at that
## height. Whatever is drawn of it by the jobs that follow is raised after them.
func _stand_on(world: WorldMap, id: int, solid: bool) -> void:
	_floor = world.ground.floor_of(id)
	_skirt = 0.0 if world.ground.is_level() else world.ground.drop_along(id) + SKIRT
	if solid:
		_wall_body = _add_body("Walls", WALL_LAYER)
		_panes_body = null
		_blinds_body = null
		_rail_body = null
		_furniture_body = null
	var builders := [_walls, _windows, _glass, _roofs, _ceilings, _floors]
	_jobs.push_front(_raise.bind(builders, builders.map(func(builder: MeshBuilder) -> int: return builder.vertices.size()), _floor))


func _raise(builders: Array, from: Array, height: float) -> void:
	for i in builders.size():
		builders[i].raise(from[i], height)


func _add_building(world: WorldMap, id: int) -> void:
	var plan := world.plan_of(id)
	_stand_on(world, id, true)
	# Big buildings take a while, so their walls are jobs of their own.
	if world.porch_of(id):
		_block_porch(world.porch_of(id))
	for level in plan.levels.size() if plan else int(world.furniture_of(id) != null):
		_jobs.push_front(_add_furniture.bind(world, id, level))
	for job in _wall_jobs(world, id):
		_jobs.push_front(job)
	var outline := world.buildings[id]
	var place_seed := world._place_seed(id)
	var way := RoomFloors.direction_of(outline)
	_add_floor(outline, 0.02, Vector2(0, id), RoomFloors.of("garage" if world.garages.has(id) and plan == null else "hall", place_seed), way)
	_jobs.push_front(_add_ceilings.bind(world, id))
	var floors := world.floors_seen(id)
	if floors > HouseRules.OWN_FLOORS:
		_closed[id] = _add_body("Closed", WALL_LAYER)
		close_off(world, id, [])
		for level in range(HouseRules.OWN_FLOORS, floors, FLOORS_AT_ONCE):
			_jobs.push_front(_add_empty_windows.bind(world, id, level))
	for level in mini(maxi(floors, plan.levels.size() if plan else 1), HouseRules.OWN_FLOORS):
		_jobs.push_front(_add_windows.bind(world, id, level))
		if level > 0 and not world.has_rooms_on(id, level):
			_add_floor(outline, level * HousePlan.FLOOR_HEIGHT, Vector2(level, id), RoomFloors.of("hall", place_seed), way)
	if plan == null:
		return
	for level in plan.levels.size():
		_add_floors(plan, id, level, place_seed, way)
	if not plan.stairs.is_empty() and _rail_body == null:
		# Like fences, they stop people but not bullets.
		_rail_body = _add_body("Rails", WATER_LAYER)
	for flight in plan.stairs.slice(0, HouseRules.OWN_FLOORS):
		_add_stairs(plan, flight, id, RoomFloors.color_of(RoomFloors.Kind.BOARDS, place_seed))


## Its columns stop bullets, and its railings only people.
func _block_porch(porch: Porch) -> void:
	for column in porch.columns:
		_add_blocker(_wall_body, column - porch.along * Porch.COLUMN, column + porch.along * Porch.COLUMN, 0.0, porch.height + porch.columns_high, Porch.COLUMN * 2.0)
	if not porch.rails.is_empty() and _rail_body == null:
		_rail_body = _add_body("Rails", WATER_LAYER)
	for rail in porch.rails:
		_add_blocker(_rail_body, rail[0], rail[1], 0.0, porch.height + Porch.RAIL_HIGH, 0.15)


## Adds some of a floor's walls, starting with the one numbered `from`, and
## leaves the rest for the next job.
func _add_walls(world: WorldMap, id: int, level: int, from: int) -> void:
	var walls := world.walls_on(id, level)
	var windows := world.windows_on(id, level)
	var outside := Decay.outside_of(world, id)
	var outline := outline_on(world, id, level)
	_walls.color = Decay.marked(WallFinishes.paint_of(world._place_seed(id)), Decay.wear_of(world, id))
	for wall in walls.slice(from, from + WALLS_AT_ONCE):
		var start := _walls.vertices.size()
		_add_wall(wall, id, level, windows if wall.has("miters") else [])
		if wall.has("miters"): # an outer one
			var out := WallFinishes.way_out(wall.a, wall.b, outline)
			WallFinishes.finish(_walls, start, world, id, level, wall.a, wall.b, out, outside)
	if from + WALLS_AT_ONCE < walls.size():
		_jobs.push_front(_add_walls.bind(world, id, level, from + WALLS_AT_ONCE))


## The outline of one floor of a building. Upper floors can be smaller.
static func outline_on(world: WorldMap, id: int, level: int) -> PackedVector2Array:
	return world.plan_of(id).upper_outline if level > 0 and world.has_rooms_on(id, level) else world.buildings[id]


## The outside of a floor nobody can get to. Only drawn: there is nothing up
## there to stop.
func _add_shell(world: WorldMap, id: int, level: int) -> void:
	var outside := Decay.outside_of(world, id)
	var outline := outline_on(world, id, level)
	_walls.color = Decay.marked(WallFinishes.paint_of(world._place_seed(id)), Decay.wear_of(world, id))
	for wall in world.shell_on(id, level):
		var start := _walls.vertices.size()
		for piece in wall_pieces(wall):
			_walls.add_block(_drawn_corners(wall, piece), _wall_foot(level), level * HousePlan.FLOOR_HEIGHT + WALL_HEIGHT, Vector2(level, id), Vector2.ZERO,
					piece.get("first", false), piece.get("last", false))
		var out := WallFinishes.way_out(wall.a, wall.b, outline)
		WallFinishes.finish(_walls, start, world, id, level, wall.a, wall.b, out, outside)


## The outside of the floors past HouseRules.OWN_FLOORS, while nobody is up there: one flat
## piece for each wall, however many floors it covers. It is cut only where a neighbour's
## roof is, as the part below that is covered (see WallFinishes.finish()).
func _add_empty_walls(world: WorldMap, id: int) -> void:
	var outside := Decay.outside_of(world, id)
	var outline := outline_on(world, id, HouseRules.OWN_FLOORS)
	var floors := world.floors_seen(id)
	_walls.color = Decay.marked(WallFinishes.paint_of(world._place_seed(id)), Decay.wear_of(world, id))
	for wall in world.shell_on(id, HouseRules.OWN_FLOORS):
		var out := WallFinishes.way_out(wall.a, wall.b, outline)
		# The miters reach to the left of the way from a to b.
		var side := signf((wall.b - wall.a).orthogonal().dot(out))
		var a: Vector2 = wall.a + wall.miters[0] * side
		var b: Vector2 = wall.b + wall.miters[1] * side
		if side < 0.0:
			var other := a
			a = b
			b = other
		var cuts: Array[int] = [HouseRules.OWN_FLOORS, floors]
		for near in world.buildings_near(Rect2(wall.a, Vector2.ZERO).expand(wall.b).grow(WALL_THICKNESS * 2.0)):
			var high := world.floors_seen(near)
			if near != id and high > HouseRules.OWN_FLOORS and high < floors and not cuts.has(high):
				cuts.append(high)
		cuts.sort()
		for i in cuts.size() - 1:
			var bottom := _wall_foot(cuts[i])
			var top := (cuts[i + 1] - 1) * HousePlan.FLOOR_HEIGHT + WALL_HEIGHT
			var start := _walls.vertices.size()
			_walls.add_quad(Vector3(a.x, bottom, a.y), Vector3(b.x, bottom, b.y), Vector3(b.x, top, b.y), Vector3(a.x, top, a.y),
					Vector3(out.x, 0.0, out.y), Vector2(cuts[i] + EMPTY, id), Vector2.ZERO)
			WallFinishes.finish(_walls, start, world, id, cuts[i], wall.a, wall.b, out, outside)


## The stone round the windows of a few of those floors, from `from` up.
func _add_empty_trim(world: WorldMap, id: int, from: int) -> void:
	for level in range(from, mini(from + FLOORS_AT_ONCE, world.floors_seen(id))):
		WallTrim.draw_empty(world, id, level, _walls)


func _add_empty_windows(world: WorldMap, id: int, from: int) -> void:
	for level in range(from, mini(from + FLOORS_AT_ONCE, world.floors_seen(id))):
		Windows.draw_flat(_windows, world.windows_on(id, level), id, level)


## Makes the walls of the floors past HouseRules.OWN_FLOORS solid, apart from those in
## `open`, which have been built and bring their own. So nobody can step out of a floor that
## is not there yet, and a shot from one tower does not pass through the next.
func close_off(world: WorldMap, id: int, open: Array) -> void:
	var body: StaticBody3D = _closed.get(id)
	if body == null:
		return
	for shape in body.get_children():
		shape.free()
	var from := -1
	for level in range(HouseRules.OWN_FLOORS, world.floors_seen(id) + 1):
		var shut := level < world.floors_seen(id) and not open.has(level)
		if shut and from < 0:
			from = level
		elif not shut and from >= 0:
			for wall in world.shell_on(id, from):
				_add_blocker(body, wall.a, wall.b, _wall_foot(from), (level - 1) * HousePlan.FLOOR_HEIGHT + WALL_HEIGHT, WALL_THICKNESS)
			from = -1


## One floor's windows. The holes for the open ones are left by _add_wall().
func _add_windows(world: WorldMap, id: int, level: int) -> void:
	Windows.draw(_windows, _glass, world.windows_on(id, level), id, level)


func _add_roof(world: WorldMap, id: int) -> void:
	var roof := RoofMaker.new(world, id)
	roof.draw(_roofs, _walls)
	var outside := Decay.outside_of(world, id)
	Steeple.draw(world, id, _walls, roof, outside)
	Frontage.draw(world, id, _walls, roof, outside)
	WallTrim.draw(world, id, _walls, roof)
	HouseTrim.draw(world, id, _walls, roof)
	Decay.draw(world, id, _walls, outside)
	var look := world.look_of(id)
	for field: String in ["canopies", "pavilions"]:
		for ring: Array in look.get(field, []):
			Shelter.draw(_walls, PackedVector2Array(ring.map(world._lon_lat)), field == "pavilions", Vector2(0, id))
	if world.porch_of(id):
		world.porch_of(id).draw(_walls, _roofs, roof, outside)


## What the player sees over them in first person: one ceiling for each floor they can
## be on, with a hole over the stairs. Rooms beside a high one have a lower one of their own.
func _add_ceilings(world: WorldMap, id: int) -> void:
	var plan := world.plan_of(id)
	for level in plan.levels.size() if plan else 1:
		_add_ceilings_on(world, id, level)


func _add_ceilings_on(world: WorldMap, id: int, level: int) -> void:
	var plan := world.plan_of(id)
	_ceilings.color = CEILING_COLOR
	var pieces: Array[PackedVector2Array] = [plan.upper_outline if level > 0 else world.buildings[id]]
	var flight := plan.flight_from(level) if plan else {}
	if not flight.is_empty():
		pieces = WorldMap._cut_out(pieces, HousePlan.stairs_outline(flight))
	var high := world.wall_height(id) if level == 0 else WALL_HEIGHT
	for piece in pieces:
		_add_ceiling(piece, level * HousePlan.FLOOR_HEIGHT + high, Vector2(level, id))
	if plan and high > WALL_HEIGHT:
		for room: Dictionary in plan.levels[level].rooms:
			for part: PackedVector2Array in room.parts if not world.is_main_room(id, room.type) else []:
				_add_ceiling(part, WALL_HEIGHT, Vector2(level, id))


func _add_ceiling(piece: PackedVector2Array, height: float, uv: Vector2) -> void:
	_ceilings.add_flat(piece, height - 0.01, uv, Vector2(RoomFloors.Kind.PLASTER, 0.0))


## Where a floor's walls start. Upper ones reach a little below the top of the
## ones they stand on, or specks of the dark inside show along the joint.
static func _wall_foot(level: int) -> float:
	return (level - 1) * HousePlan.FLOOR_HEIGHT + WALL_HEIGHT - 0.1 if level > 0 else 0.0


## One floor's furniture, only as what is bumped into. Town draws it once the player
## comes in, since the roof hides it until then.
func _add_furniture(world: WorldMap, id: int, level: int) -> void:
	var furniture := world.furniture_of(id, level)
	for solid: Dictionary in furniture.levels[level].solids:
		if _furniture_body == null:
			# Like street objects, it stops people but not bullets.
			_furniture_body = _add_body("Furniture", WATER_LAYER)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(solid.half.x * 2.0, solid.height, solid.half.y * 2.0)
		shape.shape = box
		shape.position = Vector3(solid.at.x, level * HousePlan.FLOOR_HEIGHT + solid.height / 2.0, solid.at.y)
		shape.rotation.y = solid.turn
		_furniture_body.add_child(shape)


## Each mesh is a job of its own, as they are big.
func _finish_buildings(materials: Dictionary) -> void:
	for part: Array in [["Walls", _walls, materials.walls, true], ["Windows", _windows, materials.windows, false], ["Glass", _glass, materials.glass, false],
			["Roofs", _roofs, materials.roofs, true], ["Floors", _floors, materials.floors, false],
			[CEILINGS, _ceilings, materials.floors, false]]:
		_jobs.push_front(_finish_mesh.bindv(part))
	_walls = null
	_windows = null
	_glass = null
	_roofs = null
	_ceilings = null
	_floors = null
	_floor = 0.0
	_skirt = 0.0


func _finish_mesh(called: String, builder: MeshBuilder, material: Material, shadows: bool) -> void:
	var made := _add_mesh(called, builder.commit(), material, shadows)
	if called == "Walls":
		_drawn_walls = made
	if made and called == CEILINGS:
		made.add_to_group(CEILINGS)
		made.hide()


func _add_body(body_name: String, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = layer
	body.collision_mask = 0
	body.position.y = _floor
	add_child(body)
	return body


## One wall of a building, drawn and solid. Its number and floor go in the UVs,
## for houses/building_walls.gdshader.
func _add_wall(wall: Dictionary, id: int, level: int, windows: Array = []) -> void:
	var base := level * HousePlan.FLOOR_HEIGHT
	var foot := _wall_foot(level)
	var door_top: float = base + wall.get("door_top", DOOR_TOP)
	if level > 0 and not wall.has("miters"):
		# An inner one would show as a beam below the ceiling of the room under it.
		foot = (level - 1) * HousePlan.FLOOR_HEIGHT + WALL_HEIGHT - 0.005
	elif level == 0 and wall.has("miters"):
		# An outer one goes down to the ground, which can lie below the floor.
		foot = -_skirt
	for piece in wall_pieces(wall):
		var p: Vector2 = piece.a
		var q: Vector2 = piece.b
		var bottom: float = base + piece.bottom if piece.lintel else foot
		var top: float = base + piece.top
		if piece.has("shut"):
			var side := (q - p).normalized().orthogonal() * SHUT_DOOR_THICKNESS / 2.0
			_walls.add_block([p + side, q + side, q - side, p - side], bottom, top, Vector2(level, id), Vector2(wall.garage, 0.0), true, true)
			_add_blocker(_wall_body, p, q, bottom, top, WALL_THICKNESS)
			continue
		var corners := _drawn_corners(wall, piece)
		var first: bool = piece.get("first", false)
		var last: bool = piece.get("last", false)
		var holes := Windows.holes_in(windows, p, q, level) if not piece.lintel else []
		if not holes.is_empty():
			var ends := Vector2(foot, foot)
			if first != last:
				ends[0 if last else 1] = door_top
			_walls.add_pierced(corners, bottom, top, holes, ends, Vector2(level, id), Vector2.ZERO)
			for hole: Dictionary in holes:
				Windows.fill_corners(_walls, hole, Vector2(level, id))
				for corner in Windows.corners_of(hole):
					var shape := CollisionShape3D.new()
					shape.shape = corner
					_wall_body.add_child(shape)
			_block_around(holes, p, q, bottom, top)
			continue
		if piece.lintel:
			_walls.add_block(corners, bottom, top, Vector2(level, id), Vector2.ZERO, true, true)
			if foot < 0.0:
				# The doorstep, down to the ground like the wall beside it.
				_walls.add_block(corners, foot, 0.0, Vector2(level, id), Vector2.ZERO, true, true)
		elif first != last:
			_walls.add_door_side(corners, bottom, door_top, top, Vector2(level, id), Vector2.ZERO, last, wall.has("miters"))
		else:
			_walls.add_block(corners, bottom, top, Vector2(level, id), Vector2.ZERO, wall.has("miters"), wall.has("miters"))
		if not piece.lintel:
			_add_blocker(_wall_body, p, q, bottom, top, WALL_THICKNESS)


## Makes a wall with windows solid: whole below and above them, and in between only
## beside them. What stops people there runs along all of it, as one piece.
func _block_around(holes: Array, p: Vector2, q: Vector2, bottom: float, top: float) -> void:
	var low: float = holes.map(func(hole: Dictionary) -> float: return hole.bottom).min()
	var high: float = holes.map(func(hole: Dictionary) -> float: return hole.top).max()
	_add_blocker(_wall_body, p, q, bottom, low, WALL_THICKNESS)
	_add_blocker(_wall_body, p, q, high, top, WALL_THICKNESS)
	var from := p
	for hole: Dictionary in holes:
		_add_blocker(_wall_body, from, hole.a, low, high, WALL_THICKNESS)
		if hole.bottom > low:
			_add_blocker(_wall_body, hole.a, hole.b, low, hole.bottom, WALL_THICKNESS)
		if hole.top < high:
			_add_blocker(_wall_body, hole.a, hole.b, hole.top, high, WALL_THICKNESS)
		if hole.opaque:
			if _blinds_body == null:
				_blinds_body = _add_body("Blinds", BLINDS_LAYER)
			_add_blocker(_blinds_body, hole.a, hole.b, hole.bottom, hole.top, PANE_THICKNESS)
		from = hole.b
	_add_blocker(_wall_body, from, q, low, high, WALL_THICKNESS)
	if _panes_body == null:
		_panes_body = _add_body("Panes", WATER_LAYER | PANE_LAYER)
	_add_blocker(_panes_body, p, q, low, high, WALL_THICKNESS)


static func _add_blocker(body: StaticBody3D, p: Vector2, q: Vector2, bottom: float, top: float, thickness: float) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(p.distance_to(q), top - bottom, thickness)
	shape.shape = box
	var centre := (p + q) / 2.0
	shape.position = Vector3(centre.x, (top + bottom) / 2.0, centre.y)
	shape.rotation.y = -(q - p).angle()
	body.add_child(shape)


## Room floors in their colours, and under upper ones a plain floor for the
## landings, which belong to no room. UV holds the floor and the building's number,
## for houses/building_floor.gdshader, and UV2 what the floor is made of and which way
## that lies.
func _add_floors(plan: HousePlan, id: int, level: int, place_seed: int, way: float) -> void:
	var height := level * HousePlan.FLOOR_HEIGHT
	var uv := Vector2(level, id)
	var from := _floors.vertices.size()
	for room: Dictionary in plan.on_floor(level).rooms:
		if room.type == "stairs":
			continue
		var made := RoomFloors.of(room.type, place_seed)
		for part: PackedVector2Array in room.parts:
			_add_floor(part, height + 0.03, uv, made, way)
	if level == 0:
		return
	# Zombies do not see through _floors.
	var slab := ConcavePolygonShape3D.new()
	slab.backface_collision = true
	slab.set_faces(_floors.vertices.slice(from))
	var shape := CollisionShape3D.new()
	shape.shape = slab
	_add_body("Slab", Zombie.WALL_MASK).add_child(shape)
	var landing: Array[PackedVector2Array] = [plan.upper_outline]
	var below := plan.flight_from(level - 1)
	if not below.is_empty():
		landing = WorldMap._cut_out(landing, HousePlan.stairs_outline(below))
	for piece in landing:
		_add_floor(piece, height - 0.08, uv, RoomFloors.of("hall", place_seed), way)


func _add_floor(outline: PackedVector2Array, height: float, uv: Vector2, made: Dictionary, way: float) -> void:
	_floors.color = made.color
	_floors.add_flat(outline, height, uv, Vector2(made.kind, way))


## A flight of stairs: solid steps, a banister, and a railing around the
## opening on the floor above.
func _add_stairs(plan: HousePlan, flight: Dictionary, id: int, color: Color) -> void:
	var base: float = flight.level * HousePlan.FLOOR_HEIGHT
	var above := base + HousePlan.FLOOR_HEIGHT
	var middle: Vector2 = (flight.foot_a + flight.foot_b) / 2.0
	var run: Vector2 = flight.run
	var width: float = flight.foot_a.distance_to(flight.foot_b)
	var uv := Vector2(flight.level, id)
	# The boards of a step lie across the flight.
	var made := Vector2(RoomFloors.Kind.BOARDS, fposmod(run.orthogonal().angle(), PI))
	for i in STEPS:
		var top := base + (i + 0.5) / STEPS * HousePlan.FLOOR_HEIGHT
		var from := float(i) / STEPS
		var to := float(i + 1) / STEPS
		_floors.color = color.darkened(0.14).lightened(0.06 * (i % 2) + 0.012 * i)
		_floors.add_box(middle + run * from, middle + run * to, base, top, width, uv, made)
		_floors.color = RAIL_COLOR
		_floors.add_box(flight.rail_a + run * from, flight.rail_a + run * to, top, top + RAIL_HEIGHT, RAIL_THICKNESS, uv, made)
	_add_blocker(_rail_body, flight.rail_a, flight.rail_b, base, above + 1.0, 0.2)
	var upper := Vector2(flight.level + 1, id)
	_floors.add_box(flight.rail_a, flight.rail_b, above, above + RAIL_HEIGHT, RAIL_THICKNESS, upper, made)
	if plan.flight_from(flight.level + 1).is_empty():
		_floors.add_box(flight.foot_a, flight.foot_b, above, above + RAIL_HEIGHT, RAIL_THICKNESS, upper, made)
		_add_blocker(_rail_body, flight.foot_a, flight.foot_b, above, above + 1.0, 0.2)
	if flight.level == 0:
		# The high end cannot be walked into from below. On other floors that is
		# where the flight from below arrives.
		_add_blocker(_rail_body, flight.foot_a + run, flight.foot_b + run, base, above - 0.4, 0.2)


func _add_roads(world: WorldMap, materials: Dictionary) -> void:
	var roads := MeshBuilder.new()
	var paths := MeshBuilder.new()
	for road: Dictionary in world.roads_in(chunk):
		if road.made in ["driveway", "walkway", "porch"]:
			continue # drawn below, as its shape is more than a strip
		if road.slabs:
			continue # drawn by _add_sidewalks()
		var target := paths if road.footpath else roads
		# A street's edge lies under its curb, and is even. Others fray into the grass.
		var curbed: bool = not road.footpath and road.width >= WorldMap.ROAD_WIDTHS.minor * WorldMap.SCALE
		target.add_strip(road.points, road.width / 2.0, 0.0, curbed)
	world.ground.drape(roads, 0, false, true)
	world.ground.drape(paths, 0, false, true)
	var road_mesh := _add_mesh("Roads", roads.commit(), materials.asphalt, false)
	var path_mesh := _add_mesh("Footpaths", paths.commit(), materials.paving, false)
	if road_mesh:
		road_mesh.position.y = 0.012
	if path_mesh:
		path_mesh.position.y = 0.006
	_add_driveways(world, materials)
	_add_walkways(world, materials)


## The bridges, as far as they are in this chunk (see BridgeMaker).
func _add_bridges(world: WorldMap, materials: Dictionary) -> void:
	if world.bridges.in_chunk(chunk).is_empty():
		return
	var maker := BridgeMaker.new()
	maker.build(world, chunk)
	_fade(_add_mesh("Bridges", maker.builder.commit(), materials.bridges, true))
	for part: Array in [["Decks", GROUND_LAYER, maker.decks], ["Piers", WALL_LAYER, maker.walls]]:
		if (part[2] as PackedVector3Array).is_empty():
			continue
		var shape := CollisionShape3D.new()
		var surface := ConcavePolygonShape3D.new()
		surface.backface_collision = true
		surface.set_faces(part[2])
		shape.shape = surface
		_add_body(part[0], part[1]).add_child(shape)
	if not maker.rails.is_empty():
		var body := _add_body("BridgeRails", WATER_LAYER)
		for rail: Array in maker.rails:
			_add_blocker(body, rail[0], rail[1], rail[2], rail[3], 0.2)


## Slabs whose middle is in this chunk. No two overlap, so all lie at one height.
func _add_sidewalks(world: WorldMap, materials: Dictionary) -> void:
	var builder := MeshBuilder.new()
	for piece: Dictionary in world.slabs_in(chunk):
		SidewalkSlabs.draw(builder, piece)
	world.ground.drape(builder, 0, false, true)
	var mesh := _add_mesh("Sidewalks", builder.commit(), materials.sidewalk, false)
	if mesh:
		mesh.position.y = 0.008


func _add_curbs(world: WorldMap, materials: Dictionary) -> void:
	var curbs := MeshBuilder.new()
	for curb in world.curbs_in(chunk):
		CurbMaker.build(curbs, curb)
	world.ground.drape(curbs, 0, false, true)
	_add_mesh("Curbs", curbs.commit(), materials.curb, false)


## The part of each made-up driveway that is in this chunk. They lie under roads
## and sidewalks, so a sidewalk runs on across them.
func _add_driveways(world: WorldMap, materials: Dictionary) -> void:
	var box := WorldMap._rect_polygon(WorldMap.chunk_rect(chunk))
	var asphalt := MeshBuilder.new()
	var concrete := MeshBuilder.new()
	for driveway: Dictionary in world.driveways_in(chunk):
		for piece in Geometry2D.intersect_polygons(driveway.outline, box):
			if driveway.paved == "asphalt":
				# So far from its sides, by its UV, that the edges stay straight.
				var uvs := PackedVector2Array()
				uvs.resize(piece.size())
				uvs.fill(Vector2(0, 100))
				asphalt.add_flat_textured(piece, 0.0, uvs, uvs)
			else:
				_add_slabs(concrete, driveway, piece)
	for yard in _own_yards(world):
		if not yard.patio.is_empty() and not yard.patio.porch:
			YardArt.add_slabs(concrete, yard.patio)
	var lots := MeshBuilder.new()
	for lot in world.lots_in(chunk):
		for piece in Geometry2D.intersect_polygons(lot.outline, box):
			var uvs := PackedVector2Array()
			uvs.resize(piece.size())
			uvs.fill(Vector2(0, 100))
			lots.add_flat_textured(piece, 0.0, uvs, uvs)
	world.ground.drape(lots)
	var lots_mesh := _add_mesh("Lots", lots.commit(), materials.asphalt, false)
	if lots_mesh:
		lots_mesh.position.y = 0.004 # under driveways and walkways
	world.ground.drape(asphalt)
	world.ground.drape(concrete)
	for mesh: MeshInstance3D in [_add_mesh("AsphaltDriveways", asphalt.commit(), materials.asphalt, false),
			_add_mesh("ConcreteDriveways", concrete.commit(), materials.driveway, false)]:
		if mesh:
			mesh.position.y = 0.005


## Walkways to buildings, of concrete slabs. They lie under sidewalks and streets.
func _add_walkways(world: WorldMap, materials: Dictionary) -> void:
	var box := WorldMap._rect_polygon(WorldMap.chunk_rect(chunk))
	var builder := MeshBuilder.new()
	for walkway: Dictionary in world.walkways_in(chunk):
		for piece in Geometry2D.intersect_polygons(walkway.outline, box):
			_add_slabs(builder, walkway, piece, maxi(1, roundi(walkway.width / SidewalkMaker.WIDTH)))
	world.ground.drape(builder)
	var mesh := _add_mesh("Walkways", builder.commit(), materials.driveway, false)
	if mesh:
		mesh.position.y = 0.006


## The backyards whose middle is in this chunk, which draws all of each but its fence.
func _own_yards(world: WorldMap) -> Array:
	return world.backyards_in(chunk).filter(func(yard: Dictionary) -> bool: return WorldMap.chunk_of(yard.bounds.get_center()) == chunk)


## Fences, porches and pools. The slabs of patios are drawn along with
## driveways, tables and garden beds along with street objects, and colliders come
## with other fences and water.
func _add_yards(world: WorldMap, materials: Dictionary) -> void:
	var builder := MeshBuilder.new()
	for fence: Dictionary in world.fences_of(chunk):
		if YardArt.POSTS.has(fence.kind):
			YardArt.add_fence(builder, fence)
	var pools := []
	for yard in _own_yards(world):
		if not yard.patio.is_empty() and yard.patio.porch:
			YardArt.add_boards(builder, yard.patio)
	world.ground.drape(builder)
	for yard in _own_yards(world):
		if not yard.pool.is_empty():
			# Water is level, and so is the stone around it.
			var from := builder.vertices.size()
			YardArt.add_rim(builder, yard.pool)
			Terrain.lift(builder, from, world.ground.at(yard.pool.middle))
			pools.append(yard.pool)
	_fade(_add_mesh("Yards", builder.commit(), materials.yards, true))
	_add_mesh("Pools", YardArt.water_of(pools, world.ground), materials.pools, false)


## A piece of a driveway in square slabs that run with it, one or two side by
## side. The wider part at the kerb is cut from the next slabs over.
static func _add_slabs(builder: MeshBuilder, driveway: Dictionary, piece: PackedVector2Array, count := 2 if driveway.width > DrivewayMaker.WIDTH * 1.4 else 1) -> void:
	var start: Vector2 = driveway.points[0]
	var out: Vector2 = driveway.out
	var across := out.orthogonal()
	var half: float = driveway.width / count / 2.0
	for i in range(-1, count + 1):
		var middle: Vector2 = start + across * ((i * 2 + 1) * half - driveway.width / 2.0)
		var row := _box_outline(middle - out, middle + out * (DrivewayMaker.LONGEST + 20.0), half * 2.0)
		for part in Geometry2D.intersect_polygons(piece, row):
			var uvs := PackedVector2Array()
			var uv2s := PackedVector2Array()
			for point in part:
				uvs.append(Vector2((point - middle).dot(across) / half, half))
				uv2s.append(Vector2((point - start).dot(out), driveway.tag + i))
			builder.add_flat_textured(part, 0.0, uvs, uv2s)


## The ground itself: grass that lies under everything, and what stops bullets and sight.
func _add_ground(world: WorldMap, materials: Dictionary) -> void:
	if world.ground.is_level():
		return # Town's one big square is the ground, and falling bodies bring a floor
	# Water is cut out of the ground, and has banks and a bed of its own.
	var faces := world.waters.cut_ground(chunk, world.ground.faces_of(chunk))
	_water = world.waters.build(chunk)
	var builder := MeshBuilder.new()
	for i in range(0, faces.size(), 3):
		var normal := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).normalized()
		builder.add_triangle(faces[i], faces[i + 1], faces[i + 2], normal, Vector2.ZERO, Vector2.ZERO)
	_add_mesh("Ground", builder.commit(), materials.ground, false)
	var shape := CollisionShape3D.new()
	var surface := ConcavePolygonShape3D.new()
	surface.backface_collision = true
	faces.append_array(_water.faces)
	surface.set_faces(faces)
	shape.shape = surface
	_add_body("Ground", GROUND_LAYER).add_child(shape)


## Grass, parks and woods as patches of ground, and water, which blocks the way.
func _add_land(world: WorldMap, materials: Dictionary) -> void:
	var land := MeshBuilder.new()
	var order := ["grass", "park", "wood"]
	for area: Dictionary in world.areas_in(chunk):
		if WorldMap.HIDDEN_AREAS.has(area.kind) or area.kind == "water":
			continue
		land.color = WorldMap.AREA_COLORS[area.kind]
		# A lawn or a wood that reaches over water would lie on it like a lid.
		for piece in world.waters.dry_land(chunk, area.polygon):
			land.add_flat(piece, 0.001 * (order.find(area.kind) + 1), Vector2.ZERO, Vector2.ZERO)
	world.ground.drape(land)
	var land_mesh := _add_mesh("Land", land.commit(), materials.land, false)
	if land_mesh:
		land_mesh.position.y = 0.001
	if _water.is_empty():
		_water = world.waters.build(chunk)
	var water_mesh := _add_mesh("Water", (_water.water as MeshBuilder).commit(), materials.water, false)
	if water_mesh and not world.waters.sunk():
		water_mesh.position.y = 0.005
	_add_mesh("Banks", (_water.banks as MeshBuilder).commit(), materials.land, false)
	var blocked := world.water_in(chunk)
	if blocked.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "WaterEdge"
	body.collision_layer = WATER_LAYER
	body.collision_mask = 0
	add_child(body)
	for piece in blocked:
		var shape := CollisionPolygon3D.new()
		shape.polygon = piece
		var span := _span_under(world, piece)
		shape.depth = 3.0 + span.y - span.x
		# Its outline lies on the ground, standing 3 m tall.
		shape.rotation.x = PI / 2.0
		shape.position.y = 1.5 + (span.x + span.y) / 2.0
		body.add_child(shape)


## The lowest and highest ground under the corners of a shape.
static func _span_under(world: WorldMap, points: PackedVector2Array) -> Vector2:
	var span := Vector2(INF, -INF)
	for point in points:
		var height := world.ground.at(point)
		span = Vector2(minf(span.x, height), maxf(span.y, height))
	return span


## Trees, grown from their seeds (see TreeKit): a trunk to hide behind, and leaves.
func _add_trees(world: WorldMap, materials: Dictionary) -> void:
	var trees := world.trees_in(chunk)
	var grove := world.take_tree_meshes(chunk)
	_add_mesh("Trunks", grove.wood.commit(), materials.trunk, true)
	_add_mesh("Leaves", grove.leaves.commit(), materials.foliage, false)
	var shade := _add_mesh("LeafShadows", grove.shade.commit(), materials.leaf_shade, true)
	if shade:
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_fade(_add_mesh("Bushes", _plants.leaves.commit(), materials.crown, true))
	if trees.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "Trees"
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	add_child(body)
	var cylinder := CylinderShape3D.new()
	cylinder.radius = WorldMap.TRUNK_RADIUS
	cylinder.height = 3.0
	for tree: Dictionary in trees:
		var at: Vector2 = tree.at
		var shape := CollisionShape3D.new()
		shape.shape = cylinder
		shape.position = Vector3(at.x, 1.5 + world.ground.at(at), at.y)
		body.add_child(shape)


## Tufts of grass and flowers. Too small for their shadows to be worth drawing.
func _add_plants(materials: Dictionary) -> void:
	_fade(_add_mesh("Plants", _plants.pictures.commit(), materials.plants, false))
	bushes = _plants.bushes
	_plants = null


## Traffic lights, benches and so on, crosswalks and lane lines. Like fences, the objects
## stop people but not bullets.
func _add_street_objects(world: WorldMap, materials: Dictionary) -> void:
	var paint := MeshBuilder.new()
	for crossing: Dictionary in world.crossings_in(chunk):
		StreetObjects.paint_crossing(paint, crossing)
	for line in world.lot_lines_in(chunk):
		StreetObjects._paint_line(paint, line[0], line[1], Grounds.LINE)
	for line: Dictionary in world.lane_lines_in(chunk):
		# A little lower, for a crosswalk of the next tile that no line stopped for.
		LaneLines.paint(paint, line, -0.002)
	world.ground.drape(paint, 0, false, true)
	var paint_mesh := _add_mesh("RoadPaint", paint.commit(), materials.road_paint, false)
	if paint_mesh:
		paint_mesh.position.y = 0.016
	var objects := world.objects_in(chunk)
	if objects.is_empty():
		return
	# Power poles are in the far view before the chunk is built, so they are there at once.
	var is_pole := func(object: Dictionary) -> bool: return object.kind.begins_with("PowerPole")
	_add_mesh("PowerPoles", StreetObjects.mesh_of(objects.filter(is_pole), world.ground), materials.street_objects, true)
	_fade(_add_mesh("StreetObjects", StreetObjects.mesh_of(objects.filter(func(object: Dictionary) -> bool: return not is_pole.call(object)), world.ground), materials.street_objects, true))
	var body := StaticBody3D.new()
	body.name = "StreetObjectShapes"
	body.collision_layer = WATER_LAYER
	body.collision_mask = 0
	add_child(body)
	for object: Dictionary in objects:
		StreetObjects.add_solids(body, object, world.ground.under(object.at))


## Too thin for their shadows to be worth drawing.
func _add_cables(world: WorldMap, materials: Dictionary) -> void:
	var builder := MeshBuilder.new()
	for cable in world.cables_in(chunk):
		PowerLines.draw(builder, cable[0], cable[1], world.ground)
	_add_mesh("Cables", builder.commit(), materials.cables, false)


## Broken-down cars. They stop people and bullets, but zombies see over them.
func _add_cars(world: WorldMap, materials: Dictionary) -> void:
	var cars := world.cars_in(chunk)
	if cars.is_empty():
		return
	_fade(_add_mesh("Cars", Cars.mesh_of(cars, world.ground, world.searched, world.run_seed), materials.cars, true))
	var body := _add_body("CarShapes", 1)
	for car: Dictionary in cars:
		Cars.add_solids(body, car, world.ground.under(car.at))


## Someone searched one of the cars.
func redraw_cars(world: WorldMap) -> void:
	if has_node(^"Cars"):
		get_node(^"Cars").mesh = Cars.mesh_of(world.cars_in(chunk), world.ground, world.searched, world.run_seed)


const FENCE_COLORS := { "fence": Color("8a6a46"), "wall": Color("8b857b"), "hedge": Color("3f5e2f"),
	"privacy": Color("8a6a46"), "picket": Color("c4c2b8"), "chain": Color("80878b"), "screen": Color("2b2d30"), "railing": Color("8a6a46") }


## Fences, walls and hedges: they stop people, but not bullets, like water.
func _add_fences(world: WorldMap) -> void:
	var fences := world.fences_of(chunk)
	if fences.is_empty():
		return
	var boxes := MeshBuilder.new()
	var body := StaticBody3D.new()
	body.name = "Fences"
	body.collision_layer = WATER_LAYER
	body.collision_mask = 0
	add_child(body)
	for fence: Dictionary in fences:
		var shape_of: Array = WorldMap.FENCE_SHAPES[fence.kind]
		var height: float = shape_of[0]
		var thickness: float = shape_of[1]
		boxes.color = FENCE_COLORS[fence.kind] # all but walls and hedges are drawn by _add_yards()
		var points: PackedVector2Array = fence.points
		for i in range(1, points.size()):
			var a := points[i - 1]
			var b := points[i]
			if a.distance_to(b) < 0.05:
				continue
			if not YardArt.POSTS.has(fence.kind):
				boxes.add_box(a, b, 0.0, height, thickness, Vector2.ZERO, Vector2.ZERO)
			# On a slope it is taller, to stand as high as the fence does at both ends.
			var span := _span_under(world, PackedVector2Array([a, b]))
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(a.distance_to(b), height + span.y - span.x, maxf(thickness, 0.15))
			shape.shape = box
			var centre := (a + b) / 2.0
			shape.position = Vector3(centre.x, (span.x + span.y + height) / 2.0, centre.y)
			shape.rotation.y = -(b - a).angle()
			body.add_child(shape)
	world.ground.drape(boxes)
	_fade(_add_mesh("Fences", boxes.commit(), painted(), true))


static func _add_strip(builder: MeshBuilder, points: PackedVector2Array, half_width: float, height: float) -> void:
	for i in points.size():
		builder.add_flat(_circle(points[i], half_width), height, Vector2.ZERO, Vector2.ZERO)
		if i > 0:
			var side := (points[i] - points[i - 1]).orthogonal().normalized() * half_width
			builder.add_flat(PackedVector2Array([points[i - 1] - side, points[i] - side, points[i] + side, points[i - 1] + side]), height, Vector2.ZERO, Vector2.ZERO)


func _add_crates(world: WorldMap) -> void:
	var boxes := MeshBuilder.new()
	var body: StaticBody3D = null
	for crate in world.crates_near(WorldMap.chunk_rect(chunk)):
		var rect: Rect2 = crate.rect
		if WorldMap.chunk_of(rect.get_center()) != chunk:
			continue
		if body == null:
			body = StaticBody3D.new()
			body.name = "Crates"
			add_child(body)
		var middle := rect.get_center()
		var height: float = crate.height
		boxes.color = crate.color
		# A box is a wall as thick as the crate is deep.
		var from := boxes.vertices.size()
		boxes.add_box(Vector2(rect.position.x, middle.y), Vector2(rect.end.x, middle.y), 0.0, height, rect.size.y, Vector2.ZERO, Vector2.ZERO)
		var under := world.ground.under(middle)
		Terrain.lift(boxes, from, under)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(rect.size.x, height, rect.size.y)
		shape.shape = box
		shape.position = Vector3(middle.x, height / 2.0 + under, middle.y)
		body.add_child(shape)
	_fade(_add_mesh("Crates", boxes.commit(), painted(), true))


## The material of plain boxes, which bring their own colors.
static func painted() -> ShaderMaterial:
	if not _painted:
		_painted = ShaderMaterial.new()
		_painted.shader = PAINTED_SHADER
	return _painted


## Notes a mesh as one of the small things that fade_in() brings in gradually. The far
## view has none of them, so each would be there from one frame to the next.
func _fade(mesh: MeshInstance3D) -> void:
	if mesh:
		_fading.append(mesh)


## Has its small things come in over FADE_IN seconds, and not all at once. For a chunk
## that is built where the player can see it.
func fade_in() -> void:
	_shown = 0.0
	_tell_shown()
	set_process(true)


func _process(delta: float) -> void:
	_shown = minf(_shown + delta / FADE_IN, 1.0)
	_tell_shown()
	if _shown >= 1.0:
		set_process(false)


func _tell_shown() -> void:
	for mesh in _fading:
		mesh.set_instance_shader_parameter("faded_in", _shown)


static func _nav_places() -> Array[Vector2i]:
	var places: Array[Vector2i] = []
	for x in NAV_PARTS:
		for y in NAV_PARTS:
			places.append(Vector2i(x, y))
	return places


## Bakes one part of the ground's navmesh, for _add_navigation() to put together.
func _bake_part(world: WorldMap, part: Vector2i) -> void:
	var size := WorldMap.CHUNK_SIZE / NAV_PARTS
	var rect := Rect2(WorldMap.chunk_rect(chunk).position + Vector2(part) * size, Vector2.ONE * size)
	# The bake leaves out a border inside its rectangle, so grow it by that much.
	var bake_rect := rect.grow(NAV_BORDER)
	var area := bake_rect.grow(AGENT_RADIUS * 2.0).intersection(world.limits)
	if not area.has_area():
		return
	var source := NavigationMeshSourceGeometryData2D.new()
	source.add_traversable_outline(WorldMap._rect_polygon(area))
	var near := area.grow(1.0)
	for id in world.buildings_near(near):
		_block_walls(source, world.walls_on(id, 0))
		var plan := world.plan_of(id)
		if plan:
			# They are all in one place, however many floors there are.
			for flight in plan.flights_at(1):
				source.add_obstruction_outline(_stairs_obstacle(flight))
		if world.furniture_of(id):
			_block_furniture(source, world.furniture_of(id), 0)
	for crate in world.crates_near(near):
		source.add_obstruction_outline(WorldMap._rect_polygon(crate.rect))
	for at in WorldMap.chunks_in(near):
		for piece in world.water_in(at):
			source.add_obstruction_outline(piece)
	for fence: Dictionary in world.fences_near(near):
		var points: PackedVector2Array = fence.points
		for i in range(1, points.size()):
			if points[i - 1].distance_to(points[i]) > 0.05:
				source.add_obstruction_outline(_box_outline(points[i - 1], points[i], maxf(WorldMap.FENCE_SHAPES[fence.kind][1], 0.15)))
	# The sides of a bridge, where they come down to the ground.
	for side: Array in BridgeMaker.barriers_near(world, near):
		source.add_obstruction_outline(_box_outline(side[0], side[1], 0.2))
	for object: Dictionary in world.objects_near(near):
		for outline in StreetObjects.outlines(object):
			source.add_obstruction_outline(outline)
	for porch in world.porches_near(near):
		for obstacle in porch.obstacles():
			source.add_obstruction_outline(obstacle)
	for car: Dictionary in world.cars_near(near):
		source.add_obstruction_outline(car.outline)
	for tree: Dictionary in world.trees_near(near):
		source.add_obstruction_outline(WorldMap._rect_polygon(Rect2(tree.at, Vector2.ZERO).grow(WorldMap.TRUNK_RADIUS)))
	var polygon := NavigationPolygon.new()
	polygon.baking_rect = bake_rect
	polygon.border_size = NAV_BORDER
	_bake(polygon, source)
	_line_up_edges(polygon, rect, world)
	_nav_parts[part] = polygon


## Puts the parts of the ground's navmesh together and hands it to the zombies.
func _add_navigation(nav_map: RID) -> void:
	if _nav_parts.is_empty():
		return
	var start := WorldMap.chunk_rect(chunk).position
	for part: Vector2i in _nav_parts:
		for axis in 2:
			var next := part + (Vector2i.RIGHT if axis == 0 else Vector2i.DOWN)
			if _nav_parts.has(next):
				_match_sides(_nav_parts[part], _nav_parts[next], axis, start[axis] + next[axis] * WorldMap.CHUNK_SIZE / NAV_PARTS)
	# Points that two parts share are in it twice. The navigation server goes by where
	# they are, so it joins them all the same.
	var vertices := PackedVector2Array()
	nav_polygon = NavigationPolygon.new()
	for polygon: NavigationPolygon in _nav_parts.values():
		var from := vertices.size()
		vertices.append_array(polygon.get_vertices())
		for i in polygon.get_polygon_count():
			var corners := polygon.get_polygon(i)
			for k in corners.size():
				corners[k] += from
			nav_polygon.add_polygon(corners)
	nav_polygon.vertices = vertices
	_nav_parts.clear()
	nav_region = NavigationServer2D.region_create()
	NavigationServer2D.region_set_navigation_polygon(nav_region, nav_polygon)
	NavigationServer2D.region_set_map(nav_region, nav_map)


## Makes the ground's navmesh again, once something new stands in the way. The sides
## must then be joined to the neighbours' again: see Town.park().
func bake_again(world: WorldMap, nav_map: RID) -> void:
	if nav_region.is_valid():
		NavigationServer2D.free_rid(nav_region)
		nav_region = RID()
	for part in _nav_places():
		_bake_part(world, part)
	_add_navigation(nav_map)


## How far outside a chunk something can stand and still be in the way of its navmesh.
static func nav_reach() -> float:
	return NAV_BORDER + AGENT_RADIUS * 2.0 + 1.0


## Godot now and then fails to cut the open ground into polygons, mostly where two
## outlines just touch, and then leaves the navmesh empty. Zombies would find no way
## anywhere on it. Keeping a hair further from everything moves the outlines apart,
## so try again like that. Godot still prints an error for each try that failed.
## Ground that is all water stays empty, but trying that again takes no time.
static func _bake(polygon: NavigationPolygon, source: NavigationMeshSourceGeometryData2D) -> void:
	polygon.cell_size = NAV_CELL
	for i in NAV_TRIES:
		polygon.agent_radius = AGENT_RADIUS + i * NAV_NUDGE
		NavigationServer2D.bake_from_source_geometry_data(polygon, source)
		if polygon.get_polygon_count() > 0:
			return


## The stairs and their railing. A little extra keeps zombies from catching on
## the end of the railing as they turn around it.
static func _stairs_obstacle(flight: Dictionary) -> PackedVector2Array:
	return Geometry2D.offset_polygon(HousePlan.stairs_outline(flight), 0.2, Geometry2D.JOIN_MITER)[0]


static func _block_walls(source: NavigationMeshSourceGeometryData2D, walls: Array[Dictionary]) -> void:
	for wall in walls:
		if wall.get("closed", false):
			# Nobody walks through, so it is all one wall. Outlines that only touch can
			# spoil the bake.
			wall = wall.duplicate()
			wall.door = false
		for piece in wall_pieces(wall):
			if not piece.lintel:
				source.add_obstruction_outline(_box_outline(piece.a, piece.b, WALL_THICKNESS))


static func _block_furniture(source: NavigationMeshSourceGeometryData2D, furniture: Furniture, level: int) -> void:
	for solid: Dictionary in furniture.levels[level].solids:
		source.add_obstruction_outline(Furniture.outline(solid))


## Upper floors have navigation maps of their own, one for each floor number.
## Town.find_path() joins them up at the stairs.
func _add_upper_navigation(world: WorldMap, nav_maps: Array[RID]) -> void:
	for id in world.buildings_in(chunk):
		var plan := world.plan_of(id) if world.owners[id] == chunk else null
		for level in range(1, plan.levels.size() if plan else 0):
			_jobs.push_front(_add_floor_navigation.bind(world, id, level, nav_maps[level]))


func _add_floor_navigation(world: WorldMap, id: int, level: int, nav_map: RID) -> void:
	var plan := world.plan_of(id)
	var source := NavigationMeshSourceGeometryData2D.new()
	for room: Dictionary in plan.on_floor(level).rooms:
		for part: PackedVector2Array in room.parts:
			# Grown a little, so rooms run into each other.
			for grown in Geometry2D.offset_polygon(part, 0.05):
				source.add_traversable_outline(grown)
	_block_walls(source, world.walls_on(id, level))
	for flight in plan.flights_at(level):
		source.add_obstruction_outline(_stairs_obstacle(flight))
	_block_furniture(source, world.furniture_of(id, level), level)
	var polygon := NavigationPolygon.new()
	_bake(polygon, source)
	var region := NavigationServer2D.region_create()
	NavigationServer2D.region_set_navigation_polygon(region, polygon)
	NavigationServer2D.region_set_map(region, nav_map)
	upper_regions.append(region)


## Neighbouring chunks bake the points along their shared edge up to
## about 10 cm apart, most where a wall crosses it at a slant. Moving each to the place its neighbour already uses makes
## the edges match exactly, so the navigation server joins the chunks without
## searching every edge, which is slow. Rounding would not do: two points a hair
## apart can round to different places, and then nobody can cross there.
static func _line_up_edges(polygon: NavigationPolygon, rect: Rect2, world: WorldMap) -> void:
	var vertices := polygon.get_vertices()
	for i in vertices.size():
		var v := vertices[i]
		var on_side := absf(v.x - rect.position.x) < EDGE_SNAP or absf(v.x - rect.end.x) < EDGE_SNAP
		var on_top := absf(v.y - rect.position.y) < EDGE_SNAP or absf(v.y - rect.end.y) < EDGE_SNAP
		if on_side:
			v.x = rect.position.x if absf(v.x - rect.position.x) < EDGE_SNAP else rect.end.x
		if on_top:
			v.y = rect.position.y if absf(v.y - rect.position.y) < EDGE_SNAP else rect.end.y
		if on_side and not on_top:
			v.y = world.seam_point(Vector2.AXIS_X, v.x, v.y, EDGE_REACH)
		elif on_top and not on_side:
			v.x = world.seam_point(Vector2.AXIS_Y, v.y, v.x, EDGE_REACH)
		vertices[i] = v
	# A thin sliver along the side is pressed flat by that. It must go, because an
	# edge cannot join three polygons.
	var kept: Array[PackedInt32Array] = []
	for i in polygon.get_polygon_count():
		var corners := polygon.get_polygon(i)
		var box := Rect2(vertices[corners[0]], Vector2.ZERO)
		for corner in corners:
			box = box.expand(vertices[corner])
		if minf(box.size.x, box.size.y) > 0.0:
			kept.append(corners)
	polygon.clear_polygons()
	polygon.vertices = vertices
	for corners in kept:
		polygon.add_polygon(corners)


## Gives two neighbouring chunks the same points along the side they share, which
## runs along `line` on `axis`. A wall that only just reaches it can leave a point in
## one navmesh that the other lacks, and edges that differ are closed to zombies.
static func join(a: MapChunk, b: MapChunk, axis: int, line: float) -> void:
	if a.nav_polygon == null or b.nav_polygon == null:
		return
	var changed := _match_sides(a.nav_polygon, b.nav_polygon, axis, line)
	for i in 2:
		if changed[i]:
			var one: MapChunk = [a, b][i]
			NavigationServer2D.region_set_navigation_polygon(one.nav_region, one.nav_polygon)


## Does what join() does to two navmeshes, and says of each whether it changed.
static func _match_sides(a: NavigationPolygon, b: NavigationPolygon, axis: int, line: float) -> Array[bool]:
	var in_a := _points_on(a, axis, line)
	var in_b := _points_on(b, axis, line)
	return [_split_edges(a, axis, line, in_b), _split_edges(b, axis, line, in_a)]


## The places along one side where a navmesh has points.
static func _points_on(polygon: NavigationPolygon, axis: int, line: float) -> PackedFloat32Array:
	var found := PackedFloat32Array()
	for v in polygon.get_vertices():
		if v[axis] == line and not found.has(v[1 - axis]):
			found.append(v[1 - axis])
	return found


## Adds the points in `at` that lie in the middle of a navmesh's edges on a side. True
## if there were any.
static func _split_edges(polygon: NavigationPolygon, axis: int, line: float, at: PackedFloat32Array) -> bool:
	var vertices := polygon.get_vertices()
	var polygons: Array[PackedInt32Array] = []
	var changed := false
	for i in polygon.get_polygon_count():
		var corners := polygon.get_polygon(i)
		var made := PackedInt32Array()
		for k in corners.size():
			made.append(corners[k])
			var from := vertices[corners[k]]
			var to := vertices[corners[(k + 1) % corners.size()]]
			if from[axis] != line or to[axis] != line:
				continue
			var low := minf(from[1 - axis], to[1 - axis])
			var high := maxf(from[1 - axis], to[1 - axis])
			var between := Array(at).filter(func(along: float) -> bool: return along > low and along < high)
			between.sort()
			if from[1 - axis] > to[1 - axis]:
				between.reverse()
			for along: float in between:
				var point := Vector2(line, line)
				point[1 - axis] = along
				made.append(vertices.size())
				vertices.append(point)
				changed = true
		polygons.append(made)
	if changed:
		polygon.clear_polygons()
		polygon.vertices = vertices
		for corners in polygons:
			polygon.add_polygon(corners)
	return changed


## Minimap colors carry in their alpha what they are, so that
## ui/minimap.gdshader knows which texture to draw. It lists the same numbers.
## Anything solid is drawn as a plain color.
const MINIMAP_AREA := 0.2
const MINIMAP_WATER := 0.3
const MINIMAP_ROOF := 0.7
const MINIMAP_ROAD := Color(0.36, 0.38, 0.42, 0.4)
const MINIMAP_PATH := Color(0.47, 0.42, 0.33, 0.5)
const MINIMAP_BUILDING := Color(0.78, 0.77, 0.74)
const MINIMAP_CRATE := Color(0.55, 0.42, 0.28)
## Dark, to show on the road without being taken for a zombie.
const MINIMAP_CAR := Color(0.17, 0.18, 0.21)
const MINIMAP_TREE := Color(0.27, 0.50, 0.20, 0.6)
## Smaller trees are drawn this big, or they would be lone pixels.
const MINIMAP_TREE_RADIUS := 2.2
## Stands out from every building color. Not orange, which at this size looks
## like the red of a chasing zombie.
const MINIMAP_DOOR := Color(0.58, 0.16, 0.95)
## Drawn bigger than life, so that a door always covers a few of the minimap's pixels.
const MINIMAP_DOOR_LENGTH := 3.8
const MINIMAP_DOOR_THICKNESS := 2.6
## Buildings on the minimap are tinted by use, where Overture knows it.
const MINIMAP_USES := {
	"house": Color(0.82, 0.78, 0.70), "residential": Color(0.82, 0.78, 0.70),
	"commercial": Color(0.70, 0.76, 0.84), "retail": Color(0.70, 0.76, 0.84),
	"industrial": Color(0.66, 0.64, 0.62), "civic": Color(0.84, 0.72, 0.68),
	"education": Color(0.84, 0.72, 0.68), "religious": Color(0.80, 0.74, 0.84),
	"medical": Color(0.86, 0.70, 0.70), "outbuilding": Color(0.72, 0.70, 0.66),
}


func _add_minimap(world: WorldMap) -> void:
	var flat := FlatMap.new()
	flat.add_ground(world, chunk)
	for tree: Dictionary in world.trees_in(chunk):
		flat.add_circle(tree.at, maxf(tree.radius, MINIMAP_TREE_RADIUS), MINIMAP_TREE)
	flat.add_roads(world, chunk)
	for yard in _own_yards(world):
		if not yard.patio.is_empty():
			flat.add(yard.patio.outline, MINIMAP_PATH)
		if not yard.pool.is_empty():
			flat.add(yard.pool.around, MINIMAP_PATH)
			flat.add(yard.pool.outline, Color(WorldMap.AREA_COLORS.water.lightened(0.08), MINIMAP_WATER))
	for crate in world.crates_near(WorldMap.chunk_rect(chunk)):
		if WorldMap.chunk_of(crate.rect.get_center()) == chunk:
			flat.add(WorldMap._rect_polygon(crate.rect), MINIMAP_CRATE)
	for car: Dictionary in world.cars_in(chunk):
		flat.add(car.outline, MINIMAP_CAR)
	flat.add_buildings(world, chunk)
	for fence: Dictionary in world.fences_of(chunk):
		var line: PackedVector2Array = fence.points
		for i in range(1, line.size()):
			if line[i - 1].distance_to(line[i]) > 0.05:
				flat.add(_box_outline(line[i - 1], line[i], 0.6), FENCE_COLORS[fence.kind])
	minimap_mesh = flat.mesh()
	var doors := FlatMap.new()
	for id in world.buildings_in(chunk):
		if world.owners[id] != chunk:
			continue
		for wall: Dictionary in world.walls_of(id):
			# The drawn floor plan of the offline house lists inner doors too.
			if wall.door and not wall.get("closed", false) and _on_outline(world.buildings[id], (wall.a + wall.b) / 2.0):
				var at: Vector2 = wall.get("door_at", (wall.a + wall.b) / 2.0)
				var half: Vector2 = (wall.b - wall.a).normalized() * maxf(MINIMAP_DOOR_LENGTH, wall.get("door_width", 0.0)) / 2.0
				doors.add(_box_outline(at - half, at + half, MINIMAP_DOOR_THICKNESS), MINIMAP_DOOR)
	minimap_doors = doors.mesh()


static func _on_outline(outline: PackedVector2Array, spot: Vector2) -> bool:
	for i in outline.size():
		if Geometry2D.get_closest_point_to_segment(spot, outline[i - 1], outline[i]).distance_to(spot) < 0.1:
			return true
	return false


static func _box_outline(a: Vector2, b: Vector2, thickness: float) -> PackedVector2Array:
	var side := (b - a).orthogonal().normalized() * thickness / 2.0
	return PackedVector2Array([a + side, b + side, b - side, a - side])


static func _circle(middle: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		points.append(middle + Vector2.from_angle(TAU * i / 10.0) * radius)
	return points


func _add_mesh(mesh_name: String, mesh: ArrayMesh, material: Material, shadows: bool) -> MeshInstance3D:
	if mesh == null:
		return null
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance
