class_name Hotbar
extends Control
## The bar at the bottom middle of the screen: the energy and health bars,
## and under them six item slots, showing Player.items. Keys 1 to 6, the mouse
## wheel or a tap picks the slot in hand; only a gun can fire.

const SLOTS := 6
const SLOT_SIZE := 46.0
const GAP := 4.0
const BAR_HEIGHT := 9.0
## The energy bar is at the top, then the health bar, then the slots.
const HEALTH_TOP := BAR_HEIGHT + 3.0
const SLOTS_TOP := HEALTH_TOP + BAR_HEIGHT + 6.0
## How faint the energy bar is while the player is too tired to sprint.
const TIRED_ALPHA := 0.5
const BOTTOM_MARGIN := 10.0

var player: Player:
	set(value):
		player = value
		_hold()
var selected := 0

var _slots: Array[Panel] = []
var _icons: Array[TextureRect] = []
var _energy: ProgressBar
var _health: ProgressBar
var _plain := StyleBoxFlat.new()
var _chosen := StyleBoxFlat.new()


func _ready() -> void:
	var width := SLOTS * SLOT_SIZE + (SLOTS - 1) * GAP
	var height := SLOTS_TOP + SLOT_SIZE
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -width / 2.0
	offset_right = width / 2.0
	offset_top = -height - BOTTOM_MARGIN
	offset_bottom = -BOTTOM_MARGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_energy = _add_bar("Energy", Color("e3b23c"), 0.0, width)
	_health = _add_bar("Health", Color("d8403a"), HEALTH_TOP, width)

	_plain.bg_color = Color(0.08, 0.08, 0.09, 0.6)
	_plain.border_color = Color(0.55, 0.55, 0.55, 0.8)
	_plain.set_border_width_all(2)
	_chosen.bg_color = Color(0.16, 0.16, 0.17, 0.7)
	_chosen.border_color = Color.WHITE
	_chosen.set_border_width_all(3)
	for i in SLOTS:
		var slot := Panel.new()
		slot.name = "Slot%d" % (i + 1)
		slot.position = Vector2(i * (SLOT_SIZE + GAP), SLOTS_TOP)
		slot.size = Vector2.ONE * SLOT_SIZE
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.gui_input.connect(_on_slot_input.bind(i))
		add_child(slot)
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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


func _add_bar(bar_name: String, color: Color, top: float, width: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.name = bar_name
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Without this the bar moves in steps of 1.
	bar.step = 0.0
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.55)
	back.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)
	bar.position = Vector2(0, top)
	bar.size = Vector2(width, BAR_HEIGHT)
	add_child(bar)
	return bar


func set_health(health: float, max_health: float) -> void:
	_health.max_value = max_health
	_health.value = health


func health_bar() -> ProgressBar:
	return _health


func energy_bar() -> ProgressBar:
	return _energy


## Gives the player a new item of this kind and takes it in hand. It goes in the first
## empty slot, or replaces what is in hand when all are full. Returns the slot.
func give(kind: Item) -> int:
	var slot := player.items.find(null)
	if slot == -1:
		slot = selected
	player.put_item(slot, kind)
	select(slot)
	return slot


func select(index: int) -> void:
	selected = posmod(index, SLOTS)
	for i in SLOTS:
		_slots[i].add_theme_stylebox_override("panel", _chosen if i == selected else _plain)
	_hold()


func _hold() -> void:
	if player:
		player.hold(selected)
	_show_items()


func _show_items() -> void:
	for i in SLOTS:
		_icons[i].texture = player.items[i].icon if player and player.items[i] else null


func _process(_delta: float) -> void:
	if player:
		_energy.max_value = player.max_energy
		_energy.value = player.energy
		_energy.modulate.a = TIRED_ALPHA if player.is_tired() else 1.0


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
