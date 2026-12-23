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

var _tilt_goal := USUAL_TILT
var _tilt_velocity := 0.0
var _hold_left := 0.0
var _hidden_for := 0.0
var _lead := Vector3.ZERO
var _rise := 1.0

## Its near plane is far out, just above the tallest trees. Close to the camera it
## would cost so much depth precision that flat things on the ground, which lie
## millimetres apart, flicker through each other.
@onready var camera: Camera3D = $Camera
@onready var _distance := camera.position.length()


func _ready() -> void:
	# Moved every drawn frame here, so physics must not smooth it again.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	if target:
		# The player moves 60 times a second, but screens can draw faster. Follow
		# where it is drawn this frame, not where physics last left it, or it
		# shakes against the background and looks blurry.
		var at := target.get_global_transform_interpolated().origin
		var eased := 1.0 - exp(-LEAD_SPEED * delta)
		_lead = _lead.lerp(lead, eased)
		_rise = lerpf(_rise, rise, eased)
		global_position = global_position.lerp(at + _lead, 1.0 - exp(-follow_speed * delta))
		_update_tilt(at, delta)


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
