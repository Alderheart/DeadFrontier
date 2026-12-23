extends Node3D
## Draws each effect once, nearly invisibly, while the game starts. Browsers
## compile a shader the first time it is drawn, which would freeze the first shot.
## Copy the mesh or label here when adding an effect that appears mid-game.

const FRAMES := 3


func _ready() -> void:
	for i in FRAMES:
		await get_tree().process_frame
	queue_free()
