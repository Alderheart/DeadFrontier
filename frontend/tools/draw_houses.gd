extends SceneTree
## Draws floor plans of real buildings to an SVG, to see what a change to the
## house rules does. Rooms only, no game. From frontend/:
##   godot --headless --script res://tools/draw_houses.gd -- plans.svg [how many] [kind]
## or with the ids of the buildings to draw, as in: plans.svg 12,19,23
## The kind is "house" or one of HouseRules.KINDS. Without it, any will do. The
## saved map has no flats, so for those every big building is laid out as if it were.

const COLUMNS := 6
const CELL := Vector2(330, 250)
const PIXELS := 13.0 # per real meter


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else "plans.svg"
	var most := int(args[1]) if args.size() > 1 else 30
	var tile: VectorTile = await VectorTile.decode(FileAccess.get_file_as_bytes("res://tests/fixtures/zelienople_14_4544_6155.pbf"), PackedStringArray(WorldMap.LAYERS))
	var world := WorldMap.new(40.7945, -80.1365)
	await world.add_tile(Vector2i(4544, 6155), tile)
	world.fixed = true
	var svg := PackedStringArray()
	var drawn := 0
	var slot := 0
	var kind: String = args[2] if args.size() > 2 else ""
	var step := maxi(1, world.buildings.size() / (most * 2)) if kind.is_empty() else 1
	var ids: Array = range(0, world.buildings.size(), step)
	if args.size() > 1 and args[1].contains(","):
		ids = Array(args[1].split_floats(","))
		most = ids.size()
	for id: int in ids:
		if drawn >= most:
			break
		if kind == "flats":
			if WorldMap._area(world.buildings[id]) < HouseRules.HOUSE_AREA.y * WorldMap.SCALE * WorldMap.SCALE or not world.has_door(id):
				continue
			world._plans[id] = _as_flats(world, id)
		elif not kind.is_empty() and world.kind_of(id) != kind:
			continue
		var plan := world.plan_of(id)
		if plan == null:
			continue
		drawn += 1
		for level in plan.levels.size():
			svg.append(_draw_level(world, id, plan, level, Vector2(slot % COLUMNS, slot / COLUMNS) * CELL))
			slot += 1
	var size := Vector2(COLUMNS, ceilf(float(slot) / COLUMNS)) * CELL
	var file := FileAccess.open(out, FileAccess.WRITE)
	file.store_string("<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' font-family='sans-serif' text-anchor='middle'><rect width='100%%' height='100%%' fill='#20242a'/>%s</svg>" % [size.x, size.y, "".join(svg)])
	print("%d houses, %d floors in %s" % [drawn, slot, out])
	quit()


func _as_flats(world: WorldMap, id: int) -> HousePlan:
	var plan := HousePlan.new(world.buildings[id], world.walls_of(id), 2, world._place_seed(id), "flats")
	while not plan.work():
		pass
	return null if plan.failed() else plan


func _draw_level(world: WorldMap, id: int, plan: HousePlan, level: int, corner: Vector2) -> String:
	var box := world.bounds[id]
	var zoom := minf(PIXELS / WorldMap.SCALE, minf((CELL.x - 20.0) / box.size.x, (CELL.y - 40.0) / box.size.y))
	var to_page := Transform2D(0, Vector2(zoom, zoom), 0, corner + Vector2(CELL.x / 2.0, CELL.y / 2.0 + 10.0) - box.get_center() * zoom)
	var text := "<text x='%f' y='%f' fill='#fff' font-size='11'>#%d floor %d of %d, score %.0f</text>" % [corner.x + CELL.x / 2.0, corner.y + 16, id, level + 1, plan.levels.size(), plan.score]
	for room: Dictionary in plan.levels[level].rooms:
		var color: String = "#5a4a30" if room.type == "stairs" else "#" + RoomFloors.of(room.type, world._place_seed(id)).color.to_html(false)
		var biggest: PackedVector2Array = room.parts[0]
		for part: PackedVector2Array in room.parts:
			if WorldMap._area(part) > WorldMap._area(biggest):
				biggest = part
			var points := ""
			for p in to_page * part:
				points += "%.1f,%.1f " % [p.x, p.y]
			text += "<polygon points='%s' fill='%s'/>" % [points, color]
		var at := to_page * WorldMap._middle(biggest)
		text += "<text x='%.1f' y='%.1f' fill='#fff' font-size='9'>%s</text>" % [at.x, at.y + 3, room.type.replace("_", " ")]
	var walls: Array = plan.levels[level].walls + (world.walls_of(id) if level == 0 else [] as Array[Dictionary])
	for wall: Dictionary in walls:
		for piece in MapChunk.wall_pieces(wall):
			if not piece.lintel:
				text += _line(to_page * piece.a, to_page * piece.b, "#fff", 2.5)
		if wall.get("front", false):
			var at: Vector2 = to_page * (wall.door_at as Vector2)
			text += "<circle cx='%.1f' cy='%.1f' r='4' fill='#ff5a3c'/>" % [at.x, at.y]
	for solid: Dictionary in world.furniture_of(id).levels[level].solids:
		var points := ""
		for p in to_page * Furniture.outline(solid):
			points += "%.1f,%.1f " % [p.x, p.y]
		text += "<polygon points='%s' fill='#e8d9b0' fill-opacity='0.6'/>" % points
	for flight in plan.stairs:
		if flight.level == level or flight.level == level - 1:
			for i in 9:
				var up: Vector2 = flight.run * i / 8.0
				text += _line(to_page * (flight.foot_a + up), to_page * (flight.foot_b + up), "#ddc", 0.8)
	return text


func _line(a: Vector2, b: Vector2, color: String, width: float) -> String:
	return "<line x1='%.1f' y1='%.1f' x2='%.1f' y2='%.1f' stroke='%s' stroke-width='%f'/>" % [a.x, a.y, b.x, b.y, color, width]
