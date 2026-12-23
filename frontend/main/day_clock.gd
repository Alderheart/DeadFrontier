class_name DayClock
extends RefCounted
## What time of day it is in a game. It only counts, and knows nothing of the
## screen, so a game server can use it too. There is no night yet: after sunset
## comes the next sunrise.

const SUNRISE := 6.0
const SUNSET := 18.0
## Real seconds that one hour of the day takes, so a day lasts 24 minutes.
const SECONDS_PER_HOUR := 120.0

# The hour it was when this clock was made, and when that was.
var _start: float
var _made := Time.get_ticks_msec()


## For a game that has gone on for `age` seconds. The hour it began at comes from
## its seed, so that everyone in it has the same time.
func _init(run_seed: int, age := 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "time of day"])
	_start = rng.randf_range(SUNRISE, SUNSET) + age / SECONDS_PER_HOUR


## From SUNRISE up to SUNSET. Counted from the real time and not from frames, or a
## phone that was paused or asleep would fall behind the others.
func hour() -> float:
	return wrapf(_start + (Time.get_ticks_msec() - _made) / 1000.0 / SECONDS_PER_HOUR, SUNRISE, SUNSET)


## Makes it another time, from where it goes on.
func set_hour(to: float) -> void:
	_start = to
	_made = Time.get_ticks_msec()


## An hour as people write it, such as "7:30".
static func words(at: float) -> String:
	var minutes := int(at * 60.0 + 0.001)
	return "%d:%02d" % [minutes / 60, minutes % 60]
