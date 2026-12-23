class_name Track
extends RefCounted
## Where someone was at each time the game server told of, to show them moving smoothly
## a moment later. The entries have an `at`; what else they hold is up to the caller.

## Someone this far from where they were has not walked there.
const JUMP := 4.0
const KEPT := 40

## The entries on both sides of the time last asked for, the same one if there is only
## one, and how far between them that time is, from 0 to 1.
var before: Variant
var after: Variant
var along := 1.0
var spot := Vector3.ZERO
var velocity := Vector3.ZERO
## [seconds on the server's clock, entry], oldest first.
var _entries: Array[Array] = []


func hear(time: float, entry: Variant) -> void:
	if not _entries.is_empty() and time <= _entries[-1][0]:
		return
	_entries.append([time, entry])
	if _entries.size() > KEPT:
		_entries.pop_front()


## Works out where they were at a time. False while nothing is known.
func seek(time: float) -> bool:
	if _entries.is_empty():
		return false
	while _entries.size() > 2 and _entries[1][0] <= time:
		_entries.pop_front()
	var next: Array = _entries[mini(1, _entries.size() - 1)]
	before = _entries[0][1]
	after = next[1]
	var apart: float = next[0] - _entries[0][0]
	along = clampf((time - _entries[0][0]) / apart, 0.0, 1.0) if apart > 0.0 else 1.0
	var jumped: bool = before.at.distance_to(after.at) > JUMP
	spot = after.at if jumped else before.at.lerp(after.at, along)
	# Past the last word of them, they stand still.
	velocity = (after.at - before.at) / apart if apart > 0.0 and along < 1.0 and not jumped else Vector3.ZERO
	velocity.y = 0.0
	return true


## The entry that holds at that time.
func current() -> Variant:
	return after if along >= 1.0 else before


## Puts something where they were.
func place(node: Node3D) -> void:
	var far := node.global_position.distance_to(spot) > JUMP
	node.global_position = spot
	node.global_rotation.y = lerp_angle(before.turn, after.turn, along)
	if far:
		node.reset_physics_interpolation()
