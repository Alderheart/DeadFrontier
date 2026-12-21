class_name HousePiece
extends StaticBody3D
## A snap-together part of a house, such as a wall. Pieces run along their X axis
## and are centered on one edge of the building grid.

const LOW_SCALE := 0.14
const CUT_TIME := 0.15

var _cut := false

@onready var body: Node3D = $Body
## Parts above head height, such as a door frame's top. These vanish when cut.
@onready var top: Node3D = get_node_or_null("Top")


## Lowers the piece so the camera can see past it. It still blocks movement.
func set_cut(cut: bool) -> void:
	if cut == _cut:
		return
	_cut = cut
	if top:
		top.visible = not cut
	create_tween().tween_property(body, "scale:y", LOW_SCALE if cut else 1.0, CUT_TIME)
