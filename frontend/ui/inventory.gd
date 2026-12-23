class_name Inventory
extends Control
## The screen with what the player wears and carries. It opens with the bag button
## beside the hotbar or the I key, and pauses the game. Tabs at the top switch
## between the inventory and the player's health.
##
## On the left is the body, with the slots for gear around it and the hotbar's own
## slots below. On the right is the room in each piece of gear that is worn. Drag a
## thing to move it, and tap it to turn it. While dragging, a frame shows where it
## would land. What may go where is decided by Belongings.

signal opened_changed(open: bool)

## How wide one pixel of the slots' art is drawn.
const PIXEL := 2.125
const GAP := PIXEL
## Everything is laid out in this much of the screen, in its middle.
const AREA := Vector2(960, 540)
const TABS: Array[String] = ["Inventory", "Health"]
const TAB_SIZE := Vector2(130, 40)
const TOP := 10.0
const CLOSE_AT := Vector2(806, 8)
const CLOSE_SIZE := 45.0
const BODY_AT := Vector2(113, 62)
const BODY_PIXEL := 2.5
## Where each slot for gear is, around the body.
const GEAR_AT := {
	"jacket": Vector2(27, 90), "shirt": Vector2(27, 172), "pants": Vector2(27, 254),
	"backpack": Vector2(278, 90), "vest": Vector2(278, 172),
}
const WEAPONS_AT := Vector2(91, 402)
const HANDS_AT := Vector2(215, 402)
## The room in what is worn, in two columns, each from the top down. What is not worn,
## or has no room, leaves no hole, and nor does an empty column. Cargo pants do not fit
## below a 5x5 backpack.
const ROOM_COLUMNS := [["backpack", "jacket"], ["vest", "pants"]]
const ROOMS_AT := Vector2(380, 82)
const COLUMN_GAP := 24.0
## Below the room in one piece, for the next one's heading.
const ROOM_GAP := 32.0
## Between pockets, which do not connect.
const POCKET_GAP := 8.0
const WORDS_AT := Vector2(20, 18)
## A finger that moves less than this is tapping, not dragging.
const DRAG_START := 10.0
const DIMMED := 0.35
const HINT := "Drag things to move them. Tap one to turn it."
const LANDS := Color("ece7d8")
const DOES_NOT_FIT := Color("e0483f")
const NOBODY := -1
const MOUSE := -2
## The icons that show faintly in empty slots.
const MEANT_FOR := {
	"backpack": preload("res://gear/backpack.png"), "vest": preload("res://gear/vest.png"), "jacket": preload("res://ui/slot_jacket.png"),
	"shirt": preload("res://gear/tshirt.png"), "pants": preload("res://gear/jeans.png"),
}
const CLOSE := preload("res://ui/close.png")
const BODY := preload("res://ui/body.png")

var player: Player
var hotbar: Hotbar
## One of TABS.
var tab := TABS[0]

var _area: Control
var _close: TextureRect
var _body: TextureRect
var _tabs := {}
var _inventory: Control
var _health: Control
var _words: Label
var _ghost: Control
## Drawn around where a dragged thing would land.
var _frame: Control
## A place, see Belongings -> its ItemSlot. Those in gear are made anew when other
## gear is worn.
var _slots := {}
## Holds the headings and slots of the room in gear.
var _rooms: Control
## The gear that _rooms was made for.
var _shown: Array[Item] = []
## The place of the thing being touched or dragged.
var _picked := Belongings.NOWHERE
## Where it would land, and whether turned.
var _landing := Belongings.NOWHERE
var _lands_turned := false
## The finger being followed, MOUSE or NOBODY.
var _finger := NOBODY
var _down_at := Vector2.ZERO
var _dragging := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_NEAREST
	hide()
	# No panel behind it: only the game, darker.
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_area = Control.new()
	_area.set_anchors_preset(Control.PRESET_CENTER)
	_area.offset_left = -AREA.x / 2.0
	_area.offset_right = AREA.x / 2.0
	_area.offset_top = -AREA.y / 2.0
	_area.offset_bottom = AREA.y / 2.0
	add_child(_area)

	for i in TABS.size():
		var label := _add_label(_area, TABS[i], Vector2(AREA.x / 2.0 + (i - TABS.size() / 2.0) * TAB_SIZE.x, TOP), 20)
		label.size = TAB_SIZE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.draw.connect(_draw_tab.bind(label, TABS[i]))
		_tabs[TABS[i]] = label
	_close = _add_picture(_area, CLOSE, CLOSE_AT, Vector2.ONE * CLOSE_SIZE)
	_body = _add_picture(_area, BODY, BODY_AT, BODY.get_size() * BODY_PIXEL)

	_inventory = Control.new()
	_area.add_child(_inventory)
	for kind in Belongings.GEAR:
		var slot := _add_slot(_inventory, Belongings.slot(Belongings.slot_for(kind)), GEAR_AT[kind])
		slot.meant_for = MEANT_FOR[kind]
		var heading := _add_label(_inventory, kind.capitalize(), GEAR_AT[kind] + Vector2(-20, -20), 13)
		heading.size.x = slot.size.x + 40
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var step := _step()
	for i in Belongings.HOTBAR_SLOTS:
		var is_weapon := i < Belongings.WEAPON_SLOTS
		var at := WEAPONS_AT + Vector2(0, i * step) if is_weapon else HANDS_AT + Vector2(0, (i - Belongings.WEAPON_SLOTS) * step)
		_add_slot(_inventory, Belongings.slot(i), at, is_weapon)
	_add_label(_inventory, "Weapons", WEAPONS_AT - Vector2(0, 21), 14)
	_add_label(_inventory, "Hands", HANDS_AT - Vector2(0, 21), 14)
	_rooms = Control.new()
	_inventory.add_child(_rooms)
	_words = _add_label(_inventory, HINT, WORDS_AT, 14)
	_frame = Control.new()
	_frame.draw.connect(_draw_frame)
	_inventory.add_child(_frame)
	_ghost = Control.new()
	_ghost.hide()
	_ghost.draw.connect(func() -> void:
		var item := _picked_item()
		if item:
			ItemSlot.draw_icon(_ghost, item.icon, Rect2(Vector2.ZERO, _ghost.size), _lands_turned, item.tint))
	_inventory.add_child(_ghost)

	_health = Control.new()
	_health.draw.connect(_draw_health)
	_area.add_child(_health)


func _add_label(to: Control, text: String, at: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 4)
	to.add_child(label)
	return label


func _add_picture(to: Control, picture: Texture2D, at: Vector2, extent: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = picture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.position = at
	rect.size = extent
	to.add_child(rect)
	return rect


func _add_slot(to: Control, place: Vector3i, at: Vector2, wide := false) -> ItemSlot:
	var slot := ItemSlot.new(wide, PIXEL)
	slot.position = at
	to.add_child(slot)
	_slots[place] = slot
	return slot


## From one cell to the next.
func _step() -> float:
	return ItemSlot.size_of(false, PIXEL).x + GAP


func is_open() -> bool:
	return visible


func open() -> void:
	# Paused means another menu is open, or the phone is held upright.
	if visible or player == null or player.health <= 0.0 or get_tree().paused:
		return
	_let_go()
	show()
	show_tab(TABS[0])
	opened_changed.emit(true)


func close() -> void:
	if visible:
		_let_go()
		hide()
		opened_changed.emit(false)


func show_tab(which: String) -> void:
	tab = which
	_inventory.visible = tab == "Inventory"
	_health.visible = tab == "Health"
	_body.modulate = Color.WHITE
	if tab == "Health":
		_body.modulate = Color.WHITE.lerp(DOES_NOT_FIT, 1.0 - player.health / player.max_health)
	for label: Label in _tabs.values():
		label.queue_redraw()
	_health.queue_redraw()
	_words.text = HINT
	_show_items()


## Every finger is followed here rather than by Godot's buttons, which only heed
## the first one: the other thumb is often still on the stick.
func _input(event: InputEvent) -> void:
	var finger := NOBODY
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		# TouchControls sees nothing while the game is paused.
		TouchControls.last_touch_msec = Time.get_ticks_msec()
		finger = event.index
	elif event is InputEventMouse and not TouchControls.just_touched(event):
		finger = MOUSE
	elif event is InputEventMouse and visible:
		get_viewport().set_input_as_handled()
		return
	else:
		return
	var is_button: bool = event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
	if not visible:
		if is_button and event.pressed and hotbar.bag.get_global_rect().has_point(event.position):
			open()
			if visible:
				get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if is_button and event.pressed:
		if _finger == NOBODY:
			_finger = finger
			_press(event.position)
	elif finger != _finger:
		return
	elif is_button:
		if event.is_canceled():
			_let_go()
		else:
			_release(event.position)
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		_move(event.position)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if visible and event.physical_keycode in [KEY_I, KEY_ESCAPE]:
			close()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_I:
			open()


func _notification(what: int) -> void:
	# A phone call or app switch can swallow the finger-up event.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and is_node_ready() and visible:
		_let_go()


func _press(at: Vector2) -> void:
	_down_at = at
	_picked = _place_at(at) if tab == "Inventory" else Belongings.NOWHERE
	var item := _picked_item()
	if item == null:
		_picked = Belongings.NOWHERE
	else:
		_words.text = _describe(item)
	_show_items()


func _move(at: Vector2) -> void:
	var item := _picked_item()
	if item == null:
		return
	if not _dragging and at.distance_to(_down_at) > DRAG_START:
		_dragging = true
		_show_items()
		_ghost.show()
	if _dragging:
		_find_landing(at)
		_ghost.size = ItemSlot.room_of(item.extent_when(_lands_turned), PIXEL, GAP)
		_ghost.position = at - _area.global_position - _ghost.size / 2.0
		_ghost.queue_redraw()
		_frame.queue_redraw()


func _release(at: Vector2) -> void:
	if _dragging:
		if _landing != Belongings.NOWHERE and player.belongings.move(_picked, _landing, _lands_turned):
			# What is in hand is whatever the picked hotbar slot now holds.
			hotbar.select(hotbar.selected)
	elif _picked != Belongings.NOWHERE:
		if Belongings.is_cell(_picked) and not player.belongings.turn(_picked):
			_words.text = "There is no room to turn it."
	else:
		# Only on letting go, or the mouse button still held would fire the gun.
		for which: String in _tabs:
			var button: Rect2 = _tabs[which].get_global_rect()
			if button.has_point(_down_at) and button.has_point(at):
				show_tab(which)
		if _close.get_global_rect().has_point(_down_at) and _close.get_global_rect().has_point(at):
			close()
	_let_go()


## Forgets the finger and what it held.
func _let_go() -> void:
	_finger = NOBODY
	_dragging = false
	_picked = Belongings.NOWHERE
	_landing = Belongings.NOWHERE
	_ghost.hide()
	_frame.queue_redraw()
	_show_items()


func _picked_item() -> Item:
	return player.belongings.at(_picked) if player else null


func _describe(item: Item) -> String:
	var words := item.name
	if item is Gear:
		if item.protection > 0.0:
			words += ", %s%% less damage" % String.num(item.protection, 1).trim_suffix(".0")
		if not item.contents.is_empty():
			words += ", with %d inside" % item.contents.size()
	return words


func _place_at(at: Vector2) -> Vector3i:
	for place: Vector3i in _slots:
		if _slots[place].visible and _slots[place].get_global_rect().has_point(at):
			return place
	return Belongings.NOWHERE


## Works out where a dragged thing would land: in the slot under the finger, or in
## gear with its middle nearest the finger. If it does not fit there as it is but
## does when turned, it turns.
func _find_landing(at: Vector2) -> void:
	var item := _picked_item()
	_lands_turned = item.turned
	_landing = _landing_at(at, item.extent())
	if _landing != Belongings.NOWHERE and not player.belongings.can_move(_picked, _landing, _lands_turned):
		var other := _landing_at(at, item.extent_when(not item.turned))
		if player.belongings.can_move(_picked, other, not item.turned):
			_landing = other
			_lands_turned = not item.turned


func _landing_at(at: Vector2, extent: Vector2i) -> Vector3i:
	for i in Belongings.SLOTS:
		if _slots[Belongings.slot(i)].get_global_rect().has_point(at):
			return Belongings.slot(i)
		var gear := player.belongings.gear_in(i)
		if gear == null:
			continue
		for pocket in gear.pockets:
			var corner: Vector2 = _slots[Belongings.cell(i, pocket.position)].global_position
			if Rect2(corner, Vector2(pocket.size) * _step()).has_point(at):
				var cell := Vector2i(((at - corner) / _step() - Vector2(extent) / 2.0).round())
				cell = cell.clamp(Vector2i.ZERO, (pocket.size - extent).max(Vector2i.ZERO))
				return Belongings.cell(i, pocket.position + cell)
	return Belongings.NOWHERE


func _draw_frame() -> void:
	var item := _picked_item()
	if _landing == Belongings.NOWHERE or item == null:
		return
	var first: ItemSlot = _slots[_landing]
	var area := Rect2(first.global_position - _area.global_position, first.size)
	if Belongings.is_cell(_landing):
		# Something too large for the pocket is framed as far as the pocket goes.
		var corner := Vector2i(_landing.y, _landing.z)
		for pocket in player.belongings.gear_in(_landing.x).pockets:
			if pocket.has_point(corner):
				area.size = ItemSlot.room_of(item.extent_when(_lands_turned).min(pocket.end - corner), PIXEL, GAP)
	var color := LANDS if player.belongings.can_move(_picked, _landing, _lands_turned) else DOES_NOT_FIT
	_frame.draw_rect(area, Color(color, 0.25))
	_frame.draw_rect(area.grow(-PIXEL / 2.0), color, false, PIXEL)


## Makes the slots for the room in what is worn.
func _lay_out_rooms() -> void:
	for place: Vector3i in _slots.keys():
		if Belongings.is_cell(place):
			_slots.erase(place)
	for old in _rooms.get_children():
		_rooms.remove_child(old)
		old.queue_free()
	var left := ROOMS_AT.x
	for column: Array in ROOM_COLUMNS:
		var at := Vector2(left, ROOMS_AT.y)
		var right := left
		for kind: String in column:
			var index := Belongings.slot_for(kind)
			var gear := player.belongings.gear_in(index)
			if gear == null or gear.pockets.is_empty():
				continue
			_add_label(_rooms, gear.name, at - Vector2(0, 21), 14)
			var bottom := at.y
			for pocket in gear.pockets:
				var corner := at + Vector2(pocket.position) * _step() + _gaps_before(pocket, gear) * POCKET_GAP
				for y in pocket.size.y:
					for x in pocket.size.x:
						var cell := Vector2i(x, y)
						_add_slot(_rooms, Belongings.cell(index, pocket.position + cell), corner + Vector2(cell) * _step())
				bottom = maxf(bottom, corner.y + pocket.size.y * _step())
				right = maxf(right, corner.x + pocket.size.x * _step())
			at.y = bottom + ROOM_GAP
		if right > left:
			left = right + COLUMN_GAP


## How many pockets are to the left of one, and how many above it.
func _gaps_before(pocket: Rect2i, gear: Gear) -> Vector2:
	var lefts := {}
	var tops := {}
	for other in gear.pockets:
		if other.end.x <= pocket.position.x:
			lefts[other.position.x] = true
		if other.end.y <= pocket.position.y:
			tops[other.position.y] = true
	return Vector2(lefts.size(), tops.size())


func _show_items() -> void:
	if player == null:
		return
	var worn := player.items.slice(Belongings.HOTBAR_SLOTS)
	if worn != _shown:
		_shown = worn
		_lay_out_rooms()
	var picked := _picked_item()
	# The cells of something large are one slot, but come apart while it is dragged,
	# to show the room it leaves.
	var hidden := {}
	for place: Vector3i in _slots:
		var slot: ItemSlot = _slots[place]
		var item := player.belongings.at(place)
		var lifted := _dragging and place == _picked
		slot.item = item
		slot.lifted = lifted
		slot.chosen = place == _picked
		if Belongings.is_cell(place):
			var extent := item.extent() if item and not lifted else Vector2i.ONE
			slot.cover(extent, GAP)
			for y in extent.y:
				for x in extent.x:
					if x + y > 0:
						hidden[place + Vector3i(0, x, y)] = true
		else:
			var is_wrong := _dragging and place != _picked and not player.belongings.fits(place, picked)
			slot.modulate.a = DIMMED if is_wrong else 1.0
	for place: Vector3i in _slots:
		_slots[place].visible = not hidden.has(place)


func _draw_tab(label: Label, which: String) -> void:
	var is_shown := which == tab
	label.self_modulate.a = 1.0 if is_shown else 0.6
	if is_shown:
		label.draw_rect(Rect2(20, TAB_SIZE.y - PIXEL * 1.5, TAB_SIZE.x - 40, PIXEL * 1.5), LANDS)


## The bars from the top of the screen, larger and with numbers.
func _draw_health() -> void:
	if player == null:
		return
	const ICON := 44.0
	const BAR := Vector2(360, 28)
	var font := get_theme_default_font()
	var at := Vector2(440, 110)
	for vital in Player.VITALS:
		var look: Dictionary = VitalBars.BARS[vital]
		var value: float = player.get(vital)
		var most: float = player.get("max_" + vital)
		var bar := Rect2(at + Vector2(ICON + 12, 22), BAR)
		_health.draw_string_outline(font, bar.position - Vector2(0, 8), vital.capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.8))
		_health.draw_string(font, bar.position - Vector2(0, 8), vital.capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
		_health.draw_rect(bar, VitalBars.OUTLINE)
		var inside := bar.grow(-PIXEL)
		_health.draw_rect(inside, VitalBars.BACK)
		inside.size.x *= clampf(value / most, 0.0, 1.0)
		_health.draw_rect(inside, look.color)
		_health.draw_texture_rect(look.icon, Rect2(at + Vector2(0, 14), Vector2.ONE * ICON), false)
		var numbers := "%d / %d" % [ceili(value), roundi(most)]
		_health.draw_string_outline(font, bar.position + Vector2(0, 20), numbers, HORIZONTAL_ALIGNMENT_CENTER, BAR.x, 16, 4, Color(0, 0, 0, 0.8))
		_health.draw_string(font, bar.position + Vector2(0, 20), numbers, HORIZONTAL_ALIGNMENT_CENTER, BAR.x, 16)
		at.y += 88
