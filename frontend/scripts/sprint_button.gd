class_name SprintButton
extends Control
## A round button that makes the player sprint while a finger holds it down. It
## follows its own finger, so the sticks keep working. The button must also be in
## TouchControls.blockers, so that pressing it does not aim or fire.

const RADIUS := 40.0
const CIRCLE := preload("res://ui/circle.svg")
const TIRED_ALPHA := 0.4

## From the bottom right corner of the screen to the middle of the button.
## Here it sits above the right stick, clear of where the thumb rests to shoot.
var center_offset := Vector2(-75, -236):
	set(value):
		center_offset = value
		_place()

# The finger holding the button, or -1.
var _finger := -1

@onready var player: Player = owner.get_node("../Player")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place()
	visibility_changed.connect(_release)


func _place() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = center_offset.x - RADIUS
	offset_right = center_offset.x + RADIUS
	offset_top = center_offset.y - RADIUS
	offset_bottom = center_offset.y + RADIUS


func _input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch:
		return
	if event.pressed:
		if _finger == -1 and is_visible_in_tree() and get_global_rect().has_point(event.position):
			_hold(event.index)
	elif event.index == _finger:
		_release()


func _notification(what: int) -> void:
	# The finger-up event is lost when the game pauses or the phone switches app.
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_release()


func _process(_delta: float) -> void:
	modulate.a = TIRED_ALPHA if player.is_tired() else 1.0


func _release() -> void:
	_hold(-1)


func _hold(finger: int) -> void:
	_finger = finger
	if is_node_ready():
		player.sprint_held = finger != -1
		queue_redraw()


func _draw() -> void:
	var held := _finger != -1
	draw_texture_rect(CIRCLE, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 0.4 if held else 0.18))
	draw_string(get_theme_default_font(), Vector2(0, RADIUS + 5), "SPRINT", HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color(1, 1, 1, 0.9 if held else 0.7))
