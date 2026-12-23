class_name Belongings
extends RefCounted
## Everything the player carries: what is in each slot, and what is in the gear
## that is worn. All rules about what may go where are here.
##
## A place is a Vector3i. In a slot it is (slot, -1, -1), see slot(). In worn gear it
## is (the slot of the gear, column, row), and stands for the top left of a thing.

## The slots: first the hotbar's, weapons and then hands, and then one for each kind of gear.
const WEAPON_SLOTS := 2
const HOTBAR_SLOTS := WEAPON_SLOTS + 2
const GEAR: Array[String] = ["backpack", "vest", "jacket", "shirt", "pants"]
const SLOTS := HOTBAR_SLOTS + 5
const NOWHERE := Vector3i(-1, -1, -1)

## What is in each slot, or null.
var slots: Array[Item] = []


func _init() -> void:
	slots.resize(SLOTS)


static func slot(index: int) -> Vector3i:
	return Vector3i(index, -1, -1)


static func cell(gear_slot: int, at: Vector2i) -> Vector3i:
	return Vector3i(gear_slot, at.x, at.y)


## True for a place in gear, and false for a slot.
static func is_cell(place: Vector3i) -> bool:
	return place.y >= 0


static func slot_for(kind_of_gear: String) -> int:
	return HOTBAR_SLOTS + GEAR.find(kind_of_gear)


## What is worn in a slot, or null.
func gear_in(index: int) -> Gear:
	return slots[index] as Gear if index >= HOTBAR_SLOTS else null


## The kinds of gear that are worn, by their names in GEAR.
func worn() -> Array[String]:
	return GEAR.filter(func(kind: String) -> bool: return gear_in(slot_for(kind)) != null)


## What is worn, for the model: a name in GEAR -> { look, tint }. Look is the id.
func outfit() -> Dictionary:
	var found := {}
	for kind in worn():
		var gear := gear_in(slot_for(kind))
		found[kind] = {"look": gear.id, "tint": gear.tint}
	return found


## How much less damage the player takes for what is worn, in percent.
func protection() -> float:
	var total := 0.0
	for kind in worn():
		total += gear_in(slot_for(kind)).protection
	return minf(total, 100.0)


## The thing at a place, or null. In gear, only its top left cell counts.
func at(place: Vector3i) -> Item:
	if place == NOWHERE:
		return null
	if not is_cell(place):
		return slots[place.x]
	var gear := gear_in(place.x)
	return gear.contents.get(Vector2i(place.y, place.z)) if gear else null


## The place of a thing in a slot or in worn gear, or NOWHERE.
func find(item: Item) -> Vector3i:
	var index := slots.find(item)
	if index != -1:
		return slot(index)
	for i in range(HOTBAR_SLOTS, SLOTS):
		if gear_in(i) and gear_in(i).contents.find_key(item) != null:
			return cell(i, gear_in(i).contents.find_key(item))
	return NOWHERE


## True when a thing with this id is in a slot or in worn gear, where the player can reach it.
func has(id: String) -> bool:
	return all().any(func(item: Item) -> bool: return item.id == id and find(item) != NOWHERE)


## Every single thing, also what is in gear that is not worn.
func all() -> Array[Item]:
	var found: Array[Item] = []
	var left: Array = slots.duplicate()
	while not left.is_empty():
		var item: Item = left.pop_back()
		if item:
			found.append(item)
			if item is Gear:
				left.append_array(item.contents.values())
	return found


## True when a place is meant for such a thing and large enough, whatever is there now.
func fits(place: Vector3i, item: Item, turned := false) -> bool:
	if place == NOWHERE:
		return false
	if is_cell(place):
		var gear := gear_in(place.x)
		# Nothing goes inside itself.
		return gear != null and gear != item and gear.encloses(Vector2i(place.y, place.z), item.extent_when(turned))
	if place.x < WEAPON_SLOTS:
		return item.is_weapon()
	if place.x < HOTBAR_SLOTS:
		return not item.is_weapon()
	return item is Gear and item.worn_as == GEAR[place.x - HOTBAR_SLOTS]


## Finds a place for a new thing and puts it there: worn, in the hotbar, or in the
## gear that is worn. Returns the place, or NOWHERE when there is no room.
func add(item: Item) -> Vector3i:
	var order: Array[Vector3i] = []
	# Spare gear is better in a pack than in the way in the hands.
	if item is Gear:
		order.append(slot(slot_for(item.worn_as)))
	else:
		for i in HOTBAR_SLOTS:
			order.append(slot(i))
	for place in order:
		if fits(place, item) and slots[place.x] == null:
			_put(place, item, false)
			return place
	if _stow(item):
		return find(item)
	if item is Gear:
		for i in range(WEAPON_SLOTS, HOTBAR_SLOTS):
			if slots[i] == null:
				_put(slot(i), item, false)
				return slot(i)
	return NOWHERE


## Moves a thing. One thing in the way trades places with it, or goes elsewhere in
## the gear if it is too big for that. False, and nothing changed, when it cannot be.
func move(from: Vector3i, to: Vector3i, turned := false) -> bool:
	var before := _remember()
	if _try_move(from, to, turned):
		return true
	_restore(before)
	return false


func can_move(from: Vector3i, to: Vector3i, turned := false) -> bool:
	var before := _remember()
	var possible := _try_move(from, to, turned)
	_restore(before)
	return possible


## Turns a thing in gear on its side, or back. Where that does not fit, it shifts as
## little as it must, but always still covers part of where it was.
func turn(place: Vector3i) -> bool:
	var item := at(place)
	if item == null or not is_cell(place):
		return false
	var corner := Vector2i(place.y, place.z)
	var before := Rect2i(corner, item.extent())
	var after := item.extent_when(not item.turned)
	var corners: Array[Vector2i] = []
	for y in range(before.position.y - after.y + 1, before.end.y):
		for x in range(before.position.x - after.x + 1, before.end.x):
			corners.append(Vector2i(x, y))
	corners.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - corner).length_squared() < (b - corner).length_squared())
	var was_turned := item.turned
	_take(place)
	for other in corners:
		if _is_free(cell(place.x, other), item, not was_turned):
			_put(cell(place.x, other), item, not was_turned)
			return true
	_put(place, item, was_turned)
	return false


func _is_free(place: Vector3i, item: Item, turned: bool) -> bool:
	return fits(place, item, turned) and _in_the_way(place, item, turned).is_empty()


func _in_the_way(place: Vector3i, item: Item, turned: bool) -> Array[Vector3i]:
	var found: Array[Vector3i] = []
	if is_cell(place):
		for corner in gear_in(place.x).in_the_way(Vector2i(place.y, place.z), item.extent_when(turned)):
			found.append(cell(place.x, corner))
	elif slots[place.x]:
		found.append(place)
	return found


func _put(place: Vector3i, item: Item, turned: bool) -> void:
	item.turned = turned and is_cell(place)
	if is_cell(place):
		gear_in(place.x).contents[Vector2i(place.y, place.z)] = item
	else:
		slots[place.x] = item


func _take(place: Vector3i) -> void:
	if is_cell(place):
		gear_in(place.x).contents.erase(Vector2i(place.y, place.z))
	else:
		slots[place.x] = null


## Puts a thing in the first room for it in worn gear. Long things stand if they can.
func _stow(item: Item) -> bool:
	for i in range(HOTBAR_SLOTS, SLOTS):
		var gear := gear_in(i)
		if gear == null:
			continue
		var stands := item.bag_size().x > item.bag_size().y
		for turned: bool in [stands, not stands]:
			for corner in gear.cells_of_room():
				if _is_free(cell(i, corner), item, turned):
					_put(cell(i, corner), item, turned)
					return true
	return false


func _try_move(from: Vector3i, to: Vector3i, turned: bool) -> bool:
	var item := at(from)
	if item == null:
		return false
	_take(from)
	if not fits(to, item, turned):
		return false
	var others := _in_the_way(to, item, turned)
	if others.size() > 1:
		return false
	var other := at(others[0]) if others.size() == 1 else null
	if other:
		_take(others[0])
	_put(to, item, turned)
	if other == null:
		return true
	for way: bool in [other.turned, not other.turned]:
		if _is_free(from, other, way):
			_put(from, other, way)
			return true
	return is_cell(from) and _stow(other)


## Enough to undo a move with.
func _remember() -> Array:
	var things := {}
	for item in all():
		things[item] = [item.turned, item.contents.duplicate() if item is Gear else null]
	return [slots.duplicate(), things]


func _restore(before: Array) -> void:
	slots.assign(before[0])
	for item: Item in before[1]:
		item.turned = before[1][item][0]
		if item is Gear:
			item.contents = before[1][item][1]
