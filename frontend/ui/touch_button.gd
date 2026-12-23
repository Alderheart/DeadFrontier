class_name TouchButton
extends Control
## A round button for a thumb. It follows its own finger, so the sticks keep
## working. It must also be in TouchControls.blockers, so that pressing it does
## not aim or fire.

const RADIUS := 40.0
## How solid it looks while pressing it would do nothing.
const USELESS_ALPHA := 0.4

## From the bottom right corner of the screen to the middle of the button.
## TouchControls sets it, as each style has room for it in another place.
var center_offset := Vector2.ZERO:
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


## The picture on it, made by tools/make_controls.gd, RADIUS pixels across.
func _art() -> Texture2D:
	return null


## Whether pressing it would do something now.
func _is_useful() -> bool:
	return true


## A finger landed on it, or let go.
func _on_held(_held: bool) -> void:
	pass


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
	modulate.a = 1.0 if _is_useful() else USELESS_ALPHA


func _release() -> void:
	_hold(-1)


func _hold(finger: int) -> void:
	_finger = finger
	if is_node_ready():
		_on_held(finger != -1)
		queue_redraw()


func _draw() -> void:
	var held := _finger != -1
	draw_texture_rect(_art(), Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 1.0 if held else TouchControls.RESTING))
