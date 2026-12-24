class_name AimButton
extends TouchButton
## Brings the sights of the gun up to the eye when tapped, and down again when tapped
## once more. It is no button to hold, because the same thumb looks around and fires.

const ART := preload("res://ui/aim.png")
const ART_ON := preload("res://ui/aim_on.png")

var _was_on := false


func _art() -> Texture2D:
	return ART_ON if player.aim_on else ART


func _is_useful() -> bool:
	return player.holding_gun


func _on_held(held: bool) -> void:
	if held and _is_useful():
		player.aim_on = not player.aim_on


func _process(delta: float) -> void:
	super(delta)
	if player.aim_on != _was_on:
		_was_on = player.aim_on
		queue_redraw() # sprinting turns it off too
