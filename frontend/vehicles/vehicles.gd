class_name Vehicles
extends Node3D
## The working cars in the world, and what the player can do with the nearest one: pick
## its lock with a lock pick, get in, start it, drive and get out. ActionButtons shows
## what is possible, and the minigames are Interactions.
##
## A seated player is carried along in the driver's seat and not drawn, and sees the
## road from there. In a game with a
## server, that decides who gets in and tells of the cars (ServerVehicles), and friends'
## cars follow their drivers. The player's own car is moved here, at once.

## The player got in or out, or can drive now.
signal seated_changed
signal collided(speed_lost: float)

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
## Nobody gets out of a car that is faster, in meters a second.
const LEAVE_SPEED := 2.5
## How far from its middle the camera looks ahead of a car at its top speed, across and
## up or down the screen, and how much further away it is then, and in one that stands.
const LOOK_AHEAD := Vector2(9.0, 4.0)
const FAR_RISE := 1.7
const NEAR_RISE := 1.25
## The driver's number while there is no server.
const ALONE := 1

var player: Player
var town: Town
var hud: Hud
var interactions: InteractionMenu
var camera_rig: CameraRig
var searching: Searching
## The connection to the game server, or null.
var link: GameLink
var all: Array[Vehicle] = []
## The one the player sits in, or null.
var driven: Vehicle

var _noise_in := 0.0


func begin() -> void:
	interactions.finished.connect(_on_finished)
	hud.actions.used.connect(use)
	player.falls_out.connect(leave)


## From now on the cars are the game server's.
func play_online(through: GameLink) -> void:
	link = through
	link.welcomed.connect(_forget_all)
	link.car_told.connect(_on_told)
	link.put_back.connect(func(at: Vector3) -> void:
		if driven:
			driven.seat_at(at, driven.global_rotation.y)
			driven.motion.speed = 0.0
			driven.reset_physics_interpolation())
	for told: Dictionary in link.cars.values():
		_on_told(told)


## The game server is gone for good, so the cars are this phone's.
func go_alone() -> void:
	link = null
	for car in all:
		car.state.driver = ALONE if car == driven else null
		if car != driven:
			car.park(town)


func _forget_all() -> void:
	if driven:
		_stand_up(_place_to_stand(driven))
	for car in all:
		car.unpark(town)
		car.queue_free()
	all.clear()


## The server says how a car is.
func _on_told(told: Dictionary) -> void:
	var car: Vehicle = null
	for known in all:
		if known.id == int(told.id):
			car = known
	if car == null:
		car = Vehicle.told(told)
		_add(car)
	else:
		car.take(told)
	if car.state.driver == link.my_id:
		if car.state.running:
			car.unpark(town)
		if driven != car:
			_sit_in(car)
		_update_driving()
		return
	if car == driven:
		_stand_up(_place_to_stand(car))
	if car.state.driver == null:
		# Where the server has it. The phone that drove it may be a little further.
		if car.global_position.distance_to(Wire.place(told.at)) > 0.05:
			car.unpark(town)
			car.global_position = Wire.place(told.at)
			car.global_rotation.y = told.turn
			car.reset_physics_interpolation()
		car.park(town)
	else:
		car.unpark(town)


func _add(car: Vehicle) -> void:
	add_child(car)
	car.ground = town.world.ground
	car.stand()
	all.append(car)
	car.highlight_trunk(Containers.is_highlighted(Containers.key_of_vehicle(car), town.world.searched, town.world.run_seed))
	car.reset_physics_interpolation()
	if car.state.driver == null:
		car.park(town)


## Puts a locked car in a free place near the player, on a street if there is one.
## False when there is no room.
func spawn(kind: String, rng: RandomNumberGenerator) -> bool:
	var color := Color(str(Cars.PAINTS.keys()[rng.rand_weighted(PackedFloat32Array(Cars.PAINTS.values()))]))
	var place := _find_place(kind, color, rng)
	if place.is_empty():
		return false
	var vehicle := Vehicle.new(kind, place, VehicleState.new(LOCK_LEVEL, rng.randi()))
	if link:
		link.ask_car("put", { "kind": kind, "color": color.to_html(false), "at": Wire.list(vehicle.position), "turn": vehicle.rotation.y, "lock": vehicle.state.lock_seed })
		vehicle.free()
	else:
		_add(vehicle)
	return true


func nearest() -> Vehicle:
	var spot := _player_spot()
	var found: Vehicle = null
	var least := REACH
	if player.global_position.y > 0.5:
		return null # upstairs
	var home := town.building_at(player.global_position)
	for vehicle in all:
		if vehicle.global_position.distance_to(player.global_position) > 8.0 or town.building_at(vehicle.global_position) != home:
			continue # not through the wall of a garage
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
		if absf(driven.motion.speed) < LEAVE_SPEED:
			can.append("leave")
	else:
		var near := nearest()
		if near and near.state.driver == null:
			can.append("pick" if near.state.locked else "enter")
	return can


## Someone looking at a trunk, or at a shelf beside the car, wants what is in it, and not the
## driver's seat.
func _offers() -> Array[String]:
	var offers := possible()
	if searching and searching.can_search():
		offers.erase("pick")
		offers.erase("enter")
		offers.append(Searching.SEARCH)
	return offers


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
			if link:
				link.ask_car("enter", { "id": near.id })
			elif near.state.enter(ALONE):
				_sit_in(near)
		"start":
			interactions.open(CarKey.new(), driven, player.touch_mode)
		"leave":
			if _place_to_stand(driven).is_finite():
				leave()
			else:
				hud.show_message("There is no room to get out here.", 3.0)


## Gets out, or falls out, even if there is hardly room.
func leave() -> void:
	if driven == null:
		return
	var car := driven
	var at := _place_to_stand(car)
	if not at.is_finite():
		at = car.seat()
	if link:
		link.ask_car("leave", { "at": Wire.list(at) })
	car.state.leave(car.state.driver)
	_stand_up(at)
	car.park(town)


func _sit_in(car: Vehicle) -> void:
	driven = car
	player.car = car
	player.look = Vector2.ZERO
	player.seated = true
	_carry_player()
	player.reset_physics_interpolation()
	_update_driving()


func _stand_up(at: Vector3) -> void:
	if driven == null:
		return
	driven.motion.speed = 0.0
	# It was seen from the car.
	player.look.x = wrapf(player.look.x + driven.global_rotation.y, -PI, PI)
	driven = null
	player.car = null
	player.seated = false
	player.global_position = at if at.is_finite() else player.global_position
	player.reset_physics_interpolation()
	camera_rig.lead = Vector3.ZERO
	camera_rig.rise = 1.0
	_update_driving()


func _update_driving() -> void:
	player.driving = driven != null and driven.state.running
	seated_changed.emit()


## The player goes where the car goes.
func _carry_player() -> void:
	player.global_position = driven.seat()
	player.global_rotation = driven.global_rotation


## Where someone getting out of a car can stand: at the driver's door if there is room, or
## else at another side. INF when there is none.
func _place_to_stand(car: Vehicle) -> Vector3:
	var half: Vector2 = Cars.SOLIDS[car.kind][0][1]
	var room := 0.65
	var query := PhysicsShapeQueryParameters3D.new()
	var body: CapsuleShape3D = preload("res://player/player_shape.tres").duplicate()
	body.radius += 0.05
	query.shape = body
	query.collision_mask = Vehicle.SOLID
	var space := get_world_3d().direct_space_state
	for spot: Vector2 in [Vector2(-half.x - room, 0.1), Vector2(half.x + room, 0.1), Vector2(-half.x - room, 1.8), Vector2(half.x + room, 1.8),
			Vector2(-half.x - room, -1.8), Vector2(half.x + room, -1.8), Vector2(0, half.y + room), Vector2(0, -half.y - room)]:
		var at := car.to_global(Vector3(spot.x, 0, spot.y))
		query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * body.height / 2.0)
		if not town.is_built(at) or not space.intersect_shape(query, 1).is_empty():
			continue
		# Not on the other side of a wall.
		var ray := PhysicsRayQueryParameters3D.create(car.seat() + Vector3.UP, at + Vector3.UP, Vehicle.SOLID, [car.get_rid()])
		if space.intersect_ray(ray).is_empty():
			return at
	return Vector3.INF


func _on_finished(subject: Variant, solved: bool) -> void:
	if not solved or not subject is Vehicle:
		return
	if not is_instance_valid(subject):
		return
	if link:
		link.ask_car("unlock" if subject.state.locked else "start", { "id": subject.id })
	elif subject.state.locked:
		subject.state.unlock()
	elif subject.state.start(ALONE):
		subject.unpark(town)
		_update_driving()


func _physics_process(delta: float) -> void:
	if player == null or town == null:
		return
	if driven:
		_drive(delta)
	if link:
		for car in all:
			if car != driven and link.others.has(car.state.driver):
				car.follow(link.others[car.state.driver].global_position, link.others[car.state.driver].global_rotation.y, delta)
		for id: int in link.others:
			var other: OtherPlayer = link.others[id]
			other.car = null
			for car in all:
				if car.state.driver == id:
					other.car = car
			other.visible = other.car == null
	hud.actions.offer(_offers())
	# They are in the same place on the screen.
	hud.key_help.self_modulate.a = 0.0 if hud.actions.visible else 1.0
	var drawn := player.get_global_transform_interpolated().origin
	for vehicle in all:
		# One with someone in it has nobody to show behind it.
		vehicle.show_inside(camera_rig.target.model if camera_rig.first_person and camera_rig.target.car == vehicle else null)
		vehicle.show_player_at(drawn if vehicle.state.driver == null else Vector3(0, -1000, 0), player.first_person)


func _drive(delta: float) -> void:
	var pedals: Array[float] = [0.0, 0.0]
	if player.driving and not player.busy:
		pedals = _pedals()
	if player.driving:
		var before := driven.motion.speed
		driven.drive(pedals[0], pedals[1], delta, town)
		_run_over(delta)
		var lost := absf(before - driven.motion.speed)
		if lost > 4.0:
			collided.emit(lost)
	_carry_player()
	var share := driven.motion.speed / driven.motion.top
	var way := driven.ahead() * share
	# The camera trails behind whatever moves, by this much.
	var trails := driven.ahead() * driven.motion.speed / camera_rig.follow_speed
	camera_rig.lead = Vector3(way.x * LOOK_AHEAD.x, 0, way.z * LOOK_AHEAD.y) + trails
	camera_rig.rise = lerpf(NEAR_RISE, FAR_RISE, minf(absf(share), 1.0)) if player.driving else 1.0


## What the player does with the pedals and the wheel, as CarDrive.step() takes them.
func _pedals() -> Array[float]:
	if player.touch_mode:
		var stick := player.move_stick
		if player.first_person:
			return driven.motion.by_stick(stick, player.sprint_held)
		# The stick points where to go on the screen, whichever way the car stands.
		var off := wrapf(atan2(-stick.x, -stick.y) - driven.global_rotation.y, -PI, PI) if stick != Vector2.ZERO else 0.0
		return driven.motion.toward(off, stick.length(), player.sprint_held)
	return [Input.get_axis("move_down", "move_up"), Input.get_axis("move_right", "move_left")]


func _run_over(delta: float) -> void:
	var velocity := driven.ahead() * driven.motion.speed
	var hits := driven.run_into(get_tree().get_nodes_in_group("zombies"))
	if link and not hits.is_empty():
		link.ran_over(hits, driven.global_position, velocity)
	for zombie in hits:
		if link == null:
			Vehicle.run_over(zombie, driven.global_position, velocity, player)
		driven.slowed_by(zombie, Vehicle.damage_at(velocity.length()) < zombie.max_health)
	_noise_in -= delta
	if link == null and _noise_in <= 0.0 and absf(driven.motion.speed) > Vehicle.HARMLESS:
		_noise_in = Vehicle.NOISE_EVERY
		for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
			zombie.hear(driven.global_position, Vehicle.HEARD)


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
					# All of it, as a car near the edge of a narrow street can stick out.
					if on_street and Array(place.outline).all(town.world.on_street):
						return place
					if fallback.is_empty():
						fallback = place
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
	query.transform = Transform3D(Basis(Vector3.UP, place.turn), Vector3(middle.x, 1.0 + town.world.ground.at(middle), middle.y))
	query.collision_mask = 1 | 2 | 4 | 8 | 16 # everything but the floors of ragdolls
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _can_reach(place: Dictionary) -> bool:
	var middle: Vector2 = place.bounds.get_center()
	var to := Vector3(middle.x, 0, middle.y)
	var path := town.find_path(player.global_position, to)
	return not path.is_empty() and path[-1].distance_to(middle) < 1.5
