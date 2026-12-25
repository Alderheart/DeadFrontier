class_name Consumable
extends Item
## A supply that is spent once to restore a body part, hydration or food.

@export_enum("health", "thirst", "hunger") var restores := "health"
@export var amount := 0.0


func targets(target: String) -> bool:
	return target in BodyHealth.PARTS if restores == "health" else target == restores
