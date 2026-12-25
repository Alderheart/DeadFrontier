class_name FarView
extends Node3D
## What is seen past the streets that are built in full: the same map out to the fog,
## with far less to it. Town builds every chunk around the player as a MapChunk, with rooms,
## furniture, fences, paths for zombies and so on, and a phone can hold only the nearest of
## those. From far off none of that shows. So past them the map is drawn in squares of
## FarCell.SIZE chunks, each a mesh of roads and land and one of flat cards that face the
## camera, for trees and buildings. Up to FLAT_FROM a building is a plain shape instead,
## bare walls under a roof, as a card looks wrong to someone who walks past it. Nothing
## here can be walked into, and nobody lives there: zombies and things to find only come
## with the chunk.
##
## A cell holds its chunks' things for good, also those of chunks that are built. The
## shaders leave those out, chunk by chunk (see far_hidden.gdshaderinc), so a chunk
## that is built or taken down swaps with its far version in the same frame.
##
## Only FirstPerson asks for it, by setting `reach`. Nothing here decides anything
## about the game, so it stays on the phone when the game moves to a server.

const SOLID_SHADER := preload("res://map/far/far.gdshader")
const CARD_SHADER := preload("res://map/far/far_cards.gdshader")
const LINE_SHADER := preload("res://map/far/far_lines.gdshader")
const TREES := preload("res://map/far/far_trees.png")
## The farthest it can reach, in meters. A cell that far off needs its map tile read, and
## a phone holds only a few of those.
const FARTHEST := 1000.0
## Cells are kept until they are this much farther off than `reach`, so that stepping back
## and forth over a line builds nothing twice.
const KEEP_PAST := 200.0
## Microseconds a frame spent making cells, in frames when Town builds no chunk.
const BUILD_BUDGET_USEC := 3000
## The side of the square of chunks that the shaders know to be built or not.
const WINDOW := 16
## From this far off, in meters to the middle of its chunk, a building is a flat card.
## A house is then about 3 mm high on a phone.
const FLAT_FROM := 200.0
## A cell keeps its buildings as plain shapes until it is this much farther off than
## that, so that stepping back and forth over a line makes nothing twice.
const SHAPES_PAST := 64.0

## Power poles and cables are all there up to the first of these, in meters from the
## camera, and from there to the second they thin out to nothing. Only cells with shapes
## have them, so the second is short of FLAT_FROM. Past it a pole is under a pixel wide.
const LINES_WHOLE := 140.0
const LINES_TO := 190.0

## How far the player wants to see, in meters. Zero builds nothing.
var reach := 0.0:
	set(value):
		reach = clampf(value, 0.0, FARTHEST)
## Built cells: Vector2i -> FarCell.
var cells := {}
var solid_material := ShaderMaterial.new()
## For the cards of cells that have their buildings as cards alone, and of those that
## have them as plain shapes too, which leave out the cards of the buildings near enough.
var card_material := ShaderMaterial.new()
var near_card_material := ShaderMaterial.new()
## Power poles and cables, in the cells nearest the player.
var line_material := ShaderMaterial.new()

var _town: Town
var _look: FarLook
## The cell being made, if any, or the one whose buildings are being made plain shapes
## or cards alone, which is in `cells` and on the screen meanwhile.
var _making: FarCell
var _remaking := false
var _wanted: Array[Vector2i] = []
var _planned_from := Vector2i(1 << 30, 0)
var _planned_reach := -1.0


func _init(town: Town) -> void:
	name = "FarView"
	_town = town
	solid_material.shader = SOLID_SHADER
	card_material.shader = CARD_SHADER
	near_card_material.shader = CARD_SHADER
	line_material.shader = LINE_SHADER
	line_material.set_shader_parameter("whole_at", LINES_WHOLE)
	line_material.set_shader_parameter("gone_at", LINES_TO)
	# Every window from afar is a sash window, the most common kind.
	var sash: Dictionary = Windows.KINDS.sash
	var half: float = sash.width / FarCell.WINDOW_ROOM / 2.0
	for material: ShaderMaterial in [solid_material, card_material, near_card_material]:
		material.set_shader_parameter("floor_height", HousePlan.FLOOR_HEIGHT)
		material.set_shader_parameter("window_width", Vector2(0.5 - half, 0.5 + half))
		material.set_shader_parameter("window_height", Vector2(sash.bottom, sash.top))
		material.set_shader_parameter("frame_width", Vector2(Windows.FRAME_WIDTH / FarCell.WINDOW_ROOM, Windows.FRAME_WIDTH))
		material.set_shader_parameter("chunk_size", WorldMap.CHUNK_SIZE)
		material.set_shader_parameter("flat_from", FLAT_FROM)
	for material: ShaderMaterial in [card_material, near_card_material]:
		material.set_shader_parameter("pictures", TREES)
		material.set_shader_parameter("kinds", float(FarCell.SPECIES.size()))
		material.set_shader_parameter("window_room", FarCell.WINDOW_ROOM)
		material.set_shader_parameter("no_windows", FarCell.NO_WINDOWS)
	# Nothing else draws the buildings of these cells, however near one is.
	card_material.set_shader_parameter("flat_from", 0.0)
	town.chunk_built.connect(func(_chunk: Vector2i) -> void: _tell_built())
	town.chunk_freed.connect(func(_chunk: Vector2i) -> void: _tell_built())
	_tell_built()


func _exit_tree() -> void:
	_drop_making()


## Stops what is being made. A cell that is in `cells` is not this one's to free.
func _drop_making() -> void:
	if _making and _remaking:
		_making.cancel()
	elif _making:
		_making.free()
	_making = null
	_remaking = false


## Forgets everything made, for another world.
func open() -> void:
	for cell: FarCell in cells.values():
		cell.queue_free()
	cells.clear()
	if _remaking:
		_making = null
	_drop_making()
	_planned_from = Vector2i(1 << 30, 0)


## How far from the player everything is drawn, by chunks or from afar, in meters.
func built_to() -> float:
	if _town.player == null:
		return 0.0
	var spot := Town._spot_of(_town.player)
	var nearest := reach + KEEP_PAST
	for cell in _cells_within(spot, reach):
		if not cells.has(cell):
			var rect := FarCell.rect_of(cell)
			nearest = minf(nearest, spot.distance_to(spot.clamp(rect.position, rect.end)))
	return nearest


## The tiles that cells within reach still wait for.
func missing_tiles() -> Array[Vector2i]:
	var missing: Array[Vector2i] = []
	for cell in _wanted:
		if not cells.has(cell):
			for at in _town.world.missing_tiles(FarCell.rect_of(cell).grow(WorldMap.CHUNK_MARGIN)):
				if not missing.has(at):
					missing.append(at)
	return missing


## Makes the cells around the player a little further, until a time in microseconds. Town
## calls this in frames that it has to spare.
func work(until: int) -> void:
	if _town.player == null or _town.world == null:
		return
	var spot := Town._spot_of(_town.player)
	var here := WorldMap.chunk_of(spot)
	if here != _planned_from or reach != _planned_reach:
		_plan(spot, here)
	if _wanted.is_empty():
		return
	if _look == null:
		_look = FarLook.new()
	if not _look.ready:
		# The colors come first, and reading them from the pictures takes a few frames.
		if _look.work(until):
			for material: ShaderMaterial in [solid_material, card_material, near_card_material]:
				for part: String in ["frame", "pane"]:
					var color: Color = _look.get(part)
					material.set_shader_parameter(part, Vector3(color.r, color.g, color.b))
			solid_material.set_shader_parameter("ground", Vector3(_look.ground.r, _look.ground.g, _look.ground.b))
		return
	if _making == null:
		for cell in _wanted:
			if not cells.has(cell) and FarCell.is_ready(_town.world, cell):
				_making = FarCell.new()
				_making.start(_town.world, cell, _look, _away(spot, cell) < FLAT_FROM)
				break
	if _making == null:
		# With every cell there, those that came near or went far are made over.
		for cell: Vector2i in cells:
			var made: FarCell = cells[cell]
			var away := _away(spot, cell)
			if (away < FLAT_FROM and not made.solid) or (away > FLAT_FROM + SHAPES_PAST and made.solid):
				_making = made
				_remaking = true
				made.remake(_town.world, not made.solid)
				break
	if _making and _making.work(until):
		_making.show_with(solid_material, card_material, near_card_material, line_material)
		if not _remaking:
			add_child(_making)
			cells[_making.cell] = _making
		_making = null
		_remaking = false


## Works out which cells to have, nearest first, and lets go of the rest.
func _plan(spot: Vector2, here: Vector2i) -> void:
	_planned_from = here
	_planned_reach = reach
	_wanted = _cells_within(spot, reach)
	_wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _away(spot, a) < _away(spot, b))
	for cell: Vector2i in cells.keys():
		if _wanted.is_empty() or _away(spot, cell) > reach + KEEP_PAST:
			if cells[cell] == _making:
				_making = null
				_remaking = false
			cells[cell].queue_free()
			cells.erase(cell)
	if _making and not _remaking and not _wanted.has(_making.cell):
		_drop_making()
	_tell_built()


static func _away(spot: Vector2, cell: Vector2i) -> float:
	var rect := FarCell.rect_of(cell)
	return spot.distance_to(spot.clamp(rect.position, rect.end))


## The cells that come within some distance of a spot. None if the chunks around the
## player reach that far anyway.
static func _cells_within(spot: Vector2, meters: float) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	if meters <= WorldMap.CHUNK_SIZE:
		return found
	var low := FarCell.cell_of(WorldMap.chunk_of(spot - Vector2.ONE * meters))
	var high := FarCell.cell_of(WorldMap.chunk_of(spot + Vector2.ONE * meters))
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			if _away(spot, Vector2i(x, y)) < meters:
				found.append(Vector2i(x, y))
	return found


## Tells the shaders which chunks are built, so that they leave those out.
func _tell_built() -> void:
	var from := Vector2i.ZERO
	if _town.player:
		from = WorldMap.chunk_of(Town._spot_of(_town.player)) - Vector2i.ONE * (WINDOW / 2)
	var rows := PackedInt32Array()
	rows.resize(WINDOW)
	for chunk: Vector2i in _town.chunks:
		var at := chunk - from
		if at.x >= 0 and at.x < WINDOW and at.y >= 0 and at.y < WINDOW:
			rows[at.y] |= 1 << at.x
	for material: ShaderMaterial in [solid_material, card_material, near_card_material, line_material]:
		material.set_shader_parameter("built_from", from)
		material.set_shader_parameter("built_rows", rows)
