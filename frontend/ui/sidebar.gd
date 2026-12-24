class_name Sidebar
extends PanelContainer
## A strip as tall as the screen: a title with a Close button beside it, and rows
## under them that scroll when they do not fit. SettingsMenu places it.

signal close_pressed

const EDGE := Color("14161a")
const BACK := Color("1c1f23f2")
const STEEL := Color("3a3f45")
const RIM := Color("5f666c")
const PALE := Color("ece7d8") # the rim of a chosen slot in the hotbar
const QUIET := Color("a4aaab")
## Wide enough for a thumb.
const ROW_HEIGHT := 46.0

var close_button: Button
## Goes between the title and the rows, and stays put while they scroll.
var top := VBoxContainer.new()
var rows := VBoxContainer.new()
## The same below the rows.
var bottom := VBoxContainer.new()
## The part of the screen the rows scroll in.
var scroll := ScrollContainer.new()


func _init(title: String, width: float) -> void:
	name = title
	custom_minimum_size.x = width
	theme = _look()
	# Taps between the buttons must not reach what is behind.
	mouse_filter = Control.MOUSE_FILTER_STOP
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)

	var head := HBoxContainer.new()
	column.add_child(head)
	var words := Label.new()
	words.text = title
	words.add_theme_font_size_override("font_size", 24)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(words)
	close_button = button("Close")
	close_button.custom_minimum_size.x = 96
	close_button.pressed.connect(close_pressed.emit)
	# Red, because getting out must be easy to find.
	for state: String in ["normal", "hover", "pressed"]:
		close_button.add_theme_stylebox_override(state, _box(Color("8c2f2a") if state == "pressed" else Color("b23c35"), EDGE))
	head.add_child(close_button)

	column.add_child(top)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# So a thumb that wobbles while tapping does not scroll instead.
	scroll.scroll_deadzone = 12
	column.add_child(scroll)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	column.add_child(bottom)
	for part: VBoxContainer in [top, rows, bottom]:
		part.add_theme_constant_override("separation", 8)


static func button(text: String) -> Button:
	var made := Button.new()
	made.text = text
	made.custom_minimum_size.y = ROW_HEIGHT
	# Space also shoots, so it must not press a focused button.
	made.focus_mode = Control.FOCUS_NONE
	# Lets a drag that starts on a button scroll the rows.
	made.mouse_filter = Control.MOUSE_FILTER_PASS
	return made


## A small title above a group of rows. A long one wraps, or it would widen the sidebar.
static func heading(text: String) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_font_size_override("font_size", 14)
	made.add_theme_color_override("font_color", QUIET)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made


static func _box(fill: Color, rim: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = rim
	box.set_border_width_all(2)
	box.set_content_margin_all(8)
	return box


## Square steel, to go with the pixel art of the rest of the screen.
static func _look() -> Theme:
	var look := Theme.new()
	var back := _box(BACK, EDGE)
	back.set_border_width_all(0)
	back.border_width_left = 4
	back.set_content_margin_all(12)
	back.content_margin_left = 16
	look.set_stylebox("panel", "PanelContainer", back)
	look.set_stylebox("normal", "Button", _box(STEEL, EDGE))
	look.set_stylebox("hover", "Button", _box(STEEL, RIM))
	look.set_stylebox("pressed", "Button", _box(RIM, PALE))
	look.set_stylebox("hover_pressed", "Button", _box(RIM, PALE))
	look.set_stylebox("normal", "LineEdit", _box(EDGE, RIM))
	look.set_stylebox("focus", "LineEdit", _box(Color.TRANSPARENT, PALE))
	return look
