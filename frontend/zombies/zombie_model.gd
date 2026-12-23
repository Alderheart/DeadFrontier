class_name ZombieModel
extends Node3D
## Animates a zombie's body. A VisibleOnScreenEnabler3D in the scene stops this
## while it is off screen, so a full map of zombies costs a phone little.

const BODIES := {
	Zombie.Kind.MALE: preload("res://zombies/zombie.glb"),
	Zombie.Kind.FEMALE: preload("res://zombies/zombie_female.glb"),
	Zombie.Kind.FAT_MALE: preload("res://zombies/zombie_fat.glb"),
	Zombie.Kind.FAT_FEMALE: preload("res://zombies/zombie_fat_female.glb"),
	Zombie.Kind.MUSCULAR_MALE: preload("res://zombies/zombie_muscular.glb"),
	Zombie.Kind.MUSCULAR_FEMALE: preload("res://zombies/zombie_muscular_female.glb"),
}
## How tall each is drawn, next to the player.
const HEIGHTS := {
	Zombie.Kind.MALE: 1.0,
	Zombie.Kind.FEMALE: 0.94,
	Zombie.Kind.FAT_MALE: 1.0,
	Zombie.Kind.FAT_FEMALE: 0.94,
	Zombie.Kind.MUSCULAR_MALE: 1.08,
	Zombie.Kind.MUSCULAR_FEMALE: 1.0,
}
## Parts of a wide body that are thicker than Ragdoll.PARTS has them, in meters.
const FAT := {"hips": 0.24, "chest": 0.21, "head": 0.11, "upper_arm_R": 0.075, "upper_arm_L": 0.075,
	"thigh_R": 0.11, "thigh_L": 0.11, "shin_R": 0.08, "shin_L": 0.08}
const MUSCULAR := {"hips": 0.13, "chest": 0.17, "head": 0.11, "upper_arm_R": 0.08, "upper_arm_L": 0.08,
	"forearm_R": 0.06, "forearm_L": 0.06, "thigh_R": 0.09, "thigh_L": 0.09, "shin_R": 0.07, "shin_L": 0.07}
## Which kinds have parts like that.
const BUILDS := {
	Zombie.Kind.FAT_MALE: FAT,
	Zombie.Kind.FAT_FEMALE: FAT,
	Zombie.Kind.MUSCULAR_MALE: MUSCULAR,
	Zombie.Kind.MUSCULAR_FEMALE: MUSCULAR,
}
## Each way of walking, and how far one loop of it carries the body, in the
## model's own meters: how far a planted foot passes, over the share of the loop
## it is planted for. The poses are in make_characters.gd.
const WALKS := {
	"walk_lurch": 0.70 / 0.52,
	"walk_stagger": 0.72 / 0.50,
	"walk_limp": 0.50 / 0.40,
}
## The same for running, which they all do alike.
const RUN := 0.96 / 0.25
const BLEND_TIME := 0.2
const ATTACK_BLEND := 0.1
## How much bigger people are drawn than they are modelled, as in zombie.tscn.
const SCALE := 1.21

## How thick its parts are where that differs from Ragdoll.PARTS, by bone.
var thickness := {}
var _player: AnimationPlayer
var _walk: String
var _walk_length: float
var _run_length: float


## Puts on a body, and the way it walks: an index into WALKS.
func become(kind: Zombie.Kind, walk_index: int) -> void:
	_put_on(kind)
	_walk = WALKS.keys()[walk_index]
	_walk_length = WALKS[_walk] * HEIGHTS[kind] * scale.x
	_run_length = RUN * HEIGHTS[kind] * scale.x
	_player.play("idle")
	# So that a crowd does not sway in step.
	_player.seek(randf() * _player.current_animation_length)


## Lies there as a corpse does, for good: with no animation left it costs next to nothing.
func lie_dead(kind: Zombie.Kind, clip: String) -> void:
	_put_on(kind)
	_player.play(clip)
	_player.seek(0.0, true)
	_player.free()


func _put_on(kind: Zombie.Kind) -> void:
	var body: Node3D = BODIES[kind].instantiate()
	body.name = "Model"
	body.scale = Vector3.ONE * HEIGHTS[kind]
	add_child(body)
	thickness = BUILDS.get(kind, {})
	_player = body.get_node("AnimationPlayer")


func idle() -> void:
	_play("idle", 1.0)


func walk(speed: float) -> void:
	_play(_walk, speed / _walk_length)


func run(speed: float) -> void:
	_play("run", speed / _run_length)


## True while walking or running.
func is_moving() -> bool:
	return _player.assigned_animation in [_walk, "run"]


## Shows one part of an attack, stretched to last some seconds: 0 winding up,
## 1 striking and 2 recovering. The clip has one second for each.
func attack(part: int, seconds: float) -> void:
	if part == 0:
		_player.stop(true)
		_player.play("attack", ATTACK_BLEND)
	elif _player.assigned_animation != "attack":
		return
	# Off screen the clip stands still, so it may have to catch up.
	_player.seek(part)
	_player.speed_scale = 1.0 / seconds


## Plays the reaction to a hit, stretched to last some seconds. A new hit starts it over.
func stagger(seconds: float) -> void:
	_player.stop(true)
	_player.play("hit", 0.05)
	_player.speed_scale = _player.current_animation_length / seconds


## Gets up off the ground, from where lie_dead() has it. Returns how long that takes.
func rise(clip: String) -> float:
	_player.stop(true)
	_player.play(clip)
	_player.speed_scale = 1.0
	# At once, or it would stand there for a frame.
	_player.seek(0.0, true)
	return _player.current_animation_length


func _play(clip: String, pace: float) -> void:
	if _player.assigned_animation != clip:
		_player.play(clip, BLEND_TIME)
	_player.speed_scale = pace
