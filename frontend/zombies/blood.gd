class_name Blood
extends MultiMeshInstance3D
## All the blood there is. Hits, blows and deaths each bleed in their own way, and
## how much follows from the weapon's power.
##
## Everything is one mesh drawn once, however much blood there is. A piece is
## written when it appears and never touched again: blood.gdshader moves and draws
## it. When all places are taken, the newest piece replaces the oldest.

## Splash: the burst at the wound itself. Mist: a puff of spray. Speck: a thin
## streak in the air. Stain: the spatter one hit leaves on the ground. Pool: what
## spreads under a body.
enum Kind { SPLASH, MIST, SPECK, STAIN, POOL }

const SHADER := preload("res://zombies/blood.gdshader")
## Pools have places of their own, so that nothing replaces one under a body.
const POOLS := 24
const PIECES := 400
## Seconds until a stain has faded.
const STAIN_LIFE := 14.0
## As long as a body lies there.
const POOL_LIFE := Ragdoll.LIFETIME + 1.0
## Seconds before the spray reaches the ground.
const FALL_TIME := 0.18
const WALL_MASK := 0b1
## Blood nearly stands still while a blow lands, as the swing does, and then bursts on.
const HELD_SPEED := 0.12
## How far a blow's burst has already opened when that begins, in seconds.
const HEAD_START := 0.03
## Room floors and rugs lie a little above the ground, and blood goes on top.
const INDOORS := 0.02
## The floor above the player is hidden, and so is the blood on it.
const ABOVE := 2.7
## After a long frame the blood carries on from where it was seen last.
const LONGEST_FRAME := 0.1
## Where a zombie's claws land on a player, in meters above the ground.
const WOUND_HEIGHT := 1.35

## The one in the running game, or null. Whatever bleeds calls it.
static var current: Blood
static var _shape: QuadMesh

var town: Town
var player: Node3D
var _clock := 0.0
var _held := 0.0
var _next := 0
var _next_pool := 0
var _over_at := 0.0
var _paint := ShaderMaterial.new()
## Its own, so that blood never changes what a seed gives.
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	if not _shape:
		_shape = QuadMesh.new()
		_shape.size = Vector2(2, 2)
	_paint.shader = SHADER
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The transforms hold other things than places, so they must not be smoothed.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _shape
	multimesh.instance_count = POOLS + PIECES
	# Nor can Godot tell from them where the blood is.
	multimesh.custom_aabb = AABB(Vector3.ONE * -1.0e6, Vector3.ONE * 2.0e6)
	var nothing := Transform3D(Basis(Vector3.ZERO, Vector3(-1.0e6, 0, 0), Vector3.ZERO), Vector3.ZERO)
	for i in multimesh.instance_count:
		multimesh.set_instance_transform(i, nothing)
		multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	# Drawn too small to see while the game starts, for the same reason as WarmUp.
	for kind: Kind in Kind.values():
		_put(kind, Vector3(0, 0.9, 0), Vector3.ZERO, 0.001, 2.0)


func _process(delta: float) -> void:
	delta = minf(delta, LONGEST_FRAME)
	_clock += delta * (HELD_SPEED if _held > 0.0 else 1.0)
	_held -= delta
	_paint.set_shader_parameter("now", _clock)
	if player:
		_paint.set_shader_parameter("highest", player.global_position.y + ABOVE)
	if _clock > _over_at:
		hide()
		set_process(false)


## A power from 1 to 10, as weapons have, as a share from 0 to 1.
static func strength(power: float) -> float:
	return clampf((power - 1.0) / 9.0, 0.0, 1.0)


## The power of a weapon that throws a body this fast. A death knows only how the
## body is thrown.
static func power_of(knockback: float) -> float:
	return knockback / Gun.KNOCKBACK_PER_POWER


## A bullet: a small splash where it goes in, and a narrow spray out of the back.
func shot(at: Vector3, way: Vector3, power: float) -> void:
	var much := strength(power)
	way = _level(way)
	_put(Kind.SPLASH, at - way * 0.05, -way * 0.4 + Vector3.UP * 0.3, lerpf(0.22, 0.5, much), 0.14)
	var out := at + way * 0.4
	_put(Kind.SPLASH, out, way * 2.0, lerpf(0.28, 0.75, much), 0.16)
	_spray(out, way, 14.0, lerpf(4.0, 9.0, much), int(lerpf(4, 14, much)), int(lerpf(1, 4, much)), much)
	_stain(out, way, lerpf(0.7, 2.4, much), 0.42, lerpf(0.75, 1.2, much), 0.0)


## A blow. `sweep` is the way the weapon travels, across `away`. Something blunt
## bursts wide and coarse. Something sharp throws a fine arc off the blade.
func struck(at: Vector3, away: Vector3, sweep: Vector3, weapon: MeleeWeapon) -> void:
	var much := strength(weapon.power)
	var sharp := weapon.damage_type == "sharp"
	away = _level(away)
	var main := _level(away + sweep * (0.9 if sharp else 0.5))
	_put(Kind.SPLASH, at, main * 1.5, lerpf(0.42, 0.95, much), 0.2, Vector3.ZERO, -HEAD_START)
	_put(Kind.SPLASH, at, sweep * 2.5 + Vector3.UP, lerpf(0.3, 0.7, much), 0.16, Vector3.ZERO, -HEAD_START)
	_spray(at, main, 22.0 if sharp else 48.0, lerpf(4.0, 7.0, much), int(lerpf(7, 18, much)), int(lerpf(2, 5, much)), much, -HEAD_START)
	if sharp:
		_stain(at, main, lerpf(1.1, 2.2, much), 1.0, 0.65, 1.0)
	else:
		_stain(at, main, lerpf(0.85, 1.9, much), 1.15, lerpf(1.0, 1.4, much), 0.0)


## Claws in a player whose feet are at `feet`: a small burst on the side they came from,
## and a little spatter behind.
func wounded(feet: Vector3, push: Vector3) -> void:
	var way := _level(push)
	var at := feet + Vector3.UP * WOUND_HEIGHT - way * 0.25
	_put(Kind.SPLASH, at, -way * 0.6 + Vector3.UP * 0.5, 0.45, 0.22)
	_spray(at, way, 70.0, 4.5, 7, 2, 0.3)
	_stain(at, way, 1.0, 0.8, 0.9, 0.0)


## A death: spray and spatter all the way round, larger than any hit of the same power.
func death(at: Vector3, thrown: Vector3) -> void:
	var much := strength(power_of(thrown.length()))
	var way := _level(thrown)
	_put(Kind.SPLASH, at, way + Vector3.UP * 0.6, lerpf(0.6, 1.3, much), 0.24)
	_put(Kind.SPLASH, at, way * -0.5 + Vector3.UP, lerpf(0.4, 0.9, much), 0.2)
	_spray(at, way, 180.0, lerpf(2.5, 5.0, much), int(lerpf(9, 24, much)), int(lerpf(3, 7, much)), much)
	_stain(at, way, lerpf(0.8, 1.9, much), PI, lerpf(0.85, 1.3, much), 0.0)


## Slows all blood down for some seconds, for the moment a blow lands.
func hold(seconds: float) -> void:
	_held = seconds


## Spreads slowly out from under a body. `thrown` is what killed it, as in death().
func pool(at: Vector3, thrown: Vector3) -> void:
	at.y = _floor_at(at)
	var much := strength(power_of(thrown.length()))
	_put(Kind.POOL, at, Vector3.ZERO, lerpf(0.42, 0.75, much) * _rng.randf_range(0.85, 1.15), POOL_LIFE)


## Streaks and puffs up to so many degrees to either side of `way`.
func _spray(from: Vector3, way: Vector3, degrees: float, speed: float, streaks: int, puffs: int, much: float, delay := 0.0) -> void:
	for i in streaks:
		var out := way.rotated(Vector3.UP, deg_to_rad(_rng.randf_range(-degrees, degrees)))
		_put(Kind.SPECK, from, out * speed * _rng.randf_range(0.5, 1.3) + Vector3.UP * _rng.randf_range(-0.5, 2.5),
				_rng.randf_range(0.012, 0.024) * lerpf(1.0, 1.5, much), _rng.randf_range(0.14, 0.3), Vector3.ZERO, delay)
	for i in puffs:
		var out := way.rotated(Vector3.UP, deg_to_rad(_rng.randf_range(-degrees, degrees)))
		_put(Kind.MIST, from, out * speed * _rng.randf_range(0.3, 1.0) + Vector3.UP * _rng.randf_range(0.0, 0.8),
				_rng.randf_range(0.16, 0.26) * lerpf(1.0, 1.6, much), _rng.randf_range(0.22, 0.42), Vector3.ZERO, delay)


## Spatter on the ground: `reach` meters far and `half_angle` radians to either side
## of `way`. A `coarse` one has bigger specks. As an `arc` it lies along its far edge.
func _stain(from: Vector3, way: Vector3, reach: float, half_angle: float, coarse: float, arc: float) -> void:
	reach = _room(from, way, reach, half_angle)
	from.y = _floor_at(from)
	_put(Kind.STAIN, from, way, reach, STAIN_LIFE, Vector3(half_angle, coarse, arc), FALL_TIME)


## `size` is in meters from the middle to the side, and `life` in seconds, starting
## after `delay`. `spatter` is for stains: half angle, coarseness and arc.
func _put(kind: Kind, at: Vector3, velocity: Vector3, size: float, life: float, spatter := Vector3.ZERO, delay := 0.0) -> void:
	var place := 0
	if kind == Kind.POOL:
		place = _next_pool
		_next_pool = (_next_pool + 1) % POOLS
	else:
		place = POOLS + _next
		_next = (_next + 1) % PIECES
	multimesh.set_instance_transform(place, Transform3D(Basis(velocity, Vector3(_clock + delay, life, size), spatter), at))
	# What lies on the ground leans with it: how much it rises to the east and to the south.
	var rise := Vector2.ZERO
	if town and kind in [Kind.POOL, Kind.STAIN] and town.building_at(at) < 0:
		var up := town.world.ground.normal_at(Vector2(at.x, at.z))
		rise = Vector2(-up.x, -up.z) / up.y
	multimesh.set_instance_custom_data(place, Color(kind, _rng.randf(), rise.x, rise.y))
	_over_at = maxf(_over_at, _clock + delay + life)
	show()
	set_process(true)


## The floor under a point no higher than a chest.
func _floor_at(point: Vector3) -> float:
	if town == null:
		return 0.0
	var height := town.height_at(point + Vector3.DOWN)
	# Outdoors on level ground, spatter lies at 0, where it fits between the layers of a road.
	var outdoors := town.building_at(point) < 0 and height == town.world.ground.at(Vector2(point.x, point.z))
	return height + (0.0 if outdoors else INDOORS)


## How far spatter can go before it would show on the other side of a wall.
func _room(from: Vector3, way: Vector3, reach: float, half_angle: float) -> float:
	var space := get_world_3d().direct_space_state
	var rays := 8 if half_angle > 3.0 else 3
	var room := reach
	for i in rays:
		var turn := TAU * i / rays if rays == 8 else half_angle * 0.6 * (i - 1)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way.rotated(Vector3.UP, turn) * reach, WALL_MASK))
		if hit:
			room = minf(room, from.distance_to(hit.position))
	return maxf(room, 0.3)


func _level(way: Vector3) -> Vector3:
	way.y = 0.0
	return way.normalized() if way.length() > 0.01 else Vector3.FORWARD
