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
		var from := camera.get_parent_node_3d().global_position
		var nearest: Zombie = null
		for zombie: Zombie in zombies:
			# Like the minimap, it gives away none the player has not met.
			if not zombie.met:
				continue
			if nearest == null or zombie.global_position.distance_to(from) < nearest.global_position.distance_to(from):
				nearest = zombie
		var rig := camera.get_parent() as CameraRig
		var first_person := rig != null and rig.first_person
		if nearest and not camera.is_position_in_frustum(nearest.global_position + (Vector3.UP if first_person else Vector3.ZERO)):
			# Work from the ground, because points behind the camera do not project.
			var offset := (nearest.global_position - from).rotated(Vector3.UP, -camera.global_rotation.y)
			# Through the player's eyes, it points as on a map with ahead at the top.
			var direction := Vector2(offset.x, offset.z * (1.0 if first_person else absf(sin(camera.global_rotation.x))))
			# The player is not always drawn in the middle of the screen.
			var center := size / 2.0 if first_person else camera.unproject_position(from)
			var room := Vector2(size.x - center.x if direction.x > 0.0 else center.x,
					size.y - center.y if direction.y > 0.0 else center.y) - Vector2.ONE * MARGIN
			var shrink := minf(room.x / maxf(absf(direction.x), 0.01), room.y / maxf(absf(direction.y), 0.01))
			_at = center + direction * shrink
			_angle = direction.angle()
			_shown = true
	queue_redraw()


func _draw() -> void:
	if not _shown:
		return
	draw_set_transform(_at, _angle)
	draw_colored_polygon(PackedVector2Array([Vector2(16, 0), Vector2(-10, -12), Vector2(-10, 12)]), Color("8fd46a"))
