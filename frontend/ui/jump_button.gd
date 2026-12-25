class_name JumpButton
extends TouchButton
## Makes the player jump when a finger lands on it.

const ART := preload("res://ui/field/jump.svg")


func _art() -> Texture2D:
	return ART


func _on_held(held: bool) -> void:
	if held:
		player.jump()
