class_name WarmUp
extends Node3D
## Draws each effect once, nearly invisibly, while the game starts. Browsers
## compile a shader the first time it is drawn, which would freeze the first shot.
## Copy the mesh or label here when adding an effect that appears mid-game.

const FRAMES := 3
## An `extra_cull_margin` that has a thing drawn wherever the camera looks. In first
## person it looks past all of these.
const EVERYWHERE := 16384.0


func _ready() -> void:
	for drawn: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		drawn.extra_cull_margin = EVERYWHERE
	for i in FRAMES:
		await get_tree().process_frame
	queue_free()
