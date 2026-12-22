class_name MapChunk
extends Node3D
## One square of the world: its roads, the buildings and crates whose middles
## are in it, their colliders, and the zombies' navmesh for the square.
## Everything of one kind is merged into one mesh, so a phone draws a chunk in a
## few draw calls.

const WALL_HEIGHT := 2.6
const WALL_THICKNESS := 0.2
const DOOR_TOP := 2.15
const WALL_LAYER := 9 # world, plus house walls for zombie sight
const AGENT_RADIUS := 0.6
## The navmesh is baked a little past the chunk's edges, then cut back to them,
## so neighbouring navmeshes meet edge to edge.
const NAV_BORDER := 1.0
const NAV_CELL := 0.05
const EDGE_SNAP := 0.03
const EDGE_GRID := 0.2

var chunk: Vector2i
var nav_region := RID()
var nav_polygon: NavigationPolygon
## The chunk drawn flat for the minimap, in world meters (x, z).
var minimap_mesh: ArrayMesh


func build(world: WorldMap, at: Vector2i, materials: Dictionary, nav_map: RID) -> void:
	chunk = at
	name = "Chunk%d_%d" % [at.x, at.y]
	_add_roads(world, materials)
	_add_crates(world)
	_add_buildings(world, materials)
	_add_navigation(world, nav_map)
	_add_minimap(world)


func _exit_tree() -> void:
	release_navigation()


func release_navigation() -> void:
	if nav_region.is_valid():
		NavigationServer2D.free_rid(nav_region)
		nav_region = RID()


## The solid parts of a wall: two pieces beside a doorway and a lintel over it,
## or one piece. { "a", "b", "bottom", "top", "lintel" }, with ends stretched by
## half the wall's thickness so walls meeting at a corner leave no gap.
static func wall_pieces(wall: Dictionary) -> Array[Dictionary]:
	var a: Vector2 = wall.a
	var b: Vector2 = wall.b
	var length := a.distance_to(b)
	var pieces: Array[Dictionary] = []
	if length < 0.05:
		return pieces
	var along := (b - a) / length
	var stretch := along * WALL_THICKNESS / 2.0
	var width: float = wall.get("door_width", WorldMap.DOOR_WIDTH)
	if wall.door and length < width + 0.2:
		width = WorldMap.DOOR_WIDTH
	if wall.door and length >= width + 0.2:
		# The door goes where the map says, kept whole on the wall.
		var wanted: Vector2 = wall.get("door_at", (a + b) / 2.0)
		var along_at := clampf((wanted - a).dot(along), width / 2.0 + 0.1, length - width / 2.0 - 0.1)
		var middle := a + along * along_at
		var gap := along * width / 2.0
		pieces.append({ "a": a - stretch, "b": middle - gap, "bottom": 0.0, "top": WALL_HEIGHT, "lintel": false })
		pieces.append({ "a": middle + gap, "b": b + stretch, "bottom": 0.0, "top": WALL_HEIGHT, "lintel": false })
		pieces.append({ "a": middle - gap, "b": middle + gap, "bottom": DOOR_TOP, "top": WALL_HEIGHT, "lintel": true })
	else:
		pieces.append({ "a": a - stretch, "b": b + stretch, "bottom": 0.0, "top": WALL_HEIGHT, "lintel": false })
	return pieces


func _add_buildings(world: WorldMap, materials: Dictionary) -> void:
	var walls := MeshBuilder.new()
	var floors := MeshBuilder.new()
	var darkness := MeshBuilder.new()
	var body: StaticBody3D = null
	for id in world.buildings_in(chunk):
		if world.owners[id] != chunk:
			continue
		if body == null:
			body = StaticBody3D.new()
			body.name = "Walls"
			body.collision_layer = WALL_LAYER
			body.collision_mask = 0
			add_child(body)
		for wall in world.walls_of(id):
			var middle: Vector2 = (wall.a + wall.b) / 2.0
			for piece in wall_pieces(wall):
				var p: Vector2 = piece.a
				var q: Vector2 = piece.b
				walls.add_box(p, q, piece.bottom, piece.top, WALL_THICKNESS, Vector2(1.0 if piece.lintel else 0.0, id), middle)
				if not piece.lintel:
					var shape := CollisionShape3D.new()
					var box := BoxShape3D.new()
					box.size = Vector3(p.distance_to(q), piece.top - piece.bottom, WALL_THICKNESS)
					shape.shape = box
					var centre := (p + q) / 2.0
					shape.position = Vector3(centre.x, (piece.top + piece.bottom) / 2.0, centre.y)
					shape.rotation.y = -(q - p).angle()
					body.add_child(shape)
		var outline := world.buildings[id]
		floors.add_flat(outline, 0.02, Vector2.ZERO, Vector2.ZERO)
		# Just above the walls, so the tops of the inner ones do not show the layout.
		darkness.add_prism(outline, WALL_HEIGHT + 0.02, Vector2(0, id))
	_add_mesh("Walls", walls.commit(), materials.walls, true)
	_add_mesh("Floors", floors.commit(), materials.wood, false)
	_add_mesh("Darkness", darkness.commit(), materials.darkness, false)


func _add_roads(world: WorldMap, materials: Dictionary) -> void:
	var roads := MeshBuilder.new()
	var paths := MeshBuilder.new()
	for road: Dictionary in world.roads_in(chunk):
		var target := paths if road.footpath else roads
		var points: PackedVector2Array = road.points
		var half_width: float = road.width / 2.0
		for i in points.size():
			target.add_flat(_circle(points[i], half_width), 0.0, Vector2.ZERO, Vector2.ZERO)
			if i > 0:
				var side := (points[i] - points[i - 1]).orthogonal().normalized() * half_width
				target.add_flat(PackedVector2Array([points[i - 1] - side, points[i] - side, points[i] + side, points[i - 1] + side]), 0.0, Vector2.ZERO, Vector2.ZERO)
	var road_mesh := _add_mesh("Roads", roads.commit(), materials.asphalt, false)
	var path_mesh := _add_mesh("Footpaths", paths.commit(), materials.paving, false)
	if road_mesh:
		road_mesh.position.y = 0.012
	if path_mesh:
		path_mesh.position.y = 0.006


func _add_crates(world: WorldMap) -> void:
	var boxes := MeshBuilder.new()
	var body: StaticBody3D = null
	for crate in world.crates_near(WorldMap.chunk_rect(chunk)):
		var rect: Rect2 = crate.rect
		if WorldMap.chunk_of(rect.get_center()) != chunk:
			continue
		if body == null:
			body = StaticBody3D.new()
			body.name = "Crates"
			add_child(body)
		var middle := rect.get_center()
		var height: float = crate.height
		boxes.color = crate.color
		# A box is a wall as thick as the crate is deep.
		boxes.add_box(Vector2(rect.position.x, middle.y), Vector2(rect.end.x, middle.y), 0.0, height, rect.size.y, Vector2.ZERO, Vector2.ZERO)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(rect.size.x, height, rect.size.y)
		shape.shape = box
		shape.position = Vector3(middle.x, height / 2.0, middle.y)
		body.add_child(shape)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	_add_mesh("Crates", boxes.commit(), material, true)


func _add_navigation(world: WorldMap, nav_map: RID) -> void:
	var rect := WorldMap.chunk_rect(chunk)
	# The bake leaves out a border inside its rectangle, so grow it by that much.
	var bake_rect := rect.grow(NAV_BORDER)
	var area := bake_rect.grow(AGENT_RADIUS * 2.0).intersection(world.limits)
	if not area.has_area():
		return
	var source := NavigationMeshSourceGeometryData2D.new()
	source.add_traversable_outline(WorldMap._rect_polygon(area))
	var near := area.grow(1.0)
	for id in world.buildings_near(near):
		for wall in world.walls_of(id):
			for piece in wall_pieces(wall):
				if not piece.lintel:
					source.add_obstruction_outline(_box_outline(piece.a, piece.b, WALL_THICKNESS))
	for crate in world.crates_near(near):
		source.add_obstruction_outline(WorldMap._rect_polygon(crate.rect))
	var polygon := NavigationPolygon.new()
	polygon.agent_radius = AGENT_RADIUS
	polygon.cell_size = NAV_CELL
	polygon.baking_rect = bake_rect
	polygon.border_size = NAV_BORDER
	NavigationServer2D.bake_from_source_geometry_data(polygon, source)
	_line_up_edges(polygon, rect)
	nav_polygon = polygon
	nav_region = NavigationServer2D.region_create()
	NavigationServer2D.region_set_navigation_polygon(nav_region, polygon)
	NavigationServer2D.region_set_map(nav_region, nav_map)


## Neighbouring chunks bake the points along their shared edge a few
## millimeters apart. Snapping them to a grid makes the edges match exactly, so
## the navigation server joins the chunks without searching every edge, which
## is slow.
static func _line_up_edges(polygon: NavigationPolygon, rect: Rect2) -> void:
	var vertices := polygon.get_vertices()
	for i in vertices.size():
		var v := vertices[i]
		var on_side := absf(v.x - rect.position.x) < EDGE_SNAP or absf(v.x - rect.end.x) < EDGE_SNAP
		var on_top := absf(v.y - rect.position.y) < EDGE_SNAP or absf(v.y - rect.end.y) < EDGE_SNAP
		if on_side:
			v.x = rect.position.x if absf(v.x - rect.position.x) < EDGE_SNAP else rect.end.x
			if not on_top:
				v.y = snappedf(v.y, EDGE_GRID)
		if on_top:
			v.y = rect.position.y if absf(v.y - rect.position.y) < EDGE_SNAP else rect.end.y
			if not on_side:
				v.x = snappedf(v.x, EDGE_GRID)
		vertices[i] = v
	polygon.vertices = vertices


const MINIMAP_ROAD := Color(0.36, 0.38, 0.42)
const MINIMAP_PATH := Color(0.42, 0.40, 0.35)
const MINIMAP_BUILDING := Color(0.78, 0.77, 0.74)
const MINIMAP_CRATE := Color(0.55, 0.42, 0.28)


func _add_minimap(world: WorldMap) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var add := func(outline: PackedVector2Array, color: Color) -> void:
		var triangles := Geometry2D.triangulate_polygon(outline)
		for index in triangles:
			points.append(outline[index])
			colors.append(color)
	for road: Dictionary in world.roads_in(chunk):
		var line: PackedVector2Array = road.points
		var half_width: float = road.width / 2.0
		for i in range(1, line.size()):
			var side := (line[i] - line[i - 1]).orthogonal().normalized() * half_width
			add.call(PackedVector2Array([line[i - 1] - side, line[i] - side, line[i] + side, line[i - 1] + side]),
					MINIMAP_PATH if road.footpath else MINIMAP_ROAD)
	for crate in world.crates_near(WorldMap.chunk_rect(chunk)):
		if WorldMap.chunk_of(crate.rect.get_center()) == chunk:
			add.call(WorldMap._rect_polygon(crate.rect), MINIMAP_CRATE)
	for id in world.buildings_in(chunk):
		if world.owners[id] == chunk:
			add.call(world.buildings[id], MINIMAP_BUILDING)
	if points.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	minimap_mesh = ArrayMesh.new()
	minimap_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


static func _box_outline(a: Vector2, b: Vector2, thickness: float) -> PackedVector2Array:
	var side := (b - a).orthogonal().normalized() * thickness / 2.0
	return PackedVector2Array([a + side, b + side, b - side, a - side])


static func _circle(middle: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		points.append(middle + Vector2.from_angle(TAU * i / 10.0) * radius)
	return points


func _add_mesh(mesh_name: String, mesh: ArrayMesh, material: Material, shadows: bool) -> MeshInstance3D:
	if mesh == null:
		return null
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance
