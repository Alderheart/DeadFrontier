class_name FrameBudget
extends RefCounted
## Spreads slow work over several frames. Call `await budget.check()` between
## pieces of work: it waits for the next frame once this frame's time is used up.
## Without a tree it never waits, which is what tests and loading screens want.

## How many things empty() lets go of before it looks at the time.
const AT_ONCE := 64

var tree: SceneTree
var usec := 0
var _start := 0


func _init(scene_tree: SceneTree = null, milliseconds := 4.0) -> void:
	tree = scene_tree
	usec = int(milliseconds * 1000.0)
	_start = Time.get_ticks_usec()


func check() -> void:
	if tree != null and Time.get_ticks_usec() - _start > usec:
		await tree.process_frame
		_start = Time.get_ticks_usec()


## Empties what an object holds, a little at a time. Letting go of the thousands of
## things a map tile is made from takes tens of milliseconds on a phone, and would
## otherwise happen all at once. Only for objects nobody uses any more.
func let_go_of(holder: Object) -> void:
	for property in holder.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			await empty(holder.get(property.name))


## Empties an array or dictionary a little at a time. Anything else stays as it is.
func empty(value: Variant) -> void:
	if tree == null:
		return
	if value is Array and not value.is_read_only():
		while value.size() > AT_ONCE:
			value.resize(value.size() - AT_ONCE)
			await check()
		value.clear()
	elif value is Dictionary and not value.is_read_only():
		if value.size() > AT_ONCE:
			var keys: Array = value.keys()
			for i in keys.size():
				value.erase(keys[i])
				if i % AT_ONCE == 0:
					await check()
		value.clear()
