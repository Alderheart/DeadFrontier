class_name Inventory
extends Control
## The screen where things are moved about: the bag in the middle, and left of it
## the hotbar's own slots, weapons above quick access. It opens with the bag button
## beside the hotbar or the I key, and pauses the game.
##
## Drag a thing to another slot, or tap it and then the slot. Slots it cannot go in
## are dimmed meanwhile, and a frame shows where it would land. What may go where is
## decided by Player. Some things take several cells of the bag, shown as one slot.

signal opened_changed(open: bool)

## How wide one pixel of the slots is drawn: larger than in the hotbar, for thumbs.
const PIXEL := 3.0
## One pixel of the art, so that slots of several cells come out in whole pixels.
const GAP := PIXEL
## Between the weapons and quick access, with room for a heading.
const GROUP_GAP := 38.0
## Between those and the bag.
const BAG_GAP := 28.0
## Room around the slots: the sides, the row with the headings, and the bottom.
const SIDE := 26.0
const TOP := 52.0
const BOTTOM := 24.0
const CLOSE_SIZE := 45.0
## A finger that moves less than this is tapping, not dragging.
const DRAG_START := 10.0
const DIMMED := 0.35
const HINT := "Drag things to move them, or tap one and then a slot."
const LANDS := Color("ece7d8")
const DOES_NOT_FIT := Color("e0483f")
const NOBODY := -1
const MOUSE := -2
const PANEL := preload("res://ui/inventory_panel.png")
const CLOSE := preload("res://ui/close.png")

var player: Player
var hotbar: Hotbar

var _panel: Panel
var _close: TextureRect
var _words: Label
var _ghost: Control
## Drawn around where a dragged thing would land.
var _frame: Control
## Where that is, or -1.
var _landing := -1
## In the same order as Player.items.
var _slots: Array[ItemSlot] = []
## The slot whose thing is about to be moved, or -1.
var _picked := -1
## The finger being followed, MOUSE or NOBODY.
var _finger := NOBODY
var _down_at := Vector2.ZERO
var _dragging := false
## What letting go without dragging does.
var _puts_back := false
var _closes := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_NEAREST
	hide()
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	_panel = Panel.new()
	var steel := StyleBoxTexture.new()
	steel.texture = PANEL
	steel.set_texture_margin_all(PANEL.get_width() / 3.0)
	steel.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	steel.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	_panel.add_theme_stylebox_override("panel", steel)
	add_child(_panel)

	var weapon := ItemSlot.size_of(true, PIXEL)
	var small := ItemSlot.size_of(false, PIXEL)
	var step := small + Vector2.ONE * GAP
	var items_y := TOP + 2 * step.y - GAP + GROUP_GAP
	var bag_x := SIDE + weapon.x + BAG_GAP
	for i in Player.SLOTS:
		var slot := ItemSlot.new(i < Player.WEAPON_SLOTS, PIXEL)
		if i < Player.WEAPON_SLOTS:
			slot.position = Vector2(SIDE, TOP + i * step.y)
		elif i < Player.HOTBAR_SLOTS:
			var at := i - Player.WEAPON_SLOTS
			slot.position = Vector2(SIDE, items_y) + Vector2(at % 2, at / 2) * step
		else:
			var at := i - Player.HOTBAR_SLOTS
			slot.position = Vector2(bag_x, TOP) + Vector2(at % Player.BAG_COLUMNS, at / Player.BAG_COLUMNS) * step
		_panel.add_child(slot)
		_slots.append(slot)
	var end := _slots[-1].position + small
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	var extent := end + Vector2(SIDE, BOTTOM)
	_panel.offset_left = -extent.x / 2.0
	_panel.offset_right = extent.x / 2.0
	_panel.offset_top = -extent.y / 2.0
	_panel.offset_bottom = extent.y / 2.0

	_add_label("Weapons", Vector2(SIDE, TOP - 28))
	_add_label("Quick access", Vector2(SIDE, items_y - 28))
	_add_label("Bag", Vector2(bag_x, TOP - 28))
	_words = _add_label("", Vector2(SIDE, items_y + 2 * step.y + 6))
	_words.add_theme_font_size_override("font_size", 14)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Sized while empty, or the label stays as wide as the whole line unwrapped.
	_words.size = Vector2(weapon.x, 90)

	_close = TextureRect.new()
	_close.texture = CLOSE
	_close.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_close.position = Vector2(extent.x - SIDE - CLOSE_SIZE + 6, 5)
	_close.size = Vector2.ONE * CLOSE_SIZE
	_panel.add_child(_close)

	_frame = Control.new()
	_frame.draw.connect(_draw_frame)
	_panel.add_child(_frame)

	_ghost = Control.new()
	_ghost.hide()
	_ghost.draw.connect(func() -> void:
		if _picked != -1:
			ItemSlot.draw_icon(_ghost, player.items[_picked].icon, Rect2(Vector2.ZERO, _ghost.size)))
	add_child(_ghost)


func _add_label(text: String, at: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 4)
	_panel.add_child(label)
	return label


func is_open() -> bool:
	return visible


func open() -> void:
	# Paused means another menu is open, or the phone is held upright.
	if visible or player == null or player.health <= 0.0 or get_tree().paused:
		return
	_let_go()
	_picked = -1
	show()
	_show_items()
	opened_changed.emit(true)


func close() -> void:
	if visible:
		hide()
		opened_changed.emit(false)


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
			_picked = -1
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
		_picked = -1
		_let_go()


func _press(at: Vector2) -> void:
	_down_at = at
	# Closed on letting go, or the mouse button still held would fire the gun.
	_closes = _is_way_out(at)
	if _closes:
		return
	var slot := _slot_at(at)
	if _picked == -1:
		_pick(slot)
	elif slot == _picked:
		_puts_back = true
	elif slot != -1 and _shift(_picked, _kept_inside(slot)):
		_pick(-1)
	else:
		_pick(slot)


func _move(at: Vector2) -> void:
	if _picked == -1 or _closes:
		return
	if not _dragging and at.distance_to(_down_at) > DRAG_START and _slot_at(_down_at) == _picked:
		_dragging = true
		_show_items()
		var cells := player.items[_picked].bag_size()
		_ghost.size = ItemSlot.room_of(cells, PIXEL, GAP)
		if cells == Vector2i.ONE:
			_ghost.size *= 1.25 # to show around a fingertip
		_ghost.show()
		_ghost.queue_redraw()
	_ghost.position = at - _ghost.size / 2.0
	if _dragging:
		_landing = _landing_at(at)
		_frame.queue_redraw()


func _release(at: Vector2) -> void:
	var closing := _closes and _is_way_out(at)
	if _dragging:
		var slot := _landing_at(at)
		if slot != -1 and slot != _picked:
			_shift(_picked, slot)
		_picked = -1
	elif _puts_back:
		_picked = -1
	_let_go()
	if closing:
		close()


## Forgets the finger. What was picked by a tap stays picked.
func _let_go() -> void:
	_finger = NOBODY
	_dragging = false
	_puts_back = false
	_closes = false
	_landing = -1
	_frame.queue_redraw()
	_ghost.hide()
	_show_items()


## On the close button or outside the panel.
func _is_way_out(at: Vector2) -> bool:
	return _close.get_global_rect().has_point(at) or not _panel.get_global_rect().has_point(at)


func _slot_at(at: Vector2) -> int:
	for i in _slots.size():
		if _slots[i].visible and _slots[i].get_global_rect().has_point(at):
			return i
	return -1


## The slot a dragged thing would land in: the one under the finger in the hotbar,
## and in the bag the one that puts the middle of the thing nearest the finger.
func _landing_at(at: Vector2) -> int:
	for i in Player.HOTBAR_SLOTS:
		if _slots[i].get_global_rect().has_point(at):
			return i
	var step := ItemSlot.size_of(false, PIXEL) + Vector2.ONE * GAP
	var corner := _slots[Player.HOTBAR_SLOTS].global_position
	var rows := Player.BAG_SLOTS / Player.BAG_COLUMNS
	if not Rect2(corner, Vector2(Player.BAG_COLUMNS, rows) * step).has_point(at):
		return -1
	var cells := player.items[_picked].bag_size()
	var cell := Vector2i(((at - corner) / step - Vector2(cells) / 2.0).round())
	cell = cell.clamp(Vector2i.ZERO, Vector2i(Player.BAG_COLUMNS, rows) - cells)
	return Player.HOTBAR_SLOTS + cell.y * Player.BAG_COLUMNS + cell.x


## For a tap on the last column or row, where a large thing would stick out.
func _kept_inside(slot: int) -> int:
	if slot < Player.HOTBAR_SLOTS:
		return slot
	var at := slot - Player.HOTBAR_SLOTS
	var room := Vector2i(Player.BAG_COLUMNS, Player.BAG_SLOTS / Player.BAG_COLUMNS) - player.items[_picked].bag_size()
	var cell := Vector2i(at % Player.BAG_COLUMNS, at / Player.BAG_COLUMNS).min(room)
	return Player.HOTBAR_SLOTS + cell.y * Player.BAG_COLUMNS + cell.x


func _draw_frame() -> void:
	if _landing == -1 or _picked == -1:
		return
	var covered := player.cells(_landing, player.items[_picked])
	var area := Rect2(_slots[_landing].position, Vector2.ZERO)
	for i in covered:
		area = area.merge(Rect2(_slots[i].position, ItemSlot.size_of(i < Player.WEAPON_SLOTS, PIXEL)))
	var color := LANDS if player.can_move(_picked, _landing) else DOES_NOT_FIT
	_frame.draw_rect(area, Color(color, 0.25))
	_frame.draw_rect(area.grow(-PIXEL / 2.0), color, false, PIXEL)


func _pick(slot: int) -> void:
	_picked = slot if slot != -1 and player.items[slot] else -1
	_show_items()


func _shift(from: int, to: int) -> bool:
	var moved := player.move_item(from, to)
	if moved:
		# What is in hand is whatever the picked hotbar slot now holds.
		hotbar.select(hotbar.selected)
	return moved


func _show_items() -> void:
	if player == null:
		return
	# The cells of something large are one slot, but come apart while it is dragged,
	# to show the room it leaves.
	var picked_cells: Array[int] = []
	if _picked != -1:
		picked_cells = player.cells(_picked, player.items[_picked])
	var reachable := {}
	var hidden := {}
	for i in _slots.size():
		if _picked != -1 and player.can_move(_picked, i):
			for cell in player.cells(i, player.items[_picked]):
				reachable[cell] = true
		if player.items[i] and not (_dragging and i == _picked):
			for cell in player.cells(i, player.items[i]).slice(1):
				hidden[cell] = true
	for i in _slots.size():
		var item := player.items[i]
		var lifted := _dragging and i == _picked
		_slots[i].item = item
		_slots[i].visible = not hidden.has(i)
		_slots[i].chosen = i in picked_cells
		_slots[i].lifted = lifted
		if i >= Player.HOTBAR_SLOTS:
			_slots[i].cover(item.bag_size() if item and not lifted else Vector2i.ONE, GAP)
		var lit := _picked == -1 or i in picked_cells
		if not lit:
			lit = player.cells(i, item).any(func(cell: int) -> bool: return reachable.has(cell)) if item else reachable.has(i)
		_slots[i].modulate.a = 1.0 if lit else DIMMED
	_words.text = player.items[_picked].name if _picked != -1 else HINT
