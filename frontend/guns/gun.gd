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
## any side, in degrees. At 6, one zombie across is missed now and then from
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
## How close shots stay to where the player aims, standing still and at walking speed.
## 10 never strays.
@export_range(1.0, 10.0) var standing_accuracy := 6.0
@export_range(1.0, 10.0) var moving_accuracy := 1.5
## How far each shot makes the aim jump, in degrees: always up, and at most this far to
## the left or right.
@export_range(0.0, 15.0) var vertical_recoil := 2.0
@export_range(0.0, 15.0) var horizontal_recoil := 0.6
## How far the sights drift from the middle while the player looks down them standing
## still, at most, in degrees.
@export_range(0.0, 5.0) var sway := 0.7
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


## How far to any side a shot can go from where the player aims, in radians. `moving` goes
## from 0, standing still, to 1.
func max_stray(steadiness := 1.0, moving := 0.0) -> float:
	return deg_to_rad((10.0 - lerpf(standing_accuracy, moving_accuracy, moving) * steadiness) * STRAY_PER_POINT)


## How far one shot goes astray across and up, at most `most`, picked at random. Small
## misses are likelier than big ones, and none leaves the circle the crosshair shows.
static func stray(most: float) -> Vector2:
	return Vector2.from_angle(randf() * TAU) * randf() * most


## Where a swaying gun points at this many seconds, to the left and up, at most 1 from the
## middle. Waves that never line up the same way twice, so that nobody can learn it.
static func sway_at(time: float) -> Vector2:
	return Vector2(sin(time * 1.7) * 0.6 + sin(time * 2.9 + 1.0) * 0.4, sin(time * 2.3 + 2.0) * 0.6 + sin(time * 4.1) * 0.4) / sqrt(2.0)


## How far one shot makes the aim jump, in radians: to the left, and up.
func recoil() -> Vector2:
	return Vector2(deg_to_rad(randf_range(-horizontal_recoil, horizontal_recoil)), deg_to_rad(vertical_recoil))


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
	for key: String in ["power", "standing_accuracy", "moving_accuracy"]:
		if stats.get(key) is float:
			set(key, clampf(stats[key], 1.0, 10.0))
	for key: String in ["vertical_recoil", "horizontal_recoil"]:
		if stats.get(key) is float:
			set(key, clampf(stats[key], 0.0, 15.0))
	if stats.get("sway") is float:
		sway = clampf(stats.sway, 0.0, 5.0)
