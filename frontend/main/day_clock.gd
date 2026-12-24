class_name DayClock
extends RefCounted
## What time of day it is in a game. It only counts, and knows nothing of the
## screen, so the game server uses it too.

const SUNRISE := 6.0
const SUNSET := 18.0
## Real seconds that one hour takes. Nights go by twice as fast, as they are harder to
## see in: a day lasts 24 minutes and a night 12.
const DAY_HOUR := 120.0
const NIGHT_HOUR := 60.0
const DAY := (SUNSET - SUNRISE) * DAY_HOUR
const NIGHT := (24.0 - SUNSET + SUNRISE) * NIGHT_HOUR

# Seconds from sunrise when this clock was made or set, and when that was.
var _start: float
var _made := Time.get_ticks_msec()


## For a game that has gone on for `age` seconds. The hour it began at comes from
## its seed, so that everyone in it has the same time. It is always by day.
func _init(run_seed: int, age := 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "time of day"])
	_start = rng.randf_range(0.0, DAY) + age


## From 0 up to 24. Counted from the real time and not from frames, or a phone that
## was paused or asleep would fall behind the others.
func hour() -> float:
	var passed := fposmod(_start + (Time.get_ticks_msec() - _made) / 1000.0, DAY + NIGHT)
	return SUNRISE + passed / DAY_HOUR if passed < DAY else fposmod(SUNSET + (passed - DAY) / NIGHT_HOUR, 24.0)


## Makes it another time, from where it goes on.
func set_hour(to: float) -> void:
	_made = Time.get_ticks_msec()
	if is_day(to):
		_start = (to - SUNRISE) * DAY_HOUR
	else:
		_start = DAY + fposmod(to - SUNSET, 24.0) * NIGHT_HOUR


static func is_day(at: float) -> bool:
	return at >= SUNRISE and at < SUNSET


## True for a number that can be an hour, as others may send anything.
static func is_hour(at: Variant) -> bool:
	return at is float and at >= 0.0 and at < 24.0


## An hour as people write it, such as "7:30".
static func words(at: float) -> String:
	var minutes := int(at * 60.0 + 0.001)
	return "%d:%02d" % [minutes / 60, minutes % 60]
