class_name ServerVehicles
extends Node3D
## The working cars of a game on its server: who may get in, where each one is, and what
## it runs over. See GameServer.
##
## The driver's phone moves the car, as it does their player, and says where the driver
## sits. The server puts the car there if it can have got there.

## Only so that the admin menu cannot fill the server.
const MOST := 30
## How much faster than its top speed a car may seem, as messages do not come evenly.
const FASTER := 1.15
## How far from a car someone may ask for something about it, in meters from its middle.
const NEAR := 7.0
## How far from a new car the one who puts it down may be.
const NEAR_NEW := 40.0
## A car that is driven is here instead of among what is solid, or friends beside one that
## each phone shows a moment late would be put back. Zombies still bump into it.
const DRIVEN_LAYER := 0b1000000

var server: GameServer
## By the number phones know them by.
var cars := {}
var _next_id := 1
var _noise_in := Vehicle.NOISE_EVERY


func _init(whose: GameServer) -> void:
	server = whose
	name = "Vehicles"


## A guest wants something, by { "do", "id" }: "unlock", "enter", "start", or "leave", which
## has "at" for where they get out. Or "put", a new car, which has what CAR has.
func asked(guest: GameServer.Guest, sent: Dictionary) -> void:
	if guest.body == null or not guest.body.alive and sent.get("do") != "leave":
		return
	if sent.get("do") == "put":
		_put(guest, sent)
		return
	if sent.get("do") == "leave":
		get_out(guest, Wire.place(sent.get("at")))
		return
	var car: Vehicle = cars.get(int(sent.id)) if sent.get("id") is float else null
	if car == null or car.global_position.distance_to(guest.pose.at) > NEAR:
		return
	match sent.get("do"):
		"unlock":
			if not guest.me.belongings.has(Vehicles.PICK):
				return
			car.state.unlock()
		"enter":
			if guest.car or not car.state.enter(guest.id):
				return
			guest.car = car
			car.collision_layer = DRIVEN_LAYER
			guest.pose.at = car.seat()
			guest.body.global_position = car.seat()
		"start":
			if not car.state.start(guest.id):
				return
			car.unpark(server.town)
	server.tell_all(_tell(car))


func _put(guest: GameServer.Guest, sent: Dictionary) -> void:
	var at := Wire.place(sent.get("at"))
	if cars.size() >= MOST or not at.is_finite() or at.distance_to(guest.pose.at) > NEAR_NEW \
			or not Vehicle.KINDS.has(sent.get("kind")) or not sent.get("turn") is float or not sent.get("lock") is float:
		return
	sent.locked = true
	sent.running = false
	sent.driver = 0
	sent.level = Vehicles.LOCK_LEVEL
	var car := Vehicle.told(sent)
	car.id = _next_id
	_next_id += 1
	cars[car.id] = car
	add_child(car)
	car.ground = server.town.world.ground
	car.stand()
	car.park(server.town)
	server.tell_all(_tell(car))


## Frees the seat. The car stays where it is, and they stand at `at` if they can get there.
func get_out(guest: GameServer.Guest, at := Vector3.INF) -> void:
	var car := guest.car
	if car == null:
		return
	guest.car = null
	car.state.leave(guest.id)
	if at.is_finite() and at.distance_to(car.global_position) < NEAR:
		# Checked before the car is solid again, as they come out of it.
		guest.allowance = GameServer.MAX_SPEED
		if server._can_walk(guest, at):
			guest.pose.at = at
			guest.me.at = at
			guest.body.global_position = at
	car.collision_layer = 1
	car.park(server.town)
	server.tell_all(_tell(car))


## Someone new hears of every car.
func introduce(guest: GameServer.Guest) -> void:
	for car: Vehicle in cars.values():
		guest.send(_tell(car))


## Puts a car where its driver has come.
func carry(car: Vehicle, pose: Wire.Pose) -> void:
	var before := car.global_position
	car.seat_at(pose.at, pose.turn)
	car.motion.speed = lerpf(car.motion.speed, car.ahead().dot(car.global_position - before) * Wire.RATE, 0.5)


## A guest says that their car ran into zombies.
func ran_over(guest: GameServer.Guest, sent: Dictionary) -> void:
	if guest.car == null or not guest.body.alive or not sent.get("speed") is float or not sent.get("hits") is Array:
		return
	var car := guest.car
	var velocity := car.ahead() * clampf(sent.speed, 0.0, car.motion.top)
	if car.motion.speed < 0.0:
		velocity = -velocity
	for hit: Variant in sent.hits.slice(0, 12):
		if not hit is Dictionary or not hit.get("zombie") is float:
			continue
		var zombie := server.combat.zombie_of(int(hit.zombie))
		if zombie == null or zombie.health <= 0.0:
			continue
		# The phone shows zombies late, and the car has gone on since.
		if zombie.global_position.distance_to(car.global_position) < NEAR + ServerCombat.LATE:
			Vehicle.run_over(zombie, car.global_position, velocity, guest.body)
		else:
			guest.zombies.erase(int(hit.zombie)) # their phone may have dropped it already


func _physics_process(delta: float) -> void:
	_noise_in -= delta
	if _noise_in <= 0.0:
		_noise_in = Vehicle.NOISE_EVERY
		for guest in server.guests:
			if guest.car and absf(guest.car.motion.speed) > Vehicle.HARMLESS:
				server.combat.make_noise(guest.car.global_position, Vehicle.HEARD)


func _tell(car: Vehicle) -> PackedByteArray:
	return Wire.json(Wire.FromServer.CAR, car.tell())
