class_name TouchControls
extends Control
## Controls for thumbs. The styles are for the view from above, and make no
## difference in first person. In all of them a floating stick at the bottom left moves the player. It starts where
## the thumb lands. Also decides between touch controls and
## keyboard and mouse.

signal touch_mode_changed(on: bool)
signal style_changed

## To add a style, add it here and handle what is new about it below.
## "taps": the other fingers shoot at the spot they touch, instead of using a
## second stick on the right half.
## "player_at": where the player is drawn, from 0 at the left edge to 1 at the right.
## "sprint_at": the middle of the sprint button, from the bottom right corner.
## "reload_at": the same for the reload button.
const STYLES := {
	"two_sticks": { "name": "Two sticks", "taps": false, "player_at": 0.5, "sprint_at": Vector2(-75, -258), "reload_at": Vector2(-75, -348) },
	"tap_to_shoot": { "name": "Tap to shoot", "taps": true, "player_at": 0.75, "sprint_at": Vector2(-75, -85), "reload_at": Vector2(-75, -175) },
}
const DEFAULT_STYLE := "two_sticks"
const SETTINGS := "user://settings.cfg"

## With taps, only a thumb landing this close to the bottom left corner, across and
## up, moves the player. The rest of the left half is for shooting. In the other
## style nothing else is there to touch, so the whole left half moves.
const MOVE_CORNER := Vector2(240, 240)
const REACH := 60.0
## The aim stick is bigger, as it has two tiers: aiming, then firing.
const AIM_REACH := 79.0
const DEAD_ZONE := 0.2
## A finger cannot be felt right up to the edge of the screen, so a full push of
## the aim stick ends at least this far from it.
const EDGE_ROOM := 8.0
const FIRE := preload("res://ui/field/fire.svg")
## Pixel scale of the held items.
const PIXEL := 2.0
## The middle of the fire button, from the bottom right corner, and how close to it a
## finger has to land.
const FIRE_AT := Vector2(-110, -120)
const FIRE_RADIUS := 56.0
## The middle of the button for the sights, which is left of the fire button. Only first
## person has it.
const AIM_AT := Vector2(-222, -85)
## The buttons to jump and to crouch, for first person too: above that one and beside it.
const JUMP_AT := Vector2(-214, -178)
const CROUCH_AT := Vector2(-308, -178)
## How solid a control looks while no thumb is on it.
const RESTING := 0.75

## A key of STYLES. Kept on this device. Change it with set_style().
static var style := _saved_style()

@onready var player: Player = owner.get_node("../Player")
@onready var gun_panel: GunPanel = $"../GunPanel"
@onready var sprint_button: SprintButton = $Sprint
@onready var reload_button: ReloadButton = $Reload
@onready var aim_button: AimButton = $Aim
@onready var jump_button: JumpButton = $Jump
@onready var crouch_button: CrouchButton = $Crouch

## Off while a menu is open, so thumbs can reach its buttons.
var enabled := true:
	set(value):
		enabled = value
		if is_node_ready():
			sprint_button.visible = value
			sprint_button.queue_redraw() # it may be the brake now, or no longer
			reload_button.visible = value and not player.driving
			_show_eye_buttons()
		_release_all()

## Seen through the player's eyes, a finger on the right turns the head, and a button
## fires instead of the aim stick, whichever style is picked. See FirstPerson.
var first_person := false:
	set(value):
		first_person = value
		_place_buttons()
		_show_eye_buttons()
		_release_all()

# Finger index -> { "left": bool, "origin": Vector2, "now": Vector2, "fires": bool }
var _fingers := {}
var _fire_icon: Texture2D = FIRE
## Buttons on screen. Touches on them are left for the button.
var blockers: Array[Control] = []
## When any finger last did something, by Time.get_ticks_msec().
static var last_touch_msec := -1000


func _ready() -> void:
	_show_eye_buttons()
	texture_filter = TEXTURE_FILTER_LINEAR # the buttons inherit this
	_place_buttons()
	_set_touch_mode(_is_phone_or_tablet())


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		last_touch_msec = Time.get_ticks_msec()
	if event is InputEventScreenTouch:
		_set_touch_mode(true)
		if not event.pressed:
			_fingers.erase(event.index)
		elif enabled and gun_panel.visible and gun_panel.get_global_rect().has_point(event.position):
			player.reload()
		elif blockers.any(func(c: Control) -> bool: return c.is_visible_in_tree() and c.get_global_rect().has_point(event.position)):
			pass
		elif enabled:
			_add_finger(event.index, event.position)
		_update_sticks()
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		var finger: Dictionary = _fingers[event.index]
		if first_person and not finger.left:
			var by: Vector2 = event.position - finger.now
			player.turn_head(by * Vector2(1.0, FirstPerson.THUMB_TILT) * FirstPerson.THUMB_TURN * FirstPerson.look_speed)
		finger.now = event.position
		_update_sticks()
	elif event is InputEventKey or (event is InputEventMouse and not _is_fake_mouse(event)):
		_set_touch_mode(false)


func _add_finger(index: int, at: Vector2) -> void:
	if first_person:
		var on_left := at.x < size.x / 2.0
		# Any number of fingers may look, so that one can fire while another turns.
		if not (on_left and _fingers.values().any(func(f: Dictionary) -> bool: return f.left)):
			_fingers[index] = { "left": on_left, "origin": at, "now": at, "fires": at.distance_to(size + FIRE_AT) < FIRE_RADIUS }
		return
	var taps: bool = STYLES[style].taps and not player.driving
	var left := _starts_moving(at)
	if player.driving:
		left = at.x < size.x / 2.0
		if not left:
			return # there is only the brake
	var taken := _fingers.values().any(func(f: Dictionary) -> bool: return f.left == left)
	if taps and left and taken:
		left = false # the stick is in use, so this finger is reaching over to shoot
	elif taken and not taps:
		return
	var origin := at
	if not left and not taps:
		# Keep the whole stick on screen, or a thumb that lands near the edge
		# could not push far enough that way to fire. It moves less than its
		# reach, so that landing there does not fire by itself.
		var room := Vector2.ONE * (AIM_REACH + EDGE_ROOM)
		origin += (at.clamp(room, size - room) - at).limit_length(AIM_REACH * 0.9)
	_fingers[index] = { "left": left, "origin": origin, "now": at }
	if taps and not left:
		player.tap(at)


## Whether a finger is turning the head now.
func is_looking() -> bool:
	return first_person and _fingers.values().any(func(f: Dictionary) -> bool: return not f.left)


## Whether a thumb landing here takes the moving stick.
func _starts_moving(at: Vector2) -> bool:
	if STYLES[style].taps:
		return at.x < MOVE_CORNER.x and at.y > size.y - MOVE_CORNER.y
	return at.x < size.x / 2.0


func set_style(id: String) -> void:
	style = id
	var settings := ConfigFile.new()
	settings.load(SETTINGS) # keeps whatever else is in it
	settings.set_value("touch", "style", id)
	settings.save(SETTINGS)
	_release_all()
	_place_buttons()
	style_changed.emit()


func _place_buttons() -> void:
	sprint_button.center_offset = layout(first_person).sprint_at
	reload_button.center_offset = layout(first_person).reload_at
	aim_button.center_offset = AIM_AT
	jump_button.center_offset = JUMP_AT
	crouch_button.center_offset = CROUCH_AT


## The buttons that only first person has.
func _show_eye_buttons() -> void:
	for button: TouchButton in [aim_button, jump_button, crouch_button]:
		button.visible = enabled and first_person and not player.seated


## The one of STYLES that says where buttons go. In first person they are where the style
## with sticks has them, around the fire button.
static func layout(in_first_person: bool) -> Dictionary:
	return STYLES[DEFAULT_STYLE if in_first_person else style]


static func _saved_style() -> String:
	var settings := ConfigFile.new()
	settings.load(SETTINGS)
	var id: Variant = settings.get_value("touch", "style", DEFAULT_STYLE)
	return id if id is String and STYLES.has(id) else DEFAULT_STYLE


## Where the player should be drawn across the screen, from 0 to 1.
func player_at() -> float:
	return STYLES[style].player_at if player.touch_mode and not first_person and not player.driving else 0.5


## Godot mimics a mouse from touches. In browsers some of those events are not
## marked as emulated, so also distrust the mouse during and just after a touch.
func _is_fake_mouse(event: InputEventMouse) -> bool:
	return not _fingers.is_empty() or just_touched(event)


## The part of that which other screens can use too.
static func just_touched(event: InputEventMouse) -> bool:
	return event.device == InputEvent.DEVICE_ID_EMULATION or Time.get_ticks_msec() - last_touch_msec < 1000


func _notification(what: int) -> void:
	# A phone call or app switch can swallow the finger-up event.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release_all()


## Only the first guess. Using the other kind of input switches at any time.
func _is_phone_or_tablet() -> bool:
	if OS.has_feature("web"):
		# True when a finger is the main pointer, so not for touchscreen laptops.
		return bool(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches"))
	return OS.has_feature("mobile")


func _set_touch_mode(on: bool) -> void:
	visible = on
	TextSizes.use(on)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW if on else Input.CURSOR_CROSS)
	if player.touch_mode != on:
		player.touch_mode = on
		touch_mode_changed.emit(on)


func _release_all() -> void:
	_fingers.clear()
	_update_sticks()


func _update_sticks() -> void:
	if not is_node_ready():
		return
	var move := Vector2.ZERO
	var aim := Vector2.ZERO
	player.held_tap = Vector2.INF
	player.fire_held = false
	for finger: Dictionary in _fingers.values():
		var stick: Vector2 = ((finger.now - finger.origin) / (REACH if finger.left else AIM_REACH)).limit_length()
		if stick.length() < DEAD_ZONE:
			stick = Vector2.ZERO
		if finger.left:
			move = stick
		elif first_person:
			player.fire_held = player.fire_held or finger.fires
		elif STYLES[style].taps:
			player.held_tap = finger.now
		else:
			aim = stick
	player.move_stick = move
	player.aim_stick = aim
	queue_redraw()


func _process(_delta: float) -> void:
	var icon := player.held.icon if player.held is Consumable and player.held.icon else FIRE
	if icon != _fire_icon:
		_fire_icon = icon
		queue_redraw()


func _draw() -> void:
	if not enabled:
		return
	_draw_stick(true, REACH)
	if player.driving:
		return
	if first_person:
		TouchButton.draw_pad(self, size + FIRE_AT, FIRE_RADIUS - 9, _fire_icon, player.fire_held)
	elif not STYLES[style].taps:
		_draw_stick(false, AIM_REACH)


func _draw_stick(left: bool, reach: float) -> void:
	var center := Vector2(110.0 if left else size.x - 110.0, size.y - 110.0)
	var knob := center
	var alpha := RESTING
	for finger: Dictionary in _fingers.values():
		if finger.left == left:
			center = finger.origin
			knob = center + (finger.now - center).limit_length(reach)
			alpha = 1.0
	var ink := Color(ItemSlot.ACCENT if not left and player.stick_firing else Color("eeeee3"), alpha)
	draw_circle(center, reach, Color("10161438"), true, -1, true)
	draw_circle(center, reach, ink, false, 1, true)
	for axis in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(center + axis * (reach - 7), center + axis * reach, ink, 2, true)
	if left:
		draw_circle(knob, 24, Color("15191566"), true, -1, true)
		draw_circle(knob, 24, ink, false, 2, true)
	else:
		TouchButton.draw_pad(self, knob, 32, _fire_icon, player.stick_firing)
