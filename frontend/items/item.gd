class_name Item
extends Resource
## Something that can be carried, in the hotbar or in what is worn. Each kind of
## thing extends this and has a folder with one .tres file for each item. Whatever is in FOLDERS can be
## given in the admin menu.

const FOLDERS: Array[String] = ["res://guns/", "res://items/", "res://gear/"]

## The M1911 is 21.6 cm long and 76 pixels wide: see SCALE_LENGTH in tools/gun-art.
const METERS_PER_PIXEL := 0.216 / 76.0

@export var id := ""
@export var name := ""
@export var icon: Texture2D
## How many cells it takes in gear, across and down, lying as in its icon. Slots
## hold one thing whatever its size.
@export var cells := Vector2i.ONE

## Its color, which its pale icon is multiplied by. White leaves it as it is.
var tint := Color.WHITE
## True when it stands on its side in gear.
var turned := false


## In meters, for weapons. tools/gun-art draws them all to one scale, so the picture tells.
func real_length() -> float:
	return icon.get_width() * METERS_PER_PIXEL


## Weapons have hotbar slots of their own.
func is_weapon() -> bool:
	return false


## The cells it takes when not turned. Some kinds of thing decide this by type.
func bag_size() -> Vector2i:
	return cells


func extent_when(is_turned: bool) -> Vector2i:
	return Vector2i(bag_size().y, bag_size().x) if is_turned else bag_size()


## The cells it takes the way it is now.
func extent() -> Vector2i:
	return extent_when(turned)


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
