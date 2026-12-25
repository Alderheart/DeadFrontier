class_name FullMap
extends Control
## The map over the whole screen, with north up. A tap or click on the minimap, or M, opens
## and closes it. One finger or the mouse drags it, and two fingers or the wheel zoom.
## It shows the player and their friends, but never zombies.
##
## The streets around the player come from the WorldMap that the game already has. Those
## farther off are downloaded as they come into view, with only what this map draws.
## Like the minimap, it is first drawn flat and very small, and ui/minimap.gdshader turns that
## into pixel art. Both pictures are only drawn anew when something on them has changed.

signal opened_changed(open: bool)
## Somebody closed it to go on playing. Browsers only give the mouse away for a click or a key.
signal back_clicked

const PIXEL := Minimap.PIXEL
## World meters to one pixel of the map: when it opens, and the nearest and farthest zoom.
const METERS := 2.0
const NEAREST := 1.0
const FARTHEST := 5.0
## How much one step of the wheel zooms.
const WHEEL := 1.2
## The map is drawn in squares of this many chunks each way, the nearest to the middle first.
const CELL := 8
## Milliseconds a frame for reading and drawing it.
const BUDGET_MS := 7.0
## Tiles downloaded at once, and how many are kept before the farthest is forgotten.
const PARALLEL := 2
const KEPT := 20
## How long to wait before asking again for a tile that did not come, in milliseconds.
const RETRY := 5000
## Doors only show from this close.
const DOORS_FROM := 1.5
const EDGE := 12.0
const BUTTON := Vector2(120, Sidebar.ROW_HEIGHT)
const OWN := preload("res://ui/map_player.png")
const MOUSE := -1
const NOBODY := -2

var town: Town
var player: Player
var minimap: Minimap
## Says whether it may open now.
var can_open := func() -> bool: return true
## The backend's game, or empty without one.
var game_id := ""

## The place in the middle of the screen, and the zoom.
var middle := Vector2.ZERO
var meters := METERS

var _page := Control.new()
var _flat_picture := SubViewport.new()
var _flat := Node2D.new()
var _picture := SubViewport.new()
var _paint := TextureRect.new()
var _shown := TextureRect.new()
var _people := Control.new()
var _words := Label.new()
var _credit := Label.new()
var _close_button := Sidebar.button("Close")
var _find_button := Sidebar.button("Find me")
var _loader: MapLoader
var _prepared := false
## Tile -> its Sheet.
var _sheets := {}
var _loading := {}
var _failed := {}
var _drawing := false
## The world place, in map pixels, of the picture's first pixel.
var _corner := Vector2.ZERO
## What the picture was last drawn from.
var _drawn: Array = []
var _pieces := 0

## Fingers on the map -> where they are.
var _fingers := {}
## The finger that is on a button or on the minimap, and what it does when let go there.
var _presser := NOBODY
var _pressed: Control


## One map tile, as far as it is drawn.
class Sheet:
	var bounds := Rect2()
	## Holds the tile until all of it is drawn.
	var source: WorldMap
	## The squares still to draw.
	var cells: Array[Vector2i] = []
	## Each layer goes over the one before it on all sheets, as streets and buildings reach
	## over the edge of their square.
	var layers: Array = [[], [], []]
	## False if the backend was still looking up its buildings.
	var complete := true


func _ready() -> void:
	name = "FullMap"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_page.theme = Sidebar.look()
	_page.texture_filter = TEXTURE_FILTER_NEAREST
	_page.clip_contents = true
	_page.hide()
	add_child(_page)

	# The flat picture is inside the other, so it is drawn first.
	for picture: SubViewport in [_picture, _flat_picture]:
		picture.disable_3d = true
		picture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_page.add_child(_picture)
	_picture.add_child(_flat_picture)
	_flat_picture.transparent_bg = true
	var unblended := ShaderMaterial.new()
	unblended.shader = preload("res://ui/minimap_flat.gdshader")
	_flat.material = unblended
	_flat.draw.connect(_draw_flat)
	_flat_picture.add_child(_flat)
	_paint.texture = _flat_picture.get_texture()
	_paint.texture_filter = TEXTURE_FILTER_NEAREST
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://ui/minimap.gdshader")
	paint.set_shader_parameter("middle", Vector2.ZERO)
	paint.set_shader_parameter("radius", 1.0e6) # it fills the screen
	_paint.material = paint
	_picture.add_child(_paint)
	_shown.texture = _picture.get_texture()
	_shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_page.add_child(_shown)

	_people.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_people.draw.connect(_draw_people)
	_page.add_child(_people)
	var north := TextureRect.new()
	north.texture = Minimap.NORTH_ART
	north.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	north.size = Vector2.ONE * Minimap.PLATE * PIXEL
	north.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_KEEP_SIZE, int(EDGE))
	_page.add_child(north)
	for label: Label in [_words, _credit]:
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		label.add_theme_constant_override("outline_size", 6)
		_page.add_child(label)
	_words.add_theme_font_size_override("font_size", 16)
	_words.position = Vector2(EDGE, EDGE)
	_credit.add_theme_font_size_override("font_size", 11)
	_credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_close_button.add_theme_stylebox_override("normal", Sidebar._box(Color("b23c35"), Sidebar.EDGE))
	_close_button.add_theme_stylebox_override("hover", Sidebar._box(Color("b23c35"), Sidebar.EDGE))
	for button: Button in [_close_button, _find_button]:
		button.size = BUTTON
		_page.add_child(button)
	for part: Control in [_shown, _people, north, _words, _credit, _close_button, _find_button]:
		part.mouse_filter = MOUSE_FILTER_IGNORE # _input() handles all of it
	resized.connect(_lay_out)
	_lay_out()


func _lay_out() -> void:
	var pixels := Vector2i((size / PIXEL).ceil()) + Vector2i.ONE
	_picture.size = pixels
	_flat_picture.size = pixels
	_paint.size = pixels
	_shown.size = Vector2(pixels) * PIXEL
	_close_button.position = Vector2(size.x - BUTTON.x - EDGE, EDGE)
	_find_button.position = size - BUTTON - Vector2(EDGE, EDGE + 20.0)
	_credit.size = Vector2(size.x - EDGE * 2.0, 16)
	_credit.position = Vector2(EDGE, size.y - 22.0)
	_drawn = []


func is_open() -> bool:
	return _page.visible


## Opens with the player in the middle.
func open() -> void:
	if is_open() or town == null or town.world == null or not can_open.call():
		return
	_let_go()
	middle = _place_of(player)
	meters = METERS
	_credit.text = town.world.credit
	for at: Vector2i in _sheets.keys():
		if not _sheets[at].complete:
			_sheets.erase(at)
	_failed.clear()
	_page.show()
	opened_changed.emit(true)


func close() -> void:
	if not is_open():
		return
	_let_go()
	_page.hide()
	opened_changed.emit(false)


func _go_back() -> void:
	close()
	back_clicked.emit()


static func _place_of(someone: Node3D) -> Vector2:
	var at := someone.get_global_transform_interpolated().origin
	return Vector2(at.x, at.z)


## Where a place is on the screen.
func on_screen(place: Vector2) -> Vector2:
	return size / 2.0 + (place - middle) / meters * PIXEL


## What the screen shows, in world meters.
func view() -> Rect2:
	return Rect2(middle - size / 2.0 / PIXEL * meters, size / PIXEL * meters)


## Zooms so that the place under a spot on the screen stays there.
func zoom(times: float, spot: Vector2) -> void:
	var before := meters
	meters = clampf(meters / times, NEAREST, FARTHEST)
	middle += (spot - size / 2.0) / PIXEL * (before - meters)


# --- Fingers and the mouse ---

func _input(event: InputEvent) -> void:
	var finger := NOBODY
	var at := Vector2.INF
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		finger = event.index
		at = event.position
	elif event is InputEventMouse:
		at = event.position
		if not TouchControls.just_touched(event):
			finger = MOUSE
	else:
		return
	# In the middle of the game the mouse looks around, and is nowhere on the screen.
	if finger == MOUSE and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	var used := is_open()
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		if finger == NOBODY:
			# Godot mimics a mouse from the first finger.
			used = used or _on_minimap(at)
		elif event.pressed:
			used = _press(finger, at)
		else:
			used = _release(finger, at)
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		if finger == _presser and finger != NOBODY:
			used = true
		elif _fingers.has(finger):
			_drag(finger, at)
	elif event is InputEventMouseButton and event.pressed and is_open():
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(WHEEL, at)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(1.0 / WHEEL, at)
	if used:
		if finger >= 0:
			# TouchControls will not see it.
			TouchControls.last_touch_msec = Time.get_ticks_msec()
		get_viewport().set_input_as_handled()


func _on_minimap(at: Vector2) -> bool:
	return minimap != null and minimap.is_visible_in_tree() and minimap.modulate.a > 0.0 \
			and at.distance_to(minimap.get_global_rect().get_center()) < Minimap.SIZE / 2.0 and can_open.call()


## True if the finger is this map's.
func _press(finger: int, at: Vector2) -> bool:
	var target: Control = null
	if is_open():
		for button: Button in [_close_button, _find_button]:
			if button.visible and button.get_global_rect().has_point(at):
				target = button
	elif _on_minimap(at):
		target = minimap
	else:
		return false
	if target:
		_presser = finger
		_pressed = target
	else:
		_fingers[finger] = at
	return true


func _release(finger: int, at: Vector2) -> bool:
	if finger != _presser:
		return _fingers.erase(finger) or is_open()
	var target := _pressed
	_presser = NOBODY
	_pressed = null
	if target.get_global_rect().has_point(at):
		if target == minimap:
			open()
		elif target == _close_button:
			_go_back()
		else:
			middle = _place_of(player)
	return true


func _drag(finger: int, to: Vector2) -> void:
	var others := _fingers.keys().filter(func(other: int) -> bool: return other != finger)
	var from: Vector2 = _fingers[finger]
	_fingers[finger] = to
	if others.is_empty():
		middle -= (to - from) / PIXEL * meters
		return
	# Of more than two fingers, the first other one is what the distance is measured to.
	var still: Vector2 = _fingers[others[0]]
	middle -= (to - from) / 2.0 / PIXEL * meters
	zoom(maxf(to.distance_to(still), 1.0) / maxf(from.distance_to(still), 1.0), (to + still) / 2.0)


func _let_go() -> void:
	_fingers.clear()
	_presser = NOBODY
	_pressed = null


func _notification(what: int) -> void:
	# A phone call or app switch can swallow the finger-up event.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_let_go()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_M:
		if is_open():
			_go_back()
		else:
			open()
	elif event.physical_keycode == KEY_ESCAPE and is_open():
		close()
	else:
		return
	get_viewport().set_input_as_handled()


# --- Getting the map ---

func _process(_delta: float) -> void:
	if not is_open():
		return
	_find_button.visible = not Rect2(Vector2.ZERO, size).grow(-size.y / 4.0).has_point(on_screen(_place_of(player)))
	_gather()
	if not _drawing:
		_draw_sheets()
	_corner = (middle / meters - size / 2.0 / PIXEL).floor()
	_shown.position = (_corner - (middle / meters - size / 2.0 / PIXEL)) * PIXEL
	var drawn := [_corner, meters, _pieces, town.chunks.size()]
	if drawn != _drawn:
		_drawn = drawn
		_flat.queue_redraw()
		_paint.material.set_shader_parameter("corner", _corner)
		_flat_picture.render_target_update_mode = SubViewport.UPDATE_ONCE
		_picture.render_target_update_mode = SubViewport.UPDATE_ONCE
	_people.queue_redraw()


## Sees to it that every tile on the screen has a sheet or is on its way.
func _gather() -> void:
	var world := town.world
	if world.fixed:
		if _sheets.is_empty():
			_sheets[Vector2i.ZERO] = _sheet_of(world, Rect2())
		return
	var seen := world.tiles_for(view())
	var missing := 0
	var lost := 0
	for at in seen:
		if _sheets.has(at):
			missing += 0 if _sheets[at].cells.is_empty() or not _sheets[at].layers[1].is_empty() else 1
			continue
		if world.has_tile(at) and not _loading.has(at):
			_sheets[at] = _sheet_of(world, world.tile_rect_of(at))
			continue
		if Time.get_ticks_msec() - _failed.get(at, -RETRY) < RETRY:
			lost += 1
			continue
		missing += 1
		if _loading.size() < PARALLEL and not _loading.has(at):
			_load(at)
	_words.text = "Loading the map..." if missing else "Couldn't load all of the map." if lost else ""
	if _sheets.size() > maxi(KEPT, seen.size()):
		var farthest: Vector2i = _sheets.keys()[0]
		for at: Vector2i in _sheets:
			if _from_middle(_sheets[at].bounds) > _from_middle(_sheets[farthest].bounds):
				farthest = at
		_sheets.erase(farthest)


func _from_middle(area: Rect2) -> float:
	return area.get_center().distance_to(middle)


func _load(at: Vector2i) -> void:
	_loading[at] = true
	var got := await _read(at)
	_loading.erase(at)
	if got == null:
		_failed[at] = Time.get_ticks_msec()
	else:
		_sheets[at] = got


## Downloads and reads a tile. Null when it did not come.
func _read(at: Vector2i) -> Sheet:
	if _loader == null:
		_loader = MapLoader.new()
		add_child(_loader) # goes on while the game is paused
	if not _prepared:
		if not await _loader.prepare(game_id):
			return null
		_prepared = true
	var got := await _loader.outlines(at)
	if not got.ok:
		return null
	var budget := FrameBudget.new(get_tree(), BUDGET_MS)
	var tile := await VectorTile.decode(got.bytes, PackedStringArray(WorldMap.LAYERS), budget)
	var source := WorldMap.new(town.world.lat, town.world.lon)
	source.only_outlines = true
	var overture: Variant = got.get("overture", {})
	if not overture is Dictionary:
		overture = {}
	await source.add_tile(at, tile, budget, [], overture)
	var sheet := _sheet_of(source, source.tile_rect_of(at))
	sheet.complete = game_id.is_empty() or overture.get("available", false) == true
	return sheet


## A sheet with everything still to draw. Without bounds, it covers all that the world has.
func _sheet_of(source: WorldMap, bounds: Rect2) -> Sheet:
	var sheet := Sheet.new()
	sheet.source = source
	if not bounds.has_area():
		for filed: Dictionary in [source._chunk_roads, source._chunk_areas, source._chunk_buildings]:
			for chunk: Vector2i in filed:
				bounds = WorldMap.chunk_rect(chunk) if not bounds.has_area() else bounds.merge(WorldMap.chunk_rect(chunk))
	sheet.bounds = bounds
	var side := WorldMap.CHUNK_SIZE * CELL
	var low := Vector2i((bounds.position / side).floor())
	var high := Vector2i((bounds.end / side).floor())
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			sheet.cells.append(Vector2i(x, y))
	return sheet


## Draws squares, the nearest to the middle of the screen first, until none are left.
func _draw_sheets() -> void:
	_drawing = true
	var budget := FrameBudget.new(get_tree(), BUDGET_MS)
	var side := WorldMap.CHUNK_SIZE * CELL
	while true:
		var best: Sheet = null
		var cell := Vector2i.ZERO
		var nearest := INF
		for sheet: Sheet in _sheets.values():
			for each in sheet.cells:
				var far := ((Vector2(each) + Vector2(0.5, 0.5)) * side).distance_to(middle)
				if far < nearest:
					nearest = far
					best = sheet
					cell = each
		if best == null:
			break
		best.cells.erase(cell)
		await _draw_cell(best, cell, budget)
		if best.cells.is_empty():
			best.source = null
	_drawing = false


func _draw_cell(sheet: Sheet, cell: Vector2i, budget: FrameBudget) -> void:
	var source := sheet.source
	var layers: Array[FlatMap] = [FlatMap.new(), FlatMap.new(), FlatMap.new()]
	for x in CELL:
		for y in CELL:
			var chunk := cell * CELL + Vector2i(x, y)
			if not sheet.bounds.intersects(WorldMap.chunk_rect(chunk)):
				continue
			layers[0].add_ground(source, chunk)
			layers[1].add_roads(source, chunk)
			layers[2].add_buildings(source, chunk)
			await budget.check()
	for i in layers.size():
		var mesh := layers[i].mesh()
		if mesh:
			sheet.layers[i].append(mesh)
	_pieces += 1


# --- Drawing ---

func _draw_flat() -> void:
	_flat.draw_set_transform(-_corner, 0.0, Vector2.ONE / meters)
	var seen := view().grow(meters * 2.0)
	for layer in 3:
		for sheet: Sheet in _sheets.values():
			for mesh: ArrayMesh in sheet.layers[layer]:
				if seen.intersects(Minimap._flat_bounds(mesh)):
					_flat.draw_mesh(mesh, null)
	if meters <= DOORS_FROM:
		for chunk: MapChunk in town.chunks.values():
			if chunk.minimap_doors and seen.intersects(Minimap._flat_bounds(chunk.minimap_doors)):
				_flat.draw_mesh(chunk.minimap_doors, null)


func _draw_people() -> void:
	for other: OtherPlayer in get_tree().get_nodes_in_group("other_players"):
		var way := other.model.facing()
		_draw_arrow(Minimap.FRIEND, other, Vector2.UP.angle_to(Vector2(way.x, way.z)))
	_draw_arrow(OWN, player, -get_viewport().get_camera_3d().global_rotation.y)


func _draw_arrow(art: Texture2D, someone: Node3D, turn: float) -> void:
	var extent := art.get_size() * PIXEL
	_people.draw_set_transform(on_screen(_place_of(someone)), turn)
	_people.draw_texture_rect(art, Rect2(-extent / 2.0, extent), false)
	_people.draw_set_transform(Vector2.ZERO)
