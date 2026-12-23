class_name Zombie
extends CharacterBody3D

signal died

## Investigating zombies heard a gunshot and are walking to where it was fired.
enum State { IDLE, INVESTIGATING, CHASING }
enum Kind { MALE, FEMALE, FAT_MALE, FAT_FEMALE }

## In hits from the M1911: two, one, four and three. From the G19: three, two, six and four.
const MAX_HEALTH := {Kind.MALE: 35.0, Kind.FEMALE: 18.0, Kind.FAT_MALE: 70.0, Kind.FAT_FEMALE: 45.0}
## How often each turns up, next to the others. One zombie in five is fat.
const SHARES := {Kind.MALE: 4, Kind.FEMALE: 4, Kind.FAT_MALE: 1, Kind.FAT_FEMALE: 1}

const ATTACK_RANGE := 1.3
const ATTACK_INTERVAL := 0.8
## Of its body, as in the scene.
const RADIUS := 0.44
## After reeling, it needs this long before it can claw at the player again.
const STAGGER_REST := 0.35
## How quickly being pushed back wears off: higher is quicker.
const PUSH_FADE := 7.0
const NOTICE_RANGE := 7.5
## Building walls block a zombie's view. Crates are low enough to see over.
const WALL_MASK := 0b1000
## The pause between noticing the player and running at them.
const REACTION_TIME := 0.4
## How close to a gunshot's spot counts as having got there.
const SEARCH_REACHED := 2.0
## A zombie that cannot get to a gunshot's spot gives up after this long.
const SEARCH_TIME := 30.0
const SAW_COLOR := Color(1, 0.35, 0.25)
const HEARD_COLOR := Color(1, 0.85, 0.3)
## Finding a path is slow, so chasing zombies do it a few times a second.
const REPATH_INTERVAL := 0.25
const PATH_POINT_REACHED := 0.6

var target: Player
## Finds paths. Without it, zombies head straight for the player.
var town: Town
## Set while the ground under the zombie is not built.
var frozen := false
## Set these two before adding the zombie to the scene.
var kind := Kind.MALE
## Which of ZombieModel.WALKS it uses, for as long as it exists.
var walk := 0
var max_health := 0.0
var speed := 2.5
var damage := 10.0
var health := 0.0
var state := State.IDLE
var _cooldown := 0.0
var _stagger_left := 0.0
var _pushed := Vector3.ZERO

var _reaction := 0.0
var _repath := 0.0
var _idle_turn := 0.0
var _path := PackedVector2Array()
var _next_point := 0
var _heard_at := Vector3.ZERO
var _search_left := 0.0

@onready var alert_mark: Label3D = $Alert
@onready var model: ZombieModel = $Visual


## Picks a kind at random, by SHARES.
static func random_kind(from: RandomNumberGenerator) -> Kind:
	return SHARES.keys()[from.rand_weighted(PackedFloat32Array(SHARES.values()))]


func _ready() -> void:
	add_to_group("zombies")
	max_health = MAX_HEALTH[kind]
	health = max_health
	model.become(kind, walk)
	rotation.y = randf_range(-PI, PI)


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	if target == null or target.health <= 0.0 or frozen:
		model.idle()
		return
	if _stagger_left > 0.0:
		_reel(delta)
		return
	if state == State.IDLE:
		model.idle()
		_idle(delta)
		return
	if state == State.INVESTIGATING and _notices_target():
		alert()
	if _reaction > 0.0:
		model.idle()
		_reaction -= delta
		alert_mark.visible = _reaction > 0.0
		return
	if state == State.INVESTIGATING:
		_investigate(delta)
		return
	if global_position.distance_to(target.global_position) <= ATTACK_RANGE:
		model.attack()
		if _cooldown <= 0.0:
			_cooldown = ATTACK_INTERVAL
			target.take_damage(damage)
		return
	_walk_to(target.global_position, delta)


func _walk_to(goal: Vector3, delta: float) -> void:
	_repath -= delta
	if _repath <= 0.0:
		# The random part keeps a crowd from all repathing on the same frame.
		_repath = REPATH_INTERVAL * randf_range(0.8, 1.2)
		_path = town.find_path(global_position, goal) if town else PackedVector2Array()
		_next_point = 0
	var here := Vector2(global_position.x, global_position.z)
	while _next_point < _path.size() and here.distance_to(_path[_next_point]) < PATH_POINT_REACHED:
		_next_point += 1
	var direction := goal - global_position
	if _next_point < _path.size() - 1:
		direction = Vector3(_path[_next_point].x, 0, _path[_next_point].y) - global_position
	# With no path yet (a new chunk's navmesh takes a moment), head straight there.
	direction.y = 0.0
	velocity = direction.normalized() * speed
	move_and_slide()
	if town:
		global_position.y = town.height_at(global_position)
	look_at(global_position + direction)
	model.walk(speed)


## Wakes the zombie. It chases the player from then on.
func alert() -> void:
	if state == State.CHASING:
		return
	state = State.CHASING
	_react("!", SAW_COLOR, target.global_position)


## Tells the zombie a gun was fired at `at`. Sound goes through walls. It walks
## there, and only chases if it sees the player on the way.
func hear_gunshot(at: Vector3, hearing_range: float) -> void:
	if state == State.CHASING or global_position.distance_to(at) > hearing_range:
		return
	_heard_at = at
	_search_left = SEARCH_TIME
	if state == State.IDLE:
		state = State.INVESTIGATING
		_react("?", HEARD_COLOR, at)
		# One shot can wake a crowd. This keeps them from all finding a path on the same frame.
		_reaction *= randf_range(0.8, 1.5)


## Stops for a moment, facing `toward`, with a mark overhead.
func _react(mark: String, color: Color, toward: Vector3) -> void:
	_reaction = REACTION_TIME
	_repath = 0.0
	alert_mark.text = mark
	alert_mark.modulate = color
	alert_mark.show()
	toward.y = global_position.y
	if not toward.is_equal_approx(global_position):
		look_at(toward)


func _investigate(delta: float) -> void:
	_search_left -= delta
	if _search_left <= 0.0 or global_position.distance_to(_heard_at) <= SEARCH_REACHED:
		state = State.IDLE
		return
	_walk_to(_heard_at, delta)


func _notices_target() -> bool:
	return global_position.distance_to(target.global_position) <= NOTICE_RANGE and _can_see_target()


func _can_see_target() -> bool:
	var eyes := Vector3.UP * 1.5
	var query := PhysicsRayQueryParameters3D.create(global_position + eyes, target.global_position + eyes, WALL_MASK)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _idle(delta: float) -> void:
	if _notices_target():
		alert()
		return
	# Sway on the spot, changing direction now and then.
	if randf() < delta * 0.5:
		_idle_turn = randf_range(-0.6, 0.6)
	rotation.y += _idle_turn * delta


## Makes it reel for some seconds, pushed back at first at the speed `push`. It can
## do nothing else meanwhile. Being hit again starts it over.
func stagger(seconds: float, push: Vector3) -> void:
	if health <= 0.0:
		return
	_stagger_left = seconds
	_pushed = push
	_cooldown = maxf(_cooldown, seconds + STAGGER_REST)
	_repath = 0.0
	if not push.is_zero_approx():
		look_at(global_position - push)
	model.stagger(seconds)


func is_staggered() -> bool:
	return _stagger_left > 0.0


func _reel(delta: float) -> void:
	_stagger_left -= delta
	# The moment of noticing the player passes at the same time.
	_reaction -= delta
	alert_mark.visible = _reaction > 0.0
	velocity = _pushed
	_pushed *= exp(-PUSH_FADE * delta)
	move_and_slide()
	if town:
		global_position.y = town.height_at(global_position)


## If this kills it, `knockback` is how fast, and which way, the body is thrown
## from `at`, the spot that was hit.
func take_damage(amount: float, knockback := Vector3.ZERO, at := global_position) -> void:
	if health <= 0.0:
		return
	health -= amount
	if health <= 0.0:
		remove_from_group("zombies")
		died.emit()
		if Blood.current:
			Blood.current.death(at, knockback)
		# The body takes the model with it.
		set_physics_process(false)
		var floors: Array[Shape3D] = town.solid_floors_at(global_position) if town else []
		Ragdoll.drop(model, get_parent(), floors, velocity if model.is_walking() else Vector3.ZERO, knockback, at)
		queue_free()
	else:
		alert()
