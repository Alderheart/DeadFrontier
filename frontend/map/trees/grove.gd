class_name Grove
extends RefCounted
## The meshes of one chunk's trees, grown a few trees at a time so that a phone keeps
## its pace. WorldMap grows them ahead in idle frames.

var wood := MeshBuilder.new()
var leaves := MeshBuilder.new()
var shade := MeshBuilder.new()
var done := false

var _trees: Array
var _ground: Terrain
var _next := 0


func _init(trees: Array, ground: Terrain = null) -> void:
	_trees = trees
	_ground = ground


## Grows trees until a time in microseconds, but always at least one.
func work(until: int) -> void:
	while _next < _trees.size():
		var from := [wood.vertices.size(), leaves.vertices.size(), shade.vertices.size()]
		TreeKit.build(_trees[_next], wood, leaves, shade)
		if _ground:
			# A tree stands upright wherever it is, so all of it rises with its foot.
			var height := _ground.at(_trees[_next].at)
			Terrain.lift(wood, from[0], height)
			Terrain.lift(leaves, from[1], height)
			Terrain.lift(shade, from[2], height)
		_next += 1
		if Time.get_ticks_usec() >= until:
			break
	done = _next >= _trees.size()


func finish() -> void:
	while not done:
		work(Time.get_ticks_usec() + 1000000)
