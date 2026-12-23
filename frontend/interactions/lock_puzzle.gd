class_name LockPuzzle
extends RefCounted
## The rules of picking a pin tumbler lock, apart from the screen and the controls.
##
## The wrench turns the lock a little, which makes one pin at a time bind. The pick
## lifts that pin until its gap is at the shear line, where it sets. Then another pin
## binds. Once all are set the lock is free to turn. Too little pressure lets set
## pins drop again. Too much of it, or lifting the binding pin past the line, strains
## the pick until it slips and every pin drops.
##
## The level and the seed decide everything about a lock, so a server can give them
## out and work out the same one.

signal pin_set
signal pin_dropped
signal slipped

## One entry for each level.
## "tolerance": how far from the line a pin still sets, in the units of `needs`.
## "zone": how much of the wrench's way is right, out of 1.
## "shows": whether the binding pin is marked before the pick has found it.
const LEVELS: Array[Dictionary] = [
	{ "pins": 2, "tolerance": 4.0, "zone": 0.4, "shows": true },
	{ "pins": 3, "tolerance": 3.2, "zone": 0.33, "shows": true },
	{ "pins": 4, "tolerance": 2.6, "zone": 0.27, "shows": false },
	{ "pins": 5, "tolerance": 2.1, "zone": 0.22, "shows": false },
	{ "pins": 6, "tolerance": 1.7, "zone": 0.18, "shows": false },
]
## The least and the most a pin has to be lifted.
const LIFT := Vector2(16, 30)
## A pin stops this far past the line.
const PAST_LINE := 8.0
## How long a pin has to be held at the line, so that sweeping past does not set it.
const SET_TIME := 0.12
## Between one pin dropping and the next, without enough pressure.
const DROP_TIME := 0.35
## Strain gained and lost each second, out of 1.
const LIFT_STRAIN := 1.4
const TURN_STRAIN := 0.8
const RELIEF := 0.9

## From 1 to LEVELS.size().
var level: int
var tolerance: float
var shows: bool
## How far each pin has to be lifted, from the front of the lock to the back.
var needs: Array[float] = []
## The pins in the order they bind.
var order: Array[int] = []
## How many of `order` are set.
var set_count := 0
## The pressure on the wrench has to be between these, from 0 to 1.
var zone_from: float
var zone_to: float
## At 1 the pick slips.
var strain := 0.0

var _at_line := 0.0
var _loose := 0.0


func _init(for_level: int, lock_seed: int) -> void:
	level = clampi(for_level, 1, LEVELS.size())
	var rules := LEVELS[level - 1]
	tolerance = rules.tolerance
	shows = rules.shows
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([lock_seed, level])
	for i: int in rules.pins:
		needs.append(rng.randf_range(LIFT.x, LIFT.y))
		order.insert(rng.randi_range(0, i), i)
	var middle := rng.randf_range(0.4, 0.7)
	zone_from = middle - rules.zone / 2.0
	zone_to = middle + rules.zone / 2.0


## Every pin is set, so the lock turns.
func is_free() -> bool:
	return set_count == order.size()


func is_set(pin: int) -> bool:
	return order.find(pin) < set_count


## The pin that can be set next, or -1 when all are.
func binding() -> int:
	return -1 if is_free() else order[set_count]


func is_holding(pressure: float) -> bool:
	return pressure >= zone_from


func is_too_tight(pressure: float) -> bool:
	return pressure > zone_to


## Moves time on, with this pressure on the wrench and the pick lifting `pin` this
## far. `pin` is -1 when it touches none.
func step(pressure: float, pin: int, lift: float, delta: float) -> void:
	if is_free():
		strain = 0.0
		return
	var holding := is_holding(pressure)
	var tight := is_too_tight(pressure)
	_loose = 0.0 if holding else _loose + delta
	if _loose >= DROP_TIME and set_count > 0:
		_loose = 0.0
		set_count -= 1
		pin_dropped.emit()
	var off := lift - needs[pin] if pin >= 0 and pin == binding() else -INF
	var over := holding and off > tolerance
	if over or tight:
		strain += ((LIFT_STRAIN if over else 0.0) + (TURN_STRAIN if tight else 0.0)) * delta
	else:
		strain = maxf(strain - RELIEF * delta, 0.0)
	if strain >= 1.0:
		strain = 0.0
		set_count = 0
		_at_line = 0.0
		slipped.emit()
		return
	_at_line = _at_line + delta if holding and not tight and absf(off) <= tolerance else 0.0
	if _at_line >= SET_TIME:
		_at_line = 0.0
		set_count += 1
		pin_set.emit()
