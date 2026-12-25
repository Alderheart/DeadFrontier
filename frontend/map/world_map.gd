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
const SCALE := 1.4
const CHUNK_SIZE := 64.0
## Tiles this far around a chunk must be read before it is built, so buildings
## crossing into it and the roads their doors face are known.
const CHUNK_MARGIN := 44.0
const DOOR_WIDTH := 1.35
## Shorter walls cannot hold a doorway.
const MIN_DOOR_WALL := 1.9
## Counts for more than every clue there is.
const BY_HAND := 10000.0
## Bigger buildings get a second door.
const SECOND_DOOR_AREA := 250.0
## Sheds and kiosks smaller than this are left out.
const MIN_BUILDING_AREA := 15.0
## A building this far inside its tile does not reach one traced in the next, in meters.
const TRACED_REACH := 60.0
## Building outlines come rounded to about half a meter. This straightens them.
const SIMPLIFY := 0.35
## How far from a building a door looks for a road to face. Farther ones count
## as this far.
const ROAD_SEARCH := 42.0
const ROAD_WIDTHS := {
	"motorway": 14.0, "trunk": 12.0, "primary": 10.0, "secondary": 9.0, "tertiary": 8.0,
	"minor": 7.0, "service": 4.5, "track": 3.0, "path": 1.8, "raceway": 8.0, "busway": 7.0,
}
const FOOTPATHS := ["path", "track"]
## Sidewalks are often mapped right up against the houses (or the houses reach
## the property line), with the street drawn narrower than it really is. A
## footpath this close beside a street is moved in to leave this much grass
## between it and the kerb. Real meters.
const SIDEWALK_REACH := 12.0
const VERGE := 1.8
## Where these end at a building, there is likely a door: driveways, and paths
## that people walk ("path" class subclasses).
const DOOR_PATHS := ["footway", "path", "steps", "pedestrian"]
## Paths of these kinds are paved with slabs that follow them, like sidewalks.
const SLAB_PATHS := ["footway", "sidewalk", "crossing", "pedestrian", "steps"]
## A marked entrance this close to a wall puts the door there. Real meters.
const ENTRANCE_REACH := 1.5
## A driveway or path ending this close to a wall puts a door there. Real meters.
const PATH_END_REACH := 6.0
## Houses this big get a back door. Real square meters.
const BACK_DOOR_AREA := 40.0
## Buildings this big get a wide front entrance. Real square meters.
const BIG_ENTRANCE_AREA := 600.0
const WIDE_DOOR := 2.4
const CREDIT := "© OpenStreetMap contributors, OpenFreeMap, Overture Maps Foundation, Meta, WRI, USGS"
const LAYERS := ["building", "transportation", "landcover", "landuse", "park", "water", "waterway"]
## Outdoor ground drawn from the map. Water stops people walking (bridges and
## other roads over it do not), and woods and parks grow trees.
const AREA_COLORS := {
	"grass": Color("56653f"),
	"park": Color("5b6d43"),
	"wood": Color("3d4830"),
	"water": Color("35586f"),
}
## How many trees grow follows how much of the ground is under trees in real life (see
## canopy_at). Each tree stands for this much of that, about a crown 8 real meters wide.
## The game's own crowns are smaller, so their shade does not add up to the real one, but
## their number does, and even a thick wood stays quick to draw. World units, squared.
const GROUND_PER_TREE := 98.0
## More trees than in real life, everywhere, because Mark asked for it.
const MORE_TREES := 1.1
## Trees off the streets have at most one place in each square of a grid this wide. World units.
const TREE_SPACING := 9.0
## Trees where the map has no kind of area are those of a wood from this share on, and
## those of a yard below it.
const WOODED := 0.6
## The share of the ground taken to be under trees where that is not known, by kind of
## area. A place in several kinds counts as the first of them.
const USUAL_CANOPY := { "wood": 0.8, "park": 0.147, "grass": 0.084, "yard": 0.12 }
## Streets that get a row of trees along each side, between kerb and sidewalk.
const TREE_LINED := ["minor", "tertiary", "secondary"]
## Spacing between the places for street trees, and how wide a strip of ground each row of
## them stands for. World units.
const STREET_TREE_STEP := 18.0
const STREET_TREE_STRIP := 11.0
## The share of the ground taken to be under trees along a street where that is not known.
const USUAL_STREET_CANOPY := 0.354
## Street trees keep this far from other trees. World units.
const STREET_TREE_GAP := 6.0
## Where trees are mapped one by one, no street trees are made up this close to
## one. World units.
const MAPPED_TREE_REACH := 20.0
const MAX_TREE_CHANCE := 0.95
## Kinds of fence, the first three from Overture: kind -> [height, thickness], world units.
const FENCE_SHAPES := { "fence": [1.4, 0.1], "wall": [1.7, 0.3], "hedge": [1.5, 0.7],
	# Around backyards, and a porch's railing.
	"privacy": [1.7, 0.14], "picket": [1.1, 0.12], "chain": [1.35, 0.08], "railing": [0.9, 0.12],
	# Around the yards of warehouses.
	"screen": [2.4, 0.08] }
## Building classes from Overture that count as houses.
const HOUSE_CLASSES := ["house", "detached", "semidetached_house", "terrace", "residential", "bungalow", "cabin", "farm", "static_caravan"]
## Microseconds a frame spent planning houses ahead of the player.
const PLAN_BUDGET_USEC := 2000
## Kinds of area that are not drawn, only used to grow trees.
const HIDDEN_AREAS := ["yard"]
const TRUNK_RADIUS := 0.35
## How wide the water of a waterway is that the map only has as a line. Real meters.
const STREAM_WIDTHS := { "stream": 2.2, "ditch": 1.2, "drain": 1.2, "canal": 6.0, "river": 9.0 }
## Those too deep to wade. Streams and ditches are shallow.
const DEEP_STREAMS := ["canal", "river"]

## Latitude and longitude of the origin.
var lat := 0.0
var lon := 0.0
var credit := CREDIT
## True when no more tiles will come, so missing ones count as empty.
var fixed := false
## True for one that add_tile() gives only what a map on paper would show: ground, streets,
## paths and buildings. That takes far less time and memory, but no chunk can be built from it.
var only_outlines := false
## Furniture is laid out from this, so it is different every run. See begin_run().
var run_seed := 0
## Nobody leaves this area. Unlimited on a real map.
var limits := Rect2(-1.0e7, -1.0e7, 2.0e7, 2.0e7)

## One outline per building, as points on the ground. A building's index is its id.
var buildings: Array[PackedVector2Array] = []
var bounds: Array[Rect2] = []
## The chunk that builds each building: the one holding its middle.
var owners: Array[Vector2i] = []
## Buildings traced from imagery, which OpenStreetMap lacks: id -> the tile each came with.
var _traced := {}
## { "rect": Rect2, "height": float, "color": Color }
var crates: Array[Dictionary] = []

## Each building's walls, as { "a", "b", "door": bool, "building": int }, worked
## out when first needed. Null until then.
var _walls: Array = []
## Building id -> its HousePlan, or null when it is not divided into rooms.
var _plans := {}
## Plans being worked on, by building id.
var _drafts := {}
## The windows on each floor of each building.
var _windows := {}
## Finished Furniture of each building, or null, and what is not finished yet.
var _furniture := {}
var _furnishing := {}
## The navmesh points on the edges between chunks: (axis, line) -> places along it.
var _seams := {}
## Chunks whose houses are all planned.
var _planned := {}
## What the last add_tile() is done with (see clear_up()).
var _used_up: Array[Object] = []
## Ids of buildings whose inner walls come from a drawn floor plan.
var fixed_plans := {}
## Chunk -> ids of buildings that reach into it.
var _chunk_buildings := {}
## Chunk -> road pieces cut to fit it: { "points", "width", "footpath", "slabs",
## "made" }, where `made` is "walk" or "join" for sidewalks that are made up (see
## SidewalkMaker), "driveway" for driveways that are, and else empty.
var _chunk_roads := {}
## Chunk -> the slabs drawn for the sidewalks among those.
var _chunk_slabs := {}
## Chunk -> made-up driveways that reach into it, whole (see DrivewayMaker).
var _chunk_driveways := {}
## Chunk -> ids of crates that reach into it.
var _chunk_crates := {}
## Chunk -> outdoor areas cut to fit it: { "kind", "polygon" }.
var _chunk_areas := {}
## Chunk -> streams cut to fit it: { "points", "width" }.
var _chunk_streams := {}
## Chunk -> the middle lines of the rivers near it.
var _chunk_flows := {}
## Chunk -> water people cannot cross (water with roads cut out), and trees:
## { "at": Vector2, "radius": float, "height": float, "kind": String }.
## Kept once every tile they depend on is read.
var _water_cache := {}
var _tree_cache := {}
var _ground_tree_cache := {}
## The same for chunks and buildings whose tiles are not all read, forgotten when the next
## one is. Without these, everyone who asks about a big building there would have it
## planned and furnished again, which takes over half a second in a browser.
var _trees_for_now := {}
var _ground_trees_for_now := {}
var _walls_for_now := {}
var _plans_for_now := {}
var _windows_for_now := {}
var _furniture_for_now := {}
## The furniture of single floors high up, by building and floor, and what is not done yet.
var _furniture_above := {}
var _furnishing_above := {}
## Chunk -> Overture facts about buildings, by a point inside each:
## { "at", "height", "floors", "class", "subtype" }, and businesses:
## { "at", "category", "group", "name" }. Matched to buildings when asked.
var _chunk_facts := {}
var _chunk_places := {}
## Chunk -> hospitals and clinics from the backend's list: { "at", "kind",
## "name" }. Each point is inside its building.
var _chunk_medical := {}
## Chunk -> what was picked for single buildings (see BuildingDetails), by a point inside
## each: { "at", "details" }. The first are what this game is built with. The others are
## the newest, which can have changed since.
var _chunk_shapes := {}
var _chunk_details := {}
## Chunk -> pieces of walkways that lead to buildings.
var _chunk_walkways := {}
## Chunk -> the porches that reach into it, and building -> its own.
var _chunk_porches := {}
var _porches := {}
## Building id -> its newest details, once matched or changed here.
var _saved_details := {}
## Spots in buildings that the real place does not have any more.
var _gone: Array[Vector2] = []
## Chunk -> what the map says buildings are made of outside: { "at", "facade" }.
var _chunk_facades := {}
## Chunk -> fences that start in it: { "points", "kind", "bounds" }, and for those of
## made-up backyards also "made" and "tint".
var _chunk_data_fences := {}
## Chunk -> every fence that reaches into it.
var _chunk_fences_reaching := {}
## Tiles Overture has answered for, so missing fences mean there are none.
var _overture_tiles := {}
## Building id -> its facts, once matched.
var _facts := {}
## Building -> what look_of() says, once it is final, and the porches it gets by itself.
var _looks := {}
var _made_porches := {}
## Chunk -> trees mapped one by one in OpenStreetMap: { "at", "place" }, where
## `place` names the spot for PlaceSeed.
var _chunk_mapped_trees := {}
## Chunk -> places along its streets that may get a tree: { "at", "place",
## "street", "tile" }.
var _chunk_street_tree_places := {}
## Tile -> { "grid", "values" }: percent of the ground under trees (see the backend's canopy.js).
var _canopy := {}
## Chunk -> its Grove, grown ahead in idle frames and taken when it is built.
var _groves := {}
## Chunk -> its PlantBed, grown ahead in idle frames and taken when it is built.
var _plant_beds := {}
## Chunk -> door clues: { "point": Vector2, "entrance": bool }.
var _chunk_clues := {}
## Chunk -> street objects standing in it, and crosswalks (see StreetObjects).
var _chunk_objects := {}
var _chunk_crossings := {}
## Chunk -> lines painted along its streets, cut to fit it (see LaneLines).
var _chunk_lane_lines := {}
## Chunk -> curbs along its streets, cut to fit it (see CurbMaker).
var _chunk_curbs := {}
## Chunk -> places where a made-up bench or trash can may stand, and those that
## turned out to have room (see StreetFurniture).
var _chunk_furniture_places := {}
var _street_furniture_cache := {}
## Chunk -> the stretches of cable whose middle is in it, and the ends of those that go on
## in the next tile (see PowerLines).
var _chunk_cables := {}
var _chunk_open_ends := {}
## Chunk -> cars that may stand in it, and those that do, kept once every tile
## they depend on is read (see Cars).
var _chunk_car_places := {}
var _car_cache := {}
## Cars put there during this run, like those in cars_in(). Add them with Town.park().
var parked: Array[Dictionary] = []
## What was searched in this run: the key of each container (see Containers) -> whether it
## is empty now. Furniture and cars are drawn by it.
var searched := {}
var _chunk_garage_cars := {}
## Building -> its garage, as GarageMaker makes them: a room of a house, or the whole
## building.
var garages := {}
## Small buildings that belong to a home nearby: its garage, or else a shed.
var outbuildings := {}
## House -> its made-up backyard, as BackyardMaker makes them.
var backyards := {}
## Chunk -> backyards that reach into it.
var _chunk_backyards := {}
## Chunk -> lots for parking that reach into it, and the lines painted there (see Grounds).
var _chunk_lots := {}
var _chunk_lot_lines := {}
## Tiles read so far.
var _tiles := {}
## How high the land and every building's floor is.
var ground: Terrain
## Where roads and paths run on a deck above the land or the water.
var bridges: Bridges
## Rivers, lakes and streams as they are drawn and walked in.
var waters: Waters


## `height` is how high the place is above sea level, in real meters. Without it the world
## is level (see Terrain.datum).
func _init(at_lat := 0.0, at_lon := 0.0, height := NAN) -> void:
	lat = at_lat
	lon = at_lon
	ground = Terrain.new(self)
	ground.datum = height
	bridges = Bridges.new(self)
	waters = Waters.new(self)


## A small walled yard with one house and crates, for when no map can load.
static func offline_yard(rng: RandomNumberGenerator) -> WorldMap:
	var world := WorldMap.new()
	world.fixed = true
	world.credit = ""
	world.limits = Rect2(-30, -30, 60, 60)
	var plan := FileAccess.get_file_as_string("res://map/houses/offline_house.txt")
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
	return tiles_needed(chunk).is_empty()


## The tiles a chunk still waits for: those around it, and those that hold the rest of
## a bridge that a tile's edge cut off, as the deck's height depends on both its ends.
func tiles_needed(chunk: Vector2i) -> Array[Vector2i]:
	var needed := missing_tiles(chunk_rect(chunk).grow(CHUNK_MARGIN))
	for end in bridges.loose_ends(chunk):
		for at in missing_tiles(Rect2(end, Vector2.ZERO)):
			if not needed.has(at):
				needed.append(at)
	return needed


## Counts a tile that could not be loaded as empty land.
func skip_tile(at: Vector2i) -> void:
	_finish_tile(at)


func _finish_tile(at: Vector2i) -> void:
	# Plans begun without this tile may lack a door or a garage.
	for begun: Dictionary in [_drafts, _furnishing]:
		for id: int in begun.keys():
			if not _settled(owners[id]):
				begun.erase(id)
	_tiles[at] = true
	ground.forget_unsettled()
	bridges.forget_unsettled()
	waters.forget_unsettled()
	for made: Dictionary in [_trees_for_now, _ground_trees_for_now, _walls_for_now, _plans_for_now, _windows_for_now, _furniture_for_now, _furniture_above, _furnishing_above]:
		made.clear()


## Reads the buildings and roads of one tile into the world.
## `entrances` holds doors marked in OpenStreetMap as [lat, lon, kind], if known.
## `overture` is what the backend's Overture route gave for the tile, if anything,
## and `medical` the same for its list of hospitals and clinics. `picked` holds what was
## picked for single buildings, as "building_shapes" and "building_details".
func add_tile(at: Vector2i, tile: VectorTile, budget: FrameBudget = null, entrances: Array = [], overture: Dictionary = {}, canopy: Dictionary = {}, medical: Dictionary = {}, picked: Dictionary = {}) -> void:
	if canopy.get("available", false) and canopy.get("values") is Array and int(canopy.get("grid", 0)) > 0:
		_canopy[at] = { "grid": int(canopy.grid), "values": canopy.values }
	if _tiles.has(at):
		return
	ground.add_tile(at, picked.get("elevation", {}))
	# First, as much of what follows depends on what is a house.
	_file_details(picked.get("building_shapes", {}), _chunk_shapes)
	_file_details(picked.get("building_details", {}), _chunk_details)
	var tile_rect := tile_rect_of(at)
	var tile_polygon := _rect_polygon(tile_rect)
	var edge_buildings: Array[PackedVector2Array] = []
	var names := {} # of this tile's buildings
	if tile.layers.has("building"):
		var layer: Dictionary = tile.layers.building
		var extent := float(layer.extent)
		for feature: Dictionary in layer.features:
			for ring: PackedVector2Array in feature.parts:
				if not VectorTile.is_outer_ring(ring):
					continue # courtyards are left open
				var outline := PackedVector2Array()
				for point in ring:
					outline.append(_tile_point(at, point / extent))
				# Tiles overlap at the edges. Keep each building in one tile only.
				var middle := _middle(ring) / extent
				if middle.x < 0.0 or middle.y < 0.0 or middle.x >= 1.0 or middle.y >= 1.0:
					edge_buildings.append(outline)
					continue
				outline = _tidy(outline)
				if outline.size() >= 3 and _area(outline) >= MIN_BUILDING_AREA * SCALE * SCALE:
					if not tile_rect.grow(-TRACED_REACH).encloses(_bounds_of(outline)):
						for id in _overlapping(outline).filter(func(other: int) -> bool: return _traced.has(other)):
							_drop_building(id) # the next tile's, read before this one
					names[_add_building(outline)] = PlaceSeed.name_line(at, ring)
				# After each one: a single feature can hold all the houses of a town.
				if budget:
					await budget.check()
	_add_missing_buildings(picked.get("building_shapes", {}), names, edge_buildings, tile_rect)
	# Rivers and lakes, to find where roads cross them.
	var wet: Array[PackedVector2Array] = []
	var wet_boxes: Array[Rect2] = []
	if tile.layers.has("water"):
		var layer: Dictionary = tile.layers.water
		var extent := float(layer.extent)
		for feature: Dictionary in layer.features:
			if feature.shape != VectorTile.Shape.POLYGON:
				continue
			for ring: PackedVector2Array in feature.parts:
				if VectorTile.is_outer_ring(ring) and ring.size() >= 3:
					var outline := PackedVector2Array()
					for point in ring:
						outline.append(_tile_point(at, point / extent))
					wet.append(outline)
					wet_boxes.append(_bounds_of(outline))
	var wet_lines: Array[PackedVector2Array] = []
	if tile.layers.has("waterway"):
		var layer: Dictionary = tile.layers.waterway
		var extent := float(layer.extent)
		for feature: Dictionary in layer.features:
			var kind: String = str(feature.props.get("class", ""))
			if feature.shape != VectorTile.Shape.LINE or not STREAM_WIDTHS.has(kind) or str(feature.props.get("brunnel", "")) == "tunnel":
				continue
			var width: float = STREAM_WIDTHS[kind] * SCALE
			for line: PackedVector2Array in feature.parts:
				var points := PackedVector2Array()
				for point in line:
					points.append(_tile_point(at, point / extent))
				for piece in Geometry2D.intersect_polyline_with_polygon(points, tile_polygon):
					# In a river or a lake a line only says which way the water flows.
					var dry: Array[PackedVector2Array] = [piece]
					var box := _bounds_of(piece)
					for k in wet.size():
						if wet_boxes[k].intersects(box):
							var left: Array[PackedVector2Array] = []
							for part in dry:
								left.append_array(Geometry2D.clip_polyline_with_polygon(part, wet[k]))
							dry = left
					if kind == "river":
						_file_line(_chunk_flows, piece, { }, Waters.FLOW_REACH)
					for part in dry:
						var deep := DEEP_STREAMS.has(kind)
						# What a river's line has left outside its own outline is mostly a stub.
						if deep and _length_of(part) < width * 2.0:
							continue
						_file_line(_chunk_streams, part, { "width": width, "deep": deep }, width / 2.0 + Waters.BANK + 0.5)
						if deep:
							for outline in Geometry2D.offset_polyline(part, width / 2.0):
								wet_lines.append(outline)
				if budget:
					await budget.check()
	# Roads cross a canal or a river that is only a line on a bridge too.
	for outline in wet_lines:
		wet.append(outline)
		wet_boxes.append(_bounds_of(outline))
	var streets: Array[Dictionary] = []
	var lanes: Array[Dictionary] = [] # driveways, alleys and car parks
	var paved: Array[PackedVector2Array] = []
	var paths: Array[PackedVector2Array] = []
	if tile.layers.has("transportation"):
		var layer: Dictionary = tile.layers.transportation
		var extent := float(layer.extent)
		# Streets first, so sidewalks can be lined up with them.
		var street_grid := {}
		for feature: Dictionary in layer.features:
			var kind: String = str(feature.props.get("class", ""))
			if feature.shape == VectorTile.Shape.LINE and ROAD_WIDTHS.has(kind) and not FOOTPATHS.has(kind):
				for line: PackedVector2Array in feature.parts:
					var points := PackedVector2Array()
					for point in line:
						points.append(_tile_point(at, point / extent))
					var into := lanes if kind == "service" else streets
					if kind != "service":
						var reach := _bounds_of(points).grow(SIDEWALK_REACH * SCALE)
						SidewalkMaker._file(street_grid, streets.size(), reach.position, reach.end)
					into.append({ "points": points, "bounds": _bounds_of(points).grow(SIDEWALK_REACH * SCALE), "half": ROAD_WIDTHS[kind] * SCALE / 2.0,
							"kind": kind, "level": str(feature.props.get("brunnel", "")), "key": PlaceSeed.name_line(at, line),
							"oneway": int(feature.props.get("oneway", 0)), "service": str(feature.props.get("service", "")) })
					# After each line: a single feature can hold all the streets of a town.
					if budget:
						await budget.check()
		for feature: Dictionary in layer.features:
			var kind: String = str(feature.props.get("class", ""))
			if feature.shape != VectorTile.Shape.LINE or not ROAD_WIDTHS.has(kind):
				continue
			var leads_to_door: bool = (kind == "service" and str(feature.props.get("service", "")) == "driveway") \
					or (kind == "path" and DOOR_PATHS.has(str(feature.props.get("subclass", ""))))
			for line: PackedVector2Array in feature.parts:
				var points := PackedVector2Array()
				for point in line:
					points.append(_tile_point(at, point / extent))
				if leads_to_door:
					for end in [points[0], points[-1]]:
						if tile_rect.has_point(end):
							_add_clue(end, false)
				var level := str(feature.props.get("brunnel", ""))
				# A sidewalk on a bridge has a deck of its own, and is not laid in slabs.
				if kind == "path" and SLAB_PATHS.has(str(feature.props.get("subclass", ""))) and level != "bridge":
					paved.append(points)
					continue # for SidewalkMaker, below
				if kind == "path":
					points = _beside_street(points, streets, street_grid, ROAD_WIDTHS.path * SCALE / 2.0)
				if FOOTPATHS.has(kind):
					paths.append(points)
				# Each tile keeps only its own part of a road, then each chunk its own.
				var width: float = ROAD_WIDTHS[kind] * SCALE
				for piece in Geometry2D.intersect_polyline_with_polygon(points, tile_polygon):
					if piece.size() < 2:
						continue
					if level == "tunnel":
						_add_road(piece, width, FOOTPATHS.has(kind))
						continue
					# A road is a bridge where the map says so, and wherever it crosses a river
					# or a lake.
					var parts: Array = [[piece, true]] if level == "bridge" else Bridges.split_at_water(piece, wet, wet_boxes)
					for k in parts.size():
						var part: PackedVector2Array = parts[k][0]
						if part.size() >= 2:
							_add_road(part, width, FOOTPATHS.has(kind), false, "",
									bridges.add(part, width, kind, FOOTPATHS.has(kind), tile_rect, hash([PlaceSeed.name_line(at, line), k])) if parts[k][1] else -1)
				if budget:
					await budget.check()
	var made_up: Array[Vector2] = [] # buildings with something picked for them
	for row: Variant in picked.get("building_shapes", {}).get("buildings", []):
		if row is Dictionary and BuildingDetails._is_spot(row.get("c")):
			made_up.append(_lon_lat(row.c))
			for line: Array in BuildingDetails.read(row).get("sidewalks", []):
				paved.append(PackedVector2Array(line.map(_lon_lat)))
	for layer_name: String in ["landcover", "landuse", "park", "water"]:
		if not tile.layers.has(layer_name):
			continue
		var layer: Dictionary = tile.layers[layer_name]
		var extent := float(layer.extent)
		for feature: Dictionary in layer.features:
			var kind := _area_kind(layer_name, str(feature.props.get("class", "")))
			if feature.shape != VectorTile.Shape.POLYGON or kind.is_empty():
				continue
			var outer := PackedVector2Array()
			var holes: Array[PackedVector2Array] = []
			for ring: PackedVector2Array in feature.parts:
				var points := PackedVector2Array()
				for point in ring:
					points.append(_tile_point(at, point / extent))
				if VectorTile.is_outer_ring(ring):
					await _add_area(kind, outer, holes, tile_polygon, budget)
					outer = points
					holes = []
				else:
					holes.append(points)
			await _add_area(kind, outer, holes, tile_polygon, budget)
			if budget:
				await budget.check()
	for entrance: Array in entrances:
		var spot := from_lat_lon(float(entrance[0]), float(entrance[1]))
		if not tile_rect.has_point(spot):
			continue
		if entrance.size() > 2 and str(entrance[2]) == "tree":
			_chunk_mapped_trees.get_or_add(chunk_of(spot), []).append({ "at": spot, "place": [float(entrance[0]), float(entrance[1])] })
		else:
			_add_clue(spot, true)
	if only_outlines:
		if overture.get("available", false):
			await _add_overture(at, overture, tile_rect, names, budget)
		for line in paved:
			for piece in Geometry2D.intersect_polyline_with_polygon(line, tile_polygon):
				if piece.size() >= 2:
					_add_road(piece, SidewalkMaker.WIDTH, true)
			if budget:
				await budget.check()
		_finish_tile(at)
		return
	var mapped: StreetObjects = null
	if overture.get("available", false):
		await _add_overture(at, overture, tile_rect, names, budget)
		mapped = await _add_street_objects(at, tile, overture.get("street", []), budget)
	var crossings: Array[Dictionary] = []
	if mapped:
		crossings = mapped.crossings
	var maker := SidewalkMaker.new()
	await maker.make(self, tile_rect, streets + lanes, paved, crossings, edge_buildings, budget)
	for lines: Array in [[maker.mapped_walks, ""], [maker.walks, "walk"], [maker.joins, "join"]]:
		for line: PackedVector2Array in lines[0]:
			_add_road(line, SidewalkMaker.WIDTH, true, true, lines[1])
			if budget:
				await budget.check()
		paths.append_array(lines[0])
	var slabs := SidewalkSlabs.new()
	await slabs.lay(maker.chains, budget)
	for piece in slabs.pieces:
		_chunk_slabs.get_or_add(chunk_of(piece.bounds.get_center()), []).append(piece)
		if budget:
			await budget.check()
	var roads := mapped
	if not roads: # its roads and junctions are known all the same
		roads = StreetObjects.new()
		await roads.place(self, [], tile, at, budget)
	var lane_lines := LaneLines.new()
	await lane_lines.make(roads, tile_rect, budget)
	for line in lane_lines.lines:
		_add_lane_line(line)
		if budget:
			await budget.check()
	# Before the driveways, which need to know what is a house.
	for row: Dictionary in medical.get("places", []):
		var spot := _lon_lat(row.c)
		_chunk_medical.get_or_add(chunk_of(spot), []).append({ "at": spot, "kind": str(row.kind), "name": str(row.n) })
	# Before the driveways, which keep off them.
	var public := made_up.duplicate()
	for row: Dictionary in overture.get("buildings", []) if overture.get("available", false) else []:
		if row.has("c") and Decorations.PORCHES.has(str(row.get("st", ""))):
			public.append(_lon_lat(row.c))
	for spot: Vector2 in public:
		var id := building_at(spot)
		# Near the edge of the tile, streets that are not read yet may be closer.
		if id >= 0 and not _made_porches.has(id) and tile_rect.grow(-WalkwayMaker.LONGEST).encloses(bounds[id]) and not shape_of(id).has("by_hand"):
			_made_porches[id] = Decorations.porch_of(self, id)
			_walls_for_now.erase(id)
			made_up.append(spot)
		if budget:
			await budget.check()
	for spot in made_up:
		var id := building_at(spot)
		if id < 0 or _porches.has(id):
			continue
		var porch := Porch.of(self, id)
		if porch and not shape_of(id).has("door") and _is_in_street(porch):
			porch = null
			_made_porches.erase(id) # nor a walkway
		if porch:
			_add_porch(id, porch)
			paths.append(porch.middle_line())
	var walkway_maker := WalkwayMaker.new()
	await walkway_maker.make(self, made_up, streets, maker.mapped_walks + maker.walks, budget)
	for walkway in walkway_maker.walkways:
		_add_walkway(walkway)
		paths.append(walkway.points)
	# Not among the paths, which the kerb goes down for.
	for pavement in walkway_maker.pavements:
		_add_walkway(pavement)
	var grounds := Grounds.new()
	grounds.put(self, picked.get("building_shapes", {}).get("buildings", []))
	_add_grounds(grounds)
	var driveway_maker := DrivewayMaker.new()
	await driveway_maker.make(self, tile_rect, names, edge_buildings, streets, lanes, paths, budget)
	for id in driveway_maker.outbuildings:
		outbuildings[id] = true
	for garage in driveway_maker.garages:
		_add_garage(garage)
		if budget:
			await budget.check()
	for driveway in driveway_maker.driveways:
		_add_driveway(driveway)
		if budget:
			await budget.check()
	var curb_maker := CurbMaker.new()
	await curb_maker.make(roads, paths, driveway_maker.driveways, tile_rect, budget)
	for curb in curb_maker.curbs:
		_add_curb(curb)
		if budget:
			await budget.check()
	# After the driveways and garages, which have first pick of the lot.
	var fences: Array[PackedVector2Array] = []
	for row: Dictionary in overture.get("fences", []):
		fences.append_array(_geo_lines(row.get("g")))
	for fence in grounds.fences:
		fences.append(fence.points)
	var backyard_maker := BackyardMaker.new()
	await backyard_maker.make(self, driveway_maker, tile_rect, fences, budget)
	for yard in backyard_maker.yards:
		_add_backyard(yard)
		if budget:
			await budget.check()
	var ways: Array[Array] = grounds.under.duplicate()
	for line in paths:
		ways.append([line, SidewalkMaker.WIDTH / 2.0, _bounds_of(line).grow(6.0)])
		if budget:
			await budget.check()
	for driveway in driveway_maker.driveways:
		# As wide all along as at the kerb.
		ways.append([driveway.points, driveway.half + DrivewayMaker.FLARE, _bounds_of(driveway.points).grow(driveway.half + 3.0)])
	for yard in backyard_maker.yards:
		for fence: Dictionary in yard.fences:
			fences.append(fence.points)
	var power_lines := PowerLines.new()
	await power_lines.make(streets, roads, driveway_maker, ways, fences, _given_poles(picked.get("building_shapes", {})), tile_rect, budget)
	_add_power_lines(power_lines)
	if mapped:
		for place in await StreetFurniture.places(streets, mapped, ways, tile_rect, budget):
			_chunk_furniture_places.get_or_add(chunk_of(place.at), []).append(place)
	if budget:
		await budget.check()
	for id: int in names:
		# As for porches: near the edge of the tile, not all is known yet.
		if not is_house(id) and tile_rect.grow(-WalkwayMaker.LONGEST).encloses(bounds[id]) and not shape_of(id).has("by_hand"):
			grounds.make_up(self, id)
			_walls_for_now.erase(id)
		if budget:
			await budget.check()
	for place in grounds.places:
		_chunk_furniture_places.get_or_add(chunk_of(place.at), []).append(place)
	for street in streets:
		_find_street_tree_places(street, tile_rect)
		for place in Cars.places([street], tile_rect):
			_chunk_car_places.get_or_add(chunk_of(place.at), []).append(place)
		if budget:
			await budget.check()
	# Only now, so nothing builds on a half-read tile.
	if budget:
		_used_up = [maker, slabs, backyard_maker, driveway_maker, lane_lines, curb_maker, power_lines, roads]
	_finish_tile(at)


## Lets go of what add_tile() needed only while it read. Afterwards, because a tile that
## is finished must not keep anyone waiting.
func clear_up(budget: FrameBudget) -> void:
	for done in _used_up:
		await budget.let_go_of(done)
	_used_up.clear()


func _add_building(outline: PackedVector2Array) -> int:
	var id := buildings.size()
	var rect := _bounds_of(outline)
	buildings.append(outline)
	bounds.append(rect)
	owners.append(chunk_of(_middle(outline)))
	_walls.append(null)
	_keep_sidewalks_out(outline, rect)
	_keep_driveways_out(outline, rect)
	for chunk in chunks_in(rect):
		if not _chunk_buildings.has(chunk):
			_chunk_buildings[chunk] = PackedInt32Array()
		_chunk_buildings[chunk].append(id)
	return id


## Adds the buildings that the map lacks and someone outlined by hand. Once the map has one
## too, the map's stays and the rest of what was picked goes to it. Only the parts of a
## building that was split by hand replace the map's. `names` holds this tile's own buildings
## and `edges` its neighbors', so which tile was read first is no matter.
func _add_missing_buildings(shapes: Dictionary, names: Dictionary, edges: Array[PackedVector2Array], tile_rect: Rect2) -> void:
	var drawn := []
	for row: Variant in shapes.get("buildings", []):
		var shape := BuildingDetails.read(row)
		if shape.has("gone"):
			_gone.append(_lon_lat(row.c))
			_drop_mapped(_gone[-1], names)
		if not shape.has("outline") or not BuildingDetails._is_spot(row.get("c")):
			continue
		var outline := _tidy(PackedVector2Array(shape.outline.map(_lon_lat)))
		if outline.size() < 3 or not tile_rect.has_point(_middle(outline)):
			continue
		drawn.append([outline, row.c])
		if shape.has("part_of"):
			_drop_mapped(_lon_lat(shape.part_of), names)
	var mapped := names.duplicate() # as parts of one building touch each other
	for building: Array in drawn:
		var outline: PackedVector2Array = building[0]
		var others := _overlapping(outline)
		if others.any(func(id: int) -> bool: return mapped.has(id)) or edges.any(func(edge: PackedVector2Array) -> bool:
			return not Geometry2D.intersect_polygons(outline, edge).is_empty()):
			continue # already there
		for id in others.filter(func(other: int) -> bool: return _traced.has(other)):
			_drop_building(id)
		names[_add_building(outline)] = [building[1]]


## Takes out the map's own building at a spot.
func _drop_mapped(spot: Vector2, names: Dictionary) -> void:
	for id in buildings_near(Rect2(spot, Vector2.ZERO)):
		if names.has(id) and Geometry2D.is_point_in_polygon(spot, buildings[id]):
			names.erase(id)
			_drop_building(id)


## The buildings that an outline runs into.
func _overlapping(outline: PackedVector2Array) -> Array[int]:
	var found: Array[int] = []
	for id in buildings_near(_bounds_of(outline)):
		if not Geometry2D.intersect_polygons(outline, buildings[id]).is_empty():
			found.append(id)
	return found


## True for a building that makes room for one traced in the tile `at`. Of two traced
## in different tiles, the one in the first tile stays, whichever was read first, so
## that everyone in a game has the same one.
func _gives_way(id: int, at: Vector2i) -> bool:
	return _traced.has(id) and at < _traced[id]


## Takes a building out before anything is built of it: no chunk is, until the tiles
## around it have been read. Its id stays, as the others must keep theirs.
func _drop_building(id: int) -> void:
	_traced.erase(id)
	for driveway in driveways_near(bounds[id].grow(DrivewayMaker.LONGEST)):
		if driveway.house == id:
			_drop_driveway(driveway)
	for chunk in chunks_in(bounds[id]):
		var kept := PackedInt32Array()
		for other in _chunk_buildings[chunk]:
			if other != id:
				kept.append(other)
		_chunk_buildings[chunk] = kept


## Cuts made-up sidewalks back from a building that was read after them, as one
## traced from imagery just past the edge of their tile.
func _keep_sidewalks_out(outline: PackedVector2Array, rect: Rect2) -> void:
	for chunk in chunks_in(rect.grow(SidewalkMaker.WIDTH)):
		var made: Array = roads_in(chunk).filter(func(road: Dictionary) -> bool:
			return ["walk", "join"].has(road.made) and _bounds_of(road.points).grow(road.width).intersects(rect))
		if _chunk_slabs.has(chunk):
			_chunk_slabs[chunk] = SidewalkSlabs.cut_away(_chunk_slabs[chunk], outline, rect)
		for road: Dictionary in made:
			_chunk_roads[chunk].erase(road)
			var lines: Array[PackedVector2Array] = [road.points]
			for around in Geometry2D.offset_polygon(outline, road.width / 2.0 + SidewalkMaker.WALL_GAP):
				var left: Array[PackedVector2Array] = []
				for line in lines:
					left.append_array(Geometry2D.clip_polyline_with_polygon(line, around))
				lines = left
			for line in lines:
				if line.size() >= 2:
					var cut := road.duplicate()
					cut.points = line
					_chunk_roads[chunk].append(cut)


## Takes away made-up driveways that a building read after them stands on. Those
## of its own tile are made later, so this is one from the next tile.
func _keep_driveways_out(outline: PackedVector2Array, rect: Rect2) -> void:
	for driveway in driveways_near(rect):
		if not Geometry2D.intersect_polygons(driveway.outline, outline).is_empty():
			_drop_driveway(driveway)


func _drop_driveway(driveway: Dictionary) -> void:
	for chunk in chunks_in(driveway.bounds):
		_chunk_driveways[chunk].erase(driveway)
		_chunk_roads[chunk] = roads_in(chunk).filter(func(road: Dictionary) -> bool: return not is_same(road.get("driveway"), driveway))


func _add_walkway(walkway: Dictionary) -> void:
	_add_road(walkway.points, walkway.width, true, false, "walkway")
	for piece: Dictionary in walkway.pieces:
		for chunk in chunks_in(piece.bounds):
			_chunk_walkways.get_or_add(chunk, []).append(piece)


func _add_porch(id: int, porch: Porch) -> void:
	_porches[id] = porch
	# So that nothing grows or is put there.
	_add_road(porch.middle_line(), porch.half * 2.0, true, false, "porch")
	for chunk in chunks_in(porch.bounds.grow(2.0)):
		_chunk_porches.get_or_add(chunk, []).append(porch)


## True when a made-up porch would stand on a street or a sidewalk along one.
func _is_in_street(porch: Porch) -> bool:
	for chunk in chunks_in(porch.bounds):
		for road: Dictionary in roads_in(chunk):
			if road.footpath and not road.made in ["walk", "join"]:
				continue
			for line in Geometry2D.offset_polyline(road.points, road.width / 2.0):
				if not Geometry2D.intersect_polygons(line, porch.outline).is_empty():
					return true
	return false


## What stands before a building's front door, or null.
func porch_of(id: int) -> Porch:
	return _porches.get(id)


func porches_near(rect: Rect2) -> Array[Porch]:
	var found: Array[Porch] = []
	for chunk in chunks_in(rect):
		for porch: Porch in _chunk_porches.get(chunk, []):
			if porch.bounds.intersects(rect, true) and not found.has(porch):
				found.append(porch)
	return found


## How high someone on a porch at a spot stands, or -INF where there is none.
func porch_top(spot: Vector2) -> float:
	var top := -INF
	for porch: Porch in _chunk_porches.get(chunk_of(spot), []):
		var up := porch.height_at(spot)
		if up > 0.0:
			top = maxf(top, ground.floor_of(porch.building) + up)
	return top


## How high above its building's floor a porch lifts someone at a spot.
func porch_height(spot: Vector2) -> float:
	var height := 0.0
	for porch: Porch in _chunk_porches.get(chunk_of(spot), []):
		height = maxf(height, porch.height_at(spot))
	return height


## Straight pieces of the walkways that reach into a chunk, as WalkwayMaker makes them.
func walkways_in(chunk: Vector2i) -> Array:
	return _chunk_walkways.get(chunk, [])


## Adds a made-up driveway, unless a building of a tile read before is in its way.
func _add_driveway(driveway: Dictionary) -> void:
	for id in buildings_near(driveway.bounds):
		if not Geometry2D.intersect_polygons(driveway.outline, buildings[id]).is_empty():
			return
	# The way in is wider.
	var mouth := PackedVector2Array([driveway.points[0], driveway.kerb + driveway.out * DrivewayMaker.FLARE_LENGTH])
	for chunk in chunks_in(driveway.bounds):
		_chunk_driveways.get_or_add(chunk, []).append(driveway)
		for part: Array in [[driveway.points, driveway.width], [mouth, driveway.width + DrivewayMaker.FLARE * 2.0]]:
			for piece in Geometry2D.intersect_polyline_with_polygon(part[0], _rect_polygon(chunk_rect(chunk))):
				if piece.size() >= 2:
					_chunk_roads.get_or_add(chunk, []).append({ "points": piece, "width": part[1], "footpath": false, "slabs": false,
							"made": "driveway", "driveway": driveway })


## Adds a garage as DrivewayMaker makes them: a room of a house, a mapped building or
## one that is made up.
func _add_garage(garage: Dictionary) -> void:
	if garage.attached:
		buildings[garage.building] = GarageMaker.with_corners(buildings[garage.building], garage.shape)
	garages[garage.building] = garage
	for car: Dictionary in garage.cars:
		_chunk_garage_cars.get_or_add(chunk_of(car.at), []).append(car)


## Made-up driveways that reach into a chunk, as DrivewayMaker makes them.
func driveways_in(chunk: Vector2i) -> Array:
	return _chunk_driveways.get(chunk, [])


func driveways_near(rect: Rect2) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for chunk in chunks_in(rect):
		for driveway: Dictionary in driveways_in(chunk):
			if driveway.bounds.intersects(rect) and not found.any(func(other: Dictionary) -> bool: return is_same(other, driveway)):
				found.append(driveway)
	return found


## Adds what Grounds has for the lots of a tile's buildings, all but what it made up.
func _add_grounds(grounds: Grounds) -> void:
	for lot in grounds.lots:
		for chunk in chunks_in(lot.bounds):
			_chunk_lots.get_or_add(chunk, [] as Array[Dictionary]).append(lot)
	for line in grounds.lines:
		_chunk_lot_lines.get_or_add(chunk_of((line[0] + line[1]) / 2.0), [] as Array[PackedVector2Array]).append(line)
	for car in grounds.cars:
		_chunk_garage_cars.get_or_add(chunk_of(car.at), []).append(car)
	for fence in grounds.fences:
		_add_fence(fence)
	for object in grounds.objects:
		_chunk_objects.get_or_add(chunk_of(object.at), []).append(object)


func lots_in(chunk: Vector2i) -> Array[Dictionary]:
	return _chunk_lots.get(chunk, [] as Array[Dictionary])


func lot_lines_in(chunk: Vector2i) -> Array[PackedVector2Array]:
	return _chunk_lot_lines.get(chunk, [] as Array[PackedVector2Array])


func _add_backyard(yard: Dictionary) -> void:
	backyards[yard.house] = yard
	for chunk in chunks_in(yard.bounds):
		_chunk_backyards.get_or_add(chunk, []).append(yard)
	for fence: Dictionary in yard.fences:
		_add_fence(fence)
	for thing: Dictionary in yard.things:
		_chunk_objects.get_or_add(chunk_of(thing.at), []).append(thing)


## Made-up backyards that reach into a chunk, as BackyardMaker makes them.
func backyards_in(chunk: Vector2i) -> Array:
	return _chunk_backyards.get(chunk, [])


## True on a backyard's patio or porch, or the stone around its pool, or within
## `margin` of one. Nothing grows there.
func _near_yard_floor(spot: Vector2, margin: float) -> bool:
	for chunk in chunks_in(Rect2(spot, Vector2.ZERO).grow(margin)):
		for lot in lots_in(chunk):
			if lot.bounds.grow(margin).has_point(spot) and (Geometry2D.is_point_in_polygon(spot, lot.outline) or _distance_to_outline(spot, lot.outline) < margin):
				return true
		for yard: Dictionary in backyards_in(chunk):
			if not yard.bounds.grow(margin).has_point(spot):
				continue
			for part: Array in [[yard.patio, "outline"], [yard.pool, "around"]]:
				if not part[0].is_empty() and (Geometry2D.is_point_in_polygon(spot, part[0][part[1]]) or _distance_to_outline(spot, part[0][part[1]]) < margin):
					return true
	return false


## `bridge` is the number of the bridge that carries it (see Bridges), or -1 on the ground.
func _add_road(points: PackedVector2Array, width: float, footpath: bool, slabs := false, made := "", bridge := -1) -> void:
	for chunk in chunks_in(_bounds_of(points)):
		for piece in Geometry2D.intersect_polyline_with_polygon(points, _rect_polygon(chunk_rect(chunk))):
			if piece.size() >= 2:
				if not _chunk_roads.has(chunk):
					_chunk_roads[chunk] = []
				_chunk_roads[chunk].append({ "points": piece, "width": width, "footpath": footpath, "slabs": slabs, "made": made, "bridge": bridge })


## A footpath with its points near a street moved to a set distance from it,
## kerb plus verge. Points are moved one by one, so paths that share a point
## (a sidewalk and its crossing) still meet. `street_grid` holds the numbers of the
## streets whose bounds reach into each cell, as SidewalkMaker files them.
static func _beside_street(points: PackedVector2Array, streets: Array[Dictionary], street_grid: Dictionary, half_width: float) -> PackedVector2Array:
	# Points every few meters, so a long straight sidewalk follows its street.
	var dense := PackedVector2Array()
	for i in points.size():
		if i > 0:
			var steps := floori(points[i - 1].distance_to(points[i]) / (4.0 * SCALE))
			for s in range(1, steps + 1):
				dense.append(points[i - 1].lerp(points[i], float(s) / (steps + 1)))
		dense.append(points[i])
	var moved := dense.duplicate()
	for i in dense.size():
		var point := dense[i]
		# Every street nearby pushes the point to its own distance, so a corner
		# ends up clear of both streets.
		var push := Vector2.ZERO
		for n in SidewalkMaker._near(street_grid, Rect2(point, Vector2.ZERO)):
			var street := streets[n]
			if not street.bounds.has_point(point):
				continue
			var line: PackedVector2Array = street.points
			var best := SIDEWALK_REACH * SCALE
			var closest := Vector2.INF
			for j in range(1, line.size()):
				var on := Geometry2D.get_closest_point_to_segment(point, line[j - 1], line[j])
				if on.distance_to(point) < best:
					best = on.distance_to(point)
					closest = on
			var target: float = street.half + VERGE * SCALE + half_width
			# Paths crossing the street, and those already close enough, stay put.
			if closest != Vector2.INF and best > target:
				push += (closest - point) / best * (best - target)
		moved[i] = point + push
	return moved


# --- Overture: building facts, businesses and fences ---

func _lon_lat(pair: Variant) -> Vector2:
	return from_lat_lon(float(pair[1]), float(pair[0]))


## Rings or lines from a GeoJSON geometry, in meters. Polygons give their outer rings.
func _geo_lines(geometry: Variant) -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	if not geometry is Dictionary:
		return lines
	var parts: Array = []
	match str(geometry.get("type", "")):
		"LineString":
			parts = [geometry.coordinates]
		"MultiLineString":
			parts = geometry.coordinates
		"Polygon":
			parts = [geometry.coordinates[0]]
		"MultiPolygon":
			for polygon: Array in geometry.coordinates:
				parts.append(polygon[0])
	for part: Array in parts:
		var points := PackedVector2Array()
		for pair: Variant in part:
			points.append(_lon_lat(pair))
		if points.size() >= 2:
			lines.append(points)
	return lines


func _add_overture(at: Vector2i, data: Dictionary, tile_rect: Rect2, names: Dictionary, budget: FrameBudget = null) -> void:
	_overture_tiles[at] = true
	for row: Dictionary in data.get("buildings", []):
		if budget:
			await budget.check()
		if not row.has("c"):
			continue
		var spot := _lon_lat(row.c)
		_chunk_facts.get_or_add(chunk_of(spot), []).append({ "at": spot, "height": float(row.get("h", 0.0)),
				"floors": int(row.get("f", 0)), "class": str(row.get("cl", "")), "subtype": str(row.get("st", "")) })
		# Buildings OpenStreetMap lacks (traced from imagery) come with their outline.
		if not row.get("o", false) and row.has("g"):
			for ring in _geo_lines(row.g):
				ring = _tidy(ring)
				if _gone.any(func(spot: Vector2) -> bool: return Geometry2D.is_point_in_polygon(spot, ring)):
					continue
				if ring.size() < 3 or _area(ring) < MIN_BUILDING_AREA * SCALE * SCALE or not tile_rect.has_point(_middle(ring)):
					continue
				var others := _overlapping(ring)
				if others.any(func(id: int) -> bool: return not _gives_way(id, at)):
					continue # already there
				for id in others:
					_drop_building(id)
				var made := _add_building(ring)
				_traced[made] = at
				names[made] = [row.c]
	for row: Dictionary in data.get("facades", []):
		var spot := _lon_lat(row.c)
		_chunk_facades.get_or_add(chunk_of(spot), []).append({ "at": spot, "facade": str(row.mt) })
	for row: Dictionary in data.get("places", []):
		if row.has("c"):
			var spot := _lon_lat(row.c)
			_chunk_places.get_or_add(chunk_of(spot), []).append({ "at": spot, "category": str(row.get("cl", "")),
					"group": str(row.get("st", "")), "name": str(row.get("n", "")) })
		if budget:
			await budget.check()
	for row: Dictionary in data.get("fences", []):
		if budget:
			await budget.check()
		var kind := str(row.get("cl", "fence"))
		if not FENCE_SHAPES.has(kind):
			continue
		for line in _geo_lines(row.get("g")):
			_add_fence({ "points": line, "kind": kind, "bounds": _bounds_of(line) })


func _add_fence(fence: Dictionary) -> void:
	_chunk_data_fences.get_or_add(chunk_of(fence.points[0]), []).append(fence)
	for chunk in chunks_in(fence.bounds):
		_chunk_fences_reaching.get_or_add(chunk, []).append(fence)


func _add_street_objects(at: Vector2i, tile: VectorTile, rows: Array, budget: FrameBudget) -> StreetObjects:
	var street := StreetObjects.new()
	await street.place(self, rows, tile, at, budget)
	for object in street.objects:
		_chunk_objects.get_or_add(chunk_of(object.at), []).append(object)
	for crossing in street.crossings:
		_chunk_crossings.get_or_add(chunk_of(crossing.at), []).append(crossing)
	return street


## The real poles of a place, where someone put them: { "at", "transformer" }.
func _given_poles(shapes: Dictionary) -> Array[Dictionary]:
	var given: Array[Dictionary] = []
	for row: Variant in shapes.get("buildings", []):
		var details := BuildingDetails.read(row)
		for field: String in ["poles", "transformers"]:
			for spot: Array in details.get(field, []):
				given.append({ "at": _lon_lat(spot), "transformer": field == "transformers" })
	return given


func _add_power_lines(lines: PowerLines) -> void:
	for pole in lines.poles:
		_chunk_objects.get_or_add(chunk_of(pole.at), []).append(pole)
	for cable in lines.cables:
		_chunk_cables.get_or_add(chunk_of((cable.a.at + cable.b.at) / 2.0), []).append(cable)
	for end in lines.open_ends:
		_chunk_open_ends.get_or_add(chunk_of(end.at), []).append(end)


## The power poles that stand in a chunk. Unlike objects_in(), this works nothing out,
## so the far view can ask it for chunks that are never built.
func poles_in(chunk: Vector2i) -> Array:
	return _chunk_objects.get(chunk, []).filter(func(object: Dictionary) -> bool: return object.kind.begins_with("PowerPole"))


## The stretches of cable that a chunk draws, as [pole, pole]. Those that cross from one
## tile to the next are tied together here, once both are read.
func cables_in(chunk: Vector2i) -> Array[Array]:
	var found: Array[Array] = []
	for cable: Dictionary in _chunk_cables.get(chunk, []):
		found.append([cable.a, cable.b])
	for end: Dictionary in _chunk_open_ends.get(chunk, []):
		var best := PowerLines.SAME_EDGE
		var other := {}
		var mine := _tile_at(end.pole.at)
		for near in chunks_in(Rect2(end.at, Vector2.ZERO).grow(best)):
			for one: Dictionary in _chunk_open_ends.get(near, []):
				if one.at.distance_to(end.at) < best and _tile_at(one.pole.at) != mine:
					best = one.at.distance_to(end.at)
					other = one
		# Both ends come up, and only the one in the first tile counts.
		if not other.is_empty() and mine < _tile_at(other.pole.at) and end.pole.at.distance_to(other.pole.at) < PowerLines.LONGEST:
			found.append([end.pole, other.pole])
	return found


func _tile_at(spot: Vector2) -> Vector2i:
	return Vector2i(_tile_position_of(spot).floor())


func _add_lane_line(line: Dictionary) -> void:
	if not line.solid: # a dash is short, and stays whole
		_chunk_lane_lines.get_or_add(chunk_of(_middle(line.points)), []).append(line)
		return
	for chunk in chunks_in(_bounds_of(line.points)):
		for piece in Geometry2D.intersect_polyline_with_polygon(line.points, _rect_polygon(chunk_rect(chunk))):
			if piece.size() >= 2:
				_chunk_lane_lines.get_or_add(chunk, []).append({ "points": piece, "yellow": line.yellow, "solid": true })


func _add_curb(curb: Dictionary) -> void:
	if curb.from != curb.to: # a slope is short, and stays whole
		_chunk_curbs.get_or_add(chunk_of(_middle(curb.points)), []).append(curb)
		return
	for chunk in chunks_in(_bounds_of(curb.points)):
		for piece in Geometry2D.intersect_polyline_with_polygon(curb.points, _rect_polygon(chunk_rect(chunk))):
			if piece.size() >= 2:
				_chunk_curbs.get_or_add(chunk, []).append({ "points": piece, "from": curb.from, "to": curb.to })


## The curbs in a chunk, as CurbMaker makes them but without what lies in a building,
## where it would stick through the floor.
func curbs_in(chunk: Vector2i) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for curb: Dictionary in _chunk_curbs.get(chunk, []):
		var rect := _bounds_of(curb.points).grow(CurbMaker.WIDTH)
		var pieces: Array[PackedVector2Array] = [curb.points]
		for id in buildings_near(rect):
			if bounds[id].intersects(rect):
				for outline in Geometry2D.offset_polygon(buildings[id], CurbMaker.WIDTH / 2.0):
					pieces = CurbMaker._without(pieces, outline)
		for piece in pieces:
			if piece.size() >= 2:
				found.append({ "points": piece, "from": curb.from, "to": curb.to })
	return found


func lane_lines_in(chunk: Vector2i) -> Array:
	return _chunk_lane_lines.get(chunk, [])


## Traffic lights, hydrants and so on in a chunk, and the things in backyards: { "kind", "at", "turn", "reach", "bounds" }.
## Both the map's own and made-up benches and trash cans.
func objects_in(chunk: Vector2i) -> Array:
	return _chunk_objects.get(chunk, []) + _street_furniture_in(chunk)


func _street_furniture_in(chunk: Vector2i) -> Array:
	if _street_furniture_cache.has(chunk):
		return _street_furniture_cache[chunk]
	if not _settled(chunk):
		return []
	_street_furniture_cache[chunk] = _chunk_furniture_places.get(chunk, []).filter(func(place: Dictionary) -> bool:
		return StreetFurniture.has_room(self, place))
	return _street_furniture_cache[chunk]


## Places for made-up benches and trash cans near a spot, whether or not they
## turn out to have room.
func furniture_places_near(spot: Vector2, reach: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for chunk in chunks_in(Rect2(spot, Vector2.ZERO).grow(reach)):
		for place: Dictionary in _chunk_furniture_places.get(chunk, []):
			if place.at.distance_to(spot) < reach:
				found.append(place)
	return found


## Crosswalks painted in a chunk: { "at", "along", "width", "lines" }.
func crossings_in(chunk: Vector2i) -> Array:
	return _chunk_crossings.get(chunk, [])


func objects_near(rect: Rect2) -> Array:
	var found := []
	for chunk in chunks_in(rect.grow(2.0)):
		for object: Dictionary in objects_in(chunk):
			if object.bounds.intersects(rect):
				found.append(object)
	return found


## Only those from the map, for whatever is placed before the made-up ones.
func mapped_objects_near(rect: Rect2) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for chunk in chunks_in(rect.grow(2.0)):
		for object: Dictionary in _chunk_objects.get(chunk, []):
			if object.bounds.intersects(rect):
				found.append(object)
	return found


func _near_object(spot: Vector2, margin: float) -> bool:
	return objects_near(Rect2(spot, Vector2.ZERO).grow(margin + 0.01)).any(func(object: Dictionary) -> bool:
		return object.at.distance_to(spot) < object.reach + margin)


## Broken-down cars in a chunk: { "kind", "at", "turn", "color", "outline", "bounds" }.
func cars_in(chunk: Vector2i) -> Array:
	if _car_cache.has(chunk):
		return _car_cache[chunk]
	var cars: Array = _chunk_car_places.get(chunk, []).filter(func(car: Dictionary) -> bool: return Cars.has_room(self, car))
	cars.append_array(_chunk_garage_cars.get(chunk, []))
	if _settled(chunk):
		_car_cache[chunk] = cars
	return cars


## Cars that may stand near a spot, whether or not they turn out to have room.
func car_places_near(spot: Vector2, reach: float) -> Array:
	var found := []
	for chunk in chunks_in(Rect2(spot, Vector2.ZERO).grow(reach)):
		found.append_array(_chunk_car_places.get(chunk, []).filter(func(car: Dictionary) -> bool: return car.at.distance_to(spot) < reach))
	return found


func cars_near(rect: Rect2) -> Array:
	var found := []
	for chunk in chunks_in(rect.grow(5.0)):
		for car: Dictionary in cars_in(chunk):
			if car.bounds.intersects(rect):
				found.append(car)
	found.append_array(parked.filter(func(car: Dictionary) -> bool: return car.bounds.intersects(rect)))
	return found


func _near_car(spot: Vector2, margin: float) -> bool:
	return cars_near(Rect2(spot, Vector2.ZERO).grow(margin + 0.01)).any(func(car: Dictionary) -> bool:
		return Geometry2D.is_point_in_polygon(spot, car.outline) or _distance_to_outline(spot, car.outline) < margin)


## What Overture says about a building: { "height", "floors", "class",
## "subtype", "business", "group", "name" }, and in "medical" whether it is a
## "hospital" or a "clinic". Empty values when nothing is known. "map_says" is what the
## map calls it, and "facade" what it says it is made of outside. "type" is one of
## BuildingDetails.TYPES if someone picked it, which then counts instead of the map.
func facts_of(id: int) -> Dictionary:
	if _facts.has(id):
		return _facts[id]
	var found := { "height": 0.0, "floors": 0, "class": "", "subtype": "", "business": "", "group": "", "name": "", "medical": "", "map_says": "", "facade": "", "type": "" }
	var box := bounds[id]
	for chunk in chunks_in(box):
		for fact: Dictionary in _chunk_facts.get(chunk, []):
			if box.has_point(fact.at) and Geometry2D.is_point_in_polygon(fact.at, buildings[id]):
				# Several can fall in one building; keep the one that says most.
				var says := func(f: Dictionary) -> int: return int(f.height > 0.0) + int(f.floors > 0) + int(not f.class.is_empty()) + int(not f.subtype.is_empty())
				if says.call(fact) > says.call(found):
					for key in ["height", "floors", "class", "subtype"]:
						found[key] = fact[key]
		for place: Dictionary in _chunk_places.get(chunk, []):
			if found.business.is_empty() and box.has_point(place.at) and Geometry2D.is_point_in_polygon(place.at, buildings[id]):
				found.business = place.category
				found.group = place.group
				found.name = place.name
	for chunk in chunks_in(box):
		for place: Dictionary in _chunk_medical.get(chunk, []):
			if found.medical != "hospital" and box.has_point(place.at) and Geometry2D.is_point_in_polygon(place.at, buildings[id]):
				found.medical = place.kind
				found.name = place.name
	# Hospitals have many buildings, and the list only one address.
	if found.medical.is_empty() and found.class in ["hospital", "clinic"]:
		found.medical = found.class
	for says: String in [found.medical, found.class, found.subtype, found.business]:
		if found.map_says.is_empty():
			found.map_says = says
	var facade := _filed_in(id, _chunk_facades)
	if not facade.is_empty():
		found.facade = facade.facade
	var shape := shape_of(id)
	if shape.has("type"):
		var type: Dictionary = BuildingDetails.TYPES[shape.type]
		found.type = shape.type
		found.class = type.class
		found.subtype = type.subtype
		found.medical = type.get("medical", "")
	if shape.has("floors"):
		found.floors = BuildingDetails.FLOORS[shape.floors].count
	if _settled(owners[id]):
		_facts[id] = found
	return found


## What was picked for a building that decides where walls and walkways are, as this game
## is built with it. The rest of BuildingDetails is in saved_details().
func shape_of(id: int) -> Dictionary:
	return _filed_in(id, _chunk_shapes).get("details", {})


## Everything of BuildingDetails that a building has on the outside: what was picked for it,
## and else what Decorations gives it.
func look_of(id: int) -> Dictionary:
	if _looks.has(id):
		return _looks[id]
	var picked := shape_of(id)
	if picked.has("by_hand"):
		return picked
	var look := Decorations.of(self, id)
	look.merge(_made_porches.get(id, {}))
	look.merge(picked, true)
	if _settled(owners[id]):
		_looks[id] = look
	return look


## How high the walls of a building's ground floor are. Only one without a floor above can
## have a high ceiling.
func wall_height(id: int) -> float:
	var picked: String = shape_of(id).get("ceiling", "usual")
	return BuildingDetails.CEILINGS[picked].height if picked != "usual" and floors_seen(id) == 1 else MapChunk.WALL_HEIGHT


## Whether a type of room in a building goes up to wall_height(). In houses all do.
func is_main_room(id: int, type: String) -> bool:
	return HouseRules.KINDS.get(kind_of(id), {}).get("main", type) == type


## The point of a building's outline nearest to a spot: { "at", "edge", "out" }, where
## `edge` is the number of the corner at the wall's end and `out` the way outdoors.
func on_outline(id: int, spot: Vector2) -> Dictionary:
	var outline := buildings[id]
	var found := { "at": spot, "edge": 0, "out": Vector2.ZERO }
	var nearest := INF
	for i in outline.size():
		var on_wall := Geometry2D.get_closest_point_to_segment(spot, outline[i - 1], outline[i])
		if on_wall.distance_to(spot) < nearest:
			nearest = on_wall.distance_to(spot)
			var out := (outline[i] - outline[i - 1]).orthogonal().normalized()
			found = { "at": on_wall, "edge": i, "out": -out if Geometry2D.is_point_in_polygon(on_wall + out * 0.1, outline) else out }
	return found


## The first thing filed by chunk whose spot is in a building, or nothing.
func _filed_in(id: int, filed: Dictionary) -> Dictionary:
	for chunk in chunks_in(bounds[id]) if not filed.is_empty() else ([] as Array[Vector2i]):
		for thing: Dictionary in filed.get(chunk, []):
			if bounds[id].has_point(thing.at) and Geometry2D.is_point_in_polygon(thing.at, buildings[id]):
				return thing
	return {}


func _file_details(sent: Dictionary, into: Dictionary) -> void:
	for row: Variant in sent.get("buildings", []):
		var details := BuildingDetails.read(row)
		# Another building may stand on the place of one that is gone.
		if not details.is_empty() and not details.has("gone") and row.get("c") is Array and row.c.size() == 2:
			var spot := _lon_lat(row.c)
			into.get_or_add(chunk_of(spot), []).append({ "at": spot, "details": details })


## What was picked for a building (see BuildingDetails), as last saved. Its type can be
## one that this game was not built with: see awaits_rebuild().
func saved_details(id: int) -> Dictionary:
	if _saved_details.has(id):
		return _saved_details[id]
	var found: Dictionary = _filed_in(id, _chunk_details).get("details", {})
	if _settled(owners[id]):
		_saved_details[id] = found
	return found


## Takes on what was just saved. Nothing drawn changes by itself: see Town.repaint().
func save_details(id: int, details: Dictionary) -> void:
	_saved_details[id] = details


## True when something was picked that only a new run can show, as walls depend on it.
func awaits_rebuild(id: int) -> bool:
	var saved := saved_details(id)
	var built := shape_of(id)
	return BuildingDetails.FIELDS.keys().any(func(field: String) -> bool:
		return BuildingDetails.FIELDS[field].shapes and saved.get(field) != built.get(field))


## A building's use, from the list of hospitals and clinics or else Overture:
## "house", "residential", "commercial", "industrial", "civic", "education", "religious", "medical", "outbuilding",
## "agricultural", or "" when unknown.
func use_of(id: int) -> String:
	var facts := facts_of(id)
	if not facts.medical.is_empty():
		return "medical"
	if outbuildings.has(id):
		return "outbuilding"
	if HOUSE_CLASSES.has(facts.class) and facts.class != "residential":
		return "house"
	if not facts.subtype.is_empty():
		return facts.subtype
	if not facts.business.is_empty():
		return "commercial"
	return ""


## Fences, walls and hedges that start in a chunk: { "points", "kind", "bounds" }.
## Those from the map are real. The ones around backyards are made up, and have "made"
## and "tint" as well.
func fences_of(chunk: Vector2i) -> Array:
	return _chunk_data_fences.get(chunk, [])


## Works out a chunk's water and trees ahead of building it or its
## neighbours, which need them too. True if it did any work.
func prepare(chunk: Vector2i) -> bool:
	if not _settled(chunk):
		return false
	# One thing a frame. Trees come last, since they show that the rest is ready.
	if not _tree_cache.has(chunk):
		if not _water_cache.has(chunk):
			water_in(chunk)
		elif not _car_cache.has(chunk):
			cars_in(chunk)
		elif not _ground_tree_cache.has(chunk):
			_ground_trees_in(chunk)
		else:
			trees_in(chunk)
		return true
	if _planned.has(chunk):
		return false
	if plan_houses(buildings_in(chunk), Time.get_ticks_usec() + PLAN_BUDGET_USEC):
		_planned[chunk] = true
	return true


## Starts another run on this map. The buildings stay, with other furniture in them.
func begin_run(with_seed: int) -> void:
	parked.clear()
	searched.clear()
	if with_seed == run_seed:
		return
	run_seed = with_seed
	_furniture.clear()
	_furniture_for_now.clear()
	_furniture_above.clear()
	_furnishing_above.clear()
	_furnishing.clear()
	_planned.clear()
	_seams.clear()


## Works on the plans of some buildings until a time in microseconds. True once
## all of them are done.
func plan_houses(ids: PackedInt32Array, until: int) -> bool:
	for id in ids:
		if _furniture.has(id) or _furniture_for_now.has(id):
			continue
		# Furnishing can take more frames after the plan is done.
		var plan: HousePlan = null if _plans.has(id) or _plans_for_now.has(id) else _draft(id)
		while plan and not plan.work():
			if Time.get_ticks_usec() >= until:
				return false
		if _furnishing.has(id) or _rooms_to_furnish(id):
			var furniture := _furnish(id)
			while not furniture.work():
				if Time.get_ticks_usec() >= until:
					return false
		furniture_of(id)
		if Time.get_ticks_usec() >= until:
			return false
	return true


## Grows a chunk's tree meshes ahead of time, until a time in microseconds, so building
## the chunk later is quick. True if it did any work.
func prepare_tree_meshes(chunk: Vector2i, until: int) -> bool:
	if not _tree_cache.has(chunk):
		return false
	if not _groves.has(chunk):
		_groves[chunk] = Grove.new(trees_in(chunk), ground)
	var grove: Grove = _groves[chunk]
	if grove.done:
		return false
	grove.work(until)
	return true


## A chunk's tree meshes, grown now unless that was done ahead.
func take_tree_meshes(chunk: Vector2i) -> Grove:
	var grove: Grove = _groves.get(chunk)
	_groves.erase(chunk)
	if grove == null:
		grove = Grove.new(trees_in(chunk), ground)
	grove.finish()
	return grove


## Grows a chunk's low plants ahead of time, until a time in microseconds. True
## if it did any work.
func prepare_plants(chunk: Vector2i, until: int) -> bool:
	if not _tree_cache.has(chunk):
		return false
	if not _plant_beds.has(chunk):
		_plant_beds[chunk] = PlantBed.new(chunk)
	var bed: PlantBed = _plant_beds[chunk]
	if bed.done:
		return false
	bed.work(self, until)
	return true


## A chunk's low plants. Not all grown yet, unless that was done ahead.
func take_plants(chunk: Vector2i) -> PlantBed:
	var bed: PlantBed = _plant_beds.get(chunk)
	_plant_beds.erase(chunk)
	return bed if bed else PlantBed.new(chunk)


## Forgets trees and plants made ahead for chunks the player has left far behind.
func drop_greenery_beyond(here: Array[Vector2i], reach: int) -> void:
	for made: Dictionary in [_groves, _plant_beds]:
		for chunk: Vector2i in made.keys():
			if steps_to_nearest(chunk, here) > reach:
				made.erase(chunk)


## How many chunks away the nearest of some others is, counting corners as one step.
static func steps_to_nearest(chunk: Vector2i, others: Array[Vector2i]) -> int:
	var fewest := 1 << 30
	for other in others:
		var away := (chunk - other).abs()
		fewest = mini(fewest, maxi(away.x, away.y))
	return fewest


func fences_near(rect: Rect2) -> Array:
	var found := []
	for chunk in chunks_in(rect):
		for fence: Dictionary in _chunk_fences_reaching.get(chunk, []):
			if fence.bounds.intersects(rect) and not found.any(func(other: Dictionary) -> bool: return is_same(other, fence)):
				found.append(fence)
	return found


func _near_fence(spot: Vector2, margin: float) -> bool:
	for fence: Dictionary in fences_near(Rect2(spot, Vector2.ZERO).grow(margin + 1.0)):
		var points: PackedVector2Array = fence.points
		for i in range(1, points.size()):
			if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, points[i - 1], points[i])) < margin + FENCE_SHAPES[fence.kind][1]:
				return true
	return false


static func _area_kind(layer_name: String, kind: String) -> String:
	match layer_name:
		"water":
			return "water"
		"park":
			return "park"
		"landcover":
			return "wood" if kind == "wood" else "grass" if kind == "grass" else ""
		"landuse":
			return "yard" if kind == "residential" else ""
	return ""


## Keeps the part of an area inside one tile, split up by chunk, with its holes
## (clearings, islands) cut out.
func _add_area(kind: String, outer: PackedVector2Array, holes: Array[PackedVector2Array], tile_polygon: PackedVector2Array, budget: FrameBudget = null) -> void:
	if outer.size() < 3:
		return
	var hole_boxes := holes.map(_bounds_of)
	for clipped in Geometry2D.intersect_polygons(outer, tile_polygon):
		var box := _bounds_of(clipped)
		var low := chunk_of(box.position)
		var high := chunk_of(box.end)
		# Cut into columns first. Cutting every chunk out of the whole outline takes far
		# longer for a big one, like the housing of a whole town.
		for x in range(low.x, high.x + 1):
			var column := Rect2(x * CHUNK_SIZE, box.position.y - 1.0, CHUNK_SIZE, box.size.y + 2.0)
			var strips := Geometry2D.intersect_polygons(clipped, _rect_polygon(column))
			for y in range(low.y, high.y + 1):
				var chunk := Vector2i(x, y)
				var chunk_box := chunk_rect(chunk)
				var pieces: Array[PackedVector2Array] = []
				for strip in strips:
					pieces.append_array(Geometry2D.intersect_polygons(strip, _rect_polygon(chunk_box)))
				for i in holes.size():
					if not pieces.is_empty() and hole_boxes[i].intersects(chunk_box):
						pieces = _cut_out(pieces, holes[i])
				for piece in pieces:
					if piece.size() >= 3 and _area(piece) > 0.5:
						_chunk_areas.get_or_add(chunk, []).append({ "kind": kind, "polygon": piece })
				if budget:
					await budget.check()


## Shapes with a hole cut out. A hole wholly inside a shape would leave a ring,
## which cannot be drawn as one outline, so such a shape is halved first.
static func _cut_out(pieces: Array[PackedVector2Array], hole: PackedVector2Array) -> Array[PackedVector2Array]:
	var hole_box := _bounds_of(hole)
	var cut: Array[PackedVector2Array] = []
	for piece in pieces:
		var box := _bounds_of(piece)
		if not box.intersects(hole_box):
			cut.append(piece)
			continue
		var halves: Array[PackedVector2Array] = [piece]
		if box.encloses(hole_box):
			var split := hole_box.get_center().x
			var big := box.grow(1.0)
			halves = Geometry2D.intersect_polygons(piece, _rect_polygon(Rect2(big.position, Vector2(split - big.position.x, big.size.y))))
			halves.append_array(Geometry2D.intersect_polygons(piece, _rect_polygon(Rect2(Vector2(split, big.position.y), Vector2(big.end.x - split, big.size.y)))))
		for half in halves:
			for left in Geometry2D.clip_polygons(half, hole):
				cut.append(left)
	return cut


func areas_in(chunk: Vector2i) -> Array:
	return _chunk_areas.get(chunk, [])


## The streams that reach into a chunk, each { "points", "width", "deep" }. Their lines go
## on a little past its edges, so that both sides of an edge make the same of them.
func streams_in(chunk: Vector2i) -> Array:
	return _chunk_streams.get(chunk, [])


## True in a stream, a ditch or a canal that the map has as a line, or within `margin`
## of its side.
func near_stream(spot: Vector2, margin := 0.0) -> bool:
	for stream: Dictionary in streams_in(chunk_of(spot)):
		if _distance_to_line(spot, stream.points) < stream.width / 2.0 + margin:
			return true
	return false


## The middle lines of rivers near a chunk, each { "points" }, from source to mouth.
func flows_in(chunk: Vector2i) -> Array:
	return _chunk_flows.get(chunk, [])


## Files a line under every chunk that it comes within `reach` of, cut to that much of it.
func _file_line(into: Dictionary, points: PackedVector2Array, more: Dictionary, reach: float) -> void:
	if points.size() < 2:
		return
	for chunk in chunks_in(_bounds_of(points).grow(reach)):
		for bit in Geometry2D.intersect_polyline_with_polygon(points, _rect_polygon(chunk_rect(chunk).grow(reach))):
			if bit.size() >= 2:
				var filed := more.duplicate()
				filed.points = bit
				into.get_or_add(chunk, []).append(filed)


## The water in a chunk that blocks the way, with roads and paths over it left open.
## Pools count too.
func water_in(chunk: Vector2i) -> Array[PackedVector2Array]:
	if _water_cache.has(chunk):
		return _water_cache[chunk]
	var pieces: Array[PackedVector2Array] = []
	# Rivers and lakes, and canals that the map only has as a line. Streams can be waded.
	pieces.append_array(waters.shapes_in(chunk).deep)
	if not pieces.is_empty():
		for road: Dictionary in roads_in(chunk):
			for deck in Geometry2D.offset_polyline(road.points, road.width / 2.0 + 0.3):
				pieces = _cut_out(pieces, deck)
	for yard: Dictionary in backyards_in(chunk):
		if not yard.pool.is_empty():
			pieces.append_array(Geometry2D.intersect_polygons(yard.pool.outline, _rect_polygon(chunk_rect(chunk))))
	if _settled(chunk):
		_water_cache[chunk] = pieces
	return pieces


func in_water(spot: Vector2, margin := 0.0) -> bool:
	for chunk in chunks_in(Rect2(spot, Vector2.ZERO).grow(margin)):
		for piece in water_in(chunk):
			if Geometry2D.is_point_in_polygon(spot, piece) or (margin > 0.0 and _distance_to_outline(spot, piece) < margin):
				return true
	return false


## Trees growing in a chunk. A place grows the same trees in every run, wherever
## the run started, so none of this may depend on the chunk's edges (see PlaceSeed).
func trees_in(chunk: Vector2i) -> Array:
	if _tree_cache.has(chunk):
		return _tree_cache[chunk]
	if _trees_for_now.has(chunk):
		return _trees_for_now[chunk]
	var trees := _ground_trees_in(chunk).duplicate()
	# Trees mapped one by one are real; generated street trees keep clear of them.
	for mapped: Dictionary in _chunk_mapped_trees.get(chunk, []):
		if _room_for_tree(mapped.at, 0.6):
			trees.append(_grow_tree(mapped.at, "street", PlaceSeed.rng(mapped.place, "mapped tree")))
	for found: Dictionary in _chunk_street_tree_places.get(chunk, []):
		var spot: Vector2 = found.at
		var rng := PlaceSeed.rng(found.place, "street tree")
		if rng.randf() > tree_chance(spot, USUAL_STREET_CANOPY, STREET_TREE_STEP * STREET_TREE_STRIP):
			continue
		if not _is_near_tree(spot) and _room_for_tree(spot, 0.8):
			trees.append(_grow_tree(spot, "street", rng))
	var cache := _tree_cache if _settled(chunk) else _trees_for_now
	cache[chunk] = trees
	return trees


## The trees of a chunk that do not belong to a street. Where the real tree cover is
## known they grow wherever it says, on mapped woods and lawns or not.
func _ground_trees_in(chunk: Vector2i) -> Array:
	if _ground_tree_cache.has(chunk):
		return _ground_tree_cache[chunk]
	if _ground_trees_for_now.has(chunk):
		return _ground_trees_for_now[chunk]
	var trees := []
	var box := chunk_rect(chunk)
	var areas := areas_in(chunk).filter(func(area: Dictionary) -> bool: return USUAL_CANOPY.has(area.kind))
	for square in PlaceSeed.squares(self, box, TREE_SPACING):
		var rng := PlaceSeed.rng(square.place, "tree")
		var roll := rng.randf()
		var spot: Vector2 = square.corner + Vector2(rng.randf_range(0.15, 0.85), rng.randf_range(0.15, 0.85)) * square.size
		if not box.has_point(spot):
			continue
		var kind := _ground_kind(spot, areas)
		if roll > tree_chance(spot, USUAL_CANOPY.get(kind, 0.0), square.size.x * square.size.y):
			continue
		if _room_for_tree(spot, 1.2):
			if kind.is_empty():
				kind = "wood" if canopy_at(spot) >= WOODED else "yard"
			trees.append(_grow_tree(spot, kind, rng))
	var cache := _ground_tree_cache if _settled(chunk) else _ground_trees_for_now
	cache[chunk] = trees
	return trees


## The kind of ground at a spot, for the trees on it, or "" where the map has none.
func _ground_kind(spot: Vector2, areas: Array) -> String:
	for kind: String in USUAL_CANOPY:
		if areas.any(func(area: Dictionary) -> bool: return area.kind == kind and Geometry2D.is_point_in_polygon(spot, area.polygon)):
			return kind
	return ""


## True where a made-up street tree would crowd others.
func _is_near_tree(spot: Vector2) -> bool:
	for chunk in chunks_in(Rect2(spot, Vector2.ZERO).grow(MAPPED_TREE_REACH)):
		if _chunk_mapped_trees.get(chunk, []).any(func(tree: Dictionary) -> bool: return tree.at.distance_to(spot) < MAPPED_TREE_REACH):
			return true
	for chunk in chunks_in(Rect2(spot, Vector2.ZERO).grow(STREET_TREE_GAP)):
		if _ground_trees_in(chunk).any(func(tree: Dictionary) -> bool: return tree.at.distance_to(spot) < STREET_TREE_GAP):
			return true
	return false


## Finds places for a row of trees along each side of one of a tile's residential
## streets, in the verge between the kerb and the sidewalk.
func _find_street_tree_places(street: Dictionary, tile_rect: Rect2) -> void:
	if not TREE_LINED.has(street.kind):
		return
	for side: int in [-1, 1]:
		for found in PlaceSeed.along(street, STREET_TREE_STEP, "street trees %d" % side):
			var spot: Vector2 = found.at + found.along.orthogonal() * side * (street.half + VERGE * SCALE / 2.0)
			if not tile_rect.has_point(spot):
				continue
			var crowded := chunks_in(Rect2(spot, Vector2.ZERO).grow(STREET_TREE_GAP)).any(func(chunk: Vector2i) -> bool:
				return _chunk_street_tree_places.get(chunk, []).any(func(other: Dictionary) -> bool:
					return other.street != street.key and other.tile == tile_rect and other.at.distance_to(spot) < STREET_TREE_GAP))
			if not crowded:
				_chunk_street_tree_places.get_or_add(chunk_of(spot), []).append({ "at": spot, "place": [found.place, side], "street": street.key, "tile": tile_rect })


## A tree with its crown kept narrow enough not to swallow a sign or light
## beside it. The tree stays, because leafy streets matter more than its width.
func _grow_tree(spot: Vector2, kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var tree := TreeKit.grow(spot, kind, rng)
	for object in objects_near(Rect2(spot, Vector2.ZERO).grow(tree.radius)):
		if not StreetObjects.LOW.has(object.kind):
			tree.radius = minf(tree.radius, object.at.distance_to(spot) - object.reach)
	return tree


## The share of the ground under trees at a spot, from 0 to 1, or -1 where the map does
## not say. Between the middles of the data's cells it changes smoothly.
func canopy_at(spot: Vector2) -> float:
	var place := _tile_position_of(spot)
	var at := Vector2i(place.floor())
	if not _canopy.has(at):
		return -1.0
	var data: Dictionary = _canopy[at]
	var grid: int = data.grid
	var values: Array = data.values
	var on := (place - Vector2(at)) * grid - Vector2(0.5, 0.5)
	var cell := Vector2i(on.floor())
	var part := on - Vector2(cell)
	var total := 0.0
	var weights := 0.0
	for dy in 2:
		for dx in 2:
			var c := (cell + Vector2i(dx, dy)).clampi(0, grid - 1)
			var value := float(values[c.y * grid + c.x])
			if value >= 0.0:
				var weight := (part.x if dx else 1.0 - part.x) * (part.y if dy else 1.0 - part.y)
				total += value * weight
				weights += weight
	return total / weights / 100.0 if weights > 0.0 else -1.0


## The chance that a tree grows at a spot which stands for `ground` square units, from
## how much is under trees there, or `usual` where that is not known.
func tree_chance(spot: Vector2, usual: float, ground: float) -> float:
	var share := canopy_at(spot)
	return minf((share if share >= 0.0 else usual) * ground / GROUND_PER_TREE * MORE_TREES, MAX_TREE_CHANCE)


## True when a tree can stand here: off roads and paths, clear of buildings,
## their doors, water, crates and street objects.
func _room_for_tree(spot: Vector2, road_margin: float) -> bool:
	if building_at(spot, 2.0) >= 0 or _near_road(spot, road_margin) or in_water(spot, 0.8) or near_stream(spot, 0.8):
		return false
	if not crates_near(Rect2(spot, Vector2.ZERO).grow(1.0)).is_empty() or _near_fence(spot, 0.6) or _near_object(spot, 1.2):
		return false
	if _near_yard_floor(spot, 0.6):
		return false
	return not near_door(spot, 4.0)


func _near_mapped_tree(spot: Vector2, reach: float) -> bool:
	return chunks_in(Rect2(spot, Vector2.ZERO).grow(reach)).any(func(chunk: Vector2i) -> bool:
		return _chunk_mapped_trees.get(chunk, []).any(func(tree: Dictionary) -> bool: return tree.at.distance_to(spot) < reach))


## True within `reach` of a building's outside door.
func near_door(spot: Vector2, reach: float) -> bool:
	for id in buildings_near(Rect2(spot, Vector2.ZERO).grow(reach + 2.0)):
		# Doors are only placed once all the clues around are in.
		if _walls[id] == null and not _settled(owners[id]):
			continue
		for wall in walls_of(id):
			if wall.door and wall.get("door_at", (wall.a + wall.b) / 2.0).distance_to(spot) < reach:
				return true
	return false


func trees_near(rect: Rect2) -> Array:
	var found := []
	for chunk in chunks_in(rect):
		for tree: Dictionary in trees_in(chunk):
			if rect.has_point(tree.at):
				found.append(tree)
	return found


## True once everything that can change a chunk's water or trees has been read.
func _settled(chunk: Vector2i) -> bool:
	return tiles_needed(chunk).is_empty()


func _near_road(spot: Vector2, margin: float) -> bool:
	for chunk in chunks_in(Rect2(spot, Vector2.ZERO).grow(margin + 20.0)):
		for road: Dictionary in roads_in(chunk):
			var points: PackedVector2Array = road.points
			for i in range(1, points.size()):
				if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, points[i - 1], points[i])) < road.width / 2.0 + margin:
					return true
	return false


## Footsteps also sound hard on paths, sidewalks and driveways.
func on_pavement(spot: Vector2) -> bool:
	return _near_road(spot, 0.0)


## True on a road that cars use. Made-up driveways do not count.
func on_street(spot: Vector2) -> bool:
	for chunk in chunks_in(Rect2(spot, Vector2.ZERO).grow(20.0)):
		for road: Dictionary in roads_in(chunk):
			if road.footpath or road.made == "driveway":
				continue
			var points: PackedVector2Array = road.points
			for i in range(1, points.size()):
				if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, points[i - 1], points[i])) < road.width / 2.0:
					return true
	return false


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
	fixed_plans[id] = true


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


## Pieces of sidewalk whose middle is in a chunk, as SidewalkSlabs lays them.
func slabs_in(chunk: Vector2i) -> Array:
	return _chunk_slabs.get(chunk, [])


## True on a sidewalk, whether the map has it or it was made up, or within
## `margin` of one. Only right once the tiles around are read.
func on_sidewalk(spot: Vector2, margin := 0.0) -> bool:
	for chunk in chunks_in(Rect2(spot, Vector2.ZERO).grow(margin + 3.0)):
		for road: Dictionary in roads_in(chunk):
			if road.slabs and _distance_to_line(spot, road.points) < road.width / 2.0 + margin:
				return true
	return false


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
	if not crates_near(around).is_empty() or in_water(spot, margin) or _near_fence(spot, margin) or _near_object(spot, margin) or _near_car(spot, margin):
		return false
	return trees_near(around.grow(TRUNK_RADIUS)).all(func(tree: Dictionary) -> bool: return tree.at.distance_to(spot) > margin + TRUNK_RADIUS)


## A building's walls, as { "a", "b", "door", "building" }, plus "door_at" and
## "door_width" on walls with a door. A garage's door also has "garage", the number of
## its paint, and "closed", which is true when nobody and nothing gets through it.
## Other doors go, best first:
## 0. where someone put the front door by hand (see BuildingDetails),
## 1. where OpenStreetMap marks an entrance,
## 2. where a driveway or footpath ends at the building,
## 3. on a long wall facing the nearest road.
## Houses also get a back door, to the backyard if they have one, and big buildings a wide front entrance and a
## second door.
func walls_of(id: int) -> Array[Dictionary]:
	if _walls[id] != null:
		return _walls[id]
	if _walls_for_now.has(id):
		return _walls_for_now[id]
	var outline := buildings[id]
	var real_area := _area(outline) / (SCALE * SCALE)
	var garage: Dictionary = garages.get(id, {})
	var garage_edge := -1
	# Walls that other doors keep off: a garage's own, or just the one with its door.
	var taken := {}
	if not garage.is_empty():
		var nearest := INF
		for i in outline.size():
			var a := outline[i - 1]
			var b := outline[i]
			if garage.attached and GarageMaker.has_wall(garage, a, b):
				taken[i] = true
			var away: float = Geometry2D.get_closest_point_to_segment(garage.door_at, a, b).distance_to(garage.door_at)
			if away < nearest and a.distance_to(b) > garage.door_width:
				nearest = away
				garage_edge = i
		taken[garage_edge] = true
	# Each clue speaks for the one wall it is nearest.
	var clues := _clues_near(bounds[id].grow(PATH_END_REACH * SCALE))
	for found: Dictionary in clues:
		found.edge = -1
		var nearest := INF
		for i in outline.size():
			if taken.has(i):
				continue
			var away := Geometry2D.get_closest_point_to_segment(found.point, outline[i - 1], outline[i]).distance_to(found.point)
			if away < nearest:
				nearest = away
				found.edge = i
	var by_hand := {}
	var set_door: Variant = shape_of(id).get("door", _made_porches.get(id, {}).get("door"))
	if set_door != null:
		by_hand = on_outline(id, _lon_lat(set_door))
	var choices: Array[Dictionary] = []
	for i in outline.size():
		var a := outline[i - 1]
		var b := outline[i]
		var length := a.distance_to(b)
		if length < MIN_DOOR_WALL or taken.has(i):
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
		if by_hand.get("edge", -1) == i:
			clue = BY_HAND
			door_at = by_hand.at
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
	# A door to the backyard, where its patio is.
	if backyards.has(id) and not picked.is_empty():
		var door_at: Vector2 = backyards[id].door_at
		for choice in choices:
			if Geometry2D.get_closest_point_to_segment(door_at, outline[choice.edge - 1], outline[choice.edge]).distance_to(door_at) < 0.1:
				if free_wall.call(choice):
					choice.at = door_at
					picked.append(choice)
				break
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
		var wall := { "a": outline[i - 1], "b": outline[i], "door": false, "building": id, "reach": corner_reach(outline, i),
				"miters": [corner_miter(outline, i - 1), corner_miter(outline, i)] }
		for n in picked.size():
			if picked[n].edge == i:
				var a: Vector2 = wall.a
				var b: Vector2 = wall.b
				var length := a.distance_to(b)
				var big := real_area >= BIG_ENTRANCE_AREA or (real_area >= 150.0 and ["commercial", "retail", "civic", "education", "medical"].has(use_of(id)))
				var width := WIDE_DOOR if n == 0 and big and length >= WIDE_DOOR + 1.0 else DOOR_WIDTH
				# Kept whole on the wall, clear of the corners.
				var along := clampf((picked[n].at - a).dot((b - a) / length), width / 2.0 + 0.3, length - width / 2.0 - 0.3)
				wall.door = true
				wall.front = n == 0
				wall.door_at = a + (b - a) / length * along
				wall.door_width = width
				if n == 0 and picked[n].clue == BY_HAND and porch_of(id):
					wall.door_top = MapChunk.DOOR_TOP + porch_of(id).height
		if wall_height(id) > MapChunk.WALL_HEIGHT:
			wall.top = wall_height(id)
		if i == garage_edge:
			wall.door = true
			wall.front = false
			wall.door_at = garage.door_at
			wall.door_width = garage.door_width
			wall.garage = garage.paint
			# With no other way in, it stands open.
			wall.closed = garage.closed and not picked.is_empty()
		walls.append(wall)
	if _settled(owners[id]):
		_walls[id] = walls
	else:
		_walls_for_now[id] = walls
	return walls


## A house's rooms, inner walls and stairs, or null when it is one open room.
func plan_of(id: int) -> HousePlan:
	if _plans.has(id):
		return _plans[id]
	if _plans_for_now.has(id):
		return _plans_for_now[id]
	var plan := _draft(id)
	while plan and not plan.work():
		pass
	if plan and plan.failed():
		plan = null
	_drafts.erase(id)
	if plan and wall_height(id) > MapChunk.WALL_HEIGHT:
		for wall: Dictionary in plan.levels[0].walls:
			wall.top = wall_height(id)
	# Tiles still to come can bring facts and doors, so only now is it final.
	var cache := _plans if _settled(owners[id]) else _plans_for_now
	cache[id] = plan
	return plan


## The rooms Furniture goes by: those of the plan, or a garage that stands apart as one room.
func _rooms_to_furnish(id: int) -> HousePlan:
	var plan := plan_of(id)
	if plan == null and garages.has(id) and not garages[id].attached and has_door(id):
		plan = HousePlan.open_room(buildings[id], "garage")
	return plan


## The furniture in a building, or null for one without rooms that is no garage. That on a
## floor past HouseRules.OWN_FLOORS is an object of its own, made once somebody is near it.
func furniture_of(id: int, level := 0) -> Furniture:
	if level >= HouseRules.OWN_FLOORS:
		if not has_rooms_on(id, level):
			return null
		furnish_above(id, level, INF)
		return _furniture_above[Vector2i(id, level)]
	if _furniture.has(id):
		return _furniture[id]
	if _furniture_for_now.has(id):
		return _furniture_for_now[id]
	var furniture: Furniture = null
	if _furnishing.has(id) or _rooms_to_furnish(id):
		furniture = _furnish(id)
		while not furniture.work():
			pass
	_furnishing.erase(id)
	var cache := _furniture if _settled(owners[id]) else _furniture_for_now
	cache[id] = furniture
	return furniture


## Furnishes a floor past HouseRules.OWN_FLOORS, until a time in microseconds. True once it
## is done.
func furnish_above(id: int, level: int, until: float) -> bool:
	var key := Vector2i(id, level)
	if _furniture_above.has(key):
		return true
	if not _furnishing_above.has(key):
		var walls := []
		var windows := []
		walls.resize(level + 1)
		windows.resize(level + 1)
		walls[level] = walls_on(id, level)
		windows[level] = windows_on(id, level)
		_furnishing_above[key] = Furniture.new(plan_of(id), walls, windows, hash([_place_seed(id), "furniture", run_seed, level]), [], level)
	while not _furnishing_above[key].work():
		if Time.get_ticks_usec() >= until:
			return false
	_furniture_above[key] = _furnishing_above[key]
	_furnishing_above.erase(key)
	return true


## Nobody is near that floor any more. It comes out the same when it is furnished again.
func forget_furniture_above(id: int, level: int) -> void:
	_furniture_above.erase(Vector2i(id, level))
	_furnishing_above.erase(Vector2i(id, level))


func _furnish(id: int) -> Furniture:
	if not _furnishing.has(id):
		var plan := _rooms_to_furnish(id)
		var walls := []
		var windows := []
		for level in plan.levels.size():
			walls.append(walls_on(id, level))
			windows.append(windows_on(id, level))
		_furnishing[id] = Furniture.new(plan, walls, windows, hash([_place_seed(id), "furniture", run_seed]), garages.get(id, {}).get("cars", []))
	return _furnishing[id]


## Where on the edge between two chunks a navmesh point goes: at the point one of
## them already has within `reach`, or else right where it is. The edge runs along
## `line` on `axis`.
func seam_point(axis: int, line: float, along: float, reach: float) -> float:
	var points: Array = _seams.get_or_add(Vector2(axis, line), [])
	var best := INF
	for point: float in points:
		if absf(point - along) < absf(best - along):
			best = point
	if absf(best - along) < reach:
		return best
	points.append(along)
	return along


## The unfinished plan for a building, or null if it gets none.
func _draft(id: int) -> HousePlan:
	if not _drafts.has(id):
		var fresh := _fresh_plan(id)
		if fresh == null:
			return null
		_drafts[id] = fresh
	return _drafts[id]


## A plan for a building with nothing drawn in it yet, or null if it gets none.
func _fresh_plan(id: int) -> HousePlan:
	# Buildings from a drawn floor plan already have their inner walls.
	if fixed_plans.has(id) or not has_door(id):
		return null
	var kind := kind_of(id)
	if kind.is_empty():
		return null
	return HousePlan.new(buildings[id], walls_of(id), floors_of(id), _place_seed(id), kind, garages.get(id, {}))


## True for buildings people live in, by their use if known, or else their size.
func is_house(id: int) -> bool:
	var use := use_of(id)
	var real_area := _area(buildings[id]) / (SCALE * SCALE)
	if use == "house":
		return true
	if HouseRules.KIND_OF_CLASS.has(facts_of(id).class):
		return false # flats however small, and garages however big
	return (use.is_empty() or use == "residential") and real_area >= HouseRules.HOUSE_AREA.x and real_area <= HouseRules.HOUSE_AREA.y


## How a building is laid out inside: "house", one of HouseRules.KINDS, or ""
## for those that stay one open space, like sheds and garages.
func kind_of(id: int) -> String:
	if is_house(id):
		return "house"
	var facts := facts_of(id)
	if not facts.medical.is_empty():
		return HouseRules.KIND_OF_USE.medical
	if HouseRules.KIND_OF_CLASS.has(facts.class):
		return HouseRules.KIND_OF_CLASS[facts.class]
	var use := use_of(id)
	if use == "outbuilding" or _area(buildings[id]) / (SCALE * SCALE) < HouseRules.HOUSE_AREA.x:
		return ""
	if use == "residential":
		return "flats"
	if use.is_empty():
		return "flats" if facts.floors > 1 or facts.height >= HouseRules.OTHER_TWO_FLOORS_HEIGHT else "shop"
	return HouseRules.KIND_OF_USE.get(use, "shop")


## How many floors a building has: what the map says, or a guess from its height,
## or else from its footprint. There is no limit: a tower has all of its floors, and the
## player can climb every one.
func floors_of(id: int) -> int:
	var facts := facts_of(id)
	if outbuildings.has(id):
		return 1
	if not is_house(id):
		if facts.floors > 0:
			return mini(facts.floors, HouseRules.MOST_FLOORS)
		if facts.height > 0.0:
			var guess := _floors_in(facts.height, HouseRules.OTHER_TWO_FLOORS_HEIGHT, HouseRules.OTHER_THREE_FLOORS_HEIGHT, HouseRules.OTHER_MORE_FLOORS_HEIGHT)
			return mini(guess, 3) if kind_of(id) in HouseRules.HIGH_HALLS else guess
		return 2 if kind_of(id) == "flats" else 1
	if facts.floors > 0:
		return mini(facts.floors, HouseRules.MOST_FLOORS)
	if facts.height > 0.0:
		return _floors_in(facts.height, HouseRules.TWO_FLOORS_HEIGHT, HouseRules.THREE_FLOORS_HEIGHT, HouseRules.MORE_FLOORS_HEIGHT)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_place_seed(id), "floors"])
	var big := clampf(_area(buildings[id]) / (SCALE * SCALE) / HouseRules.BIG_FOOTPRINT, 0.0, 1.0)
	return 2 if rng.randf() < lerpf(HouseRules.TWO_FLOORS_CHANCE.x, HouseRules.TWO_FLOORS_CHANCE.y, big) else 1


## How many floors a height in real meters stands for: two or three from the heights given,
## and one more for each `more` above that.
static func _floors_in(height: float, two: float, three: float, more: float) -> int:
	if height < three:
		return 2 if height >= two else 1
	return mini(3 + int((height - three) / more), HouseRules.MOST_FLOORS)


## A number for a building's place on Earth, the same wherever a run starts.
func _place_seed(id: int) -> int:
	var at := _lon_lat_of(_middle(buildings[id]))
	return hash([roundi(at[1] * 1.0e5), roundi(at[0] * 1.0e5)])


## A point on the ground as [lon, lat]. Unlike to_lat_lon(), whose Vector2 is good to a
## meter or so, it is exact.
func _lon_lat_of(point: Vector2) -> Array:
	var at := point / SCALE
	return [lon + at.x / (111320.0 * cos(deg_to_rad(lat))), lat - at.y / 110574.0]


## A point inside a building, as [lon, lat], which names it to the backend: its middle,
## or for one bent round its middle, the middle of its biggest part.
func place_of(id: int) -> Array:
	var outline := buildings[id]
	var inside := _middle(outline)
	if not Geometry2D.is_point_in_polygon(inside, outline):
		var corners := Geometry2D.triangulate_polygon(outline)
		var most := 0.0
		for i in range(0, corners.size(), 3):
			var part := PackedVector2Array([outline[corners[i]], outline[corners[i + 1]], outline[corners[i + 2]]])
			if _area(part) > most:
				most = _area(part)
				inside = _middle(part)
	return _lon_lat_of(inside)


## Where a building's front door is, or INF.
func front_door(id: int) -> Vector2:
	for wall in walls_of(id):
		if wall.get("front", false):
			return wall.door_at
	return Vector2.INF


## The nearest front door that someone put by hand, or INF.
func picked_door_near(spot: Vector2, reach: float) -> Vector2:
	var best := Vector2.INF
	for id in buildings_near(Rect2(spot, Vector2.ZERO).grow(reach)):
		if shape_of(id).has("door") and front_door(id).distance_to(spot) < minf(reach, best.distance_to(spot)):
			best = front_door(id)
	return best


## Every wall on one floor of a building, inner and outer.
func walls_on(id: int, level: int) -> Array[Dictionary]:
	var plan := plan_of(id)
	var walls: Array[Dictionary] = []
	if level == 0:
		walls.append_array(walls_of(id))
	if plan and level < plan.floors:
		walls.append_array(plan.on_floor(level).walls)
	return walls


## How many floors a building shows from outside. It can have fewer inside, when
## there was no room for stairs or nobody can get in.
func floors_seen(id: int) -> int:
	return 1 if fixed_plans.has(id) else floors_of(id)


## True when a floor seen from outside has rooms of its own. The others are only
## the building's outline, raised.
func has_rooms_on(id: int, level: int) -> bool:
	var plan := plan_of(id)
	return plan != null and level < plan.floors


## The parts of a building with nothing over them but the roof, lowest first:
## [{ "level": the floor under it, "outline", "above": the outline of the floors that
## stand beside it, or empty }]
func tops_of(id: int) -> Array[Dictionary]:
	var plan := plan_of(id)
	return _tops(id, plan.floors if plan else 0, plan.upper_outline if plan else PackedVector2Array())


## What tops_of() will give for a building that is not planned yet, without planning it.
## The far view shows every building in sight, and a plan takes milliseconds. Right for
## all but a few (see HousePlan.foresee()).
func tops_from_afar(id: int) -> Array[Dictionary]:
	if _plans.has(id) or _plans_for_now.has(id):
		return tops_of(id)
	var plan := _fresh_plan(id)
	var seen: Dictionary = plan.foresee() if plan else { "levels": 0, "above": PackedVector2Array() }
	return _tops(id, seen.levels, seen.above)


## The tops of a building whose plan has `levels` floors, those above the ground
## with the outline `upper`.
func _tops(id: int, levels: int, upper: PackedVector2Array) -> Array[Dictionary]:
	var tops: Array[Dictionary] = []
	var floors := maxi(floors_seen(id), maxi(levels, 1))
	for level in floors:
		if level > 0 and level + 1 < levels:
			continue # all of it goes on up
		# A floor past the plan's has no rooms. It is only the building's outline, raised.
		var parts: Array[PackedVector2Array] = [upper if level > 0 and level < levels else buildings[id]]
		var above := PackedVector2Array()
		if level + 1 < floors:
			if level + 1 >= levels:
				continue # the next floor covers all of it
			# Only the parts of the house that do not go up any further.
			above = upper
			parts = _joined(_cut_out(parts, above))
		for part in parts:
			tops.append({ "level": level, "outline": part, "above": above })
	return tops


## Puts pieces that share an edge back together, as cutting can leave them in more
## pieces than there are.
static func _joined(pieces: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var joined: Array[PackedVector2Array] = []
	for piece in pieces:
		var whole := piece
		var i := 0
		while i < joined.size():
			var both := Geometry2D.merge_polygons(whole, joined[i])
			if both.size() == 1:
				whole = both[0]
				joined.remove_at(i)
				i = 0
			else:
				i += 1
		joined.append(whole)
	return joined


## The walls of one floor that are seen from outside.
func shell_on(id: int, level: int) -> Array[Dictionary]:
	if level == 0:
		return walls_of(id)
	if has_rooms_on(id, level):
		return plan_of(id).on_floor(level).walls.filter(func(wall: Dictionary) -> bool: return wall.get("outer", false))
	var walls: Array[Dictionary] = []
	for wall in walls_of(id):
		walls.append({ "a": wall.a, "b": wall.b, "door": false, "level": level, "reach": wall.reach, "miters": wall.miters })
	return walls


## The windows on one floor of a building, as { "a", "b", "out", "kind", "look",
## "open" } (see Windows). Anything put against an outer wall should keep clear of them.
func windows_on(id: int, level: int) -> Array:
	if level >= HouseRules.OWN_FLOORS:
		# Those of the last floor that has its own, each with a look of its own.
		# Holes in the walls are only further down.
		var below := windows_on(id, HouseRules.OWN_FLOORS - 1).filter(func(window: Dictionary) -> bool: return window.look != "hole")
		return Windows.dress(below, level, _place_seed(id), has_rooms_on(id, level), Decay.wear_of(self, id)) if level < floors_seen(id) else []
	var cache := _windows if _windows.has(id) or _settled(owners[id]) else _windows_for_now
	if not cache.has(id):
		var floors := []
		var plan := plan_of(id)
		var look := look_of(id)
		var style: String = look.get("windows", "")
		var shopfront: bool = look.get("shopfront", "none") != "none"
		if style == "none" and not shopfront:
			pass
		elif plan and not plan.windows.is_empty() and not shopfront and not style in ["stained", "front", "arched"]:
			floors = range(plan.windows.size()).map(func(i: int) -> Array: return Windows.facing_out(plan.windows[i], MapChunk.outline_on(self, id, i)))
		elif (is_house(id) or shopfront or not style.is_empty()) and not fixed_plans.has(id):
			for i in mini(floors_seen(id), HouseRules.OWN_FLOORS):
				floors.append(Windows.place(self, id, i, shell_on(id, i), floors[0] if i > 0 else [], look) if i == 0 or shopfront or has_rooms_on(id, i) else floors[0])
		var shut := WallTrim.doors_of(self, id, look)
		if not shut.is_empty() and not floors.is_empty():
			floors[0] = WallTrim.beside_doors(floors[0], shut)
		# Floors that are only seen from outside repeat the ground floor's.
		var dressed := []
		for i in mini(maxi(floors_seen(id), plan.floors if plan else 1), HouseRules.OWN_FLOORS) if not floors.is_empty() else 0:
			var rooms := i == 0 or has_rooms_on(id, i)
			var here: Array = floors[i if i < floors.size() else 0]
			dressed.append(Windows.dress(Windows.uncovered(here, walls_on(id, i)) if rooms else here, i, _place_seed(id), rooms, Decay.wear_of(self, id)))
		# Floors with rooms can have holes in their walls, also in buildings without windows.
		for i in plan.levels.size() if plan else 1:
			var holes := Decay.holes_on(self, id, i, dressed[i] if i < dressed.size() else [], look)
			if i == 0 and not shut.is_empty():
				holes.assign(WallTrim.beside_doors(holes, shut))
			while not holes.is_empty() and dressed.size() <= i:
				dressed.append([])
			if not holes.is_empty():
				dressed[i] = dressed[i] + holes
		cache[id] = dressed
	var kept: Array = cache[id]
	return kept[level] if level < kept.size() else []


## True when there is another building, or the end of the world, right outside a
## spot on a building's wall.
func is_built_up(id: int, middle: Vector2, out: Vector2) -> bool:
	var point := middle + out * 1.2
	if not limits.grow(-1.0).has_point(point):
		return true
	for other in buildings_near(Rect2(point, Vector2.ZERO)):
		if other != id and Geometry2D.is_point_in_polygon(point, buildings[other]):
			return true
	return false


## How far the wall from corner i - 1 of an outline to corner i goes on past each
## of them (x at the first), so that its outer face meets the next wall's exactly.
static func corner_reach(outline: PackedVector2Array, i: int) -> Vector2:
	var count := outline.size()
	var reach := Vector2.ZERO
	for end in 2:
		var corner := outline[(i - 1 + end + count) % count]
		var before := corner - outline[(i - 2 + end + count) % count]
		var after := outline[(i + end) % count] - corner
		var half := MapChunk.WALL_THICKNESS / 2.0
		# Beside a wall shorter than it is thick, just far enough to cover it.
		if minf(before.length(), after.length()) < MapChunk.WALL_THICKNESS:
			reach[end] = half
		else:
			reach[end] = clampf(half * tan(absf(before.angle_to(after)) / 2.0), 0.01, half * 3.0)
	return reach


## From an outline's corner to where the faces of its two walls meet, on one side;
## the other side is the opposite. Both walls are drawn to these very points, or
## specks of the dark inside show between them.
static func corner_miter(outline: PackedVector2Array, i: int) -> Vector2:
	var corner := outline[i]
	var one := (corner - outline[i - 1]).orthogonal().normalized()
	var two := (outline[(i + 1) % outline.size()] - corner).orthogonal().normalized()
	var half := MapChunk.WALL_THICKNESS / 2.0
	return ((one + two) / maxf(1.0 + one.dot(two), 0.01) * half).limit_length(half * 3.0)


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
	var best := ROAD_SEARCH
	for chunk in chunks_in(Rect2(point, Vector2.ZERO).grow(ROAD_SEARCH)):
		for road: Dictionary in roads_in(chunk):
			# A house does not turn to face its own driveway.
			if road.footpath or road.made == "driveway":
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
			if road.made == "driveway":
				continue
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
	var north_west := _tile_point(at, Vector2.ZERO)
	var south_east := _tile_point(at, Vector2.ONE)
	return Rect2(north_west, south_east - north_west)


static func tile_position(point_lat: float, point_lon: float) -> Vector2:
	var n := float(1 << ZOOM)
	var lat_rad := deg_to_rad(point_lat)
	return Vector2((point_lon + 180.0) / 360.0 * n, (1.0 - asinh(tan(lat_rad)) / PI) / 2.0 * n)


## A spot in a tile, from 0 to 1 across it, in meters. The sums stay in plain
## numbers, because a Vector2 holding a whole tile position is only good to
## about a meter, which bends the walls of houses.
func _tile_point(at: Vector2i, within: Vector2) -> Vector2:
	var n := float(1 << ZOOM)
	var point_lon := (at.x + within.x) / n * 360.0 - 180.0
	var point_lat := rad_to_deg(atan(sinh(PI * (1.0 - 2.0 * (at.y + within.y) / n))))
	return from_lat_lon(point_lat, point_lon)


func from_lat_lon(point_lat: float, point_lon: float) -> Vector2:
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


static func _distance_to_line(spot: Vector2, line: PackedVector2Array) -> float:
	var best := INF
	for i in range(1, line.size()):
		best = minf(best, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, line[i - 1], line[i])))
	return best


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


static func _length_of(points: PackedVector2Array) -> float:
	var length := 0.0
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	return length


static func _bounds_of(points: PackedVector2Array) -> Rect2:
	var rect := Rect2(points[0], Vector2.ZERO)
	for point in points:
		rect = rect.expand(point)
	return rect


static func _rect_polygon(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
