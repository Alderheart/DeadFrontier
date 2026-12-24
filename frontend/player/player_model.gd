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
## The middle of each gun's magazine from the right wrist, as make_characters.gd draws it,
## and how many times larger the gun is that PlayerJoints.MAGAZINE_HELD is right for.
const MAGAZINE_MIDDLES := {"gun": Vector3(0, -0.078, 0.012), "rifle": Vector3(0, -0.154, -0.015)}
const MAGAZINE_SCALES := {"gun": 1.0, "rifle": HELD_SCALE}
## What the streak of a swing follows, from the right wrist: the middle of the hammer's
## head and of the knife's blade, as make_characters.gd draws them.
const TIPS := {"melee": Vector3(0, -0.045, -0.265), "knife": Vector3(0, -0.045, -0.13)}
## The clips that move the whole body hold a pistol. Those that start with "rifle_"
## are the upper body alone, for each of the same ways of moving.
const HOLDS := ["", "rifle_"]
## The pistol model is drawn at the size of an M1911, in meters.
const PISTOL_LENGTH := 0.216
## How many times larger than life everything is held, or it is hard to make out from
## the camera's height.
const HELD_SCALE := 1.25
## The middle of the fist from the right wrist, which the hammer and knife go through.
const FIST := Vector3(0, -0.045, 0)
## The barrel is this far below the top of a gun's model, in meters.
const BARREL_DOWN := 0.03
## How far the arms move in first person, or what is in hand would be below the screen
## or behind the hotbar. The left arm stays down unless it holds the gun too.
const RAISED := {
	"gun": Vector3(0.09, 0.15, -0.02), "rifle": Vector3(0.05, 0.08, -0.02),
	"melee": Vector3(0.02, 0.29, -0.2), "empty": Vector3.ZERO,
}
## The same while a magazine is changed, which has to be seen, and then while the left arm
## reaches over the gun, which would fill the screen as high as that.
const RAISED_RELOADING := {"gun": Vector3(-0.03, 0.20, -0.20), "rifle": Vector3(0.0, 0.18, -0.16)}
const RAISED_RACKING := Vector3(0.04, 0.07, -0.18)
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
## How far up the player looks then, in radians.
var pitch := 0.0
var _aim := 0.0
## What the arms are doing: "gun", "rifle", "melee" or "empty", and how far each of
## the others is blended in over the first.
var _grip := "gun"
## For each kind of thing, how many times as large as its model it is drawn.
var _sizes := {}
var _grips := {"rifle": 0.0, "melee": 0.0, "empty": 0.0}
## How far a swing is: the wind-up from 0 to 1, the strike from 1 to 2 and the
## recovery from 2 to 3. Below 0 there is none. It is set in physics steps and
## drawn between the last two.
var _swing := -1.0
var _swing_before := -1.0
## How far a reload is, from 0 to 1, or below 0 when there is none. Drawn as the swing is.
var _reload := -1.0
var _reload_before := -1.0
## The kind of gun that is or was last reloaded, and how far the arms are in it.
var _reload_grip := "gun"
var _reload_shown := 0.0
## How far the left hand has gone from the magazine to the top of the gun, and stays
## there while the reload fades out.
var _racking := 0.0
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

@onready var _player: Node3D = get_parent()
@onready var _pistol: MeshInstance3D = $Model/Skeleton3D/Pistol
@onready var _rifle: MeshInstance3D = $Model/Skeleton3D/Rifle
@onready var _hammer: MeshInstance3D = $Model/Skeleton3D/Hammer
@onready var _knife: MeshInstance3D = $Model/Skeleton3D/Knife
@onready var _held := {"gun": _pistol, "rifle": _rifle, "melee": _hammer, "knife": _knife}
@onready var _skins := {"gun": _pistol.skin, "rifle": _rifle.skin, "melee": _hammer.skin, "knife": _knife.skin}


func _ready() -> void:
	$Model/Skeleton3D.add_child(_joints)
	_dress()
	_hand.bone_name = "hand_R"
	$Model/Skeleton3D.add_child(_hand)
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
	root.add_node("pace", AnimationNodeTimeScale.new())
	# Laid over everything else. How far a reload or a swing is, is set anew for each frame.
	root.add_node("reload_gun", _clip("reload_gun"))
	root.add_node("reload_rifle", _clip("reload_rifle"))
	root.add_node("reload_kind", AnimationNodeBlend2.new())
	root.add_node("reload_seek", AnimationNodeTimeSeek.new())
	var reload := AnimationNodeBlend2.new()
	reload.filter_enabled = true
	for bone: String in ARM_BONES + UPPER_BONES:
		reload.set_filter_path(NodePath("Skeleton3D:" + bone), true)
	root.add_node("reload", reload)
	root.add_node("swing_clip", _clip("melee_swing"))
	root.add_node("swing_seek", AnimationNodeTimeSeek.new())
	var swing := AnimationNodeBlend2.new()
	swing.filter_enabled = true
	for bone: String in ARM_BONES + UPPER_BONES:
		swing.set_filter_path(NodePath("Skeleton3D:" + bone), true)
	root.add_node("swing", swing)
	root.add_node("die", _clip("die"))
	var state := AnimationNodeTransition.new()
	state.add_input("alive")
	state.add_input("dying")
	state.xfade_time = 0.1
	root.add_node("state", state)
	root.connect_node("rifle", 0, "running")
	root.connect_node("melee", 0, "rifle")
	root.connect_node("empty", 0, "melee")
	root.connect_node("pace", 0, "empty")
	root.connect_node("swing_seek", 0, "swing_clip")
	root.connect_node("reload_kind", 0, "reload_gun")
	root.connect_node("reload_kind", 1, "reload_rifle")
	root.connect_node("reload_seek", 0, "reload_kind")
	root.connect_node("reload", 0, "pace")
	root.connect_node("reload", 1, "reload_seek")
	root.connect_node("swing", 0, "reload")
	root.connect_node("swing", 1, "swing_seek")
	root.connect_node("state", 0, "swing")
	root.connect_node("state", 1, "die")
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
	_joints.standing = standing
	_joints.pitch = pitch
	var lean := 0.0 if standing or aiming else clampf(_hips_speed * LEAN, -MAX_LEAN, MAX_LEAN)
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
	var jumped := global_position.distance_to(_player.global_position) > 1.0
	global_position = _player.global_position
	rotation = Vector3(0, _hips, 0)
	if jumped:
		reset_physics_interpolation()


## The way the chest and gun point, level with the ground.
func facing() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _chest)


## Where the barrel of the gun in hand ends, as drawn.
func muzzle() -> Vector3:
	# At rest the arm hangs down, so the gun points at the ground with its top ahead.
	var gun := _rifle if _grip == "rifle" else _pistol
	var box := gun.mesh.get_aabb()
	var end := Vector3(box.get_center().x, box.position.y, box.position.z + BARREL_DOWN)
	var skeleton: Skeleton3D = $Model/Skeleton3D
	var from_hand := skeleton.get_bone_global_rest(skeleton.find_bone("hand_R")).affine_inverse() * end
	return _hand.global_transform * (from_hand * _sizes.get(_grip, 1.0))


func _process(delta: float) -> void:
	if _dying >= 0.0:
		_topple(delta)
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
	_show_reload(delta)
	if _reload >= 0.0:
		_racking = smoothstep(PlayerJoints.MAGAZINE_IN, PlayerJoints.MAGAZINE_IN + 0.1, _reload)
	raised = raised.lerp(RAISED_RELOADING[_reload_grip].lerp(RAISED_RACKING, _racking), _reload_shown)
	_joints.raised_right = raised
	_joints.raised_left = raised * maxf(with_left, _reload_shown)
	_joints.tucked = _grips.melee
	# A gun carried at the chest drifts about slowly, out of step with the legs.
	_joints.drift = running * (1.0 - _aim) * float(_grip in ["gun", "rifle"])
	_show_stagger(delta)
	_show_swing()
	_tree.set("parameters/pace/scale", maxf(speed / lerpf(WALK_LENGTH, RUN_LENGTH, running), 0.5))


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
		_joints.magazine_out = 0.0
		return
	var point := lerpf(_reload_before, _reload, Engine.get_physics_interpolation_fraction())
	_tree.set("parameters/reload_kind/blend_amount", float(_grip == "rifle"))
	_tree.set("parameters/reload_seek/seek_request", point)
	_joints.magazine_out = smoothstep(0.0, PlayerJoints.MAGAZINE_PASSES, point - PlayerJoints.MAGAZINE_TAKEN) \
		* (1.0 - smoothstep(-PlayerJoints.MAGAZINE_PASSES, 0.0, point - PlayerJoints.MAGAZINE_IN))
	# Large or small, it is in the middle of the fist.
	_joints.magazine_held = PlayerJoints.MAGAZINE_HELD[_grip] + MAGAZINE_MIDDLES[_grip] * (MAGAZINE_SCALES[_grip] - _sizes.get(_grip, 1.0))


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
	hold_kind(kind_of(item), size_of(item))


static func kind_of(item: Item) -> String:
	if item is Gun:
		return "rifle" if item.type == "rifle" else "gun"
	if item is MeleeWeapon:
		return "knife" if item.damage_type == "sharp" else "melee"
	return "empty"


## How many times as large as the model a pistol is drawn.
static func size_of(item: Item) -> float:
	return item.real_length() / PISTOL_LENGTH if item is Gun and item.type == "pistol" else 1.0


## The same by what kind of thing it is, "gun", "rifle", "melee" (the hammer),
## "knife" or "empty", and its size.
func hold_kind(kind: String, size := 1.0) -> void:
	# A knife is held as the hammer is.
	_grip = "melee" if kind == "knife" else kind
	for each: String in _held:
		_held[each].visible = each == kind
	if TIPS.has(kind):
		_joints.swing_kind = kind
	if _trail.tip and TIPS.has(kind):
		_trail.tip.position = _tip_of(kind)
	if _held.has(kind):
		_resize(kind, size * HELD_SCALE)


static func _tip_of(kind: String) -> Vector3:
	return FIST + (TIPS[kind] - FIST) * HELD_SCALE


## Draws what is in hand this many times as large as its model, around the hand that
## holds it. It moves with the bones, so its own transform does nothing, but the skin's
## does.
func _resize(kind: String, times: float) -> void:
	if is_equal_approx(times, _sizes.get(kind, 1.0)):
		return
	_sizes[kind] = times
	var middle := FIST if TIPS.has(kind) else Vector3.ZERO
	var larger := Transform3D(Basis.from_scale(Vector3.ONE * times), middle - middle * times)
	var skin: Skin = _skins[kind].duplicate()
	for i in skin.get_bind_count():
		skin.set_bind_pose(i, larger * skin.get_bind_pose(i))
	_held[kind].skin = skin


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


func _mesh(part: String) -> MeshInstance3D:
	return $Model/Skeleton3D.get_node(part)


## Plays the death. The body ends up face down, `turn` radians round from where
## the hips faced, on ground that rises by `slope` radians that way.
func die(turn: float, slope: float) -> void:
	_dying = 0.0
	_joints.pitch = 0.0
	_trail.striking = false
	_joints.magazine_out = 0.0
	_fall_from = _hips
	_fall_turn = turn
	_joints.standing = false
	_joints.drift = 0.0
	_fall_slope = slope
	# From here on it is moved every drawn frame, so physics must not smooth it again.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_tree.set("parameters/state/transition_request", "dying")


## Turns the body to its place to fall while it buckles, and lays it along the
## slope as it goes down.
func _topple(delta: float) -> void:
	_dying += delta
	rotation.y = _fall_from + _fall_turn * smoothstep(0.0, TOPPLE_END, _dying)
	var straighten := 1.0 - exp(-12.0 * delta)
	_joints.twist = lerpf(_joints.twist, 0.0, straighten)
	_joints.lean = lerpf(_joints.lean, 0.0, straighten)
	_joints.jolt = _joints.jolt.lerp(Vector3.ZERO, straighten)
	rotation.x = _fall_slope * smoothstep(TOPPLE_START, TOPPLE_END, _dying)
	if _dying >= DYING_TIME:
		set_process(false)


## Standing in the middle, and one clip for each way around it.
func _ways(hold: String, gait: String) -> AnimationNodeBlendSpace2D:
	var ways := AnimationNodeBlendSpace2D.new()
	ways.sync = true
	ways.add_blend_point(_clip(hold + "idle"), Vector2.ZERO, -1, "idle")
	for i in 8:
		var way := deg_to_rad(i * 45.0)
		var clip := "%s%s_%d" % [hold, gait, i * 45]
		ways.add_blend_point(_clip(clip), Vector2(sin(way), cos(way)), -1, clip)
	return ways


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
