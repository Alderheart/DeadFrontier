class_name Hotbar
extends Control
## The bar at the bottom middle of the screen: two weapon slots, then the two slots called hands for other things, and the bag that
## opens the Inventory. The slots show the first of Player.items. Keys 1 to 4, the mouse wheel or a tap
## picks the slot in hand. An empty slot leaves the hands empty.

const FIELD_FONT := preload("res://ui/field/label.tres")

const GAP := 4.0
## Between the weapons, the items and the bag.
const GROUP_GAP := 8.0
const BAG := preload("res://ui/field/pack.svg")
const BOTTOM_MARGIN := 10.0

var player: Player:
	set(value):
		player = value
		_hold()
var selected := 0

## Inventory listens for taps on it.
var bag: TextureRect

var _slots: Array[ItemSlot] = []


func _ready() -> void:
	var weapon := ItemSlot.size_of(true, TouchControls.PIXEL)
	var small := ItemSlot.size_of(false, TouchControls.PIXEL)
	var items_left := weapon.x * 2 + GAP + GROUP_GAP
	var slots_width := items_left + small.x * 2 + GAP
	var bag_size := small
	var width := slots_width + GROUP_GAP + bag_size.x
	var height := small.y
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -width / 2.0
	offset_right = width / 2.0
	offset_top = -height - BOTTOM_MARGIN
	offset_bottom = -BOTTOM_MARGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	for i in Belongings.HOTBAR_SLOTS:
		var slot := ItemSlot.new(i < Belongings.WEAPON_SLOTS)
		slot.name = "Slot%d" % (i + 1)
		slot.number = i + 1
		slot.quick = true
		if i < Belongings.WEAPON_SLOTS:
			slot.position = Vector2(i * (weapon.x + GAP), 0)
		else:
			slot.position = Vector2(items_left + (i - Belongings.WEAPON_SLOTS) * (small.x + GAP), 0)
		slot.gui_input.connect(_on_slot_input.bind(i))
		add_child(slot)
		_slots.append(slot)

	bag = TextureRect.new()
	bag.name = "Bag"
	bag.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bag.draw.connect(_draw_bag)
	bag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# Tappable over the full height of the slots.
	bag.position = Vector2(slots_width + GROUP_GAP, 0)
	bag.size = bag_size
	add_child(bag)
	select(0)


func _process(_delta: float) -> void:
	for i in _slots.size():
		_slots[i].progress = player.supply_point() if player and selected == i else -1.0


func _draw_bag() -> void:
	bag.draw_rect(Rect2(Vector2.ZERO, bag.size), Color("11181590"))
	bag.draw_texture_rect(BAG, Rect2(10, 8, 30, 30), false, ItemSlot.ACCENT)
	bag.draw_string(FIELD_FONT, Vector2(4, 14), "I", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ItemSlot.ACCENT)


## Gives the player a new item of this kind. A weapon that gets a slot is taken in
## hand. Returns its place, or Belongings.NOWHERE when there is no room.
func give(kind: Item) -> Vector3i:
	var place := player.take_item(kind)
	var in_weapon_slot := place != Belongings.NOWHERE and place.x < Belongings.WEAPON_SLOTS
	select(place.x if in_weapon_slot else selected)
	return place


func select(index: int) -> void:
	selected = posmod(index, Belongings.HOTBAR_SLOTS)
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
		if digit >= 0 and digit < Belongings.HOTBAR_SLOTS:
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
