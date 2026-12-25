class_name TouchControls
extends Control
## Controls for thumbs. On the left a floating stick moves the player. It starts where the
## thumb lands. A finger on the right turns the head, and a button there fires. Also decides
## between touch controls and keyboard and mouse.

signal touch_mode_changed(on: bool)

const SETTINGS := "user://settings.cfg"

const REACH := 60.0
const DEAD_ZONE := 0.2
const FIRE := preload("res://ui/field/fire.svg")
## Pixel scale of the held items.
const PIXEL := 2.0
## The middle of the fire button, from the bottom right corner, and how close to it a
## finger has to land.
const FIRE_AT := Vector2(-110, -120)
const FIRE_RADIUS := 56.0
## The middle of the sprint and reload buttons, above it.
const SPRINT_AT := Vector2(-75, -258)
const RELOAD_AT := Vector2(-75, -348)
## The middle of the button for the sights, which is left of the fire button. Only first
## person has it.
const AIM_AT := Vector2(-222, -85)
## The buttons to jump and to crouch, for first person too: above that one and beside it.
const JUMP_AT := Vector2(-214, -178)
const CROUCH_AT := Vector2(-308, -178)
## How solid a control looks while no thumb is on it.
const RESTING := 0.75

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

## Some buttons only make sense through the player's eyes, and so does turning the head.
## See FirstPerson.
var first_person := false:
	set(value):
		first_person = value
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
	var left := at.x < size.x / 2.0
	# Any number of fingers may look, so that one can fire while another turns.
	if not (left and _fingers.values().any(func(f: Dictionary) -> bool: return f.left)):
		_fingers[index] = { "left": left, "origin": at, "now": at, "fires": at.distance_to(size + FIRE_AT) < FIRE_RADIUS }


## Whether a finger is turning the head now.
func is_looking() -> bool:
	return first_person and _fingers.values().any(func(f: Dictionary) -> bool: return not f.left)


func _place_buttons() -> void:
	sprint_button.center_offset = SPRINT_AT
	reload_button.center_offset = RELOAD_AT
	aim_button.center_offset = AIM_AT
	jump_button.center_offset = JUMP_AT
	crouch_button.center_offset = CROUCH_AT


## The buttons that only first person has.
func _show_eye_buttons() -> void:
	for button: TouchButton in [aim_button, jump_button, crouch_button]:
		button.visible = enabled and first_person and not player.seated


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
	player.move_stick = Vector2.ZERO
	player.fire_held = false
	for finger: Dictionary in _fingers.values():
		if finger.left:
			var stick: Vector2 = ((finger.now - finger.origin) / REACH).limit_length()
			player.move_stick = stick if stick.length() >= DEAD_ZONE else Vector2.ZERO
		elif finger.fires:
			player.fire_held = true
	queue_redraw()


func _process(_delta: float) -> void:
	var icon := player.held.icon if player.held is Consumable and player.held.icon else FIRE
	if icon != _fire_icon:
		_fire_icon = icon
		queue_redraw()


func _draw() -> void:
	if not enabled:
		return
	_draw_stick()
	if not player.driving:
		TouchButton.draw_pad(self, size + FIRE_AT, FIRE_RADIUS - 9, _fire_icon, player.fire_held)


func _draw_stick() -> void:
	var center := Vector2(110.0, size.y - 110.0)
	var knob := center
	var alpha := RESTING
	for finger: Dictionary in _fingers.values():
		if finger.left:
			center = finger.origin
			knob = center + (finger.now - center).limit_length(REACH)
			alpha = 1.0
	var ink := Color(Color("eeeee3"), alpha)
	draw_circle(center, REACH, Color("10161438"), true, -1, true)
	draw_circle(center, REACH, ink, false, 1, true)
	for axis in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(center + axis * (REACH - 7), center + axis * REACH, ink, 2, true)
	draw_circle(knob, 24, Color("15191566"), true, -1, true)
	draw_circle(knob, 24, ink, false, 2, true)
