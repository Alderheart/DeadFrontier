class_name SprintButton
extends TouchButton
## Makes the player sprint while a finger holds it down, or brakes the car while they
## drive.

const ART := preload("res://ui/field/sprint.svg")
const BRAKE := preload("res://ui/field/brake.svg")


func _art() -> Texture2D:
	return BRAKE if player.driving else ART


func _is_useful() -> bool:
	return player.driving or not player.is_tired()


func _on_held(held: bool) -> void:
	player.sprint_held = held
	if held:
		player.aim_on = false # nobody runs with the gun at the eye
