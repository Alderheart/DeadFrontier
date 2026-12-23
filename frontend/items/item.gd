class_name Item
extends Resource
## Something that can be carried, in the hotbar or the bag. Each kind of thing extends this and
## has a folder with one .tres file for each item. Whatever is in FOLDERS can be
## given in the admin menu.

const FOLDERS: Array[String] = ["res://guns/", "res://items/"]

@export var id := ""
@export var name := ""
@export var icon: Texture2D


## Weapons have hotbar slots of their own.
func is_weapon() -> bool:
	return false


## How many cells of the bag it takes, across and down. Slots of the hotbar hold
## one thing whatever its size.
func bag_size() -> Vector2i:
	return Vector2i.ONE


## Every item there is, found by looking, so a new file needs no list to be kept.
static func all() -> Array[Item]:
	var items: Array[Item] = []
	for folder in FOLDERS:
		# Unlike DirAccess, this sees the original names in an exported game too.
		for file in ResourceLoader.list_directory(folder):
			if file.ends_with(".tres"):
				var item := load(folder + file) as Item
				if item:
					items.append(item)
	return items
