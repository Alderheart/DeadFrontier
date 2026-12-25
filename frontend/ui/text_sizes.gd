class_name TextSizes
extends Object
## How large text is. A phone gets larger text than a computer: the screen is laid out
## the same on both, but on a phone all of it is only a few inches wide.
##
## Text has the size BODY unless its theme_type_variation is one of the others. What is
## drawn by hand asks of() each time. When the player changes from touch to a mouse or
## back, TouchControls calls use(), and everything on the screen follows by itself.

const SMALL := &"SmallText"
const NOTE := &"NoteText"
const BODY := &"BodyText"
const BIG := &"BigText"

const ON_PHONE := { SMALL: 14, NOTE: 17, BODY: 19, BIG: 26 }
const ON_COMPUTER := { SMALL: 11, NOTE: 13, BODY: 15, BIG: 20 }
## How tall a capital or a digit is, as a share of the size.
const CAPITAL := 0.61

static var _sizes := {}


static func use(on_phone: bool) -> void:
	var wanted := ON_PHONE if on_phone else ON_COMPUTER
	if _sizes == wanted:
		return
	_sizes = wanted
	var theme := ThemeDB.get_default_theme()
	theme.default_font_size = wanted[BODY]
	for size: StringName in wanted:
		theme.set_type_variation(size, "Label")
		theme.set_font_size("font_size", size, wanted[size])


static func of(size: StringName) -> int:
	return _sizes.get(size, ON_COMPUTER[size])


## The baseline that puts text of a size in the middle of a line at `y`.
static func baseline(y: float, size: StringName) -> float:
	return y + of(size) * CAPITAL / 2.0
