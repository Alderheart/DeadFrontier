class_name CrouchButton
extends TouchButton
## Makes the player crouch when tapped, and stand up when tapped once more. It is lit
## while they crouch.

const ART := preload("res://ui/crouch.png")
const ART_ON := preload("res://ui/crouch_on.png")

var _was_on := false


func _art() -> Texture2D:
	return ART_ON if player.crouching else ART


func _on_held(held: bool) -> void:
	if held:
		player.toggle_crouch()


func _process(delta: float) -> void:
	super(delta)
	if player.crouching != _was_on:
		_was_on = player.crouching
		queue_redraw() # sprinting gets up too
