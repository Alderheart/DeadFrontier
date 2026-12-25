class_name Gear
extends Item
## Something to wear. Each piece brings room of its own to carry things in, and
## keeps them when it is taken off. To add another, make a new .tres file in gear/.

@export_enum("backpack", "vest", "jacket", "shirt", "pants") var worn_as := "backpack"
## The room it brings, in cells: across and down, and where. Pockets do not connect,
## even side by side, so nothing can lie across two of them.
@export var pockets: Array[Rect2i] = []
## How each new piece gets its color: from `colors`, somewhere between two that are
## next to each other, or one of them made a little lighter or darker. Or any color
## at all. Its icon and model must be pale to take it.
@export_enum("none", "between", "near", "any") var dye := "none"
@export var colors: Array[Color] = []

@export_group("Also in the backend")
## How much less damage the player takes while wearing it, in percent.
@export var protection := 0.0

## What is in it: the top left cell of each thing -> the thing. Changed by Belongings.
var contents: Dictionary[Vector2i, Item] = {}


func dye_it() -> void:
	match dye:
		"between":
			var along := randf() * (colors.size() - 1)
			var first := mini(int(along), colors.size() - 2)
			tint = colors[first].lerp(colors[first + 1], along - first)
		"near":
			var color: Color = colors.pick_random()
			var change := randf_range(-0.12, 0.12)
			tint = color.lightened(change) if change > 0.0 else color.darkened(-change)
		"any":
			tint = Color.from_hsv(randf(), randf_range(0.0, 0.8), randf_range(0.25, 1.0))


## Takes over the backend's stats. Anything missing or senseless is left as it is.
func use_stats(stats: Dictionary) -> void:
	if stats.get("name") is String and not stats.name.is_empty():
		name = stats.name
	if stats.get("protection") is float:
		protection = clampf(stats.protection, 0.0, 100.0)


## True when something this large would lie in one pocket.
func encloses(corner: Vector2i, extent: Vector2i) -> bool:
	return pockets.any(func(pocket: Rect2i) -> bool: return pocket.encloses(Rect2i(corner, extent)))


## All cells, one pocket after the other.
func cells_of_room() -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for pocket in pockets:
		for y in range(pocket.position.y, pocket.end.y):
			for x in range(pocket.position.x, pocket.end.x):
				found.append(Vector2i(x, y))
	return found


## The top left cells of the things that something put here would lie on.
func in_the_way(corner: Vector2i, extent: Vector2i) -> Array[Vector2i]:
	var wanted := Rect2i(corner, extent)
	var found: Array[Vector2i] = []
	for at in contents:
		if wanted.intersects(Rect2i(at, contents[at].extent())):
			found.append(at)
	return found


## Puts a thing in the first room for it. Long things stand if they can. False when there
## is no room.
func stow(item: Item) -> bool:
	if item == self:
		return false
	var stands := item.bag_size().x > item.bag_size().y
	for turned: bool in [stands, not stands]:
		var extent := item.extent_when(turned)
		for corner in cells_of_room():
			if encloses(corner, extent) and in_the_way(corner, extent).is_empty():
				item.turned = turned
				contents[corner] = item
				return true
	return false


## True when a thing is in here, or in something that is.
func holds(item: Item) -> bool:
	for inside: Item in contents.values():
		if inside == item or (inside is Gear and inside.holds(item)):
			return true
	return false
