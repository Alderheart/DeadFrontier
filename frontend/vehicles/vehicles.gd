class_name Vehicles
extends Node3D
## The working cars in the world, and what the player can do with the nearest one: pick
## its lock with a lock pick, get in, start it and get out. ActionButtons shows what is
## possible, and the minigames are Interactions.
##
## A seated player stays where they stood beside the car and is only not drawn, because
## the game server refuses anyone who is inside something solid. So zombies can still
## reach them there.

signal seated_changed

## How near the car's side the player must be.
const REACH := 1.6
## The cars' locks: see LockPuzzle.LEVELS.
const LOCK_LEVEL := 2
const PICK := "lock_pick"
## Where a new car is tried, in meters from the player.
const NEAREST := 4.0
const FURTHEST := 22.0
## Room left around a new car.
const GAP := 0.5

var player: Player
var town: Town
var hud: Hud
var interactions: InteractionMenu
var all: Array[Vehicle] = []
## The one the player sits in, or null.
var driven: Vehicle


func begin() -> void:
	interactions.finished.connect(_on_finished)
	hud.actions.used.connect(use)


## Puts a locked car in a free place near the player, on a street if there is one.
## Null when there is no room.
func spawn(kind: String, rng: RandomNumberGenerator) -> Vehicle:
	var color := Color(str(Cars.PAINTS.keys()[rng.rand_weighted(PackedFloat32Array(Cars.PAINTS.values()))]))
	var place := _find_place(kind, color, rng)
	if place.is_empty():
		return null
	var vehicle := Vehicle.new(kind, place, VehicleState.new(LOCK_LEVEL, rng.randi()))
	add_child(vehicle)
	all.append(vehicle)
	town.park(place)
	return vehicle


func nearest() -> Vehicle:
	var spot := _player_spot()
	var found: Vehicle = null
	var least := REACH
	# Not through the wall of a garage, or from upstairs.
	if player.global_position.y > 0.5 or town.building_at(player.global_position) >= 0:
		return null
	for vehicle in all:
		var far := vehicle.distance_to(spot)
		if far <= least:
			least = far
			found = vehicle
	return found


## What the player can do now, for ActionButtons.
func possible() -> Array[String]:
	var can: Array[String] = []
	# The game goes on behind a menu when friends are there.
	if player.health <= 0.0 or player.busy or interactions.is_open():
		return can
	if driven:
		if not driven.state.running:
			can.append("start")
		can.append("leave")
	else:
		var near := nearest()
		if near:
			can.append("pick" if near.state.locked else "enter")
	return can


## Does one of the things in possible().
func use(what: String) -> void:
	if not possible().has(what):
		return
	var near := nearest()
	match what:
		"pick":
			if player.belongings.has(PICK):
				interactions.open(LockPicking.new(near.state.lock_level, near.state.lock_seed), near, player.touch_mode)
			else:
				hud.show_message("It's locked. You need a lock pick.", 3.0)
		"enter":
			if near.state.enter(player):
				driven = near
				player.seated = true
				seated_changed.emit()
		"start":
			interactions.open(CarKey.new(), driven, player.touch_mode)
		"leave":
			leave()


func leave() -> void:
	if driven:
		driven.state.leave(player)
		driven = null
		player.seated = false
		seated_changed.emit()


func _on_finished(subject: Variant, solved: bool) -> void:
	if not solved or not subject is Vehicle:
		return
	if subject.state.locked:
		subject.state.unlock()
	else:
		subject.state.start(player)


func _physics_process(_delta: float) -> void:
	if player == null or town == null:
		return
	hud.actions.offer(possible())
	var drawn := player.get_global_transform_interpolated().origin
	for vehicle in all:
		vehicle.show_player_at(drawn, player.first_person)


func _player_spot() -> Vector2:
	return Vector2(player.global_position.x, player.global_position.z)


## The nearest free place on a street, or else anywhere outdoors, that the player can
## walk to.
func _find_place(kind: String, color: Color, rng: RandomNumberGenerator) -> Dictionary:
	var fallback := {}
	var from := _player_spot()
	var turned := rng.randf() * TAU
	var far := NEAREST
	while far <= FURTHEST:
		for i in 16:
			var middle := from + Vector2.from_angle(turned + TAU * i / 16.0) * far
			var on_street := town.world.on_street(middle)
			if not on_street and not fallback.is_empty():
				continue
			for heading in _headings(middle, on_street):
				var place := Cars.stand(kind, color, middle, heading, 0)
				if _is_free(place) and _can_reach(place):
					if on_street:
						return place
					fallback = place
					break
		far += 2.0
	return fallback


## Along the street, or any way where there is none.
func _headings(middle: Vector2, on_street: bool) -> Array[Vector2]:
	var ways: Array[Vector2] = []
	for i in 12:
		var way := Vector2.from_angle(PI * i / 12.0)
		if not on_street or [-7.0, -3.5, 3.5, 7.0].all(func(along: float) -> bool: return town.world.on_street(middle + way * along)):
			ways.append(way)
	return ways


func _is_free(place: Dictionary) -> bool:
	for corner: Vector2 in place.outline:
		var at := Vector3(corner.x, 0, corner.y)
		if not town.is_built(at) or town.building_at(at, GAP) >= 0 or town.world.in_water(corner, GAP):
			return false
	var solid: Array = Cars.SOLIDS[place.kind][0]
	var box := BoxShape3D.new()
	box.size = Vector3((solid[1].x + GAP) * 2.0, 1.6, (solid[1].y + GAP) * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	var middle: Vector2 = place.bounds.get_center()
	query.transform = Transform3D(Basis(Vector3.UP, place.turn), Vector3(middle.x, 1.0, middle.y))
	query.collision_mask = 1 | 2 | 4 | 8 | 16 # everything but the floors of ragdolls
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _can_reach(place: Dictionary) -> bool:
	var middle: Vector2 = place.bounds.get_center()
	var to := Vector3(middle.x, 0, middle.y)
	var path := town.find_path(player.global_position, to)
	return not path.is_empty() and path[-1].distance_to(middle) < 1.5
