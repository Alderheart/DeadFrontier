class_name Zombie
extends CharacterBody3D

signal died
## It was hit so hard that it died: the speed it is thrown at, and from where.
signal killed(knockback: Vector3, at: Vector3)

## Investigating zombies heard a gunshot or a blow and are walking to where it was.
## Rising ones were lying dead (see Corpse) and are getting up.
enum State { IDLE, INVESTIGATING, CHASING, RISING }
enum Kind { MALE, FEMALE, FAT_MALE, FAT_FEMALE, MUSCULAR_MALE, MUSCULAR_FEMALE, CRAWLER }

## The parts of an attack. Once the strike starts it can no longer turn, so the
## player can step aside.
enum Attack { NONE, WINDUP, STRIKE, RECOVERY }
## What its body is doing, for phones that are only told about it.
enum Act { IDLE, WALK, RUN, WINDUP, STRIKE, RECOVERY, STAGGER, RISE }

## Each kind's stats as the game holds them. Use type_of(), which has the backend's.
const TYPES := {
	Kind.MALE: preload("res://zombies/types/man.tres"),
	Kind.FEMALE: preload("res://zombies/types/woman.tres"),
	Kind.FAT_MALE: preload("res://zombies/types/fat_man.tres"),
	Kind.FAT_FEMALE: preload("res://zombies/types/fat_woman.tres"),
	Kind.MUSCULAR_MALE: preload("res://zombies/types/muscular_man.tres"),
	Kind.MUSCULAR_FEMALE: preload("res://zombies/types/muscular_woman.tres"),
	Kind.CRAWLER: preload("res://zombies/types/crawler.tres"),
}

## Of its body, as in the scene.
const RADIUS := 0.484
## How high up the back of one on all fours is, in meters. Shots and swings are level and
## would pass over it, so its body is as tall as any other's, and the hit is shown here.
const LOW_BACK := 0.75
## How much lower the mark over its head is then.
const LOW_MARK := 1.1
## How much of ZombieType.attack_interval each part takes. The wind-up is the
## player's chance to hit first or get away.
const ATTACK_SHARES := {Attack.WINDUP: 0.45, Attack.STRIKE: 0.15, Attack.RECOVERY: 0.40}
## How far into the strike the claws land, from 0 to 1.
const CONTACT := 0.5
## How fast it turns after the player while winding up, in radians a second.
const ATTACK_TURN := 5.0
## The step into the strike, in meters a second.
const STEP_IN := 3.5
## The strike lands this far past where an attack may start, in meters, ...
const STRIKE_SLACK := 0.15
## ... up to this far to either side, in degrees, and up or down, on stairs, in meters.
const STRIKE_ARC := 50.0
const STRIKE_CLIMB := 1.2
## A shot that breaks off an attack makes it flinch for this long, pushed back this fast.
const FLINCH_TIME := 0.3
const FLINCH_PUSH := 1.5
## After reeling, it needs this long before it can claw at the player again.
const STAGGER_REST := 0.35
## How quickly being pushed back wears off: higher is quicker.
const PUSH_FADE := 7.0
## Building walls block a zombie's view. Crates are low enough to see over.
const WALL_MASK := 0b1000
## Zombies see through windows, but not through blinds.
const SIGHT_MASK := WALL_MASK | MapChunk.BLINDS_LAYER
## Nor can they reach through a window.
const REACH_MASK := WALL_MASK | MapChunk.PANE_LAYER
## How high up a zombie looks from.
const EYES := 1.65
## Someone this close is noticed even from behind, in meters, from middle to middle. That
## is touching it, and well within reach of any melee weapon.
const TOUCH_RANGE := 1.1
## An idle zombie turns to look another way this often a second, on average, by up to this
## far, in radians, and this fast, in radians a second. It has to be slow and seldom enough
## that a player can see which way it looks and get up behind it.
const LOOK_ROUND_CHANCE := 0.15
const LOOK_ROUND_TURN := 1.0
const LOOK_ROUND_SPEED := 0.6
## How close to a gunshot's spot counts as having got there.
const SEARCH_REACHED := 2.0
## One that was on its way to a noise when the server fell silent walks on this far.
const GOES_ON := 15.0
## A zombie that cannot get to a gunshot's spot gives up after this long.
const SEARCH_TIME := 30.0
const SAW_COLOR := Color(1, 0.35, 0.25)
const HEARD_COLOR := Color(1, 0.85, 0.3)
## Finding a path is slow, so chasing zombies do it a few times a second.
const REPATH_INTERVAL := 0.25
const PATH_POINT_REACHED := 0.3

## The one it is after, or was last.
var target: Survivor
## Everyone it can go after. Without any it knows only its target.
var survivors: Array[Survivor] = []
## Set on a phone when the game server runs this zombie, which then only shows it.
var remote: ZombiePuppet
## The group it joins. See Horde.
var group := "zombies"
## False where nobody sees it die.
var leaves_body := true
var act := Act.IDLE
## How long an act takes that has an end, in seconds.
var act_time := 0.0
## Goes up with each new act, so that two in a row can be told apart.
var act_count := 0
## Finds paths. Without it, zombies head straight for the player.
var town: Town
## Set while the ground under the zombie is not built.
var frozen := false
## True once the player has seen it on screen or it has come after them. The minimap
## shows no others.
var met := false
## Whether no wall is between it and the player's eyes, whichever way they look. Kept up by Town.
var in_sight := false
## Set these before adding the zombie to the scene.
var kind := Kind.MALE
## Which of ZombieModel.WALKS it uses, for as long as it exists.
var walk := 0
var outfit := 0
## Where between its type's slowest and fastest it is, from -1 to 1.
var pace := 0.0
## Whether it is one that runs, or for a crawler gallops, from 0 to 1: it does if its type's `run_chance` is above this.
var run_luck := 1.0
## The clip it gets up with, for one that was lying dead, and the way it faces then.
var rises_with := ""
var rises_facing := 0.0
var type: ZombieType
var max_health := 0.0
var speed := 0.0
var run_speed := 0.0
## True for one that runs once it is after the player.
var runs := false
var health := 0.0
var state := State.IDLE
var _cooldown := 0.0
var _stagger_left := 0.0
var _pushed := Vector3.ZERO
var _attack := Attack.NONE
## Seconds into the current part of the attack.
var _attack_time := 0.0
var _has_struck := false

var _reaction := 0.0
var _repath := 0.0
## How far it still has to turn to look where it wants to, in radians.
var _idle_turn := 0.0
var _path := PackedVector2Array()
var _next_point := 0
var _heard_at := Vector3.ZERO
var _search_left := 0.0
var _rise_left := 0.0

@onready var alert_mark: Label3D = $Alert
@onready var model: ZombieModel = $Visual


## A kind's stats, with the backend's numbers once they are in.
static func type_of(which: Kind) -> ZombieType:
	# A copy, so the file's own numbers stay as they are.
	var its_type: ZombieType = TYPES[which].duplicate()
	its_type.use_stats(ServedStats.of(its_type.id))
	return its_type


## Picks a kind at random, by their shares.
static func random_kind(from: RandomNumberGenerator) -> Kind:
	var shares := PackedFloat32Array()
	for which: Kind in TYPES:
		shares.append(type_of(which).share)
	# -1 when every share is 0.
	return TYPES.keys()[maxi(from.rand_weighted(shares), 0)]


## Takes the backend's stats, which can arrive once it is already standing about.
## A zombie that is hurt stays as hurt as it was.
func refresh_type() -> void:
	var hurt := max_health - health
	type = type_of(kind)
	max_health = type.health
	health = maxf(max_health - hurt, 1.0)
	speed = type.speed_at(pace)
	run_speed = type.run_speed_at(pace)
	runs = run_luck * 100.0 < type.run_chance


func _ready() -> void:
	add_to_group(group)
	refresh_type()
	model.become(kind, walk, outfit)
	if kind == Kind.CRAWLER:
		alert_mark.position.y -= LOW_MARK
	rotation.y = randf_range(-PI, PI)
	if rises_with != "":
		rotation.y = rises_facing
		state = State.RISING
		_rise_left = model.rise(rises_with)
		_note(Act.RISE, _rise_left)


func _physics_process(delta: float) -> void:
	if remote and remote.show_on(self, delta):
		return
	_cooldown -= delta
	if state == State.RISING:
		_rise_left -= delta
		if _rise_left <= 0.0:
			state = State.IDLE
			_choose_target()
			if target and target.is_alive():
				alert()
		return
	_choose_target()
	if target == null or not target.is_alive() or frozen:
		_attack = Attack.NONE
		perform(Act.IDLE)
		return
	if _stagger_left > 0.0:
		_reel(delta)
		return
	if state == State.IDLE:
		perform(Act.IDLE)
		_idle(delta)
		return
	if state == State.INVESTIGATING and _notices_target():
		alert()
	if _reaction > 0.0:
		perform(Act.IDLE)
		_reaction -= delta
		alert_mark.visible = _reaction > 0.0
		return
	if state == State.INVESTIGATING:
		_investigate(delta)
		return
	if _attack != Attack.NONE:
		_update_attack(delta)
		return
	# Not through a wall: then it has to walk round.
	if _in_reach(target):
		if _cooldown <= 0.0:
			_start_part(Attack.WINDUP)
		else:
			perform(Act.IDLE)
			_turn_to_target(delta)
		return
	_walk_to(target.global_position, delta)


## True while the game server says what it does.
func _is_served() -> bool:
	return remote != null and not remote.alone


## Goes on by itself, from what it was last seen doing, because the server fell silent.
func go_on(health_left: float) -> void:
	health = clampf(health_left, 1.0, max_health)
	_attack = Attack.NONE
	_stagger_left = 0.0
	_cooldown = 0.0
	_repath = 0.0
	_reaction = 0.0
	alert_mark.hide()
	target = survivors[0] if not survivors.is_empty() else null
	if state == State.RISING:
		_rise_left = INF # it lies there until the server says more
	elif state == State.INVESTIGATING:
		_heard_at = global_position - global_basis.z * GOES_ON
		_search_left = SEARCH_TIME


## Shows what it does now. The same one again goes on, unless it is one with an end.
func perform(which: Act, seconds := 0.0) -> void:
	if which != act or which > Act.RUN:
		_note(which, seconds)
	match which:
		Act.IDLE: model.idle()
		Act.WALK: model.walk(speed)
		Act.RUN: model.run(run_speed)
		Act.STAGGER: model.stagger(seconds)
		Act.RISE: model.rise(rises_with)
		_: model.attack(which - Act.WINDUP, seconds)


func _note(which: Act, seconds: float) -> void:
	act = which
	act_time = seconds
	act_count += 1


## Goes after the nearest survivor, but does not change its mind in a chase until that
## one is dead or gone, or someone else is in reach first. Otherwise anyone could hold
## it up by standing in its way.
func _choose_target() -> void:
	if state == State.CHASING and _is_there(target) and target.is_alive():
		if _attack == Attack.NONE and not _in_reach(target):
			for one in survivors:
				if one.is_alive() and _in_reach(one):
					target = one
					break
		return
	var chased := target
	var nearest := INF
	for one in survivors:
		var away := global_position.distance_to(one.global_position)
		if one.is_alive() and away < nearest:
			nearest = away
			target = one
	if not _is_there(target):
		target = null
	if state == State.CHASING and target != chased and target:
		# It has to notice the next one first.
		state = State.IDLE
		_attack = Attack.NONE


func _in_reach(one: Survivor) -> bool:
	return global_position.distance_to(one.global_position) <= type.attack_range and _can_see(one, REACH_MASK)


func _is_there(one: Variant) -> bool:
	return is_instance_valid(one) and (survivors.is_empty() or survivors.has(one))


func _update_attack(delta: float) -> void:
	_attack_time += delta
	if _attack_time >= _part_time():
		if _attack == Attack.RECOVERY:
			_attack = Attack.NONE
			return
		_start_part((_attack + 1) as Attack)
	if _attack == Attack.WINDUP:
		_turn_to_target(delta)
	elif _attack == Attack.STRIKE:
		velocity = -global_basis.z * STEP_IN
		move_and_slide()
		if town:
			global_position.y = town.height_at(global_position)
		if not _has_struck and _attack_time >= _part_time() * CONTACT:
			_has_struck = true
			_strike()


func _start_part(part: Attack) -> void:
	_attack = part
	_attack_time = 0.0
	_has_struck = _has_struck and part != Attack.WINDUP
	perform((Act.WINDUP + part - Attack.WINDUP) as Act, _part_time())


## Seconds the current part of the attack takes.
func _part_time() -> float:
	return type.attack_interval * ATTACK_SHARES[_attack]


func _turn_to_target(delta: float) -> void:
	var toward := target.global_position - global_position
	rotation.y = rotate_toward(rotation.y, atan2(-toward.x, -toward.z), ATTACK_TURN * delta)


## Hits the player if still there: close enough, in front and not behind a wall.
func _strike() -> void:
	if remote:
		return # only the server hurts anyone
	var toward := target.global_position - global_position
	var climb := absf(toward.y)
	toward.y = 0.0
	var ahead := -global_basis.z
	if climb > STRIKE_CLIMB or toward.length() > type.attack_range + STRIKE_SLACK \
			or ahead.angle_to(toward) > deg_to_rad(STRIKE_ARC) or not _can_see(target, REACH_MASK):
		return
	target.take_damage(type.damage)
	target.stagger(type.stagger, ahead * type.push())


## True until its claws have landed or missed. A hit before then breaks it off.
func is_attacking() -> bool:
	return _attack != Attack.NONE and not _has_struck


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
	# It does not know yet what made a noise, so it walks there.
	var running := runs and state == State.CHASING
	velocity = direction.normalized() * (run_speed if running else speed)
	move_and_slide()
	if town:
		global_position.y = town.height_at(global_position)
	look_at(global_position + direction)
	perform(Act.RUN if running else Act.WALK)


## Wakes the zombie. It chases the player from then on.
func alert() -> void:
	if state == State.CHASING or state == State.RISING or target == null:
		return
	state = State.CHASING
	meet()
	_react("!", SAW_COLOR, target.global_position)


## The player knows about it from now on. Not while it still gets up.
func meet() -> void:
	met = state != State.RISING


## Tells the zombie there was a gunshot or a blow at `at`. Sound goes through walls. It walks
## there, and only chases if it sees the player on the way.
func hear(at: Vector3, hearing_range: float) -> void:
	if _is_served() or state == State.CHASING or state == State.RISING or global_position.distance_to(at) > hearing_range:
		return
	_heard_at = at
	_search_left = SEARCH_TIME
	if state == State.IDLE:
		state = State.INVESTIGATING
		_react("?", HEARD_COLOR, at)
		# One noise can wake a crowd. This keeps them from all finding a path on the same frame.
		_reaction *= randf_range(0.8, 1.5)


## Stops for a moment, facing `toward`, with a mark overhead.
func _react(mark: String, color: Color, toward: Vector3) -> void:
	_reaction = type.reaction_time
	_repath = 0.0
	show_mark(mark, color)
	toward.y = global_position.y
	if not toward.is_equal_approx(global_position):
		look_at(toward)


## Shows "!" or "?" overhead, or nothing for an empty text.
func show_mark(mark: String, color := SAW_COLOR) -> void:
	alert_mark.visible = not mark.is_empty()
	if alert_mark.visible:
		alert_mark.text = mark
		alert_mark.modulate = color


func _investigate(delta: float) -> void:
	_search_left -= delta
	if _search_left <= 0.0 or global_position.distance_to(_heard_at) <= SEARCH_REACHED:
		state = State.IDLE
		return
	_walk_to(_heard_at, delta)


## Looks for anyone near enough to see, who then is its target.
func _notices_target() -> bool:
	if _notices(target):
		return true
	for one in survivors:
		if one != target and one.is_alive() and _notices(one):
			target = one
			return true
	return false


## Sees anyone in front of it, but nobody behind it who does not touch it.
func _notices(one: Survivor) -> bool:
	var away := global_position.distance_to(one.global_position)
	return away <= type.notice_range and (away <= TOUCH_RANGE or _is_facing(one)) and _can_see(one)


func _is_facing(one: Survivor) -> bool:
	var toward := one.global_position - global_position
	toward.y = 0.0
	return (-global_basis.z).angle_to(toward) <= deg_to_rad(type.view_angle / 2.0)


func _can_see(one: Survivor, mask := SIGHT_MASK) -> bool:
	var eyes := Vector3.UP * EYES
	var query := PhysicsRayQueryParameters3D.create(global_position + eyes, one.global_position + eyes, mask)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _idle(delta: float) -> void:
	if _notices_target():
		alert()
		return
	if randf() < delta * LOOK_ROUND_CHANCE:
		_idle_turn = randf_range(-LOOK_ROUND_TURN, LOOK_ROUND_TURN)
	var turn := clampf(_idle_turn, -LOOK_ROUND_SPEED * delta, LOOK_ROUND_SPEED * delta)
	rotation.y += turn
	_idle_turn -= turn


## Makes it reel for some seconds, pushed back at first at the speed `push`. It can
## do nothing else meanwhile. Being hit again starts it over. One that is still
## getting up is too low to reel, so there a blow only hurts.
func stagger(seconds: float, push: Vector3) -> void:
	if _is_served() or health <= 0.0 or state == State.RISING:
		return
	_attack = Attack.NONE
	_stagger_left = seconds
	_pushed = push
	_cooldown = maxf(_cooldown, seconds + STAGGER_REST)
	_repath = 0.0
	if not push.is_zero_approx():
		look_at(global_position - push)
	perform(Act.STAGGER, seconds)


## Where its body is hit by something level that reached it at `at`.
func hit_spot(at: Vector3) -> Vector3:
	if kind == Kind.CRAWLER:
		at.y = minf(at.y, global_position.y + LOW_BACK)
	return at


## Where a bullet flying from one point to the other enters its head, or INF if it misses that.
func head_hit(from: Vector3, to: Vector3) -> Vector3:
	var hit := Geometry3D.segment_intersects_sphere(from, to, model.head(), model.head_radius())
	return hit[0] if hit else Vector3.INF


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


## Any hit breaks off an attack that has not landed yet.
## If this kills it, `knockback` is how fast, and which way, the body is thrown
## from `at`, the spot that was hit. It goes after whoever hit it, if it was not
## after anyone yet.
func take_damage(amount: float, knockback := Vector3.ZERO, at := global_position, by: Survivor = null) -> void:
	if _is_served():
		remote.health -= amount # only to know it if the server falls silent
		return
	if health <= 0.0:
		return
	health -= amount
	if by and state != State.CHASING:
		target = by
	if health <= 0.0:
		die(knockback, at)
	else:
		alert()
		if is_attacking():
			knockback.y = 0.0
			stagger(FLINCH_TIME, knockback.normalized() * FLINCH_PUSH)


## Leaves a body, thrown as in take_damage().
func die(knockback: Vector3, at: Vector3) -> void:
	health = 0.0
	remove_from_group(group)
	died.emit()
	killed.emit(knockback, at)
	set_physics_process(false)
	queue_free()
	if not leaves_body:
		return
	# The body takes the model with it.
	var floors: Array[Shape3D] = town.solid_floors_at(global_position) if town else []
	Ragdoll.drop(model, get_parent(), floors, velocity if model.is_moving() else Vector3.ZERO, knockback, at,
			town.floor_heights_at(global_position) if town else PackedFloat32Array(), town.fall_floor_at(global_position) if town else 0.0)
	if Blood.current:
		Blood.current.death(at, knockback)
