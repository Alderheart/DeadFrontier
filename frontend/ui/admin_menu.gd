class_name AdminMenu
extends Control
## Testing tools. Opens with the ` key or the Admin button at the top right, which
## turns into a Close button. There is another in the menu. Pauses the game while
## open.
##
## "Go to" takes an address or "lat, lon" and starts a run there.

signal go_to(lat: float, lon: float, place: String)
signal clear_zombies
signal item_picked(item: Item)
signal touch_style_picked(id: String)
signal body_picked(id: String)
signal opened_changed(open: bool)

## Survives restarts and teleports.
static var invincible := false

## Returns a line about the world, shown at the bottom.
var info: Callable
var open_button: Button
var close_button: Button
## Touch control style -> the button that picks it.
var style_buttons := {}
## Who the player can be -> the button that picks them.
var body_buttons := {}
## Item id -> the button that gives it.
var item_buttons := {}

var _items: Array[Item] = []
var _panel: Control
var _field: LineEdit
var _go: Button
var _status: Label
var _info: Label
var _force: HSlider
var _geocoder: Geocoder
var _busy := false
var _page_box := -1
## Fingers on the screen, by index.
var _fingers := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_geocoder = Geocoder.new()
	add_child(_geocoder)

	open_button = Button.new()
	open_button.text = "Admin"
	open_button.focus_mode = Control.FOCUS_NONE
	open_button.anchor_left = 1.0
	open_button.anchor_right = 1.0
	open_button.offset_left = -96.0
	open_button.offset_right = -16.0
	open_button.offset_top = 14.0
	open_button.offset_bottom = 54.0
	open_button.visible = false
	open_button.pressed.connect(toggle)

	_panel = ColorRect.new()
	_panel.color = Color(0, 0, 0, 0.55)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.visible = false
	add_child(_panel)
	# Over the dimmed screen, so the button that opened the menu also closes it.
	add_child(open_button)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(center)
	var box := PanelContainer.new()
	center.add_child(box)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	box.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	rows.custom_minimum_size.x = 560
	margin.add_child(rows)

	var title := Label.new()
	title.text = "Admin"
	title.add_theme_font_size_override("font_size", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := HBoxContainer.new()
	rows.add_child(top)
	top.add_child(title)
	close_button = Button.new()
	close_button.text = "Close"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(130, 48)
	close_button.pressed.connect(toggle)
	_make_red(close_button)
	top.add_child(close_button)
	var prompt := Label.new()
	prompt.text = "Go to an address, or to a latitude, longitude:"
	rows.add_child(prompt)
	var line := HBoxContainer.new()
	rows.add_child(line)
	_field = LineEdit.new()
	_field.placeholder_text = "123 Main St, Pittsburgh   or   40.4406, -79.9959"
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.custom_minimum_size.y = 40
	_field.text_submitted.connect(func(_text: String) -> void: _search())
	line.add_child(_field)
	_go = Button.new()
	_go.text = "Go"
	_go.custom_minimum_size = Vector2(70, 40)
	_go.pressed.connect(_search)
	line.add_child(_go)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.modulate = Color(1, 0.85, 0.5)
	rows.add_child(_status)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	rows.add_child(buttons)
	var shield := CheckButton.new()
	shield.text = "Invincible"
	shield.button_pressed = invincible
	shield.toggled.connect(func(on: bool) -> void: invincible = on)
	buttons.add_child(shield)
	var clear := Button.new()
	clear.text = "Clear zombies"
	clear.pressed.connect(func() -> void:
		clear_zombies.emit()
		toggle())
	buttons.add_child(clear)
	var body_label := Label.new()
	body_label.text = "Play as:"
	buttons.add_child(body_label)
	var bodies := ButtonGroup.new()
	for id: String in PlayerModel.BODIES:
		var pick := Button.new()
		pick.name = id
		pick.text = PlayerModel.BODIES[id].name
		pick.toggle_mode = true
		pick.button_group = bodies
		pick.custom_minimum_size = Vector2(70, 40)
		pick.button_pressed = id == PlayerModel.body
		pick.pressed.connect(func() -> void: body_picked.emit(id))
		buttons.add_child(pick)
		body_buttons[id] = pick

	_add_items(rows)

	var styles := HBoxContainer.new()
	styles.add_theme_constant_override("separation", 10)
	rows.add_child(styles)
	var styles_label := Label.new()
	styles_label.text = "Touch controls:"
	styles.add_child(styles_label)
	var group := ButtonGroup.new()
	for id: String in TouchControls.STYLES:
		var pick := Button.new()
		pick.name = id
		pick.text = TouchControls.STYLES[id].name
		pick.toggle_mode = true
		pick.button_group = group
		pick.custom_minimum_size.y = 40
		pick.button_pressed = id == TouchControls.style
		pick.pressed.connect(func() -> void: touch_style_picked.emit(id))
		styles.add_child(pick)
		style_buttons[id] = pick

	var force := HBoxContainer.new()
	force.add_theme_constant_override("separation", 10)
	rows.add_child(force)
	var force_label := Label.new()
	force_label.custom_minimum_size.x = 190
	force.add_child(force_label)
	_force = HSlider.new()
	_force.max_value = 4.0
	_force.step = 0.25
	_force.custom_minimum_size.y = 40
	_force.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_force.size_flags_vertical = Control.SIZE_FILL
	_force.value = Ragdoll.force_scale
	var show_force := func(value: float) -> void:
		Ragdoll.force_scale = value
		force_label.text = "Death knockback: x%.2f" % value
	show_force.call(_force.value)
	_force.value_changed.connect(show_force)
	force.add_child(_force)

	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 13)
	_info.modulate = Color(1, 1, 1, 0.7)
	rows.add_child(_info)


## Buttons are barely darker than the menu, and closing it must be easy to find.
func _make_red(button: Button) -> void:
	for state: String in ["normal", "hover", "pressed"]:
		var back := StyleBoxFlat.new()
		back.bg_color = Color("8c2f2a") if state == "pressed" else Color("b23c35")
		button.add_theme_stylebox_override(state, back)


## A row of buttons that each give the player an item. It scrolls sideways, so the
## menu still fits on a phone when there are many.
func _add_items(rows: VBoxContainer) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	rows.add_child(line)
	var label := Label.new()
	label.text = "Give yourself:"
	line.add_child(label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# So a thumb that wobbles while tapping does not scroll instead.
	scroll.scroll_deadzone = 12
	line.add_child(scroll)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	scroll.add_child(buttons)
	_items = Item.all()
	for item in _items:
		var pick := Button.new()
		pick.name = item.id
		pick.icon = item.icon
		pick.expand_icon = true
		pick.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pick.custom_minimum_size = Vector2(130, 48)
		# Lets a drag that starts on a button reach the scrolling row.
		pick.mouse_filter = Control.MOUSE_FILTER_PASS
		pick.pressed.connect(item_picked.emit.bind(item))
		buttons.add_child(pick)
		item_buttons[item.id] = pick


## Shows a line in the menu until it is closed or something else is said.
func say(text: String) -> void:
	_status.text = text


func _exit_tree() -> void:
	# The page text box is outside the game, so it outlives the run.
	if _page_box == 1:
		JavaScriptBridge.eval("(() => { const e = document.getElementById('df-address'); if (e) { e.blur(); e.style.display = 'none'; e.value = ''; } })()", true)


func is_open() -> bool:
	return _panel.visible


func toggle() -> void:
	_panel.visible = not _panel.visible
	open_button.text = "Close" if _panel.visible else "Admin"
	if _panel.visible:
		_make_red(open_button)
	else:
		for state: String in ["normal", "hover", "pressed"]:
			open_button.remove_theme_stylebox_override(state)
	if _panel.visible:
		_status.text = ""
		_update_info()
		for item in _items:
			# The backend may have renamed a weapon since the menu was made.
			item_buttons[item.id].text = ServedStats.of(item.id).get("name", item.name)
		style_buttons[TouchControls.style].button_pressed = true
		if _uses_page_box():
			_place_page_box()
		else:
			_field.grab_focus()
	else:
		_field.release_focus()
		if _uses_page_box():
			JavaScriptBridge.eval("(() => { const e = document.getElementById('df-address'); if (e) { e.blur(); e.style.display = 'none'; } })()", true)
	opened_changed.emit(_panel.visible)


func _process(_delta: float) -> void:
	if _panel.visible and Engine.get_process_frames() % 30 == 0:
		_update_info()
	if _panel.visible and _uses_page_box():
		if Engine.get_process_frames() % 10 == 0:
			_place_page_box() # the phone keyboard can resize the page
		if bool(JavaScriptBridge.eval("window.dfAddressSubmit === true", true)):
			JavaScriptBridge.eval("window.dfAddressSubmit = false", true)
			_search()


func _update_info() -> void:
	_info.text = info.call() if info.is_valid() else ""


## Godot turns only the first finger into clicks. With a thumb still on a stick,
## or a touch whose end the browser never sent, no button would work, so these
## two are pressed here.
func _input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch:
		return
	if not event.pressed:
		_fingers.erase(event.index)
		return
	var others := not _fingers.is_empty() and not _fingers.has(event.index)
	_fingers[event.index] = true
	if others:
		for button: Button in [open_button, close_button]:
			if button.is_visible_in_tree() and button.get_global_rect().has_point(event.position):
				toggle()
				get_viewport().set_input_as_handled()
				return


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_fingers.clear()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_QUOTELEFT or (event.physical_keycode == KEY_ESCAPE and is_open()):
			toggle()
			get_viewport().set_input_as_handled()


## Phone browsers only bring up their keyboard for a real text box that the
## player taps, so on phones a page text box sits over the field.
func _uses_page_box() -> bool:
	if _page_box == -1:
		_page_box = 1 if OS.has_feature("web") and bool(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches", true)) else 0
	return _page_box == 1


func _place_page_box() -> void:
	var rect := get_viewport().get_screen_transform() * _field.get_global_rect()
	JavaScriptBridge.eval("""(() => {
		let e = document.getElementById('df-address');
		if (!e) {
			e = document.createElement('input');
			e.id = 'df-address';
			e.type = 'text';
			e.enterKeyHint = 'go';
			e.autocomplete = 'street-address';
			e.placeholder = 'Address, or lat, lon';
			Object.assign(e.style, { position: 'fixed', zIndex: 10, fontSize: '16px', boxSizing: 'border-box',
				padding: '0 8px', border: '1px solid #8a8a8a', borderRadius: '4px', background: '#1d1f22', color: '#eee' });
			e.addEventListener('keydown', (event) => {
				if (event.key === 'Enter') { window.dfAddressSubmit = true; e.blur(); }
			});
			document.body.appendChild(e);
			// The game swallows taps, so the box would keep the phone's keyboard
			// open over the menu.
			document.addEventListener('touchstart', (event) => {
				if (event.target !== e) e.blur();
			}, { capture: true, passive: true });
		}
		// Godot measures in canvas pixels, which may be device pixels.
		const canvas = document.querySelector('canvas');
		const box = canvas.getBoundingClientRect();
		const scale = box.width / canvas.width;
		Object.assign(e.style, { display: 'block', left: (box.left + %f * scale) + 'px', top: (box.top + %f * scale) + 'px',
			width: (%f * scale) + 'px', height: (%f * scale) + 'px' });
	})()""" % [rect.position.x, rect.position.y, rect.size.x, rect.size.y], true)


func _address() -> String:
	if _uses_page_box():
		var typed: Variant = JavaScriptBridge.eval("(document.getElementById('df-address') || {}).value || ''", true)
		return typed if typed is String else ""
	return _field.text


func _search() -> void:
	var text := _address()
	if _busy or text.strip_edges().is_empty():
		return
	_busy = true
	_go.disabled = true
	_status.text = "Looking it up..."
	var found: Dictionary = await _geocoder.find(text)
	_busy = false
	_go.disabled = false
	if not found.ok:
		_status.text = "Couldn't find that. Try adding the town, or type lat, lon."
		return
	_status.text = "Going to %s" % found.name
	go_to.emit(found.lat, found.lon, found.name)
