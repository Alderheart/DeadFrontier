class_name GarageMaker
extends RefCounted
## Works out garages: where one fits in a house, its door, and the cars in it.
## DrivewayMaker decides which house gets one and joins it to the road. All luck
## comes from PlaceSeed, so a garage, its cars and whether it is open are the same
## in every run and for every player.
##
## A garage is { "shape": its outline, "out": the way in, as a direction, "door_at",
## "door_width", "closed", "paint": which of the door colors in
## houses/building_walls.gdshader, "cars": as Cars makes them, "attached": whether it
## is a room of a house }. An attached one also has "rest", the outline of the house
## without it, which HousePlan divides into the other rooms.

## [width, depth, cars] of a garage in a house, the best first. Real meters.
const SIZES := [[5.8, 6.2, 2], [4.7, 5.6, 2], [3.6, 5.8, 1], [3.2, 4.9, 1]]
## The most of a house that its garage may take, and what must be left for the
## other rooms: in all, and in the biggest rectangle, whose shortest side comes first.
## Real square meters.
const MOST_OF_HOUSE := 0.36
const LEAST_REST := 45.0
const LEAST_BLOCK := Vector2(4.6, 27.0)
## A garage's side or back moves this far to line up with a corner of the house, so
## that no slivers are left beside it. Real meters.
const SNAP := 0.7
## An outer wall this close beside a garage is its own. World units.
const OUTER_REACH := 1.5

## The rest are world units, as cars and doors are.
const DOOR_WIDTHS := [0.0, 5.3, 10.8] # for one car and for two
const LEAST_DOOR := 4.0
## Between a garage door and the corners beside it.
const DOOR_SIDE := 0.6
## The widest car, and what is left clear beside and behind one, to walk around it.
const CAR_WIDTH := 2.7
const WALK := 1.45
const FRONT_GAP := 0.6

const CLOSED_CHANCE := 0.5
const PAINTS := 4
## The chance that a garage for one car has it, and that one for two has one or two.
const ONE_CAR := 0.75
const TWO_CARS := Vector2(0.45, 0.4)
const BACKED_IN := 0.15
## Cars that were put away: none are crashed. Sports cars are likelier than on the
## street.
const CARS := { "SUV": 38, "Sedan": 30, "Pickup": 15, "Minivan": 7, "SportsCar": 10 }


## Where a garage could go in a house, on the side that `out` comes in by, the best
## first. Gives each to `use`, until that returns true. `right` says which end of the
## house it tries first.
static func fit(outline: PackedVector2Array, out: Vector2, right: bool, use: Callable) -> bool:
	var real := WorldMap.SCALE
	# Turned so that the way in is +y, and measured from the house's own corner.
	var frame := Transform2D(out.orthogonal(), out, outline[0])
	var house := outline * frame
	var box := WorldMap._bounds_of(house)
	var area := WorldMap._area(house)
	# Along the ends of the house, and the sides of whatever sticks out in front.
	var lines := PackedFloat32Array()
	for corner in house:
		if not Array(lines).any(func(line: float) -> bool: return absf(line - corner.x) < 0.5):
			lines.append(corner.x)
	lines.sort()
	if lines.size() > 8:
		lines = PackedFloat32Array([lines[0], lines[-1]])
	for size: Array in SIZES:
		if size[0] * size[1] * real * real > area * MOST_OF_HOUSE or area / (real * real) - size[0] * size[1] < LEAST_REST:
			continue
		for turn in 2:
			var on_right := right == (turn == 0)
			for n in lines.size():
				var line := lines[lines.size() - 1 - n if on_right else n]
				var side: float = line - size[0] * real if on_right else line + size[0] * real
				for other in house:
					if absf(other.x - side) < SNAP * real and absf(other.x - line) > (size[0] - 0.4) * real:
						side = other.x
						break
				var low := minf(line, side)
				var high := maxf(line, side)
				if low < box.position.x - 0.1 or high > box.end.x + 0.1:
					continue
				var garage := _cut(house, box, low, high, size[1] * real, size[2])
				if garage.is_empty():
					continue
				garage.shape = frame * (garage.shape as PackedVector2Array)
				garage.rest = frame * (garage.rest as PackedVector2Array)
				garage.out = out
				garage.attached = true
				if add_door(garage) and use.call(garage):
					return true
	return false


## Cuts a garage out of a house between two lines, or returns nothing if what is
## left is no good.
static func _cut(house: PackedVector2Array, box: Rect2, low: float, high: float, depth: float, cars: int) -> Dictionary:
	var front := INF
	var strip := Rect2(low + 0.4, box.position.y - 1.0, high - low - 0.8, box.size.y + 2.0)
	for piece in Geometry2D.intersect_polygons(house, WorldMap._rect_polygon(strip)):
		front = minf(front, WorldMap._bounds_of(piece).position.y)
	if front == INF:
		return {}
	var back := front + depth
	for corner in house:
		if absf(corner.y - back) < SNAP * WorldMap.SCALE and corner.y > back - 0.4 * WorldMap.SCALE:
			back = corner.y
			break
	# Past the outer walls, which are seldom quite straight, but not into the house.
	var cut := Rect2(low, front - 0.6, high - low, back - front + 0.6)
	for side: float in [low, high]:
		var past := side + (OUTER_REACH if side == high else -OUTER_REACH)
		if Geometry2D.intersect_polygons(house, WorldMap._rect_polygon(Rect2(past - 0.1, front, 0.2, back - front))).is_empty():
			cut = cut.expand(Vector2(past, front))
	var inside := Geometry2D.intersect_polygons(house, WorldMap._rect_polygon(cut))
	if inside.size() != 1 or WorldMap._area(inside[0]) < (high - low) * (back - front) * 0.94:
		return {}
	var rest := PackedVector2Array()
	var left := 0.0
	for piece in Geometry2D.clip_polygons(house, WorldMap._rect_polygon(cut)):
		if Geometry2D.is_polygon_clockwise(piece):
			return {} # a hole
		left += WorldMap._area(piece)
		if rest.is_empty() or WorldMap._area(piece) > WorldMap._area(rest):
			rest = piece
	if rest.is_empty() or left - WorldMap._area(rest) > 0.5:
		return {}
	var block := HousePlan._main_block(Transform2D.IDENTITY.scaled(Vector2.ONE / WorldMap.SCALE) * rest)
	if minf(block.size.x, block.size.y) < LEAST_BLOCK.x or block.get_area() < LEAST_BLOCK.y:
		return {}
	return { "shape": inside[0], "rest": rest, "room_for": cars }


## Puts the door in the wall that the driveway comes to. False if that is too short.
static func add_door(garage: Dictionary) -> bool:
	var shape: PackedVector2Array = garage.shape
	var longest := 0.0
	for i in shape.size():
		var a := shape[i - 1]
		var b := shape[i]
		var length := a.distance_to(b)
		if length <= longest or absf((b - a).dot(garage.out)) > length * 0.3 or Geometry2D.is_point_in_polygon((a + b) / 2.0 - garage.out * 0.2, shape):
			continue
		longest = length
		garage.door_at = (a + b) / 2.0
	garage.door_width = minf(longest - DOOR_SIDE * 2.0, DOOR_WIDTHS[garage.room_for])
	return garage.door_width >= LEAST_DOOR


## A garage that stands apart, entered along `out`, or nothing if no car can get in.
static func apart(shape: PackedVector2Array, out: Vector2) -> Dictionary:
	var across := DrivewayMaker._span(shape, out.orthogonal())
	var garage := { "shape": shape, "out": out, "attached": false, "room_for": 2 if across.y - across.x >= CAR_WIDTH * 2.0 + WALK * 3.0 else 1 }
	return garage if add_door(garage) else {}


## Draws the luck of a garage: its door, and the cars in it.
static func fill(garage: Dictionary, name: Variant) -> void:
	var rng := PlaceSeed.rng(name, "garage")
	garage.closed = rng.randf() < CLOSED_CHANCE
	garage.paint = rng.randi_range(1, PAINTS)
	garage.cars = []
	var luck := rng.randf()
	var count := int(luck < ONE_CAR) if garage.room_for == 1 else 2 if luck < TWO_CARS.y else int(luck < TWO_CARS.x + TWO_CARS.y)
	var first := rng.randi_range(0, 1)
	var out: Vector2 = garage.out
	var across := out.orthogonal()
	var wide := DrivewayMaker._span(garage.shape, across)
	var deep := DrivewayMaker._span(garage.shape, out)
	var gap: float = (wide.y - wide.x - CAR_WIDTH * garage.room_for) / (garage.room_for + 1.0)
	for i in count:
		var place: int = 0 if garage.room_for == 1 else (first + i) % 2
		var heading := (-out if rng.randf() < BACKED_IN else out).rotated(rng.randf_range(-0.03, 0.03))
		var kind: String = Cars._pick(rng, CARS)
		var color := Color(str(Cars._pick(rng, Cars.PAINTS)))
		var half: float = Cars.SOLIDS[kind][0][1].y
		var low := deep.x + FRONT_GAP + half
		var high := deep.y - WALK - half
		var along := lerpf(low, high, rng.randf_range(0.4, 0.8))
		if low > high:
			continue # too short for this one
		var middle := across * (wide.x + gap + CAR_WIDTH / 2.0 + place * (gap + CAR_WIDTH)) + out * along
		var car := Cars.stand(kind, color, middle, heading, rng.randi())
		# Not every garage is square.
		if Geometry2D.clip_polygons(car.outline, garage.shape).is_empty():
			garage.cars.append(car)


## An outline with extra corners where a garage's walls meet it, so that the garage
## has whole walls to itself.
static func with_corners(outline: PackedVector2Array, shape: PackedVector2Array) -> PackedVector2Array:
	var made := PackedVector2Array()
	for i in outline.size():
		var a := outline[i - 1]
		var b := outline[i]
		var between := Array(shape).filter(func(corner: Vector2) -> bool:
			return Geometry2D.get_closest_point_to_segment(corner, a, b).distance_to(corner) < 0.02 and minf(corner.distance_to(a), corner.distance_to(b)) > 0.05)
		between.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.distance_to(a) < q.distance_to(a))
		made.append_array(PackedVector2Array(between))
		made.append(b)
	return made


## True for an outer wall of the garage itself.
static func has_wall(garage: Dictionary, a: Vector2, b: Vector2) -> bool:
	return [a, b, (a + b) / 2.0].all(func(spot: Vector2) -> bool: return WorldMap._distance_to_outline(spot, garage.shape) < 0.05)
