class_name PlayerModel
extends Node3D
## Animates the player's body: the aim stays ahead while the legs walk whichever
## way the player moves. The parent sets `velocity`.

## How far one loop of the walk carries the body, in meters. The feet are
## planted for 0.32 of the loop and pass over 0.8 m, drawn 1.1 times life size.
const WALK_LENGTH := 0.8 / 0.32 * 1.1
## At and above this speed the walk is played in full; below, it eases into standing.
const FULL_WALK_SPEED := 2.0
## How fast the legs follow a change of direction.
const TURN_SPEED := 14.0

## In world space.
var velocity := Vector3.ZERO
var _shown := Vector2.ZERO
var _tree := AnimationTree.new()

@onready var _player: AnimationPlayer = $Model/AnimationPlayer
@onready var _gun: MeshInstance3D = $Model/Skeleton3D/Pistol


func _ready() -> void:
	# Standing in the middle, and a walk for each way around it.
	var ways := AnimationNodeBlendSpace2D.new()
	ways.sync = true
	ways.add_blend_point(_clip("idle"), Vector2.ZERO, -1, "idle")
	for i in 8:
		var way := deg_to_rad(i * 45.0)
		var clip := "walk_%d" % (i * 45)
		ways.add_blend_point(_clip(clip), Vector2(sin(way), cos(way)), -1, clip)
	var root := AnimationNodeBlendTree.new()
	root.add_node("ways", ways)
	root.add_node("pace", AnimationNodeTimeScale.new())
	root.connect_node("pace", 0, "ways")
	root.connect_node("output", 0, "pace")
	_tree.tree_root = root
	_tree.anim_player = NodePath("../Model/AnimationPlayer")
	add_child(_tree)
	_tree.active = true


func _process(delta: float) -> void:
	var local := velocity * global_basis.orthonormalized()
	_shown = _shown.lerp(Vector2(local.x, -local.z), 1.0 - exp(-TURN_SPEED * delta))
	var speed := _shown.length()
	_tree.set("parameters/ways/blend_position", _shown.normalized() * minf(speed / FULL_WALK_SPEED, 1.0))
	_tree.set("parameters/pace/scale", maxf(speed / WALK_LENGTH, 0.5))


func show_gun(shown: bool) -> void:
	_gun.visible = shown


## Drops the body on its back.
func fall() -> void:
	set_process(false)
	_tree.active = false
	_player.play("dead")
	rotation.x = PI / 2.0
	position.y = 0.2


func _clip(clip: String) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	return node
