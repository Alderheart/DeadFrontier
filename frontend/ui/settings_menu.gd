class_name SettingsMenu
extends Control
## The gear button under the minimap and the small EscapeMenu that it or Escape
## opens. From there the settings open, a sidebar at the right edge of the screen.
## Its Admin tab opens a second one, AdminMenu, to the right of the first, which
## moves over. The game shows beside them, and waits until all are closed.
##
## Close, the gear, a tap on the game or Escape goes back to the game from any of
## them. The ` key goes straight to Admin.

signal opened_changed(open: bool)
## Somebody clicked to go on playing. Browsers only give the mouse away on a click.
signal back_clicked
signal footsteps_changed(percent: float)

const WIDTH := 280.0
const BUTTON_SIZE := 44.0
const BUTTON_AT := Minimap.CORNER + Vector2(0, Minimap.SIZE + 5)
## Over the game while the small menu is open.
const DIM := Color(0, 0, 0, 0.35)
## An Escape this soon after the browser let go of the mouse, in milliseconds, is
## the one that did it, and must not close the menu that it opened.
const SAME_PRESS := 300

var open_button := TextureButton.new()
var menu := EscapeMenu.new()
var settings := Sidebar.new("Settings", WIDTH)
var admin := AdminMenu.new()
var admin_tab := Sidebar.button("Admin")
var look_speed := HSlider.new()
var fog_distance := HSlider.new()

var name_field := LineEdit.new()
var invite_button := Sidebar.button("Invite a friend")
var invitation := Invitation.new()

var _sidebars := HBoxContainer.new()
var _dim := ColorRect.new()
## The game beside the menu and sidebars. A tap on it closes them.
var _outside := Button.new()
## Fingers on the screen, by index.
var _fingers := {}
var _mouse_lost_at := -SAME_PRESS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_dim.color = DIM
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.hide()
	add_child(_dim)
	_outside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outside.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed"]:
		_outside.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_outside.pressed.connect(_go_back)
	_outside.hide()
	add_child(_outside)

	# Over the game's part of the screen, so the button that opens also closes.
	open_button.name = "Gear"
	open_button.focus_mode = Control.FOCUS_NONE
	open_button.size = Vector2.ONE * BUTTON_SIZE
	open_button.position = BUTTON_AT
	open_button.tooltip_text = "Settings"
	open_button.draw.connect(_draw_settings)
	open_button.mouse_entered.connect(open_button.queue_redraw)
	open_button.mouse_exited.connect(open_button.queue_redraw)
	opened_changed.connect(open_button.queue_redraw.unbind(1))
	open_button.pressed.connect(toggle)
	add_child(open_button)

	_sidebars.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_sidebars.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_sidebars.add_theme_constant_override("separation", 0)
	_sidebars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sidebars.hide()
	add_child(_sidebars)
	_sidebars.add_child(settings)
	_sidebars.add_child(admin)
	admin.hide()
	add_child(menu)
	menu.hide()
	menu.back_button.pressed.connect(_go_back)
	menu.settings_button.pressed.connect(open)
	settings.close_pressed.connect(_go_back)
	admin.close_pressed.connect(show_admin.bind(false))

	_add_friends()
	_add_controls()
	_add_volume("Sound", "volume", 80.0, _set_volume)
	_add_volume("Footsteps", "footsteps", 65.0, footsteps_changed.emit)
	admin_tab.toggle_mode = true
	admin_tab.toggled.connect(show_admin)
	settings.bottom.add_child(admin_tab)


func _draw_settings() -> void:
	var active := is_open() or open_button.is_hovered()
	var ink := ItemSlot.ACCENT if active else Color("f0dbc1")
	var tile := Rect2(3, 3, 38, 38)
	open_button.draw_rect(tile, Color("211c17da"))
	open_button.draw_rect(tile.grow(-0.5), Color(ink, 0.6), false)
	for i in 3:
		var y := 15 + i * 7
		var x: int = [18, 27, 21][i]
		open_button.draw_rect(Rect2(12, y, 20, 1), ink)
		open_button.draw_rect(Rect2(x - 1, y - 2, 3, 5), ink)


func _add_friends() -> void:
	settings.rows.add_child(Sidebar.heading("Play with friends"))
	var outcome := Sidebar.heading("")
	outcome.hide()
	name_field.placeholder_text = "Your name"
	name_field.text = PlayerName.get_own()
	name_field.max_length = PlayerName.LONGEST
	name_field.custom_minimum_size.y = Sidebar.ROW_HEIGHT
	name_field.text_changed.connect(PlayerName.set_own)
	name_field.text_submitted.connect(func(_text: String) -> void: name_field.release_focus())
	settings.rows.add_child(name_field)
	settings.rows.add_child(invite_button)
	settings.rows.add_child(outcome)
	can_invite(false)
	add_child(invitation)
	invite_button.pressed.connect(invitation.send)
	invitation.told.connect(func(text: String) -> void:
		outcome.text = text
		outcome.show())


## There is nobody to invite to a game that only this phone has.
func can_invite(can: bool) -> void:
	invite_button.disabled = not can
	invite_button.text = "Invite a friend" if can else "Playing on your own"


func _add_controls() -> void:
	_add_slider(look_speed, FirstPerson.SLOWEST, FirstPerson.FASTEST, 0.1, FirstPerson.look_speed, FirstPerson.set_look_speed,
			func(speed: float) -> String: return "Look speed: %d%%" % roundi(speed * 100.0))
	# Finer near its low end, where ten meters are a great deal.
	fog_distance.exp_edit = true
	_add_slider(fog_distance, FirstPerson.FOG_NEAREST, FirstPerson.FOG_FARTHEST, 1.0, FirstPerson.fog_distance, FirstPerson.set_fog_distance,
			func(meters: float) -> String: return "View distance: %d m" % roundi(meters))


## Adds a slider under words that say what it is set to.
func _add_slider(slider: HSlider, least: float, most: float, step: float, now: float, changes: Callable, says: Callable) -> void:
	var words := Sidebar.heading("")
	settings.rows.add_child(words)
	slider.min_value = least
	slider.max_value = most
	slider.step = step
	slider.custom_minimum_size.y = Sidebar.ROW_HEIGHT
	slider.focus_mode = Control.FOCUS_NONE
	slider.value = now
	words.text = says.call(slider.value)
	slider.value_changed.connect(func(value: float) -> void:
		changes.call(value)
		words.text = says.call(value))
	settings.rows.add_child(slider)


func _add_volume(label: String, key: String, default_value: float, apply: Callable) -> void:
	var slider := HSlider.new()
	var saved := ConfigFile.new()
	saved.load(TouchControls.SETTINGS)
	var percent: Variant = saved.get_value("audio", key, default_value)
	_add_slider(slider, 0.0, 100.0, 1.0, percent if percent is float else default_value, apply,
			func(value: float) -> String: return "%s: %d%%" % [label, int(value)])
	apply.call(slider.value)
	slider.value_changed.connect(func(value: float) -> void:
		saved.load(TouchControls.SETTINGS)
		saved.set_value("audio", key, value)
		saved.save(TouchControls.SETTINGS))


func _set_volume(value: float) -> void:
	AudioServer.set_bus_mute(0, value == 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value, 1.0) / 100.0))


## True while the small menu or the settings are open.
func is_open() -> bool:
	return menu.visible or _sidebars.visible


func toggle() -> void:
	if is_open():
		close()
	else:
		open_menu()


## Opens the small menu.
func open_menu() -> void:
	if is_open():
		return
	menu.show()
	_dim.show()
	_outside.show()
	opened_changed.emit(true)


## In a browser, Escape takes the mouse back from the game, and most browsers keep
## the key itself. So losing the mouse has to count as pressing it.
func on_mouse_lost() -> void:
	_mouse_lost_at = Time.get_ticks_msec()
	open_menu()


## Opens the settings, in place of the small menu.
func open() -> void:
	if _sidebars.visible:
		return
	var was_open := is_open()
	menu.hide()
	_dim.hide()
	_sidebars.show()
	_outside.show()
	if not was_open:
		opened_changed.emit(true)


func close() -> void:
	if not is_open():
		return
	show_admin(false)
	name_field.release_focus()
	menu.hide()
	_dim.hide()
	_sidebars.hide()
	_outside.hide()
	opened_changed.emit(false)


func _go_back() -> void:
	close()
	back_clicked.emit()


## Opens or closes the second sidebar.
func show_admin(on: bool) -> void:
	admin_tab.set_pressed_no_signal(on)
	admin.visible = on


## Godot turns only the first finger into clicks. With a thumb still on a stick,
## or a touch whose end the browser never sent, no button would work, so the ways
## in and out are pressed here.
func _input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch:
		return
	if not event.pressed:
		_fingers.erase(event.index)
		return
	var others := not _fingers.is_empty() and not _fingers.has(event.index)
	_fingers[event.index] = true
	if not others:
		return
	var ways := { open_button: toggle, settings.close_button: close, admin.close_button: show_admin.bind(false),
			admin_tab: func() -> void: show_admin(not admin.visible),
			menu.back_button: close, menu.settings_button: open }
	for button: BaseButton in ways:
		if button.is_visible_in_tree() and button.get_global_rect().has_point(event.position):
			ways[button].call()
			get_viewport().set_input_as_handled()
			return
	var shown: Control = menu if menu.visible else _sidebars
	if is_open() and not shown.get_global_rect().has_point(event.position):
		close()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_fingers.clear()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		# The gear is away while the inventory is open, and then Escape closes that.
		if event.physical_keycode == KEY_ESCAPE and open_button.visible:
			if Time.get_ticks_msec() - _mouse_lost_at >= SAME_PRESS:
				toggle()
		elif event.physical_keycode == KEY_QUOTELEFT:
			if _sidebars.visible:
				close()
			else:
				open()
				show_admin(true)
		else:
			return
		get_viewport().set_input_as_handled()
