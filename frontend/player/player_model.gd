class_name PlayerModel
extends Node3D
## Animates the player's body. The player itself faces its aim at once, so shots
## are exact; the body here turns after it over time. The hips and the chest turn
## separately, and the legs walk or run whichever way the player moves.
##
## The scene makes this node top level, so it does not turn with the player. It
## follows the player's place each physics step instead.

## How far one loop of the walk carries the body, in meters. The feet are
## planted for 0.32 of the loop and pass over 0.8 m, drawn 1.21 times life size.
const WALK_LENGTH := 0.8 / 0.32 * 1.21
## The same for the run, whose feet are planted for 0.25 of it and pass over 0.96 m.
const RUN_LENGTH := 0.96 / 0.25 * 1.21
## The same for walking in a crouch: planted for 0.48 of it, over 0.7 m.
const CROUCH_LENGTH := 0.7 / 0.48 * 1.21
## What the clips for crouching move, and those for jumping. The upper body goes on with
## whatever it does.
const LEG_BONES := ["thigh_R", "shin_R", "foot_R", "thigh_L", "shin_L", "foot_L"]
## The feet are this high off the ground, in meters, once the legs are all the way in the
## clip for jumping.
const JUMP_IN := 0.16
## In first person the arms are thrown about by jumping and landing as if they hung on
## springs: how strongly, and how quickly they come to rest.
const JUMP_THROW := 0.3
const JUMP_SETTLE := 14.0
## At and above this speed the walk is played in full; below, it eases into standing.
const FULL_WALK_SPEED := 2.0
## How fast the legs follow a change of speed.
const STRIDE_SPEED := 14.0
## How quickly the hips and the chest turn: higher is quicker. They speed up and
## slow down smoothly, and are most of the way round after 4 / this many seconds.
## The chest leads. Both hurry when the gun has to point somewhere.
const HIPS_TURN := 15.6
const CHEST_TURN := 21.6
const HIPS_TURN_AIMING := 33.6
const CHEST_TURN_AIMING := 54.0
## The chest turns at most this far from the hips, in radians.
const MAX_TWIST := 1.2
## Standing, the hips and feet stay put until the aim is this far round.
const PLANTED_TWIST := 0.6
## Slower than this, in meters a second, the player counts as standing.
const STANDING_SPEED := 0.4
## Radians of lean for each radian a second of turning on the move, and the most.
const LEAN := 0.015
const MAX_LEAN := 0.16
## How fast the gun comes up to shoot while running, and goes back to the chest.
const RAISE_SPEED := 30.0
const LOWER_SPEED := 7.0
## Seconds to pass from holding one kind of thing to another.
const GRIP_TIME := 0.15
## What a rifle and a swing with a melee weapon move besides the arms. The legs go on
## walking or standing.
const UPPER_BONES := ["spine", "chest", "head"]
## How much of the wind-up it takes to leave the pose before it, and from where
## in the recovery it goes back.
const SWING_IN := 0.45
const SWING_OUT := 0.4
## Seconds for the arms to pass from what they do into a reload, and back when it ends or
## is broken off.
const RELOAD_FADE := 0.12
## What the streak of a swing follows, from the middle of the fist: the hammer's head and
## the knife's blade, as held_models.gd draws them.
const TIPS := {"melee": Vector3(0, 0, -0.29), "knife": Vector3(0, 0, -0.10)}
## The clips that move the whole body hold a pistol. Those that start with "rifle_"
## are the upper body alone, for each of the same ways of moving.
const HOLDS := ["", "rifle_"]
## The model of each weapon, by its id. Every gun has one of its own.
const WEAPONS := {
	"bobcat": "Bobcat", "g19": "G19", "m1911": "M1911", "ruger1022": "Ruger1022",
	"hammer": "Hammer", "pocket_knife": "Knife",
}
## What stands in for a weapon without a model, by what kind of thing it is.
const STAND_INS := {"gun": "m1911", "rifle": "ruger1022", "melee": "hammer", "knife": "pocket_knife"}
## How many times larger than life everything is held, or it is hard to make out from
## the camera's height.
const HELD_SCALE := 1.25
## The middle of the closed right hand from its wrist, which the hammer and knife go
## through.
const FIST := Vector3(-0.034, -0.082, 0)
## The barrel is this far below the top of a gun's model, in meters.
const BARREL_DOWN := 0.02
## How far the arms move in first person, or what is in hand would be below the screen
## or behind the hotbar. The left arm stays down unless it holds the gun too.
const RAISED := {
	"gun": Vector3(0.08, 0.141, -0.012), "rifle": Vector3(0.046, 0.08, -0.02),
	"melee": Vector3(0.02, 0.33, -0.2), "empty": Vector3.ZERO,
}
## How much narrower the streak of a swing is in first person.
const TRAIL_SEEN_CLOSE := 0.4
const ARM_BONES := ["upper_arm_R", "forearm_R", "hand_R", "upper_arm_L", "forearm_L", "hand_L"]
## The dying animation takes this long. In between these times it falls from the
## knees to the ground.
const DYING_TIME := 1.3
const TOPPLE_START := 0.6
const TOPPLE_END := 0.98
## How far a hit throws the upper body, in radians: at least JOLT, and more the
## longer it staggers. It takes JOLT_RISE seconds to get there.
const JOLT := 0.6
const JOLT_PER_SECOND := 0.9
const MAX_JOLT := 1.1
const JOLT_RISE := 0.07
## Who the player can be -> their mesh, and what the admin menu calls them.
const BODIES := {
	"man": { "mesh": "Body", "name": "Man" },
	"woman": { "mesh": "Woman", "name": "Woman" },
}
## The slots clothes go in -> the garments made for each, by name, and their meshes.
## The first stands in for one that is not known.
const LOOKS := {
	"shirt": { "tshirt": "Tshirt" },
	"pants": { "pants": "Pants", "jeans": "Jeans", "cargo_pants": "Cargo_pants" },
	"jacket": { "jacket": "Jacket" },
	"vest": { "vest": "Vest" },
	"backpack": { "backpack": "Backpack" },
}

## Which of BODIES the player is. Kept in the settings, and across runs.
static var body := _saved_body()

## Who this one is, for the model of another player. Empty for the player's own.
var shown_body := ""

## In world space.
var velocity := Vector3.ZERO
## Between these speeds the walk turns into the run. The parent sets both.
var walk_speed := 1.0
var run_speed := 2.0
## True while shooting, which brings the gun up on the run.
var aiming := false
## True when the gun follows a mouse, so the chest must keep up with it.
var tracking := false
## Seen through the player's own eyes: the upper body follows the head up and down.
var first_person := false:
	set(value):
		first_person = value
		_joints.eyes = Player.EYE_HEIGHT / scale.y if value else 0.0
		_trail.breadth = TRAIL_SEEN_CLOSE if value else 1.0
		_glow_through(not value)
## How far up the player looks then, in radians.
var pitch := 0.0
var _aim := 0.0
var _draw := 0.0
var _impulse := 0.0
var _since_shot := 0.0
## How the player moves as seen by their own eyes, eased, and how the arms do, which follow.
var _seen_velocity := Vector3.ZERO
var _carried_velocity := Vector3.ZERO
## What the arms are doing: "gun", "rifle", "melee" or "empty", and how far each of
## the others is blended in over the first.
var _grip := "gun"
## What is in hand, as an id in WEAPONS, or empty.
var _weapon := ""
var _grips := {"rifle": 0.0, "melee": 0.0, "empty": 0.0}
## How far a swing is: the wind-up from 0 to 1, the strike from 1 to 2 and the
## recovery from 2 to 3. Below 0 there is none. It is set in physics steps and
## drawn between the last two.
var _swing := -1.0
var _swing_before := -1.0
## How far a reload is, from 0 to 1, or below 0 when there is none. Drawn as the swing is.
var _reload := -1.0
var _reload_before := -1.0
## How far the sights are up to the eye, from 0 to 1. Drawn as the swing is.
var _sights := 0.0
var _sights_before := 0.0
var _sway := Vector2.ZERO
var _sway_before := Vector2.ZERO
## How high the feet are off the ground, in meters, and how far down in a crouch the body is,
## from 0 to 1. Drawn as the swing is.
var _lift := 0.0
var _lift_before := 0.0
var _lowered := 0.0
var _lowered_before := 0.0
var _lift_speed := 0.0
## How far the arms are thrown up by that, and how fast they move.
var _tossed := 0.0
var _tossed_before := 0.0
var _toss_speed := 0.0
## How far through falling over a death began, from 0 to 1, because the player was crouching.
var fell_from := 0.0
## The kind of gun that is or was last reloaded, and how far the arms are in it.
var _reload_grip := "gun"
var _reload_shown := 0.0
var _reload_clip := AnimationNodeAnimation.new()
## Interpolated clip time drives the fingers, magazine and arm lift together.
var _reload_point := -1.0
## Where the left hand is on each kind of gun, seen from the right one.
var _on_gun := {"gun": Transform3D.IDENTITY, "rifle": Transform3D.IDENTITY}
## See wear().
var _outfit := {
	"shirt": { "look": "tshirt" }, "pants": { "look": "pants" },
	"jacket": { "look": "jacket" }, "backpack": { "look": "backpack" },
}
## Seconds since the last hit that staggered, how long that lasts, and which way it
## throws the upper body, as PlayerJoints.jolt but in the world.
var _reeling := 0.0
var _reel_time := 0.0
var _thrown := Vector3.ZERO
var _dying := -1.0
var _fall_from := 0.0
var _fall_turn := 0.0
## Which way the hips and chest face in the world, in radians, and how fast they
## turn. They are not wrapped, so that a turn never flips to the other way round.
var _hips := 0.0
var _hips_speed := 0.0
var _chest := 0.0
var _chest_speed := 0.0
var _turning := false
var _moving := Vector3.ZERO
var _fall_slope := 0.0
var _tree := AnimationTree.new()
var _joints := PlayerJoints.new()
var _trail := SwingTrail.new()
## The right hand, which moves with the bones.
var _hand := BoneAttachment3D.new()
var _support_hand := BoneAttachment3D.new()
var _treatment_arm := BoneAttachment3D.new()
var _treatments := {}
var _bandage_tail: MeshInstance3D
var _supplies := {}
var _morsels := {}
var _supply := ""
var _supply_point := -1.0
var _supply_before := -1.0
var _supply_shown := 0.0

@onready var _player: Node3D = get_parent()
@onready var _fingers := HandPoses.new($Model/Skeleton3D)


func _ready() -> void:
	$Model/Skeleton3D.add_child(_joints)
	_learn_holds()
	_dress()
	_hand.bone_name = "hand_R"
	$Model/Skeleton3D.add_child(_hand)
	_support_hand.bone_name = "hand_L"
	$Model/Skeleton3D.add_child(_support_hand)
	_treatment_arm.bone_name = "forearm_L"
	$Model/Skeleton3D.add_child(_treatment_arm)
	_bandage_tail = SupplyModels.bandage_tail()
	$Model/Skeleton3D.add_child(_bandage_tail)
	_joints.modification_processed.connect(_show_bandage_tail)
	_trail.tip = Node3D.new()
	_trail.tip.position = _tip_of("melee")
	_hand.add_child(_trail.tip)
	add_child(_trail)
	_hips = _player.global_rotation.y
	_chest = _hips
	_place()
	var root := AnimationNodeBlendTree.new()
	for hold: String in HOLDS:
		for gait: String in ["walk", "run", "run_aim"]:
			root.add_node(hold + gait, _ways(hold, gait))
		for mix: String in ["aiming", "running"]:
			var blend := AnimationNodeBlend2.new()
			blend.sync = true # so the feet keep step while one turns into the other
			root.add_node(hold + mix, blend)
		root.connect_node(hold + "aiming", 0, hold + "run")
		root.connect_node(hold + "aiming", 1, hold + "run_aim")
		root.connect_node(hold + "running", 0, hold + "walk")
		root.connect_node(hold + "running", 1, hold + "aiming")
	# What else can be held is laid over the body, one after the other.
	for grip: String in _grips:
		var laid := AnimationNodeBlend2.new()
		laid.sync = true
		laid.filter_enabled = true
		for bone: String in ARM_BONES + (UPPER_BONES if grip == "rifle" else []):
			laid.set_filter_path(NodePath("Skeleton3D:" + bone), true)
		root.add_node(grip, laid)
		if grip == "rifle":
			root.connect_node(grip, 1, "rifle_running")
			continue
		root.add_node("arms_" + grip, _arms(grip))
		root.connect_node(grip, 1, "arms_" + grip)
	# The legs alone, under all of that.
	root.add_node("crouch_ways", _ways("", "crouch_walk", "crouch_idle"))
	root.add_node("crouch", _laid_over(["hips"] + LEG_BONES))
	root.add_node("jump_clip", _clip("jump"))
	root.add_node("jump_seek", AnimationNodeTimeSeek.new())
	root.add_node("jump", _laid_over(LEG_BONES))
	root.add_node("pace", AnimationNodeTimeScale.new())
	# Laid over everything else. How far a reload or a swing is, is set anew for each frame.
	_reload_clip.animation = "reload_g19"
	root.add_node("reload_clip", _reload_clip)
	root.add_node("reload_seek", AnimationNodeTimeSeek.new())
	var reload := AnimationNodeBlend2.new()
	reload.filter_enabled = true
	for bone: String in ARM_BONES + UPPER_BONES:
		reload.set_filter_path(NodePath("Skeleton3D:" + bone), true)
	reload.set_filter_path(NodePath("Skeleton3D:slide"), true)
	root.add_node("reload", reload)
	root.add_node("swing_clip", _clip("melee_swing"))
	root.add_node("swing_seek", AnimationNodeTimeSeek.new())
	var swing := AnimationNodeBlend2.new()
	swing.filter_enabled = true
	for bone: String in ARM_BONES + UPPER_BONES:
		swing.set_filter_path(NodePath("Skeleton3D:" + bone), true)
	root.add_node("swing", swing)
	root.add_node("die", _clip("die"))
	root.add_node("die_seek", AnimationNodeTimeSeek.new())
	var state := AnimationNodeTransition.new()
	state.add_input("alive")
	state.add_input("dying")
	state.xfade_time = 0.1
	root.add_node("state", state)
	root.connect_node("rifle", 0, "running")
	root.connect_node("melee", 0, "rifle")
	root.connect_node("empty", 0, "melee")
	root.connect_node("crouch", 0, "empty")
	root.connect_node("crouch", 1, "crouch_ways")
	root.connect_node("pace", 0, "crouch")
	root.connect_node("jump_seek", 0, "jump_clip")
	root.connect_node("jump", 0, "pace")
	root.connect_node("jump", 1, "jump_seek")
	root.connect_node("swing_seek", 0, "swing_clip")
	root.connect_node("reload_seek", 0, "reload_clip")
	root.connect_node("reload", 0, "jump")
	root.connect_node("reload", 1, "reload_seek")
	root.connect_node("swing", 0, "reload")
	root.connect_node("swing", 1, "swing_seek")
	root.connect_node("state", 0, "swing")
	root.connect_node("die_seek", 0, "die")
	root.connect_node("state", 1, "die_seek")
	root.connect_node("output", 0, "state")
	_tree.tree_root = root
	_tree.anim_player = NodePath("../Model/AnimationPlayer")
	add_child(_tree)
	_tree.active = true
	# Nothing is played until a state is asked for.
	_tree.set("parameters/state/transition_request", "alive")


## Runs right after the player's own step, since parents go first.
func _physics_process(delta: float) -> void:
	if _dying >= 0.0:
		return
	var standing := velocity.length() < STANDING_SPEED
	var hurry := aiming or tracking or _swing >= 0.0
	# The aim as an angle within half a turn of the hips, so both go the short way.
	var aim := _hips + wrapf(_player.global_rotation.y - _hips, -PI, PI)
	if absf(aim - _hips) > PLANTED_TWIST:
		_turning = true
	elif absf(aim - _hips) < 0.03:
		_turning = false
	var hips_goal := aim if _turning or not standing else _hips
	var hips := _ease_turn(_hips, _hips_speed, hips_goal, HIPS_TURN_AIMING if hurry else HIPS_TURN, delta)
	_hips = hips.x
	_hips_speed = hips.y
	var chest := _ease_turn(_chest, _chest_speed, aim, CHEST_TURN_AIMING if hurry else CHEST_TURN, delta)
	_chest = clampf(chest.x, _hips - MAX_TWIST, _hips + MAX_TWIST)
	_chest_speed = chest.y
	_joints.twist = _chest - _hips
	_joints.standing = standing and _lift == 0.0
	_joints.pitch = pitch
	# Through the eyes, the arms would tip and the view would not.
	var lean := 0.0 if standing or aiming or first_person else clampf(_hips_speed * LEAN, -MAX_LEAN, MAX_LEAN)
	_joints.lean = lerpf(_joints.lean, lean, 1.0 - exp(-10.0 * delta))
	_place()


## Eases an angle towards `goal` without overshooting: a critically damped
## spring. Returns the new angle and its speed.
static func _ease_turn(angle: float, speed: float, goal: float, quickness: float, delta: float) -> Vector2:
	var off := angle - goal
	var push := (speed + quickness * off) * delta
	var fade := exp(-quickness * delta)
	return Vector2(goal + (off + push) * fade, (speed - quickness * push) * fade)


func _place() -> void:
	var jumped := global_position.distance_to(_player.global_position) > 1.0 + _lift
	global_position = _player.global_position + Vector3.UP * _lift
	rotation = Vector3(0, _hips, 0)
	if jumped:
		reset_physics_interpolation()


## The way the chest and gun point, level with the ground.
func facing() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _chest)


## Where the barrel of the gun in hand ends, as drawn.
func muzzle() -> Vector3:
	# At rest the arm hangs down, so the gun points at the ground with its top ahead.
	var gun := _mesh(WEAPONS.get(_weapon, "M1911"))
	var box := gun.mesh.get_aabb()
	var end := Vector3(box.get_center().x, box.position.y, box.position.z + BARREL_DOWN)
	var skeleton: Skeleton3D = $Model/Skeleton3D
	return _hand.global_transform * (skeleton.get_bone_global_rest(skeleton.find_bone("hand_R")).affine_inverse() * end)


func _process(delta: float) -> void:
	if _dying >= 0.0:
		_topple(delta)
		_joints.sights = sights_shown()
		# The arms fall with the body, and not with the view.
		_joints.with_view = float(first_person) * (1.0 - smoothstep(0.0, TOPPLE_START, _dying))
		_joints.look = _look_from_hips()
		return
	# Smoothed in the world and then seen from the hips, so that turning swings the
	# legs from one way of stepping to the next.
	_moving = _moving.lerp(velocity, 1.0 - exp(-STRIDE_SPEED * delta))
	var local := _moving.rotated(Vector3.UP, -_hips)
	var shown := Vector2(local.x, -local.z)
	_aim = lerpf(_aim, float(aiming), 1.0 - exp(-(RAISE_SPEED if aiming else LOWER_SPEED) * delta))
	var speed := shown.length()
	var way := shown.normalized() * minf(speed / FULL_WALK_SPEED, 1.0)
	var running := clampf(inverse_lerp(walk_speed, run_speed, speed), 0.0, 1.0)
	for hold: String in HOLDS:
		for gait: String in ["walk", "run", "run_aim"]:
			_tree.set("parameters/%s/blend_position" % (hold + gait), way)
		_tree.set("parameters/%saiming/blend_amount" % hold, _aim)
		_tree.set("parameters/%srunning/blend_amount" % hold, running)
	var raised: Vector3 = RAISED.gun
	var with_left := 1.0
	for grip: String in _grips:
		_grips[grip] = move_toward(_grips[grip], float(grip == _grip), delta / GRIP_TIME)
		_tree.set("parameters/%s/blend_amount" % grip, _grips[grip])
		if grip != "rifle":
			_tree.set("parameters/arms_%s/blend_position" % grip, way.length() + running)
		raised = raised.lerp(RAISED[grip], _grips[grip])
		with_left = lerpf(with_left, float(grip == "rifle"), _grips[grip])
	_show_stance(way)
	_show_reload(delta)
	_show_sights()
	_joints.reloading = smoothstep(0.0, 1.0, _reload_shown)
	# Only compensate for the low carry while that pose is actually playing.
	var low_carry := running * (1.0 - _aim) * (1.0 - _joints.reloading)
	raised.y += lerpf(0.065, 0.093, _grips.rifle) * low_carry * with_left
	_joints.with_view = float(first_person)
	_joints.look = _look_from_hips()
	_joints.on_gun = _on_gun.gun.interpolate_with(_on_gun.rifle, _grips.rifle)
	_joints.gripping = with_left * (1.0 - _joints.reloading)
	raised.y += lerpf(_tossed_before, _tossed, Engine.get_physics_interpolation_fraction())
	_joints.raised_right = raised
	_joints.raised_left = raised * maxf(with_left, _reload_shown)
	# A gun carried at the chest drifts about slowly, out of step with the legs.
	_joints.drift = low_carry * float(_grip in ["gun", "rifle"])
	_carry(delta)
	_show_stagger(delta)
	_show_swing()
	_show_supply(delta)
	_show_fingers(delta)
	_tree.set("parameters/pace/scale", maxf(speed / lerpf(lerpf(WALK_LENGTH, RUN_LENGTH, running), CROUCH_LENGTH, _joints.lowered), 0.5))


## Throws the hands back, by the gun's vertical recoil. Player moves the aim itself. A braced
## stock absorbs more of the impulse than a pistol.
func fired(recoil: float) -> void:
	if first_person and _grip in ["gun", "rifle"]:
		_draw = 0.0
		_since_shot = 0.0
		_impulse = clampf(0.052 + recoil * 0.024, 0.06, 0.18) * (0.42 if _grip == "rifle" else 1.0)


## Let the arms lag acceleration and settle on a stop. At the sights, remove
## travel completely. A shot still drives the wrists back, then lifts the muzzle.
func _carry(delta: float) -> void:
	var rifle := _grip == "rifle"
	var rate := 7.0 if rifle else 10.0
	# Measured from the view, or looking around on the move would throw the gun aside too.
	_seen_velocity = _seen_velocity.lerp(velocity.rotated(Vector3.UP, -_player.global_rotation.y), 1.0 - exp(-STRIDE_SPEED * delta))
	_carried_velocity = _carried_velocity.lerp(_seen_velocity, 1.0 - exp(-rate * delta))
	_joints.carry = Vector3.ZERO
	_joints.kick = 0.0
	_joints.cant = 0.0
	if not first_person or not (rifle or _grip == "gun"):
		_impulse = 0.0
		_draw = 0.0
		return
	var lag := (_carried_velocity - _seen_velocity).limit_length(3.0)
	var loose := (1.0 - _joints.sights) * (1.0 - _reload_shown)
	_joints.carry = Vector3(lag.x, -lag.length() * 0.65, lag.z) * 0.006 * loose
	_joints.cant = -lag.x * 0.019 * loose
	# Bring a newly equipped gun up from below the frame while the hands
	# change grips. The stock takes a little longer to find the shoulder.
	if _draw > 0.0:
		var away := smoothstep(0.18, 1.0, _draw) * loose
		var settle := sin(PI * clampf(_draw / 0.34, 0.0, 1.0)) * loose
		_joints.carry += Vector3(0.04, -0.27, 0.04) * away
		_joints.kick = -0.36 * away + 0.018 * settle
		_joints.cant -= 0.22 * away
		_draw = maxf(0.0, _draw - delta / (0.32 if rifle else 0.26))
	if _impulse > 0.0:
		_since_shot += delta
		var t := _since_shot
		# A damped arc passes just below neutral before the grip settles.
		var lift := 2.3 * exp(-16.5 * t) * sin(24.0 * t)
		var back := t * 34.0 * exp(1.0 - t * 34.0)
		var strength := _impulse * (1.0 - 0.42 * _joints.sights)
		_joints.kick = strength * lift
		_joints.cant -= strength * lift * 0.22
		_joints.carry += Vector3(0.024 * lift, 0.070 * lift, 0.26 * back) * strength
		if t >= 0.4:
			_impulse = 0.0


## Shows the feet this high off the ground, in meters, and the body this far down in a
## crouch, from 0 to 1. Called each physics step.
func stand_at(lift: float, lowered: float) -> void:
	var delta := get_physics_process_delta_time()
	_lift_before = _lift
	_lift = lift
	_lowered_before = _lowered
	_lowered = lowered
	var speed := (_lift - _lift_before) / delta
	_toss_speed -= (speed - _lift_speed) * JUMP_THROW
	_lift_speed = speed
	_toss_speed -= (JUMP_SETTLE * JUMP_SETTLE * _tossed + 2.0 * JUMP_SETTLE * _toss_speed) * delta
	_tossed_before = _tossed
	_tossed += _toss_speed * delta


## How high the eyes are above the ground in the frame being drawn.
func eye_height() -> float:
	var part := Engine.get_physics_interpolation_fraction()
	return Player.eyes_over(lerpf(_lift_before, _lift, part), lerpf(_lowered_before, _lowered, part))


func _show_stance(way: Vector2) -> void:
	var part := Engine.get_physics_interpolation_fraction()
	var lift := lerpf(_lift_before, _lift, part)
	_joints.lowered = lerpf(_lowered_before, _lowered, part)
	_joints.on_ground = lift == 0.0
	_tree.set("parameters/crouch_ways/blend_position", way)
	_tree.set("parameters/crouch/blend_amount", _joints.lowered)
	# The first half of the clip goes up and the second comes down, so nobody has to
	# tell the time. The feet are where the ground is at both ends.
	var high := clampf(lift / Player.JUMP_HEIGHT, 0.0, 1.0)
	_tree.set("parameters/jump_seek/seek_request", high / 2.0 if _lift_speed > 0.0 else 1.0 - high / 2.0)
	_tree.set("parameters/jump/blend_amount", smoothstep(0.0, JUMP_IN, lift))


## Shows a swing at this point: 0 to 1 winding up, to 2 striking, to 3 recovering,
## and below 0 none. Called each physics step.
func swing_at(point: float) -> void:
	_swing_before = _swing if _swing >= 0.0 and point > _swing else point
	_swing = point


## Shows a reload of the gun in hand at this point, from 0 to 1, and below 0 none. Called
## each physics step.
func reload_at(point: float) -> void:
	_reload_before = _reload if _reload >= 0.0 and point > _reload else point
	_reload = point
	if point >= 0.0 and PlayerJoints.MAGAZINE_HELD.has(_grip):
		_reload_grip = _grip


func _show_reload(delta: float) -> void:
	var reloading := _reload >= 0.0 and _grip == _reload_grip
	_reload_shown = move_toward(_reload_shown, float(reloading), delta / RELOAD_FADE)
	_tree.set("parameters/reload/blend_amount", smoothstep(0.0, 1.0, _reload_shown))
	if not reloading:
		_reload_point = -1.0
		_joints.magazine_out = 0.0
		return
	var point := lerpf(_reload_before, _reload, Engine.get_physics_interpolation_fraction())
	_reload_point = point
	_tree.set("parameters/reload_seek/seek_request", point)
	_joints.magazine_out = smoothstep(0.0, PlayerJoints.MAGAZINE_PASSES, point - PlayerJoints.MAGAZINE_TAKEN) \
		* (1.0 - smoothstep(-PlayerJoints.MAGAZINE_PASSES, 0.0, point - PlayerJoints.MAGAZINE_IN))
	_joints.magazine_held = PlayerJoints.MAGAZINE_HELD[_grip]


## Shows the sights of the gun in hand this far up to the eye, from 0 to 1, and
## swaying this far, as Player.sway. Called each physics step.
func sights_at(point: float, sway: Vector2) -> void:
	_sway_before = _sway
	_sway = sway
	_sights_before = _sights
	_sights = point


## How far up they are in the frame being drawn. It eases in and out.
func sights_shown() -> float:
	if _dying >= 0.0:
		return smoothstep(0.0, 1.0, _sights) * (1.0 - smoothstep(0.0, TOPPLE_START, _dying))
	return smoothstep(0.0, 1.0, lerpf(_sights_before, _sights, Engine.get_physics_interpolation_fraction()))


func _show_sights() -> void:
	_joints.sights = sights_shown() if first_person and Sights.PLACES.has(_weapon) else 0.0
	if _joints.sights > 0.0:
		# Turned about the eye, so that the sights stay in line with each other.
		var sway := _sway_before.lerp(_sway, Engine.get_physics_interpolation_fraction())
		_joints.sighted = Transform3D(Basis.from_euler(Vector3(sway.y, sway.x, 0.0)), Vector3.ZERO) * Sights.wrist(_weapon)


## Which way the camera looks in the frame being drawn, round and up, from where the hips
## are drawn. The chest turns after it, and would leave the arms at the side of the screen.
func _look_from_hips() -> Vector2:
	# Nobody else says how far up they look, as in CameraRig.
	var looking: Vector2 = _player.look if _player is Player else Vector2(_player.get_global_transform_interpolated().basis.get_euler().y, 0.0)
	return Vector2(wrapf(looking.x - get_global_transform_interpolated().basis.get_euler().y, -PI, PI), looking.y)


## Reads how the clips hold each gun, for PlayerJoints. A reload starts from standing still.
func _learn_holds() -> void:
	var skeleton: Skeleton3D = $Model/Skeleton3D
	for grip: String in _on_gun:
		var hands: Array[Transform3D] = []
		for side: String in ["R", "L"]:
			var at := Transform3D.IDENTITY
			for bone: String in ["upper_arm_", "forearm_", "hand_"]:
				at *= _posed(skeleton, "reload_" + STAND_INS[grip], bone + side)
			hands.append(at.orthonormalized())
		_on_gun[grip] = hands[0].affine_inverse() * hands[1]
	_joints.hips_still = _posed(skeleton, "idle", "hips")


## Where a bone is at the start of a clip, from its parent.
func _posed(skeleton: Skeleton3D, clip: String, bone: String) -> Transform3D:
	var animation: Animation = $Model/AnimationPlayer.get_animation(clip)
	var at := skeleton.get_bone_rest(skeleton.find_bone(bone))
	for track in animation.get_track_count():
		if animation.track_get_path(track) != NodePath("Skeleton3D:" + bone):
			continue
		if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			at.basis = Basis(animation.rotation_track_interpolate(track, 0.0))
		elif animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
			at.origin = animation.position_track_interpolate(track, 0.0)
	return at


## Closes the hands around what they hold.
func _show_fingers(delta: float) -> void:
	var right := _grip
	var left: String = _grip if _grip in ["gun", "rifle"] else "empty"
	if not _supply.is_empty():
		right = SupplyMotion.right_grip(_supply, _joints.supply_point)
		left = SupplyMotion.support_grip(_supply, _joints.supply_point)
	if _reload_point >= 0.0:
		# Open on approach and peel away before returning to the grip.
		if _reload_point < 0.085:
			left = "empty"
		elif _reload_point < PlayerJoints.MAGAZINE_IN + 0.025:
			left = "magazine"
		elif _reload_point < PlayerJoints.RACK_START - 0.05:
			left = "empty"
		elif _reload_point < PlayerJoints.RACK_RELEASE:
			left = "rack"
		elif _reload_point < 0.915:
			left = "empty"
	_fingers.close(right, left, delta, _reload_point >= 0.0 and _reload_point < 0.92)


## Throws the upper body the way a hit pushes, for some seconds. It works whatever
## is in hand and whatever the legs do, so it is no clip.
func stagger(seconds: float, push: Vector3) -> void:
	_reeling = 0.0
	_reel_time = seconds
	_thrown = Vector3.UP.cross(push.normalized()) * minf(JOLT + JOLT_PER_SECOND * seconds, MAX_JOLT)


## How far the head rolls with a swing, in radians.
func swing_roll() -> float:
	return EyeSwing.roll_at(_joints.swing_point) if _swing >= 0.0 else 0.0


## How the upper body is thrown now: the axis it bends around, as long as the angle in
## radians, in the world.
func thrown() -> Vector3:
	return _joints.jolt.rotated(Vector3.UP, _hips)


func _show_stagger(delta: float) -> void:
	if _reeling >= _reel_time:
		_joints.jolt = Vector3.ZERO
		return
	_reeling += delta
	var strength := smoothstep(0.0, JOLT_RISE, _reeling) * (1.0 - smoothstep(0.35, 1.0, _reeling / _reel_time))
	_joints.jolt = (_thrown * strength).rotated(Vector3.UP, -_hips)


func _show_swing() -> void:
	_trail.striking = _swing > 1.0 and _swing < 2.0
	if _swing < 0.0:
		_tree.set("parameters/swing/blend_amount", 0.0)
		_joints.swinging = 0.0
		return
	var point := lerpf(_swing_before, _swing, Engine.get_physics_interpolation_fraction())
	_tree.set("parameters/swing_seek/seek_request", point)
	_joints.swing_point = point
	_joints.swinging = smoothstep(0.0, SWING_IN, point) * (1.0 - smoothstep(2.0 + SWING_OUT, 3.0, point))
	_tree.set("parameters/swing/blend_amount", _joints.swinging)


## Shows an item in the player's hand, and holds the arms to suit it. Null is
## empty hands.
func hold(item: Item) -> void:
	hold_kind(kind_of(item), weapon_of(item))


static func kind_of(item: Item) -> String:
	if item is Gun:
		return "rifle" if item.type == "rifle" else "gun"
	if item is MeleeWeapon:
		return "knife" if item.damage_type == "sharp" else "melee"
	if item is Consumable and item.id in SupplyModels.IDS:
		return "supply"
	return "empty"


## Which of WEAPONS shows an item, or nothing if none does.
static func weapon_of(item: Item) -> String:
	return item.id if item and (WEAPONS.has(item.id) or item.id in SupplyModels.IDS) else STAND_INS.get(kind_of(item), "")


## The same by what kind of thing it is, "gun", "rifle", "melee" (as the hammer is held),
## "knife" or "empty", and by its id in WEAPONS.
func hold_kind(kind: String, weapon := "") -> void:
	# Supplies use the empty-arm clips underneath their two wrist paths.
	var supply := weapon if kind == "supply" and weapon in SupplyModels.IDS else ""
	if supply != _supply:
		_hold_supply(supply)
	_grip = "melee" if kind == "knife" else "empty" if kind == "supply" else kind
	var next: String = weapon if WEAPONS.has(weapon) and kind != "supply" else STAND_INS.get(kind, "")
	if next != _weapon:
		# A holstered gun can be partway through its slide travel. Never
		# blend that pose into the next gun, even for the same grip.
		_reload_shown = 0.0
		if Sights.PLACES.has(next):
			_reload_clip.animation = "reload_" + next
		_draw = float(first_person and Sights.PLACES.has(next))
		_impulse = 0.0
	_weapon = next
	for id: String in WEAPONS:
		_mesh(WEAPONS[id]).visible = id == _weapon
	if TIPS.has(kind):
		_joints.swing_kind = kind
	if _trail.tip and TIPS.has(kind):
		_trail.tip.position = _tip_of(kind)


## Build each prop only the first time this player holds one.
func _hold_supply(id: String) -> void:
	if _supplies.has(_supply):
		_supplies[_supply].hide()
	if _morsels.has(_supply):
		_morsels[_supply].hide()
	if _treatments.has(_supply):
		_treatments[_supply].hide()
	_bandage_tail.hide()
	_supply = id
	_supply_point = -1.0
	_supply_before = -1.0
	_supply_shown = 0.0
	_joints.supply_weight = 0.0
	_joints.supply_id = id
	if id.is_empty():
		return
	if not _supplies.has(id):
		var prop := SupplyModels.make(id)
		_hand.add_child(prop)
		prop.transform = SupplyModels.grip_transform(id)
		_supplies[id] = prop
		if SupplyMotion.medical(id):
			var applied := SupplyModels.treatment(id)
			_treatment_arm.add_child(applied)
			_treatments[id] = applied
		if SupplyModels.has_morsel(id):
			var morsel := SupplyModels.morsel(id)
			_support_hand.add_child(morsel)
			morsel.transform = SupplyModels.support_transform(id)
			morsel.hide()
			_morsels[id] = morsel
	_supplies[id].show()
	SupplyModels.animate(_supplies[id], id, -1.0)


func supply_at(point: float) -> void:
	_supply_before = _supply_point if _supply_point >= 0.0 and point > _supply_point else point
	_supply_point = point


func _show_supply(delta: float) -> void:
	if _supply.is_empty():
		_joints.supply_weight = 0.0
		return
	_supply_shown = move_toward(_supply_shown, 1.0, delta / GRIP_TIME)
	_joints.supply_weight = smoothstep(0.0, 1.0, _supply_shown)
	var point := lerpf(_supply_before, _supply_point, Engine.get_physics_interpolation_fraction())
	_joints.supply_point = point
	SupplyModels.animate(_supplies[_supply], _supply, point)
	if _treatments.has(_supply):
		SupplyModels.animate_treatment(_treatments[_supply], _supply, point)
	if _morsels.has(_supply):
		_morsels[_supply].visible = SupplyMotion.food_visible(_supply, point)
		if _supply in SupplyModels.FOOD_TINS:
			_morsels[_supply].get_node("Food").visible = SupplyMotion.spoon_loaded(point)


## The loose cloth spans the actual roll and the outside of the posed arm.
## Read the bones while the modifier's final transforms are still active.
func _show_bandage_tail() -> void:
	var point := _joints.supply_point
	if _supply != "bandages" or point < .42 or point > .79:
		_bandage_tail.hide()
		return
	var skeleton: Skeleton3D = $Model/Skeleton3D
	var fore := skeleton.get_bone_global_pose(skeleton.find_bone("forearm_L"))
	var hand := skeleton.get_bone_global_pose(skeleton.find_bone("hand_R"))
	var roll: Vector3 = hand * SupplyModels.grip_transform(_supply) * Vector3(0,.021,0)
	var arm := fore * Vector3(0,-.169,-.003)
	var radial := (roll - arm).slide(fore.basis.y.normalized()).normalized()
	var end := arm + radial * .041
	var start := roll + roll.direction_to(end) * .029 * SupplyModels.SCALE
	var line := end - start
	if line.length() < .008 or line.dot(end - roll) < 0.0:
		_bandage_tail.hide()
		return
	var y := line.normalized()
	var x := fore.basis.y.slide(y).normalized()
	var z := x.cross(y).normalized()
	if x.length() < .9:
		_bandage_tail.hide()
		return
	_bandage_tail.transform = Transform3D(Basis(x, y * line.length(), z), (start + end) * .5)
	_bandage_tail.show()


static func _tip_of(kind: String) -> Vector3:
	return FIST + TIPS[kind]


## Dresses the body: for each slot with something in it, { "look": which garment (see
## LOOKS), "tint": Color }. Slots left out are bare, down to the underwear.
func wear(outfit: Dictionary) -> void:
	if outfit == _outfit:
		return
	_outfit = outfit.duplicate(true)
	_dress()


func set_body(id: String) -> void:
	body = id
	var settings := ConfigFile.new()
	settings.load(TouchControls.SETTINGS) # keeps whatever else is in it
	settings.set_value("player", "body", id)
	settings.save(TouchControls.SETTINGS)
	_dress()


static func _saved_body() -> String:
	var settings := ConfigFile.new()
	settings.load(TouchControls.SETTINGS)
	var id: Variant = settings.get_value("player", "body", "man")
	return id if id is String and BODIES.has(id) else "man"


## Turns the model of another player into one of BODIES.
func show_as(id: String) -> void:
	if id != shown_body:
		shown_body = id
		_dress()


func _dress() -> void:
	var who := shown_body if BODIES.has(shown_body) else body
	for id: String in BODIES:
		_mesh(BODIES[id].mesh).visible = id == who
	for slot: String in LOOKS:
		var worn: Dictionary = _outfit.get(slot, {})
		var look: String = worn.get("look", "")
		if not worn.is_empty() and not LOOKS[slot].has(look):
			look = LOOKS[slot].keys()[0]
		for id: String in LOOKS[slot]:
			var mesh := _mesh(LOOKS[slot][id])
			# A jacket hides what is under it, so there is no need to draw both.
			mesh.visible = id == look and not (slot == "shirt" and _outfit.has("jacket"))
			if mesh.visible:
				if mesh.get_surface_override_material(0) == null:
					# Its own, or everyone would wear the color of whoever dressed last.
					mesh.set_surface_override_material(0, mesh.get_active_material(0).duplicate())
				var cloth: StandardMaterial3D = mesh.get_surface_override_material(0)
				cloth.albedo_color = worn.get("tint", Color.WHITE)
	_mesh("Boots").visible = _outfit.has("pants")


## Whether the body shows in blue through what is in front of it, so that the player finds
## it again from above. Through their own eyes, a zombie or a dashboard before the arms
## would turn them blue.
func _glow_through(on: bool) -> void:
	for mesh: Node in $Model/Skeleton3D.get_children():
		if not mesh is MeshInstance3D:
			continue
		if mesh.get_surface_override_material(0) == null:
			mesh.set_surface_override_material(0, mesh.get_active_material(0).duplicate())
		mesh.get_surface_override_material(0).stencil_mode = BaseMaterial3D.STENCIL_MODE_XRAY if on else BaseMaterial3D.STENCIL_MODE_DISABLED


func _mesh(part: String) -> MeshInstance3D:
	return $Model/Skeleton3D.get_node(part)


## Plays the death. The body ends up face down, `turn` radians round from where
## the hips faced, on ground that rises by `slope` radians that way.
func die(turn: float, slope: float) -> void:
	_dying = 0.0
	if _lowered > 0.0:
		# Someone crouching is partly down already. This finds when the fall gets there,
		# the other way round from CameraRig, which eases down by smoothstep(0.3, 1.0).
		var down := Player.CROUCH_DROP * _lowered / (Player.EYE_HEIGHT - CameraRig.FALLEN_HEIGHT)
		fell_from = lerpf(0.3, 1.0, 0.5 - sin(asin(1.0 - 2.0 * down) / 3.0))
		_dying = fell_from * TOPPLE_END
		_tree.set("parameters/die_seek/seek_request", _dying)
	_lowered = 0.0
	_lowered_before = 0.0
	_joints.lowered = 0.0
	_joints.on_ground = true
	_joints.pitch = 0.0
	_trail.striking = false
	_joints.magazine_out = 0.0
	_fall_from = _hips
	_fall_turn = turn
	_joints.standing = false
	_joints.drift = 0.0
	_joints.carry = Vector3.ZERO
	_joints.kick = 0.0
	_joints.cant = 0.0
	_fall_slope = slope
	# From here on it is moved every drawn frame, so physics must not smooth it again.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_tree.set("parameters/state/transition_request", "dying")


## Turns the body to its place to fall while it buckles, and lays it along the
## slope as it goes down.
func _topple(delta: float) -> void:
	_dying += delta
	# Whoever dies in a jump still has to come down.
	_lift_speed -= Player.FALL * delta
	_lift = maxf(_lift + _lift_speed * delta, 0.0)
	_lift_before = _lift
	global_position.y = _player.global_position.y + _lift
	rotation.y = _fall_from + _fall_turn * smoothstep(0.0, TOPPLE_END, _dying)
	var straighten := 1.0 - exp(-12.0 * delta)
	_joints.twist = lerpf(_joints.twist, 0.0, straighten)
	_joints.lean = lerpf(_joints.lean, 0.0, straighten)
	_joints.jolt = _joints.jolt.lerp(Vector3.ZERO, straighten)
	rotation.x = _fall_slope * smoothstep(TOPPLE_START, TOPPLE_END, _dying)
	if _dying >= DYING_TIME:
		set_process(false)


## Standing in the middle, and one clip for each way around it.
func _ways(hold: String, gait: String, idle := "idle") -> AnimationNodeBlendSpace2D:
	var ways := AnimationNodeBlendSpace2D.new()
	ways.sync = true
	ways.add_blend_point(_clip(hold + idle), Vector2.ZERO, -1, "idle")
	for i in 8:
		var way := deg_to_rad(i * 45.0)
		var clip := "%s%s_%d" % [hold, gait, i * 45]
		ways.add_blend_point(_clip(clip), Vector2(sin(way), cos(way)), -1, clip)
	return ways


## Lays a clip over some of the bones.
func _laid_over(bones: Array) -> AnimationNodeBlend2:
	var laid := AnimationNodeBlend2.new()
	laid.sync = true
	laid.filter_enabled = true
	for bone: String in bones:
		laid.set_filter_path(NodePath("Skeleton3D:" + bone), true)
	return laid


## The arms alone, from standing (0) through walking (1) to running (2).
func _arms(grip: String) -> AnimationNodeBlendSpace1D:
	var space := AnimationNodeBlendSpace1D.new()
	space.sync = true
	space.min_space = 0.0
	space.max_space = 2.0
	for i in 3:
		var clip := "arms_%s_%s" % [grip, ["idle", "walk", "run"][i]]
		space.add_blend_point(_clip(clip), i, -1, clip)
	return space


func _clip(clip: String) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	return node
