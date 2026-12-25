class_name Inventory
extends Control
## The screen with what the player wears and carries. It opens with the bag button
## beside the hotbar or the I key, and pauses the game. Tabs at the top switch
## between the inventory and the player's health.
##
## The body is an outline with its parts colored by how hurt they are, and below it is
## how much energy, thirst and hunger are left. The Health tab shows it larger, with the
## health of each part. In the inventory it is on the left, with the slots for gear
## around it and the hotbar's own slots below. On the right is the room in each piece of gear that is worn. Drag a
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
## Where the body is on each tab, and how wide one pixel of its art.
const BODY_AT := {"Inventory": Vector2(119, 62), "Health": Vector2(402, 70)}
const BODY_PIXEL := {"Inventory": 2.25, "Health": 3.0}
## What is shown below the body, as an icon with numbers.
const BELOW_BODY: Array[String] = ["energy", "thirst", "hunger"]
const NUMBERS_WIDTH := 100.0
## The bar of each part on the Health tab, and the point on the body that its line
## goes to, in pixels of the art.
const BAR_AT := {"head": Vector2(620, 89), "torso": Vector2(620, 197), "arms": Vector2(120, 197), "legs": Vector2(120, 332)}
const BAR_SIZE := Vector2(220, 28)
const POINT_ON := {"head": Vector2(31, 11), "torso": Vector2(33, 47), "arms": Vector2(8, 47), "legs": Vector2(18, 92)}
## What stands below the bar of a limb with nothing left, by what it makes worse.
const LOSES := {
	"move_speed": "%d%% slower movement", "sprint": "No sprinting", "melee_damage": "%d%% less melee damage", "swing_speed": "%d%% slower swings", "accuracy": "%d%% worse gun accuracy",
}
const HEALTHY := Color("dfe3e0")
const HURT := Color("f0b93c")
const GONE := Color("5a2320")
## Where each slot for gear is, around the body.
const GEAR_AT := {
	"jacket": Vector2(27, 90), "shirt": Vector2(27, 172), "pants": Vector2(27, 254),
	"backpack": Vector2(278, 90), "vest": Vector2(278, 172),
}
const WEAPONS_AT := Vector2(91, 402)
const HANDS_AT := Vector2(215, 402)
## From the top of a heading down to the slots below it.
const HEADING_ROOM := 22.0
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
const WORDS_AT := Vector2(20, 12)
## Up to the tabs. Longer words get a second line, which just fits above the body.
const WORDS_WIDTH := 325.0
## A finger that moves less than this is tapping, not dragging.
const DRAG_START := 10.0
const DIMMED := 0.35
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
const BODY := {
	"head": preload("res://ui/body_head.png"), "torso": preload("res://ui/body_torso.png"),
	"arms": preload("res://ui/body_arms.png"), "legs": preload("res://ui/body_legs.png"),
}

var player: Player
var hotbar: Hotbar
## One of TABS.
var tab := TABS[0]

var _area: Control
var _close: TextureRect
var _body: Control
var _tabs := {}
var _inventory: Control
var _health: Control
## The bar of each part of the body on the Health tab.
var _bars := {}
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
		var label := _add_label(_area, TABS[i], Vector2(AREA.x / 2.0 + (i - TABS.size() / 2.0) * TAB_SIZE.x, TOP), TextSizes.BIG)
		label.size = TAB_SIZE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.draw.connect(_draw_tab.bind(label, TABS[i]))
		_tabs[TABS[i]] = label
	_close = _add_picture(_area, CLOSE, CLOSE_AT, Vector2.ONE * CLOSE_SIZE)
	_body = Control.new()
	_body.draw.connect(_draw_body)
	_area.add_child(_body)
	for part in BodyHealth.PARTS:
		_bars[part] = Rect2(BAR_AT[part], BAR_SIZE)

	_inventory = Control.new()
	_area.add_child(_inventory)
	for kind in Belongings.GEAR:
		var slot := _add_slot(_inventory, Belongings.slot(Belongings.slot_for(kind)), GEAR_AT[kind])
		slot.meant_for = MEANT_FOR[kind]
		var heading := _add_heading(_inventory, kind.capitalize(), GEAR_AT[kind] - Vector2(20, 0))
		heading.size.x = slot.size.x + 40
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var step := _step()
	for i in Belongings.HOTBAR_SLOTS:
		var is_weapon := i < Belongings.WEAPON_SLOTS
		var at := WEAPONS_AT + Vector2(0, i * step) if is_weapon else HANDS_AT + Vector2(0, (i - Belongings.WEAPON_SLOTS) * step)
		_add_slot(_inventory, Belongings.slot(i), at, is_weapon)
	_add_heading(_inventory, "Weapons", WEAPONS_AT)
	_add_heading(_inventory, "Hands", HANDS_AT)
	_rooms = Control.new()
	_inventory.add_child(_rooms)
	# Empty for now, as a label is never narrower than the words it had before it wrapped.
	_words = _add_label(_inventory, "", WORDS_AT, TextSizes.NOTE)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.size.x = WORDS_WIDTH
	_words.add_theme_constant_override("line_spacing", 0)
	_frame = Control.new()
	_frame.draw.connect(_draw_frame)
	_inventory.add_child(_frame)
	_ghost = Control.new()
	_ghost.hide()
	_ghost.draw.connect(func() -> void:
		var item := _picked_item()
		if item:
			ItemSlot.draw_item(_ghost, item, Rect2(Vector2.ZERO, _ghost.size), PIXEL, _lands_turned))
	_inventory.add_child(_ghost)

	_health = Control.new()
	_health.draw.connect(_draw_health)
	_area.add_child(_health)


## A few words that stand just above a slot whose corner is at `at`.
func _add_heading(to: Control, text: String, at: Vector2) -> Label:
	var label := _add_label(to, text, at - Vector2(0, HEADING_ROOM), TextSizes.NOTE)
	label.size.y = HEADING_ROOM - 3.0
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return label


func _add_label(to: Control, text: String, at: Vector2, font_size: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.theme_type_variation = font_size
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
	_body.position = BODY_AT[tab]
	_body.size = BODY["head"].get_size() * BODY_PIXEL[tab]
	_body.queue_redraw()
	for label: Label in _tabs.values():
		label.queue_redraw()
	_health.queue_redraw()
	_words.text = ""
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
		if _landing != Belongings.NOWHERE and player.move_item(_picked, _landing, _lands_turned):
			# What is in hand is whatever the picked hotbar slot now holds.
			hotbar.select(hotbar.selected)
	elif _picked != Belongings.NOWHERE:
		if Belongings.is_cell(_picked) and not player.turn_item(_picked):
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


## The player carries other things now.
func refresh() -> void:
	if visible:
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
			_add_heading(_rooms, gear.name, at)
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


## Pale when unhurt, then yellow and red, and dark when nothing is left.
func _color_of(part: String) -> Color:
	var share: float = player.body.left[part] / player.body.most[part]
	if share <= 0.0:
		return GONE
	return HURT.lerp(HEALTHY, share * 2.0 - 1.0) if share > 0.5 else DOES_NOT_FIT.lerp(HURT, share * 2.0)


## The outline, and below it an icon with numbers for what else keeps the player going.
func _draw_body() -> void:
	if player == null:
		return
	for part in BodyHealth.PARTS:
		_body.draw_texture_rect(BODY[part], Rect2(Vector2.ZERO, _body.size), false, _color_of(part))
	const ICON := 22.0
	var at := Vector2((_body.size.x - NUMBERS_WIDTH * BELOW_BODY.size()) / 2.0, _body.size.y + 8.0)
	for vital in BELOW_BODY:
		_body.draw_texture_rect(VitalBars.BARS[vital].icon, Rect2(at, Vector2.ONE * ICON), false)
		_write(_body, "%d/%d" % [ceili(player.get(vital)), roundi(player.get("max_" + vital))], Vector2(at.x + ICON + 4, TextSizes.baseline(at.y + ICON / 2.0, TextSizes.NOTE)), TextSizes.NOTE)
		at.x += NUMBERS_WIDTH


## The health of each part, with a line to where it is.
func _draw_health() -> void:
	if player == null:
		return
	for part in BodyHealth.PARTS:
		var bar: Rect2 = _bars[part]
		var on_body: Vector2 = BODY_AT["Health"] + POINT_ON[part] * BODY_PIXEL["Health"]
		var end := Vector2(bar.end.x if bar.end.x < on_body.x else bar.position.x, bar.get_center().y)
		_health.draw_line(end, on_body, Color(LANDS, 0.6), 1.5)
		_health.draw_rect(Rect2(on_body - Vector2.ONE * 3.0, Vector2.ONE * 6.0), LANDS)
		_write(_health, part.capitalize(), bar.position - Vector2(0, 8), TextSizes.BODY)
		_health.draw_rect(bar, VitalBars.OUTLINE)
		var inside := bar.grow(-PIXEL)
		_health.draw_rect(inside, VitalBars.BACK)
		inside.size.x *= player.body.left[part] / player.body.most[part]
		_health.draw_rect(inside, VitalBars.BARS["health"].color)
		_write(_health, "%d/%d" % [ceili(player.body.left[part]), roundi(player.body.most[part])], Vector2(bar.position.x, TextSizes.baseline(bar.get_center().y, TextSizes.BODY)), TextSizes.BODY, bar.size.x)
		if player.body.left[part] <= 0.0:
			var at := Vector2(bar.position.x, bar.end.y + 18)
			var worse: Dictionary = player.body.loses.get(part, {})
			for ability: String in worse:
				var words: String = LOSES[ability]
				_write(_health, words % roundi(worse[ability]) if words.contains("%") else words, at, TextSizes.NOTE)
				at.y += TextSizes.of(TextSizes.NOTE) * 1.25


## Writes with a dark edge, in the middle of `width` if one is given.
func _write(on: Control, text: String, at: Vector2, font_size: StringName, width := -1.0) -> void:
	var font := get_theme_default_font()
	var way := HORIZONTAL_ALIGNMENT_LEFT if width < 0.0 else HORIZONTAL_ALIGNMENT_CENTER
	on.draw_string_outline(font, at, text, way, width, TextSizes.of(font_size), 4, Color(0, 0, 0, 0.8))
	on.draw_string(font, at, text, way, width, TextSizes.of(font_size))
