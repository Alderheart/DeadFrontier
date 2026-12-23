class_name Hotbar
extends Control
## The bar at the bottom middle of the screen: two weapon slots, one above the
## other, beside them the two slots called hands for other things, and the bag that
## opens the Inventory. The slots show the first of Player.items. Keys 1 to 4, the mouse wheel or a tap
## picks the slot in hand. An empty slot leaves the hands empty.

const GAP := 4.0
## Between the weapons, the items and the bag.
const GROUP_GAP := 8.0
## Made by tools/make_controls.gd.
const BAG := preload("res://ui/bag.png")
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
	var step := small + Vector2.ONE * GAP
	var items_left := weapon.x + GROUP_GAP
	var slots_width := items_left + small.x
	var bag_size := BAG.get_size() * TouchControls.PIXEL
	var width := slots_width + GROUP_GAP + bag_size.x
	var height := step.y + small.y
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
		if i < Belongings.WEAPON_SLOTS:
			slot.position = Vector2(0, i * step.y)
		else:
			slot.position = Vector2(items_left, (i - Belongings.WEAPON_SLOTS) * step.y)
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
	bag.position = Vector2(slots_width + GROUP_GAP, 0)
	bag.size = Vector2(bag_size.x, step.y + small.y)
	add_child(bag)
	select(0)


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
