class_name Terrain
extends RefCounted
## How high the land is, from the heights the backend sends with each map tile (USGS
## 3DEP, see backend/elevation.js).
##
## The ground is made of flat triangles on a lattice of CELL meters that is counted from
## the world's origin, as chunks are. Everything that lies on the ground is cut along
## those triangles (see drape()), so that a road, the paint on it and the grass beside it
## share the very same slopes and never poke through each other.
##
## A street is graded like a real one: level from side to side, and as high as the land
## under its middle line. Streets come first, as a street that bumps is the first thing
## anyone sees, and everything else gives way to them.
##
## A building stands on level ground: its floor is at one height (floor_of()), that of
## the street beside it if there is one. The land around it is levelled to that, then
## eased back into the hill. Each building has its own floor, so a row steps down a hill.
##
## Without heights, as offline or outside the United States, everything is at 0.

## How far apart the corners of the ground's triangles are.
const CELL := 4.0
const CELLS := 16
const NODES := CELLS + 1
## The land is level this far around a building: far enough that every triangle touching
## the building has all its corners at the floor's height.
const LEVEL := CELL * 1.42
## ...and from there it takes this far to get back to the hill.
const EASE := 8.0
const REACH := LEVEL + EASE
## A building beside a street is dug this far into a hill behind it at most, at the
## middle of the building. Past that its floor rises above the street, as digging deeper
## leaves banks against the walls of the buildings behind it.
const DIG := 0.5
## A street is graded like a real one: level from side to side, at the height of the land
## under its middle line, and so smooth along its length. That holds out to LEVEL past
## its edge, so that every triangle of ground under the street is part of it, and from
## there the ground eases back to the land over this many meters.
const SHOULDER := 6.0
const STREET_REACH := LEVEL + SHOULDER
## The land under a street's middle line is taken as the mean of here and this far along
## the street either way, which irons out what little the heights of a tile jitter.
const ALONG := 6.0
## The land is graded to a bridge's end this far in under the deck.
const ABUTMENT := 6.0
## The land under a deck is at least this far below it. Next to nothing, so that the
## street meets the deck's end without a step.
const UNDER_DECK := 0.03
## No street is taken to be wider than this.
const WIDEST_STREET := 30.0
## The far view's ground has its corners this far apart, and is the land as the map
## tiles give it, not levelled for buildings: FarCell shows many times more land than
## chunks do, and from far off nobody can tell.
const FAR_STEP := CELL * 4.0
## A map tile's heights must span less than this many meters to be believed.
const SANE := 9000.0

## How high the world's origin is above sea level, in real meters. Heights in the game are
## counted from there, so that they stay small numbers in the mountains. NAN where nobody
## knows: the world is level then, whatever heights its tiles come with, or it would lie
## hundreds of meters up.
var datum := NAN
var _world: WeakRef
## Map tile -> { "grid": points along a side, "heights": PackedFloat32Array of real meters,
## north first }.
var _tiles := {}
## Chunk -> the heights of its lattice, NODES x NODES, as PackedFloat32Array.
var _grids := {}
## The same for chunks whose surroundings are not all read yet, which may still change.
var _grids_for_now := {}
## Chunk -> a lattice being worked out, by prepare().
var _begun := {}
## Building -> the height of its floor.
var _floors := {}
## The same for buildings whose surroundings are not all read yet.
var _floors_for_now := {}
var _level: PackedFloat32Array
## Chunk -> the heights of its coarse lattice for the far view.
var _far_grids := {}


func _init(world: WorldMap) -> void:
	_world = weakref(world)
	_level.resize(NODES * NODES)


## Takes the heights of one map tile, as the backend sends them.
func add_tile(at: Vector2i, sent: Dictionary) -> void:
	var grid := int(sent.get("grid")) if sent.get("grid") is float or sent.get("grid") is int else 0
	var values: Variant = sent.get("values")
	if is_nan(datum) or sent.get("available") != true or grid < 2 or not values is Array or values.size() != grid * grid:
		return
	var heights := PackedFloat32Array()
	heights.resize(grid * grid)
	# Each value is the step from the one before, in centimeters.
	var last := 0.0
	for i in grid * grid:
		if not (values[i] is float or values[i] is int):
			return
		last += values[i]
		heights[i] = last / 100.0
		if absf(heights[i]) > SANE:
			return
	_tiles[at] = { "grid": grid, "heights": heights }
	forget_unsettled()
	# Along the tile's edges the land was guessed until now.
	_far_grids.clear()


## True when no heights are known, and the world is level.
func is_level() -> bool:
	return _tiles.is_empty()


## What was worked out before all the tiles around were read may have changed.
func forget_unsettled() -> void:
	_grids_for_now.clear()
	_floors_for_now.clear()
	_begun.clear()


## How high the land is at a spot going by the map tiles' heights alone, without
## levelling it for buildings. Smooth between the heights given.
func rough_at(spot: Vector2) -> float:
	if _tiles.is_empty():
		return 0.0
	var world: WorldMap = _world.get_ref()
	# In plain numbers, as a Vector2 holding a tile position is only good to a meter.
	var lon := world.lon + spot.x / WorldMap.SCALE / (111320.0 * cos(deg_to_rad(world.lat)))
	var lat := world.lat - spot.y / WorldMap.SCALE / 110574.0
	var n := float(1 << WorldMap.ZOOM)
	var across := (lon + 180.0) / 360.0 * n
	var down := (1.0 - asinh(tan(deg_to_rad(lat))) / PI) / 2.0 * n
	var at := Vector2i(floori(across), floori(down))
	if not _tiles.has(at):
		# A tile without heights goes on from the edge of the nearest one that has them,
		# so that no cliff stands where it begins.
		var nearest := INF
		for other: Vector2i in _tiles:
			var away := Vector2(clampf(across, other.x, other.x + 1.0) - across, clampf(down, other.y, other.y + 1.0) - down).length_squared()
			if away < nearest:
				nearest = away
				at = other
		across = clampf(across, at.x, at.x + 1.0)
		down = clampf(down, at.y, at.y + 1.0)
	var tile: Dictionary = _tiles[at]
	return (_smooth(tile.heights, tile.grid, (across - at.x) * (tile.grid - 1), (down - at.y) * (tile.grid - 1)) - datum) * WorldMap.SCALE


## The height at a place in a tile's lattice, on a smooth curve through the heights around
## it (Catmull-Rom). Along a tile's edge it only uses the heights on that edge, which both
## tiles have, so the land has no step there.
static func _smooth(heights: PackedFloat32Array, grid: int, x: float, y: float) -> float:
	var column := clampi(floori(x), 0, grid - 2)
	var row := clampi(floori(y), 0, grid - 2)
	var across := _weights(x - column)
	var down := _weights(y - row)
	var total := 0.0
	for j in 4:
		var from := clampi(row + j - 1, 0, grid - 1) * grid
		var along := 0.0
		for i in 4:
			along += heights[from + clampi(column + i - 1, 0, grid - 1)] * across[i]
		total += along * down[j]
	return total


static func _weights(t: float) -> PackedFloat32Array:
	var t2 := t * t
	var t3 := t2 * t
	return PackedFloat32Array([(-t3 + 2.0 * t2 - t) / 2.0, (3.0 * t3 - 5.0 * t2 + 2.0) / 2.0, (-3.0 * t3 + 4.0 * t2 + t) / 2.0, (t3 - t2) / 2.0])


## The height of a building's ground floor: all of it is at this one height. Beside a
## street it is the street's, so that its doors open at the height of the pavement and a
## row of shops steps down a hill with its street, each building with a floor of its own.
## It is no lower than the street, as nobody builds below it and the street would have
## to dip, and no more than DIG below the land under its middle. Away from streets it is
## the land under its middle.
func floor_of(id: int) -> float:
	if _tiles.is_empty() or id < 0:
		return 0.0
	if _floors.has(id):
		return _floors[id]
	if _floors_for_now.has(id):
		return _floors_for_now[id]
	var world: WorldMap = _world.get_ref()
	var height := rough_at(WorldMap._middle(world.buildings[id]))
	var street := _street_beside(world, id)
	if street > -INF:
		height = maxf(street, height - DIG)
	(_floors if world.chunk_ready(world.owners[id]) else _floors_for_now)[id] = height
	return height


## How high the streets are whose ground reaches a building, at most: those so near that
## a triangle of ground can lie under both. -INF where there is none.
func _street_beside(world: WorldMap, id: int) -> float:
	var outline := world.buildings[id]
	var streets := _streets_near(world, world.bounds[id])
	var from: PackedVector2Array = streets[0]
	var to: PackedVector2Array = streets[1]
	var halves: PackedFloat32Array = streets[2]
	var highest := -INF
	for i in from.size():
		var a := from[i]
		var b := to[i]
		var reach := halves[i] + LEVEL * 2.0
		if not world.bounds[id].grow(reach).intersects(Rect2(a, Vector2.ZERO).expand(b).grow(0.01)):
			continue
		var way := (b - a).normalized()
		var steps := ceili(a.distance_to(b) / (CELL / 2.0))
		for step in steps + 1:
			var on := a.lerp(b, float(step) / steps)
			if WorldMap._distance_to_outline(on, outline) < reach:
				var set_height: float = streets[3][i]
				highest = maxf(highest, set_height if not is_nan(set_height) else _street_height(on, way))
	return highest


## How high the ground is at a spot: the land, levelled around buildings. Inside a
## building it is never above the floor, but can be below it: ask floor_of() there.
func at(spot: Vector2) -> float:
	if _tiles.is_empty():
		return 0.0
	var chunk := WorldMap.chunk_of(spot)
	return _in_grid(grid_of(chunk), spot - Vector2(chunk) * WorldMap.CHUNK_SIZE)


## How high the far view's ground is at a spot.
func far_at(spot: Vector2) -> float:
	if _tiles.is_empty():
		return 0.0
	var chunk := WorldMap.chunk_of(spot)
	return _in_grid(far_grid_of(chunk), spot - Vector2(chunk) * WorldMap.CHUNK_SIZE, FAR_STEP)


## The heights of a chunk's coarse lattice for the far view, row by row from the north-west.
func far_grid_of(chunk: Vector2i) -> PackedFloat32Array:
	if _tiles.is_empty():
		return _level
	if not _far_grids.has(chunk):
		var nodes := roundi(WorldMap.CHUNK_SIZE / FAR_STEP) + 1
		var corner := Vector2(chunk) * WorldMap.CHUNK_SIZE
		var world: WorldMap = _world.get_ref()
		var heights := PackedFloat32Array()
		heights.resize(nodes * nodes)
		for row in nodes:
			for column in nodes:
				var spot := corner + Vector2(column, row) * FAR_STEP
				# Far off, a river lies in the land just under where its water is nearby, so
				# that neither this ground nor its skirts show through the near water.
				heights[row * nodes + column] = world.waters.level_at(spot, true) - 0.05 if world.waters.in_outline(spot) else rough_at(spot)
		_far_grids[chunk] = heights
	return _far_grids[chunk]


## How high whatever is put down at a spot stands: on the floor in a building, and on
## the ground outside.
func under(spot: Vector2) -> float:
	if _tiles.is_empty():
		return 0.0
	var world: WorldMap = _world.get_ref()
	var inside := world.building_at(spot)
	if inside >= 0:
		return floor_of(inside)
	var deck := world.bridges.deck_at(spot)
	return at(spot) if is_nan(deck) else deck


## How high a road is at a spot: the deck of a bridge, or else the ground.
func road_at(spot: Vector2) -> float:
	var deck := (_world.get_ref() as WorldMap).bridges.deck_at(spot)
	if not is_nan(deck):
		return deck
	return 0.0 if _tiles.is_empty() else at(spot)


## Which way is up from the ground at a spot.
func normal_at(spot: Vector2) -> Vector3:
	if _tiles.is_empty():
		return Vector3.UP
	var chunk := WorldMap.chunk_of(spot)
	return _normal_in(grid_of(chunk), spot - Vector2(chunk) * WorldMap.CHUNK_SIZE)


## The heights of a chunk's lattice, row by row from the north-west.
func grid_of(chunk: Vector2i) -> PackedFloat32Array:
	if _tiles.is_empty():
		return _level
	if _grids.has(chunk):
		return _grids[chunk]
	if _grids_for_now.has(chunk):
		return _grids_for_now[chunk]
	while not prepare(chunk, Time.get_ticks_usec() + 1_000_000):
		pass
	return _grids[chunk] if _grids.has(chunk) else _grids_for_now[chunk]


## Works out a chunk's lattice until a time in microseconds. True once it is done.
func prepare(chunk: Vector2i, until: int) -> bool:
	if _tiles.is_empty() or _grids.has(chunk) or _grids_for_now.has(chunk):
		return true
	var world: WorldMap = _world.get_ref()
	var corner := Vector2(chunk) * WorldMap.CHUNK_SIZE
	if not _begun.has(chunk):
		var heights := PackedFloat32Array()
		heights.resize(NODES * NODES)
		_begun[chunk] = { "heights": heights, "row": 0, "near": world.buildings_near(WorldMap.chunk_rect(chunk).grow(REACH)),
				"streets": _streets_near(world, WorldMap.chunk_rect(chunk)) }
	var begun: Dictionary = _begun[chunk]
	var heights: PackedFloat32Array = begun.heights
	while begun.row < NODES:
		var row: int = begun.row
		for column in NODES:
			heights[row * NODES + column] = _height_at(world, corner + Vector2(column, row) * CELL, begun.near, begun.streets)
		begun.row = row + 1
		if Time.get_ticks_usec() >= until:
			break
	if begun.row < NODES:
		begun.heights = heights
		return false
	_begun.erase(chunk)
	if world.chunk_ready(chunk):
		_grids[chunk] = heights
	else:
		_grids_for_now[chunk] = heights
	return true


## The height of one corner of the lattice. `near` holds the buildings that can matter,
## and `streets` the stretches of street (see _streets_near()).
func _height_at(world: WorldMap, spot: Vector2, near: PackedInt32Array, streets: Array) -> float:
	var height := _land_at(world, spot, near, streets)
	# The land never comes up through a bridge: under a deck it is the fill of the bank
	# at most. Every triangle of ground that reaches under the deck has such a corner.
	var deck := world.bridges.find(spot, LEVEL)
	return minf(height, deck.x - UNDER_DECK) if deck != Vector3.INF else height


func _land_at(world: WorldMap, spot: Vector2, near: PackedInt32Array, streets: Array) -> float:
	var rough := rough_at(spot)
	var most := 0.0
	var total := 0.0
	var levelled := 0.0
	var lowest := INF
	var close := PackedInt32Array()
	for id in near:
		var box := world.bounds[id]
		if spot.x < box.position.x - REACH or spot.y < box.position.y - REACH or spot.x > box.end.x + REACH or spot.y > box.end.y + REACH:
			continue
		var outline := world.buildings[id]
		var away := 0.0 if Geometry2D.is_point_in_polygon(spot, outline) else WorldMap._distance_to_outline(spot, outline)
		if away >= REACH:
			continue
		if away < LEVEL:
			# A triangle of ground that reaches into a building has this corner. Between two
			# buildings it takes the lower floor, so that it never rises through the other.
			lowest = minf(lowest, floor_of(id))
			close.append(id)
			continue
		var strength := 1.0 - smoothstep(LEVEL, REACH, away)
		# Between two buildings the nearer one counts for more.
		var weight := strength / (away * away)
		most = maxf(most, strength)
		total += weight
		levelled += weight * floor_of(id)
	var height := rough
	if lowest < INF:
		height = lowest
	elif total > 0.0:
		height = lerpf(rough, levelled / total, most)
	var graded := _graded_at(spot, streets)
	if graded.x <= 0.0:
		return height
	# A street wins over the lots beside it, or it would rise and fall with every house.
	height = lerpf(height, graded.y, graded.x)
	for id in close:
		# But for the ground that really lies under a floor, which must stay below it.
		# Few floors are lower than a street this near (see floor_of()).
		var floor_height := floor_of(id)
		if floor_height < height and _reaches_into(spot, world.buildings[id]):
			height = floor_height
	return height


## The stretches of street that can matter to the ground in a rectangle: where each begins
## and ends, and half its width. Paths, sidewalks and driveways are not graded: they lie
## on whatever ground there is.
static func _streets_near(world: WorldMap, rect: Rect2) -> Array:
	var from := PackedVector2Array()
	var to := PackedVector2Array()
	var halves := PackedFloat32Array()
	var set_heights := PackedFloat32Array()
	var reach := STREET_REACH + WIDEST_STREET / 2.0
	var wide := rect.grow(reach)
	for chunk in world.chunks_in(wide):
		for road: Dictionary in world.roads_in(chunk):
			# A bridge leaves the land under it alone.
			if road.footpath or road.slabs or road.made != "" or road.get("bridge", -1) >= 0:
				continue
			var points: PackedVector2Array = road.points
			var half := minf(road.width, WIDEST_STREET) / 2.0
			for i in range(1, points.size()):
				var a := points[i - 1]
				var b := points[i]
				if a.distance_squared_to(b) < 0.0001 or not wide.intersects(Rect2(a, Vector2.ZERO).expand(b).grow(0.01)):
					continue
				from.append(a)
				to.append(b)
				halves.append(half)
				set_heights.append(NAN)
	# The land under each end of a bridge is as high as the deck there, like the bank a
	# real one starts from, or the street would dip just before it.
	for id in world.bridges.near(wide):
		var span := world.bridges.span(id)
		var stretches := world.bridges.stretches(id)
		var ends := world.bridges.ends(id)
		var inward := minf(ABUTMENT, world.bridges.length(id) / 3.0)
		for end in 2:
			if span.open[end] or stretches.is_empty():
				continue
			var a: Vector2 = stretches[0].a if end == 0 else stretches[-1].b
			var way: Vector2 = stretches[0].way if end == 0 else -stretches[-1].way
			from.append(a)
			to.append(a + way * inward)
			halves.append(minf(span.width, WIDEST_STREET) / 2.0)
			set_heights.append(ends[end])
	return [from, to, halves, set_heights]


## How much of a street the ground at a spot is, from 0 to 1, and how high the streets
## there are. A street counts by how near its middle line is, steeply, so that across a
## street the ground has the height of that street alone, and where two meet one runs
## into the other without a step.
func _graded_at(spot: Vector2, streets: Array) -> Vector2:
	var from: PackedVector2Array = streets[0]
	var to: PackedVector2Array = streets[1]
	var halves: PackedFloat32Array = streets[2]
	var found := PackedInt32Array()
	var points := PackedVector2Array()
	var nearest := INF
	var nearest_inside := INF
	for i in from.size():
		var a := from[i]
		var b := to[i]
		var reach := halves[i] + STREET_REACH
		if spot.x < minf(a.x, b.x) - reach or spot.x > maxf(a.x, b.x) + reach or spot.y < minf(a.y, b.y) - reach or spot.y > maxf(a.y, b.y) + reach:
			continue
		var on := Geometry2D.get_closest_point_to_segment(spot, a, b)
		var far := spot.distance_to(on)
		if far - halves[i] >= STREET_REACH:
			continue
		found.append(i)
		points.append(on)
		nearest = minf(nearest, maxf(far - halves[i], 0.0))
		if not on.is_equal_approx(a) and not on.is_equal_approx(b):
			nearest_inside = minf(nearest_inside, far)
	var weights := PackedFloat32Array()
	var most := 0.0
	for k in found.size():
		var i := found[k]
		var on := points[k]
		var far := spot.distance_to(on)
		var weight := 0.0
		# A street is drawn in pieces, end to end. Beside one piece, the end of the next is
		# further along the same street, where it is higher or lower, and would tilt it.
		if far <= nearest_inside or not (on.is_equal_approx(from[i]) or on.is_equal_approx(to[i])):
			var past := maxf(far - halves[i] - LEVEL, 0.0)
			weight = 1.0 / ((far * far * far * far + 1.0) * (1.0 + past) * (1.0 + past))
		weights.append(weight)
		most = maxf(most, weight)
	var total := 0.0
	var height := 0.0
	for k in found.size():
		# Those that hardly count are not worth the looking up of their heights.
		if weights[k] > most * 0.01:
			var i := found[k]
			total += weights[k]
			var set_height: float = streets[3][i]
			height += weights[k] * (set_height if not is_nan(set_height) else _street_height(points[k], (to[i] - from[i]).normalized()))
	if total <= 0.0:
		return Vector2.ZERO
	return Vector2(1.0 - smoothstep(LEVEL, STREET_REACH, nearest), height / total)


## How high a street is at a point of its middle line, which runs `way`.
func _street_height(on: Vector2, way: Vector2) -> float:
	return (rough_at(on - way * ALONG) + 2.0 * rough_at(on) + rough_at(on + way * ALONG)) / 4.0


## True when one of the six triangles of ground around a corner of the lattice reaches
## into a building.
static func _reaches_into(spot: Vector2, outline: PackedVector2Array) -> bool:
	var around := PackedVector2Array([spot + Vector2(CELL, 0), spot + Vector2(CELL, -CELL), spot + Vector2(0, -CELL),
			spot + Vector2(-CELL, 0), spot + Vector2(-CELL, CELL), spot + Vector2(0, CELL)])
	return not Geometry2D.intersect_polygons(around, outline).is_empty()


## How far the ground drops below a building's floor along its walls, at most. Its walls
## reach that far down, so that none hangs in the air where the land falls away.
func drop_along(id: int) -> float:
	if _tiles.is_empty():
		return 0.0
	var world: WorldMap = _world.get_ref()
	var outline := world.buildings[id]
	var lowest := INF
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var steps := maxi(1, ceili(a.distance_to(b) / 2.0))
		for k in steps:
			lowest = minf(lowest, at(a.lerp(b, float(k) / steps)))
	return maxf(0.0, floor_of(id) - lowest)


## The height at a place in a chunk's lattice, counted in meters from its corner. Each
## square of the lattice is two triangles, split from its north-east to its south-west.
static func _in_grid(grid: PackedFloat32Array, within: Vector2, step := CELL) -> float:
	var cells := roundi(WorldMap.CHUNK_SIZE / step)
	var x := within.x / step
	var y := within.y / step
	var column := clampi(int(x), 0, cells - 1)
	var row := clampi(int(y), 0, cells - 1)
	var s := x - column
	var t := y - row
	var k := row * (cells + 1) + column
	if s + t <= 1.0:
		return grid[k] + (grid[k + 1] - grid[k]) * s + (grid[k + cells + 1] - grid[k]) * t
	var far := grid[k + cells + 2]
	return far + (grid[k + cells + 1] - far) * (1.0 - s) + (grid[k + 1] - far) * (1.0 - t)


static func _normal_in(grid: PackedFloat32Array, within: Vector2) -> Vector3:
	var x := within.x / CELL
	var y := within.y / CELL
	var column := clampi(int(x), 0, CELLS - 1)
	var row := clampi(int(y), 0, CELLS - 1)
	var k := row * NODES + column
	if x - column + y - row <= 1.0:
		return Vector3(grid[k] - grid[k + 1], CELL, grid[k] - grid[k + NODES]).normalized()
	var far := grid[k + NODES + 1]
	return Vector3(grid[k + NODES] - far, CELL, grid[k + 1] - far).normalized()


## Adds a height to everything a builder got since it had `from` corners: for a thing
## that stands upright at one spot, such as a tree.
static func lift(builder: MeshBuilder, from: int, height: float) -> void:
	if height == 0.0:
		return
	var vertices := builder.vertices
	for i in range(from, vertices.size()):
		vertices[i].y += height
	builder.vertices = vertices


## Lays everything a builder got since it had `from` corners on the ground: its triangles
## are cut along the ground's own and each corner is raised by the height of the ground
## under it. Upright lines stay upright, so a fence or a curb leans with the hill like a
## real one. What lay flat is then lit as the slope it lies on. With `far` it is laid on
## the far view's ground. With `decks`, what lies where a bridge is goes on its deck
## instead: for roads and what is on them, not for the land under a bridge.
func drape(builder: MeshBuilder, from := 0, far := false, decks := false) -> void:
	if _tiles.is_empty() or builder.vertices.size() <= from:
		return
	var step := FAR_STEP if far else CELL
	var cells := roundi(WorldMap.CHUNK_SIZE / step)
	var nodes := cells + 1
	var old := builder.cut_from(from)
	if decks:
		_lay_on_decks(old, builder)
	var points := old.vertices
	var has_normals := old.normals.size() == points.size()
	var has_uv2s := old.uv2s.size() == points.size()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var grid := _level
	var grid_chunk := Vector2i(1 << 30, 0)
	var corner := Vector2.ZERO
	for first in range(0, points.size(), 3):
		var a := points[first]
		var b := points[first + 1]
		var c := points[first + 2]
		# Whole squares of the lattice, and which side of a square's split.
		var ax := floorf(a.x / step)
		var az := floorf(a.z / step)
		var whole := ax == floorf(b.x / step) and ax == floorf(c.x / step) and az == floorf(b.z / step) and az == floorf(c.z / step)
		if whole:
			var split := floorf((a.x + a.z) / step)
			whole = split == floorf((b.x + b.z) / step) and split == floorf((c.x + c.z) / step)
		var pieces: Array
		if whole:
			pieces = [null]
		else:
			var corners := []
			for i in range(first, first + 3):
				corners.append([points[i], old.normals[i] if has_normals else Vector3.UP, old.colors[i] if has_normals else Color.WHITE,
						old.uvs[i] if has_normals else Vector2.ZERO, old.uv2s[i] if has_uv2s else Vector2.ZERO])
			pieces = _cut([corners], step)
		for piece: Variant in pieces:
			var middle := (a + b + c) / 3.0
			if piece != null:
				middle = Vector3.ZERO
				for point: Array in piece:
					middle += point[0]
				middle /= piece.size()
			var spot := Vector2(middle.x, middle.z)
			var chunk := WorldMap.chunk_of(spot)
			if chunk != grid_chunk:
				grid_chunk = chunk
				grid = far_grid_of(chunk) if far else grid_of(chunk)
				corner = Vector2(chunk) * WorldMap.CHUNK_SIZE
			# The triangle of the ground this piece lies in, as a height at its corner and
			# the rise along each side.
			var x := (spot.x - corner.x) / step
			var y := (spot.y - corner.y) / step
			var column := clampi(int(x), 0, cells - 1)
			var row := clampi(int(y), 0, cells - 1)
			var k := row * nodes + column
			var base := grid[k]
			var east := grid[k + 1] - base
			var south := grid[k + nodes] - base
			if x - column + y - row > 1.0:
				var opposite := grid[k + nodes + 1]
				east = opposite - grid[k + nodes]
				south = opposite - grid[k + 1]
				base = opposite - east - south
			var origin := corner + Vector2(column, row) * step
			var slope := Vector3(-east, step, -south).normalized()
			if piece == null:
				for i in range(first, first + 3):
					var point := points[i]
					point.y += base + east * (point.x - origin.x) / step + south * (point.z - origin.y) / step
					vertices.append(point)
					if has_normals:
						var normal := old.normals[i]
						normals.append(slope * signf(normal.y) if absf(normal.y) > 0.9 else normal)
						colors.append(old.colors[i])
						uvs.append(old.uvs[i])
					if has_uv2s:
						uv2s.append(old.uv2s[i])
				continue
			for i in range(1, piece.size() - 1):
				for at: Array in [piece[0], piece[i], piece[i + 1]]:
					var point: Vector3 = at[0]
					point.y += base + east * (point.x - origin.x) / step + south * (point.z - origin.y) / step
					vertices.append(point)
					if has_normals:
						var normal: Vector3 = at[1]
						normals.append(slope * signf(normal.y) if absf(normal.y) > 0.9 else normal)
						colors.append(at[2])
						uvs.append(at[3])
					if has_uv2s:
						uv2s.append(at[4])
	builder.vertices.append_array(vertices)
	builder.normals.append_array(normals)
	builder.colors.append_array(colors)
	builder.uvs.append_array(uvs)
	builder.uv2s.append_array(uv2s)


## Moves the parts of a builder's triangles that are over a bridge to `done`, raised to
## its deck, and leaves the rest. Triangles are cut along the sides and ends of the deck.
func _lay_on_decks(flat: MeshBuilder, done: MeshBuilder) -> void:
	var points := flat.vertices
	if points.is_empty():
		return
	var world: WorldMap = _world.get_ref()
	var box := Rect2(points[0].x, points[0].z, 0, 0)
	for point in points:
		box = box.expand(Vector2(point.x, point.z))
	var decks := world.bridges.decks_in(box)
	if decks.is_empty():
		return
	var boxes: Array[Rect2] = []
	for deck: Dictionary in decks:
		boxes.append(WorldMap._bounds_of(deck.corners))
	var has_normals := flat.normals.size() == points.size()
	var has_uv2s := flat.uv2s.size() == points.size()
	var left := MeshBuilder.new()
	var add := func(into: MeshBuilder, shape: Array, lift: Callable) -> void:
		for i in range(1, shape.size() - 1):
			for corner: Array in [shape[0], shape[i], shape[i + 1]]:
				var point: Vector3 = corner[0]
				if lift.is_valid():
					point.y += lift.call(point)
				into.vertices.append(point)
				if has_normals:
					into.normals.append(corner[1])
					into.colors.append(corner[2])
					into.uvs.append(corner[3])
				if has_uv2s:
					into.uv2s.append(corner[4])
	for first in range(0, points.size(), 3):
		var around := Rect2(points[first].x, points[first].z, 0, 0).expand(Vector2(points[first + 1].x, points[first + 1].z)).expand(Vector2(points[first + 2].x, points[first + 2].z))
		var corners := []
		for i in range(first, first + 3):
			corners.append([points[i], flat.normals[i] if has_normals else Vector3.UP, flat.colors[i] if has_normals else Color.WHITE,
					flat.uvs[i] if has_normals else Vector2.ZERO, flat.uv2s[i] if has_uv2s else Vector2.ZERO])
		var outside := [corners]
		for k in decks.size():
			if not boxes[k].grow(0.01).intersects(around):
				continue
			var deck: Dictionary = decks[k]
			var lift := func(point: Vector3) -> float:
				return world.bridges.height(deck.id, deck.from + clampf((Vector2(point.x, point.z) - deck.a).dot(deck.way), 0.0, deck.length))
			var still_outside := []
			for shape: Array in outside:
				var inside := shape
				for side in 4:
					var a: Vector2 = deck.corners[side]
					var b: Vector2 = deck.corners[(side + 1) % 4]
					# The deck's corners go round so that this points away from its inside.
					var halves := _halve_at(inside, a, -(b - a).orthogonal().normalized())
					if halves[0].size() >= 3:
						still_outside.append(halves[0])
					inside = halves[1]
					if inside.size() < 3:
						break
				if inside.size() >= 3:
					add.call(done, inside, lift)
			outside = still_outside
		for shape: Array in outside:
			add.call(left, shape, Callable())
	flat.vertices = left.vertices
	flat.normals = left.normals
	flat.colors = left.colors
	flat.uvs = left.uvs
	flat.uv2s = left.uv2s


## The parts of a shape on either hand of a line through `origin`: first the part that
## `out` points to, then the rest.
static func _halve_at(shape: Array, origin: Vector2, out: Vector2) -> Array:
	var before := []
	var after := []
	for i in shape.size():
		var from: Array = shape[i]
		var to: Array = shape[(i + 1) % shape.size()]
		var here := (Vector2(from[0].x, from[0].z) - origin).dot(out)
		var there := (Vector2(to[0].x, to[0].z) - origin).dot(out)
		if here >= 0.0:
			before.append(from)
		if here <= 0.0:
			after.append(from)
		if (here < 0.0 and there > 0.0) or (here > 0.0 and there < 0.0):
			var share := here / (here - there)
			var between := [(from[0] as Vector3).lerp(to[0], share), (from[1] as Vector3).lerp(to[1], share), (from[2] as Color).lerp(to[2], share),
					(from[3] as Vector2).lerp(to[3], share), (from[4] as Vector2).lerp(to[4], share)]
			before.append(between)
			after.append(between)
	return [before, after]


## Cuts shapes along the lines of the ground's lattice: north to south, west to east,
## and along the split of each square. Each shape is a list of corners,
## [place, normal, color, UV, UV2], and none bends inward.
static func _cut(shapes: Array, step := CELL) -> Array:
	for line in 3:
		var cut := []
		for shape: Array in shapes:
			var low := INF
			var high := -INF
			for corner: Array in shape:
				var along := _along(corner[0], line, step)
				low = minf(low, along)
				high = maxf(high, along)
			var rest := shape
			# Only lines that really cross it: one that runs along its side cuts nothing off.
			for at in range(floori(low + 0.0001) + 1, ceili(high - 0.0001)):
				var halves := _halve(rest, line, float(at), step)
				if halves[0].size() >= 3:
					cut.append(halves[0])
				rest = halves[1]
				if rest.size() < 3:
					break
			if rest.size() >= 3:
				cut.append(rest)
		shapes = cut
	return shapes


## How far along the lattice a place is, in squares: eastward, southward, or across the
## splits of the squares.
static func _along(point: Vector3, line: int, step := CELL) -> float:
	return point.x / step if line == 0 else point.z / step if line == 1 else (point.x + point.z) / step


## The parts of a shape before and after a line of the lattice.
static func _halve(shape: Array, line: int, at: float, step := CELL) -> Array:
	var before := []
	var after := []
	for i in shape.size():
		var from: Array = shape[i]
		var to: Array = shape[(i + 1) % shape.size()]
		var here := _along(from[0], line, step) - at
		var there := _along(to[0], line, step) - at
		if here <= 0.0:
			before.append(from)
		if here >= 0.0:
			after.append(from)
		if (here < 0.0 and there > 0.0) or (here > 0.0 and there < 0.0):
			var share := here / (here - there)
			var between := [(from[0] as Vector3).lerp(to[0], share), (from[1] as Vector3).lerp(to[1], share), (from[2] as Color).lerp(to[2], share),
					(from[3] as Vector2).lerp(to[3], share), (from[4] as Vector2).lerp(to[4], share)]
			before.append(between)
			after.append(between)
	return [before, after]


## The ground of a chunk as triangles, three corners each: for the grass that lies under
## everything, and for what stops bullets and sight. With `far` it is the far view's.
## `skirt` adds a strip that hangs that far down from its four sides: the near and the
## far ground do not meet exactly where one takes over from the other, and the strips
## close what would gape between them.
func faces_of(chunk: Vector2i, far := false, skirt := 0.0) -> PackedVector3Array:
	var faces := PackedVector3Array()
	var corner := Vector2(chunk) * WorldMap.CHUNK_SIZE
	if _tiles.is_empty():
		var end := corner + Vector2.ONE * WorldMap.CHUNK_SIZE
		return PackedVector3Array([Vector3(corner.x, 0, corner.y), Vector3(end.x, 0, corner.y), Vector3(corner.x, 0, end.y),
				Vector3(end.x, 0, corner.y), Vector3(end.x, 0, end.y), Vector3(corner.x, 0, end.y)])
	var step := FAR_STEP if far else CELL
	var cells := roundi(WorldMap.CHUNK_SIZE / step)
	var nodes := cells + 1
	var grid := far_grid_of(chunk) if far else grid_of(chunk)
	var at := func(column: int, row: int) -> Vector3:
		return Vector3(corner.x + column * step, grid[row * nodes + column], corner.y + row * step)
	for row in cells:
		for column in cells:
			var a: Vector3 = at.call(column, row)
			var b: Vector3 = at.call(column + 1, row)
			var c: Vector3 = at.call(column, row + 1)
			var d: Vector3 = at.call(column + 1, row + 1)
			faces.append_array([a, b, c, b, d, c])
	if skirt > 0.0:
		var down := Vector3.DOWN * skirt
		for i in cells:
			# North, south, west and east.
			for side: Array in [[at.call(i + 1, 0), at.call(i, 0)], [at.call(i, cells), at.call(i + 1, cells)], [at.call(0, i), at.call(0, i + 1)], [at.call(cells, i + 1), at.call(cells, i)]]:
				var a: Vector3 = side[0]
				var b: Vector3 = side[1]
				faces.append_array([a, b, b + down, a, b + down, a + down])
	return faces


## The lowest and highest ground in a chunk.
func span_of(chunk: Vector2i) -> Vector2:
	if _tiles.is_empty():
		return Vector2.ZERO
	var grid := grid_of(chunk)
	var span := Vector2(INF, -INF)
	for height in grid:
		span = Vector2(minf(span.x, height), maxf(span.y, height))
	return span
