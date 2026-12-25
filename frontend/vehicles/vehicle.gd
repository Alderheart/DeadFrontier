class_name Vehicle
extends AnimatableBody3D
## A car that works, unlike the wrecks in Cars: one of the clean models, painted, with
## wheels of its own. With the engine running it shakes a little and smokes from the
## exhaust. What it allows is up to VehicleState, how fast it goes and turns up to
## CarDrive, and this moves it and stops it at walls. The game server uses it too.

const MODELS := preload("res://map/street/clean_cars.glb")
const PICTURE := preload("res://map/street/clean_cars.png")
const SMOKE := preload("res://vehicles/exhaust_mesh.tres")
## The kinds there are, as named in MODELS, and what to call them.
const KINDS := { "Sedan": "Sedan", "SUV": "SUV", "Pickup": "Pickup truck", "Minivan": "Minivan", "SportsCar": "Sports car" }
const PUFFS := 5
const PUFF_TIME := 1.1
## Where the driver sits, from the middle of the car. Zombies at that door can reach them.
const SEAT := Vector3(-0.55, 0.0, 0.1)
## What stops a car: walls, trees, other cars, water and fences.
const SOLID := 0b10001
const MAX_SLIDES := 3
## Hitting something this squarely, from 0 to 1, throws it back a little.
const SQUARE := 0.7
const BOUNCE := 0.18
## Scraping along something turns the car along it, in radians a second at full speed.
const SCRAPE_TURN := 2.5
## Below this speed a car only shoves zombies aside, in meters a second. Each further one
## does this much damage.
const HARMLESS := 4.0
const DAMAGE_PER_SPEED := 7.0
## A body is thrown at most this fast.
const MOST_THROW := 13.0
## How far to the side of the car a zombie is still hit, in meters.
const HIT_ROOM := 0.3
## Seconds before it can hit the same zombie again.
const HIT_AGAIN := 0.5
## Zombies this near hear one that is moving, in meters, every so many seconds.
const HEARD := 20.0
const NOISE_EVERY := 1.0

## The number the game server knows it by.
var id := 0
var motion: CarDrive
## True while it is part of the map, for zombies to walk round. See park().
var parked := false
var kind: String
var state: VehicleState
## Where it stands, as in Cars.stand().
var place: Dictionary

## Kind -> the lid of its trunk, as a mesh marked as loot and as one that is not.
static var _trunks := {}

var _model: Node3D
## The land it drives on, where that has heights.
var ground: Terrain
## Which way is up from the ground under it, as the car sees it. Its model leans that way.
var _slope := Vector3.UP
var _cockpit: Cockpit
var _material := ShaderMaterial.new()
var _puffs: Array[MeshInstance3D] = []
var _time := 0.0
var _wheels: Array[Node3D] = []
var _wheel_radius := 0.45
var _lean := 0.0
## Zombie -> the time until which it is not hit again.
var _hit := {}


func _init(of_kind: String, at: Dictionary, with: VehicleState) -> void:
	kind = of_kind
	place = at
	state = with
	motion = CarDrive.new(kind)
	sync_to_physics = false
	collision_layer = 1
	collision_mask = SOLID
	position = Vector3(at.at.x, 0, at.at.y)
	rotation.y = at.turn
	StreetObjects.add_boxes(self, Cars.SOLIDS[kind], Vector2.ZERO, 0.0)
	var all: Node = MODELS.instantiate()
	_model = all.get_node(NodePath(kind))
	if not _trunks.has(kind):
		var lid: Mesh = all.get_node(NodePath(kind + "Trunk")).mesh
		_trunks[kind] = [Loot.marked(lid), lid]
	all.remove_child(_model)
	all.free()
	_model.owner = null
	add_child(_model)
	_material.shader = preload("res://map/street/car.gdshader")
	_material.set_shader_parameter("albedo_texture", PICTURE)
	_material.set_shader_parameter("paint", at.color)
	(_model as MeshInstance3D).material_override = _material
	for wheel: MeshInstance3D in _model.get_children():
		wheel.material_override = _material
		wheel.rotation_order = EULER_ORDER_YXZ
		_wheels.append(wheel)
		_wheel_radius = wheel.position.y
	_model.add_child(_make_trunk())
	for i in PUFFS:
		var puff := MeshInstance3D.new()
		puff.mesh = SMOKE
		puff.hide()
		add_child(puff)
		_puffs.append(puff)


## The lid of its trunk, marked as loot.
func _make_trunk() -> MeshInstance3D:
	var lid := MeshInstance3D.new()
	lid.name = "Trunk"
	lid.mesh = _trunks[kind][0]
	lid.material_override = _material
	return lid


## Only a trunk that can be looted and is not empty is highlighted.
func highlight_trunk(on: bool) -> void:
	_model.get_node(^"Trunk").mesh = _trunks[kind][0 if on else 1]


## How far a spot on the ground is from its sides.
func distance_to(spot: Vector2) -> float:
	var outline: PackedVector2Array = place_now().outline
	if Geometry2D.is_point_in_polygon(spot, outline):
		return 0.0
	var least := INF
	for i in outline.size():
		least = minf(least, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, outline[i], outline[(i + 1) % outline.size()])))
	return least


## The shader thins the car out where it would hide the player. In first person it does not.
func show_player_at(at: Vector3, first_person := false) -> void:
	_material.set_shader_parameter("clear_radius", 0.001 if first_person else Town.CLEAR_RADIUS)
	_material.set_shader_parameter("player_pos", at)


## For the one car, if any, that is seen through the eyes of its driver.
func show_inside(driver: PlayerModel) -> void:
	var inside := driver != null
	if inside == (_cockpit != null):
		return
	_material.set_shader_parameter("from_inside", inside)
	if inside:
		_cockpit = Cockpit.new(kind, driver)
		_model.add_child(_cockpit)
	else:
		_cockpit.queue_free()
		_cockpit = null


## All about it, for Wire.
func tell() -> Dictionary:
	var told := state.tell(state.driver if state.driver is int else 0)
	told.merge({ "id": id, "kind": kind, "color": place.color.to_html(false), "at": Wire.list(global_position), "turn": global_rotation.y })
	return told


## A car as tell() has it.
static func told(all: Dictionary) -> Vehicle:
	var at := Wire.place(all.at)
	var color := Color.from_string(str(all.get("color")), Color.WHITE)
	# Cars.stand() places it by the middle of its footprint.
	var middle := Vector2(at.x, at.z) + (Cars.SOLIDS[all.kind][0][0] as Vector2).rotated(-all.turn)
	var car := Vehicle.new(all.kind, Cars.stand(all.kind, color, middle, Vector2.UP.rotated(-all.turn), 0), VehicleState.new(int(all.level), int(all.lock)))
	car.id = int(all.get("id", 0))
	car.take(all)
	return car


## Takes in what may change: who is in it and what it allows.
func take(all: Dictionary) -> void:
	state.locked = all.locked
	state.running = all.running
	state.driver = int(all.driver) if int(all.driver) != 0 else null


## Where the driver is, in the world.
func seat() -> Vector3:
	return to_global(SEAT)


## The other way round: puts the car where its driver is.
func seat_at(at: Vector3, turn: float) -> void:
	global_rotation = Vector3(0, turn, 0)
	global_position = at - global_basis * SEAT
	stand()


## Puts it on the ground.
func stand() -> void:
	var spot := Vector2(global_position.x, global_position.z)
	global_position.y = ground.road_at(spot) if ground else 0.0
	_slope = global_basis.inverse() * ground.normal_at(spot) if ground else Vector3.UP


func ahead() -> Vector3:
	return -global_basis.z


## Drives for one physics step, with the pedals and wheel as CarDrive.step() takes them.
func drive(gas: float, steer: float, delta: float, town: Town) -> void:
	# Where the streets are not there yet, there are no walls to stop at either.
	var nose := ahead() * signf(motion.speed if motion.speed != 0.0 else gas)
	for reach: float in [4.0, 4.0 + absf(motion.speed)]:
		if not town.is_built(global_position + nose * reach):
			gas = 0.0
			motion.speed = move_toward(motion.speed, 0.0, CarDrive.BRAKES * 2.0 * delta)
	_turn(motion.step(gas, steer, delta))
	var way := ahead() * motion.speed * delta
	for i in MAX_SLIDES:
		if way.is_zero_approx():
			break
		var hit := move_and_collide(way)
		if hit == null:
			break
		var normal := hit.get_normal()
		normal.y = 0.0
		if normal.is_zero_approx():
			break
		normal = normal.normalized()
		var heading := ahead() * signf(motion.speed)
		var square := clampf(-heading.dot(normal), 0.0, 1.0)
		if square > SQUARE:
			motion.speed *= -BOUNCE
			break
		motion.speed *= 1.0 - square * square
		var along := heading.slide(normal)
		var turn := heading.signed_angle_to(along, Vector3.UP)
		_turn(signf(turn) * minf(absf(turn), SCRAPE_TURN * absf(motion.speed) / motion.top * delta))
		way = hit.get_remainder().slide(normal)
		way.y = 0.0
	stand()


## Turns it unless a corner would end up in a wall.
func _turn(by: float) -> void:
	if is_zero_approx(by):
		return
	var turned := global_transform
	turned.basis = Basis(Vector3.UP, by) * turned.basis
	if not test_move(turned, Vector3.ZERO, null, 0.001, true):
		global_transform = turned.orthonormalized()
		return
	# A hand's breadth to one side there may be room.
	for side: float in [-0.08, 0.08]:
		var aside := turned.translated(turned.basis.x * side)
		if not test_move(aside, Vector3.ZERO, null, 0.001, true) and not test_move(global_transform, aside.origin - global_position):
			global_transform = aside.orthonormalized()
			return


## Shows a car that someone else drives, where they are. The wheels follow from that.
func follow(at: Vector3, turn: float, delta: float) -> void:
	var before := global_position
	var turned := wrapf(turn - global_rotation.y, -PI, PI)
	seat_at(at, turn)
	var moved := global_position - before
	if moved.length() > Track.JUMP:
		reset_physics_interpolation()
		return
	motion.speed = lerpf(motion.speed, ahead().dot(moved) / delta, 0.3)
	var bend := atan(turned / delta * CarDrive.WHEELBASE / motion.speed) if absf(motion.speed) > 1.0 else 0.0
	motion.wheel = lerpf(motion.wheel, clampf(bend, -CarDrive.MOST_WHEEL, CarDrive.MOST_WHEEL), 0.2)


## Zombies the car runs into now, each once for a while.
func run_into(zombies: Array[Node]) -> Array[Zombie]:
	var found: Array[Zombie] = []
	if absf(motion.speed) < 0.5:
		return found
	var now := Time.get_ticks_msec() / 1000.0
	var middle: Vector2 = Cars.SOLIDS[kind][0][0]
	var half: Vector2 = Cars.SOLIDS[kind][0][1]
	for one: Zombie in zombies:
		if one.health <= 0.0 or one.global_position.y > 1.0 or _hit.get(one.get_instance_id(), 0.0) > now:
			continue
		var at := to_local(one.global_position)
		if absf(at.x - middle.x) < half.x + HIT_ROOM and absf(at.z - middle.y) < half.y + Zombie.RADIUS \
				and (at.z - middle.y) * motion.speed < half.y: # not one behind it
			_hit[one.get_instance_id()] = now + HIT_AGAIN
			found.append(one)
	return found


static func damage_at(speed: float) -> float:
	return maxf(absf(speed) - HARMLESS, 0.0) * DAMAGE_PER_SPEED


## How a car moving at `velocity`, with its middle at `middle`, throws a zombie: on ahead
## and out to the side it stands on.
static func throw(zombie: Zombie, middle: Vector3, velocity: Vector3) -> Vector3:
	var out := (zombie.global_position - middle).slide(velocity.normalized())
	out.y = 0.0
	return (velocity * 0.75 + out.limit_length(1.0) * velocity.length() * 0.35).limit_length(MOST_THROW)


## What being run over does to a zombie.
static func run_over(zombie: Zombie, middle: Vector3, velocity: Vector3, by: Survivor) -> void:
	var push := throw(zombie, middle, velocity)
	zombie.take_damage(damage_at(velocity.length()), push + Vector3.UP * minf(push.length() * 0.2, 2.0), zombie.global_position + Vector3.UP * 0.8, by)
	if zombie.health > 0.0:
		zombie.stagger(0.7, push + push.normalized() * 1.5)


## Hitting someone costs speed: more for one who is heavy or lives.
func slowed_by(zombie: Zombie, lives: bool) -> void:
	motion.speed *= 1.0 - clampf(zombie.max_health / 500.0 / motion.heft, 0.02, 0.3) - (0.15 if lives else 0.0)


## Stands still from now on, and is something zombies walk round.
func park(town: Town) -> void:
	motion.speed = 0.0
	motion.wheel = 0.0
	if parked:
		return
	parked = true
	place = place_now()
	town.park(place)


## No longer in the way where it stood.
func unpark(town: Town) -> void:
	if parked:
		parked = false
		town.unpark(place)


## As Cars.stand() describes it.
func place_now() -> Dictionary:
	var spot: Vector2 = Cars.SOLIDS[kind][0][0]
	var middle := to_global(Vector3(spot.x, 0, spot.y))
	return Cars.stand(kind, place.color, Vector2(middle.x, middle.z), Vector2(ahead().x, ahead().z), 0)


func _process(delta: float) -> void:
	for wheel in _wheels:
		wheel.rotation.x = fposmod(wheel.rotation.x - motion.speed * delta / _wheel_radius, TAU)
		if wheel.position.z < 0.0:
			wheel.rotation.y = motion.wheel
	# The body leans out of a turn.
	var pressed := motion.speed * motion.speed * tan(motion.wheel) / CarDrive.WHEELBASE / CarDrive.GRIP
	_lean = lerpf(_lean, pressed, 1.0 - exp(-6.0 * delta))
	_model.rotation.z = -_lean * 0.05 - atan2(_slope.x, _slope.y)
	_model.rotation.x = atan2(_slope.z, _slope.y)
	if _cockpit:
		_cockpit.steer(motion.wheel)
	if not state.running:
		return
	_time += delta
	_model.position.y = sin(_time * 47.0) * 0.012
	_model.rotation.z += sin(_time * 31.0) * 0.004
	var tail: Vector2 = Cars.SOLIDS[kind][0][1]
	for i in PUFFS:
		var age := fposmod(_time / PUFF_TIME - float(i) / PUFFS, 1.0)
		var puff := _puffs[i]
		puff.visible = _time > PUFF_TIME * i / PUFFS
		puff.position = Vector3(tail.x * 0.55 + sin(i * 2.4) * age * 0.3, 0.35 + age * age * 0.9, tail.y + 0.1 + age * 0.9)
		puff.rotation = Vector3(age * 2.0 + i, i * 1.3, age)
		# It grows, then thins to nothing.
		puff.scale = Vector3.ONE * (0.6 + age * 1.6) * minf(1.0, (1.0 - age) * 3.0)
