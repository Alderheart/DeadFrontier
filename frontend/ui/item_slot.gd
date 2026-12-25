class_name ItemSlot
extends Control
## The picture of one slot and what is in it, in the hotbar and in the inventory.
## It only draws; whoever shows it handles taps.

const FIELD_FONT := preload("res://ui/field/label.tres")

const CELL := Vector2(23, 23)
const WEAPON := Vector2(48, 23)
const ACCENT := Color("f6a153")
## Room between the edge of the slot and the icon, in pixels of the art.
const MARGIN := 3.5
## The same for weapons, which need the room.
const WEAPON_MARGIN := 2.5
## How large one pixel of a weapon's picture is drawn, in pixels of the slot's art. The
## same for all, so a small pistol looks small beside a large one. The hammer just fits.
const WEAPON_SCALE := 0.335

const MEANT_FOR := Color(0.83, 0.87, 0.81, 0.28)

## How wide one pixel of the art is drawn.
var pixel := TouchControls.PIXEL
var wide := false
var quick := false
## What belongs in an empty slot, drawn faintly.
var meant_for: Texture2D
## The key that picks the slot, written in its corner. 0 for none.
var number := 0
var item: Item:
	set(value):
		item = value
		queue_redraw()
var progress := -1.0:
	set(value):
		if progress != value:
			progress = value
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
	return (WEAPON if for_weapon else CELL) * pixel_size


func _init(for_weapon := false, pixel_size := TouchControls.PIXEL) -> void:
	wide = for_weapon
	pixel = pixel_size
	size = size_of(wide, pixel)
	texture_filter = TEXTURE_FILTER_NEAREST


## Makes one slot of several cells of gear, which are `gap` apart.
func cover(cells: Vector2i, gap: float) -> void:
	size = room_of(cells, pixel, gap)
	queue_redraw()


static func room_of(cells: Vector2i, pixel_size: float, gap: float) -> Vector2:
	return Vector2(cells) * (size_of(false, pixel_size) + Vector2.ONE * gap) - Vector2.ONE * gap


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var occupied := item != null and not lifted
	var fill := Color("3a332cf5") if occupied else Color("191715e8")
	if quick:
		draw_rect(rect, Color("633b1ebd") if chosen else Color("16131090"))
		draw_rect(Rect2(0, size.y - 2, size.x, 2), Color("c4cbc580"))
	else:
		draw_rect(rect, Color("55351ef5") if chosen else fill)
		draw_rect(rect.grow(-0.5), ACCENT if chosen else Color("675a4e"), false, 1)
	if chosen:
		draw_rect(Rect2(0, size.y - 3, size.x, 3), ACCENT)
	if item and item.icon and not lifted:
		var margin := WEAPON_MARGIN if item.is_weapon() else MARGIN
		draw_item(self, item, Rect2(Vector2.ZERO, size).grow(-margin * pixel), pixel, item.turned)
	elif meant_for:
		draw_icon(self, meant_for, Rect2(Vector2.ZERO, size).grow(-MARGIN * pixel), false, MEANT_FOR)
	if occupied and item is Gear and not item.pockets.is_empty() and meant_for:
		# Four small cells identify wearable containers even when empty.
		draw_rect(Rect2(size.x - 15, 0, 15, 15), Color("171411f0"))
		for i in 4:
			draw_rect(Rect2(size.x - 12 + i % 2 * 5, 3 + i / 2 * 5, 4, 4), ACCENT)
	if progress >= 0.0:
		draw_rect(Rect2(0, size.y - 5, size.x, 5), Color("171411"))
		draw_rect(Rect2(0, size.y - 5, size.x * progress, 5), ACCENT)
	if number > 0:
		var ink := Color("151914") if chosen else Color("eeeadd")
		draw_rect(Rect2(0, 0, 15, 16), ACCENT if chosen else Color("101413e6"))
		draw_string(FIELD_FONT, Vector2(4, 12), str(number), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink)


## Draws an item in the middle of the room given: weapons at their real size next to each
## other, or smaller if they do not fit, and anything else as large as fits.
static func draw_item(on: Control, item: Item, room: Rect2, pixel_size: float, is_turned: bool) -> void:
	draw_icon(on, item.icon, room, is_turned, item.tint, WEAPON_SCALE * pixel_size if item.is_weapon() else INF)


## Draws an icon as large as fits in the room given, up to `largest` times its own size,
## in the middle of it. Turned, its right side points up.
static func draw_icon(on: Control, icon: Texture2D, room: Rect2, turned := false, color := Color.WHITE, largest := INF) -> void:
	var extent := icon.get_size()
	var space := Vector2(room.size.y, room.size.x) if turned else room.size
	extent *= minf(largest, minf(space.x / extent.x, space.y / extent.y))
	on.draw_set_transform(room.get_center(), -PI / 2.0 if turned else 0.0)
	on.draw_texture_rect(icon, Rect2(-extent / 2.0, extent), false, color)
	on.draw_set_transform(Vector2.ZERO)
