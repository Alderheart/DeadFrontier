class_name BuildingPage
extends VBoxContainer
## The rows of the admin menu that change the building the player is in. What the map
## says is picked at first. Out on the street they stay about the building just left, to
## try out how it looks. BuildingDetails has what there is to pick from.

## Somebody wants the world built anew with what was picked, starting at this place.
signal rebuild_wanted(lat: float, lon: float, place: String)

## How far from a wall the player can be to put a door in it.
const DOOR_REACH := 3.0

## Tells the player something, or nothing with "".
var say := func(_text: String) -> void: pass
var town: Town:
	set(value):
		town = value
		building = -1
## The one shown, or -1.
var building := -1
## Field -> value -> the button that picks it.
var buttons := {}
## Field -> the button that goes back to what the map says.
var back_buttons := {}
## Puts the front door at the wall where the player stands.
var door_button := Sidebar.button("Put the front door here")
var rebuild_button := Sidebar.button("Rebuild (new run)")

var _saver := DetailSaver.new()
var _title := Sidebar.heading("")
var _picks := VBoxContainer.new()
## Field -> the words above its buttons.
var _words := {}
var _busy := false
## The building the player was in when last looked.
var _was_in := -1


func _init() -> void:
	add_theme_constant_override("separation", 8)
	add_child(_saver)
	add_child(_title)
	_picks.add_theme_constant_override("separation", 8)
	add_child(_picks)
	_picks.add_child(rebuild_button)
	for field: String in BuildingDetails.FIELDS:
		if BuildingDetails.FIELDS[field].has("values") or BuildingDetails.FIELDS[field].has("spot"):
			_add_field(field)
	rebuild_button.pressed.connect(_rebuild)
	visibility_changed.connect(refresh)
	refresh()


func _add_field(field: String) -> void:
	_words[field] = Sidebar.heading("")
	_picks.add_child(_words[field])
	back_buttons[field] = Sidebar.button("Back to the default")
	back_buttons[field].pressed.connect(change.bind(field, ""))
	if field == "door":
		door_button.pressed.connect(put_door)
		_picks.add_child(door_button)
		_picks.add_child(back_buttons[field])
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	_picks.add_child(grid)
	buttons[field] = {}
	var values: Dictionary = BuildingDetails.FIELDS[field].values
	for value: String in values:
		var pick := Sidebar.button(values[value].name)
		pick.toggle_mode = true
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.pressed.connect(change.bind(field, value))
		grid.add_child(pick)
		buttons[field][value] = pick
	_picks.add_child(back_buttons[field])


## Brings it up to date with where the player is and what is saved.
func refresh() -> void:
	if not is_visible_in_tree():
		return
	_was_in = town.active_building if town else -1
	if _was_in >= 0:
		building = _was_in
	_picks.visible = building >= 0
	if building < 0:
		_title.text = "Go into a building to change what it is and what it is made of."
		return
	var world := town.world
	var facts := world.facts_of(building)
	var saved := world.saved_details(building)
	var lines := PackedStringArray(["The building you are in" if _was_in == building else "The building you just left"])
	if not facts.name.is_empty():
		lines.append(facts.name)
	_title.text = "\n".join(lines)
	var now := { "type": BuildingDetails.type_of(world, building), "material": BuildingDetails.material_of(world, building), "walkway": "none",
			"color": "", "garage": "", "floors": _floors_picked(world.floors_of(building)),
			"ceiling": "usual", "steps": "none", "columns": "none", "steeple": "none", "windows": "none" if world.windows_on(building, 0).is_empty() else "plain",
			"window_sides": "all", "shopfront": "none", "awning": "none", "cornice": "none", "trim": "none", "roof_units": "none",
			"wear": Decay.LEVELS[Decay.wear_of(world, building)], "chimney": "none", "shutters": "none", "gutters": "none", "fire_escape": "none", "window_units": "none" }
	# What the building has by itself.
	var look := world.look_of(building)
	for field: String in buttons:
		if look.has(field) and not BuildingDetails.FIELDS[field].has("spot"):
			now[field] = look[field]
	_words.material.text = "Outside walls\n" + _source(facts.facade, saved.has("material"))
	_words.type.text = "Type\n" + _source(facts.map_says, saved.has("type"))
	_words.door.text = "Front door\n" + ("Put here by you." if saved.has("door") else "The game picked the wall.") + " Stand at a wall, inside or outside, to move the door there."
	_words.walkway.text = "Walkway from the street to the front door"
	_words.color.text = "Color of the outside walls"
	_words.floors.text = "Floors\nIt has %d." % world.floors_of(building)
	_words.garage.text = "Garage and driveway"
	_words.ceiling.text = "Ceiling of the main room, in a building of one floor"
	_words.steps.text = "Steps to the front door"
	_words.columns.text = "Columns before the front door"
	_words.steeple.text = "Steeple"
	_words.windows.text = "Windows"
	_words.window_sides.text = "Walls with windows"
	_words.shopfront.text = "Shop front, with big windows"
	_words.awning.text = "Roof over the sidewalk"
	_words.cornice.text = "Top of the front wall, under a flat roof"
	_words.trim.text = "Bands round the windows"
	_words.roof_units.text = "On a flat roof"
	_words.wear.text = "How worn it is"
	_words.chimney.text = "Chimney, on a sloping roof"
	_words.shutters.text = "Shutters beside the windows"
	_words.gutters.text = "Gutters along a sloping roof"
	_words.fire_escape.text = "Fire escape, on a building with more floors"
	_words.window_units.text = "In some windows"
	door_button.disabled = _busy
	back_buttons.door.visible = saved.has("door")
	back_buttons.door.disabled = _busy
	for field: String in buttons:
		var picked: String = saved.get(field, now[field])
		for value: String in buttons[field]:
			buttons[field][value].set_pressed_no_signal(value == picked)
			buttons[field][value].disabled = _busy
		back_buttons[field].visible = saved.has(field)
		back_buttons[field].disabled = _busy
	rebuild_button.visible = world.awaits_rebuild(building)


## With friends in the game it goes on around the menu, and the player may be moved.
func _process(_delta: float) -> void:
	if town and town.active_building != _was_in:
		refresh()


## The choice with just this many floors, or "" when there is none, as for 27.
static func _floors_picked(floors: int) -> String:
	for value: String in BuildingDetails.FLOORS:
		if BuildingDetails.FLOORS[value].count == floors:
			return value
	return ""


## Where what is picked comes from, in words. `mapped` is what the map says, if anything.
static func _source(mapped: String, is_changed: bool) -> String:
	var says := "The map says: %s." % mapped.replace("_", " ") if not mapped.is_empty() else "The map does not say."
	return "Changed by you. " + says if is_changed else says if not mapped.is_empty() else "The map does not say, so the game picked."


## Picks a value for the building, or "" for what the map says, and saves it.
func change(field: String, value: String) -> void:
	var wanted := { field: null if value.is_empty() else value }
	# What leads to the front door needs one that stays where it is.
	if building >= 0 and field in ["walkway", "steps", "columns"] and not value in ["", "none"] and not town.world.saved_details(building).has("door"):
		var door := town.world.front_door(building)
		if door.is_finite():
			wanted.door = town.world._lon_lat_of(door)
	await _save(wanted)


## Puts the front door at the nearest wall, if the player stands close to it.
func put_door() -> void:
	if building < 0 or town.player == null:
		return
	var here := Vector2(town.player.global_position.x, town.player.global_position.z)
	var on_wall := town.world.on_outline(building, here)
	if on_wall.at.distance_to(here) > DOOR_REACH:
		say.call("Go closer to the outside wall where the door should be.")
		return
	await _save({ "door": town.world._lon_lat_of(on_wall.at) })


func _save(wanted: Dictionary) -> void:
	if _busy or building < 0:
		return
	var id := building
	var where := town
	_busy = true
	say.call("Saving...")
	refresh()
	var answer := await _saver.save(where.world.place_of(id), wanted)
	_busy = false
	if answer.has("details"):
		where.world.save_details(id, answer.details)
		if wanted.keys().any(func(field: String) -> bool: return BuildingDetails.FIELDS[field].shapes):
			say.call("Saved. You will see it once the map is built again." if where.world.awaits_rebuild(id) else "Saved.")
		else:
			say.call("Saved.")
			where.repaint(id)
	else:
		say.call(answer.problem)
	refresh()


func _rebuild() -> void:
	var at := town.world.place_of(building)
	rebuild_wanted.emit(at[1], at[0], "")
