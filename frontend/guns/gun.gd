class_name Gun
extends Item
## One kind of gun. To add another, make a new .tres file in guns/ and an entry
## with the same id in backend/guns.json.
##
## The backend's numbers win. The ones in the .tres file are for playing without
## it, and a test checks that the two agree. The backend has the id and name too.

## A gun of power 1 throws a killed zombie this fast, in meters a second, and one
## of power 10 ten times that. It puts the M1911, at 3, at 5 m/s.
const KNOCKBACK_PER_POWER := 5.0 / 3.0

@export_group("Also in the backend")
@export var type := ""
@export var damage := 15.0
@export var magazine_size := 12
## How hard a kill throws the body. A pistol nudges it over; something like a
## shotgun would want about 7.
@export_range(1.0, 10.0) var power := 3.0
@export var ammo_type := ""

@export_group("Only here")
@export var fire_interval := 0.22
@export var reload_time := 1.2
## Zombies this close, in meters, hear it fire.
@export var hearing_range := 25.0

## Rounds left in the magazine. Each gun the player carries is its own copy, so
## it keeps its rounds while another is in hand.
var ammo := 0


func is_weapon() -> bool:
	return true


## How fast a kill throws the body back, in meters a second.
func knockback() -> float:
	return power * KNOCKBACK_PER_POWER


## Takes over the backend's stats. Anything missing or senseless is left as it is,
## so a bad reply cannot break the gun.
func use_stats(stats: Dictionary) -> void:
	for key: String in ["name", "type", "ammo_type"]:
		if stats.get(key) is String and not stats[key].is_empty():
			set(key, stats[key])
	# JSON numbers always arrive as floats.
	if stats.get("damage") is float and stats.damage > 0.0:
		damage = stats.damage
	if stats.get("magazine_size") is float and stats.magazine_size >= 1.0:
		magazine_size = int(stats.magazine_size)
	if stats.get("power") is float:
		power = clampf(stats.power, 1.0, 10.0)
