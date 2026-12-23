class_name Gear
extends Item
## Something to wear. Each piece brings room of its own to carry things in, and
## keeps them when it is taken off. To add another, make a new .tres file in gear/.

@export_enum("backpack", "vest", "jacket", "shirt", "pants") var worn_as := "backpack"
## The cells of room it brings, across and down.
@export var room := Vector2i(2, 2)

## What is in it: the top left cell of each thing -> the thing. Changed by Belongings.
var contents: Dictionary[Vector2i, Item] = {}


## True when something this large would not stick out.
func encloses(corner: Vector2i, extent: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, room).encloses(Rect2i(corner, extent))


## The top left cells of the things that something put here would lie on.
func in_the_way(corner: Vector2i, extent: Vector2i) -> Array[Vector2i]:
	var wanted := Rect2i(corner, extent)
	var found: Array[Vector2i] = []
	for at in contents:
		if wanted.intersects(Rect2i(at, contents[at].extent())):
			found.append(at)
	return found


## True when a thing is in here, or in something that is.
func holds(item: Item) -> bool:
	for inside: Item in contents.values():
		if inside == item or (inside is Gear and inside.holds(item)):
			return true
	return false
