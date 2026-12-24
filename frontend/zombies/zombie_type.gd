class_name ZombieType
extends Resource
## The stats of one type of zombie. Each has a .tres file in zombies/types/ and an
## entry with the same id in backend/zombies.json.
##
## As with guns, the backend's numbers win, and a test checks that the two agree.
## What a type looks like is in ZombieModel.

@export var id := ""
@export var name := ""
@export var health := 35.0
## In meters a second.
@export var speed := 2.67
## How much faster or slower than that one zombie can be, in percent.
@export var speed_variation := 18.5
## How many of them run at the player once they give chase, in percent.
@export var run_chance := 15.0
## How fast those run, in meters a second, before the same variation.
@export var run_speed := 4.6
## Health one hit takes from the player.
@export var damage := 13.0
## Seconds one attack takes, from the start of the wind-up until it can attack again.
@export var attack_interval := 1.2
## Seconds a hit staggers the player for.
@export var stagger := 0.35
## How close it must be to attack, in meters, from middle to middle.
@export var attack_range := 1.45
## How far ahead it sees the player, in meters.
@export var notice_range := 12.0
## How wide it sees, from its far left to its far right, in degrees.
@export var view_angle := 130.0
## Seconds between noticing something and going after it.
@export var reaction_time := 0.4
## How often it turns up, next to the other types' shares.
@export var share := 1.0


## The walking speed of one zombie, where `pace` is from -1, the slowest, to 1, the fastest.
func speed_at(pace: float) -> float:
	return speed * (1.0 + pace * speed_variation / 100.0)


## The same for running, which is never slower than walking.
func run_speed_at(pace: float) -> float:
	return maxf(run_speed, speed) * (1.0 + pace * speed_variation / 100.0)


## How fast a hit pushes the player back at first, in meters a second.
func push() -> float:
	return 2.0 + 5.0 * stagger


## Takes over the backend's stats. Anything missing or senseless is left as it is.
func use_stats(stats: Dictionary) -> void:
	if stats.get("name") is String and not stats.name.is_empty():
		name = stats.name
	for key: String in ["health", "speed", "run_speed", "attack_interval", "attack_range"]:
		if stats.get(key) is float and stats[key] > 0.0:
			set(key, stats[key])
	for key: String in ["run_chance", "damage", "stagger", "notice_range", "reaction_time", "share"]:
		if stats.get(key) is float and stats[key] >= 0.0:
			set(key, stats[key])
	if stats.get("view_angle") is float:
		view_angle = clampf(stats.view_angle, 0.0, 360.0)
	if stats.get("speed_variation") is float:
		speed_variation = clampf(stats.speed_variation, 0.0, 90.0)
