class_name PlaceSeed
extends RefCounted
## Fixed random numbers for things the map does not say, such as where a tree or
## a parked car stands. They depend only on the place on Earth, so a street looks
## the same on every visit, whichever address a run started from.
##
## Meters and chunks are counted from the starting place, so they must never go
## into a seed. Use the names of places given here, which come from map tiles.


## Random numbers for one place. `what` keeps different things apart, so that a
## tree and a car at the same place do not share their luck.
static func rng(place: Variant, what: String) -> RandomNumberGenerator:
	var made := RandomNumberGenerator.new()
	made.seed = hash([place, what])
	return made


## A name for a line in a map tile, from its points as the tile holds them.
static func name_line(tile: Vector2i, raw: PackedVector2Array) -> int:
	return hash([tile, raw[0], raw[-1], raw.size()])


## Places every `step` along a street, one of the dictionaries that
## WorldMap.add_tile() reads: [{ "place", "at", "along" }]. The first is at a
## random distance, so that short streets get their share.
static func along(street: Dictionary, step: float, what: String) -> Array[Dictionary]:
	var places: Array[Dictionary] = []
	var points: PackedVector2Array = street.points
	var next := rng(street.key, what + " start").randf() * step
	var gone := 0.0
	for i in range(1, points.size()):
		var length := points[i - 1].distance_to(points[i])
		while next < gone + length:
			places.append({ "place": [street.key, places.size()], "at": points[i - 1].lerp(points[i], (next - gone) / length),
					"along": (points[i] - points[i - 1]) / length })
			next += step
		gone += length
	return places


## The squares of a grid about `spacing` wide that reach into a rectangle:
## [{ "place", "corner", "size" }]. Each map tile has a grid of its own.
static func squares(world: WorldMap, rect: Rect2, spacing: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	# A little wider, because a tile position in a Vector2 is only good to a meter or two.
	var around := rect.grow(4.0)
	var low := Vector2i(world._tile_position_of(around.position).floor())
	var high := Vector2i(world._tile_position_of(around.end).floor())
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			var tile := Vector2i(x, y)
			var box := world.tile_rect_of(tile)
			var count := maxi(1, roundi(_tile_width(y) / spacing))
			var size := box.size / count
			var first := Vector2i(((rect.position - box.position) / size).floor()).clampi(0, count)
			var last := Vector2i(((rect.end - box.position) / size).ceil()).clampi(0, count)
			for i in range(first.x, last.x):
				for j in range(first.y, last.y):
					found.append({ "place": [tile, i, j], "corner": box.position + Vector2(i, j) * size, "size": size })
	return found


## How wide a row of tiles is, in world units. A tile's box in the world will not
## do, because its width depends slightly on where the run started.
static func _tile_width(y: int) -> float:
	var n := float(1 << WorldMap.ZOOM)
	return 40075016.7 / n / cosh(PI * (1.0 - 2.0 * (y + 0.5) / n)) * WorldMap.SCALE
