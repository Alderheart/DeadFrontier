class_name FrameBudget
extends RefCounted
## Spreads slow work over several frames. Call `await budget.check()` between
## pieces of work: it waits for the next frame once this frame's time is used up.
## Without a tree it never waits, which is what tests and loading screens want.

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
