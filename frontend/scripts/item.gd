class_name Item
extends Resource
## Something that can sit in a hotbar slot. Each kind of thing extends this and
## has a folder with one .tres file for each item. Whatever is in FOLDERS can be
## given in the admin menu.

const FOLDERS: Array[String] = ["res://guns/", "res://melee/"]

@export var id := ""
@export var name := ""
@export var icon: Texture2D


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
