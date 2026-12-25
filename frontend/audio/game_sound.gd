class_name GameSound
extends Node
## One mix per run, only on the phone. Nothing played here tells a zombie what to do.

const SHOTS := {
	"bobcat": [preload("bobcat.wav"), preload("bobcat_2.wav"), preload("bobcat_3.wav")],
	"ruger1022": [preload("ruger.wav"), preload("ruger_2.wav"), preload("ruger_3.wav")],
	"g19": [preload("g19.wav"), preload("g19_2.wav"), preload("g19_3.wav")],
	"m1911": [preload("m1911.wav"), preload("m1911_2.wav"), preload("m1911_3.wav")],
}
const STREET := [
	preload("concrete0.wav"), preload("concrete1.wav"), preload("concrete2.wav"),
	preload("concrete3.wav"), preload("concrete4.wav"), preload("concrete5.wav"),
]
const GROUND := [
	preload("grass0.wav"), preload("grass1.wav"), preload("grass2.wav"),
	preload("grass3.wav"), preload("grass4.wav"), preload("grass5.wav"),
]
const FLOOR := [
	preload("wood0.wav"), preload("wood1.wav"), preload("wood2.wav"),
	preload("wood3.wav"), preload("wood4.wav"), preload("wood5.wav"),
]
const HITS := [preload("flesh0.wav"), preload("flesh1.wav"), preload("flesh2.wav")]
const VOICES := [preload("snarl0.wav"), preload("snarl1.wav"), preload("snarl2.wav")]

var _player: Player
var _wind := AudioStreamPlayer.new()
var _gust_in := 0.0
var _gust_db := -30.0
var _cover_in := 0.0
var _shelter_db := 0.0
var _motor := AudioStreamPlayer.new()
var _close: Array[AudioStreamPlayer] = []
var _world: Array[AudioStreamPlayer3D] = []
var _rng := RandomNumberGenerator.new()
var _last_take: Dictionary[String, int] = {}
var _previous: Vector3
var _footsteps := 1.0
var _stride := 0.0
var _step := 0
var _airborne := false
var _voice := 0
var _listen_in := 0.0
var _reload := -1.0
var _swing := -1.0
var _seated := false
var _hurt_in := 0.0


func begin(player: Player, menu: InteractionMenu, vehicles: Vehicles, inventory: Inventory) -> void:
	_player = player
	_previous = player.global_position
	# Keep a crowd from stealing the player's gun and reload sounds.
	for i in 8:
		var ear := AudioStreamPlayer.new()
		add_child(ear)
		_close.append(ear)
		var source := AudioStreamPlayer3D.new()
		source.top_level = true
		source.unit_size = 5.0
		add_child(source)
		_world.append(source)
	add_child(_wind)
	_wind.stream = preload("wind.ogg")
	_gust_in = _rng.randf_range(4.0, 12.0)
	add_child(_motor)
	_motor.stream = preload("motor.ogg")
	player.fired.connect(_shot)
	player.struck.connect(_strike)
	player.was_hit.connect(_hurt)
	player.died.connect(_died)
	player.acted.connect(_acted)
	vehicles.seated_changed.connect(_seat_changed)
	vehicles.collided.connect(_crash)
	inventory.opened_changed.connect(func(open: bool) -> void:
		_play(preload("pack.wav"), -20.0, 1.1 if open else 0.83))
	menu.opened_changed.connect(func(open: bool) -> void:
		if open:
			_interaction(menu.current))


func _play(clip: AudioStream, db: float, pitch := 1.0) -> void:
	var ear := _close.pop_front() as AudioStreamPlayer
	_close.append(ear)
	ear.stream = clip
	ear.volume_db = db
	ear.pitch_scale = pitch * _rng.randf_range(0.96, 1.04)
	ear.play()


func _at(clip: AudioStream, here: Vector3, db: float, reach: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(here) > reach * reach:
		return
	var source := _world.pop_front() as AudioStreamPlayer3D
	_world.append(source)
	source.stream = clip
	source.global_position = here
	source.max_distance = reach
	source.volume_db = db
	source.max_db = db
	source.pitch_scale = _rng.randf_range(0.92, 1.06)
	source.play()


## Older servers sent only power. Both .22s have the same power, so prefer
## the gun the server actually accepted whenever its ID is available.
func _report(id: String, power: float) -> AudioStream:
	if not SHOTS.has(id):
		id = "bobcat" if power < 2.0 else ("g19" if power < 3.0 else "m1911")
	var takes: Array = SHOTS[id]
	var index: int
	if _last_take.has(id) and takes.size() > 1:
		index = (_last_take[id] + _rng.randi_range(1, takes.size() - 1)) % takes.size()
	else:
		index = _rng.randi_range(0, takes.size() - 1)
	_last_take[id] = index
	return takes[index]


func _shot(gun: Gun, to: Vector3, zombie: Zombie, head: bool) -> void:
	_play(_report(gun.id, gun.power), -7.0)
	if zombie:
		_at(HITS[_rng.randi_range(0, 2)], to, -10.0 if head else -14.0, 30.0)


func _strike(weapon: MeleeWeapon, hits: Array[Array]) -> void:
	blow_at(weapon, hits[0][1])


func blow_at(weapon: MeleeWeapon, here: Vector3) -> void:
	var clip: AudioStream = preload("cut.wav") if weapon.damage_type == "sharp" else HITS[_rng.randi_range(0, 2)]
	_at(clip, here, -9.0, 16.0)


func shot_at(here: Vector3, id: String, power: float) -> void:
	_at(_report(id, power), here + Vector3.UP * Player.MUZZLE_HEIGHT, -9.0, 65.0)


func _hurt(_push: Vector3) -> void:
	if _hurt_in <= 0.0:
		_play(preload("pain.wav"), -6.0)
		_hurt_in = 0.15


func hear_zombie(zombie: Zombie) -> void:
	zombie.killed.connect(_topple)


func _topple(_push: Vector3, at: Vector3) -> void:
	# Let the shot pass before the weight of the body lands.
	get_tree().create_timer(0.46, false).timeout.connect(_at.bind(preload("fall.wav"), at, -13.0, 16.0))


func _died() -> void:
	get_tree().create_timer(PlayerModel.TOPPLE_END, false).timeout.connect(_play.bind(preload("fall.wav"), -8.0))


func _acted(action: Dictionary) -> void:
	match action.do:
		"hold", "move", "turn": _play(preload("pack.wav"), -20.0)
		"reload": _reload = 0.0


func _interaction(which: Interaction) -> void:
	which.solved.connect(_play.bind(preload("latch.wav"), -11.0))
	if which is LockPicking:
		which.puzzle.pin_set.connect(_play.bind(preload("pin.wav"), -13.0))
		which.puzzle.pin_dropped.connect(_play.bind(preload("pin.wav"), -17.0, 0.68))
		which.puzzle.slipped.connect(_play.bind(preload("release.wav"), -12.0))


func _physics_process(delta: float) -> void:
	var indoors := _player.town.active_building >= 0
	var sheltered := indoors or _player.seated or not _player.is_alive()
	_weather(sheltered, delta)
	_drive(delta)
	_hurt_in -= delta
	_listen_in -= delta
	if _listen_in <= 0.0:
		_listen()
	if not _player.is_alive():
		return
	_hands()
	_walk(indoors, delta)


## The quiet interval starts when a gust ends. Going inside fades it out
## and leaves the next quiet interval for when we step outside again.
func _weather(sheltered: bool, delta: float) -> void:
	if sheltered:
		if _wind.playing:
			_wind.volume_db = move_toward(_wind.volume_db, -80.0, delta * 55.0)
			if _wind.volume_db <= -79.0:
				_wind.stop()
		return
	if not _wind.playing:
		_gust_in -= delta
		if _gust_in > 0.0:
			return
		_gust_in = _rng.randf_range(13.0, 38.0)
		_gust_db = _rng.randf_range(-34.0, -29.0)
		_wind.pitch_scale = _rng.randf_range(0.81, 1.12)
		_wind.volume_db = -48.0
		_wind.play()
		_cover_in = 0.0
	_cover_in -= delta
	if _cover_in <= 0.0:
		_cover_in = 0.75
		var at := _player.global_position
		# Buildings break up the wind. The chunk index keeps this lookup local.
		var nearby := Rect2(Vector2(at.x, at.z), Vector2.ZERO).grow(16.0)
		var count := _player.town.world.buildings_near(nearby).size()
		_shelter_db = minf(15.0, 5.0 * count)
	_wind.volume_db = move_toward(_wind.volume_db, _gust_db - _shelter_db, delta * 12.0)


## Read the animation positions so a stagger pauses the reload and a weapon change cancels it.
func _hands() -> void:
	var point := _player.reload_point()
	if _reload >= 0.0:
		if _reload < PlayerJoints.MAGAZINE_TAKEN and point >= PlayerJoints.MAGAZINE_TAKEN:
			_play(preload("release.wav"), -14.0)
		if _reload < PlayerJoints.MAGAZINE_IN and point >= PlayerJoints.MAGAZINE_IN:
			_play(preload("insert.wav"), -10.0)
		if _reload < PlayerJoints.RACK_RELEASE and point >= PlayerJoints.RACK_RELEASE:
			_play(preload("rack.wav"), -12.0)
	_reload = point
	var swing := _player.swing_point()
	if _swing < 1.0 and swing >= 1.0:
		_play(preload("swing.wav"), -14.0)
	_swing = swing


func _walk(indoors: bool, delta: float) -> void:
	var at := _player.global_position
	var distance := Vector2(at.x - _previous.x, at.z - _previous.z).length()
	_previous = at
	var landed := _airborne and not _player.is_in_air()
	_airborne = _player.is_in_air()
	if _airborne or _player.seated or _player.is_staggered() or distance > delta * 12.0:
		_stride = 0.0
		return
	if landed:
		_stride = 0.0
		_footfall(at, indoors, -20.0, 0.86)
		return
	if distance < delta * 0.45:
		_stride = 0.0
		return
	_stride += distance
	var length := 2.4 if _player.sprinting else 2.0
	if _stride < length:
		return
	_stride -= length
	var db := -23.0 if _player.sprinting else -26.0
	if _player.crouching:
		db = -34.0
	_footfall(at, indoors, db, 1.0)


## The player's own movement can be muted without losing nearby threats.
func set_footsteps(percent: float) -> void:
	_footsteps = clampf(percent / 100.0, 0.0, 1.0)


func _footfall(at: Vector3, indoors: bool, db: float, pitch: float) -> void:
	if _footsteps == 0.0:
		return
	var surface := FLOOR
	if not indoors:
		surface = STREET if _player.town.world.on_pavement(Vector2(at.x, at.z)) else GROUND
	# Alternate between two sets so the same sound never plays twice in a row.
	_step = (_step + 1 + 2 * _rng.randi_range(0, 2)) % surface.size()
	_play(surface[_step], db + linear_to_db(_footsteps) + _rng.randf_range(-1.8, 0.5), pitch)


func _seat_changed() -> void:
	# Starting a car also sends seated_changed.
	if _seated != _player.seated:
		_seated = _player.seated
		_play(preload("door.wav"), -10.0)


func _crash(speed: float) -> void:
	_play(preload("door.wav"), -12.0 + minf(speed * 0.35, 6.0), 0.74)
	_play(preload("pain.wav"), -12.0)


func _drive(delta: float) -> void:
	if not _player.driving or not _player.car:
		if _motor.playing:
			_motor.stop()
		return
	var motion := _player.car.motion
	var speed := clampf(absf(motion.speed) / motion.top, 0.0, 1.0)
	if not _motor.playing:
		_motor.pitch_scale = 0.84
		_motor.play()
	_motor.pitch_scale = move_toward(_motor.pitch_scale, 0.84 + speed * 1.55, delta * 2.4)
	_motor.volume_db = -21.0 + speed * 7.0


## Only one nearby pursuer calls at a time, even in a horde. The camera follows
## a surviving friend when the player is dead.
func _listen() -> void:
	_listen_in = 0.3
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var nearest: Zombie
	var best := 19.0 * 19.0
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		if zombie.state != Zombie.State.CHASING or not zombie.is_visible_in_tree():
			continue
		var distance := zombie.global_position.distance_squared_to(camera.global_position)
		if distance < best:
			best = distance
			nearest = zombie
	if nearest:
		_voice = (_voice + _rng.randi_range(1, 2)) % 3
		_at(VOICES[_voice], nearest.global_position + Vector3.UP * 1.5, -12.0, 23.0)
		_listen_in = _rng.randf_range(2.1, 4.0)
