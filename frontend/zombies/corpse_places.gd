class_name CorpsePlaces
extends RefCounted
## Picks where dead zombies lie about outdoors and in buildings, and where they sit
## against a wall. All of it follows from the place on Earth (see PlaceSeed), so a
## body is there in every run. Which of them get up is up to the run: see main.gd.
##
## A place is { "place", "at", "level", "turn", "clip", "luck" }: where the body
## would stand if it got up, the floor, which way it faces, how it lies, and random
## numbers for the rest.

## Outdoors, one body is tried for in each square this wide, in world units.
const SPACING := 40.0
const OUTDOOR_CHANCE := 0.45
## The chance that a building has a body sitting against it outside.
const OUTSIDE_WALL_CHANCE := 0.2
## The chance that a floor of a building has a body, and that it sits.
const INDOOR_CHANCE := 0.2
const INDOOR_SITTING := 0.6
## Room around the middle of a lying body, and around its feet when it sits.
const LYING_ROOM := 1.15
const SITTING_ROOM := 0.4
## How far a sitting body's legs reach from the wall's middle line.
const LEGS := 1.35
const DOOR_GAP := 2.0
## A wall must be this long to sit against, and the body this far from its ends.
const SHORTEST_WALL := 2.4
const CORNER_GAP := 0.9
## The camera looks north, so a wall hides whoever sits on its north side. Walls may
## face this far north, from 0 to 1.
const MOST_NORTH := 0.3
const TRIES := 8


## The places in a chunk. The tiles around it must have been read.
static func in_chunk(town: Town, chunk: Vector2i) -> Array[Dictionary]:
	var world := town.world
	var found: Array[Dictionary] = []
	var rect := WorldMap.chunk_rect(chunk)
	for square in PlaceSeed.squares(world, rect, SPACING):
		var spot := _outdoors(world, square)
		if not spot.is_empty() and rect.has_point(spot.at):
			found.append(spot)
	for id in world.buildings_in(chunk):
		if world.owners[id] != chunk:
			continue
		var outside := _outside_wall(world, id)
		if not outside.is_empty():
			found.append(outside)
		if not world.has_door(id):
			continue
		var plan := world.plan_of(id)
		for level in plan.levels.size() if plan else 1:
			var inside := _indoors(town, id, level)
			if not inside.is_empty():
				found.append(inside)
	return found


## True when a body may lie within `reach` of a spot outdoors, for things that
## should not cover one.
static func near(world: WorldMap, spot: Vector2, reach: float) -> bool:
	reach += LYING_ROOM
	for square in PlaceSeed.squares(world, Rect2(spot, Vector2.ZERO).grow(reach), SPACING):
		var lying := _drawn_outdoors(square)
		if not lying.is_empty() and lying.at.distance_to(spot) < reach:
			return true
	for id in world.buildings_near(Rect2(spot, Vector2.ZERO).grow(reach + LEGS)):
		var sitting := _outside_wall(world, id)
		if not sitting.is_empty() and sitting.at.distance_to(spot) < reach:
			return true
	return false


static func _outdoors(world: WorldMap, square: Dictionary) -> Dictionary:
	var spot := _drawn_outdoors(square)
	return spot if not spot.is_empty() and world.is_open(spot.at, LYING_ROOM) else {}


## Before looking whether there is room.
static func _drawn_outdoors(square: Dictionary) -> Dictionary:
	var luck := PlaceSeed.rng(square.place, "corpse")
	if luck.randf() >= OUTDOOR_CHANCE:
		return {}
	var at: Vector2 = square.corner + square.size * Vector2(luck.randf(), luck.randf())
	return { "place": square.place, "at": at, "level": 0, "turn": luck.randf_range(-PI, PI), "clip": _pick(Corpse.LYING, luck), "luck": luck }


static func _outside_wall(world: WorldMap, id: int) -> Dictionary:
	var place := [world.place_seed(id), "outside"]
	var luck := PlaceSeed.rng(place, "corpse")
	# Doors are only placed once all the clues around are in.
	if luck.randf() >= OUTSIDE_WALL_CHANCE or not world.knows_walls(id):
		return {}
	var walls := world.walls_of(id)
	for attempt in TRIES:
		var spot := _against(walls[luck.randi() % walls.size()], luck)
		if spot.is_empty():
			continue
		var out: Vector2 = spot.out
		if world.contains(id, spot.at) or not world.is_open(spot.at, SITTING_ROOM) or not world.is_open(spot.foot + out * LEGS, SITTING_ROOM):
			continue
		if world.near_door(spot.at, DOOR_GAP):
			continue
		return _sitting(place, spot, 0, luck)
	return {}


static func _indoors(town: Town, id: int, level: int) -> Dictionary:
	var world := town.world
	var place := [world.place_seed(id), level]
	var luck := PlaceSeed.rng(place, "corpse")
	if luck.randf() >= INDOOR_CHANCE:
		return {}
	if luck.randf() >= INDOOR_SITTING:
		var spot := town.point_inside(luck, id, level, LYING_ROOM)
		if not spot.is_finite():
			return {}
		return { "place": place, "at": Vector2(spot.x, spot.z), "level": level, "turn": luck.randf_range(-PI, PI), "clip": _pick(Corpse.LYING, luck), "luck": luck }
	var walls := world.walls_on(id, level)
	for attempt in TRIES * 2:
		var spot := _against(walls[luck.randi() % walls.size()], luck)
		if spot.is_empty() or not town.is_free_inside(id, level, spot.at, SITTING_ROOM) \
				or not town.is_free_inside(id, level, spot.foot + spot.out * LEGS, SITTING_ROOM):
			continue
		return _sitting(place, spot, level, luck)
	return {}


## A random spot along a wall, on either side of it: { "foot", "out", "at" }, or
## nothing when that is by a door, hidden behind the wall or the wall is too short.
static func _against(wall: Dictionary, luck: RandomNumberGenerator) -> Dictionary:
	var a: Vector2 = wall.a
	var b: Vector2 = wall.b
	var length := a.distance_to(b)
	# Drawn first, so that what is in the way never changes the next try.
	var share := luck.randf()
	var side := 1.0 if luck.randf() < 0.5 else -1.0
	if length < SHORTEST_WALL:
		return {}
	var along := (b - a) / length
	var out := along.orthogonal() * side
	if out.y < -MOST_NORTH:
		return {}
	var foot := a + along * lerpf(CORNER_GAP, length - CORNER_GAP, share)
	if wall.door:
		var door: Vector2 = wall.get("door_at", (a + b) / 2.0)
		if door.distance_to(foot) < wall.get("door_width", WorldMap.DOOR_WIDTH) / 2.0 + CORNER_GAP:
			return {}
	return { "foot": foot, "out": out, "at": foot + out * (MapChunk.WALL_THICKNESS / 2.0 + Corpse.WALL_GAP) }


static func _sitting(place: Variant, spot: Dictionary, level: int, luck: RandomNumberGenerator) -> Dictionary:
	# People face -Z.
	return { "place": place, "at": spot.at, "level": level, "turn": atan2(-spot.out.x, -spot.out.y),
			"clip": _pick(Corpse.SITTING, luck), "luck": luck }


static func _pick(clips: Array, luck: RandomNumberGenerator) -> String:
	return clips[luck.randi() % clips.size()]
