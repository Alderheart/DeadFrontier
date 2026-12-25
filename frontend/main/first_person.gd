class_name FirstPerson
extends Control
## Seeing through the player's eyes, which is how the game is played.
##
## This decides when it is on, turns the player's head by thumb or mouse, and draws the
## crosshair. What looks different then is up to the others: CameraRig, Player,
## PlayerModel, Town and TouchControls each have a `first_person`, which is set here.

signal changed
## The browser took the mouse back in the middle of the game, as it does on Escape.
signal mouse_lost

## Radians for each pixel the mouse moves, and for each unit a thumb does. The screen
## is about a thousand units wide.
const MOUSE_TURN := 0.0022
const THUMB_TURN := 0.0062
## Thumbs look up and down less than round.
const THUMB_TILT := 0.7
const SKY_SHADER := preload("res://main/sky.gdshader")
## The haze by day. The sky just above the street has the same color, so that the end of
## the built streets goes over into it. Daylight sets both, darker by night.
const HAZE := Color(0.52, 0.56, 0.58)
## The nearest and farthest that a player can put the fog, in meters: where it hides
## everything. It starts at FOG_STARTS of the way there. Past the chunks around the
## player, what is seen is the far view (see FarView).
const FOG_NEAREST := 30.0
const FOG_FARTHEST := FarView.FARTHEST
## Where it is until the player moves it.
const FOG_USUAL := 500.0
## The chunks around the player are always built this far, so the fog never has to come
## closer to hide what is still being made.
const FOG_SURE := 62.0
const FOG_STARTS := 0.29
## How fast it moves to where the player put it, and back when streets there are not made
## yet: this many meters a second, or this share of how far off it is if that is more,
## since far off the same step is a smaller one on the screen.
const FOG_SPEED := 40.0
const FOG_SPEED_SHARE := 0.6
## How high the sky is hazy, from 0 at the horizon to 1 overhead, with the fog past the
## chunks and nearest. Houses stick up higher out of near fog, and would be cut out against a blue sky.
const SKY_HAZE := Vector2(0.03, 0.35)

## The slowest and fastest that a player can make looking around, as a share of the above.
const SLOWEST := 0.4
const FASTEST := 2.5
## A driver who has not looked around for this many seconds looks ahead again, this
## quickly, once the car goes faster than this, in meters a second.
const LOOK_BACK_AFTER := 1.2
const LOOK_BACK_SPEED := 3.5
const LOOK_BACK_FROM := 3.0
## The crosshair with thumbs, and the smaller one for a mouse, whose lines are half as thick.
## Its ticks lie outside the circle that shots stay in, or inside it, and are this long, in
## its own pixels. They come no closer to the middle than `gap`.
const CROSSHAIR := { "pixel": TouchControls.PIXEL, "tick": 4.0, "gap": 2.0, "inside": false }
const MOUSE_CROSSHAIR := { "pixel": TouchControls.PIXEL / 2.0, "tick": 5.0, "gap": 2.0, "inside": true }
## The circle for hands without a gun, as wide as this many degrees to every side.
const NO_GUN_CIRCLE := 1.0
## How many ways face_open() tries.
const WAYS := 24

## Off shows the game from above, as it first was. Only tests do that now: nothing on
## the screen turns it off.
static var wanted := true
## How fast this player looks around. Kept on this device. Change it with set_look_speed().
static var look_speed := _saved("look_speed", 1.0, SLOWEST, FASTEST)
## How far this player wants to see, in meters. Kept on this device. Change it with
## set_fog_distance(). It is not kept as "fog_distance" any more: that was set when
## seeing far cost a phone much more than it does now.
static var fog_distance := _saved("view_distance", FOG_USUAL, FOG_NEAREST, FOG_FARTHEST)

var town: Town
var player: Player
var rig: CameraRig
var touch: TouchControls
var environment: Environment
## Draws the sky. Daylight sets the time of day in it.
var sky_material := ShaderMaterial.new()
## Whether it is shown now.
var on := false
## True from the click that catches the mouse until the button is let go, so that
## the click does not fire.
var catching := false

## Who is seen through: the player, or the friend they watch after dying.
var _seen: Node3D
## Seconds since a driver last looked around.
var _looked := 0.0
## How far the sights were up when the crosshair was last drawn.
var _sights := 0.0
## The radius of the circle it was drawn with, in units of the screen.
var _circle := 0.0
var _sky := Sky.new()
## Where the fog is now.
var _fog := 0.0
## How far the camera draws from above.
var _far := 0.0
## True if the game had the mouse when last looked.
var _had_mouse := false


func _init() -> void:
	name = "FirstPerson"
	process_mode = Node.PROCESS_MODE_ALWAYS # to let go of the mouse in a menu
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter("haze", HAZE)
	_sky.sky_material = sky_material
	# It changes every second. This spreads what that costs over frames.
	_sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	# Only seen, never lit by, so the smallest there is will do.
	_sky.radiance_size = Sky.RADIANCE_SIZE_32


func _exit_tree() -> void:
	_let_go()
	# The next run gets the same one.
	environment.background_mode = Environment.BG_COLOR
	environment.fog_enabled = false


static func set_look_speed(speed: float) -> void:
	look_speed = clampf(speed, SLOWEST, FASTEST)
	_save("look_speed", look_speed)


static func set_fog_distance(meters: float) -> void:
	fog_distance = clampf(meters, FOG_NEAREST, FOG_FARTHEST)
	_save("view_distance", fog_distance)


static func _save(what: String, value: float) -> void:
	var settings := ConfigFile.new()
	settings.load(TouchControls.SETTINGS) # keeps whatever else is in it
	settings.set_value("view", what, value)
	settings.save(TouchControls.SETTINGS)


static func _saved(what: String, usual: float, least: float, most: float) -> float:
	var settings := ConfigFile.new()
	settings.load(TouchControls.SETTINGS)
	var value: Variant = settings.get_value("view", what, usual)
	return clampf(value, least, most) if value is float else usual


## Call this when something it depends on has changed.
func refresh() -> void:
	queue_redraw()
	if wanted == on and rig.target == _seen:
		return
	# A friend who left may be gone.
	if is_instance_valid(_seen) and _seen is OtherPlayer:
		_seen.first_person = false
	_seen = rig.target
	if _seen is OtherPlayer:
		_seen.first_person = wanted
	if wanted and not on:
		player.look = Vector2(player.global_rotation.y, 0.0)
	if _far == 0.0:
		_far = rig.camera.far
	on = wanted
	rig.first_person = on
	player.first_person = on
	player.model.first_person = on
	town.first_person = on
	touch.first_person = on
	environment.background_mode = Environment.BG_SKY if on else Environment.BG_COLOR
	environment.sky = _sky if on else null
	environment.fog_enabled = on
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_energy = 1.0
	environment.fog_density = 1.0
	environment.fog_sky_affect = 0.0
	if on:
		_put_fog(minf(fog_distance, FOG_SURE))
	else:
		town.far.reach = 0.0
		rig.camera.far = _far
		_let_go()
	changed.emit()


## Moves the fog to where the player wants it, but not past streets that are still to be
## made, so nobody sees them appear.
func _move_fog(delta: float) -> void:
	town.far.reach = fog_distance
	if get_tree().paused and fog_distance > _fog:
		town.stream(delta) # to show what the slider does behind the settings
	var goal := fog_distance
	if goal > FOG_SURE:
		goal = clampf(town.far.built_to() - 1.0, FOG_SURE, goal)
	if goal != _fog:
		_put_fog(move_toward(_fog, goal, maxf(FOG_SPEED, _fog * FOG_SPEED_SHARE) * delta))


func _put_fog(meters: float) -> void:
	_fog = meters
	environment.fog_depth_begin = meters * FOG_STARTS
	environment.fog_depth_end = meters
	# What it hides need not be drawn, which is what near fog saves a slow phone.
	rig.camera.far = meters + 1.0
	(_sky.sky_material as ShaderMaterial).set_shader_parameter("hazy_to", clampf(remap(meters, FOG_SURE, FOG_NEAREST, SKY_HAZE.x, SKY_HAZE.y), SKY_HAZE.x, SKY_HAZE.y))


func _process(delta: float) -> void:
	_look_ahead(delta)
	if on:
		_move_fog(delta)
	visible = _in_play()
	if not visible or player.touch_mode:
		_let_go()
	var has_mouse := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var lost := _had_mouse and not has_mouse
	_had_mouse = has_mouse
	if lost:
		mouse_lost.emit()
	if not Input.is_action_pressed("shoot"):
		catching = false
	player.trigger_free = not catching
	var circle := crosshair_radius()
	if player.model.sights_shown() != _sights or absf(circle - _circle) > 0.05:
		_sights = player.model.sights_shown()
		_circle = circle
		queue_redraw()


## How far from the middle of the screen a shot can land now, in units of the screen.
func crosshair_radius() -> float:
	var stray := player.max_stray() if player.holding_gun else deg_to_rad(NO_GUN_CIRCLE)
	return size.y / 2.0 * tan(stray) / tan(deg_to_rad(rig.camera.fov / 2.0))


## Turns the player to where there is most to see, so that a run does not begin in front
## of a wall.
func face_open() -> void:
	var from := player.global_position + Vector3.UP * Player.EYE_HEIGHT
	var clear: Array[float] = []
	for i in WAYS:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / WAYS)
		var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * FOG_SURE, Player.WALL_MASK))
		clear.append(from.distance_to(hit.position) if hit else FOG_SURE)
	var best := 0
	var most := 0.0
	for i in WAYS:
		# What is a little to either side is seen as well.
		var seen := clear[i] * 2.0 + clear[i - 1] + clear[(i + 1) % WAYS]
		if seen > most:
			most = seen
			best = i
	player.look = Vector2(wrapf(TAU * best / WAYS, -PI, PI), 0.0)


## Turns the player to a spot.
func face(spot: Vector2) -> void:
	var way := spot - Vector2(player.global_position.x, player.global_position.z)
	player.look = Vector2(atan2(-way.x, -way.y), 0.0)


func _look_ahead(delta: float) -> void:
	_looked = 0.0 if touch.is_looking() else _looked + delta
	if player.driving and _looked > LOOK_BACK_AFTER and absf(player.car.motion.speed) > LOOK_BACK_FROM:
		player.look = player.look.lerp(Vector2.ZERO, 1.0 - exp(-LOOK_BACK_SPEED * delta))


## True while the player sees through their eyes and no menu is in the way.
func _in_play() -> bool:
	return on and player.is_alive() and not player.busy and not get_tree().paused


func _let_go() -> void:
	_had_mouse = false
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _in_play():
		_looked = 0.0
		player.turn_head(event.screen_relative * MOUSE_TURN * look_speed)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and event.pressed and _in_play() and not player.touch_mode \
			and not TouchControls.just_touched(event):
		catch_mouse()


## Browsers only give the mouse away on a click, and Escape takes it back.
func catch_mouse() -> void:
	if not _in_play() or player.touch_mode or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	catching = true
	player.trigger_free = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Four ticks round a dot. They mark the circle that shots stay in.
func _draw() -> void:
	if player.seated:
		return # there is nothing to aim
	# The sights take its place, before they are all the way up.
	var solid := 1.0 - smoothstep(0.2, 0.7, _sights)
	if solid <= 0.0:
		return
	var look: Dictionary = CROSSHAIR if player.touch_mode else MOUSE_CROSSHAIR
	var pixel: float = look.pixel
	var middle := (size / 2.0 / pixel).round() * pixel
	var near := maxf(_circle / pixel - (look.tick if look.inside else 0.0), look.gap)
	var parts: Array[Rect2] = [Rect2(-0.5, -0.5, 1, 1)]
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var side := way.orthogonal().abs() * 0.5
		var from := way * near - side
		var to: Vector2 = way * (near + look.tick) + side
		parts.append(Rect2(from.min(to), (to - from).abs()))
	for part in parts:
		draw_rect(Rect2(middle + part.grow(1).position * pixel, part.grow(1).size * pixel), Color(0, 0, 0, 0.35 * solid))
	for part in parts:
		draw_rect(Rect2(middle + part.position * pixel, part.size * pixel), Color(Color("ece7d8"), solid))
