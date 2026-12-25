class_name SupplyUse
extends RefCounted
## One timed use of the supply in a hand. Both peers track the same item and
## chosen target; merely starting, stopping or changing hands cannot spend it.

var item: Consumable
var slot := -1
var target := ""
var elapsed := 0.0


func active() -> bool:
	return item != null


## Default treatment chooses the body part missing the most HP.
static func target_for(kind: Consumable, condition: Condition) -> String:
	if kind.restores != "health":
		return kind.restores
	var worst := 0.0
	var found := ""
	for part: String in BodyHealth.PARTS:
		var missing: float = condition.body.most[part] - condition.body.left[part]
		if missing > worst:
			found = part
			worst = missing
	return found


static func permits(kind: Consumable, condition: Condition, to: String) -> bool:
	if not kind or not condition.is_alive() or kind.amount <= 0.0 or not kind.targets(to):
		return false
	if to in BodyHealth.PARTS:
		return condition.body.left[to] < condition.body.most[to]
	return to in ["thirst", "hunger"] and condition.get(to) < condition.get("max_" + to)


func begin(carried: Belongings, condition: Condition, hand: int, to := "") -> bool:
	if active() or hand < Belongings.WEAPON_SLOTS or hand >= Belongings.HOTBAR_SLOTS:
		return false
	var kind := carried.slots[hand] as Consumable
	if not kind:
		return false
	var chosen := target_for(kind, condition) if to.is_empty() else to
	if not permits(kind, condition, chosen):
		return false
	item = kind
	slot = hand
	target = chosen
	elapsed = 0.0
	return true


func still_held(carried: Belongings, hand: int) -> bool:
	return active() and slot == hand and carried.slots[slot] == item


func tick(delta: float) -> void:
	if active():
		elapsed += delta


func progress() -> float:
	return clampf(elapsed / item.use_seconds, 0.0, 1.0) if active() else -1.0


func complete(carried: Belongings, condition: Condition, hand: int, early := 0.0) -> bool:
	if not still_held(carried, hand) or elapsed + early < item.use_seconds:
		cancel()
		return false
	var place := Belongings.slot(slot)
	var used := carried.treat(condition.body, target, place) if item.restores == "health" else carried.consume(condition, target, place)
	cancel()
	return used


func cancel() -> void:
	item = null
	slot = -1
	target = ""
	elapsed = 0.0
