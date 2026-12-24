class_name CameraRig
extends Node3D
## Follows the target. The child camera looks straight north and steeply down,
## so the map's grid lines up with the screen. When a wall running across the
## screen hides the target, the camera swings up towards overhead to look over it, always aimed at the target
## and as far away, so nothing changes size.

## How steeply the camera looks down when nothing is in the way, in radians.
const USUAL_TILT := deg_to_rad(65.0)
## The most it tilts for a wall one floor high. Enough to see someone pressed
## against it.
const LOW_WALL_TILT := deg_to_rad(84.0)
## The same for the tallest buildings, seen from outside.
const MOST_TILT := deg_to_rad(88.0)
## How quickly it swings up, and back down. Slower back, which is calmer.
const TILT_SPEED := 9.0
const RETURN_SPEED := 5.0
## Seconds a wall must be in the way before it swings up, so that just passing one
## does not move it.
const TILT_WAIT := 0.15
## Seconds it stays up after the view is clear, so walking behind a wall with
## doorways does not make it rock.
const TILT_HOLD := 0.6
## How quickly it follows `lead` and `rise`.
const LEAD_SPEED := 2.2
## Through the player's eyes: how far ahead of the middle of the body they are, how wide
## they see from top to bottom, in degrees, and where the picture begins. The face is behind
## that, so it is not in the way.
const EYES_AHEAD := 0.14
const EYES_FOV := 62.0
const EYES_NEAR := 0.07
## How high the eyes of someone dead end up, and how far the head rolls over, in radians.
const FALLEN_HEIGHT := 0.4
const FALLEN_ROLL := 1.1
## How much of what a hit does to the body the eyes go along with. All of it would be sickening.
const EYES_THROWN := 0.2

@export var target: Node3D
@export var follow_speed := 8.0
## Knows where the walls are. Without it the camera never tilts.
var town: Town
## How steeply the camera looks down now, in radians.
var tilt := USUAL_TILT

## Where to look instead of right at the target, in meters from it, and how many times as
## far away to be. For a driver, who needs to see what is coming. Both are eased into.
var lead := Vector3.ZERO
var rise := 1.0

## How far left of the player the middle of the view is, in meters.
var view_shift := 0.0
## Looks through the eyes of the target, a Player or an OtherPlayer, instead of from above. Set by FirstPerson.
var first_person := false:
	set(value):
		first_person = value
		camera.fov = EYES_FOV if value else _usual_fov
		camera.near = EYES_NEAR if value else _usual_near
		# Back from watching a friend, the dead are already down.
		_fallen = 0.0 if target == null or not value or target.is_alive() else 1.0
		if not value:
			rotation = Vector3.ZERO
			global_position = target.global_position

var _tilt_goal := USUAL_TILT
var _tilt_velocity := 0.0
var _hold_left := 0.0
var _hidden_for := 0.0
var _lead := Vector3.ZERO
var _rise := 1.0
var _fallen := 0.0

## Its near plane is far out, just above the tallest trees. Close to the camera it
## would cost so much depth precision that flat things on the ground, which lie
## millimetres apart, flicker through each other.
@onready var camera: Camera3D = $Camera
@onready var _distance := camera.position.length()
@onready var _usual_fov := camera.fov
@onready var _usual_near := camera.near


func _ready() -> void:
	# Moved every drawn frame here, so physics must not smooth it again.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	if first_person:
		_look_through_eyes(target, delta)
	elif target:
		# The player moves 60 times a second, but screens can draw faster. Follow
		# where it is drawn this frame, not where physics last left it, or it
		# shakes against the background and looks blurry.
		var at := target.get_global_transform_interpolated().origin
		var eased := 1.0 - exp(-LEAD_SPEED * delta)
		_lead = _lead.lerp(lead, eased)
		_rise = lerpf(_rise, rise, eased)
		global_position = global_position.lerp(at + _lead, 1.0 - exp(-follow_speed * delta))
		_update_tilt(at, delta)


## `seen` is a Player or an OtherPlayer.
func _look_through_eyes(seen: Node3D, delta: float) -> void:
	camera.transform = Transform3D.IDENTITY
	var zoom: float = seen.zoom() if seen is Player else 1.0
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(EYES_FOV / 2.0)) / zoom))
	var body := seen.get_global_transform_interpolated()
	# Nobody else says how far up they look.
	var look: Vector2 = seen.look if seen is Player else Vector2(body.basis.get_euler().y, 0.0)
	if seen.car:
		var from: Transform3D = seen.car.get_global_transform_interpolated()
		if not seen is Player:
			look = Vector2.ZERO
		global_position = from * Cockpit.eyes_of(seen.car.kind)
		global_basis = from.basis.orthonormalized() * Basis.from_euler(Vector3(look.y, look.x, 0.0))
		return
	if not seen.is_alive():
		_fallen = minf(maxf(_fallen, seen.model.fell_from) + delta / PlayerModel.TOPPLE_END, 1.0)
	var down := smoothstep(0.3, 1.0, _fallen)
	rotation = Vector3(lerpf(look.y, 0.0, down), look.x, -FALLEN_ROLL * down + seen.model.swing_roll())
	var thrown := (seen.model as PlayerModel).thrown() * EYES_THROWN
	if not thrown.is_zero_approx():
		basis = Basis(thrown.normalized(), thrown.length()) * basis
	var at := body.origin
	at.y += lerpf(seen.model.eye_height(), FALLEN_HEIGHT, down)
	global_position = at + Vector3.FORWARD.rotated(Vector3.UP, look.x) * EYES_AHEAD


func _update_tilt(at: Vector3, delta: float) -> void:
	var wanted := clampf(town.sight_angle(at) if town else 0.0, USUAL_TILT, MOST_TILT)
	_hold_left -= delta
	_hidden_for = _hidden_for + delta if wanted > USUAL_TILT else 0.0
	if wanted > USUAL_TILT and _tilt_goal == USUAL_TILT and _hidden_for < TILT_WAIT:
		pass
	elif wanted >= _tilt_goal:
		_hold_left = TILT_HOLD
		_tilt_goal = wanted
	elif _hold_left <= 0.0:
		_tilt_goal = wanted
	# A critically damped spring: it eases in and out, and is the same at any frame rate.
	var speed := TILT_SPEED if _tilt_goal > tilt else RETURN_SPEED
	var off := tilt - _tilt_goal
	var push := (_tilt_velocity + speed * off) * delta
	var fade := exp(-speed * delta)
	_tilt_velocity = (_tilt_velocity - speed * push) * fade
	tilt = clampf(_tilt_goal + (off + push) * fade, USUAL_TILT, MOST_TILT)
	camera.position = Vector3(0.0, sin(tilt), cos(tilt)) * _distance * _rise
	camera.rotation.x = -tilt


## Draws the player part of the way across the screen, from 0 at the left edge to
## 1 at the right. This slides the picture and leaves the camera above the player.
## Moving the camera aside would make walking north drift sideways on screen.
func place_player(across: float) -> void:
	if first_person:
		view_shift = 0.0
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		return
	var screen := Vector2(get_window().size)
	var shift := (across - 0.5) * 2.0 # from the middle, in half screens
	var half_height := tan(deg_to_rad(camera.fov) / 2.0)
	var half_width := half_height * screen.x / maxf(screen.y, 1.0)
	view_shift = shift * half_width * camera.position.length()
	if is_zero_approx(shift):
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		return
	camera.projection = Camera3D.PROJECTION_FRUSTUM
	camera.size = half_height * 2.0 * camera.near
	camera.frustum_offset = Vector2(-shift * half_width * camera.near, 0)
