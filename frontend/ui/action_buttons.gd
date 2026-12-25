class_name ActionButtons
extends Control
## Round buttons for what can be done with something close by, such as a car. They show
## only while there is something to do. On a phone they are beside the sprint button,
## and any finger works. With a keyboard they stand above the hotbar with their key.

signal used(what: String)

## Made by tools/make_controls.gd. "word" is for the keyboard, as thumbs get no text.
const ACTIONS := {
	"pick": { "icon": preload("res://ui/use_lock.png"), "key": KEY_E, "letter": "E", "word": "Pick the lock" },
	"enter": { "icon": preload("res://ui/use_door.png"), "key": KEY_E, "letter": "E", "word": "Get in" },
	"start": { "icon": preload("res://ui/use_key.png"), "key": KEY_E, "letter": "E", "word": "Start" },
	"search": { "icon": preload("res://ui/use_search.png"), "key": KEY_E, "letter": "E", "word": "Search" },
	"leave": { "icon": preload("res://ui/use_leave.png"), "key": KEY_F, "letter": "F", "word": "Get out" },
}
const EXTENT := 80.0
const BETWEEN := 14.0
## From the middle of the sprint button to that of the first of these.
const FROM_SPRINT := Vector2(-94, 0)
## Room for the hotbar, with a keyboard.
const ABOVE_BOTTOM := 128.0
const WORD_ROOM := 24.0

var player: Player
var offered: Array[String] = []

var _sprint_at := Vector2.INF
var _with_keys := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	get_viewport().size_changed.connect(_place)
	hide()


## Shows what can be done now. Call it as often as you like.
func offer(actions: Array[String]) -> void:
	var with_keys := not player.touch_mode
	var sprint_at: Vector2 = TouchControls.layout(player.first_person).sprint_at
	if actions == offered and with_keys == _with_keys and sprint_at == _sprint_at:
		return
	offered = actions
	_with_keys = with_keys
	_sprint_at = sprint_at
	visible = not offered.is_empty()
	_place()


func _place() -> void:
	size = Vector2(maxi(offered.size(), 1) * (EXTENT + BETWEEN) - BETWEEN, EXTENT)
	var screen := get_viewport().get_visible_rect().size
	if _with_keys:
		position = Vector2((screen.x - size.x) / 2.0, screen.y - ABOVE_BOTTOM - EXTENT - WORD_ROOM)
	else:
		# The first is nearest the thumb, and the others are to its left.
		position = screen + _sprint_at + FROM_SPRINT + Vector2(EXTENT / 2.0 - size.x, -EXTENT / 2.0)
	queue_redraw()


## Where one of the buttons is, within this.
func rect_of(what: String) -> Rect2:
	var i := offered.find(what)
	if not _with_keys:
		i = offered.size() - 1 - i
	return Rect2(Vector2(i * (EXTENT + BETWEEN), 0), Vector2.ONE * EXTENT)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and is_visible_in_tree():
		for what in offered:
			if rect_of(what).has_point(event.position - global_position):
				# First, or a panel that this opens would get the same press.
				get_viewport().set_input_as_handled()
				used.emit(what)
				return


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and is_visible_in_tree():
		for what in offered:
			if event.physical_keycode == ACTIONS[what].key:
				used.emit(what)
				get_viewport().set_input_as_handled()
				return


func _draw() -> void:
	var font := get_theme_default_font()
	for what in offered:
		var area := rect_of(what)
		draw_texture_rect(ACTIONS[what].icon, area, false, Color(1, 1, 1, TouchControls.RESTING if not _with_keys else 1.0))
		if _with_keys:
			for line: Array in [[ACTIONS[what].letter, Vector2(6, 22), HORIZONTAL_ALIGNMENT_LEFT, TextSizes.of(TextSizes.BIG)], [ACTIONS[what].word, Vector2(-10, EXTENT + 16), HORIZONTAL_ALIGNMENT_CENTER, TextSizes.of(TextSizes.NOTE)]]:
				draw_string_outline(font, area.position + line[1], line[0], line[2], EXTENT + 20, line[3], 5, Color(0, 0, 0, 0.8))
				draw_string(font, area.position + line[1], line[0], line[2], EXTENT + 20, line[3])
