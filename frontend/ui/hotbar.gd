class_name Hotbar
extends Control
## The bar at the bottom middle of the screen: the energy and health bars,
## and under them two weapon slots, one above the other, four slots for other
## items, and the bag that opens the Inventory. The slots show the first of
## Player.items. Keys 1 to 6, the mouse wheel or a tap picks the slot in hand.
## An empty slot leaves the hands empty.

const GAP := 4.0
## Between the weapons, the items and the bag.
const GROUP_GAP := 8.0
## Made by tools/make_controls.gd.
const BAG := preload("res://ui/bag.png")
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

## Inventory listens for taps on it.
var bag: TextureRect

var _slots: Array[ItemSlot] = []
var _energy: ProgressBar
var _health: ProgressBar


func _ready() -> void:
	var weapon := ItemSlot.size_of(true, TouchControls.PIXEL)
	var small := ItemSlot.size_of(false, TouchControls.PIXEL)
	var step := small + Vector2.ONE * GAP
	var items_left := weapon.x + GROUP_GAP
	var slots_width := items_left + step.x + small.x
	var bag_size := BAG.get_size() * TouchControls.PIXEL
	var width := slots_width + GROUP_GAP + bag_size.x
	var height := SLOTS_TOP + step.y + small.y
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -width / 2.0
	offset_right = width / 2.0
	offset_top = -height - BOTTOM_MARGIN
	offset_bottom = -BOTTOM_MARGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_energy = _add_bar("Energy", Color("e3b23c"), 0.0, slots_width)
	_health = _add_bar("Health", Color("d8403a"), HEALTH_TOP, slots_width)

	for i in Player.HOTBAR_SLOTS:
		var slot := ItemSlot.new(i < Player.WEAPON_SLOTS)
		slot.name = "Slot%d" % (i + 1)
		slot.number = i + 1
		if i < Player.WEAPON_SLOTS:
			slot.position = Vector2(0, SLOTS_TOP + i * step.y)
		else:
			var at := i - Player.WEAPON_SLOTS
			slot.position = Vector2(items_left, SLOTS_TOP) + Vector2(at % 2, at / 2) * step
		slot.gui_input.connect(_on_slot_input.bind(i))
		add_child(slot)
		_slots.append(slot)

	bag = TextureRect.new()
	bag.name = "Bag"
	bag.texture = BAG
	bag.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# Tappable over the full height of the slots.
	bag.position = Vector2(slots_width + GROUP_GAP, SLOTS_TOP)
	bag.size = Vector2(bag_size.x, step.y + small.y)
	add_child(bag)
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


## Gives the player a new item of this kind, in the hotbar if a slot for it is free
## and else in the bag. A weapon that gets a slot is taken in hand. Returns the slot,
## or -1 when there is no room.
func give(kind: Item) -> int:
	var slot := player.room_for(kind)
	if slot != -1:
		player.put_item(slot, kind)
		select(slot if slot < Player.WEAPON_SLOTS else selected)
	return slot


func select(index: int) -> void:
	selected = posmod(index, Player.HOTBAR_SLOTS)
	for i in _slots.size():
		_slots[i].chosen = i == selected
	_hold()


func _hold() -> void:
	if player:
		player.hold(selected)
	_show_items()


func _show_items() -> void:
	for i in _slots.size():
		_slots[i].item = player.items[i] if player else null


func _process(_delta: float) -> void:
	if player:
		_energy.max_value = player.max_energy
		_energy.value = player.energy
		_energy.modulate.a = TIRED_ALPHA if player.is_tired() else 1.0


## Any finger can tap a slot, not just the first, which Godot turns into clicks.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		for i in _slots.size():
			if _slots[i].get_global_rect().has_point(event.position):
				select(i)
				return


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var digit: int = event.physical_keycode - KEY_1
		if digit >= 0 and digit < Player.HOTBAR_SLOTS:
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
