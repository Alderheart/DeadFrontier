class_name Minimap
extends Control
## A small north-up map in the top left corner: streets, buildings and their
## doors, the player, other players and the zombies the player has met. Each chunk brings its own
## flat meshes, so a frame costs a few draw calls.
##
## The map is first drawn very small, one pixel for each pixel of the art, and
## ui/minimap.gdshader then turns that picture into pixel art.

## Its width in pixels of the art, with the frame.
const FRAME := 78
## How many of those the frame covers on each side.
const RIM := 5
## How wide one pixel of the art is drawn, as on the touch controls.
const PIXEL := TouchControls.PIXEL
const SIZE := FRAME * PIXEL
## World meters to one pixel of the map.
const METERS := 2.0
const CORNER := Vector2(12, 14)
## The arrow's width in pixels, and how many directions it is drawn in.
const ARROW := 13
const ARROW_TURNS := 16
## Turns the player's blue arrow yellow, for other players. Green would not show on grass.
const FRIEND := Color(3.0, 1.5, 0.3)
## How far from the edge the arrow of a player beyond it stays, in pixels of the art.
const EDGE := 5
## The map's width in pixels. One more on each side than fits in the frame, as
## the map slides by parts of a pixel while the player walks.
const MAP := FRAME - RIM * 2 + 2
## Made by tools/make_controls.gd.
const FRAME_ART := preload("res://ui/minimap_frame.png")
const PLAYER := preload("res://ui/minimap_player.png")
const ZOMBIE_AWAKE := preload("res://ui/minimap_zombie_awake.png")
const ZOMBIE_IDLE := preload("res://ui/minimap_zombie_idle.png")

var town: Town
var player: Node3D

var _viewport := SubViewport.new()
## Draws the flat map inside the viewport.
var _flat := Node2D.new()
## Shows the finished map, cut off at the frame.
var _window := Control.new()
var _ground := TextureRect.new()
## Drawn over the map: zombies, the player and the frame.
var _over := Control.new()
## The world place, in map pixels, of the map's first pixel.
var _corner := Vector2.ZERO


func _ready() -> void:
	position = CORNER
	size = Vector2.ONE * SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST

	_viewport.size = Vector2i(MAP, MAP)
	_viewport.disable_3d = true
	_viewport.transparent_bg = true
	add_child(_viewport)
	var unblended := ShaderMaterial.new()
	unblended.shader = preload("res://ui/minimap_flat.gdshader")
	_flat.material = unblended
	_flat.draw.connect(_draw_flat)
	_viewport.add_child(_flat)

	_window.position = Vector2.ONE * RIM * PIXEL
	_window.size = size - _window.position * 2.0
	_window.clip_contents = true
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_window)
	_ground.texture = _viewport.get_texture()
	_ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ground.size = Vector2.ONE * MAP * PIXEL
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://ui/minimap.gdshader")
	_ground.material = paint
	_window.add_child(_ground)

	_over.size = _window.size
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_people)
	_window.add_child(_over)
	var frame := TextureRect.new()
	frame.texture = FRAME_ART
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.size = size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)


func _process(_delta: float) -> void:
	var shown := is_visible_in_tree() and town != null and player != null
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if shown else SubViewport.UPDATE_DISABLED
	if not shown:
		return
	# The map is only ever drawn at whole pixels, so shapes do not shimmer as
	# they pass. The finished picture slides by what is left over.
	var top_left := Vector2(player.global_position.x, player.global_position.z) / METERS - Vector2.ONE * MAP / 2.0
	_corner = top_left.round()
	_ground.position = (_corner - top_left - Vector2.ONE) * PIXEL
	_ground.material.set_shader_parameter("corner", _corner)
	_flat.queue_redraw()
	_over.queue_redraw()


func _draw_flat() -> void:
	_flat.draw_set_transform(-_corner, 0.0, Vector2.ONE / METERS)
	var view := Rect2(_corner * METERS, Vector2.ONE * MAP * METERS)
	for chunk: MapChunk in town.chunks.values():
		# By what is drawn, as buildings can reach far past their chunk.
		if chunk.minimap_mesh and view.intersects(_flat_bounds(chunk.minimap_mesh)):
			_flat.draw_mesh(chunk.minimap_mesh, null)
	# After every chunk's ground. A door can lie just past its own chunk's edge.
	for chunk: MapChunk in town.chunks.values():
		if chunk.minimap_doors and view.intersects(_flat_bounds(chunk.minimap_doors)):
			_flat.draw_mesh(chunk.minimap_doors, null)


func _draw_people() -> void:
	var reach := Rect2(Vector2.ZERO, _over.size)
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		if not zombie.visible or not zombie.met:
			continue
		# On a whole pixel of the map, so one standing still never jitters.
		var pixel := (Vector2(zombie.global_position.x, zombie.global_position.z) / METERS).floor() - _corner
		var art := ZOMBIE_AWAKE if zombie.state != Zombie.State.IDLE else ZOMBIE_IDLE
		var extent := art.get_size() * PIXEL
		var at := _ground.position + (pixel + Vector2(0.5, 0.5)) * PIXEL
		if reach.has_point(at):
			_over.draw_texture_rect(art, Rect2(at - extent / 2.0, extent), false)
	for other: OtherPlayer in get_tree().get_nodes_in_group("other_players"):
		if other == player:
			continue # being watched, and so drawn in the middle
		# One further off waits at the edge, so that friends can find each other.
		var off := Vector2(other.global_position.x - player.global_position.x, other.global_position.z - player.global_position.z) / METERS * PIXEL
		var most := _over.size / 2.0 - Vector2.ONE * EDGE * PIXEL
		_draw_arrow(_over.size / 2.0 + off.clamp(-most, most), other.model.facing(), FRIEND)
	_draw_arrow(_over.size / 2.0, player.model.facing(), Color.WHITE)


func _draw_arrow(at: Vector2, way: Vector3, tint: Color) -> void:
	var turn := posmod(roundi(Vector2.UP.angle_to(Vector2(way.x, way.z)) / TAU * ARROW_TURNS), ARROW_TURNS)
	var width := ARROW * PIXEL
	_over.draw_texture_rect_region(PLAYER, Rect2(at - Vector2.ONE * width / 2.0, Vector2.ONE * width),
			Rect2(turn * ARROW, 0, ARROW, ARROW), tint)


## Where a flat mesh lies, in world meters.
static func _flat_bounds(mesh: ArrayMesh) -> Rect2:
	var box := mesh.get_aabb()
	return Rect2(box.position.x, box.position.y, box.size.x, box.size.y)
