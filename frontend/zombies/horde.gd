class_name Horde
extends Node
## Puts zombies and dead bodies in the streets and buildings around the survivors as
## the map builds, and takes them away behind them. It runs on the phone of someone
## playing alone, and on the game server for everyone in a game.
##
## In a game with a server, the phone's own horde only lays the bodies, which come out
## the same everywhere, and never knows which of them can get up.

const ZOMBIE := preload("res://zombies/zombie.tscn")
## From a player. Far enough to be past the corners of a wide phone.
const MIN_SPAWN_DISTANCE := 26.0
## Indoors they are out of sight, so they may be closer.
const MIN_INDOOR_DISTANCE := 10.0
## High up in a building they wait on the next floor, behind a ceiling, so closer still.
const MIN_FLOOR_DISTANCE := 6.0
## Zombies waiting in each built chunk, outdoors, on average. The part after the
## point is the chance of one more.
const OUTDOOR_ZOMBIES := 1.65
## The chance that each floor of a building with a door has a zombie on it.
const INDOOR_CHANCE := 0.44
## No more than this many at once, so a phone keeps up.
const MAX_ZOMBIES := 50
## With several survivors there may be more, as they can be in different streets. The
## game server keeps up with this many.
const MAX_FOR_A_GROUP := 120
## A body this close to where one got up is that one, in meters.
const SAME_BODY := 0.3

signal spawned(zombie: Zombie)
signal body_rose(at: Vector3)

var town: Town
var run_seed := 0
## Everyone the zombies can go after. The zombies share this list.
var survivors: Array[Survivor] = []
## Zombies and bodies become children of this.
var place: Node
## The groups they are in. The game server has its own names, so that a test can run it
## beside a phone.
var zombie_group := "zombies"
var corpse_group := "corpses"
## Draws those just added only if they can be seen. The game server draws none.
var has_screen := true
## True on a phone whose zombies come from the game server.
var only_bodies := false
## Chunks that have had their zombies put in. Leaving a chunk empties it, so
## coming back finds it filled again.
var populated := {}
## The same for floors high up (see UpperFloor), as Vector2i(building, floor). One stays in
## here once everyone on it is dead, so the way back down is clear.
var populated_floors := {}
## Places of dead zombies that got up. They are not found lying there again.
var risen := {}
## The same as phones are told it: only where they lay.
var risen_at: Array[Vector3] = []
## What is left to do for chunks built during play, as [chunk, Callable]. One a frame,
## since everyone in a chunk at once would hold up the game.
var _waiting: Array[Array] = []


## Starts filling the chunks there are, and every new one.
func begin() -> void:
	town.chunk_built.connect(_populate_soon)
	town.chunk_freed.connect(empty)
	town.floor_built.connect(_populate_floor)
	town.floor_freed.connect(_empty_floor)
	populate_all()


func populate_all() -> void:
	var built: Array = town.chunks.keys()
	built.sort()
	for chunk: Vector2i in built:
		populate(chunk)
	for at: Vector2i in town.upper_floors:
		_populate_floor(at.x, at.y)


func zombies() -> Array[Node]:
	return get_tree().get_nodes_in_group(zombie_group)


func corpses() -> Array[Node]:
	return get_tree().get_nodes_in_group(corpse_group)


func _process(_delta: float) -> void:
	if not _waiting.is_empty():
		_do_next()


## Puts zombies in a newly built chunk: a few outdoors, out of the survivors'
## sight, and some waiting in dark buildings.
func populate(chunk: Vector2i) -> void:
	var others := _waiting
	_waiting = []
	_populate_soon(chunk)
	while not _waiting.is_empty():
		_do_next()
	_waiting = others


## Does the same over the next frames.
func _populate_soon(chunk: Vector2i) -> void:
	if populated.has(chunk):
		return
	# The dead watch the others go on, and those still find bodies.
	if not only_bodies and not survivors.any(func(one: Survivor) -> bool: return one.is_alive()):
		return
	populated[chunk] = true
	if not only_bodies:
		_waiting.append([chunk, _add_zombies.bind(chunk)])
	_waiting.append([chunk, _add_corpses.bind(chunk)])


func _do_next() -> void:
	var job: Array = _waiting.pop_front()
	job[1].call()


func _add_corpses(chunk: Vector2i) -> void:
	for spot in CorpsePlaces.in_chunk(town, chunk):
		_waiting.push_front([chunk, _lay_corpse.bind(spot)])


func _add_zombies(chunk: Vector2i) -> void:
	var world := town.world
	var chunk_rng := RandomNumberGenerator.new()
	chunk_rng.seed = hash([run_seed, chunk])
	var spots: Array[Vector3] = []
	var outdoors := int(OUTDOOR_ZOMBIES) + int(chunk_rng.randf() < fmod(OUTDOOR_ZOMBIES, 1.0))
	for attempt in outdoors * 6:
		var spot := town.open_point_in(chunk_rng, chunk)
		if spot.is_finite() and out_of_view(spot):
			spots.append(spot)
			if spots.size() == outdoors:
				break
	for id in world.buildings_in(chunk):
		if world.owners[id] != chunk or not world.has_door(id) \
				or survivors.any(func(one: Survivor) -> bool: return town.contains(id, one.global_position, 2.0)):
			continue
		var plan := world.plan_of(id)
		for level in plan.levels.size() if plan else 1:
			if chunk_rng.randf() >= INDOOR_CHANCE:
				continue
			var spot := town.point_inside(chunk_rng, id, level)
			if spot.is_finite() and distance_to_nearest(spot) >= MIN_INDOOR_DISTANCE:
				spots.append(spot)
	var fitting := spots.slice(0, _room_left())
	fitting.reverse()
	for spot in fitting:
		_waiting.push_front([chunk, spawn.bind(spot, chunk_rng)])


## How many more zombies there may be.
func _room_left() -> int:
	var most := mini(MAX_ZOMBIES * survivors.size(), MAX_FOR_A_GROUP) if survivors.size() > 1 else MAX_ZOMBIES
	return maxi(most - zombies().size(), 0)


## Does for a floor high up what populate() does for the lower ones, by the same chances.
func _populate_floor(id: int, level: int) -> void:
	if not only_bodies and not survivors.any(func(one: Survivor) -> bool: return one.is_alive()):
		return
	var chunk := town.world.owners[id]
	var body := CorpsePlaces.on_floor(town, id, level)
	if not body.is_empty():
		_waiting.append([chunk, _lay_corpse.bind(body)])
	if only_bodies or populated_floors.has(Vector2i(id, level)):
		return
	populated_floors[Vector2i(id, level)] = true
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([run_seed, town.world._place_seed(id), level])
	if luck.randf() >= INDOOR_CHANCE or _room_left() == 0:
		return
	var spot := town.point_inside(luck, id, level)
	if spot.is_finite() and distance_to_nearest(spot) >= MIN_FLOOR_DISTANCE:
		_waiting.append([chunk, spawn.bind(spot, luck)])


## Takes away whoever is on a floor high up that everyone has left. If a zombie was still
## there, one will be again.
func _empty_floor(id: int, level: int) -> void:
	var is_there := func(at: Vector3) -> bool:
		return town.building_at(at) == id and roundi((at.y - town.world.ground.floor_of(id)) / HousePlan.FLOOR_HEIGHT) == level
	for zombie: Zombie in zombies():
		if zombie.remote == null and zombie.state != Zombie.State.CHASING and is_there.call(zombie.global_position):
			zombie.queue_free()
			populated_floors.erase(Vector2i(id, level))
	for corpse: Corpse in corpses():
		if is_there.call(corpse.position):
			corpse.queue_free()


## Meters to the nearest survivor.
func distance_to_nearest(spot: Vector3) -> float:
	var nearest := INF
	for one in survivors:
		nearest = minf(nearest, spot.distance_to(one.global_position))
	return nearest


## Puts a dead zombie at one of CorpsePlaces, and decides whether it can get up.
func _lay_corpse(spot: Dictionary) -> void:
	if risen.has(spot.place):
		return
	var corpse := Corpse.new()
	corpse.place = spot.place
	corpse.clip = spot.clip
	corpse.position = Vector3(spot.at.x, town.world.ground.under(spot.at) + spot.level * HousePlan.FLOOR_HEIGHT, spot.at.y)
	corpse.rotation.y = spot.turn
	corpse.group = corpse_group
	corpse.town = town
	corpse.survivors = survivors
	if risen_at.any(func(at: Vector3) -> bool: return at.distance_to(corpse.position) < SAME_BODY):
		corpse.free()
		return
	var fate: RandomNumberGenerator = spot.luck
	corpse.kind = Zombie.random_kind(fate)
	corpse.outfit = posmod(hash(fate.state), ZombieModel.LOOKS)
	# Never right where the run starts, before the player has looked around.
	corpse.rises = fate.randf() < Corpse.RISE_CHANCE and distance_to_nearest(corpse.position) > MIN_INDOOR_DISTANCE
	if only_bodies:
		corpse.rises = false
	corpse.wake_range = fate.randf_range(Corpse.WAKE_RANGE.x, Corpse.WAKE_RANGE.y)
	corpse.wake_delay = fate.randf_range(Corpse.WAKE_DELAY.x, Corpse.WAKE_DELAY.y)
	corpse.woke.connect(raise)
	corpse.visible = not has_screen or town.shows(corpse.position)
	place.add_child(corpse)


## Swaps a corpse for a zombie in the same pose, which gets up.
func raise(corpse: Corpse) -> void:
	risen[corpse.place] = true
	risen_at.append(corpse.position)
	var fate := PlaceSeed.rng([run_seed, corpse.place], "risen")
	spawn(corpse.position, fate, corpse)
	body_rose.emit(corpse.position)
	corpse.queue_free()
	corpse.hide()


## Without the game server from now on, so it fills the streets itself.
func take_over() -> void:
	only_bodies = false
	for one: Node in zombies() + corpses():
		one.remove_from_group(zombie_group)
		one.remove_from_group(corpse_group)
		one.queue_free()
	populated.clear()
	populated_floors.clear()
	_waiting.clear()
	populate_all()


## The game server says that the body lying there got up.
func remove_body(at: Vector3) -> void:
	risen_at.append(at)
	for corpse: Corpse in corpses():
		if corpse.position.distance_to(at) < SAME_BODY:
			corpse.queue_free()
			corpse.hide()


## True when a spot outdoors is too far away to be on screen from above.
func out_of_view(spot: Vector3) -> bool:
	for one in survivors:
		if spot.distance_to(one.global_position) < MIN_SPAWN_DISTANCE:
			return false
	return true


## Takes away the zombies in a chunk left behind. Chasing ones follow on.
func empty(chunk: Vector2i) -> void:
	populated.erase(chunk)
	for at: Vector2i in populated_floors.keys():
		if town.world.owners[at.x] == chunk:
			populated_floors.erase(at)
	_waiting = _waiting.filter(func(job: Array) -> bool: return job[0] != chunk)
	for zombie: Zombie in zombies():
		if zombie.remote == null and zombie.state != Zombie.State.CHASING \
				and WorldMap.chunk_of(Vector2(zombie.global_position.x, zombie.global_position.z)) == chunk:
			zombie.queue_free()
	for corpse: Corpse in corpses():
		if WorldMap.chunk_of(Vector2(corpse.position.x, corpse.position.z)) == chunk:
			corpse.queue_free()


## Of a kind of its own, or getting up as `corpse` if given.
func spawn(at: Vector3, from: RandomNumberGenerator, corpse: Corpse = null) -> Zombie:
	var zombie: Zombie = ZOMBIE.instantiate()
	zombie.pace = from.randf_range(-1.0, 1.0)
	zombie.kind = Zombie.random_kind(from)
	zombie.walk = from.randi() % ZombieModel.WALKS.size()
	zombie.run_luck = from.randf()
	# Read the generator state without advancing the gameplay sequence.
	zombie.outfit = posmod(hash(from.state), ZombieModel.LOOKS)
	if corpse:
		zombie.kind = corpse.kind
		zombie.outfit = corpse.outfit
		zombie.rises_with = corpse.clip
		zombie.rises_facing = corpse.rotation.y
	add(zombie, at)
	return zombie


## Adds a zombie whose own values are set.
func add(zombie: Zombie, at: Vector3) -> void:
	zombie.survivors = survivors
	zombie.town = town
	zombie.group = zombie_group
	zombie.leaves_body = has_screen
	zombie.position = at
	# From the first frame, or it would be seen for a moment in a closed building.
	zombie.visible = not has_screen or town.shows(at)
	place.add_child(zombie)
	zombie.reset_physics_interpolation()
	spawned.emit(zombie)


func clear() -> void:
	for zombie: Zombie in zombies():
		# Without bodies, since dozens falling at once would stall a phone.
		zombie.queue_free()
	# Those that would have got up are now as dead as the rest.
	for corpse: Corpse in corpses():
		corpse.rises = false
		corpse.set_physics_process(false)
