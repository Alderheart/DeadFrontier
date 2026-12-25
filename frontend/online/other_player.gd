class_name OtherPlayer
extends Node3D
## Another player, as their phone and the game server say they are. Shown a moment in the
## past, so that there is nearly always a next place to move them towards.

const MODEL := preload("res://player/player.glb")
## Seconds. Two messages late still goes unnoticed.
const DELAY := 0.15
## Seconds that a dead player stays lying after leaving.
const LIES_FOR := 60.0
const NAMELESS := "A friend"

## Over the head, in meters.
const NAME_HEIGHT := 2.6

var id := 0
## The car they drive, or null.
var car: Vehicle
## True while they are watched through their own eyes. See FirstPerson.
var first_person := false:
	set(value):
		first_person = value
		model.first_person = value
		_label.visible = not value
## What to call them in a message.
var called := NAMELESS
var model := PlayerModel.new()
var _track := Track.new()
var _dead := false
var _flash := MuzzleFlash.new()
var _trails: Array[BulletTrail] = []
var _next_trail := 0
var _label := Label3D.new()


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
	# Read through roofs too, as it says where they are.
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 48
	_label.outline_size = 12
	_label.pixel_size = 0.009
	_label.position.y = NAME_HEIGHT
	add_child(_label)
	_flash.hide()
	add_child(_flash)
	for i in Player.TRAIL_COUNT:
		var trail := BulletTrail.new()
		trail.hide()
		_trails.append(trail)
		add_child(trail)


## How someone looks, for the others: the body, what is in hand and the clothes.
static func look_of(player: Player) -> Dictionary:
	var outfit := player.belongings.outfit()
	for slot: String in outfit:
		outfit[slot] = { "look": outfit[slot].look, "tint": outfit[slot].tint.to_html(false) }
	return { "name": PlayerName.get_own(), "body": PlayerModel.body, "hand": PlayerModel.kind_of(player.held), "weapon": PlayerModel.weapon_of(player.held), "outfit": outfit }


## Only what makes sense of a look that someone sent.
static func clean_look(sent: Variant) -> Dictionary:
	var look := { "name": "", "body": "man", "hand": "empty", "weapon": "", "outfit": {} }
	if not sent is Dictionary:
		return look
	look.name = PlayerName.clean(sent.get("name"))
	if sent.get("body") is String and PlayerModel.BODIES.has(sent.body):
		look.body = sent.body
	if sent.get("hand") is String and sent.hand in ["gun", "rifle", "melee", "knife"]:
		look.hand = sent.hand
	if sent.get("weapon") is String and PlayerModel.WEAPONS.has(sent.weapon):
		look.weapon = sent.weapon
	if sent.get("hand") is String and sent.hand == "supply" and sent.get("weapon") is String and sent.weapon in SupplyModels.IDS:
		look.hand = "supply"
		look.weapon = sent.weapon
	if sent.get("outfit") is Dictionary:
		for slot: String in PlayerModel.LOOKS:
			var worn: Variant = sent.outfit.get(slot)
			if worn is Dictionary and worn.get("look") is String and worn.get("tint") is String:
				look.outfit[slot] = { "look": worn.look.left(40), "tint": Color.from_string(worn.tint, Color.WHITE).to_html(false) }
	return look


func use_look(sent: Variant) -> void:
	var look := clean_look(sent)
	_label.text = look.name
	called = look.name if look.name else NAMELESS
	model.show_as(look.body)
	model.hold_kind(look.hand, look.weapon)
	var outfit := {}
	for slot: String in look.outfit:
		outfit[slot] = { "look": look.outfit[slot].look, "tint": Color.html(look.outfit[slot].tint) }
	model.wear(outfit)


## Takes in where they were at a time on the server's clock.
func hear(time: float, pose: Wire.Pose) -> void:
	_track.hear(time, pose)


## Puts them where they were at a time on the server's clock, already less DELAY.
func show_at(time: float) -> void:
	if _dead or not _track.seek(time):
		return
	_track.place(self)
	var before: Wire.Pose = _track.before
	var after: Wire.Pose = _track.after
	model.velocity = _track.velocity
	model.aiming = after.has(Wire.Pose.AIMING)
	model.tracking = after.has(Wire.Pose.TRACKING)
	model.swing_at(_between(before.swing, after.swing))
	model.reload_at(_between(before.reload, after.reload))
	model.supply_at(_between(before.supply, after.supply))
	model.stand_at(lerpf(before.lift, after.lift, _track.along), lerpf(before.lowered, after.lowered, _track.along))
	if _track.current().has(Wire.Pose.DEAD):
		_dead = true
		model.die(0.0, 0.0)


## How far a swing or a reload is by now, or below 0 for none.
func _between(before: float, after: float) -> float:
	return lerpf(before, after, _track.along) if before >= 0.0 and after > before else after


func is_alive() -> bool:
	return not _dead


## Shows a shot of theirs, from the barrel to where it went.
func show_shot(to: Vector3, power: float, reach: float) -> void:
	var from := global_position + Vector3.UP * Player.MUZZLE_HEIGHT
	var muzzle := model.muzzle() if first_person else from.move_toward(to, reach)
	model.fired(power) # how hard their gun recoils is not told, and this is close
	_flash.flash(muzzle, from.direction_to(to), power)
	_trails[_next_trail].fly(muzzle, to, power)
	_next_trail = (_next_trail + 1) % _trails.size()


## Shows a zombie hitting them.
func show_hit(seconds: float, push: Vector3) -> void:
	if not _dead:
		model.stagger(seconds, push)
	if visible and Blood.current:
		Blood.current.wounded(global_position, push)


## They are gone. A body stays for a while.
func leave() -> void:
	remove_from_group("other_players")
	_label.hide()
	if _dead:
		get_tree().create_timer(LIES_FOR, false).timeout.connect(queue_free)
	else:
		queue_free()
