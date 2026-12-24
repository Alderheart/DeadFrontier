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
## Each point of accuracy short of 10 lets a shot stray this much further to
## either side, in degrees. At 6, one zombie across is missed now and then from
## about 10 m, and about half the time from 23 m.
const STRAY_PER_POINT := 0.825
## A bullet in the head does this many times the damage, with any gun.
const HEADSHOT := 1.5

## The cells each type of gun takes in worn gear, across and down. A type that is
## not listed goes by its `cells`.
const BAG_SIZES := {"pistol": Vector2i(2, 2), "rifle": Vector2i(5, 2)}
## How far ahead of the player's middle the barrel ends for each type, in meters, as
## the model holds it. A type that is not listed counts as a pistol.
const MUZZLE_REACHES := {"pistol": 0.96, "rifle": 1.32}
## How many times nearer things look down the sights of each type. A type that is not
## listed counts as a pistol.
const ZOOMS := {"pistol": 1.35, "rifle": 1.8}

@export_group("Also in the backend")
@export var type := ""
@export var damage := 15.0
@export var magazine_size := 12
## How hard a kill throws the body. A pistol nudges it over; something like a
## shotgun would want about 7.
@export_range(1.0, 10.0) var power := 3.0
## How close shots stay to where the player aims. 10 never strays.
@export_range(1.0, 10.0) var accuracy := 6.0
@export var ammo_type := ""

## Seconds from one shot to the next.
@export var fire_interval := 0.22
## In seconds.
@export var reload_time := 1.2
## Zombies this close, in meters, hear it fire.
@export var hearing_range := 25.0

## Rounds left in the magazine. Each gun the player carries is its own copy, so
## it keeps its rounds while another is in hand.
var ammo := 0


func is_weapon() -> bool:
	return true


func bag_size() -> Vector2i:
	return BAG_SIZES.get(type, cells)


func muzzle_reach() -> float:
	return MUZZLE_REACHES.get(type, MUZZLE_REACHES.pistol)


## How many times nearer things look down its sights.
func zoom() -> float:
	return ZOOMS.get(type, ZOOMS.pistol)


## How fast a kill throws the body back, in meters a second.
func knockback() -> float:
	return power * KNOCKBACK_PER_POWER


## What one bullet does to a zombie.
func damage_to(in_head: bool) -> float:
	return damage * (HEADSHOT if in_head else 1.0)


## How hard it looks to hit there, for the blood.
func splash(in_head: bool) -> float:
	return power * (HEADSHOT if in_head else 1.0)


## How far to either side a shot can go from where the player aims, in radians.
func max_stray(steadiness := 1.0) -> float:
	return deg_to_rad((10.0 - accuracy * steadiness) * STRAY_PER_POINT)


## How far one shot goes astray, picked at random. Small misses are likelier than
## big ones.
func stray(steadiness := 1.0) -> float:
	return (randf() - randf()) * max_stray(steadiness)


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
	for key: String in ["fire_interval", "reload_time"]:
		if stats.get(key) is float and stats[key] > 0.0:
			set(key, stats[key])
	if stats.get("hearing_range") is float and stats.hearing_range >= 0.0:
		hearing_range = stats.hearing_range
	if stats.get("power") is float:
		power = clampf(stats.power, 1.0, 10.0)
	if stats.get("accuracy") is float:
		accuracy = clampf(stats.accuracy, 1.0, 10.0)
