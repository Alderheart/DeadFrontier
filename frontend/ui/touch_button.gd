class_name TouchButton
extends Control
## A round button for a thumb. It follows its own finger, so the sticks keep
## working. It must also be in TouchControls.blockers, so that pressing it does
## not aim or fire.

const RADIUS := 40.0
## How solid it looks while pressing it would do nothing.
const USELESS_ALPHA := 0.4

@export var icon_scale := 1.0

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


## Draw the symbol inside the thumb target.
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


func _active() -> bool:
	return _finger != -1


func _draw() -> void:
	draw_pad(self, size / 2.0, RADIUS - 7, _art(), _active(), icon_scale)


static func draw_pad(on: Control, center: Vector2, radius: float, icon: Texture2D, active: bool, scale_factor := 1.0) -> void:
	var ink := ItemSlot.ACCENT if active else Color("eeeedece")
	on.draw_circle(center, radius, Color("302b20ab") if active else Color("10161465"), true, -1, true)
	on.draw_circle(center, radius, ink, false, 2 if active else 1, true)
	var extent := icon.get_size() * (roundf(radius * scale_factor) / maxf(icon.get_width(), icon.get_height()))
	on.draw_texture_rect(icon, Rect2(center - extent / 2, extent), false, ink)
