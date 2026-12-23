class_name SettingsMenu
extends Control
## The gear button under the minimap, and the sidebar it opens at the right edge
## of the screen. Its Admin tab opens a second one, AdminMenu, to the right of the
## first, which moves over. The game shows beside them, and waits until they are
## closed.
##
## Close, the gear, a tap on the game or Escape closes them. The ` key goes
## straight to Admin.

signal touch_style_picked(id: String)
signal view_picked(first_person: bool)
signal opened_changed(open: bool)
## The sidebars take up more or less of the screen.
signal resized_sidebars

const WIDTH := 280.0
## Made by tools/make_controls.gd.
const GEAR := preload("res://ui/gear.png")
## Between the minimap and the gear.
const GEAR_GAP := 6.0

var open_button := TextureButton.new()
var settings := Sidebar.new("Settings", WIDTH)
var admin := AdminMenu.new()
var admin_tab := Sidebar.button("Admin")
## Touch control style -> the button that picks it.
var style_buttons := {}
## Whether it is first person -> the button that picks that view.
var view_buttons := {}

var name_field := LineEdit.new()
var invite_button := Sidebar.button("Invite a friend")
var invitation := Invitation.new()

var _sidebars := HBoxContainer.new()
## The game beside the sidebars. A tap on it closes them.
var _outside := Button.new()
## Fingers on the screen, by index.
var _fingers := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_outside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outside.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed"]:
		_outside.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_outside.pressed.connect(close)
	_outside.hide()
	add_child(_outside)

	# Over the game's part of the screen, so the button that opens also closes.
	open_button.name = "Gear"
	open_button.texture_normal = GEAR
	open_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	open_button.ignore_texture_size = true
	open_button.stretch_mode = TextureButton.STRETCH_SCALE
	open_button.focus_mode = Control.FOCUS_NONE
	open_button.size = GEAR.get_size() * TouchControls.PIXEL
	open_button.position = Minimap.CORNER + Vector2(0, Minimap.SIZE + GEAR_GAP)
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
	settings.close_pressed.connect(close)
	admin.close_pressed.connect(show_admin.bind(false))

	_add_friends()
	_add_controls()
	_add_placeholders()
	admin_tab.toggle_mode = true
	admin_tab.toggled.connect(show_admin)
	settings.bottom.add_child(admin_tab)


func _add_friends() -> void:
	settings.rows.add_child(Sidebar.heading("Play with friends"))
	var outcome := Sidebar.heading("")
	outcome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	invite_button.text = "Invite a friend" if can else "You are playing on your own"


func _add_controls() -> void:
	var styles := {}
	for id: String in TouchControls.STYLES:
		styles[id] = TouchControls.STYLES[id].name
	style_buttons = _add_choice("Touch controls", styles, touch_style_picked)
	view_buttons = _add_choice("View", { false: "From above", true: "First person" }, view_picked)


## A row of buttons of which one is pressed. `names` has the text for each value to
## pick, and `picked` is emitted with the value. Returns the button for each.
func _add_choice(title: String, names: Dictionary, picked: Signal) -> Dictionary:
	settings.rows.add_child(Sidebar.heading(title))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	settings.rows.add_child(line)
	var group := ButtonGroup.new()
	var buttons := {}
	for value: Variant in names:
		var pick := Sidebar.button(names[value])
		pick.name = str(value)
		pick.toggle_mode = true
		pick.button_group = group
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.pressed.connect(func() -> void: picked.emit(value))
		line.add_child(pick)
		buttons[value] = pick
	return buttons


## Settings the game has nothing behind yet. Mark asked for them, to see the menu
## take shape. Replace each with a real one as it comes.
func _add_placeholders() -> void:
	for group: Array in [["Sound", ["Music", "Effects"]], ["Graphics", ["Detail", "Blood"]], ["Game", ["Screen shake", "Units"]]]:
		settings.rows.add_child(Sidebar.heading(group[0]))
		for what: String in group[1]:
			var row := HBoxContainer.new()
			row.modulate.a = 0.5
			var label := Label.new()
			label.text = what
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			row.add_child(Sidebar.heading("Coming later"))
			settings.rows.add_child(row)


func is_open() -> bool:
	return _sidebars.visible


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func open() -> void:
	if is_open():
		return
	style_buttons[TouchControls.style].button_pressed = true
	view_buttons[FirstPerson.wanted].button_pressed = true
	_sidebars.show()
	_outside.show()
	opened_changed.emit(true)


func close() -> void:
	if not is_open():
		return
	show_admin(false)
	name_field.release_focus()
	_sidebars.hide()
	_outside.hide()
	opened_changed.emit(false)


## Opens or closes the second sidebar.
func show_admin(on: bool) -> void:
	admin_tab.set_pressed_no_signal(on)
	if admin.visible != on:
		admin.visible = on
		resized_sidebars.emit()


## How much of the screen's width the sidebars cover.
func covered() -> float:
	return _sidebars.get_combined_minimum_size().x if is_open() else 0.0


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
			admin_tab: func() -> void: show_admin(not admin.visible) }
	for button: BaseButton in ways:
		if button.is_visible_in_tree() and button.get_global_rect().has_point(event.position):
			ways[button].call()
			get_viewport().set_input_as_handled()
			return
	if is_open() and not _sidebars.get_global_rect().has_point(event.position):
		close()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_fingers.clear()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE and is_open():
			close()
		elif event.physical_keycode == KEY_QUOTELEFT:
			if is_open():
				close()
			else:
				open()
				show_admin(true)
		else:
			return
		get_viewport().set_input_as_handled()
