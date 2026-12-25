class_name ZombieModel
extends Node3D
## Animates a zombie's body. A VisibleOnScreenEnabler3D in the scene stops this
## while it is off screen, so a full map of zombies costs a phone little.

const WARDROBE := preload("res://zombies/wardrobe.gdshader")
const HEADWEAR: MeshLibrary = preload("res://zombies/headwear.res")
const STYLES := {
	Zombie.Kind.MALE: ["cap", "crop", "wisps", "beanie", "crest"],
	Zombie.Kind.FEMALE: ["loose", "cap", "ponytail", "bun", "beanie"],
	Zombie.Kind.FAT_MALE: ["wisps", "beanie", "crop", "cap", "crest"],
	Zombie.Kind.FAT_FEMALE: ["bun", "loose", "beanie", "crop", "cap"],
	Zombie.Kind.MUSCULAR_MALE: ["crest", "wisps", "cap", "crop", "beanie"],
	Zombie.Kind.MUSCULAR_FEMALE: ["ponytail", "beanie", "loose", "cap", "bun"],
	Zombie.Kind.CRAWLER: ["wisps", "crest", "beanie", "cap", "crop"],
}
## From low to high, four base-five digits select top, bottoms, shoes and hair.
const CHOICES := 5
const CLOTHES := CHOICES * CHOICES * CHOICES
const OUTFITS := CLOTHES * CHOICES
## The fifth digit selects a hair colour. Hats keep their own fabric colours.
const HAIR := {
	"Black": Color("382e27"), "Brown": Color("785438"), "Auburn": Color("a35131"),
	"Sandy": Color("c6a476"), "Grey": Color("c2bdb0"),
}
const DAMAGE: MeshLibrary = preload("res://zombies/injuries.res")
const UNDAMAGED_LOOKS := OUTFITS * CHOICES
## The highest digit selects a mesh. For crawlers the limb is a leg.
enum Injury { TORN, FLANK, THIGH, LOWER_RIGHT, LEFT, RIGHT }
const INJURIES := Injury.RIGHT + 1
const LOOKS := UNDAMAGED_LOOKS * INJURIES
const HATS := ["cap", "beanie"]
const BODIES := {
	Zombie.Kind.MALE: preload("res://zombies/zombie.glb"),
	Zombie.Kind.FEMALE: preload("res://zombies/zombie_female.glb"),
	Zombie.Kind.FAT_MALE: preload("res://zombies/zombie_fat.glb"),
	Zombie.Kind.FAT_FEMALE: preload("res://zombies/zombie_fat_female.glb"),
	Zombie.Kind.MUSCULAR_MALE: preload("res://zombies/zombie_muscular.glb"),
	Zombie.Kind.MUSCULAR_FEMALE: preload("res://zombies/zombie_muscular_female.glb"),
	Zombie.Kind.CRAWLER: preload("res://zombies/zombie_crawler.glb"),
}
## How tall each is drawn, next to the player.
const HEIGHTS := {
	Zombie.Kind.MALE: 1.0,
	Zombie.Kind.FEMALE: 0.94,
	Zombie.Kind.FAT_MALE: 1.0,
	Zombie.Kind.FAT_FEMALE: 0.94,
	Zombie.Kind.MUSCULAR_MALE: 1.08,
	Zombie.Kind.MUSCULAR_FEMALE: 1.0,
	Zombie.Kind.CRAWLER: 1.0,
}
## Parts of a wide body that are thicker than Ragdoll.PARTS has them, in meters.
const FAT := {"hips": 0.24, "chest": 0.21, "head": 0.11, "upper_arm_R": 0.075, "upper_arm_L": 0.075,
	"thigh_R": 0.11, "thigh_L": 0.11, "shin_R": 0.08, "shin_L": 0.08}
const MUSCULAR := {"hips": 0.13, "chest": 0.17, "head": 0.11, "upper_arm_R": 0.08, "upper_arm_L": 0.08,
	"forearm_R": 0.06, "forearm_L": 0.06, "thigh_R": 0.09, "thigh_L": 0.09, "shin_R": 0.07, "shin_L": 0.07}
## How far a crawler's joints go, as in Ragdoll.PARTS. It folds up further than the
## others, and one that dies outside its joints' limits is flung about by them.
const CRAWLING_JOINTS := {"chest": [25, 60, 30], "head": [-35, 75, 45], "upper_arm_R": [80, 110, 130], "upper_arm_L": [80, 110, 130],
	"forearm_R": [0, 145], "forearm_L": [0, 145], "thigh_R": [90, 90, 115], "thigh_L": [90, 90, 115], "shin_R": [-158, 0], "shin_L": [-158, 0]}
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
## What crawlers have instead of walking and running: a run on all fours, and a gallop.
const SCURRY := 0.72 / 0.28
const GALLOP := 0.80 / 0.20
const BLEND_TIME := 0.2
const ATTACK_BLEND := 0.1
## How much bigger people are drawn than they are modelled, as in zombie.tscn.
const SCALE := 1.21
## The head as a ball, in the model's own meters: its middle, seen from the head bone,
## and its radius. It leaves out loose hair and the neck.
const HEAD_MIDDLE := Vector3(0, 0.17, -0.01)
const HEAD_RADIUS := 0.16

## How thick its parts are where that differs from Ragdoll.PARTS, by bone.
var thickness := {}
## The same for its joints.
var joints := {}
## Reuse one material per combination and one texture per body in a crowd.
static var _materials := {}
static var _hair_materials := {}
var _player: AnimationPlayer
var _skeleton: Skeleton3D
var _head := -1
var _attack := "attack"
var _walk: String
var _walk_length: float
var _run: String
var _run_length: float


## Puts on a body, and the way it walks: an index into WALKS, which means nothing to a crawler.
func become(kind: Zombie.Kind, walk_index: int, outfit := 0) -> void:
	_put_on(kind, outfit)
	var crawls := kind == Zombie.Kind.CRAWLER
	var size: float = HEIGHTS[kind] * scale.x
	_walk = "scurry" if crawls else WALKS.keys()[walk_index]
	_walk_length = (SCURRY if crawls else WALKS[_walk]) * size
	_run = "gallop" if crawls else "run"
	_run_length = (GALLOP if crawls else RUN) * size
	_player.play("idle")
	# So that a crowd does not sway in step.
	# At once, as one that is never on screen, or is on a server, stays in this pose.
	_player.seek(randf() * _player.current_animation_length, true)


## Lies there as a corpse does, for good: with no animation left it costs next to nothing.
func lie_dead(kind: Zombie.Kind, clip: String, outfit := 0) -> void:
	_put_on(kind, outfit)
	_player.play(clip)
	_player.seek(0.0, true)
	_player.free()


static func damage_index(kind: Zombie.Kind, injury: int) -> int:
	return int(kind) * INJURIES + injury


func _put_on(kind: Zombie.Kind, outfit: int) -> void:
	var body: Node3D = BODIES[kind].instantiate()
	body.name = "Model"
	body.scale = Vector3.ONE * HEIGHTS[kind]
	add_child(body)
	thickness = BUILDS.get(kind, {})
	joints = CRAWLING_JOINTS if kind == Zombie.Kind.CRAWLER else {}
	_player = body.get_node("AnimationPlayer")
	_skeleton = body.get_node("Skeleton3D")
	_head = _skeleton.find_bone("head")
	var mesh: MeshInstance3D = _skeleton.get_node("Body")
	var key := Vector2i(kind, outfit % CLOTHES)
	if not _materials.has(key):
		var source := mesh.mesh.surface_get_material(0) as StandardMaterial3D
		var material := ShaderMaterial.new()
		material.shader = WARDROBE
		material.set_shader_parameter("clothes", source.albedo_texture)
		@warning_ignore("integer_division")
		var choices := Vector3(outfit % CHOICES, outfit / CHOICES % CHOICES, outfit / (CHOICES * CHOICES) % CHOICES)
		material.set_shader_parameter("choices", choices)
		_materials[key] = material
	mesh.material_override = _materials[key]
	@warning_ignore("integer_division")
	var injury := outfit / UNDAMAGED_LOOKS
	if kind != Zombie.Kind.CRAWLER and injury in [Injury.LOWER_RIGHT, Injury.RIGHT]:
		_attack = "attack_left"
	if injury > 0:
		mesh.mesh = DAMAGE.get_item_mesh(damage_index(kind, injury))

	@warning_ignore("integer_division")
	var style: String = STYLES[kind][outfit / CLOTHES % CHOICES]
	var attachment := BoneAttachment3D.new()
	attachment.name = "Headwear"
	attachment.bone_name = "head"
	_skeleton.add_child(attachment)
	var piece := MeshInstance3D.new()
	piece.name = "Style"
	piece.mesh = HEADWEAR.get_item_mesh(HEADWEAR.find_item_by_name(style))
	if style not in HATS:
		@warning_ignore("integer_division")
		var colour := outfit / OUTFITS % CHOICES
		if not _hair_materials.has(colour):
			var tint := piece.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
			tint.albedo_color = HAIR.values()[colour]
			_hair_materials[colour] = tint
		piece.material_override = _hair_materials[colour]
	attachment.add_child(piece)


## Where the middle of the head is right now, whatever the body is doing.
func head() -> Vector3:
	return _skeleton.global_transform * (_skeleton.get_bone_global_pose(_head) * HEAD_MIDDLE)


func head_radius() -> float:
	return HEAD_RADIUS * _skeleton.global_basis.get_scale().y


func idle() -> void:
	_play("idle", 1.0)


func walk(speed: float) -> void:
	_play(_walk, speed / _walk_length)


func run(speed: float) -> void:
	_play(_run, speed / _run_length)


## True while walking or running.
func is_moving() -> bool:
	return _player.assigned_animation in [_walk, _run]


## Shows one part of an attack, stretched to last some seconds: 0 winding up,
## 1 striking and 2 recovering. The clip has one second for each.
func attack(part: int, seconds: float) -> void:
	if part == 0:
		_player.stop(true)
		_player.play(_attack, ATTACK_BLEND)
	elif _player.assigned_animation != _attack:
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
