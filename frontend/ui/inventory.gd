class_name Inventory
extends Control
## Combined treatment, equipment and storage. All hit targets use panel coordinates.
##
## While the player searches a container (Belongings.found), its room is on the left instead
## of the body. A tap takes something out of it, and things can be dragged both ways.
signal opened_changed(open: bool)
## The player took something out of the open container, or put something in.
signal container_changed

const FIELD_FONT := preload("res://ui/field/label.tres")
const PIXEL := 1.875
const GAP := 2.0
const LEFT := 282.0
const RIGHT := LEFT + 10
const HEIGHT := 454.0
const WIDTH := RIGHT + 344.0
const CLOSE_SIZE := 44.0
const RESOURCES := {"energy": "ENERGY", "thirst": "HYDRATION", "hunger": "FOOD"}
const LOSES := {
	"move_speed": "%d%% slower movement", "sprint": "No sprinting", "melee_damage": "%d%% less melee damage", "swing_speed": "%d%% slower swings", "accuracy": "%d%% worse gun accuracy",
}
const HEALTHY := Color("e0d3be")
const HURT := Color("e5b96b")
const GONE := Color("d45f4e")
const GEAR_ORDER := ["shirt", "jacket", "vest", "pants", "backpack"]
const GEAR_ORIGIN := Vector2(RIGHT + 24, 70)
const QUICK_WIDTH := 296.0
const ROOMS_AT := Vector2(RIGHT + 100, 94)
## Where the room in a container begins, and the button that empties it.
const FOUND_TOP := 60.0
const TAKE_ALL := Rect2(16, HEIGHT - 58, LEFT - 32, 44)
## Between pockets, which do not connect.
const POCKET_GAP := 8.0
## A finger that moves less than this is tapping, not dragging.
const DRAG_START := 10.0
const DIMMED := 0.35
const LANDS := ItemSlot.ACCENT
const DOES_NOT_FIT := Color("e0483f")
const NOBODY := -1
const MOUSE := -2
## The icons that show faintly in empty slots.
const MEANT_FOR := {
	"backpack": preload("res://gear/backpack.png"), "vest": preload("res://gear/vest.png"), "jacket": preload("res://ui/slot_jacket.png"),
	"shirt": preload("res://gear/tshirt.png"), "pants": preload("res://gear/jeans.png"),
}
const CLOSE := preload("res://ui/field/close.svg")
const BODY := {
	"head": preload("res://ui/field/head.svg"), "torso": preload("res://ui/field/torso.svg"),
	"arms": preload("res://ui/field/arms.svg"), "legs": preload("res://ui/field/legs.svg"),
}

var player: Player
var hotbar: Hotbar
var _area: Control
var _close: TextureRect
var _body: Control
var _inventory: Control
var _part := ""
var _selected_supply := Belongings.NOWHERE
var _quick := Control.new()
var _storage := -1
var _storage_name: Label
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
var _summary: Label
## Changes to worn gear can change which pockets are available.
var _shown: Array[Item] = []
var _shown_found: Gear
## The place of the thing being touched or dragged.
var _picked := Belongings.NOWHERE
## Where it would land, and whether turned.
var _landing := Belongings.NOWHERE
var _lands_turned := false
## The finger being followed, MOUSE or NOBODY.
var _finger := NOBODY
var _down_at := Vector2.ZERO
var _dragging := false
var _drop_target := ""
var _last_vitals: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR
	hide()
	var shade := ColorRect.new()
	shade.color = Color("100b072b")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_area = Control.new()
	_area.set_anchors_preset(Control.PRESET_CENTER)
	_area.offset_left = -WIDTH / 2
	_area.offset_right = WIDTH / 2
	_area.offset_top = -HEIGHT / 2
	_area.offset_bottom = HEIGHT / 2
	add_child(_area)
	_area.draw.connect(_draw_panel)
	_close = _add_picture(_area, CLOSE, Vector2(WIDTH - CLOSE_SIZE, 0), Vector2.ONE * CLOSE_SIZE)
	_body = Control.new()
	_body.position = Vector2(14, 64)
	_body.size = Vector2(96, 225)
	_body.draw.connect(_draw_body)
	_area.add_child(_body)
	for i in BodyHealth.PARTS.size():
		_bars[BodyHealth.PARTS[i]] = Rect2(122, 70 + i * 54, 144, 44)

	_inventory = Control.new()
	_area.add_child(_inventory)
	for i in GEAR_ORDER.size():
		var kind: String = GEAR_ORDER[i]
		var at := GEAR_ORIGIN + Vector2(0, i * 65)
		var slot := _add_slot(_inventory, Belongings.slot(Belongings.slot_for(kind)), at)
		slot.meant_for = MEANT_FOR[kind]
		var heading := _add_label(_inventory, kind.to_upper(), at + Vector2(-20, -19), 12)
		heading.size.x = slot.size.x + 40
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quick.position = Vector2(roundf((WIDTH + RIGHT - QUICK_WIDTH) / 2), HEIGHT - 58)
	_inventory.add_child(_quick)
	var x := 0.0
	for i in Belongings.HOTBAR_SLOTS:
		var slot := _add_slot(_quick, Belongings.slot(i), Vector2(x, 0), i < Belongings.WEAPON_SLOTS)
		slot.number = i + 1
		x += slot.size.x + 8
	_rooms = Control.new()
	_inventory.add_child(_rooms)
	_summary = _add_label(_inventory, "", Vector2(RIGHT + 16, 12), 14)
	_summary.add_theme_color_override("font_color", LANDS)
	_storage_name = _add_label(_inventory, "", ROOMS_AT - Vector2(0, 34), 15)
	_storage_name.add_theme_color_override("font_color", LANDS)
	# Empty for now, as a label is never narrower than the words it had before it wrapped.
	_words = _add_label(_inventory, "", Vector2(ROOMS_AT.x, 335), 13)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.size.x = WIDTH - ROOMS_AT.x - 12
	_words.add_theme_constant_override("line_spacing", 0)
	_frame = Control.new()
	_frame.draw.connect(_draw_frame)
	_inventory.add_child(_frame)
	_ghost = Control.new()
	_ghost.texture_filter = TEXTURE_FILTER_NEAREST
	_ghost.hide()
	_ghost.draw.connect(func() -> void:
		var item := _picked_item()
		if item:
			ItemSlot.draw_item(_ghost, item, Rect2(Vector2.ZERO, _ghost.size), PIXEL, _lands_turned))
	_inventory.add_child(_ghost)

## In multiplayer the world keeps running behind the open menu.
func _process(_delta: float) -> void:
	if not visible or get_tree().paused or not player:
		return
	var vitals := [player.body.left.values(), player.body.most.values(), ceili(player.energy), ceili(player.thirst), ceili(player.hunger)]
	if vitals != _last_vitals:
		_last_vitals = vitals
		_body.queue_redraw()
		_area.queue_redraw()


func _add_label(to: Control, text: String, at: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", FIELD_FONT)
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("ede3d6"))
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
	_words.text = ""
	_part = ""
	_selected_supply = Belongings.NOWHERE
	_body.queue_redraw()
	_area.queue_redraw()
	opened_changed.emit(true)


func close() -> void:
	if visible:
		_let_go()
		hide()
		opened_changed.emit(false)


func _part_at(at: Vector2) -> String:
	for part: String in _bars:
		if _bars[part].has_point(at - _area.global_position):
			return part
	return ""


func _resource_rect(id: String) -> Rect2:
	return Rect2(16, 313 + RESOURCES.keys().find(id) * 45, LEFT - 32, 33)


func _is_searching() -> bool:
	return player != null and player.belongings.found != null


## Supplies can be dropped onto the same bars that show their effects.
func _target_at(at: Vector2) -> String:
	if _is_searching():
		return "" # they are not there now
	var part := _part_at(at)
	if not part.is_empty():
		return part
	for id in ["thirst", "hunger"]:
		if _resource_rect(id).has_point(at - _area.global_position):
			return id
	return ""


func _has_room(target: String) -> bool:
	if target in BodyHealth.PARTS:
		return player.body.left[target] < player.body.most[target]
	return player.get(target) < player.get("max_" + target)


func _apply(target: String, place: Vector3i) -> void:
	_selected_supply = Belongings.NOWHERE
	var supply := player.belongings.at(place) as Consumable
	if not supply or not supply.targets(target):
		_words.text = "Cannot use that here"
		return
	var is_medicine := supply.restores == "health"
	var used := player.treat(target, place) if is_medicine else player.consume(target, place)
	if used:
		hotbar.select(hotbar.selected)
		_words.text = "Treated " + target if is_medicine else "Used " + supply.name
		_part = ""
		_body.queue_redraw()
		_area.queue_redraw()
	else:
		_words.text = "No injury here" if is_medicine else "Already full"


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
	elif event is InputEventMouseMotion and _finger == NOBODY:
		var hovered := player.belongings.at(_place_at(event.position))
		_words.text = _describe(hovered) if hovered else ""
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
		if visible and (event.physical_keycode in [KEY_I, KEY_ESCAPE] or (event.physical_keycode == KEY_E and _is_searching())):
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
	_picked = _place_at(at)
	if _picked != _selected_supply and _target_at(at).is_empty():
		_selected_supply = Belongings.NOWHERE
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
		_selected_supply = Belongings.NOWHERE
		_dragging = true
		_show_items()
		_ghost.show()
	if _dragging:
		if item is Consumable:
			_drop_target = _target_at(at)
			_area.queue_redraw()
		_find_landing(at)
		_ghost.size = ItemSlot.room_of(item.extent_when(_lands_turned), PIXEL, GAP)
		_ghost.position = at - _area.global_position - _ghost.size / 2.0
		_ghost.queue_redraw()
		_frame.queue_redraw()


func _release(at: Vector2) -> void:
	if _dragging and _picked_item():
		_find_landing(at)
		if _picked_item() is Consumable and _target_at(at) != "":
			_apply(_target_at(at), _picked)
		elif _landing != Belongings.NOWHERE and player.move_item(_picked, _landing, _lands_turned):
			# What is in hand is whatever the picked hotbar slot now holds.
			hotbar.select(hotbar.selected)
			if _picked.x == Belongings.FOUND or _landing.x == Belongings.FOUND:
				container_changed.emit()
	elif _picked.x == Belongings.FOUND and _picked_item():
		_take([_picked])
	elif _picked != Belongings.NOWHERE and _picked_item():
		if not Belongings.is_cell(_picked) and _has_storage(_picked.x) and _place_at(at) == _picked:
			_select_storage(_picked.x)
			_words.text = ""
		elif _picked_item() is Consumable:
			if _selected_supply == _picked:
				_selected_supply = Belongings.NOWHERE
				# A second tap still lets long supplies turn in their pocket.
				if Belongings.is_cell(_picked) and _picked_item().bag_size().x != _picked_item().bag_size().y and not player.turn_item(_picked):
					_words.text = "There is no room to turn it."
			else:
				_selected_supply = _picked
		elif Belongings.is_cell(_picked) and not player.turn_item(_picked):
			_words.text = "There is no room to turn it."
	else:
		var target := _target_at(at)
		var part := "" if _is_searching() else _part_at(at)
		var on_take_all := func(spot: Vector2) -> bool: return TAKE_ALL.has_point(spot - _area.global_position)
		if _is_searching() and on_take_all.call(at) and on_take_all.call(_down_at):
			_take(player.belongings.found.contents.keys().map(func(corner: Vector2i) -> Vector3i: return Belongings.cell(Belongings.FOUND, corner)))
		if target != "" and target == _target_at(_down_at) and _selected_supply != Belongings.NOWHERE:
			_apply(target, _selected_supply)
		elif part != "" and part == _part_at(_down_at):
			_part = part
			_words.text = ""
			if player.body.left[part] <= 0:
				var penalties := PackedStringArray()
				for key: String in player.body.loses.get(part, {}):
					var words: String = LOSES[key]
					penalties.append(words % roundi(player.body.loses[part][key]) if words.contains("%") else words)
				_words.text = "  /  ".join(penalties)
		else:
			_selected_supply = Belongings.NOWHERE
		if _close.get_global_rect().has_point(_down_at) and _close.get_global_rect().has_point(at):
			close()
	_let_go()


## Takes these things out of the open container, as far as there is room.
func _take(places: Array) -> void:
	var left := places.filter(func(place: Vector3i) -> bool: return not player.take_found(place))
	hotbar.select(hotbar.selected)
	_words.text = "" if left.is_empty() else "There is no room for that." if left.size() == 1 else "There is no room for all of it."
	if left.size() < places.size():
		container_changed.emit()


## The player carries other things now.
func refresh() -> void:
	_selected_supply = Belongings.NOWHERE
	if visible:
		_let_go()


## Forgets the finger and what it held.
func _let_go() -> void:
	_finger = NOBODY
	_dragging = false
	_drop_target = ""
	_picked = Belongings.NOWHERE
	_landing = Belongings.NOWHERE
	_ghost.hide()
	_frame.queue_redraw()
	_show_items()


func _picked_item() -> Item:
	return player.belongings.at(_picked) if player else null


func _describe(item: Item) -> String:
	if item is Consumable:
		var stat: String = "HP" if item.restores == "health" else RESOURCES[item.restores]
		return "%s   /   +%d %s" % [item.name, item.amount, stat]
	var words := "%s   /   %d × %d" % [item.name, item.extent().x, item.extent().y]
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
	var target := _place_at(at)
	if target != Belongings.NOWHERE and not Belongings.is_cell(target) and _has_storage(target.x) and target.x != _picked.x and not player.belongings.fits(target, item):
		_select_storage(target.x)
		# A drop on the gear itself uses only empty space, never a swap.
		_landing = Belongings.NOWHERE
		var gear := player.belongings.gear_in(target.x)
		for turned: bool in [item.turned, not item.turned]:
			var extent := item.extent_when(turned)
			for corner in gear.cells_of_room():
				if gear.encloses(corner, extent) and gear.in_the_way(corner, extent).is_empty():
					_landing = Belongings.cell(target.x, corner)
					_lands_turned = turned
					return
		return
	_landing = _landing_at(at, item.extent())
	if _landing != Belongings.NOWHERE and not player.belongings.can_move(_picked, _landing, _lands_turned):
		var other := _landing_at(at, item.extent_when(not item.turned))
		if player.belongings.can_move(_picked, other, not item.turned):
			_landing = other
			_lands_turned = not item.turned


func _landing_at(at: Vector2, extent: Vector2i) -> Vector3i:
	for i in Belongings.SLOTS + 1:
		if i != Belongings.FOUND and _slots[Belongings.slot(i)].get_global_rect().has_point(at):
			return Belongings.slot(i)
		if i != _storage and i != Belongings.FOUND:
			continue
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


func _has_storage(index: int) -> bool:
	if index < Belongings.HOTBAR_SLOTS:
		return false
	var gear := player.belongings.gear_in(index)
	return gear != null and not gear.pockets.is_empty()


func _select_storage(index: int) -> void:
	if _storage == index:
		return
	_storage = index
	_lay_out_rooms()
	_show_items()


## Only the open garment owns visible cells. A dragged item still lives at
## its original place in Belongings while another garment is open.
func _lay_out_rooms() -> void:
	for place: Vector3i in _slots.keys():
		if Belongings.is_cell(place):
			_slots.erase(place)
	for old in _rooms.get_children():
		_rooms.remove_child(old)
		old.queue_free()
	if _is_searching():
		var room := player.belongings.found.pockets[0].size
		var corner := Vector2(roundf((LEFT - room.x * _step() + GAP) / 2.0), FOUND_TOP)
		for y in room.y:
			for x in room.x:
				_add_slot(_rooms, Belongings.cell(Belongings.FOUND, Vector2i(x, y)), corner + Vector2(x, y) * _step())
	if not _has_storage(_storage):
		_storage = -1
		for kind in GEAR_ORDER:
			var index := Belongings.slot_for(kind)
			if _has_storage(index):
				_storage = index
				break
	if _storage < 0:
		return
	var gear := player.belongings.gear_in(_storage)
	for pocket in gear.pockets:
		var corner := ROOMS_AT + Vector2(pocket.position) * _step() + _gaps_before(pocket, gear) * POCKET_GAP
		for y in pocket.size.y:
			for x in pocket.size.x:
				var cell := Vector2i(x, y)
				_add_slot(_rooms, Belongings.cell(_storage, pocket.position + cell), corner + Vector2(cell) * _step())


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
	if worn != _shown or player.belongings.found != _shown_found:
		_shown = worn
		_shown_found = player.belongings.found
		_lay_out_rooms()
	var capacity := 0
	var used := 0
	_body.visible = not _is_searching()
	_storage_name.text = "NO STORAGE"
	for gear: Gear in _shown:
		if gear == null:
			continue
		var room := 0
		var filled := 0
		for pocket in gear.pockets:
			room += pocket.get_area()
		for stored: Item in gear.contents.values():
			filled += stored.extent().x * stored.extent().y
		if _storage >= 0 and gear == player.belongings.gear_in(_storage):
			_storage_name.text = "%s    %d / %d" % [gear.name.to_upper(), filled, room]
		capacity += room
		used += filled
	_summary.text = "TOTAL STORAGE   %d / %d" % [used, capacity]
	_area.queue_redraw()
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
		slot.chosen = (_storage >= 0 and place == Belongings.slot(_storage)) or place == _picked or place == _selected_supply or (_picked == Belongings.NOWHERE and _selected_supply == Belongings.NOWHERE and place == Belongings.slot(hotbar.selected))
		if Belongings.is_cell(place):
			var extent := item.extent() if item and not lifted else Vector2i.ONE
			slot.cover(extent, GAP)
			for y in extent.y:
				for x in extent.x:
					if x + y > 0:
						hidden[place + Vector3i(0, x, y)] = true
		else:
			var is_wrong := _dragging and place != _picked and not _has_storage(place.x) and not player.belongings.fits(place, picked)
			slot.modulate.a = DIMMED if is_wrong else 1.0
	for place: Vector3i in _slots:
		_slots[place].visible = not hidden.has(place)


func _draw_panel() -> void:
	if not player:
		return
	for panel: Rect2 in [Rect2(0, 0, LEFT, HEIGHT), Rect2(RIGHT, 0, _area.size.x - RIGHT, _area.size.y)]:
		_area.draw_rect(panel.grow(2), Color("0b080666"))
		_area.draw_rect(panel, Color("191715f5"))
		_area.draw_rect(Rect2(panel.position, Vector2(panel.size.x, 42)), Color("362a21f5"))
		_area.draw_rect(panel.grow(-0.5), Color("83664e99"), false)
	if _is_searching():
		_draw_container()
	else:
		_draw_health()
	var divider := _area.size.y - 69
	_area.draw_line(Vector2(RIGHT + 14, divider), Vector2(_area.size.x - 14, divider), Color("53483e"))
	_area.draw_line(Vector2(ROOMS_AT.x - 12, 54), Vector2(ROOMS_AT.x - 12, divider - 12), Color("53483e"))


## What goes around the slots of the open container.
func _draw_container() -> void:
	var found := player.belongings.found
	_write(_area, found.name.to_upper(), Vector2(18, 27), 17)
	var is_empty := found.contents.is_empty()
	_area.draw_rect(TAKE_ALL, Color("2a2623") if is_empty else Color(LANDS, 0.17))
	_area.draw_rect(TAKE_ALL.grow(-0.5), Color("53483e") if is_empty else LANDS, false)
	_area.draw_string(FIELD_FONT, TAKE_ALL.position + Vector2(0, 28), "EMPTY" if is_empty else "TAKE ALL", HORIZONTAL_ALIGNMENT_CENTER, TAKE_ALL.size.x, 16, Color("8f8578") if is_empty else LANDS)


func _draw_health() -> void:
	_write(_area, "HP   %d / %d" % [ceili(player.health), roundi(player.max_health)], Vector2(18, 27), 17)
	var armor := String.num(player.belongings.protection(), 1).trim_suffix(".0")
	_area.draw_string(FIELD_FONT, Vector2(120, 26), "PROTECTION   %s%%" % armor, HORIZONTAL_ALIGNMENT_RIGHT, LEFT - 136, 13, LANDS)
	for part: String in _bars:
		var bar: Rect2 = _bars[part]
		var tint := _color_of(part)
		_area.draw_rect(bar, Color("2a2623"))
		var fill := bar
		fill.size.x *= player.body.left[part] / player.body.most[part]
		_area.draw_rect(fill, Color(LANDS if tint == HEALTHY else tint, 0.17))
		_area.draw_rect(Rect2(bar.position, Vector2(3, bar.size.y)), tint)
		_draw_supply_target(bar, part)
		if _drop_target.is_empty() and _selected_supply == Belongings.NOWHERE and _part == part:
			_area.draw_rect(bar.grow(-0.5), LANDS, false)
		_write(_area, part.to_upper(), bar.position + Vector2(10, 27), 14)
		var value := "%d / %d" % [ceili(player.body.left[part]), roundi(player.body.most[part])]
		_area.draw_string(FIELD_FONT, bar.position + Vector2(0, 27), value, HORIZONTAL_ALIGNMENT_RIGHT, bar.size.x - 12, 14, tint)
	for id: String in RESOURCES:
		var bar := _resource_rect(id)
		var y := bar.position.y
		var maximum: float = player.get("max_" + id)
		var current: float = player.get(id)
		var tint := VitalBars.ALERT if VitalBars.tint_for(id, player) == VitalBars.ALERT else LANDS
		_area.draw_rect(bar, Color("252320"))
		var fill := bar
		fill.size.x *= clampf(current / maximum, 0, 1)
		_area.draw_rect(fill, Color(tint, 0.2))
		_area.draw_texture_rect(VitalBars.BARS[id].icon, Rect2(25, y + 8, 16, 16), false, tint)
		_write(_area, RESOURCES[id], Vector2(50, y + 21), 13)
		_area.draw_string(FIELD_FONT, Vector2(16, y + 21), "%d / %d" % [ceili(current), roundi(maximum)], HORIZONTAL_ALIGNMENT_RIGHT, bar.size.x - 10, 14, tint)
		if id != "energy":
			_draw_supply_target(bar, id)


## Shows valid destinations while a supply is selected, or whether the current drop works.
func _draw_supply_target(bar: Rect2, target: String) -> void:
	if _drop_target == target:
		var dragged := _picked_item() as Consumable
		_area.draw_rect(bar.grow(-1), LANDS if dragged and dragged.targets(target) and _has_room(target) else DOES_NOT_FIT, false, 2)
	elif _drop_target.is_empty():
		var selected := player.belongings.at(_selected_supply) as Consumable
		if selected and selected.targets(target) and _has_room(target):
			_area.draw_rect(bar.grow(-0.5), LANDS, false)


func _color_of(part: String) -> Color:
	var share: float = player.body.left[part] / player.body.most[part]
	if share <= 0.0:
		return GONE
	return HURT.lerp(HEALTHY, share * 2.0 - 1.0) if share > 0.5 else DOES_NOT_FIT.lerp(HURT, share * 2.0)


func _draw_body() -> void:
	if player:
		for part in BodyHealth.PARTS:
			_body.draw_texture_rect(BODY[part], Rect2(Vector2.ZERO, _body.size), false, _color_of(part))


func _write(on: Control, text: String, at: Vector2, font_size: int) -> void:
	on.draw_string(FIELD_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
