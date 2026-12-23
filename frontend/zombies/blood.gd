class_name Blood
extends MultiMeshInstance3D
## All the blood there is. Hits, blows and deaths each burst in their own way.
## Drops fly, land and leave splats that dry and fade.
##
## Everything is one mesh drawn once, however much blood there is. A piece is
## written when it is launched and never touched again: blood.gdshader works out
## where it is. When all places are taken, the newest piece replaces the oldest.

## Drops leave a splat. Streaks are gone before they land. Chunks bounce and stay.
enum Kind { DROP, STREAK, CHUNK, POOL }

const SHADER := preload("res://zombies/blood.gdshader")
## Pools have places of their own, so that drops never replace one under a body.
const POOLS := 24
const PIECES := 1400
## Handed to the shader too. Heavier than real, or it would look floaty.
const GRAVITY := 20.0
const DRAG := 2.4
## Seconds until a splat has faded.
const SPLAT_LIFE := 16.0
## As long as a body lies there.
const POOL_LIFE := Ragdoll.LIFETIME + 1.0
const POOL_SIZE := 0.93
## How far around a burst walls are looked for, in meters.
const WALL_REACH := 5.0
const WALL_RAYS := 8
const WALL_MASK := 0b1
## Blood nearly stands still while a blow lands, as the swing does, and then bursts on.
const HELD_SPEED := 0.12
## How far a blow's burst has already opened when that begins, in seconds.
const HEAD_START := 0.035
## Room floors and rugs lie a little above the ground, and blood goes on top.
const INDOORS := 0.02
## The floor above the player is hidden, and so is the blood on it.
const ABOVE := 2.7
## After a long frame the blood carries on from where it was seen last.
const LONGEST_FRAME := 0.1

## The one in the running game, or null. Whatever bleeds calls it.
static var current: Blood
static var _shape: ArrayMesh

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
## The walls around the burst being made: [direction, spot, normal].
var _walls := []
var _indoors := false


func _init() -> void:
	if not _shape:
		_shape = _make_shape()
	_paint.shader = SHADER
	_paint.set_shader_parameter("gravity", GRAVITY)
	_paint.set_shader_parameter("drag", DRAG)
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
		_launch(kind, Vector3(0, 0.9, 0), Vector3.ZERO, 0.001, 2.0)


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


## A bullet goes through: a narrow jet out of the back, longer and thicker with the
## gun's power, and a little spatter towards the shooter.
func shot(at: Vector3, way: Vector3, power: float) -> void:
	var strength := remap(clampf(power, 1.0, 10.0), 1.0, 10.0, 0.0, 1.0)
	_look_around(at)
	var out := at + way * 0.35
	for i in int(lerpf(20, 38, strength)):
		var speed := _rng.randf_range(2.5, lerpf(9.0, 14.0, strength))
		# The fastest fly the straightest, which gives the jet its point.
		var wide := lerpf(26.0, 9.0, speed / 14.0)
		_launch(Kind.DROP, out, _fan(way, wide) * speed + Vector3.UP * _rng.randf_range(-0.5, 2.4),
				_rng.randf_range(0.03, 0.058) * lerpf(1.0, 1.4, strength), SPLAT_LIFE, 0.16)
	for i in int(lerpf(5, 9, strength)):
		_launch(Kind.STREAK, out, _fan(way, 24.0) * _rng.randf_range(5, 11) + Vector3.UP * _rng.randf_range(0, 2.5),
				_rng.randf_range(0.05, 0.08), _rng.randf_range(0.09, 0.17), 0.5)
	for i in 5:
		_launch(Kind.DROP, at, _fan(-way, 55.0) * _rng.randf_range(1.0, 3.2) + Vector3.UP * _rng.randf_range(0.5, 2.5),
				_rng.randf_range(0.03, 0.05), SPLAT_LIFE, 0.12)


## The body bursts: a crown of blood all the way round and up, leaning the way the
## body is thrown, with chunks of flesh and bone.
func death(at: Vector3, thrown: Vector3) -> void:
	_look_around(at)
	var lean := Vector3(thrown.x, 0, thrown.z).limit_length(9.0) * 0.3
	var count := 13
	for i in count:
		# Evenly round, so that there is never a gap in the crown.
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + _rng.randf()) / count)
		_rope(at + out * 0.15, out * _rng.randf_range(3.0, 7.5) + lean + Vector3.UP * _rng.randf_range(2.0, 5.5),
				_rng.randf_range(0.06, 0.11), _rng.randi_range(4, 7))
	for i in 14:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + _rng.randf()) / 14.0)
		_launch(Kind.STREAK, at, out * _rng.randf_range(5, 9) + lean + Vector3.UP * _rng.randf_range(1, 7),
				_rng.randf_range(0.08, 0.13), _rng.randf_range(0.12, 0.24), 0.35)
	for i in 8:
		_launch(Kind.CHUNK, at, _fan(Vector3.FORWARD, 180.0) * _rng.randf_range(1.0, 3.8) + lean + Vector3.UP * _rng.randf_range(3.0, 6.5),
				_rng.randf_range(0.055, 0.1), SPLAT_LIFE)


## A blow lands. `sweep` is the way the weapon travels, across `away`. Something
## blunt knocks out thick globs in a star; something sharp throws a thin sheet off
## the blade, all along its path. Heavier weapons do more of either.
func struck(at: Vector3, away: Vector3, sweep: Vector3, weapon: MeleeWeapon) -> void:
	var heavy := clampf(weapon.weight / 3.0, 0.0, 1.0)
	_look_around(at)
	if weapon.damage_type == "sharp":
		var count := int(lerpf(34, 48, heavy))
		for i in count:
			var along := float(i) / (count - 1)
			# From where the blade comes in, past straight ahead, to where it leaves.
			var turn := PI * lerpf(0.2, 0.95, along)
			var out := (away * sin(turn) - sweep * cos(turn)).normalized()
			_launch(Kind.DROP, at + out * 0.2, out * _rng.randf_range(5.5, 8.5) + Vector3.UP * _rng.randf_range(0.6, 2.2),
					_rng.randf_range(0.03, 0.06), SPLAT_LIFE, 0.2, along * 0.07 - HEAD_START)
			if i % 3 == 0:
				_launch(Kind.STREAK, at, out * _rng.randf_range(8, 12) + Vector3.UP, 0.05, 0.17, 0.5, along * 0.07 - HEAD_START)
		return
	var main := (away + sweep * 0.55).normalized()
	for i in 12:
		var out := _fan(main, 180.0)
		_launch(Kind.STREAK, at, out * _rng.randf_range(4, 8) + Vector3.UP * _rng.randf_range(0.5, 5),
				_rng.randf_range(0.09, 0.14) * lerpf(0.9, 1.4, heavy), _rng.randf_range(0.11, 0.2), 0.4, -HEAD_START)
	var ropes := int(lerpf(7, 11, heavy))
	for i in ropes:
		var out := main.rotated(Vector3.UP, deg_to_rad(lerpf(-65.0, 65.0, (i + _rng.randf()) / ropes)))
		_rope(at, out * _rng.randf_range(4.0, 9.5) + Vector3.UP * _rng.randf_range(1.0, 4.0),
				_rng.randf_range(0.08, 0.13) * lerpf(0.95, 1.2, heavy), _rng.randi_range(5, 8), -HEAD_START)
	for i in 8:
		_launch(Kind.DROP, at, _fan(main, 180.0) * _rng.randf_range(1, 5) + Vector3.UP * _rng.randf_range(0.5, 4),
				_rng.randf_range(0.03, 0.06), SPLAT_LIFE, 0.14, -HEAD_START)


## A big drop with smaller ones strung out behind it. They land in a line, and that
## is what makes a burst look like liquid instead of a handful of crumbs.
func _rope(from: Vector3, velocity: Vector3, size: float, beads: int, delay := 0.0) -> void:
	for i in beads:
		var share := 1.0 - 0.75 * i / beads
		var way := velocity.rotated(Vector3.UP, _rng.randf_range(-0.09, 0.09)) * share * _rng.randf_range(0.9, 1.1)
		_launch(Kind.DROP, from, way, size * lerpf(0.4, 1.0, share * share) * _rng.randf_range(0.7, 1.15), SPLAT_LIFE, 0.16, delay)


## Slows all blood down for some seconds, for the moment a blow lands.
func hold(seconds: float) -> void:
	_held = seconds


## What a falling body loses on its way.
func drip(at: Vector3, moving: Vector3) -> void:
	_walls.clear()
	_indoors = town != null and town.building_at(at, 1.0) >= 0
	for i in 2:
		_launch(Kind.DROP, at, moving * 0.4 + _fan(Vector3.FORWARD, 180.0) * _rng.randf_range(0.2, 1.3) + Vector3.UP * _rng.randf_range(0, 2.2),
				_rng.randf_range(0.045, 0.09), SPLAT_LIFE, 0.1)


## Spreads slowly out from under a body.
func pool(at: Vector3) -> void:
	_walls.clear()
	_indoors = town != null and town.building_at(at, 1.0) >= 0
	at.y = _floor_at(at)
	# The way it points is the way it is longest.
	_launch(Kind.POOL, at, _fan(Vector3.FORWARD, 180.0) * 0.02, POOL_SIZE * _rng.randf_range(0.8, 1.15), POOL_LIFE)


## `life` is in seconds and starts after `delay`. `stretch` is how much longer than wide a
## piece is drawn for each meter a second it moves.
func _launch(kind: Kind, from: Vector3, velocity: Vector3, size: float, life: float, stretch := 0.0, delay := 0.0) -> void:
	var flight := 0.0
	var reach := 1.0e3
	if kind != Kind.POOL:
		reach = _room(from, velocity)
		var ground := _floor_at(from)
		flight = _fall_time(from.y - ground, velocity.y)
		if _indoors:
			# It may come down on the stairs instead.
			var across := Vector3(velocity.x, 0, velocity.z)
			var gone := minf(across.length() * (1.0 - exp(-DRAG * flight)) / DRAG, reach)
			ground = _floor_at(from + across.normalized() * gone)
			flight = _fall_time(from.y - ground, velocity.y)
	var place := 0
	if kind == Kind.POOL:
		place = _next_pool
		_next_pool = (_next_pool + 1) % POOLS
	else:
		place = POOLS + _next
		_next = (_next + 1) % PIECES
	multimesh.set_instance_transform(place, Transform3D(Basis(velocity, Vector3(_clock + delay, flight, size), Vector3(reach, life, stretch)), from))
	multimesh.set_instance_custom_data(place, Color(kind, _rng.randf(), 0, 0))
	_over_at = maxf(_over_at, _clock + delay + life)
	show()
	set_process(true)


## Seconds until something thrown up at `rising` has come down by `height`.
func _fall_time(height: float, rising: float) -> float:
	return (rising + sqrt(rising * rising + 2.0 * GRAVITY * maxf(height, 0.0))) / GRAVITY


func _floor_at(point: Vector3) -> float:
	# Blood starts at the height of a chest, and the floor meant is the one under that.
	return town.height_at(point + Vector3.DOWN) + INDOORS if _indoors else 0.0


## Finds the walls near a burst once, for all of its pieces.
func _look_around(at: Vector3) -> void:
	_indoors = town != null and town.building_at(at, WALL_REACH) >= 0
	_walls.clear()
	var space := get_world_3d().direct_space_state
	for i in WALL_RAYS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / WALL_RAYS)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + way * WALL_REACH, WALL_MASK))
		if hit:
			_walls.append([way, hit.position, hit.normal])


## How far a piece can fly before a wall stops it. It then falls at the wall's foot.
func _room(from: Vector3, velocity: Vector3) -> float:
	var way := Vector3(velocity.x, 0, velocity.z).normalized()
	var room := 1.0e3
	for wall: Array in _walls:
		var facing: float = -way.dot(wall[2])
		# A wall says nothing about directions far from where it was hit.
		if facing > 0.05 and way.dot(wall[0]) > 0.7:
			room = minf(room, maxf((from - wall[1]).dot(wall[2]) / facing - 0.08, 0.0))
	return room


## A level direction up to so many degrees to either side of `way`.
func _fan(way: Vector3, degrees: float) -> Vector3:
	way.y = 0.0
	return way.normalized().rotated(Vector3.UP, deg_to_rad(_rng.randf_range(-degrees, degrees)))


## Eight flat faces. The shader stretches it in the air and presses it flat on the ground.
static func _make_shape() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-1, 1]:
		for y: float in [-1, 1]:
			for z: float in [-1, 1]:
				tool.set_normal(Vector3(x, y, z).normalized())
				for corner: Vector3 in [Vector3(x, 0, 0), Vector3(0, y, 0), Vector3(0, 0, z)]:
					tool.add_vertex(corner)
	return tool.commit()
