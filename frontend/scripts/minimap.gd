class_name Minimap
extends Control
## A small north-up map in the top right corner: streets, buildings, the player
## and the zombies that can be seen. Each chunk brings its own flat mesh, so a
## frame costs a few draw calls.

const SIZE := 150.0
## World meters from the middle of the minimap to its edge.
const REACH := 70.0
const BACKGROUND := Color(0.16, 0.19, 0.15, 0.8)
const BORDER := Color(1, 1, 1, 0.35)
const PLAYER := Color(0.35, 0.7, 1.0)
const ZOMBIE_AWAKE := Color(1.0, 0.3, 0.25)
const ZOMBIE_IDLE := Color(0.55, 0.85, 0.45)

var town: Town
var player: Node3D


func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -SIZE - 16.0
	offset_right = -16.0
	offset_top = 14.0
	offset_bottom = 14.0 + SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	if town == null or player == null:
		return
	var here := Vector2(player.global_position.x, player.global_position.z)
	var zoom := size.x / (REACH * 2.0)
	# Map meters to minimap pixels, with the player in the middle.
	draw_set_transform(size / 2.0 - here * zoom, 0.0, Vector2.ONE * zoom)
	var view := Rect2(here, Vector2.ZERO).grow(REACH)
	for chunk: MapChunk in town.chunks.values():
		if chunk.minimap_mesh and WorldMap.chunk_rect(chunk.chunk).intersects(view):
			draw_mesh(chunk.minimap_mesh, null)
	draw_set_transform(Vector2.ZERO)
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		if not zombie.visible:
			continue
		var at := size / 2.0 + (Vector2(zombie.global_position.x, zombie.global_position.z) - here) * zoom
		if Rect2(Vector2.ZERO, size).has_point(at):
			draw_rect(Rect2(at - Vector2(2.5, 2.5), Vector2(5, 5)),
					ZOMBIE_AWAKE if zombie.state == Zombie.State.CHASING else ZOMBIE_IDLE)
	# The player, as an arrow pointing where they face.
	var facing := Vector2(-player.global_basis.z.x, -player.global_basis.z.z).normalized()
	if facing == Vector2.ZERO:
		facing = Vector2.UP
	var middle := size / 2.0
	var side := facing.orthogonal()
	draw_colored_polygon(PackedVector2Array([middle + facing * 7.0, middle - facing * 4.0 + side * 4.5, middle - facing * 2.0, middle - facing * 4.0 - side * 4.5]), PLAYER)
	draw_rect(Rect2(Vector2.ZERO, size), BORDER, false, 1.0)
