class_name VehicleState
extends RefCounted
## What a working vehicle allows, apart from the screen and the controls, so that a
## server can run it. It starts out locked. Once its lock is picked anyone can get in,
## one at a time, and whoever sits in it can start the engine.

var lock_level: int
var lock_seed: int
var locked := true
var running := false
## Who sits at the wheel, or null.
var driver: Variant = null


func _init(level: int, for_seed: int) -> void:
	lock_level = level
	lock_seed = for_seed


## Its lock has been picked.
func unlock() -> void:
	locked = false


## False when it is locked or taken.
func enter(who: Variant) -> bool:
	if locked or driver != null:
		return false
	driver = who
	return true


func leave(who: Variant) -> void:
	if driver == who:
		driver = null


## The key has been turned. Only the driver reaches it.
func start(who: Variant) -> bool:
	if driver == null or driver != who or running:
		return false
	running = true
	return true


## For Wire. `who` is the driver's number, or 0.
func tell(who: int) -> Dictionary:
	return { "level": lock_level, "lock": lock_seed, "locked": locked, "running": running, "driver": who }
