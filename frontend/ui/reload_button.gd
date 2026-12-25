class_name ReloadButton
extends TouchButton
## Reloads the gun in hand when tapped. Faint when there is nothing to reload.

const ART := preload("res://ui/field/reload.svg")


func _art() -> Texture2D:
	return ART


func _is_useful() -> bool:
	return player.can_reload()


func _on_held(held: bool) -> void:
	if held:
		player.reload()
