class_name BodyHealth
extends RefCounted
## The health of each part of the player's body. A hit lands on one part, by chance.
## Without the head or the torso the player dies; without arms
## or legs only some things get harder.
##
## It knows nothing of the screen, so that a server can use it as it is.

## What a hit can land on, from the top down.
const PARTS: Array[String] = ["head", "torso", "arms", "legs"]
## Losing all health in one of these kills at once.
const VITAL_PARTS: Array[String] = ["head", "torso"]

## The most health of each part, and the chance in percent that a hit lands there. With
## a backend, backend/vitals.json sets these.
var most := {"head": 25.0, "torso": 50.0, "arms": 30.0, "legs": 35.0}
var hit_chance := {"head": 10.0, "torso": 40.0, "arms": 35.0, "legs": 15.0}
## What gets worse once a limb has nothing left: ability -> by how many percent.
var loses := {"arms": {"melee_damage": 75.0, "swing_speed": 50.0, "accuracy": 50.0}, "legs": {"move_speed": 50.0, "sprint": 100.0}}
var left := most.duplicate()
## Decides where hits land. A test or a server can seed it.
var random := RandomNumberGenerator.new()


func total() -> float:
	return _sum(left)


func most_in_all() -> float:
	return _sum(most)


## Sets the health in all, with each part getting its share.
func share_out(amount: float) -> void:
	var share := clampf(amount / most_in_all(), 0.0, 1.0)
	for part in PARTS:
		left[part] = most[part] * share


## Makes every part larger or smaller, up to a new most in all. What is left stays.
func resize(amount: float) -> void:
	var times := amount / most_in_all()
	for part in PARTS:
		most[part] *= times
		left[part] = minf(left[part], most[part])


## Takes the backend's numbers: { part: { "max", "hit_chance", "loses" } }. Anything missing stays.
func use_rules(rules: Dictionary) -> void:
	for part in PARTS:
		if rules.get(part) is Dictionary:
			most[part] = rules[part].get("max", most[part])
			hit_chance[part] = rules[part].get("hit_chance", hit_chance[part])
			if rules[part].get("loses") is Dictionary:
				loses[part] = rules[part].loses


## How much of an ability is left, as a share: 1 with the limbs it needs, see `loses`.
func keeps(ability: String) -> float:
	var share := 1.0
	for part: String in loses:
		if left[part] <= 0.0:
			share *= 1.0 - loses[part].get(ability, 0.0) / 100.0
	return share


## Starts from what was saved, or in full health without that or after a death.
func restore(saved: Variant) -> void:
	left = most.duplicate()
	if not saved is Dictionary or PARTS.any(func(part: String) -> bool: return not saved.get(part) is float):
		return
	if VITAL_PARTS.any(func(part: String) -> bool: return saved[part] <= 0.0):
		return
	for part in PARTS:
		left[part] = clampf(saved[part], 0.0, most[part])


## Where the next hit lands.
func pick_part() -> String:
	return part_hit(random.randf())


## Which part a hit lands on. `roll` is a random number from 0 to 1. Limbs with nothing
## left are not hit any more, and the others get hit more often instead.
func part_hit(roll: float) -> String:
	var open := PARTS.filter(func(part: String) -> bool: return left[part] > 0.0)
	if open.is_empty():
		return PARTS[0]
	var chances := 0.0
	for part: String in open:
		chances += hit_chance[part]
	var at := roll * chances
	for part: String in open:
		at -= hit_chance[part]
		if at < 0.0:
			return part
	return open[-1]


## Takes health from one part. Damage beyond what it has left is lost. When that kills,
## nothing is left anywhere.
func hurt(part: String, amount: float) -> void:
	left[part] = maxf(left[part] - amount, 0.0)
	if part in VITAL_PARTS and left[part] == 0.0:
		share_out(0.0)


func _sum(parts: Dictionary) -> float:
	var sum := 0.0
	for part in PARTS:
		sum += parts[part]
	return sum
