class_name LoadingScreen
extends ColorRect
## Covers the half-built streets while a run loads, and says what is being waited for.
## Everything goes on being drawn behind it, which is what has the browser prepare the shaders.

const BAR := Vector2(360, 10)
const BACKGROUND := Color(0.05, 0.06, 0.08)

var _words := Label.new()
var _bar := ProgressBar.new()


func _init() -> void:
	name = "Loading"
	color = BACKGROUND
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	middle.add_child(box)
	_words.theme_type_variation = &"BigText"
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_words)
	_bar.custom_minimum_size = BAR
	_bar.size_flags_horizontal = SIZE_SHRINK_CENTER
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.0
	for part: Array in [["background", Color(1, 1, 1, 0.15)], ["fill", Color(1, 1, 1, 0.8)]]:
		var look := StyleBoxFlat.new()
		look.bg_color = part[1]
		_bar.add_theme_stylebox_override(part[0], look)
	box.add_child(_bar)


## `done` is how much of all the loading is over, up to 1. The bar never goes back.
func say(what: String, done: float) -> void:
	_words.text = what
	_bar.value = maxf(_bar.value, done)
