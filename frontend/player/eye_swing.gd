class_name EyeSwing
extends RefCounted
## The way a melee weapon goes during a swing, for whoever sees it through the eyes that
## it belongs to. The clip of the swing is made to be seen on a body from outside: there
## the weapon goes up behind the head, which from the eyes is off the screen.
##
## Everything is seen from the eyes, in the size of the skeleton: x to the right, y up and
## z back. The screen shows about 0.6 up and down for each 1 ahead, and 1.06 to either
## side, or more on a phone.

## For each kind of weapon the places it passes: how far the swing is, as in
## PlayerModel.swing_at(), where the wrist is, which way the weapon points and which way
## the fingers do. Before the first and after the last it is held as always.
const PATHS := {
	# Up beside the head, down across the middle, and out at the bottom left.
	"melee": [
		[0.00, Vector3(0.22, -0.20, -0.32), Vector3(0.1, 0.9, -0.35), Vector3(0.0, -0.3, -1.0)],
		[0.70, Vector3(0.24, -0.2, -0.38), Vector3(-0.05, 0.85, 0.15), Vector3(0.1, 0.25, -1.0)],
		[1.00, Vector3(0.25, -0.2, -0.37), Vector3(0.0, 0.85, 0.22), Vector3(0.1, 0.45, -1.0)],
		[1.22, Vector3(0.19, -0.1, -0.41), Vector3(-0.05, 0.75, -0.55), Vector3(-0.1, -0.4, -1.0)],
		[1.45, Vector3(0.08, -0.12, -0.41), Vector3(-0.2, 0.2, -1.0), Vector3(-0.2, -1.0, -0.3)],
		[1.75, Vector3(-0.12, -0.2, -0.37), Vector3(-0.6, -0.12, -0.75), Vector3(-0.5, -0.8, 0.1)],
		[2.10, Vector3(-0.14, -0.19, -0.38), Vector3(-0.75, -0.05, -0.6), Vector3(-0.5, -0.8, 0.0)],
		[2.50, Vector3(-0.08, -0.26, -0.31), Vector3(-0.6, 0.35, -0.7), Vector3(-0.3, -0.8, -0.5)],
		[3.00, Vector3(0.2, -0.22, -0.32), Vector3(0.1, 0.8, -0.5), Vector3(0.0, -0.5, -1.0)],
	],
	# A flat slash from right to left. The blade stands up enough to show over the thumb.
	"knife": [
		[0.00, Vector3(0.22, -0.18, -0.32), Vector3(0.0, 0.4, -1.0), Vector3(-0.2, -1.0, -0.3)],
		[1.00, Vector3(0.29, -0.1, -0.30), Vector3(0.3, 0.75, -0.6), Vector3(0.6, -0.8, -0.3)],
		[1.45, Vector3(0.1, -0.13, -0.38), Vector3(-0.55, 0.8, -0.6), Vector3(-0.7, -0.7, -0.1)],
		[1.80, Vector3(-0.13, -0.13, -0.38), Vector3(-0.85, 0.35, -0.45), Vector3(-0.7, -0.7, 0.2)],
		[2.10, Vector3(-0.15, -0.14, -0.36), Vector3(-0.9, 0.3, -0.35), Vector3(-0.6, -0.8, 0.2)],
		[3.00, Vector3(0.2, -0.2, -0.32), Vector3(0.0, 0.4, -1.0), Vector3(-0.2, -1.0, -0.3)],
	],
}
## Where the weapon goes through the hand, from the wrist, for the places in PATHS. A hand
## that holds it elsewhere (PlayerModel.FIST) moves over, so that the weapon goes the same way.
const GRIPPED := Vector3(0, -0.045, 0)
## How far the head rolls with a swing, in radians: back with the wind-up, and over with
## the strike. Little, because more would be sickening.
const ROLL_BACK := -0.012
const ROLL_OVER := 0.035


## Where the wrist is at this point of a swing, with its -z along the weapon and its -y
## along the fingers, as the bone of the hand has them.
static func wrist_at(kind: String, point: float) -> Transform3D:
	var path: Array = PATHS[kind]
	var i := 0
	while i < path.size() - 2 and point > path[i + 1][0]:
		i += 1
	var from: Array = path[i]
	var to: Array = path[i + 1]
	var span: float = to[0] - from[0]
	var along := clampf((point - from[0]) / span, 0.0, 1.0)
	var before: Array = path[maxi(i - 1, 0)]
	var after: Array = path[mini(i + 2, path.size() - 1)]
	# Through every place without a corner, however far apart in time they are.
	var spot: Vector3 = (from[1] as Vector3).cubic_interpolate_in_time(to[1], before[1], after[1], along,
			span, minf(before[0] - from[0], -0.001), maxf(after[0] - from[0], span + 0.001))
	var turned := Basis(_turned(from).slerp(_turned(to), along))
	return Transform3D(turned, spot + turned * (GRIPPED - PlayerModel.FIST))


static func _turned(place: Array) -> Quaternion:
	var back := -(place[2] as Vector3).normalized()
	var up := (-(place[3] as Vector3)).slide(back).normalized()
	return Quaternion(Basis(up.cross(back), up, back))


static func roll_at(point: float) -> float:
	if point < 0.0:
		return 0.0
	if point < 1.0:
		return ROLL_BACK * smoothstep(0.0, 1.0, point)
	if point < 1.6:
		return lerpf(ROLL_BACK, ROLL_OVER, smoothstep(1.0, 1.6, point))
	return ROLL_OVER * (1.0 - smoothstep(1.6, 2.8, point))
