class_name Minimap
extends Control
## A small north-up map in the top right corner: streets, buildings
## and their doors, the player and the zombies that can be seen. Each chunk
## brings its own flat meshes, so a frame costs a few draw calls.

const SIZE := 150.0
## World meters from the middle of the minimap to its edge.
const REACH := 70.0
const BACKGROUND := Color(0.16, 0.19, 0.15, 0.8)
const BORDER := Color(1, 1, 1, 0.35)
const PLAYER := Color(0.35, 0.7, 1.0)
const ZOMBIE_AWAKE := Color(1.0, 0.3, 0.25)
const ZOMBIE_IDLE := Color(0.55, 0.85, 0.45)
## Which edge each letter sits on. They never move, as the map never turns.
const COMPASS := { "N": Vector2.UP, "E": Vector2.RIGHT, "S": Vector2.DOWN, "W": Vector2.LEFT }
const COMPASS_SIZE := 13
## The dark tab behind each letter, so it reads over pale buildings.
const COMPASS_TAB := Vector2(16, 15)
const COMPASS_BACK := Color(0.08, 0.09, 0.08, 0.8)
const COMPASS_NORTH := Color(1.0, 0.85, 0.35)
const COMPASS_OTHER := Color(1, 1, 1, 0.85)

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
	# After every chunk's ground. A door can lie just past its own chunk's edge.
	for chunk: MapChunk in town.chunks.values():
		if chunk.minimap_doors and view.intersects(_flat_bounds(chunk.minimap_doors)):
			draw_mesh(chunk.minimap_doors, null)
	draw_set_transform(Vector2.ZERO)
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		if not zombie.visible:
			continue
		var at := size / 2.0 + (Vector2(zombie.global_position.x, zombie.global_position.z) - here) * zoom
		if Rect2(Vector2.ZERO, size).has_point(at):
			draw_rect(Rect2(at - Vector2(2.5, 2.5), Vector2(5, 5)),
					ZOMBIE_AWAKE if zombie.state != Zombie.State.IDLE else ZOMBIE_IDLE)
	# The player, as an arrow pointing where they face.
	var way: Vector3 = player.model.facing()
	var facing := Vector2(way.x, way.z).normalized()
	if facing == Vector2.ZERO:
		facing = Vector2.UP
	var middle := size / 2.0
	var side := facing.orthogonal()
	draw_colored_polygon(PackedVector2Array([middle + facing * 7.0, middle - facing * 4.0 + side * 4.5, middle - facing * 2.0, middle - facing * 4.0 - side * 4.5]), PLAYER)
	draw_rect(Rect2(Vector2.ZERO, size), BORDER, false, 1.0)
	_draw_compass()


## Where a flat mesh lies, in world meters.
static func _flat_bounds(mesh: ArrayMesh) -> Rect2:
	var box := mesh.get_aabb()
	return Rect2(box.position.x, box.position.y, box.size.x, box.size.y)


func _draw_compass() -> void:
	var font := get_theme_default_font()
	# Puts the middle of a capital, not of the whole line, in the middle of its tab.
	var baseline := font.get_ascent(COMPASS_SIZE) * 0.38
	for letter: String in COMPASS:
		var middle: Vector2 = size / 2.0 + COMPASS[letter] * (size - COMPASS_TAB) / 2.0
		draw_rect(Rect2(middle - COMPASS_TAB / 2.0, COMPASS_TAB), COMPASS_BACK)
		draw_string(font, middle + Vector2(-COMPASS_TAB.x / 2.0, baseline), letter, HORIZONTAL_ALIGNMENT_CENTER,
				COMPASS_TAB.x, COMPASS_SIZE, COMPASS_NORTH if letter == "N" else COMPASS_OTHER)
