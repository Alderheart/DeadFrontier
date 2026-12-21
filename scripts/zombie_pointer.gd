class_name ZombiePointer
extends Control
## Points to the nearest zombie once only a few are left, because idle zombies
## do not come to you and the last ones would be hard to find.

const SHOW_AT := 3
const MARGIN := 36.0

var _at := Vector2.ZERO
var _angle := 0.0
var _shown := false


func _process(_delta: float) -> void:
	_shown = false
	var camera := get_viewport().get_camera_3d()
	var zombies := get_tree().get_nodes_in_group("zombies")
	if camera and zombies.size() <= SHOW_AT:
		var center := size / 2.0
		var nearest := Vector2.INF
		for zombie: Zombie in zombies:
			var offset := camera.unproject_position(zombie.global_position) - center
			if offset.length() < nearest.length():
				nearest = offset
		var limit := center - Vector2.ONE * MARGIN
		if nearest.is_finite() and (absf(nearest.x) > center.x or absf(nearest.y) > center.y):
			var shrink := minf(limit.x / maxf(absf(nearest.x), 0.01), limit.y / maxf(absf(nearest.y), 0.01))
			_at = center + nearest * shrink
			_angle = nearest.angle()
			_shown = true
	queue_redraw()


func _draw() -> void:
	if not _shown:
		return
	draw_set_transform(_at, _angle)
	draw_colored_polygon(PackedVector2Array([Vector2(16, 0), Vector2(-10, -12), Vector2(-10, 12)]), Color("8fd46a"))
