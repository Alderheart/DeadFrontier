class_name PlayerModel
extends Node3D
## Animates the player's body: the aim stays ahead while the legs walk or run
## whichever way the player moves. The parent sets `velocity`.

## How far one loop of the walk carries the body, in meters. The feet are
## planted for 0.32 of the loop and pass over 0.8 m, drawn 1.1 times life size.
const WALK_LENGTH := 0.8 / 0.32 * 1.1
## The same for the run, whose feet are planted for 0.25 of it and pass over 0.96 m.
const RUN_LENGTH := 0.96 / 0.25 * 1.1
## At and above this speed the walk is played in full; below, it eases into standing.
const FULL_WALK_SPEED := 2.0
## How fast the legs follow a change of direction.
const TURN_SPEED := 14.0
## How fast the gun comes up to shoot while running, and goes back to the chest.
const RAISE_SPEED := 30.0
const LOWER_SPEED := 7.0
## The dying animation takes this long. In between these times it falls from the
## knees to the ground.
const DYING_TIME := 1.3
const TOPPLE_START := 0.6
const TOPPLE_END := 0.98

## In world space.
var velocity := Vector3.ZERO
## Between these speeds the walk turns into the run. The parent sets both.
var walk_speed := 1.0
var run_speed := 2.0
## True while shooting, which brings the gun up on the run.
var aiming := false
var _shown := Vector2.ZERO
var _aim := 0.0
var _dying := -1.0
var _fall_turn := 0.0
var _fall_slope := 0.0
var _tree := AnimationTree.new()

@onready var _gun: MeshInstance3D = $Model/Skeleton3D/Pistol


func _ready() -> void:
	var root := AnimationNodeBlendTree.new()
	for gait: String in ["walk", "run", "run_aim"]:
		root.add_node(gait, _ways(gait))
	for mix: String in ["aiming", "running"]:
		var blend := AnimationNodeBlend2.new()
		blend.sync = true # so the feet keep step while one turns into the other
		root.add_node(mix, blend)
	root.add_node("pace", AnimationNodeTimeScale.new())
	root.add_node("die", _clip("die"))
	var state := AnimationNodeTransition.new()
	state.add_input("alive")
	state.add_input("dying")
	state.xfade_time = 0.1
	root.add_node("state", state)
	root.connect_node("aiming", 0, "run")
	root.connect_node("aiming", 1, "run_aim")
	root.connect_node("running", 0, "walk")
	root.connect_node("running", 1, "aiming")
	root.connect_node("pace", 0, "running")
	root.connect_node("state", 0, "pace")
	root.connect_node("state", 1, "die")
	root.connect_node("output", 0, "state")
	_tree.tree_root = root
	_tree.anim_player = NodePath("../Model/AnimationPlayer")
	add_child(_tree)
	_tree.active = true
	# Nothing is played until a state is asked for.
	_tree.set("parameters/state/transition_request", "alive")


func _process(delta: float) -> void:
	if _dying >= 0.0:
		_topple(delta)
		return
	var local := velocity * global_basis.orthonormalized()
	_shown = _shown.lerp(Vector2(local.x, -local.z), 1.0 - exp(-TURN_SPEED * delta))
	_aim = lerpf(_aim, float(aiming), 1.0 - exp(-(RAISE_SPEED if aiming else LOWER_SPEED) * delta))
	var speed := _shown.length()
	var way := _shown.normalized() * minf(speed / FULL_WALK_SPEED, 1.0)
	var running := clampf(inverse_lerp(walk_speed, run_speed, speed), 0.0, 1.0)
	for gait: String in ["walk", "run", "run_aim"]:
		_tree.set("parameters/%s/blend_position" % gait, way)
	_tree.set("parameters/aiming/blend_amount", _aim)
	_tree.set("parameters/running/blend_amount", running)
	_tree.set("parameters/pace/scale", maxf(speed / lerpf(WALK_LENGTH, RUN_LENGTH, running), 0.5))


func show_gun(shown: bool) -> void:
	_gun.visible = shown


## Plays the death. The body ends up face down, `turn` radians round from where
## it faced, on ground that rises by `slope` radians that way.
func die(turn: float, slope: float) -> void:
	_dying = 0.0
	_fall_turn = turn
	_fall_slope = slope
	# From here on it is moved every drawn frame, so physics must not smooth it again.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_tree.set("parameters/state/transition_request", "dying")


## Turns the body to its place to fall while it buckles, and lays it along the
## slope as it goes down.
func _topple(delta: float) -> void:
	_dying += delta
	rotation.y = _fall_turn * smoothstep(0.0, TOPPLE_END, _dying)
	rotation.x = _fall_slope * smoothstep(TOPPLE_START, TOPPLE_END, _dying)
	if _dying >= DYING_TIME:
		set_process(false)


## Standing in the middle, and one clip for each way around it.
func _ways(gait: String) -> AnimationNodeBlendSpace2D:
	var ways := AnimationNodeBlendSpace2D.new()
	ways.sync = true
	ways.add_blend_point(_clip("idle"), Vector2.ZERO, -1, "idle")
	for i in 8:
		var way := deg_to_rad(i * 45.0)
		var clip := "%s_%d" % [gait, i * 45]
		ways.add_blend_point(_clip(clip), Vector2(sin(way), cos(way)), -1, clip)
	return ways


func _clip(clip: String) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	return node
