class_name Grove
extends RefCounted
## The meshes of one chunk's trees, grown a few trees at a time so that a phone keeps
## its pace. WorldMap grows them ahead in idle frames.

var wood := MeshBuilder.new()
var leaves := MeshBuilder.new()
var shade := MeshBuilder.new()
var done := false

var _trees: Array
var _next := 0


func _init(trees: Array) -> void:
	_trees = trees


## Grows trees until a time in microseconds, but always at least one.
func work(until: int) -> void:
	while _next < _trees.size():
		TreeKit.build(_trees[_next], wood, leaves, shade)
		_next += 1
		if Time.get_ticks_usec() >= until:
			break
	done = _next >= _trees.size()


func finish() -> void:
	while not done:
		work(Time.get_ticks_usec() + 1000000)
