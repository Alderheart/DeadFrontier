class_name TouchControls
extends Control
## Two floating thumbsticks. The left half of the screen moves the player and
## the right half aims and fires. Each stick starts where the thumb lands.
## Also decides between touch controls and keyboard and mouse.

signal touch_mode_changed(on: bool)

const REACH := 60.0
const DEAD_ZONE := 0.2
const CIRCLE := preload("res://ui/circle.svg")

@onready var player: Player = owner.get_node("../Player")
@onready var gun_panel: GunPanel = $"../GunPanel"
@onready var sprint_button: SprintButton = $Sprint

## Off while a menu is open, so thumbs can reach its buttons.
var enabled := true:
	set(value):
		enabled = value
		if is_node_ready():
			sprint_button.visible = value
		_release_all()

# Finger index -> { "left": bool, "origin": Vector2, "now": Vector2 }
var _fingers := {}
## Buttons on screen. Touches on them are left for the button.
var blockers: Array[Control] = []
var _last_touch_msec := -1000


func _ready() -> void:
	_set_touch_mode(_is_phone_or_tablet())


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_last_touch_msec = Time.get_ticks_msec()
	if event is InputEventScreenTouch:
		_set_touch_mode(true)
		if not event.pressed:
			_fingers.erase(event.index)
		elif enabled and gun_panel.get_global_rect().has_point(event.position):
			player.reload()
		elif blockers.any(func(c: Control) -> bool: return c.is_visible_in_tree() and c.get_global_rect().has_point(event.position)):
			pass
		elif enabled:
			var left: bool = event.position.x < size.x / 2.0
			if not _fingers.values().any(func(f: Dictionary) -> bool: return f.left == left):
				_fingers[event.index] = { "left": left, "origin": event.position, "now": event.position }
		_update_sticks()
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		_fingers[event.index].now = event.position
		_update_sticks()
	elif event is InputEventKey or (event is InputEventMouse and not _is_fake_mouse(event)):
		_set_touch_mode(false)


## Godot mimics a mouse from touches. In browsers some of those events are not
## marked as emulated, so also distrust the mouse during and just after a touch.
func _is_fake_mouse(event: InputEventMouse) -> bool:
	return (event.device == InputEvent.DEVICE_ID_EMULATION or not _fingers.is_empty()
			or Time.get_ticks_msec() - _last_touch_msec < 1000)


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
	player.aim_stick = Vector2.ZERO
	for finger: Dictionary in _fingers.values():
		var stick: Vector2 = ((finger.now - finger.origin) / REACH).limit_length()
		if stick.length() < DEAD_ZONE:
			stick = Vector2.ZERO
		if finger.left:
			player.move_stick = stick
		else:
			player.aim_stick = stick
	queue_redraw()


func _draw() -> void:
	if not enabled:
		return
	_draw_stick(true, "MOVE")
	_draw_stick(false, "SHOOT")


func _draw_stick(left: bool, label: String) -> void:
	var center := Vector2(110.0 if left else size.x - 110.0, size.y - 110.0)
	var knob := center
	var alpha := 0.18
	for finger: Dictionary in _fingers.values():
		if finger.left == left:
			center = finger.origin
			knob = center + (finger.now - center).limit_length(REACH)
			alpha = 0.4
	_draw_disc(center, REACH + 14.0, Color(1, 1, 1, alpha * 0.5))
	_draw_disc(knob, 28.0, Color(1, 1, 1, alpha))
	if alpha < 0.4:
		draw_string(get_theme_default_font(), center + Vector2(-60, 6), label, HORIZONTAL_ALIGNMENT_CENTER, 120, 15, Color(1, 1, 1, 0.7))


## draw_circle() builds new geometry on every redraw, which is slow on phones.
func _draw_disc(at: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(CIRCLE, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)
