class_name SprintButton
extends TouchButton
## Makes the player sprint while a finger holds it down.

const ART := preload("res://ui/sprint.png")


func _art() -> Texture2D:
	return ART


func _is_useful() -> bool:
	return not player.is_tired()


func _on_held(held: bool) -> void:
	player.sprint_held = held
