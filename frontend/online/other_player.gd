class_name OtherPlayer
extends Node3D
## Another player, as their phone and the game server say they are. Shown a moment in the
## past, so that there is nearly always a next place to move them towards.

const MODEL := preload("res://player/player.glb")
## Seconds. Two messages late still goes unnoticed.
const DELAY := 0.15
## Someone this far from where they were has not walked there.
const JUMP := 4.0
const FRAMES_KEPT := 40
## Seconds that a dead player stays lying after leaving.
const LIES_FOR := 60.0

var id := 0
var model := PlayerModel.new()
## What the server said: [seconds on its clock, Wire.Pose], oldest first.
var _frames: Array[Array] = []
var _dead := false


func _init() -> void:
	var body := MODEL.instantiate()
	body.name = "Model"
	model.name = "Visual"
	model.top_level = true
	model.scale = Vector3.ONE * 1.21 # as in player.tscn
	model.shown_body = "man"
	model.add_child(body)
	add_child(model)


func _ready() -> void:
	add_to_group("other_players")


## How someone looks, for the others: the body, what is in hand and the clothes.
static func look_of(player: Player) -> Dictionary:
	var outfit := player.belongings.outfit()
	for slot: String in outfit:
		outfit[slot] = { "look": outfit[slot].look, "tint": outfit[slot].tint.to_html(false) }
	return { "body": PlayerModel.body, "hand": PlayerModel.kind_of(player.held), "size": PlayerModel.size_of(player.held), "outfit": outfit }


## Only what makes sense of a look that someone sent.
static func clean_look(sent: Variant) -> Dictionary:
	var look := { "body": "man", "hand": "empty", "size": 1.0, "outfit": {} }
	if not sent is Dictionary:
		return look
	if sent.get("body") is String and PlayerModel.BODIES.has(sent.body):
		look.body = sent.body
	if sent.get("hand") is String and sent.hand in ["gun", "rifle", "melee", "knife"]:
		look.hand = sent.hand
	if sent.get("size") is float:
		look.size = clampf(sent.size, 0.5, 2.0)
	if sent.get("outfit") is Dictionary:
		for slot: String in PlayerModel.LOOKS:
			var worn: Variant = sent.outfit.get(slot)
			if worn is Dictionary and worn.get("look") is String and worn.get("tint") is String:
				look.outfit[slot] = { "look": worn.look.left(40), "tint": Color.from_string(worn.tint, Color.WHITE).to_html(false) }
	return look


func use_look(sent: Variant) -> void:
	var look := clean_look(sent)
	model.show_as(look.body)
	model.hold_kind(look.hand, look.size)
	var outfit := {}
	for slot: String in look.outfit:
		outfit[slot] = { "look": look.outfit[slot].look, "tint": Color.html(look.outfit[slot].tint) }
	model.wear(outfit)


## Takes in where they were at a time on the server's clock.
func hear(time: float, pose: Wire.Pose) -> void:
	if not _frames.is_empty() and time <= _frames[-1][0]:
		return
	_frames.append([time, pose])
	if _frames.size() > FRAMES_KEPT:
		_frames.pop_front()


## Puts them where they were at a time on the server's clock, already less DELAY.
func show_at(time: float) -> void:
	if _frames.is_empty() or _dead:
		return
	while _frames.size() > 2 and _frames[1][0] <= time:
		_frames.pop_front()
	var before: Wire.Pose = _frames[0][1]
	var after: Wire.Pose = _frames[-1 if _frames.size() < 2 else 1][1]
	var apart: float = _frames[-1 if _frames.size() < 2 else 1][0] - _frames[0][0]
	var along := clampf((time - _frames[0][0]) / apart, 0.0, 1.0) if apart > 0.0 else 1.0
	var jumped := before.at.distance_to(after.at) > JUMP
	var spot := after.at if jumped else before.at.lerp(after.at, along)
	var far := global_position.distance_to(spot) > JUMP
	global_position = spot
	global_rotation.y = lerp_angle(before.turn, after.turn, along)
	if far:
		reset_physics_interpolation()
	# Past the last word from them, they stand still.
	model.velocity = (after.at - before.at) / apart if apart > 0.0 and along < 1.0 and not jumped else Vector3.ZERO
	model.velocity.y = 0.0
	model.aiming = after.has(Wire.Pose.AIMING)
	model.tracking = after.has(Wire.Pose.TRACKING)
	model.swing_at(lerpf(before.swing, after.swing, along) if before.swing >= 0.0 and after.swing > before.swing else after.swing)
	if before.has(Wire.Pose.DEAD) or (after.has(Wire.Pose.DEAD) and along >= 1.0):
		_dead = true
		model.die(0.0, 0.0)


## They are gone. A body stays for a while.
func leave() -> void:
	remove_from_group("other_players")
	if _dead:
		get_tree().create_timer(LIES_FOR, false).timeout.connect(queue_free)
	else:
		queue_free()
