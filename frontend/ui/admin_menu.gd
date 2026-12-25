class_name AdminMenu
extends Sidebar
## Testing tools, in a sidebar of their own that SettingsMenu opens. A button for
## each category at the top shows its rows below. To add a category, call
## _add_category() and fill the rows it returns.
##
## "Go" takes an address or "lat, lon" and starts a run there.

signal go_to(lat: float, lon: float, place: String)
signal clear_zombies
signal item_picked(item: Item)
signal body_picked(id: String)
signal hour_picked(hour: float)
## `make` returns the Interaction to try.
signal interaction_picked(make: Callable)
## `kind` is one of Vehicle.KINDS.
signal vehicle_picked(kind: String)

## Times of day with a button of their own.
const HOURS := { "Sunrise": 6.5, "Noon": 12.0, "Sunset": 17.5, "Midnight": 0.0 }

## Survives restarts and teleports.
static var invincible := false
## The category shown last, which survives them too.
static var category := "Items"

## Returns a line about the world, shown with the address.
var info: Callable
## What time it is in the run, once there is one.
var clock: DayClock
## Who the player can be -> the button that picks them.
var body_buttons := {}
## The name of an interaction -> the button that opens it.
var interaction_buttons := {}
## A kind of Vehicle -> the button that puts one near the player.
var vehicle_buttons := {}
## Item id -> the button that gives it.
var item_buttons := {}
## Category -> the button that shows it.
var category_buttons := {}
## One of HOURS -> its button.
var hour_buttons := {}
## The rows that change the building the player is in.
var building := BuildingPage.new()

## How tall the pictures of items can be. Enough for every weapon at its real size.
const PICTURE_HEIGHT := 48.0
## Between the items, and round the picture in each button.
const ITEM_GAP := 6.0
const ITEM_MARGIN := 6.0
## How large one pixel of a picture is drawn. As in the hotbar, and the same for all,
## so that each looks as big as it is next to the others.
const ITEM_SCALE := ItemSlot.WEAPON_SCALE * TouchControls.PIXEL

var _items: Array[Item] = []
## Category -> its rows.
var _pages := {}
var _tabs := GridContainer.new()
var _tab_group := ButtonGroup.new()
var _field: LineEdit
var _go: Button
var _status: Label
var _info: Label
var _force: HSlider
var _hour: HSlider
var _hour_label: Label
var _geocoder: Geocoder
var _busy := false
var _page_box := -1
## Whether the page has the text box yet. It outlives a run, and so this.
static var _box_made := false


func _init() -> void:
	super("Admin", 340.0)
	_geocoder = Geocoder.new()
	add_child(_geocoder)
	_tabs.columns = 2
	_tabs.add_theme_constant_override("h_separation", 6)
	_tabs.add_theme_constant_override("v_separation", 6)
	top.add_child(_tabs)
	_add_items(_add_category("Items"))
	_add_player(_add_category("Player"))
	_add_zombies(_add_category("Zombies"))
	_add_world(_add_category("World"))
	building.say = say
	building.rebuild_wanted.connect(go_to.emit)
	_add_category("Building").add_child(building)
	_add_interactions(_add_category("Minigames"))
	_add_vehicles(_add_category("Cars"))
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.modulate = Color(1, 0.85, 0.5)
	_status.hide()
	bottom.add_child(_status)
	visibility_changed.connect(_on_shown_or_hidden)
	show_category(category)


func _add_category(title: String) -> VBoxContainer:
	var pick := button(title)
	pick.toggle_mode = true
	pick.button_group = _tab_group
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.pressed.connect(show_category.bind(title))
	_tabs.add_child(pick)
	category_buttons[title] = pick
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	rows.add_child(page)
	_pages[title] = page
	return page


func show_category(title: String) -> void:
	category = title
	category_buttons[title].button_pressed = true
	for other: String in _pages:
		_pages[other].visible = other == title
	scroll.scroll_vertical = 0
	say("")
	_ready_field()


## A button for each item, which gives it to the player.
func _add_items(page: VBoxContainer) -> void:
	_items = Item.all()
	var grids := {}
	for title: String in ["Guns", "Melee", "Gear", "Other"]:
		var words := heading(title)
		var grid := HFlowContainer.new()
		grid.add_theme_constant_override("h_separation", int(ITEM_GAP))
		grid.add_theme_constant_override("v_separation", int(ITEM_GAP))
		page.add_child(words)
		page.add_child(grid)
		grids[title] = grid
	for item in _items:
		var pick := _item_button(item)
		pick.pressed.connect(item_picked.emit.bind(item))
		grids["Guns" if item is Gun else "Melee" if item is MeleeWeapon else "Gear" if item is Gear else "Other"].add_child(pick)
		item_buttons[item.id] = pick
	for grid: HFlowContainer in grids.values():
		if grid.get_child_count() == 0:
			page.get_child(grid.get_index() - 1).hide()
			grid.hide()


## Two fit side by side. Something too long for that at its real size, such as a
## rifle, gets the whole width instead of being drawn smaller than the rest.
func _item_button(item: Item) -> Button:
	var whole := custom_minimum_size.x - 40.0 # the sidebar's edges and scroll bar
	var half := floorf((whole - ITEM_GAP) / 2.0)
	var is_long := not item is Gear and item.icon.get_width() * ITEM_SCALE > half - ITEM_MARGIN * 2.0
	var pick := button(item.name)
	pick.name = item.id
	pick.theme_type_variation = TextSizes.SMALL
	pick.clip_text = true
	pick.custom_minimum_size = Vector2(whole if is_long else half, PICTURE_HEIGHT + 38.0)
	# Keeps the name below the picture.
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var box: StyleBox = theme.get_stylebox(state, "Button").duplicate()
		box.content_margin_top = PICTURE_HEIGHT + ITEM_MARGIN
		pick.add_theme_stylebox_override(state, box)
	var picture := Control.new()
	picture.name = "Picture"
	picture.position = Vector2.ONE * ITEM_MARGIN
	picture.size = Vector2(pick.custom_minimum_size.x - ITEM_MARGIN * 2.0, PICTURE_HEIGHT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.draw.connect(func() -> void:
		# Clothes are not drawn to the scale of the rest.
		ItemSlot.draw_icon(picture, item.icon, Rect2(Vector2.ZERO, picture.size), false, item.tint, INF if item is Gear else ITEM_SCALE))
	pick.add_child(picture)
	return pick


func _add_player(page: VBoxContainer) -> void:
	var shield := CheckButton.new()
	shield.text = "Invincible"
	shield.custom_minimum_size.y = ROW_HEIGHT
	shield.focus_mode = Control.FOCUS_NONE
	shield.button_pressed = invincible
	shield.toggled.connect(func(on: bool) -> void: invincible = on)
	page.add_child(shield)
	page.add_child(heading("Play as"))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	page.add_child(line)
	var bodies := ButtonGroup.new()
	for id: String in PlayerModel.BODIES:
		var pick := button(PlayerModel.BODIES[id].name)
		pick.name = id
		pick.toggle_mode = true
		pick.button_group = bodies
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.button_pressed = id == PlayerModel.body
		pick.pressed.connect(func() -> void: body_picked.emit(id))
		line.add_child(pick)
		body_buttons[id] = pick


func _add_zombies(page: VBoxContainer) -> void:
	var clear := button("Clear zombies")
	clear.pressed.connect(func() -> void:
		clear_zombies.emit()
		say("The zombies are gone."))
	page.add_child(clear)
	var force_label := heading("")
	page.add_child(force_label)
	_force = HSlider.new()
	_force.max_value = 4.0
	_force.step = 0.25
	_force.custom_minimum_size.y = 40
	_force.value = Ragdoll.force_scale
	var show_force := func(value: float) -> void:
		Ragdoll.force_scale = value
		force_label.text = "Death knockback: x%.2f" % value
	show_force.call(_force.value)
	_force.value_changed.connect(show_force)
	page.add_child(_force)
	page.add_child(heading("Appearance preview"))
	page.add_child(preload("res://ui/zombie_preview.gd").new())


func _add_world(page: VBoxContainer) -> void:
	page.add_child(heading("Go to an address or lat, lon"))
	var line := HBoxContainer.new()
	page.add_child(line)
	_field = LineEdit.new()
	_field.placeholder_text = "12 Main St, Chicago"
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.custom_minimum_size.y = ROW_HEIGHT
	_field.text_submitted.connect(func(_text: String) -> void: _search())
	line.add_child(_field)
	_go = button("Go")
	_go.custom_minimum_size.x = 64
	_go.pressed.connect(_search)
	line.add_child(_go)
	_hour_label = heading("Time of day")
	page.add_child(_hour_label)
	_hour = HSlider.new()
	_hour.max_value = 23.75
	_hour.step = 0.25
	_hour.custom_minimum_size.y = 40
	_hour.value_changed.connect(func(value: float) -> void:
		hour_picked.emit(value)
		_show_time())
	page.add_child(_hour)
	var hours := GridContainer.new()
	hours.columns = 2
	hours.add_theme_constant_override("h_separation", 6)
	hours.add_theme_constant_override("v_separation", 6)
	page.add_child(hours)
	for title: String in HOURS:
		var pick := button(title)
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.pressed.connect(func() -> void:
			hour_picked.emit(HOURS[title])
			_show_time())
		hours.add_child(pick)
		hour_buttons[title] = pick
	_info = heading("")
	page.add_child(_info)


## For trying each one, as nothing in the world opens them yet.
func _add_interactions(page: VBoxContainer) -> void:
	var add := func(to: Control, title: String, words: String, make: Callable) -> void:
		var pick := button(words)
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.pressed.connect(func() -> void: interaction_picked.emit(make))
		to.add_child(pick)
		interaction_buttons[title] = pick
	page.add_child(heading("Pick a lock, from easy to hard"))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	page.add_child(line)
	for level in range(1, LockPuzzle.LEVELS.size() + 1):
		add.call(line, "Lock %d" % level, str(level), func() -> Interaction: return LockPicking.new(level, randi()))
	page.add_child(heading("Start a car"))
	add.call(page, "Car key", "Car key", func() -> Interaction: return CarKey.new())


func _add_vehicles(page: VBoxContainer) -> void:
	page.add_child(heading("Put a working car near you, locked"))
	for kind: String in Vehicle.KINDS:
		var pick := button(Vehicle.KINDS[kind])
		pick.pressed.connect(func() -> void: vehicle_picked.emit(kind))
		page.add_child(pick)
		vehicle_buttons[kind] = pick
	page.add_child(heading("Pick the lock to get in. The lock pick is under Items."))


## Shows a line in the menu until something else is said or shown.
func say(text: String) -> void:
	if _status:
		_status.text = text
		_status.visible = not text.is_empty()


func _exit_tree() -> void:
	# The page text box is outside the game, so it outlives the run.
	if _page_box == 1:
		JavaScriptBridge.eval("(() => { const e = document.getElementById('df-address'); if (e) { e.blur(); e.style.display = 'none'; e.value = ''; } })()", true)


func _on_shown_or_hidden() -> void:
	if is_visible_in_tree():
		say("")
		_update_info()
		for item in _items:
			# The backend may have renamed a weapon since the menu was made.
			item_buttons[item.id].text = ServedStats.of(item.id).get("name", item.name)
	_ready_field()


## Makes the address ready to type in when it is on screen, and puts it away when not.
func _ready_field() -> void:
	if not is_inside_tree():
		return
	if _uses_page_box():
		if _field.is_visible_in_tree():
			_place_page_box.call_deferred() # once the rows are laid out
		else:
			JavaScriptBridge.eval("(() => { const e = document.getElementById('df-address'); if (e) { e.blur(); e.style.display = 'none'; } })()", true)
	elif _field.is_visible_in_tree():
		_field.grab_focus()
	else:
		_field.release_focus()


func _process(_delta: float) -> void:
	if not _field.is_visible_in_tree():
		return
	if Engine.get_process_frames() % 30 == 0:
		_update_info()
	if _uses_page_box():
		if Engine.get_process_frames() % 10 == 0:
			_place_page_box() # the phone keyboard can resize the page
		if bool(JavaScriptBridge.eval("window.dfAddressSubmit === true", true)):
			JavaScriptBridge.eval("window.dfAddressSubmit = false", true)
			_search()


func _update_info() -> void:
	_info.text = info.call() if info.is_valid() else ""
	_show_time()


func _show_time() -> void:
	_hour.editable = clock != null
	if clock:
		_hour_label.text = "Time for everyone: %s" % DayClock.words(clock.hour())
		_hour.set_value_no_signal(clock.hour())


## Phone browsers only bring up their keyboard for a real text box that the
## player taps, so on phones a page text box sits over the field.
func _uses_page_box() -> bool:
	if _page_box == -1:
		_page_box = 1 if OS.has_feature("web") and bool(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches", true)) else 0
	return _page_box == 1


func _place_page_box() -> void:
	if not _field.is_visible_in_tree():
		return # closed since this was asked for
	var rect := get_viewport().get_screen_transform() * _field.get_global_rect()
	# The page has no fonts of its own. Only the first call needs it, to make the box.
	var font := ""
	if not _box_made:
		_box_made = true
		font = Marshalls.raw_to_base64((get_theme_default_font() as FontFile).data)
	JavaScriptBridge.eval("""(() => {
		let e = document.getElementById('df-address');
		if (!e) {
			const font = new FontFace('Jersey 25', Uint8Array.from(atob('%s'), (c) => c.charCodeAt(0)));
			font.load().then((ready) => document.fonts.add(ready));
			e = document.createElement('input');
			e.id = 'df-address';
			e.type = 'text';
			e.enterKeyHint = 'go';
			e.autocomplete = 'street-address';
			e.placeholder = 'Address, or lat, lon';
			Object.assign(e.style, { position: 'fixed', zIndex: 10, font: '19px "Jersey 25", sans-serif', boxSizing: 'border-box',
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
	})()""" % [font, rect.position.x, rect.position.y, rect.size.x, rect.size.y], true)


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
	say("Looking it up...")
	var found: Dictionary = await _geocoder.find(text)
	_busy = false
	_go.disabled = false
	if not found.ok:
		say("Couldn't find that. Try adding the town, or type lat, lon.")
		return
	say("Going to %s" % found.name)
	go_to.emit(found.lat, found.lon, found.name)
