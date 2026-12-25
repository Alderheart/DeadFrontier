class_name Containers
extends RefCounted
## What is in each container that someone opened, and what containers there are near a spot.
## The game server has one of these and decides what is found. A phone that plays alone has
## its own.
##
## A container is a Dictionary: { "key", "kind", "at" }. The key is the same on every phone
## and on the server, as they all furnish buildings and park cars alike. `kind` is from
## LootRules, and `at` is its middle, in the world. One in a building also has its
## "building" and "level", a car on the street its "car", and one that works its "vehicle".

## How far someone reaches, from their middle to that of the container, across the floor.
const REACH := 2.1
## How high a trunk is over the ground.
const TRUNK_HEIGHT := 1.0

## Key -> what is in it.
var opened := {}
var _seed := 0


## The server's seed is a secret, or phones could tell what is where.
func _init(from_seed: int) -> void:
	_seed = from_seed


## Opens one, and decides what is in it the first time.
func open(container: Dictionary) -> Gear:
	if not opened.has(container.key):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_seed, container.key])
		opened[container.key] = LootRules.fill(container.kind, rng)
	return opened[container.key]


func is_empty(key: String) -> bool:
	return opened.has(key) and opened[key].contents.is_empty()


## A name for the container of a kind in a place. Rounded, as places are not always
## reckoned alike to the last digit.
static func key_of(kind: String, at: Vector2, level := 0) -> String:
	return "%s %d %d %d" % [kind, roundi(at.x * 10.0), roundi(at.y * 10.0), level]


## Whether this one can be looted in this run. All phones and the server work it out alike,
## and it says nothing about what is inside.
static func is_lootable(key: String, run_seed: int) -> bool:
	return posmod(hash([run_seed, "loot", key]), LootRules.ONE_IN) == 0


## Whether to highlight one: it can be looted, and is not known to be empty. `searched` is
## WorldMap.searched.
static func is_highlighted(key: String, searched: Dictionary, run_seed: int) -> bool:
	return is_lootable(key, run_seed) and not searched.get(key, false)


## The containers to loot that someone standing at `spot` can reach, `further` than usual if given.
static func around(spot: Vector3, town: Town, vehicles: Array, further := 0.0) -> Array[Dictionary]:
	var near: Array[Dictionary] = []
	var flat := Vector2(spot.x, spot.z)
	var home := town.building_at(spot)
	var world := town.world
	var plan := world.plan_of(home) if home >= 0 else null
	if plan:
		var base := world.ground.floor_of(home)
		var level := plan.level_at(spot.y - base)
		# Not from the stairs.
		if absf(spot.y - base - level * HousePlan.FLOOR_HEIGHT) < 0.6 and world.furniture_of(home, level):
			for one in world.furniture_of(home, level).containers(level):
				if one.at.distance_to(flat) < REACH + further:
					near.append({ "key": one.key, "kind": one.kind, "building": home, "level": level,
							"at": Vector3(one.at.x, base + level * HousePlan.FLOOR_HEIGHT + one.height, one.at.y) })
	for car: Dictionary in world.cars_near(Rect2(flat, Vector2.ZERO).grow(REACH + further)):
		if not world.parked.has(car):
			var at := _back_of(car.kind, car.at, car.turn)
			near.append({ "key": key_of("trunk", car.at), "kind": "trunk", "car": car, "at": Vector3(at.x, world.ground.under(car.at) + TRUNK_HEIGHT, at.y) })
	for vehicle: Vehicle in vehicles:
		if not vehicle.state.locked and vehicle.state.driver == null:
			near.append({ "key": key_of_vehicle(vehicle), "kind": "trunk", "vehicle": vehicle, "at": _trunk_of(vehicle) })
	return near.filter(func(one: Dictionary) -> bool: return is_lootable(one.key, world.run_seed) and within_reach(spot, one, town, further))


## Its lock is the one thing about a working car that all phones know and never changes.
static func key_of_vehicle(vehicle: Vehicle) -> String:
	return "vehicle %d" % vehicle.state.lock_seed


## True for the trunk of a working car that is not where it was, or that someone got into.
static func has_moved(container: Dictionary) -> bool:
	if not container.has("vehicle"):
		return false
	var vehicle: Variant = container.vehicle
	return not is_instance_valid(vehicle) or vehicle.state.driver != null or _trunk_of(vehicle).distance_to(container.at) > 0.3


static func _trunk_of(vehicle: Vehicle) -> Vector3:
	var spot := vehicle.global_position
	var at := _back_of(vehicle.kind, Vector2(spot.x, spot.z), vehicle.global_rotation.y)
	return Vector3(at.x, spot.y + TRUNK_HEIGHT, at.y)


## True when someone standing at `spot` can reach it, `further` than usual if given.
static func within_reach(spot: Vector3, container: Dictionary, town: Town, further := 0.0) -> bool:
	var at: Vector3 = container.at
	if Vector2(spot.x - at.x, spot.z - at.z).length() > REACH + further or absf(spot.y - at.y) > HousePlan.FLOOR_HEIGHT * 0.9:
		return false
	if town.building_at(at) != town.building_at(spot):
		return false # not through the wall of a garage
	# Level, as a counter is lower than the eyes, and not quite to the wall it stands at.
	var from := Vector3(spot.x, at.y, spot.z)
	var ray := PhysicsRayQueryParameters3D.create(from, from.lerp(at, 0.7), Zombie.WALL_MASK)
	return town.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func _back_of(kind: String, at: Vector2, turn: float) -> Vector2:
	var box: Array = Cars.SOLIDS[kind][0]
	return at + Vector2(0, box[0].y + box[1].y).rotated(-turn)


# --- What it looks like ---

## Shows a container opened, or emptied so that nothing highlights it any more. Every phone
## does this for whatever anyone in the game opened. `told` is the container, or its "key",
## "at" and "level", and may be far from here.
static func show_searched(told: Dictionary, is_empty_now: bool, town: Town, vehicles: Array) -> void:
	if town.world.searched.get(told.key) == is_empty_now:
		return
	town.world.searched[told.key] = is_empty_now
	for vehicle: Vehicle in vehicles:
		if key_of_vehicle(vehicle) == told.key:
			vehicle.highlight_trunk(is_highlighted(told.key, town.world.searched, town.world.run_seed))
			return
	var home := town.building_at(told.at)
	if told.key.begins_with("trunk"):
		town.redraw_cars(Vector2(told.at.x, told.at.z))
	elif home >= 0:
		town.redraw_furniture(home, told.get("level", 0))
