class_name Minimap
extends Control
## A small round map in the top left corner, with the player in the middle and the way
## they look at the top: streets, buildings and their doors, other players, and the
## zombies the player has met and has no wall in front of. Each chunk brings its own flat
## meshes, so a frame costs a few draw calls.
##
## The map is first drawn very small, one pixel for each pixel of the art, and
## ui/minimap.gdshader then turns that picture into pixel art. Only the finished
## picture is turned, so its pixels stay the same ones as the player looks around.

## Its width in pixels of the art, with the frame.
const FRAME := 78
## How many of those the frame covers on each side.
const RIM := 5
## How wide one pixel of the art is drawn, as on the touch controls.
const PIXEL := TouchControls.PIXEL
const SIZE := FRAME * PIXEL
## World meters to one pixel of the map.
const METERS := 1.3
const CORNER := Vector2(12, 14)
## The width of another player's arrow, of the plate with the N and of the cross, in pixels.
const ARROW := 13
const PLATE := 11
const CROSS := 7
## How far from the edge the arrow of a player beyond it stays, in pixels of the art.
const EDGE := 5
## The map's width in pixels. One more on each side than fits in the frame, as
## the map slides by parts of a pixel while the player walks.
const MAP := FRAME - RIM * 2 + 2
## Made by tools/make_controls.gd.
const FONT := preload("res://ui/field/label.tres")
const NORTH_ART := preload("res://ui/minimap_north.png")
const CROSS_ART := preload("res://ui/minimap_cross.png")
const FRIEND := preload("res://ui/minimap_friend.png")
const ZOMBIE_AWAKE := preload("res://ui/minimap_zombie_awake.png")
const ZOMBIE_IDLE := preload("res://ui/minimap_zombie_idle.png")

var town: Town
var player: Node3D

var _viewport := SubViewport.new()
## Draws the flat map inside the viewport.
var _flat := Node2D.new()
## Holds the finished map, inside the frame.
var _window := Control.new()
var _ground := TextureRect.new()
## Drawn over the map: zombies and other players.
var _over := Control.new()
## The N, which goes round on the frame as the map turns but stays upright.
var _north := Control.new()
## The world place, in map pixels, of the map's first pixel.
var _corner := Vector2.ZERO
## How far the map is turned clockwise, in radians, to have the way the player looks at the top.
var _turn := 0.0


func _ready() -> void:
	position = CORNER
	size = Vector2.ONE * SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_priority = 1 # after the camera has turned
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
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_window)
	_ground.texture = _viewport.get_texture()
	_ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ground.size = Vector2.ONE * MAP * PIXEL
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://ui/minimap.gdshader")
	# Its edge is hidden under the frame.
	paint.set_shader_parameter("radius", FRAME / 2.0 - RIM + 0.5)
	_ground.material = paint
	_window.add_child(_ground)

	_over.size = _window.size
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_people)
	_window.add_child(_over)
	# Marks the middle, where the player is. It never turns.
	_add_picture(CROSS_ART, CROSS)
	_north.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_north.size = Vector2.ONE * PLATE * PIXEL
	_north.draw.connect(_draw_north)
	add_child(_north)


func _draw() -> void:
	var center := size / 2.0
	var radius := center.x - RIM * PIXEL / 2.0
	draw_circle(center, radius, Color("211d19eb"), false, RIM * PIXEL, true)
	draw_circle(center, center.x - 1, Color("c0ab8d"), false, 1, true)
	for i in 24:
		var axis := Vector2.UP.rotated(i * TAU / 24.0)
		var length := 6 if i % 6 == 0 else 3
		draw_line(center + axis * (radius - 3), center + axis * (radius - 3 + length), Color("bead98"), 1, true)


func _draw_north() -> void:
	var center := _north.size / 2
	_north.draw_circle(center, 9, Color("241d16"), true, -1, true)
	_north.draw_circle(center, 9, ItemSlot.ACCENT, false, 1, true)
	_north.draw_string(FONT, Vector2(0, center.y + 4), "N", HORIZONTAL_ALIGNMENT_CENTER, _north.size.x, 12, ItemSlot.ACCENT)


## Adds a picture this many pixels wide in the middle of the minimap.
func _add_picture(art: Texture2D, width: int) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = art
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2.ONE * width * PIXEL
	picture.position = (size - picture.size) / 2.0
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	return picture


func _process(_delta: float) -> void:
	var shown := is_visible_in_tree() and town != null and player != null
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if shown else SubViewport.UPDATE_DISABLED
	if not shown:
		return
	# The map is only ever drawn at whole pixels, so shapes do not shimmer as
	# they pass. The finished picture slides by what is left over.
	var top_left := _on_map(player) - Vector2.ONE * MAP / 2.0
	_corner = top_left.round()
	_ground.position = (_corner - top_left - Vector2.ONE) * PIXEL
	# The camera and not the player, because in a car the view turns with both.
	_turn = get_viewport().get_camera_3d().global_rotation.y
	var middle := top_left + Vector2.ONE * MAP / 2.0 - _corner
	_ground.pivot_offset = middle * PIXEL
	_ground.rotation = _turn
	_ground.material.set_shader_parameter("corner", _corner)
	_ground.material.set_shader_parameter("middle", middle)
	_flat.queue_redraw()
	_over.queue_redraw()
	_north.position = (size - _north.size) / 2.0 + Vector2.UP.rotated(_turn) * (FRAME - PLATE) / 2.0 * PIXEL


## Where someone is drawn now, in map pixels with north up.
static func _on_map(someone: Node3D) -> Vector2:
	var at := someone.get_global_transform_interpolated().origin
	return Vector2(at.x, at.z) / METERS


## How far right of the player and below them something at this place on the map is shown.
func _from_middle(at: Vector2) -> Vector2:
	return (at - _on_map(player)).rotated(_turn) * PIXEL


## Whether the minimap marks this zombie.
static func shows(zombie: Zombie) -> bool:
	return zombie.visible and zombie.met and zombie.in_sight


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
	var middle := _over.size / 2.0
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		if not shows(zombie):
			continue
		# In the middle of a pixel of the map, so one standing still never jitters.
		var off := _from_middle((Vector2(zombie.global_position.x, zombie.global_position.z) / METERS).floor() + Vector2(0.5, 0.5))
		var art := ZOMBIE_AWAKE if zombie.state != Zombie.State.IDLE else ZOMBIE_IDLE
		var extent := art.get_size() * PIXEL
		if off.length() < middle.x:
			_over.draw_texture_rect(art, Rect2(middle + off - extent / 2.0, extent), false)
	for other: OtherPlayer in get_tree().get_nodes_in_group("other_players"):
		if other == player:
			continue # being watched, and so in the middle
		# One further off waits at the edge, so that friends can find each other.
		var off := _from_middle(_on_map(other)).limit_length(middle.x - EDGE * PIXEL)
		var way := other.model.facing()
		_over.draw_set_transform(middle + off, Vector2.UP.angle_to(Vector2(way.x, way.z)) + _turn)
		_over.draw_texture_rect(FRIEND, Rect2(-Vector2.ONE * ARROW * PIXEL / 2.0, Vector2.ONE * ARROW * PIXEL), false)
	_over.draw_set_transform(Vector2.ZERO)


## Where a flat mesh lies, in world meters.
static func _flat_bounds(mesh: ArrayMesh) -> Rect2:
	var box := mesh.get_aabb()
	return Rect2(box.position.x, box.position.y, box.size.x, box.size.y)
