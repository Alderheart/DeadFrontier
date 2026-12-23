class_name FlatPlan
extends RefCounted
## Sketches one floor of a block of flats, for HousePlan, which makes the walls and
## doorways. Every floor is the same sketch, so homes stand on top of each other.
## The numbers are in FlatRules.
##
## 1. The outline is cut into bars: its biggest rectangle, then those of the parts
##    that stick out.
## 2. Each bar gets a hallway along it, with a row of homes on one or both sides.
## 3. Openings are kept free in the rows: for the stairs, for the way to outside
##    doors, and for where one bar's hallway joins the next one's.
## 4. What is left of the rows is filled with the building's standard home, each
##    the mirror image of the one before. The end homes take what is left over.
##
## In a bar, "along" is measured on the axis its hallway runs on, and "across" on
## the other.

## Sides of two blocks this close are the same wall on the map.
const CLOSE := 0.6
## A slightly slanted outside wall can be this far from the edge of a room that ends
## at it, in world units. Its window still goes on the wall.
const OFF_WALL := 1.3

## [room type, Rect2, home, view], as HousePlan reads them. The view is the bar's
## outline, which the cell is cut to.
var cells: Array = []
## Corners of the outline that no bar reaches.
var nooks: Array[PackedVector2Array] = []
## The flight, and the hall it is in or beside.
var stairs := Rect2()
var spine := Rect2()

var _rng: RandomNumberGenerator
## Each { "view", "block": its Rect2, "axis": along, "halls": where each hallway
## starts across it, "rows": the rows beside them, with their "slots" kept free }
var _bars: Array[Dictionary] = []
## Parts too small for homes, which can still be the way from one bar to another.
var _small: Array[Dictionary] = []
var _flight_length: float
var _landing: float
var _homes := 0


## A sketch as HousePlan keeps them, or an empty one when it cannot be done.
static func sketch(views: Array[Dictionary], floors: int, flight_length: float, landing: float, seed_value: int) -> Dictionary:
	for n in views.size():
		var plan := FlatPlan.new()
		plan._rng = RandomNumberGenerator.new()
		plan._rng.seed = seed_value
		plan._flight_length = flight_length
		plan._landing = landing
		if plan._draw(views[n], floors):
			var drawn := { "view": n, "cells": plan.cells, "nooks": plan.nooks, "spine": plan.spine, "level": 0, "score": 0.0 }
			if floors > 1:
				drawn.stairs = plan.stairs
			return drawn
	return {}


## The same floor further up, where shared rooms have another use.
static func floor_above(ground: Dictionary) -> Dictionary:
	var above := ground.duplicate()
	above.level = 1
	above.cells = ground.cells.map(func(cell: Array) -> Array:
		return [FlatRules.SHARED[1]] + cell.slice(1) if cell[0] == FlatRules.SHARED[0] or (cell.size() > 4 and cell[4]) else cell)
	return above


func _draw(view: Dictionary, floors: int) -> bool:
	_cut_bars(view.outline, view.block, 0)
	var root: Dictionary = _bars[0]
	var front := {}
	for door: Dictionary in view.doors:
		if door.front:
			front = door
	if not _set_halls(root, 0 if root.block.size.x >= root.block.size.y else 1, front.at if not front.is_empty() and _bar_at(front.at) == root else Vector2.INF):
		return false
	_join_bars()
	for part in _small:
		_widen(part.shape, part.beside)
	if not front.is_empty():
		_open_to(front.at, FlatRules.LOBBY, false)
	for door: Dictionary in view.doors:
		if not door.front:
			_open_to(door.at, FlatRules.EXIT, true)
	if floors > 1 and not _place_stairs(root, front.at if not front.is_empty() else root.block.get_center()):
		return false
	for bar in _bars:
		if bar.halls.size() == 2:
			# The two hallways meet at the stairs.
			var at: float = spine.get_center()[bar.axis] if bar == root and floors > 1 else bar.block.get_center()[bar.axis]
			_add_slot(bar, bar.rows[1], at, FlatRules.HALL, "hall")
	_fill()
	return true


# --- Bars ---

func _cut_bars(shape: PackedVector2Array, block: Rect2, depth: int) -> void:
	var view := { "outline": shape, "block": block }
	HousePlan._cut_wings_of(view)
	var bar := _new_bar(view)
	_bars.append(bar)
	for wing: PackedVector2Array in view.wings:
		var part := _snapped(HousePlan._main_block(wing))
		if depth < 4 and minf(part.size.x, part.size.y) >= FlatRules.PART_SIDE and part.get_area() >= FlatRules.PART_AREA:
			_cut_bars(wing, part, depth + 1)
			continue
		_small.append({ "shape": wing, "block": part, "beside": bar })
	view.wings = []


## A block with its sides moved onto those of the bars beside it. They are the same
## line on the map, but can be found a hand's width apart, which would leave a wall
## across the hallway.
func _snapped(block: Rect2) -> Rect2:
	var low := block.position
	var high := block.end
	for bar in _bars:
		var axis := _touch(block, bar.block)
		if axis >= 0:
			if absf(low[axis] - bar.block.end[axis]) < CLOSE:
				low[axis] = bar.block.end[axis]
			else:
				high[axis] = bar.block.position[axis]
	return Rect2(low, high - low)


static func _new_bar(view: Dictionary) -> Dictionary:
	return { "view": view, "block": view.block, "axis": -1, "halls": PackedFloat32Array(), "rows": [] as Array[Dictionary] }


## Lets the rooms of a bar go on into a small part beside it.
func _widen(shape: PackedVector2Array, bar: Dictionary) -> void:
	if not _bars.has(bar):
		return
	var block: Rect2 = bar.block
	bar.view.bumps.append(shape)
	# What lies round the corner of the block touches none of its rooms.
	var around := WorldMap._bounds_of(shape).grow(1.0)
	for x: Vector2 in [Vector2(around.position.x, block.position.x), Vector2(block.end.x, around.end.x)]:
		for y: Vector2 in [Vector2(around.position.y, block.position.y), Vector2(block.end.y, around.end.y)]:
			if x.y > x.x and y.y > y.x:
				for piece in Geometry2D.intersect_polygons(shape, WorldMap._rect_polygon(Rect2(x.x, y.x, x.y - x.x, y.y - y.x))):
					if WorldMap._area(piece) > 1.0:
						nooks.append(piece)


## Puts the hallways in a bar, and the rows beside them. `toward` is a point on its
## edge that a hallway should lead to if it can, or INF. `within`, across the bar,
## is where one has to be to meet the hallway it comes from.
func _set_halls(bar: Dictionary, axis: int, toward: Vector2, within := Vector2(-INF, INF)) -> bool:
	var across := 1 - axis
	var low: float = bar.block.position[across]
	var high: float = bar.block.end[across]
	var deep := high - low
	var hall := FlatRules.HALL
	if deep < FlatRules.ROW + hall:
		return false
	var halls := PackedFloat32Array()
	if deep >= FlatRules.TWO_HALLS_FROM:
		halls = [low + FlatRules.OUTER_ROW, high - FlatRules.OUTER_ROW - hall]
		if halls[0] < within.x or halls[0] + hall > within.y:
			if halls[1] < within.x or halls[1] + hall > within.y:
				return false
	else:
		# In the middle if it can be, or at the far side of a thin bar, so that the
		# homes face the street.
		var choices := [high - hall, low]
		if deep >= FlatRules.HOMES_BOTH_SIDES * 2.0 + hall:
			choices = [(low + high - hall) / 2.0]
			for at: float in [toward[across] - hall / 2.0, within.x, within.y - hall]:
				if is_finite(at):
					choices.append(clampf(at, low + FlatRules.HOMES_BOTH_SIDES, high - FlatRules.HOMES_BOTH_SIDES - hall))
			choices.append_array([high - hall, low])
		elif is_finite(toward.x) and absf(toward[across] - low) < absf(toward[across] - high) and _at_end(bar, axis, toward):
			choices.reverse()
		var found := false
		for at: float in choices:
			if at >= within.x - 0.01 and at + hall <= within.y + 0.01:
				halls = [at]
				found = true
				break
		if not found:
			return false
	bar.axis = axis
	bar.halls = halls
	bar.rows = [] as Array[Dictionary]
	var from := low
	for i in halls.size() + 1:
		var to: float = halls[i] if i < halls.size() else high
		if to - from > 0.1:
			bar.rows.append({ "from": from, "to": to, "hall_first": i > 0, "shared": halls.size() == 2 and i == 1, "slots": [] as Array[Dictionary] })
		from = to + hall
	return true


## Joins every bar's hallway to one that leads to the stairs already.
func _join_bars() -> void:
	var joined := [_bars[0]]
	var left := _bars.slice(1)
	var grew := true
	while grew and not left.is_empty():
		grew = false
		for bar: Dictionary in left.duplicate():
			for other: Dictionary in joined:
				if _join(bar, other):
					joined.append(bar)
					left.erase(bar)
					grew = true
					break
		if not grew:
			grew = _add_link(joined, left)
	for bar: Dictionary in left:
		# Nothing leads there but someone's home.
		nooks.append(bar.view.outline)
		_bars.erase(bar)


## Turns a small part that touches both a joined bar and another one into a hall.
func _add_link(joined: Array, left: Array) -> bool:
	for part in _small:
		if left.any(func(bar: Dictionary) -> bool: return _touch(part.block, bar.block) >= 0):
			var link := _new_bar({ "outline": part.shape, "block": part.block, "bumps": [] as Array[PackedVector2Array] })
			for other: Dictionary in joined:
				if _join(link, other):
					_small.erase(part)
					joined.append(link)
					cells.append(["hall", part.block.grow(1.0), 0, link.view, false])
					return true
	return false


## The axis on which one block is right beside another, with space for a hallway
## between them, or -1.
static func _touch(p: Rect2, q: Rect2) -> int:
	for normal in 2:
		var side := 1 - normal
		if (absf(p.position[normal] - q.end[normal]) < CLOSE or absf(p.end[normal] - q.position[normal]) < CLOSE) \
				and minf(p.end[side], q.end[side]) - maxf(p.position[side], q.position[side]) >= FlatRules.HALL + 0.1:
			return normal
	return -1


func _join(bar: Dictionary, other: Dictionary) -> bool:
	var mine: Rect2 = bar.block
	var its: Rect2 = other.block
	var normal := _touch(mine, its)
	if normal >= 0:
		var side := 1 - normal
		var after := absf(mine.position[normal] - its.end[normal]) < CLOSE
		var shared := Vector2(maxf(mine.position[side], its.position[side]), minf(mine.end[side], its.end[side]))
		var spot := Vector2.ZERO
		spot[normal] = its.end[normal] if after else its.position[normal]
		# If their hallways could be one straight line, they should be.
		var within := shared
		if other.axis == normal:
			for hall: float in other.halls:
				if hall >= shared.x and hall + FlatRules.HALL <= shared.y:
					within = Vector2(hall, hall + FlatRules.HALL)
		if not _bars.has(bar):
			# A hall between two bars, all of it.
			spot[side] = (within.x + within.y) / 2.0
			_open(other, spot, FlatRules.HALL, "hall")
			return true
		var long := 0 if mine.size.x >= mine.size.y else 1
		for axis: int in [long, 1 - long]:
			if axis == normal:
				for range_: Vector2 in [within, shared]:
					if _set_halls(bar, axis, Vector2.INF, range_):
						var hall: float = bar.halls[0]
						if hall < shared.x - 0.01 or hall + FlatRules.HALL > shared.y + 0.01:
							hall = bar.halls[-1]
						spot[side] = hall + FlatRules.HALL / 2.0
						_open(other, spot, FlatRules.HALL, "hall")
						return true
			elif _set_halls(bar, axis, Vector2.INF):
				spot[side] = (within.x + within.y) / 2.0
				_open(other, spot, FlatRules.HALL, "hall")
				_open(bar, spot, FlatRules.HALL, "hall")
				return true
	return false


# --- Openings in the rows ---

func _open_to(door: Vector2, wide: float, is_exit: bool) -> void:
	var bar := _bar_at(door)
	if not is_exit or bar.block.size[bar.axis] >= FlatRules.EXITS_FROM:
		_open(bar, door, wide, "exit" if is_exit else "hall")


## The bar a door leads into.
func _bar_at(spot: Vector2) -> Dictionary:
	var best := INF
	var found := _bars[0]
	for bar in _bars:
		var away := spot.distance_to(spot.clamp(bar.block.position, bar.block.end))
		if away < best - 0.05:
			best = away
			found = bar
	return found


static func _at_end(bar: Dictionary, axis: int, spot: Vector2) -> bool:
	var from_ends := minf(absf(spot[axis] - bar.block.position[axis]), absf(spot[axis] - bar.block.end[axis]))
	var from_sides := minf(absf(spot[1 - axis] - bar.block.position[1 - axis]), absf(spot[1 - axis] - bar.block.end[1 - axis]))
	return from_ends < from_sides


## Keeps the way free from a spot on a bar's edge to its hallway.
func _open(bar: Dictionary, spot: Vector2, wide: float, kind: String) -> void:
	if bar.rows.is_empty():
		return # a hall already
	var axis: int = bar.axis
	var across := spot[1 - axis]
	if _at_end(bar, axis, spot):
		for hall: float in bar.halls:
			if across > hall + 0.5 and across < hall + FlatRules.HALL - 0.5:
				return
		for row: Dictionary in bar.rows:
			if across >= row.from - 0.5 and across <= row.to + 0.5:
				_add_slot(bar, row, spot[axis], wide, kind)
				return
		return
	var row: Dictionary = bar.rows[0] if absf(across - bar.block.position[1 - axis]) < absf(across - bar.block.end[1 - axis]) else bar.rows[-1]
	# In a bar with homes on one side, the hallway itself may be at this wall.
	var edge: float = bar.block.position[1 - axis] if absf(across - bar.block.position[1 - axis]) < absf(across - bar.block.end[1 - axis]) else bar.block.end[1 - axis]
	if minf(absf(row.from - edge), absf(row.to - edge)) < 0.1:
		_add_slot(bar, row, spot[axis], wide, kind)


func _add_slot(bar: Dictionary, row: Dictionary, at: float, wide: float, kind: String) -> void:
	var low: float = bar.block.position[bar.axis]
	var high: float = bar.block.end[bar.axis]
	var from := clampf(at - wide / 2.0, low, high - wide)
	# No slivers between it and the end of the building.
	if from - low < 0.8:
		from = low
	elif high - from - wide < 0.8:
		from = high - wide
	var slot := { "from": from, "to": from + wide, "kind": kind }
	for other: Dictionary in row.slots.duplicate():
		if other.from < slot.to + 0.8 and other.to > slot.from - 0.8:
			slot.from = minf(slot.from, other.from)
			slot.to = maxf(slot.to, other.to)
			slot.kind = "exit" if slot.kind == "exit" and other.kind == "exit" else "hall"
			row.slots.erase(other)
	row.slots.append(slot)


## Finds a place for the stairs in one of the rows, as near the front door as goes.
## They always run front to back, so in a wide building they are in an opening
## that goes from the front to the hallway, and in a deep one beside the hallway.
func _place_stairs(bar: Dictionary, door: Vector2) -> bool:
	var axis: int = bar.axis
	var low: float = bar.block.position[axis]
	var high: float = bar.block.end[axis]
	var wide := FlatRules.HALL + HouseRules.STAIR_WIDTH if axis == 0 else _flight_length + _landing * 2.0
	if high - low < wide:
		return false
	var best := INF
	var chosen := {}
	for row: Dictionary in bar.rows:
		var deep: float = row.to - row.from
		if row.shared or (axis == 0 and deep < _flight_length + _landing):
			continue
		var places := PackedFloat32Array([low, high - wide, door[axis] - wide / 2.0, door[axis] - 0.8, door[axis] + 0.8 - wide, (low + high - wide) / 2.0])
		for slot: Dictionary in row.slots:
			places.append_array([slot.from - wide, slot.to, slot.from, slot.to - wide])
		for i in 24:
			places.append(lerpf(low, high - wide, i / 23.0))
		for place in places:
			var from := clampf(place, low, high - wide)
			var far := Vector2.ZERO
			far[axis] = from + wide / 2.0
			far[1 - axis] = row.from if row.hall_first else row.to
			var cost := far.distance_to(door)
			var gap_low := from - low
			var gap_high := high - from - wide
			for slot: Dictionary in row.slots:
				if slot.from < from + wide - 0.01 and slot.to > from + 0.01:
					# The landing by the outside wall serves a door as well as an
					# opening of its own. Beside the hallway, the stairs would block it.
					var inside: bool = slot.from >= from - 0.01 and slot.to <= from + wide + 0.01
					cost += 0.0 if axis == 0 and inside else 1000.0
				elif slot.to <= from + 0.01:
					gap_low = minf(gap_low, from - slot.to)
				else:
					gap_high = minf(gap_high, slot.from - from - wide)
			for gap: float in [gap_low, gap_high]:
				if gap > 0.01 and gap < FlatRules.END_HOME.x:
					cost += 12.0
			if cost < best:
				best = cost
				chosen = { "row": row, "from": from }
	if chosen.is_empty() or best >= 1000.0:
		return false
	var row: Dictionary = chosen.row
	var from: float = chosen.from
	row.slots = row.slots.filter(func(s: Dictionary) -> bool: return s.to <= from + 0.01 or s.from >= from + wide - 0.01)
	row.slots.append({ "from": from, "to": from + wide, "kind": "stairs" })
	var hall_side: float = row.from if row.hall_first else row.to
	if axis == 0:
		# On the side of the opening away from the door.
		var left := door.x > from + wide / 2.0
		stairs = Rect2(from if left else from + FlatRules.HALL, hall_side if row.hall_first else hall_side - _flight_length, HouseRules.STAIR_WIDTH, _flight_length)
		spine = Rect2(from, row.from, wide, row.to - row.from)
		# Something shared across the hallway keeps the homes there opposite these.
		if high - low >= FlatRules.EXITS_FROM:
			for other: Dictionary in bar.rows:
				if other != row and not other.shared and other.slots.is_empty():
					other.slots.append({ "from": from, "to": from + wide, "kind": "common" })
	else:
		stairs = Rect2(hall_side if row.hall_first else hall_side - HouseRules.STAIR_WIDTH, from + _landing, HouseRules.STAIR_WIDTH, _flight_length)
		spine = Rect2(stairs.position.x - (FlatRules.HALL if row.hall_first else 0.0), from, FlatRules.HALL + HouseRules.STAIR_WIDTH, wide)
	return true


# --- Filling the rows ---

func _fill() -> void:
	var gaps: Array[Dictionary] = []
	for bar in _bars:
		var low: float = bar.block.position[bar.axis]
		var high: float = bar.block.end[bar.axis]
		for hall: float in bar.halls:
			_add(bar, "hall", low, high, hall, hall + FlatRules.HALL)
		for row: Dictionary in bar.rows:
			row.slots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.from < b.from)
			var from := low
			for slot: Dictionary in row.slots + [{ "from": high, "to": high, "kind": "" }]:
				if slot.from - from > 0.1:
					gaps.append({ "bar": bar, "row": row, "from": from, "to": slot.from, "ends": [from == low, slot.from == high] })
				if slot.kind == "stairs":
					_add_stairs(bar, row, slot)
				elif slot.kind == "common":
					_add(bar, FlatRules.SHARED[0], slot.from, slot.to, row.from, row.to)
				elif slot.kind == "exit":
					_add(bar, "hall", slot.from, slot.to, row.from, row.to, 0, true)
				elif slot.kind == "hall":
					_add(bar, "hall", slot.from, slot.to, row.from, row.to)
				from = slot.to
	var family := _rng.randf() < FlatRules.FAMILY_CHANCE
	var standard := { true: _standard_width(gaps, true, family), false: _standard_width(gaps, false, family) }
	for gap in gaps:
		var row: Dictionary = gap.row
		if row.shared:
			var count := maxi(1, roundi((gap.to - gap.from) / 10.0))
			for i in count:
				_add(gap.bar, FlatRules.SHARED[i % 2], lerpf(gap.from, gap.to, float(i) / count), lerpf(gap.from, gap.to, (i + 1.0) / count), row.from, row.to)
			continue
		var widths := _widths(gap.to - gap.from, standard[row.to - row.from >= FlatRules.DEEP_ROW], gap.ends)
		var from: float = gap.from
		for i in widths.size():
			_add_home(gap.bar, row, from, from + widths[i], i % 2 == 1)
			from += widths[i]


## How wide the standard home is: whatever leaves the best homes at the ends.
func _standard_width(gaps: Array[Dictionary], deep_rows: bool, family: bool) -> float:
	var here := gaps.filter(func(g: Dictionary) -> bool: return not g.row.shared and (g.row.to - g.row.from >= FlatRules.DEEP_ROW) == deep_rows)
	var total := 0.0
	for gap: Dictionary in here:
		total += gap.to - gap.from
	var sizes: Array = FlatRules.SHALLOW
	if deep_rows:
		sizes = FlatRules.TWO_BEDROOMS if family or total / FlatRules.ONE_BEDROOM[1] > FlatRules.MOST_HOMES else FlatRules.ONE_BEDROOM
	if total / sizes[2] > FlatRules.MOST_HOMES:
		return minf(total / FlatRules.MOST_HOMES, 24.0)
	var best := INF
	var chosen: float = sizes[1]
	for i in 22:
		var wide: float = lerpf(sizes[0], sizes[2], i / 21.0)
		var cost := absf(wide - sizes[1]) * 0.5
		for gap: Dictionary in here:
			for home: float in _widths(gap.to - gap.from, wide, gap.ends):
				if absf(home - wide) > 0.02:
					cost += 1.0 + 4.0 * maxf(FlatRules.END_HOME.x - home, 0.0) + 2.0 * maxf(home - FlatRules.END_HOME.y, 0.0)
		if cost < best:
			best = cost
			chosen = wide
	return chosen


## The widths of the homes in a stretch of row: standard ones, and what is left
## over at the ends of the building.
func _widths(length: float, standard: float, ends: Array) -> PackedFloat32Array:
	var homes := PackedFloat32Array()
	if length < standard + FlatRules.END_HOME.x * 0.8:
		if length > FlatRules.END_HOME.y:
			return [length / 2.0, length / 2.0]
		return [length]
	if ends[0] and ends[1] and length >= standard * 2.0 + FlatRules.END_HOME.x * 2.0:
		var middle := floori((length - FlatRules.TWO_BEDROOMS_FROM * 2.0) / standard)
		if middle < 1:
			middle = 1
		homes.resize(middle + 2)
		homes.fill(standard)
		homes[0] = (length - standard * middle) / 2.0
		homes[-1] = homes[0]
		return homes
	var count := floori((length - FlatRules.TWO_BEDROOMS_FROM) / standard)
	if length - (count + 1) * standard >= FlatRules.END_HOME.x or count < 1:
		count += 1
	count = maxi(count, 1)
	var rest := length - count * standard
	if rest < FlatRules.END_HOME.x:
		count -= 1
		rest += standard
	homes.resize(count + 1)
	homes.fill(standard)
	homes[0 if ends[0] else -1] = rest
	return homes


func _add(bar: Dictionary, type: String, from: float, to: float, near: float, far: float, home := 0, is_exit := false) -> void:
	var low := Vector2(from, near) if bar.axis == 0 else Vector2(near, from)
	var high := Vector2(to, far) if bar.axis == 0 else Vector2(far, to)
	if minf(high.x - low.x, high.y - low.y) > 0.05:
		cells.append([type, Rect2(low, high - low), home, bar.view, is_exit])


func _add_stairs(bar: Dictionary, row: Dictionary, slot: Dictionary) -> void:
	cells.append(["stairs", stairs, 0, bar.view, false])
	if bar.axis == 0:
		# Beside the flight, and the landing at its far end.
		var beside: float = slot.from if stairs.position.x > slot.from + 0.1 else stairs.end.x
		_add(bar, "hall", beside, beside + FlatRules.HALL, stairs.position.y, stairs.end.y)
		if row.hall_first:
			_add(bar, "hall", slot.from, slot.to, stairs.end.y, row.to)
		else:
			_add(bar, "hall", slot.from, slot.to, row.from, stairs.position.y)
		return
	_add(bar, "hall", slot.from, stairs.position.y, stairs.position.x, stairs.end.x)
	_add(bar, "hall", stairs.end.y, slot.to, stairs.position.x, stairs.end.x)
	if row.hall_first:
		_add(bar, FlatRules.SHARED[0], slot.from, slot.to, stairs.end.x, row.to)
	else:
		_add(bar, FlatRules.SHARED[0], slot.from, slot.to, row.from, stairs.position.x)


## One home, between `from` and `to` along the hallway.
func _add_home(bar: Dictionary, row: Dictionary, from: float, to: float, turned: bool) -> void:
	if to - from < HouseRules.ROOMS.living.side:
		_add(bar, FlatRules.SHARED[1], from, to, row.from, row.to)
		return
	_homes += 1
	place_home(func(type: String, left: float, right: float, near: float, far: float) -> void:
		var low := to - right if turned else from + left
		var high := to - left if turned else from + right
		if row.hall_first:
			_add(bar, type, low, high, row.from + near, row.from + far, _homes)
		else:
			_add(bar, type, low, high, row.to - far, row.to - near, _homes)
	, to - from, row.to - row.from)


## The rooms of a home that takes up `wide` of the hallway and is `deep`. `place`
## gets each one's type, where it is along the hallway, and how far from it.
static func place_home(place: Callable, wide: float, deep: float) -> void:
	if deep < FlatRules.DEEP_ROW:
		_place_shallow(place, wide, deep)
		return
	var by_hall := clampf(deep * 0.36, FlatRules.BY_HALL.x, FlatRules.BY_HALL.y)
	if wide < FlatRules.END_HOME.x - 0.05:
		# One room, with the kitchen by the entry if there is space for one.
		var bath := FlatRules.BATH if wide >= FlatRules.BATH + FlatRules.ENTRY else wide - FlatRules.ENTRY
		var kitchen := wide - bath - FlatRules.ENTRY >= 2.1
		place.call("bath", 0.0, bath, 0.0, by_hall)
		place.call("entry", bath, bath + FlatRules.ENTRY if kitchen else wide, 0.0, by_hall)
		if kitchen:
			place.call("kitchen", bath + FlatRules.ENTRY, wide, 0.0, by_hall)
		place.call("living", 0.0, wide, by_hall, deep)
		return
	var two := wide >= FlatRules.TWO_BEDROOMS_FROM
	var bedroom := clampf(wide * (0.27 if two else 0.4), FlatRules.BEDROOM.x, FlatRules.BEDROOM.y)
	var main := clampf(wide * 0.31, FlatRules.MAIN_BEDROOM.x, FlatRules.MAIN_BEDROOM.y) if two else 0.0
	var living := wide - main
	# Behind the bedroom: its closet, and the bath, which opens off the entry.
	var closet := FlatRules.CLOSET if bedroom >= FlatRules.CLOSET + FlatRules.BATH - 0.1 else 0.0
	if closet > 0.0:
		place.call("closet", 0.0, closet, 0.0, by_hall)
	place.call("bath", closet, bedroom, 0.0, by_hall)
	place.call("entry", bedroom, bedroom + FlatRules.ENTRY, 0.0, by_hall)
	place.call("kitchen", bedroom + FlatRules.ENTRY, living, 0.0, by_hall)
	place.call("bedroom", 0.0, bedroom, by_hall, deep)
	place.call("living", bedroom, living, by_hall, deep)
	if two:
		var ensuite := main - FlatRules.CLOSET if main >= FlatRules.CLOSET + 1.7 else main
		place.call("ensuite", living, living + ensuite, 0.0, by_hall)
		if ensuite < main:
			place.call("closet", living + ensuite, wide, 0.0, by_hall)
		place.call("main_bedroom", living, wide, by_hall, deep)


## A home with its rooms in one line along the hallway. People come in by the
## living room.
static func _place_shallow(place: Callable, wide: float, deep: float) -> void:
	var at := 0.0
	if deep >= 4.7 and wide >= 5.8:
		at = clampf(wide * 0.28, 2.5, 3.4)
		place.call("bath", 0.0, at, 0.0, 2.2)
		place.call("kitchen", 0.0, at, 2.2, deep)
	elif wide >= 5.0:
		at = 1.8
		place.call("bath", 0.0, at, 0.0, deep)
		if wide >= 9.8:
			place.call("kitchen", at, at + 2.5, 0.0, deep)
			at += 2.5
	var bedroom := clampf((wide - at) * 0.44, FlatRules.BEDROOM.x, 4.6) if wide - at >= 5.8 else 0.0
	place.call("living", at, wide - bedroom, 0.0, deep)
	if bedroom > 0.0:
		place.call("bedroom", wide - bedroom, wide, 0.0, deep)


# --- Windows ---

## The windows of one floor, as HousePlan.windows keeps them. Each room's are
## spread evenly over its own stretch of outside wall, so the same home gets the
## same windows everywhere, right above each other. `outer` is as _shared_edges()
## gives it, and `walls` are the outside walls, in world units.
static func windows(rooms: Array[Dictionary], outer: Array, to_world: Transform2D, walls: Array) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for edge: Dictionary in _joined(outer):
		var rule: Array = FlatRules.WINDOWS.get(rooms[edge.room].type, [])
		if rule.is_empty():
			continue
		var a: Vector2 = to_world * (edge.a as Vector2)
		var b: Vector2 = to_world * (edge.b as Vector2)
		var length := a.distance_to(b)
		var kind: String = rule[0]
		var half: float = rule[1] / 2.0
		if kind == "wide" and length < rule[1] + FlatRules.WINDOW_MARGIN * 2.0:
			kind = "sash"
			half = FlatRules.WINDOWS.bedroom[1] / 2.0
		if length < half * 2.0 + FlatRules.WINDOW_MARGIN * 2.0:
			continue
		var count := maxi(1, floori(length / rule[2]))
		for i in count:
			var window := _on_wall(a.lerp(b, (i + 0.5) / count), half, (b - a) / length, walls)
			if not window.is_empty():
				window.kind = kind
				found.append(window)
	return found


## Outer edges with those that carry on from each other made into one. A slanted
## wall cuts a room's edge in two, and neither half may have room for a window.
static func _joined(outer: Array) -> Array:
	var by_room := {}
	for edge: Dictionary in outer:
		by_room.get_or_add(edge.room, []).append(edge.duplicate())
	var joined := []
	for edges: Array in by_room.values():
		for edge: Dictionary in edges:
			var next := edges.find_custom(func(other: Dictionary) -> bool:
				return other != edge and edge.b.distance_to(other.a) <= HousePlan.TOUCH \
						and (edge.b - edge.a as Vector2).normalized().dot((other.b - other.a as Vector2).normalized()) > 0.95)
			if next >= 0:
				edges[next].a = edge.a
				edge.merge({ "a": Vector2.INF, "b": Vector2.INF }, true)
			else:
				joined.append(edge)
	return joined


## A window's two ends on the outside wall at `middle`, or nothing if there is no
## room for it there.
static func _on_wall(middle: Vector2, half: float, along: Vector2, walls: Array) -> Dictionary:
	for wall: Dictionary in walls:
		var way: Vector2 = (wall.b - wall.a).normalized()
		if absf(way.dot(along)) < 0.95:
			continue
		var at := (middle - wall.a as Vector2).dot(way)
		var room := half + FlatRules.WINDOW_MARGIN
		if at < room or at > wall.a.distance_to(wall.b) - room or absf((middle - wall.a as Vector2).cross(way)) > OFF_WALL:
			continue
		if wall.door and absf((wall.door_at - wall.a as Vector2).dot(way) - at) < wall.door_width / 2.0 + room:
			continue
		return { "a": wall.a + way * (at - half), "b": wall.a + way * (at + half) }
	return {}
