class_name ItemSlot
extends Control
## The picture of one slot and what is in it, in the hotbar and in the inventory.
## It only draws; whoever shows it handles taps.

## Made by tools/make_controls.gd. Weapons get a wide slot, as guns are long.
const ART := {
	false: [preload("res://ui/slot_item.png"), preload("res://ui/slot_item_chosen.png")],
	true: [preload("res://ui/slot_weapon.png"), preload("res://ui/slot_weapon_chosen.png")],
}
## Thickness of the rim, in pixels of the art. The rest repeats in larger slots.
const RIM := 4.0
## Room between the edge of the slot and the icon, in pixels of the art.
const MARGIN := 3.5

## How wide one pixel of the art is drawn.
var pixel := TouchControls.PIXEL
var wide := false
## Set by cover(): it then stands for several cells of the bag.
var _is_large := false
## The key that picks the slot, written in its corner. 0 for none.
var number := 0
var item: Item:
	set(value):
		item = value
		queue_redraw()
var chosen := false:
	set(value):
		chosen = value
		queue_redraw()
## True while the item is being dragged and is drawn under the finger instead.
var lifted := false:
	set(value):
		lifted = value
		queue_redraw()


static func size_of(for_weapon: bool, pixel_size: float) -> Vector2:
	return ART[for_weapon][0].get_size() * pixel_size


func _init(for_weapon := false, pixel_size := TouchControls.PIXEL) -> void:
	wide = for_weapon
	pixel = pixel_size
	size = size_of(wide, pixel)
	texture_filter = TEXTURE_FILTER_NEAREST


## Makes one slot of several cells of the bag, which are `gap` apart.
func cover(cells: Vector2i, gap: float) -> void:
	_is_large = cells != Vector2i.ONE
	size = room_of(cells, pixel, gap)
	queue_redraw()


static func room_of(cells: Vector2i, pixel_size: float, gap: float) -> Vector2:
	return Vector2(cells) * (size_of(false, pixel_size) + Vector2.ONE * gap) - Vector2.ONE * gap


func _draw() -> void:
	var art: Texture2D = ART[wide][int(chosen)]
	if _is_large:
		var steel := StyleBoxTexture.new()
		steel.texture = art
		steel.set_texture_margin_all(RIM)
		steel.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		steel.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * pixel)
		draw_style_box(steel, Rect2(Vector2.ZERO, size / pixel))
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(art, Rect2(Vector2.ZERO, size), false)
	if item and item.icon and not lifted:
		draw_icon(self, item.icon, Rect2(Vector2.ZERO, size).grow(-MARGIN * pixel))
	if number > 0:
		var font := get_theme_default_font()
		draw_string_outline(font, Vector2(6, 15), str(number), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(6, 15), str(number), HORIZONTAL_ALIGNMENT_LEFT, -1, 10)


## Draws an icon as large as fits in the room given, in the middle of it.
static func draw_icon(on: Control, icon: Texture2D, room: Rect2) -> void:
	var extent := icon.get_size()
	extent *= minf(room.size.x / extent.x, room.size.y / extent.y)
	on.draw_texture_rect(icon, Rect2(room.get_center() - extent / 2.0, extent), false)
