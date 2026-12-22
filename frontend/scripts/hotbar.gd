class_name Hotbar
extends Control
## The bar at the bottom middle of the screen: the health bar, and under it six
## item slots. The gun sits in the first. Keys 1 to 6, the mouse wheel or a tap
## picks the slot in hand; only the gun can fire.

const SLOTS := 6
const SLOT_SIZE := 46.0
const GAP := 4.0
const HEALTH_HEIGHT := 9.0
const BOTTOM_MARGIN := 10.0

var player: Player:
	set(value):
		player = value
		_hold()
var selected := 0

var _slots: Array[Panel] = []
var _icons: Array[TextureRect] = []
var _health: ProgressBar
var _plain := StyleBoxFlat.new()
var _chosen := StyleBoxFlat.new()


func _ready() -> void:
	var width := SLOTS * SLOT_SIZE + (SLOTS - 1) * GAP
	var height := HEALTH_HEIGHT + 6.0 + SLOT_SIZE
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -width / 2.0
	offset_right = width / 2.0
	offset_top = -height - BOTTOM_MARGIN
	offset_bottom = -BOTTOM_MARGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_health = ProgressBar.new()
	_health.name = "Health"
	_health.show_percentage = false
	_health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health.position = Vector2.ZERO
	_health.size = Vector2(width, HEALTH_HEIGHT)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.55)
	back.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("d8403a")
	fill.set_corner_radius_all(3)
	_health.add_theme_stylebox_override("background", back)
	_health.add_theme_stylebox_override("fill", fill)
	add_child(_health)

	_plain.bg_color = Color(0.08, 0.08, 0.09, 0.6)
	_plain.border_color = Color(0.55, 0.55, 0.55, 0.8)
	_plain.set_border_width_all(2)
	_chosen.bg_color = Color(0.16, 0.16, 0.17, 0.7)
	_chosen.border_color = Color.WHITE
	_chosen.set_border_width_all(3)
	for i in SLOTS:
		var slot := Panel.new()
		slot.name = "Slot%d" % (i + 1)
		slot.position = Vector2(i * (SLOT_SIZE + GAP), HEALTH_HEIGHT + 6.0)
		slot.size = Vector2.ONE * SLOT_SIZE
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.gui_input.connect(_on_slot_input.bind(i))
		add_child(slot)
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		slot.add_child(icon)
		var number := Label.new()
		number.text = str(i + 1)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		number.position = Vector2(4, 0)
		number.add_theme_font_size_override("font_size", 10)
		number.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		number.add_theme_constant_override("outline_size", 3)
		slot.add_child(number)
		_slots.append(slot)
		_icons.append(icon)
	select(0)


func set_health(health: float, max_health: float) -> void:
	_health.max_value = max_health
	_health.value = health


func health_bar() -> ProgressBar:
	return _health


## The things in the slots. Only the gun so far.
func items() -> Array:
	return [player.gun if player else null, null, null, null, null, null]


func select(index: int) -> void:
	selected = posmod(index, SLOTS)
	for i in SLOTS:
		_slots[i].add_theme_stylebox_override("panel", _chosen if i == selected else _plain)
	_hold()


func _hold() -> void:
	if player:
		player.holding_gun = selected == 0


func _process(_delta: float) -> void:
	var things := items()
	for i in SLOTS:
		_icons[i].texture = things[i].icon if things[i] is Gun else null


## Any finger can tap a slot, not just the first, which Godot turns into clicks.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		for i in SLOTS:
			if _slots[i].get_global_rect().has_point(event.position):
				select(i)
				return


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var digit: int = event.physical_keycode - KEY_1
		if digit >= 0 and digit < SLOTS:
			select(digit)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select(selected + 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			select(selected - 1)


func _on_slot_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		select(index)
		accept_event()
