class_name InteractionMenu
extends Control
## A panel that opens over the game with something to do by hand, an Interaction. The
## game goes on around it, because a shared game cannot pause, and the player stands
## still meanwhile.
##
## open() shows one, with whatever it is about. `finished` tells once how it ended,
## and what follows, such as a door opening, is up to whoever opened it. close()
## breaks it off.

signal opened_changed(open: bool)
## `subject` is what was given to open(). `solved` is false when the player left.
signal finished(subject: Variant, solved: bool)

## How wide one pixel of the art is drawn.
const PIXEL := 2.0
const EXTENT := Interaction.SIZE * PIXEL
## Between the panel and the bottom of the screen.
const BELOW := 10.0
const CLOSE_SIZE := 48.0
## How long a solved one stays, so that it can be seen.
const SOLVED_TIME := 0.8
const CLOSE := preload("res://ui/close.png")
## Made by tools/make_interactions.gd.
const PANEL := preload("res://interactions/panel.png")

## The one that is open, or null.
var current: Interaction
var subject: Variant

var _panel := TextureRect.new()
var _view := SubViewport.new()
var _close := TextureRect.new()
var _words := Label.new()
## The fingers on the interaction, and MOUSE while its button is down.
var _down := {}
## The finger that went down on the close button.
var _closing := -1
var _solved_for := -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	hide()
	_panel.texture = PANEL
	_panel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_panel.set_anchors_preset(PRESET_CENTER_BOTTOM)
	_panel.offset_left = -EXTENT.x / 2.0
	_panel.offset_right = EXTENT.x / 2.0
	_panel.offset_top = -EXTENT.y - BELOW
	_panel.offset_bottom = -BELOW
	add_child(_panel)
	_view.size = Vector2i(Interaction.SIZE)
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.gui_disable_input = true
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var picture := TextureRect.new()
	picture.texture = _view.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.set_anchors_preset(PRESET_FULL_RECT)
	_panel.add_child(picture)
	_close.texture = CLOSE
	_close.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_close.size = Vector2.ONE * CLOSE_SIZE
	_close.position = Vector2(EXTENT.x - CLOSE_SIZE - 6, 6)
	_panel.add_child(_close)
	_words.position = Vector2(22, 14)
	_words.size = Vector2(EXTENT.x - CLOSE_SIZE - 40, 30)
	_words.add_theme_font_size_override("font_size", 18)
	_words.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_words.add_theme_constant_override("outline_size", 4)
	_panel.add_child(_words)


func is_open() -> bool:
	return current != null


## Shows an interaction, about anything that tells the caller which one it was.
func open(interaction: Interaction, about: Variant, by_touch: bool) -> void:
	close()
	current = interaction
	subject = about
	current.by_touch = by_touch
	current.size = Interaction.SIZE
	current.solved.connect(func() -> void: _solved_for = 0.0)
	_view.add_child(current)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_solved_for = -1.0
	_words.text = current.hint()
	show()
	opened_changed.emit(true)


## Puts it away. One that was not solved counts as left.
func close() -> void:
	if not is_open():
		return
	var was_solved := _solved_for >= 0.0
	var about: Variant = subject
	current.queue_free()
	current = null
	subject = null
	_down.clear()
	_closing = -1
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide()
	opened_changed.emit(false)
	finished.emit(about, was_solved)


func _process(delta: float) -> void:
	if not is_open():
		return
	current.step(delta, _pushed(KEY_A, KEY_D, KEY_W, KEY_S), _pushed(KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN))
	_words.text = current.hint()
	if _solved_for >= 0.0:
		_solved_for += delta
		if _solved_for >= SOLVED_TIME:
			close()


func _pushed(left: Key, right: Key, up: Key, down: Key) -> Vector2:
	var held := func(key: Key) -> float: return float(Input.is_physical_key_pressed(key))
	return Vector2(held.call(right) - held.call(left), held.call(down) - held.call(up))


## Everything is taken here, so that nothing behind the panel reacts, and every finger
## counts: Godot turns only the first into clicks.
func _input(event: InputEvent) -> void:
	if not is_open():
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		TouchControls.last_touch_msec = Time.get_ticks_msec()
		current.by_touch = true
		if event is InputEventScreenDrag:
			_drag(event.index, event.position)
		elif event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index, event.position, event.is_canceled())
	elif event is InputEventMouse:
		if not TouchControls.just_touched(event):
			current.by_touch = false
			_use_mouse(event)
	elif event is InputEventKey:
		current.by_touch = false
		if event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			close()
	else:
		return
	get_viewport().set_input_as_handled()


func _use_mouse(event: InputEventMouse) -> void:
	if event is InputEventMouseMotion:
		if _down.has(Interaction.MOUSE):
			_drag(Interaction.MOUSE, event.position)
		else:
			current.hover(_on_art(event.position))
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press(Interaction.MOUSE, event.position)
			else:
				_release(Interaction.MOUSE, event.position)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			current.wheel(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)


func _press(finger: int, at: Vector2) -> void:
	if _close.get_global_rect().has_point(at):
		_closing = finger
		return
	_down[finger] = true
	current.press(finger, _on_art(at), at.x < size.x / 2.0)


func _drag(finger: int, at: Vector2) -> void:
	if _down.has(finger):
		current.drag(finger, _on_art(at))


func _release(finger: int, at: Vector2, canceled := false) -> void:
	if finger == _closing:
		_closing = -1
		if not canceled and _close.get_global_rect().has_point(at):
			close()
	elif _down.erase(finger):
		current.release(finger)


## From the screen to the pixels of the art.
func _on_art(at: Vector2) -> Vector2:
	return (at - _panel.global_position) / PIXEL


func _notification(what: int) -> void:
	# A phone call, app switch or turned phone can swallow the finger-up event.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_PAUSED] and is_open():
		_closing = -1
		for finger: int in _down:
			current.release(finger)
		_down.clear()
