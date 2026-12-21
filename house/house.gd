class_name House
extends Node3D
## Builds a one-story house from modular pieces and a text floor plan. The inside
## is covered in darkness until the player steps in.
##
## In the plan, "+" marks grid corners. Between them, "-" and "|" are walls, "D"
## is a doorway and a space is open floor. North (-Z) is the top line.

const CELL := 2.0
const WALL_HEIGHT := 2.6
const WALL_THICKNESS := 0.2
const FADE_TIME := 0.25
## Stops flickering when the player stands in a doorway.
const EXIT_MARGIN := 0.5

const WALL := preload("res://house/wall.tscn")
const DOORWAY := preload("res://house/doorway.tscn")
const POST := preload("res://house/post.tscn")

@export_multiline var plan := ""

var player: Player
var revealed := false
var size := Vector2.ZERO
var pieces: Array[HousePiece] = []
var _fade: Tween

@onready var darkness: MeshInstance3D = $Darkness


func _ready() -> void:
	var lines := plan.split("\n", false)
	size = Vector2(lines[0].length() - 1, lines.size() - 1) / 2.0 * CELL
	for row in lines.size():
		for column in lines[row].length():
			var symbol := lines[row][column]
			var at := Vector3(column, 0, row) * CELL / 2.0 - Vector3(size.x, 0, size.y) / 2.0
			if symbol == "+":
				if _touches_wall(lines, row, column):
					_add_piece(POST, at, false)
			elif symbol != " ":
				_add_piece(DOORWAY if symbol == "D" else WALL, at, column % 2 == 0)

	$Floor.mesh.size = Vector3(size.x, 0.04, size.y)
	# Just above the walls, so the tops of the inner ones do not show the layout.
	darkness.mesh.size = Vector3(size.x - WALL_THICKNESS, WALL_HEIGHT + 0.02, size.y - WALL_THICKNESS)
	darkness.position.y = darkness.mesh.size.y / 2.0


func _physics_process(_delta: float) -> void:
	if player == null:
		return
	var inside := contains(player.global_position, EXIT_MARGIN if revealed else 0.0)
	if inside != revealed:
		_set_revealed(inside)
	_cut_pieces()
	# Darkness hides zombies already. This also hides their "!" marks.
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		zombie.visible = revealed or not contains(zombie.global_position)


func contains(point: Vector3, margin := 0.0) -> bool:
	return footprint().grow(margin).has_point(Vector2(point.x, point.z))


## The ground the house covers, as X and Z in world space.
func footprint() -> Rect2:
	return Rect2(Vector2(global_position.x, global_position.z) - size / 2.0, size)


## The middle of every grid cell, in random order.
func shuffled_cells(rng: RandomNumberGenerator) -> Array[Vector3]:
	var cells: Array[Vector3] = []
	var corner := footprint().position
	for x in roundi(size.x / CELL):
		for z in roundi(size.y / CELL):
			var cell := Vector3(corner.x + (x + 0.5) * CELL, 0, corner.y + (z + 0.5) * CELL)
			cells.insert(rng.randi_range(0, cells.size()), cell)
	return cells


func _set_revealed(on: bool) -> void:
	revealed = on
	darkness.show()
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(darkness.mesh.material, "albedo_color:a", 0.0 if on else 1.0, FADE_TIME)
	if on:
		_fade.tween_callback(darkness.hide)


## Inside, walls between the player and the camera are lowered.
func _cut_pieces() -> void:
	var camera := get_viewport().get_camera_3d()
	var to_camera := camera.global_basis.z if camera else Vector3.ZERO
	to_camera.y = 0.0
	for piece in pieces:
		var offset := piece.global_position - player.global_position
		piece.set_cut(revealed and offset.dot(to_camera) > 0.0)


func _touches_wall(lines: PackedStringArray, row: int, column: int) -> bool:
	for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var y := row + step.y
		var x := column + step.x
		if y >= 0 and y < lines.size() and x >= 0 and x < lines[y].length() and lines[y][x] != " ":
			return true
	return false


func _add_piece(scene: PackedScene, at: Vector3, turned: bool) -> void:
	var piece: HousePiece = scene.instantiate()
	piece.position = at
	if turned:
		piece.rotation.y = PI / 2.0
	add_child(piece)
	pieces.append(piece)
