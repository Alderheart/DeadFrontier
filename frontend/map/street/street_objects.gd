class_name StreetObjects
extends RefCounted
## Traffic lights, stop signs, street lights, bus stops, hydrants, benches,
## mailboxes and crosswalks, placed from the map data. Nothing is made up here: each
## one comes from a point in Overture's data (see backend/overture.js). Made-up
## benches and trash cans are for StreetFurniture, and are built here too.
##
## The things in backyards are drawn and bumped into in the same way, so that a chunk
## draws them all at once. BackyardMaker makes those up. So are those around shops, schools
## and the like, which come from Grounds.
##
## The data marks lights, stop signs and crosswalks as points in the middle of
## the road, sometimes one for a whole junction and sometimes one for each way
## into it. Here they are turned into objects at the kerb that face the traffic.
## The rest are marked about where they stand, and are only moved off the road.
##
## Traffic is taken to keep to the right.

## Overture's class -> the mesh in street_objects.glb.
const KINDS := {
	"traffic_signals": "TrafficLight", "stop": "StopSign", "street_lamp": "StreetLight", "bus_stop": "BusStop",
	"fire_hydrant": "Hydrant", "bench": "Bench", "post_box": "Mailbox",
}
## What people bump into, as [middle, half size, height] in the object's own
## space, seen from above: -Y is its front.
const SOLIDS := {
	"TrafficLight": [[Vector2.ZERO, Vector2(0.24, 0.24), 5.0]],
	"StopSign": [[Vector2.ZERO, Vector2(0.1, 0.1), 2.5]],
	"StreetLight": [[Vector2.ZERO, Vector2(0.2, 0.2), 5.0]],
	"BusStop": [[Vector2.ZERO, Vector2(0.1, 0.1), 2.8]],
	"BusShelter": [[Vector2(0, 0.45), Vector2(1.78, 0.22), 2.4], [Vector2(1.7, 0.05), Vector2(0.1, 0.5), 2.4]],
	"Hydrant": [[Vector2.ZERO, Vector2(0.24, 0.24), 0.9]],
	"Bench": [[Vector2.ZERO, Vector2(0.95, 0.34), 0.9]],
	"Mailbox": [[Vector2.ZERO, Vector2(0.34, 0.32), 1.3]],
	"TrashCan": [[Vector2.ZERO, Vector2(0.32, 0.32), 1.1]],
	"PowerPole": [[Vector2.ZERO, Vector2(0.2, 0.2), 6.0]],
	"PowerPoleTransformer": [[Vector2.ZERO, Vector2(0.2, 0.2), 6.0]],
	"PowerPoleCorner": [[Vector2.ZERO, Vector2(0.2, 0.2), 6.0]],
	"PatioTable": [[Vector2.ZERO, Vector2(1.2, 1.2), 0.8]],
	"PoolLadder": [[Vector2.ZERO, Vector2(0.4, 0.2), 0.9]],
	"GardenGreens": [[Vector2.ZERO, Vector2(1.3, 0.6), 0.6]],
	"GardenTomatoes": [[Vector2.ZERO, Vector2(1.3, 0.6), 0.6]],
	"GardenFlowers": [[Vector2.ZERO, Vector2(1.3, 0.6), 0.6]],
	"Dumpster": [[Vector2.ZERO, Vector2(1.44, 0.8), 1.5]],
	"Pallets": [[Vector2(0.06, 0.02), Vector2(1.4, 0.64), 1.2]],
	"Bollard": [[Vector2.ZERO, Vector2(0.13, 0.13), 1.2]],
	"LampPost": [[Vector2.ZERO, Vector2(0.18, 0.18), 4.0]],
	"FlagPole": [[Vector2.ZERO, Vector2(0.16, 0.16), 6.0]],
	"ShelterPost": [[Vector2.ZERO, Vector2(0.13, 0.13), 4.0]],
	"PicnicTable": [[Vector2.ZERO, Vector2(1.15, 0.9), 0.86]],
	"Swings": [[Vector2(-2.08, 0), Vector2(0.12, 0.95), 2.8], [Vector2(2.08, 0), Vector2(0.12, 0.95), 2.8]],
	"PlaySet": [[Vector2(-0.2, 0), Vector2(1.04, 0.84), 3.0], [Vector2(2.0, 0), Vector2(1.22, 0.42), 1.0]],
}
## How far each reaches from its middle, for keeping them apart.
const REACH := {
	"TrafficLight": 0.35, "StopSign": 0.35, "StreetLight": 0.3, "BusStop": 0.35, "BusShelter": 1.9, "Hydrant": 0.35, "Bench": 1.0, "Mailbox": 0.5, "TrashCan": 0.45,
	"PowerPole": 0.35, "PowerPoleTransformer": 0.35, "PowerPoleCorner": 0.35,
	"PatioTable": 1.4, "PoolLadder": 0.5, "GardenGreens": 1.45, "GardenTomatoes": 1.45, "GardenFlowers": 1.45,
	"Dumpster": 1.6, "Pallets": 1.5, "Bollard": 0.2, "LampPost": 0.3, "FlagPole": 0.35, "ShelterPost": 0.25, "PicnicTable": 1.5, "Swings": 2.4, "PlaySet": 3.2,
}
## How far each stands back from the road's edge. World units.
const KERB_GAP := {
	"TrafficLight": 0.7, "StopSign": 0.8, "StreetLight": 0.7, "BusStop": 0.7, "BusShelter": 1.6, "Hydrant": 0.8, "Bench": 1.2, "Mailbox": 0.9, "TrashCan": 0.9,
}
## Gaps to walls: enough to walk past the wide ones, so none shuts a door in.
const WALL_GAP := {
	"TrafficLight": 0.4, "StopSign": 0.3, "StreetLight": 0.4, "BusStop": 0.3, "BusShelter": 2.3, "Hydrant": 0.4, "Bench": 1.6, "Mailbox": 1.6, "TrashCan": 1.6,
	"Dumpster": 0.9, "Pallets": 0.75, "FlagPole": 1.6, "PicnicTable": 2.4, "Swings": 3.4, "PlaySet": 4.2,
}
## Kinds low enough to stand under the leaves of a tree.
const LOW: Array[String] = ["Hydrant", "Bench", "Mailbox", "TrashCan", "PatioTable", "PoolLadder", "GardenGreens", "GardenTomatoes", "GardenFlowers",
	"Dumpster", "Pallets", "Bollard", "PicnicTable"]
## Kinds made of several meshes. The others are one, of the same name.
const MADE_OF := { "PowerPoleTransformer": ["PowerPole", "Transformers"], "PowerPoleCorner": ["PowerPole", "SideArm"] }
## What Grounds puts round buildings, by hand in the backend's buildings.json or made up.
const AROUND_BUILDINGS: Array[String] = ["Dumpster", "Pallets", "Bollard", "LampPost", "FlagPole", "PicnicTable", "Swings", "PlaySet", "Bench", "TrashCan", "StreetLight", "Mailbox"]
## Things marked within this of a street's edge go in the strip of grass beside
## it, since that is where the sidewalk is drawn. See SidewalkMaker.
const SIDEWALK_EDGE := 5.4
## The most a road's middle can be from a light, stop sign or crosswalk. World units.
const ROAD_REACH := 15.0
## A light or stop sign this close to a junction is for the whole junction...
const AT_JUNCTION := 3.2
## ...and up to this far away, for the way into it that it is on.
const APPROACH := 41.0
## Junctions closer together than this are one big junction, as where a divided
## road is crossed, and need no lights between them.
const SAME_JUNCTION := 28.0
## How deep a crosswalk is, from one side of the walkers to the other.
const CROSSING_DEPTH := 3.6
## Crosswalks marked in these ways are two lines across the road, and in these,
## bars between two such lines. Others are bars alone.
const LINED := ["lines", "lines:paired", "dashes", "dots", "surface"]
const LADDERS := ["ladder", "ladder:skewed"]
## Sizes of the paint. As on real roads, bars are about as wide as the gaps
## between them, and the lines half as wide as a bar.
const BAR_WIDTH := 0.7
const BAR_STEP := 1.4
const LINE_WIDTH := 0.35
## Paint stops this far from the kerb, clear of the asphalt's ragged edge.
const PAINT_INSET := 0.45
## Two crosswalks over the same road, closer together than this, are one.
const SAME_CROSSING := 9.0
## How far a crosswalk may move along its road to get clear of another.
const CROSSING_SHIFT := 5.7
## One this much further from a junction than where the sidewalk crosses is moved there.
const CROSSING_SNAP := 3.8
const CELL := 32.0

## Results: { "kind", "at", "turn", "bounds" }, where `turn` is the object's
## rotation.y, and crosswalks as { "at", "along", "width", "lines", "ladder" }, where
## `along` is the way the road runs and `width` is the road's.
var objects: Array[Dictionary] = []
var crossings: Array[Dictionary] = []

var _world: WorldMap
## { "points", "half", "foot", "service", "oneway": 1, -1 or 0, "rank" }
var _roads: Array[Dictionary] = []
## [a, b, road number]
var _pieces: Array[Array] = []
## Cell -> numbers of pieces that reach into it.
var _grid := {}
## { "at", "arms": [{ "along", "road" }] }, by cell.
var _junctions := {}
var _placed := {}

static var _parts := {}


# --- Placing ---

## Works out the objects of one tile. `rows` is what the backend gave for it:
## { "c": [lon, lat], "cl": class, ... }.
func place(world: WorldMap, rows: Array, tile: VectorTile, at: Vector2i, budget: FrameBudget = null) -> void:
	_world = world
	await _read_roads(tile, at, budget)
	await _find_junctions(budget)
	# Lights and signs first, since they have to stand at the corner.
	for wanted: Array in [["traffic_signals"], ["stop"], ["crossing"], ["bus_stop"], ["fire_hydrant", "post_box"], ["street_lamp"], ["bench"]]:
		for row: Dictionary in rows:
			var kind := str(row.get("cl", ""))
			if not wanted.has(kind) or not row.get("c") is Array:
				continue
			var spot := world._lon_lat(row.c)
			match kind:
				"traffic_signals", "stop":
					_add_for_traffic(KINDS[kind], spot, str(row.get("stop", "")))
				"crossing":
					_add_crossing(spot, row.get("mk"))
				_:
					_add_beside_road(kind, spot, row)
			if budget:
				await budget.check()


## A light or stop sign, for one way into a junction or for all of them.
func _add_for_traffic(kind: String, spot: Vector2, stops: String) -> void:
	var near := _nearest_road(spot, ROAD_REACH)
	if near.is_empty():
		return
	var on: Vector2 = near.on
	var road: Dictionary = near.road
	var junction := _junction_near(on, AT_JUNCTION)
	if not junction.is_empty():
		var arms: Array = junction.arms.filter(func(arm: Dictionary) -> bool: return not arm.road.service)
		if kind == "StopSign" and stops != "all":
			# Only the smaller road stops, unless they are the same.
			var least: float = arms.map(func(arm: Dictionary) -> float: return arm.road.rank).min() if not arms.is_empty() else 0.0
			arms = arms.filter(func(arm: Dictionary) -> bool: return arm.road.rank == least)
		for arm: Dictionary in arms:
			if arm.road.oneway * arm.forward > 0 or _joins_another(junction, arm):
				continue # traffic only leaves this way, or it is the middle of a bigger junction
			_add_at_kerb(kind, junction.at + arm.along * (widest_across(junction, arm) + 2.2), -arm.along, arm.road)
		return
	junction = _junction_ahead(on, near.along)
	if junction.is_empty():
		# A light for a crosswalk faces both ways. A stop sign needs a junction.
		if kind == "TrafficLight":
			for way: float in [1.0, -1.0]:
				if road.oneway * way >= 0:
					_add_at_kerb(kind, on, near.along * way, road)
		return
	var heading: Vector2 = near.along * signf(near.along.dot(junction.at - on))
	if road.oneway != 0:
		heading = near.along * road.oneway
	_add_at_kerb(kind, on, heading, road)


## Puts something on the right of the road for drivers heading one way, looking
## at them. It moves back from the junction, and then further from the road,
## until it is clear of other roads.
func _add_at_kerb(kind: String, on: Vector2, heading: Vector2, road: Dictionary) -> void:
	var right := Vector2(-heading.y, heading.x)
	for other: Dictionary in _placed_near(on, road.half * 2.0 + 8.0):
		if other.kind == kind and other.heading.dot(heading) > 0.7 and absf((other.at - on).dot(heading)) < 8.0 \
				and absf((other.at - on).dot(right) - road.half) < 3.0:
			return # the same one again
	for out: float in [0.0, 0.8, 1.6]:
		for step in 5:
			var spot: Vector2 = on - heading * step * 1.2 + right * (road.half + KERB_GAP[kind] + out)
			if _is_clear(kind, spot):
				_put(kind, spot, -heading, heading)
				return


func _add_crossing(spot: Vector2, marked: Variant) -> void:
	var near := _nearest_road(spot, 6.0)
	if near.is_empty() or (near.road.service and marked == null):
		return
	var on: Vector2 = near.on
	var along: Vector2 = near.along
	var half: float = near.road.half
	var junction := _junction_near(on, 40.0)
	if not junction.is_empty():
		if on.distance_to(junction.at) < 2.0:
			return # which way it goes is not known
		# Clear of the road it runs beside, however wide that is drawn.
		var best := -INF
		var chosen := {}
		for arm: Dictionary in junction.arms:
			var fits: float = arm.along.dot((on - junction.at).normalized())
			if fits > best:
				best = fits
				chosen = arm
		if best > 0.9:
			# In line with the sidewalk of that road, so its ends are at the corner.
			var need: float = widest_across(junction, chosen) + SidewalkMaker.INSET
			if on.distance_to(junction.at) < need + CROSSING_SNAP:
				on = junction.at + chosen.along * need
				along = chosen.along
				half = chosen.road.half
	for other in crossings:
		var apart: Vector2 = other.at - on
		if absf(other.along.dot(along)) > 0.7 and absf(apart.dot(along)) < SAME_CROSSING and absf(apart.cross(along)) < half:
			return # the same one, marked twice
	# Two roads that meet at a sharp angle would have theirs on top of each other.
	var away := 1.0 if junction.is_empty() else signf((on - junction.at).dot(along))
	var moved := 0.0
	while _overlaps_crossing(on, along, half):
		moved += 1.0
		on += along * away
		if moved > CROSSING_SHIFT:
			return
	# The road may have bent on the way.
	if moved > 0.0:
		near = _nearest_road(on, 1.0)
		if near.is_empty() or absf(near.along.dot(along)) < 0.98:
			return
		on = near.on
	crossings.append({ "at": on, "along": along, "width": half * 2.0, "lines": LINED.has(str(marked)), "ladder": LADDERS.has(str(marked)) })


func _overlaps_crossing(on: Vector2, along: Vector2, half: float) -> bool:
	var mine := _crossing_outline(on, along, half, 0.3)
	return crossings.any(func(other: Dictionary) -> bool:
		return other.at.distance_to(on) < half + other.width / 2.0 + CROSSING_DEPTH \
				and not Geometry2D.intersect_polygons(mine, _crossing_outline(other.at, other.along, other.width / 2.0, 0.3)).is_empty())


static func _crossing_outline(on: Vector2, along: Vector2, half: float, margin: float) -> PackedVector2Array:
	var side := along.orthogonal() * half
	var depth := along * (CROSSING_DEPTH / 2.0 + margin)
	return PackedVector2Array([on - side - depth, on + side - depth, on + side + depth, on - side + depth])


## Something marked where it really stands. It moves only if that is on a road,
## in a wall or on top of something else.
func _add_beside_road(kind: String, spot: Vector2, row: Dictionary) -> void:
	var object: String = KINDS[kind]
	if kind == "bus_stop" and row.get("sh"):
		object = "BusShelter"
	var near := _nearest_road(spot, ROAD_REACH)
	var beside := near
	if kind == "bench" or near.is_empty():
		beside = _nearest_road(spot, ROAD_REACH, true)
	var along := Vector2.RIGHT
	var front := Vector2.DOWN
	if not beside.is_empty():
		along = beside.along
		front = (beside.on - spot).normalized()
		if beside.on.distance_to(spot) < 0.5:
			# Marked on the road itself: on the right, for the traffic's way if known.
			front = Vector2(along.y, -along.x) * (beside.road.oneway if beside.road.oneway != 0 else 1)
	if row.get("dir") != null:
		var facing := deg_to_rad(float(row.dir))
		front = Vector2(sin(facing), -cos(facing))
	if not beside.is_empty() and beside.road.foot and beside.on.distance_to(spot) < beside.road.half + REACH[object]:
		# Off the path, on whichever side it is already.
		var out: Vector2 = (spot - beside.on).normalized() if beside.on.distance_to(spot) > 0.5 else -front
		spot = beside.on + out * (beside.road.half + REACH[object])
	var placed := _put_near(object, spot, along, front, near)
	if not placed and object == "BusShelter":
		placed = _put_near("BusStop", spot, along, front, near)
		object = "BusStop"
	if placed and object == "BusStop" and row.get("bn"):
		var sign_at: Vector2 = objects[-1].at
		for side: float in [1.8, -1.8]:
			if _is_clear("Bench", sign_at + along * side):
				_put("Bench", sign_at + along * side, front)
				break


func _put_near(kind: String, spot: Vector2, along: Vector2, front: Vector2, near: Dictionary) -> bool:
	var tries := [spot]
	if not near.is_empty():
		var out: Vector2 = (spot - near.on).normalized() if spot.distance_to(near.on) > 0.5 else -front
		var kerb: Vector2 = near.on + out * (near.road.half + KERB_GAP[kind])
		var away: float = spot.distance_to(near.on) - near.road.half
		if away < KERB_GAP[kind]:
			tries = [kerb]
		elif away < SIDEWALK_EDGE and not near.road.service:
			tries = [kerb, spot]
		else:
			tries.append(kerb)
	var slide: float = REACH[kind] + 0.8
	for middle: Vector2 in tries:
		for step: float in [0.0, 1.0, -1.0, 2.0, -2.0]:
			if _is_clear(kind, middle + along * step * slide):
				_put(kind, middle + along * step * slide, front)
				return true
	return false


func _put(kind: String, at: Vector2, front: Vector2, heading := Vector2.ZERO) -> void:
	var object := object_at(kind, at, front)
	object.heading = heading
	objects.append(object)
	_placed.get_or_add(_cell(at), []).append(object)


## True where nothing placed in this tile is within `margin`.
func is_apart(spot: Vector2, margin: float) -> bool:
	return _placed_near(spot, margin + 3.0).all(func(other: Dictionary) -> bool: return other.at.distance_to(spot) >= margin + other.reach)


## True where no road for cars in this tile is within `margin`.
func is_off_roads(spot: Vector2, margin: float) -> bool:
	for n in _pieces_near(spot, 16.0):
		var road: Dictionary = _roads[_pieces[n][2]]
		if not road.foot and spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, _pieces[n][0], _pieces[n][1])) < road.half + margin:
			return false
	return true


static func object_at(kind: String, at: Vector2, front: Vector2) -> Dictionary:
	return { "kind": kind, "at": at, "turn": atan2(-front.x, -front.y), "reach": REACH[kind], "bounds": Rect2(at, Vector2.ZERO).grow(REACH[kind]) }


func _is_clear(kind: String, spot: Vector2) -> bool:
	var reach: float = REACH[kind]
	if not is_apart(spot, reach + 0.3) or not is_off_roads(spot, KERB_GAP[kind] - 0.1):
		return false
	if _world.building_at(spot, WALL_GAP[kind]) >= 0:
		return false
	for area: Dictionary in _world.areas_in(WorldMap.chunk_of(spot)):
		if area.kind == "water" and Geometry2D.is_point_in_polygon(spot, area.polygon):
			return false
	return true


# --- Roads and junctions ---

func _read_roads(tile: VectorTile, at: Vector2i, budget: FrameBudget) -> void:
	if not tile.layers.has("transportation"):
		return
	var layer: Dictionary = tile.layers.transportation
	var extent := float(layer.extent)
	for feature: Dictionary in layer.features:
		var kind := str(feature.props.get("class", ""))
		if feature.shape != VectorTile.Shape.LINE or not WorldMap.ROAD_WIDTHS.has(kind):
			continue
		for line: PackedVector2Array in feature.parts:
			var points := PackedVector2Array()
			for point in line:
				points.append(_world._tile_point(at, point / extent))
			var width: float = WorldMap.ROAD_WIDTHS[kind]
			# Bridges and tunnels meet nothing they cross, but still have lights at their ends.
			_roads.append({ "points": points, "half": width * WorldMap.SCALE / 2.0, "foot": WorldMap.FOOTPATHS.has(kind),
					"service": kind == "service", "kind": kind, "key": PlaceSeed.name_line(at, line), "oneway": int(feature.props.get("oneway", 0)), "rank": width,
					"level": str(feature.props.get("brunnel", "")) })
			for i in range(1, points.size()):
				for cell in _cells(Rect2(points[i - 1], Vector2.ZERO).expand(points[i]).grow(1.5)):
					_grid.get_or_add(cell, PackedInt32Array()).append(_pieces.size())
				_pieces.append([points[i - 1], points[i], _roads.size() - 1])
			if budget:
				await budget.check()


## Finds where three or more stretches of road meet.
func _find_junctions(budget: FrameBudget) -> void:
	# Rounded point -> [how often it is used, the point itself].
	var ends := {}
	for n in _roads.size():
		var road := _roads[n]
		if road.foot:
			continue
		for i in road.points.size():
			var key := Vector2i((road.points[i] * 2.0).round())
			# An end may meet the middle of another road. Other points only count if shared.
			var used: Array = ends.get_or_add(key, [0, road.points[i]])
			used[0] += 2 if i == 0 or i == road.points.size() - 1 else 1
		if budget:
			await budget.check()
	var candidates := PackedVector2Array()
	for used: Array in ends.values():
		if used[0] > 1:
			candidates.append(used[1])
	# Roads that cross without a shared point.
	for cell: Vector2i in _grid:
		var here: PackedInt32Array = _grid[cell]
		for i in here.size():
			var p := _pieces[here[i]]
			if _roads[p[2]].foot:
				continue
			for j in range(i + 1, here.size()):
				var q := _pieces[here[j]]
				if q[2] == p[2] or _roads[q[2]].foot or _roads[q[2]].level != _roads[p[2]].level:
					continue
				var meet: Variant = Geometry2D.segment_intersects_segment(p[0], p[1], q[0], q[1])
				if meet != null:
					candidates.append(meet)
		if budget:
			await budget.check()
	for spot in candidates:
		if not _junction_near(spot, 2.5, true).is_empty():
			continue
		var arms: Array[Dictionary] = []
		for n in _pieces_near(spot, 2.0):
			var piece := _pieces[n]
			var road := _roads[piece[2]]
			if road.foot or spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, piece[0], piece[1])) > 1.2:
				continue
			for end in 2:
				var away: Vector2 = piece[end] - spot
				if away.length() < 1.5:
					continue
				var along := away.normalized()
				if arms.all(func(arm: Dictionary) -> bool: return arm.along.dot(along) < 0.95):
					# `forward` is 1 when the road's own direction leads away from here.
					arms.append({ "along": along, "road": road, "forward": 1 if end == 1 else -1 })
		if arms.size() >= 3:
			_junctions.get_or_add(_cell(spot), []).append({ "at": spot, "arms": arms,
					"streets": arms.filter(func(arm: Dictionary) -> bool: return not arm.road.service).size() })
		if budget:
			await budget.check()


## Every junction in the tile: { "at", "arms", "streets": how many arms are
## streets, "key": its name for PlaceSeed }.
func junctions() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for some: Array in _junctions.values():
		for junction: Dictionary in some:
			var keys: Array = junction.arms.map(func(arm: Dictionary) -> int: return arm.road.key)
			keys.sort()
			junction.key = keys
			found.append(junction)
	return found


## The nearest junction of streets, or of anything with `any`. Empty if none is close.
func _junction_near(spot: Vector2, reach: float, any := false) -> Dictionary:
	var best := reach
	var found := {}
	for cell in _cells(Rect2(spot, Vector2.ZERO).grow(reach)):
		for junction: Dictionary in _junctions.get(cell, []):
			if junction.at.distance_to(spot) < best and (any or junction.streets >= 3):
				best = junction.at.distance_to(spot)
				found = junction
	return found


## The junction a road leads to from here, either way along it. One of streets
## counts before one with a driveway or a car park.
func _junction_ahead(spot: Vector2, along: Vector2) -> Dictionary:
	var best := INF
	var found := {}
	for cell in _cells(Rect2(spot, Vector2.ZERO).grow(APPROACH)):
		for junction: Dictionary in _junctions.get(cell, []):
			var away: Vector2 = junction.at - spot
			var cost := away.length() + (0.0 if junction.streets >= 3 else APPROACH / 2.0)
			if away.length() < APPROACH and absf(away.normalized().dot(along)) > 0.85 and cost < best:
				best = cost
				found = junction
	return found


func _joins_another(junction: Dictionary, arm: Dictionary) -> bool:
	for cell in _cells(Rect2(junction.at, Vector2.ZERO).grow(SAME_JUNCTION)):
		for other: Dictionary in _junctions.get(cell, []):
			var away: Vector2 = other.at - junction.at
			if other.streets >= 3 and away.length() > 2.0 and away.length() < SAME_JUNCTION and away.normalized().dot(arm.along) > 0.96:
				return true
	return false


## Half the width of the widest street crossing an arm of a junction, measured
## along the arm.
func widest_across(junction: Dictionary, arm: Dictionary) -> float:
	var widest := 0.0
	for other: Dictionary in junction.arms:
		var across := absf(other.along.cross(arm.along))
		if across > 0.35:
			widest = maxf(widest, minf(other.road.half / across, other.road.half * 1.6))
	return widest


## { "road", "on": the nearest point on its middle, "along" }, or empty.
## Streets win over service roads unless one of those is right here.
func _nearest_road(spot: Vector2, reach: float, footpaths := false) -> Dictionary:
	var best := reach
	var found := {}
	for n in _pieces_near(spot, reach):
		var piece := _pieces[n]
		var road := _roads[piece[2]]
		if road.foot and not footpaths:
			continue
		var on := Geometry2D.get_closest_point_to_segment(spot, piece[0], piece[1])
		var cost := on.distance_to(spot) + (3.0 if road.service else 0.0)
		if cost < best and piece[0].distance_to(piece[1]) > 0.05:
			best = cost
			found = { "road": road, "on": on, "along": (piece[1] - piece[0]).normalized() }
	return found


static func _cell(spot: Vector2) -> Vector2i:
	return Vector2i((spot / CELL).floor())


static func _cells(rect: Rect2) -> Array[Vector2i]:
	var low := _cell(rect.position)
	var high := _cell(rect.end)
	var cells: Array[Vector2i] = []
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			cells.append(Vector2i(x, y))
	return cells


func _pieces_near(spot: Vector2, reach: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	for cell in _cells(Rect2(spot, Vector2.ZERO).grow(reach)):
		found.append_array(_grid.get(cell, PackedInt32Array()))
	return found


## Cells of the grid within `reach` of road number `n`.
func cells_along(n: int, reach: float) -> Array:
	var points: PackedVector2Array = _roads[n].points
	var cells := {}
	for i in range(1, points.size()):
		for cell in _cells(Rect2(points[i - 1], Vector2.ZERO).expand(points[i]).grow(reach)):
			cells[cell] = true
	return cells.keys()


## Numbers of the other roads whose middle may come within `reach` of that of road
## number `n`. Some are further off.
func roads_near(n: int, reach: float) -> Array[int]:
	var found: Array[int] = []
	for cell: Vector2i in cells_along(n, reach):
		for piece: int in _grid.get(cell, []):
			var other: int = _pieces[piece][2]
			if other != n and not found.has(other):
				found.append(other)
	return found


func _placed_near(spot: Vector2, reach: float) -> Array:
	var found := []
	for cell in _cells(Rect2(spot, Vector2.ZERO).grow(reach)):
		found.append_array(_placed.get(cell, []))
	return found


# --- Building ---

## The outlines on the ground of an object's solid parts, for navigation.
static func outlines(object: Dictionary) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for solid: Array in SOLIDS[object.kind]:
		var outline := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			outline.append(object.at + (solid[0] + solid[1] * corner).rotated(-object.turn))
		result.append(outline)
	return result


static func add_solids(body: StaticBody3D, object: Dictionary, height := 0.0) -> void:
	add_boxes(body, SOLIDS[object.kind], object.at, object.turn, height)


## Adds colliders for solid parts given as in SOLIDS, of something at a place, standing
## at a height.
static func add_boxes(body: StaticBody3D, solids: Array, at: Vector2, turn: float, height := 0.0) -> void:
	for solid: Array in solids:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(solid[1].x * 2.0, solid[2], solid[1].y * 2.0)
		shape.shape = box
		var middle: Vector2 = at + solid[0].rotated(-turn)
		shape.position = Vector3(middle.x, solid[2] / 2.0 + height, middle.y)
		shape.rotation.y = turn
		body.add_child(shape)


## All the objects given, as one mesh. Each stands upright on the `ground`, if that is given.
static func mesh_of(some: Array, ground: Terrain = null) -> ArrayMesh:
	if some.is_empty():
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for object: Dictionary in some:
		var turn := Basis(Vector3.UP, object.turn)
		var height := ground.under(object.at) if ground else 0.0
		for mesh_name: String in MADE_OF.get(object.kind, [object.kind]):
			var part := _part(mesh_name)
			vertices.append_array(Transform3D(turn, Vector3(object.at.x, height, object.at.y)) * part[0])
			normals.append_array(Transform3D(turn, Vector3.ZERO) * part[1])
			uvs.append_array(part[2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Reads the model file, unless that is done. Town.warm_up() does it before play starts.
static func load_parts() -> void:
	if _parts.is_empty():
		_parts = read_parts("res://map/street/street_objects.glb")


## [vertices, normals, uvs] of one kind, three to a triangle.
static func _part(kind: String) -> Array:
	load_parts()
	return _parts[kind]


## The meshes in a model by name, each as [vertices, normals, uvs], three to a triangle.
static func read_parts(model: String) -> Dictionary:
	var parts := {}
	var scene: Node = load(model).instantiate()
	for child: MeshInstance3D in scene.get_children():
		parts[String(child.name)] = read_part(child.mesh)
	scene.free()
	return parts


static func read_part(mesh: Mesh) -> Array:
	var arrays := mesh.surface_get_arrays(0)
	var part := [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		part[0].append(arrays[Mesh.ARRAY_VERTEX][index])
		part[1].append(arrays[Mesh.ARRAY_NORMAL][index])
		part[2].append(arrays[Mesh.ARRAY_TEX_UV][index])
	return part


## Paints a crosswalk: bars that point the way cars go, two lines across, or both.
static func paint_crossing(builder: MeshBuilder, crossing: Dictionary) -> void:
	var along: Vector2 = crossing.along
	var across := along.orthogonal()
	var half: float = crossing.width / 2.0 - PAINT_INSET
	var depth := CROSSING_DEPTH / 2.0
	if crossing.lines or crossing.ladder:
		for side: float in [-1.0, 1.0]:
			var middle: Vector2 = crossing.at + along * side * (depth - LINE_WIDTH / 2.0)
			_paint_line(builder, middle - across * half, middle + across * half, LINE_WIDTH / 2.0)
		if crossing.lines:
			return
		# The bars only fill the space between, since paint on paint would flicker.
		depth -= LINE_WIDTH
	# Whole bars only, the same distance from both kerbs.
	var bars := maxi(1, floori((half * 2.0 - BAR_WIDTH) / BAR_STEP) + 1)
	for i in bars:
		var middle: Vector2 = crossing.at + across * (i - (bars - 1) / 2.0) * BAR_STEP
		_paint_line(builder, middle - along * depth, middle + along * depth, BAR_WIDTH / 2.0)


## A painted line. UV is the place on it in meters, from its middle, and UV2 half
## its size, so the shader's pixels line up with the paint whichever way it runs.
## The colour's red is a number of its own for each line, for wear.
static func _paint_line(builder: MeshBuilder, a: Vector2, b: Vector2, half_width: float) -> void:
	var side := (b - a).orthogonal().normalized() * half_width
	var size := Vector2(half_width, a.distance_to(b) / 2.0)
	var middle := (a + b) / 2.0
	builder.color = Color(fposmod(middle.x * 0.37 + middle.y * 0.71, 1.0), 0, 0)
	var corners := [a - side, b - side, b + side, a + side]
	var places := [Vector2(-size.x, -size.y), Vector2(-size.x, size.y), size, Vector2(size.x, -size.y)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		builder.vertices.append(Vector3(corners[i].x, 0, corners[i].y))
		builder.normals.append(Vector3.UP)
		builder.colors.append(builder.color)
		builder.uvs.append(places[i])
		builder.uv2s.append(size)
