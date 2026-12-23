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
## Health one hit takes from the player.
@export var damage := 10.0
## Seconds from one hit to the next.
@export var attack_interval := 0.8
## How close it must be to hit, in meters, from middle to middle.
@export var attack_range := 1.3
## How far off it sees the player, in meters.
@export var notice_range := 7.5
## Seconds between noticing something and going after it.
@export var reaction_time := 0.4
## How often it turns up, next to the other types' shares.
@export var share := 1.0


## The speed of one zombie, where `pace` is from -1, the slowest, to 1, the fastest.
func speed_at(pace: float) -> float:
	return speed * (1.0 + pace * speed_variation / 100.0)


## Takes over the backend's stats. Anything missing or senseless is left as it is.
func use_stats(stats: Dictionary) -> void:
	if stats.get("name") is String and not stats.name.is_empty():
		name = stats.name
	for key: String in ["health", "speed", "attack_interval", "attack_range"]:
		if stats.get(key) is float and stats[key] > 0.0:
			set(key, stats[key])
	for key: String in ["damage", "notice_range", "reaction_time", "share"]:
		if stats.get(key) is float and stats[key] >= 0.0:
			set(key, stats[key])
	if stats.get("speed_variation") is float:
		speed_variation = clampf(stats.speed_variation, 0.0, 90.0)
