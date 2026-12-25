class_name HandPoses
extends RefCounted
## Bends the player's fingers around what they hold. The arms' animations only move the
## wrists; this sets the palm and the finger bones, which no animation touches.

const FINGERS: Array[String] = ["index", "middle", "ring", "little"]
## How quickly a hand passes from one pose to another: higher is quicker.
const SPEED := 16.0
## The poses of the right and the left hand, by what the arms are doing. All are written
## for a right hand hanging down, and mirrored for the left. In degrees:
## "palm": how it turns on the wrist: up and down, out (away from the palm), and rolled.
## "at": how far it moves from the wrist then, in meters.
## "thumb": [across, out, rolled] for its first joint, then how far the other two bend.
## The fingers: how far they spread towards the thumb, then how far each joint bends.
const RIGHT := {
	"gun": {
		"palm": Vector3(13, 0, -5), "at": Vector3(0.041, 0.003, 0.021),
		"thumb": [Vector3(-68, 8, -84), -41, -24],
		"index": [23, 4, 53, 38], "middle": [0, 57, 88, 29], "ring": [0, 60, 89, 31], "little": [0, 75, 77, 37]},
	"rifle": {
		"palm": Vector3(18, 0, -4), "at": Vector3(0.033, 0.004, 0.034),
		"thumb": [Vector3(16, -18, -27), 51, 44],
		"index": [42, 4, 40, 21], "middle": [0, 65, 80, 35], "ring": [0, 65, 80, 35], "little": [0, 65, 80, 35]},
	"melee": {
		"palm": Vector3.ZERO, "at": Vector3.ZERO,
		"thumb": [Vector3(8, 19, -8), 21, 70],
		"index": [0, 70, 85, 45], "middle": [0, 72, 85, 45], "ring": [0, 74, 85, 45], "little": [0, 76, 85, 45]},
	"supply": {
		"palm": Vector3.ZERO, "at": Vector3.ZERO,
		"thumb": [Vector3(9, 23, -16), 24, 40],
		"index": [4, 38, 46, 35], "middle": [0, 45, 58, 35], "ring": [-2, 48, 62, 37], "little": [-4, 53, 65, 39]},
	"supply_cylinder": {
		"palm": Vector3.ZERO, "at": Vector3.ZERO,
		"thumb": [Vector3(6, 12, -5), 12, 18],
		"index": [3, 38, 40, 28], "middle": [0, 40, 43, 30], "ring": [-2, 43, 46, 33], "little": [-4, 48, 50, 34]},
	"supply_bag": {
		"palm": Vector3.ZERO, "at": Vector3.ZERO,
		"thumb": [Vector3(-5, 20, -12), 23, 31],
		"index": [4, 40, 52, 20], "middle": [0, 48, 60, 26], "ring": [-2, 55, 63, 30], "little": [-5, 58, 64, 31]},
	"supply_small": {
		"palm": Vector3.ZERO, "at": Vector3.ZERO,
		"thumb": [Vector3(-7, 15, -16), 27, 36],
		"index": [8, 55, 62, 20], "middle": [0, 58, 70, 32], "ring": [-2, 65, 75, 35], "little": [-5, 70, 78, 38]},
	"empty": {
		"palm": Vector3.ZERO, "at": Vector3.ZERO,
		"thumb": [Vector3(10, 0, 0), 12, 15],
		"index": [2, 14, 22, 12], "middle": [0, 20, 26, 14], "ring": [-1, 26, 30, 16], "little": [-4, 30, 32, 18]},
}
const LEFT := {
	"gun": {
		"palm": Vector3(0, 0, 0), "at": Vector3.ZERO,
		"thumb": [Vector3(-22, 0, 40), 2, 4],
		"index": [0, 48, 72, 32], "middle": [0, 53, 73, 32], "ring": [0, 56, 73, 32], "little": [0, 60, 72, 32]},
	"rifle": {
		"palm": Vector3(0, 0, 0), "at": Vector3(0, 0, 0),
		"thumb": [Vector3(8, 89, 49), 15, 17],
		"index": [0, 40, 50, 25], "middle": [0, 42, 50, 25], "ring": [0, 42, 50, 25], "little": [0, 42, 50, 25]},
	"magazine": {
		"palm": Vector3(0, 0, 0), "at": Vector3(0, 0, 0),
		"thumb": [Vector3(0, 0, 0), 20, 30],
		"index": [0, 45, 60, 30], "middle": [0, 50, 65, 30], "ring": [0, 55, 65, 30], "little": [0, 60, 65, 30]},
	"rack": {
		"palm": Vector3(0, 0, 0), "at": Vector3(0, 0, 0),
		"thumb": [Vector3(-8, 9, -15), 34, 20],
		"index": [3, 49, 64, 24], "middle": [0, 57, 72, 25], "ring": [-2, 59, 73, 28], "little": [-3, 63, 71, 35]},
	# Round the rim of a steering wheel, as the right hand holds a hammer.
	"pinch": {
		"palm": Vector3(0, 0, 0), "at": Vector3.ZERO,
		"thumb": [Vector3(-12, 12, -14), 26, 35],
		"index": [4, 28, 42, 20], "middle": [0, 40, 55, 26], "ring": [-1, 50, 58, 28], "little": [-4, 57, 65, 30]},
	"supply_reach": {
		"palm": Vector3.ZERO, "at": Vector3.ZERO,
		"thumb": [Vector3(-12, 12, -14), 12, 15],
		"index": [10, 20, 16, 10], "middle": [0, 34, 38, 18], "ring": [-2, 42, 48, 23], "little": [-5, 47, 52, 28]},
	"supply_pinch": {
		"palm": Vector3.ZERO, "at": Vector3.ZERO,
		"thumb": [Vector3(-18, 10, -18), 24, 26],
		"index": [13, 57, 53, 18], "middle": [0, 49, 68, 24], "ring": [-2, 56, 72, 27], "little": [-5, 62, 74, 29]},
	"supply_spoon": RIGHT.supply_small,
	"supply_arm": {
		"palm": Vector3.ZERO, "at": Vector3.ZERO,
		"thumb": [Vector3(3, 8, -4), 10, 12],
		"index": [2, 8, 16, 10], "middle": [0, 13, 22, 12], "ring": [-2, 18, 26, 13], "little": [-4, 22, 30, 16]},
	"wheel": RIGHT.melee,
	"empty": RIGHT.empty,
}

## Keep the index finger along the frame during a reload.
static var _indexed := {
	"gun": RIGHT.gun.merged({"index": [12, 0, 6, 7]}, true),
	"rifle": RIGHT.rifle.merged({"index": [22, 0, 4, 8]}, true),
}

var _skeleton: Skeleton3D
## For the right hand and the left: the bones, and the turn each has now, with the palm
## first. `_moved` is how far the palm is from the wrist.
var _bones: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var _turns: Array[Array] = [[], []]
var _moved: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _shown: Array[String] = ["", ""]
var _settled: Array[bool] = [false, false]


func _init(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	for i in 2:
		var side: String = ["_R", "_L"][i]
		_bones[i].append(skeleton.find_bone("palm" + side))
		for finger: String in ["thumb"] + FINGERS:
			for joint in 3:
				_bones[i].append(skeleton.find_bone("%s%d%s" % [finger, joint + 1, side]))


## Moves both hands towards these poses, RIGHT and LEFT. A hand that is there already
## costs nothing.
func close(right: String, left: String, delta: float, reloading := false) -> void:
	if reloading and _indexed.has(right):
		_move(0, right + "_reload", _indexed[right], delta)
	else:
		_move(0, right, RIGHT[right], delta)
	_move(1, left, LEFT[left], delta)


func _move(hand: int, pose_name: String, pose: Dictionary, delta: float) -> void:
	if _shown[hand] == pose_name and _settled[hand]:
		return
	var first := _shown[hand] == ""
	_shown[hand] = pose_name
	var share := 1.0 if first else 1.0 - exp(-SPEED * delta)
	var mirror := 1.0 if hand == 0 else -1.0
	var goals := _turns_of(pose, mirror)
	if first:
		_turns[hand] = goals
	var off := 0.0
	for i in goals.size():
		var now: Quaternion = (_turns[hand][i] as Quaternion).slerp(goals[i], share)
		off = maxf(off, now.angle_to(goals[i]))
		_turns[hand][i] = now
		_skeleton.set_bone_pose_rotation(_bones[hand][i], now)
	var at: Vector3 = pose.at * Vector3(mirror, 1, 1)
	_moved[hand] = _moved[hand].lerp(at, share)
	_skeleton.set_bone_pose_position(_bones[hand][0], _skeleton.get_bone_rest(_bones[hand][0]).origin + _moved[hand])
	_settled[hand] = off < 0.005


## The turn of each bone in `_bones`.
static func _turns_of(pose: Dictionary, mirror: float) -> Array:
	var turns := [_turned(pose.palm, mirror)]
	# The thumb bends around an axis that lies across its nail.
	var down := Vector3(-0.30, -0.72, -0.62).normalized()
	var axis := (Vector3(0.45, 0, -0.9) - down * down.dot(Vector3(0.45, 0, -0.9))).normalized().cross(down) * Vector3(1, mirror, mirror)
	turns.append(_turned(pose.thumb[0], mirror))
	for i in 2:
		turns.append(Quaternion(axis.normalized(), deg_to_rad(pose.thumb[i + 1])))
	for finger in FINGERS:
		var bends: Array = pose[finger]
		turns.append(_turned(Vector3(-bends[0], 0, -bends[1]), mirror))
		for i in 2:
			turns.append(_turned(Vector3(0, 0, -bends[i + 2]), mirror))
	return turns


static func _turned(degrees: Vector3, mirror: float) -> Quaternion:
	return Quaternion.from_euler(Vector3(deg_to_rad(degrees.x), deg_to_rad(degrees.y) * mirror, deg_to_rad(degrees.z) * mirror))
