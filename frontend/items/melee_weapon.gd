class_name MeleeWeapon
extends Item
## A weapon swung with one hand. To add another, make a new .tres file in items/,
## an entry with the same id in backend/melee.json, and its 3D model.
##
## A swing has three parts: winding up, the strike and recovering. How long each
## takes, what it costs and what it does to a zombie all follow from the weapon's
## length, weight and damage type, so a new weapon needs no numbers but those.
##
## As with guns, the backend's numbers win, and a test checks that the two agree.

## Blunt weapons stagger for longer and throw harder. Sharp ones carry on through
## the first body, so they can hit one more.
const DAMAGE_TYPES := ["blunt", "sharp"]
const TARGETS := {"blunt": 2, "sharp": 3}
const IMPACT := {"blunt": 1.0, "sharp": 0.6}
## From the middle of the player to the far end of the arm, in meters.
const ARM_REACH := 1.05

@export_group("Also in the backend")
@export var type := "melee"
@export var damage := 20.0
## In meters. Longer reaches further.
@export var length := 0.35
## In kilograms. Heavier swings slower, tires more, and hits harder in every way
## but damage, which is its own number.
@export var weight := 0.6
@export_enum("blunt", "sharp") var damage_type := "blunt"


func is_weapon() -> bool:
	return true


## Seconds spent drawing the weapon back.
func windup_time() -> float:
	return 0.28 + 0.07 * weight


## Seconds the weapon takes to come round. It hits partway through.
func strike_time() -> float:
	return 0.15 + 0.02 * weight


## Seconds of following through and getting back on guard.
func recovery_time() -> float:
	return 0.36 + 0.10 * weight


func energy_cost() -> float:
	return 12.0 + 5.0 * weight


## How far from the player's middle it touches a body, in meters.
func reach() -> float:
	return ARM_REACH + length


## How many zombies one swing can hit.
func targets() -> int:
	return TARGETS[damage_type]


## Seconds a zombie that is hit reels for.
func stagger_time() -> float:
	return (0.52 + 0.12 * weight) * lerpf(1.0, IMPACT[damage_type], 0.5)


## How fast a zombie that is hit is pushed back at first, in meters a second.
func push() -> float:
	return (3.2 + 0.7 * weight) * IMPACT[damage_type]


## How fast a kill throws the body, in meters a second.
func knockback() -> float:
	return (5.0 + 0.9 * weight) * IMPACT[damage_type]


## Takes over the backend's stats. Anything missing or senseless is left as it is.
func use_stats(stats: Dictionary) -> void:
	for key: String in ["name", "type"]:
		if stats.get(key) is String and not stats[key].is_empty():
			set(key, stats[key])
	for key: String in ["damage", "length", "weight"]:
		if stats.get(key) is float and stats[key] > 0.0:
			set(key, stats[key])
	if stats.get("damage_type") in DAMAGE_TYPES:
		damage_type = stats.damage_type
