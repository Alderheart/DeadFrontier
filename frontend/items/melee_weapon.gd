class_name MeleeWeapon
extends Item
## A weapon swung with one hand. To add another, make a new .tres file in items/,
## an entry with the same id in backend/melee.json, and its 3D model.
##
## A swing has three parts: winding up, the strike and recovering. How long each
## takes, what it costs and what it does to a zombie all follow from the weapon's
## power, length, weight, speed and damage type. Only damage and noise are apart.
##
## As with guns, the backend's numbers win, and a test checks that the two agree.

## Blunt weapons stagger for longer. Sharp ones carry on through the first body, so
## they can hit one more.
const DAMAGE_TYPES := ["blunt", "sharp"]
const TARGETS := {"blunt": 2, "sharp": 3}
const STAGGER := {"blunt": 1.0, "sharp": 0.8}
## From the middle of the player to the far end of the arm, in meters.
const ARM_REACH := 1.05

@export_group("Also in the backend")
@export var type := "melee"
@export var damage := 20.0
## How hard it hits: how far zombies are knocked back, and how much they bleed. On
## the same scale as a gun's.
@export_range(1.0, 10.0) var power := 3.0
## In meters. Longer reaches further.
@export var length := 0.35
## In kilograms. Heavier swings slower and tires more, but staggers for longer.
@export var weight := 0.6
## How many times as fast it swings as its weight alone would have it, for something
## quick such as a knife. Each swing then costs that much less energy and staggers that
## much more briefly, or a fast weapon would hold a zombie still for good.
@export_range(0.5, 3.0) var speed := 1.0
@export_enum("blunt", "sharp") var damage_type := "blunt"
## Zombies this close, in meters, hear it hit one of them. Blunt weapons are louder
## than sharp ones, and all are quieter than any gun.
@export var hearing_range := 12.0


func is_weapon() -> bool:
	return true


## Seconds spent drawing the weapon back.
func windup_time() -> float:
	return (0.28 + 0.07 * weight) / speed


## Seconds the weapon takes to come round. It hits partway through.
func strike_time() -> float:
	return (0.15 + 0.02 * weight) / speed


## Seconds of following through and getting back on guard.
func recovery_time() -> float:
	return (0.36 + 0.10 * weight) / speed


func energy_cost() -> float:
	return (12.0 + 5.0 * weight) / speed


## How far from the player's middle it touches a body, in meters.
func reach() -> float:
	return ARM_REACH + length


## How many zombies one swing can hit.
func targets() -> int:
	return TARGETS[damage_type]


## Seconds a zombie that is hit reels for.
func stagger_time() -> float:
	return (0.52 + 0.12 * weight) * STAGGER[damage_type] / speed


## How fast a zombie that is hit is pushed back at first, in meters a second.
func push() -> float:
	return 1.3 + 0.7 * power


## How fast a kill throws the body, in meters a second. The same as a gun of this power.
func knockback() -> float:
	return power * Gun.KNOCKBACK_PER_POWER


## Takes over the backend's stats. Anything missing or senseless is left as it is.
func use_stats(stats: Dictionary) -> void:
	for key: String in ["name", "type"]:
		if stats.get(key) is String and not stats[key].is_empty():
			set(key, stats[key])
	for key: String in ["damage", "length", "weight"]:
		if stats.get(key) is float and stats[key] > 0.0:
			set(key, stats[key])
	if stats.get("power") is float:
		power = clampf(stats.power, 1.0, 10.0)
	if stats.get("speed") is float:
		speed = clampf(stats.speed, 0.5, 3.0)
	if stats.get("hearing_range") is float and stats.hearing_range >= 0.0:
		hearing_range = stats.hearing_range
	if stats.get("damage_type") in DAMAGE_TYPES:
		damage_type = stats.damage_type
