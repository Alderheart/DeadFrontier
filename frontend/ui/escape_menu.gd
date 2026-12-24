class_name EscapeMenu
extends PanelContainer
## The small menu in the middle of the screen: back to the game, or on to the
## settings. SettingsMenu opens and closes it.

const WIDTH := 260.0

var back_button := Sidebar.button("Back to game")
var settings_button := Sidebar.button("Settings")


func _init() -> void:
	name = "EscapeMenu"
	theme = Sidebar.look()
	add_theme_stylebox_override("panel", _back())
	custom_minimum_size.x = WIDTH
	# Taps between the buttons must not reach what is behind.
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	var title := Label.new()
	title.text = "Menu"
	title.add_theme_font_size_override("font_size", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(back_button)
	column.add_child(settings_button)


static func _back() -> StyleBoxFlat:
	var back := StyleBoxFlat.new()
	back.bg_color = Sidebar.BACK
	back.border_color = Sidebar.EDGE
	back.set_border_width_all(4)
	back.set_content_margin_all(16)
	return back
