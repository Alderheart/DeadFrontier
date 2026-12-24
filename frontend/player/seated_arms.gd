class_name SeatedArms
extends Node3D
## The arms of a driver who is seen through their own eyes, with both hands on the steering
## wheel. A copy of the player's body, in the clothes they wear, without its animations:
## those are for someone on their feet. All but the arms is below the windows or behind
## the camera, and the head is left out.

## Where the shoulders are, seen from the eyes. The left one is mirrored. Out of reach of
## the wheel, they come along as far as they must.
const SHOULDER := Vector3(0.24, -0.25, 0.1)
## Which way the right elbow points. Any lower, and it would be in the door.
const ELBOW := Vector3(0.7, -0.6, 0.0)
## Where on the wheel the right hand is, in radians up from its side, and how far the hands
## go along when it turns, before the rim slides through them.
const HOLDS_AT := 0.25
const GOES_ALONG := 0.3
## How far the hands lean back over the rim, in radians.
const LEANS := 0.35

var _skeleton: Skeleton3D
var _eyes: Vector3


## `model` is the PlayerModel of whoever drives, and `eyes` where the camera is.
func _init(model: PlayerModel, eyes: Vector3) -> void:
	name = "Arms"
	_eyes = eyes
	var body: Node3D = model.get_node("Model").duplicate()
	_skeleton = body.get_node("Skeleton3D")
	for part in _skeleton.get_children():
		if not part is MeshInstance3D:
			_skeleton.remove_child(part)
			part.free()
	for id: String in PlayerModel.WEAPONS:
		_skeleton.get_node(PlayerModel.WEAPONS[id]).hide()
	for part: Node in body.find_children("*", "GeometryInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part: Node in body.find_children("*", "AnimationPlayer", true, false):
		part.free()
	add_child(body)
	scale = model.scale
	position = eyes + Vector3(0, -Player.EYE_HEIGHT, CameraRig.EYES_AHEAD)
	_skeleton.reset_bone_poses()
	_skeleton.set_bone_pose_scale(_skeleton.find_bone("head"), Vector3.ONE * 0.001)
	HandPoses.new(_skeleton).close("melee", "wheel", 1.0)


## Puts the hands on a wheel with its middle at `wheel`, which faces the driver and is
## turned by `turned` radians.
func hold(wheel: Transform3D, turned: float, radius: float) -> void:
	var body: Node3D = _skeleton.get_parent()
	var into := (transform * body.transform * _skeleton.transform).affine_inverse()
	var along := GOES_ALONG * tanh(turned / GOES_ALONG)
	for side: float in [1.0, -1.0]:
		var angle := HOLDS_AT + along if side > 0.0 else PI - HOLDS_AT + along
		var out := Vector3(cos(angle), sin(angle), 0.0)
		# The palm is against the rim from outside, with the thumb up and the fingers round it.
		var back := (Vector3.BACK * cos(LEANS) + out * sin(LEANS)).normalized()
		var across := (out * cos(LEANS) - Vector3.BACK * sin(LEANS)).normalized() * side
		var grip := wheel.basis.orthonormalized() * Basis(across, back, across.cross(back))
		var hand: Transform3D = into * Transform3D(grip, wheel * (out * radius))
		hand.basis = hand.basis.orthonormalized()
		hand.origin -= hand.basis * (PlayerModel.FIST * Vector3(side, 1, 1))
		_reach("R" if side > 0.0 else "L", hand, into * (_eyes + SHOULDER * Vector3(side, 1, 1)), into.basis * (ELBOW * Vector3(side, 1, 1)))


## Bends an arm from `shoulder` so that its hand is at `hand`, with the elbow towards `out`.
func _reach(side: String, hand: Transform3D, shoulder: Vector3, out: Vector3) -> void:
	var upper := _skeleton.find_bone("upper_arm_" + side)
	var lower := _skeleton.find_bone("forearm_" + side)
	var end := _skeleton.find_bone("hand_" + side)
	var arm := _skeleton.get_bone_global_rest(upper)
	var elbow := _skeleton.get_bone_global_rest(lower)
	var wrist := _skeleton.get_bone_global_rest(end).origin
	var upper_length := arm.origin.distance_to(elbow.origin)
	var lower_length := elbow.origin.distance_to(wrist)
	var way := shoulder.direction_to(hand.origin)
	var length := clampf(shoulder.distance_to(hand.origin), absf(upper_length - lower_length) + 0.01, (upper_length + lower_length) * 0.97)
	shoulder = hand.origin - way * length
	var along := (upper_length * upper_length - lower_length * lower_length + length * length) / (2.0 * length)
	var bent := shoulder + way * along + out.slide(way).normalized() * sqrt(maxf(upper_length * upper_length - along * along, 0.0))
	arm.basis = Basis(Quaternion(arm.origin.direction_to(elbow.origin), shoulder.direction_to(bent))) * arm.basis
	elbow.basis = Basis(Quaternion(elbow.origin.direction_to(wrist), bent.direction_to(hand.origin))) * elbow.basis
	arm.origin = shoulder
	elbow.origin = bent
	_skeleton.set_bone_global_pose(upper, arm)
	_skeleton.set_bone_global_pose(lower, elbow)
	_skeleton.set_bone_global_pose(end, hand)
