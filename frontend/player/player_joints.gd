class_name PlayerJoints
extends SkeletonModifier3D
## Bends the player's body on top of its animations. The upper body twists to
## where the gun points. While the player stands, the feet stay where they are
## planted and step round one at a time as the body turns over them.

## A planted foot steps once the body has left it this far behind, in meters or radians.
const STEP_DISTANCE := 0.1
const STEP_TURN := 0.4
## Seconds a step takes, and how high it lifts the foot, in meters.
const STEP_TIME := 0.12
const STEP_LIFT := 0.1
## The other foot may lift once a step is this far along, from 0 to 1.
const NEXT_STEP := 0.7
## How fast the feet pass between walking and standing planted.
const PLANT_SPEED := 12.0
## Farther than this from its place, a foot was not left behind: the player was moved.
const LOST := 0.7
## The most a gun carried on the run drifts to either side, in radians.
const DRIFT := 0.033
## In first person the arms turn with the camera. They trail it by this share of how far the
## chest is behind, so that they have weight, and never by more than so many radians.
const TRAILING := 0.1
const MOST_TRAILING := 0.02
## How much of the way the hips bob is left in the arms during a reload.
const RELOAD_BOB := 0.1
## Where the right shoulder is tucked away in first person, seen from the camera, and
## where the left one is: behind it, and near where the body has them, or the sleeves would
## be stretched.
const TUCKED_SHOULDER := Vector3(0.205, -0.205, 0.138)
const TUCKED_SHOULDER_LEFT := Vector3(-0.185, -0.22, 0.145)
## How far a swing moves the left arm out of the way.
const SWING_LEFT := Vector3(-0.15, -0.5, 0.2)
## Which way the elbow points during a swing.
const SWING_ELBOW := Vector3(0.5, -1.0, 0.2)
## How far a reload is, from 0 to 1, when the left hand has the old magazine and starts to
## pull, and when the new one is all the way in. make_characters.gd times the hands by
## these.
const MAGAZINE_TAKEN := 0.15
const MAGAZINE_IN := 0.60
## Seconds of a reload, as a share of it, that the magazine takes to pass between the gun
## and the hand. The two are in the same place then, or nearly for a small pistol.
const MAGAZINE_PASSES := 0.03
## The support hand takes hold, pulls back and lets go of the slide or bolt.
const RACK_START := 0.74
const RACK_RELEASE := 25.0 / 30.0
## Where the magazine of each kind of gun is in the left hand, seen from where it would be
## in the right one, which holds the gun. The hand is as far from the gun the other way
## when it takes the magazine.
const MAGAZINE_HELD := {"gun": Vector3(0.033, -0.030, -0.073), "rifle": Vector3(0.046, 0.135, -0.025)}
## How much lower the hips are in a crouch than standing, in the skeleton's meters. The
## clips are made by this too, so after changing it, make the model again.
const CROUCH := 0.42
## How far the back leans forward in a crouch, in radians, and how much of that the chest
## takes back, so that a gun still points ahead. The player's own eyes do not see it.
const CROUCH_LEAN := 0.45
const CROUCH_UPRIGHT := 0.85
## How high an ankle is over the ground.
const ANKLE := 0.09
const LEGS := [["thigh_R", "shin_R", "foot_R"], ["thigh_L", "shin_L", "foot_L"]]

## How far the upper body is turned from the hips, in radians.
var twist := 0.0
## How far the body leans to its left, in radians.
var lean := 0.0
## From 0 to 1, how much the chest and what it carries drift about on a run.
var drift := 0.0
## How the upper body is thrown about by a hit: the axis it bends around, as long as
## the angle in radians, in the skeleton's space. In first person it bends only as far as
## the eyes go along, or the arms would fly up before them.
var jolt := Vector3.ZERO
## How high the eyes are when the player is seen through them, in the skeleton's space,
## or else 0. The upper body then turns around them by `pitch` radians, so that the arms
## stay where they are on the screen, and the head stays behind them.
var eyes := 0.0
## How far down in a crouch the body is, from 0 to 1. The eyes go down with the hips.
var lowered := 0.0
var pitch := 0.0
## How far each arm then moves to show what is in hand, in the skeleton's space.
var raised_right := Vector3.ZERO
var raised_left := Vector3.ZERO
## From 0 to 1, how much a swing has taken over the right arm, which of EyeSwing.PATHS it
## follows and how far along that it is.
var swinging := 0.0
var swing_kind := "melee"
var swing_point := 0.0
## Which way the camera looks in the frame being drawn, round and up, from where the
## skeleton does. The chest turns later than that, and from 0 to 1, `with_view` is how much
## the arms go with the camera instead.
var look := Vector2.ZERO
var with_view := 0.0
## From 0 to 1, how much the arms hold the gun so that the eye looks down its sights, and
## where the right wrist is then, seen from the camera.
var sights := 0.0
var sighted := Transform3D.IDENTITY
## Where the left hand is on the gun, seen from the right one, and how much it is held
## there, from 0 to 1. The clips of the two arms are blended apart from each other, and
## would let it slide about.
var on_gun := Transform3D.IDENTITY
var gripping := 0.0
## The prop's wrist paths replace the normal empty hands while a supply is held.
var supply_id := ""
var supply_point := -1.0
var supply_weight := 0.0
## From 0 to 1, how much a reload has taken over the arms, and where the hips are when the
## player stands still. Its clip is made for those, and not for hips that walk.
var reloading := 0.0
var hips_still := Transform3D.IDENTITY
## Displacement of the grip in camera space. The muzzle and both wrists
## follow the same arc, leaving the camera and the shot direction alone.
var carry := Vector3.ZERO
var kick := 0.0
var cant := 0.0
## How far the magazine of the gun has passed into the left hand, from 0 to 1, and where
## it is there, as MAGAZINE_HELD.
var magazine_out := 0.0
var magazine_held := Vector3.ZERO
## False during a jump.
var on_ground := true
## True while the player stands still.
var standing := true
## Steps taken to turn on the spot.
var steps := 0

var _planted := 0.0
var _time := 0.0
var _feet: Array[Foot] = [Foot.new(), Foot.new()]


class Foot:
	## Where the foot is planted in the world, or was when its step began.
	var place := Transform3D()
	## Where it was last drawn.
	var drawn := Transform3D()
	## From 0 to 1 during a step, and 1 while planted.
	var step := 1.0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if eyes > 0.0 and reloading > 0.0:
		_steady_reload(skeleton)
	# Half in the waist and half in the chest, so neither bends sharply.
	var bend := Basis(Vector3.UP, twist / 2.0) * Basis(Vector3.BACK, lean / 2.0)
	for bone: String in ["spine", "chest"]:
		_turn(skeleton, skeleton.find_bone(bone), bend)
	if lowered > 0.0 and eyes == 0.0:
		_turn(skeleton, skeleton.find_bone("spine"), Basis(Vector3.RIGHT, -CROUCH_LEAN * lowered))
		_turn(skeleton, skeleton.find_bone("chest"), Basis(Vector3.RIGHT, CROUCH_LEAN * CROUCH_UPRIGHT * lowered))
	if not jolt.is_zero_approx():
		var bent := jolt.length() * (CameraRig.EYES_THROWN if eyes > 0.0 else 1.0)
		for bone: String in ["spine", "chest", "head"]:
			_turn(skeleton, skeleton.find_bone(bone), Basis(jolt.normalized(), bent / 3.0))
	_time += delta
	if drift > 0.0:
		# Two slow waves that never line up the same way twice, so no pattern shows.
		var side := sin(_time * 3.1) * 0.6 + sin(_time * 5.03 + 1.0) * 0.4
		var up := sin(_time * 2.3 + 2.0) * 0.6 + sin(_time * 4.37) * 0.4
		var by := Basis(Vector3.UP, side * DRIFT * drift) * Basis(Vector3.RIGHT, up * DRIFT * 0.6 * drift)
		_turn(skeleton, skeleton.find_bone("chest"), by)
	if eyes > 0.0:
		_follow_eyes(skeleton)
	elif supply_weight > 0.0:
		# Friends have the same gesture relative to their face, but keep their real shoulders.
		var head := skeleton.get_bone_global_pose(skeleton.find_bone("head"))
		var turn := Basis(Vector3.UP, twist)
		var view := Transform3D(turn, head.origin + turn * Vector3(0, .12, -.09))
		var right := skeleton.get_bone_global_pose(skeleton.find_bone("hand_R")).orthonormalized()
		var left := skeleton.get_bone_global_pose(skeleton.find_bone("hand_L")).orthonormalized()
		_supply_arms(skeleton, view, right, left, false)

	if magazine_out > 0.0:
		var in_gun := skeleton.get_bone_global_pose(skeleton.find_bone("hand_R"))
		var in_hand := skeleton.get_bone_global_pose(skeleton.find_bone("hand_L")).translated_local(magazine_held)
		skeleton.set_bone_global_pose(skeleton.find_bone("magazine"), in_gun.interpolate_with(in_hand, magazine_out))

	if lowered > 0.0 and on_ground:
		_keep_above_ground(skeleton)
	if standing and _planted == 0.0:
		for i in 2:
			_feet[i].place = _feet_now(skeleton, i)
			_feet[i].step = 1.0
	_planted = move_toward(_planted, float(standing), PLANT_SPEED * delta)
	if _planted > 0.0:
		_step(skeleton, delta)


## Lets the upper body stand on hips that are still, or a reload would swing about with the
## legs, and point to the side of the view while the hips turn for a step sideways.
func _steady_reload(skeleton: Skeleton3D) -> void:
	var spine := skeleton.find_bone("spine")
	var hips := skeleton.get_bone_global_pose(skeleton.get_bone_parent(spine))
	var still := hips_still.origin + Vector3.DOWN * CROUCH * lowered
	var held := Transform3D(hips_still.basis, still.lerp(hips.origin, RELOAD_BOB))
	skeleton.set_bone_global_pose(spine, hips.interpolate_with(held, reloading) * skeleton.get_bone_pose(spine))


func _follow_eyes(skeleton: Skeleton3D) -> void:
	var chest := skeleton.find_bone("chest")
	var pose := skeleton.get_bone_global_pose(chest)
	var turn := Basis(Vector3.UP, twist)
	var middle := Vector3(0, eyes - CROUCH * lowered, 0)
	var tilt := Basis(turn * Vector3.RIGHT, pitch)
	# The camera is ahead of the eyes and stays there as it tilts. The arms turn around it,
	# so that they look the same up, level and down.
	var ahead := turn * Vector3.FORWARD * CameraRig.EYES_AHEAD * eyes / Player.EYE_HEIGHT
	var camera := middle + ahead
	pose.origin = camera + tilt * (pose.origin - camera)
	pose.basis = tilt * pose.basis
	var view := Transform3D(tilt * turn, camera)
	if with_view > 0.0:
		# Bring the chest and all it carries to where the camera is by now.
		var behind := wrapf(twist - look.x, -PI, PI)
		var trail := clampf(behind * TRAILING, -MOST_TRAILING, MOST_TRAILING) * (1.0 - sights)
		var turned := Basis(Vector3.UP, look.x)
		var seen := Transform3D(turned * Basis(Vector3.UP, trail) * Basis(Vector3.RIGHT, look.y), middle + turned * Vector3.FORWARD * ahead.length())
		seen = view.interpolate_with(seen, with_view)
		pose = seen * view.affine_inverse() * pose
		view = seen
	skeleton.set_bone_global_pose(chest, pose)
	for arm: Array in [["upper_arm_R", raised_right], ["upper_arm_L", raised_left]]:
		var bone := skeleton.find_bone(arm[0])
		var shoulder := skeleton.get_bone_global_pose(bone)
		shoulder.origin += view.basis * arm[1]
		skeleton.set_bone_global_pose(bone, shoulder)
	if swinging > 0.0:
		# The chest of the clip turns far round, and would bring the left arm before the eyes.
		var bone := skeleton.find_bone("upper_arm_L")
		var arm := skeleton.get_bone_global_pose(bone)
		arm.origin += view.basis * SWING_LEFT * swinging
		skeleton.set_bone_global_pose(bone, arm)
	var right := skeleton.get_bone_global_pose(skeleton.find_bone("hand_R")).orthonormalized()
	var left := skeleton.get_bone_global_pose(skeleton.find_bone("hand_L")).orthonormalized()
	if gripping > 0.0:
		left = left.interpolate_with(right * on_gun, gripping)
	if sights > 0.0:
		# The left hand stays where it was on the gun.
		var hold := right.affine_inverse() * left
		right = right.interpolate_with(view * sighted, sights)
		# Draw the grip in before extending into the sight line.
		var lift := 4.0 * sights * (1.0 - sights)
		right.origin += view.basis * Vector3(0.009, -0.012, 0.016) * lift
		right.basis = Basis(view.basis.z, -0.055 * lift) * right.basis
		left = right * hold
	if not carry.is_zero_approx() or kick != 0.0 or cant != 0.0:
		var pivot := right.origin
		var turn_grip := Basis(view.basis.x, kick) * Basis(view.basis.z, cant)
		var shift := view.basis * carry
		right.origin += shift
		left.origin = right.origin + turn_grip * (left.origin - pivot)
		right.basis = turn_grip * right.basis
		left.basis = turn_grip * left.basis
	if supply_weight > 0.0:
		_supply_arms(skeleton, view, right, left, true)
	else:
		_tuck_shoulder(skeleton, "R", view, right)
		_tuck_shoulder(skeleton, "L", view, left)
	# On a run the body leans, which would bring the face in front of the eyes.
	var head := skeleton.find_bone("head")
	var straight := skeleton.get_bone_global_rest(head)
	straight.origin = middle + view.basis * (straight.origin - Vector3(0, eyes, 0))
	straight.basis = view.basis * straight.basis
	skeleton.set_bone_global_pose(head, straight)


func _supply_arms(skeleton: Skeleton3D, view: Transform3D, right: Transform3D, left: Transform3D, tuck: bool) -> void:
	# The world camera is ahead of the eyes. Compose the action slightly
	# higher in first person, while friends see the anatomically lower gesture.
	if tuck:
		view.origin += view.basis * Vector3(0, .065, 0)
	var left_goal := view * SupplyMotion.left(supply_id, supply_point)
	if not tuck:
		left_goal.origin += view.basis * Vector3(0, .15, .09) * SupplyMotion.mouth_reach(supply_id, supply_point, false)
		var release := .53 if supply_id == "water_bottle" else .48 if supply_id in SupplyModels.SODAS else 1.0
		var active := smoothstep(0.0, .07, supply_point) * (1.0 - smoothstep(release - .08, release, supply_point))
		left_goal = left.interpolate_with(left_goal, active)
	_tuck_shoulder(skeleton, "L", view, left.interpolate_with(left_goal, supply_weight), tuck)
	var right_goal := SupplyMotion.right(supply_id, supply_point)
	if SupplyMotion.medical(supply_id):
		var into := view.affine_inverse()
		var forearm := into * skeleton.get_bone_global_pose(skeleton.find_bone("forearm_L"))
		var wrist := into * skeleton.get_bone_global_pose(skeleton.find_bone("hand_L"))
		right_goal = SupplyMotion.medical_right(supply_id, supply_point, forearm, wrist)
	if not tuck:
		right_goal.origin += Vector3(0, .15, .09) * SupplyMotion.mouth_reach(supply_id, supply_point, true)
	_tuck_shoulder(skeleton, "R", view, right.interpolate_with(view * right_goal, supply_weight), tuck)


## Moves a shoulder out of view of the camera, which is at `view`, and bends the arm so that
## the hand is at `held`, or follows EyeSwing in a swing. Out of reach,
## the shoulder comes along as far as it must, or the hands would lose what they hold.
func _tuck_shoulder(skeleton: Skeleton3D, side: String, view: Transform3D, held: Transform3D, tuck := true) -> void:
	var upper := skeleton.find_bone("upper_arm_" + side)
	var lower := skeleton.find_bone("forearm_" + side)
	var hand := skeleton.find_bone("hand_" + side)
	var arm := skeleton.get_bone_global_pose(upper)
	var elbow := skeleton.get_bone_global_pose(lower)
	var upper_length := skeleton.get_bone_rest(lower).origin.length()
	var lower_length := skeleton.get_bone_rest(hand).origin.length()
	var swung := swinging if side == "R" else 0.0
	if swung > 0.0:
		var path := view * EyeSwing.wrist_at(swing_kind, swing_point)
		held = Transform3D(held.basis.orthonormalized().slerp(path.basis, swung), held.origin.lerp(path.origin, swung))
	# hand_* anchors the prop. The heel of the palm can be several centimetres
	# away from that point. Reach the heel, or the last inch of arm folds sideways.
	var palm := held * skeleton.get_bone_pose(skeleton.find_bone("palm_" + side))
	var hidden := view * (TUCKED_SHOULDER if side == "R" else TUCKED_SHOULDER_LEFT)
	# Let the shoulder roll back as the stock comes in close to the eye.
	# Otherwise the elbow ends up directly underneath the firing hand.
	var depth := (view.origin - palm.origin).dot(view.basis.z)
	var tucked := 1.0 - smoothstep(0.10, 0.34, depth)
	hidden += view.basis * Vector3(0, 0.075, 0.165) * tucked
	if not tuck:
		hidden = arm.origin
	var reach := palm.origin - hidden
	var length := clampf(reach.length(), absf(upper_length - lower_length) + 0.01, (upper_length + lower_length) * 0.998)
	reach = reach.normalized()
	hidden = palm.origin - reach * length
	# Tuck the elbows under the grip. A pole in view space stays stable through
	# turns, even where the arm in the walking clip is nearly straight.
	var pole := Vector3(0.27 if side == "R" else -0.27, -1.0, 0.12)
	var out := (view.basis * pole.lerp(SWING_ELBOW, swung)).slide(reach).normalized()
	var along := (upper_length * upper_length - lower_length * lower_length + length * length) / (2.0 * length)
	var bent := hidden + reach * along + out * sqrt(maxf(upper_length * upper_length - along * along, 0.0))
	arm.basis = Basis(Quaternion((elbow.origin - arm.origin).normalized(), (bent - hidden).normalized())) * arm.basis
	arm.origin = hidden
	# Turn the radius with the hand. The only remaining change at the wrist
	# is the angle between the fingers and the forearm.
	elbow.basis = Basis(Quaternion(-palm.basis.y.normalized(), bent.direction_to(palm.origin))) * palm.basis
	elbow.origin = bent
	skeleton.set_bone_global_pose(upper, arm)
	skeleton.set_bone_global_pose(lower, elbow)
	skeleton.set_bone_global_pose(hand, held)


## Where the animation has a foot, in the world as drawn this frame.
func _feet_now(skeleton: Skeleton3D, side: int) -> Transform3D:
	var at := skeleton.get_global_transform_interpolated() * skeleton.get_bone_global_pose(skeleton.find_bone(LEGS[side][2]))
	return at.orthonormalized()


## Halfway between standing and a crouch, the blended legs are longer than the hips are high.
func _keep_above_ground(skeleton: Skeleton3D) -> void:
	for leg: Array in LEGS:
		var foot := skeleton.get_bone_global_pose(skeleton.find_bone(leg[2]))
		if foot.origin.y < ANKLE - 0.005:
			foot.origin.y = ANKLE
			_reach(skeleton, leg, foot)


func _step(skeleton: Skeleton3D, delta: float) -> void:
	var goals: Array[Transform3D] = [_feet_now(skeleton, 0), _feet_now(skeleton, 1)]
	var next := -1
	var worst := 1.0
	for i in 2:
		var foot := _feet[i]
		if foot.place.origin.distance_to(goals[i].origin) > LOST:
			foot.place = goals[i]
			foot.step = 1.0
		foot.step = minf(foot.step + delta / STEP_TIME, 1.0) if foot.step < 1.0 else 1.0
		if foot.step < 1.0:
			continue
		var off := maxf(foot.place.origin.distance_to(goals[i].origin) / STEP_DISTANCE,
			foot.place.basis.get_rotation_quaternion().angle_to(goals[i].basis.get_rotation_quaternion()) / STEP_TURN)
		if off > worst and _feet[1 - i].step >= NEXT_STEP:
			worst = off
			next = i
	if next >= 0 and standing:
		_feet[next].step = 0.0
		steps += 1
	var into := skeleton.get_global_transform_interpolated().affine_inverse()
	for i in 2:
		var foot := _feet[i]
		var at := foot.place
		if foot.step < 1.0:
			# Aims for where the body wants the foot by now, not when the step began.
			at = foot.place.interpolate_with(goals[i], smoothstep(0.0, 1.0, foot.step))
			at.origin.y += sin(foot.step * PI) * STEP_LIFT
		foot.drawn = goals[i].interpolate_with(at, _planted)
		_reach(skeleton, LEGS[i], into * foot.drawn)
		# Landed: from here on it stays put.
		if foot.step < 1.0 and foot.step + delta / STEP_TIME >= 1.0:
			foot.place = goals[i]
			foot.step = 1.0


## Bends a leg so that its foot is at `target`, in the skeleton's space.
func _reach(skeleton: Skeleton3D, leg: Array, target: Transform3D) -> void:
	var thigh := skeleton.find_bone(leg[0])
	var shin := skeleton.find_bone(leg[1])
	var foot := skeleton.find_bone(leg[2])
	var hip := skeleton.get_bone_global_pose(thigh).origin
	var knee := skeleton.get_bone_global_pose(shin).origin
	var ankle := skeleton.get_bone_global_pose(foot).origin
	var upper := hip.distance_to(knee)
	var lower := knee.distance_to(ankle)
	var reach := target.origin - hip
	var length := clampf(reach.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.998)
	reach = reach.normalized()
	# The knee points between where the hips and the foot do.
	var ahead := Vector3.FORWARD + (target.basis * Vector3.FORWARD).slide(Vector3.UP).normalized()
	var out := ahead.slide(reach).normalized() if ahead.length() > 0.2 else Vector3.FORWARD
	var along := (upper * upper - lower * lower + length * length) / (2.0 * length)
	var bent := hip + reach * along + out * sqrt(maxf(upper * upper - along * along, 0.0))
	_point(skeleton, thigh, bent - hip, out)
	_point(skeleton, shin, hip + reach * length - bent, out)
	_set_basis(skeleton, foot, target.basis.orthonormalized())


## Points a leg bone, which hangs straight down at rest, along `to` with its front to `front`.
func _point(skeleton: Skeleton3D, bone: int, to: Vector3, front: Vector3) -> void:
	var y := -to.normalized()
	var z := -front.slide(y).normalized()
	_set_basis(skeleton, bone, Basis(y.cross(z), y, z))


func _turn(skeleton: Skeleton3D, bone: int, by: Basis) -> void:
	_set_basis(skeleton, bone, by * skeleton.get_bone_global_pose(bone).basis.orthonormalized())


func _set_basis(skeleton: Skeleton3D, bone: int, basis_now: Basis) -> void:
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(bone, (parent.inverse() * basis_now).get_rotation_quaternion())
