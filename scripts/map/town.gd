class_name Town
extends NavigationRegion3D
## Builds the world from MapData: ground, roads, crates and buildings, then bakes
## the zombies' navmesh. Building insides stay dark until the player walks in.
##
## Every building is made of wall and doorway pieces, but they are merged into one
## mesh so a phone draws the whole town at once.

const WALL_HEIGHT := 2.6
const WALL_THICKNESS := 0.2
const DOOR_TOP := 2.15
const FADE_TIME := 0.25
## Stops flickering when the player stands in a doorway.
const EXIT_MARGIN := 0.5
const WALL_LAYER := 9 # world, plus house walls for zombie sight
const WALLS_SHADER := preload("res://shaders/building_walls.gdshader")
const DARKNESS_SHADER := preload("res://shaders/building_darkness.gdshader")

var data: MapData
var player: Player
## The building the player is in, or -1.
var active_building := -1
var walls_material := ShaderMaterial.new()
var darkness_material := ShaderMaterial.new()

var _bounds: Array[Rect2] = []
var _fade: Tween
var _cut := 0.0
var _reveal := 0.0
var _hide_timer := 0.0


func build(map: MapData) -> void:
	data = map
	for outline in data.buildings:
		_bounds.append(MapData._bounds_of(outline))
	var half := data.half_size
	_add_box(Vector3(0, -0.5, 0), Vector3(half * 2.0, 1, half * 2.0), Color("4a5240"))
	for side: float in [-1.0, 1.0]:
		# Low walls, so the ones nearest the camera do not hide the action.
		_add_box(Vector3(side * (half + 0.5), 0.5, 0), Vector3(1, 1, half * 2.0 + 2.0), Color("5c5a55"))
		_add_box(Vector3(0, 0.5, side * (half + 0.5)), Vector3(half * 2.0, 1, 1), Color("5c5a55"))
	for crate in data.crates:
		var rect: Rect2 = crate.rect
		var middle := rect.get_center()
		_add_box(Vector3(middle.x, crate.height / 2.0, middle.y), Vector3(rect.size.x, crate.height, rect.size.y),
				Color("7a5c3a").darkened(fmod(absf(middle.x * 7.3 + middle.y * 3.1), 0.35)))
	_add_roads()
	_add_buildings()

	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.agent_radius = 0.5
	navigation_mesh = mesh
	# The navigation server takes a few physics steps to start using it.
	bake_navigation_mesh(false)


func _physics_process(delta: float) -> void:
	if player == null or data == null:
		return
	var inside := active_building
	if inside < 0 or not contains(inside, player.global_position, EXIT_MARGIN):
		inside = building_at(player.global_position)
	if inside != active_building:
		_enter(inside)
	walls_material.set_shader_parameter("player_xz", Vector2(player.global_position.x, player.global_position.z))
	var camera := get_viewport().get_camera_3d()
	if camera:
		walls_material.set_shader_parameter("to_camera", Vector2(camera.global_basis.z.x, camera.global_basis.z.z).normalized())

	# Darkness hides zombies already. This also hides their "!" marks.
	_hide_timer -= delta
	if _hide_timer <= 0.0:
		_hide_timer = 0.1
		for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
			var home := building_at(zombie.global_position)
			zombie.visible = home < 0 or (home == active_building and _reveal > 0.5)


## The building at a point on the ground, or -1.
func building_at(point: Vector3, margin := 0.0) -> int:
	for i in data.buildings.size():
		if contains(i, point, margin):
			return i
	return -1


func contains(building: int, point: Vector3, margin := 0.0) -> bool:
	var spot := Vector2(point.x, point.z)
	if not _bounds[building].grow(margin).has_point(spot):
		return false
	var outline := data.buildings[building]
	return Geometry2D.is_point_in_polygon(spot, outline) or (margin > 0.0 and MapData._distance_to_outline(spot, outline) < margin)


## A free point outdoors, ideally at least `min_distance` from `avoid`.
func random_open_point(rng: RandomNumberGenerator, avoid: Vector3, min_distance: float) -> Vector3:
	var reach := data.half_size - 1.0
	for attempt in 400:
		var spot := Vector2(rng.randf_range(-reach, reach), rng.randf_range(-reach, reach))
		# On a crowded map, settle for closer spots rather than none.
		var needed := min_distance * (1.0 - attempt / 400.0)
		if Vector3(spot.x, 0, spot.y).distance_to(avoid) >= needed and data.is_open(spot, 0.8):
			return Vector3(spot.x, 0, spot.y)
	return avoid


## Free points inside buildings that have a door, away from `avoid`.
func random_indoor_points(rng: RandomNumberGenerator, count: int, avoid: Vector3) -> Array[Vector3]:
	var with_doors := {}
	for wall in data.walls:
		if wall.door:
			with_doors[wall.building] = true
	var candidates: Array = with_doors.keys().filter(func(i: int) -> bool: return not contains(i, avoid, 2.0))
	var points: Array[Vector3] = []
	if candidates.is_empty():
		return points
	for attempt in count * 30:
		if points.size() == count:
			break
		var building: int = candidates[rng.randi_range(0, candidates.size() - 1)]
		var rect := _bounds[building]
		var spot := Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y))
		if Geometry2D.is_point_in_polygon(spot, data.buildings[building]) and not _near_wall(building, spot, 0.7) \
				and points.all(func(p: Vector3) -> bool: return Vector2(p.x, p.z).distance_to(spot) > 1.0):
			points.append(Vector3(spot.x, 0, spot.y))
	return points


func _near_wall(building: int, spot: Vector2, margin: float) -> bool:
	for wall in data.walls:
		if wall.building == building and spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, wall.a, wall.b)) < margin:
			return true
	return false


func _enter(building: int) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	if active_building >= 0:
		# Close up the building being left before opening the next one.
		_fade.tween_method(_set_open, _reveal, 0.0, FADE_TIME * _reveal)
	_fade.tween_callback(_set_active.bind(building))
	if building >= 0:
		_fade.tween_method(_set_open, 0.0, 1.0, FADE_TIME)
	active_building = building


func _set_active(building: int) -> void:
	walls_material.set_shader_parameter("active_building", float(building))
	darkness_material.set_shader_parameter("active_building", float(building))


func _set_open(amount: float) -> void:
	_reveal = amount
	_cut = amount
	walls_material.set_shader_parameter("cut", amount)
	darkness_material.set_shader_parameter("reveal", amount)


## How open the building the player is in is, from 0 to 1.
func reveal_amount() -> float:
	return _reveal


func _add_buildings() -> void:
	walls_material.shader = WALLS_SHADER
	darkness_material.shader = DARKNESS_SHADER
	_set_active(-1)
	var walls := _MeshBuilder.new()
	var floors := _MeshBuilder.new()
	var darkness := _MeshBuilder.new()
	var body := StaticBody3D.new()
	body.name = "Buildings"
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	add_child(body)

	for wall in data.walls:
		var a: Vector2 = wall.a
		var b: Vector2 = wall.b
		var length := a.distance_to(b)
		if length < 0.05:
			continue
		var id := float(wall.building)
		var middle := (a + b) / 2.0
		var along := (b - a) / length
		if wall.door and length >= MapData.DOOR_WIDTH + 0.2:
			var gap := along * MapData.DOOR_WIDTH / 2.0
			_add_wall_box(walls, body, a, middle - gap, 0.0, WALL_HEIGHT, true, false, id, middle)
			_add_wall_box(walls, body, middle + gap, b, 0.0, WALL_HEIGHT, false, true, id, middle)
			_add_wall_box(walls, null, middle - gap, middle + gap, DOOR_TOP, WALL_HEIGHT, false, false, id, middle, true)
		else:
			_add_wall_box(walls, body, a, b, 0.0, WALL_HEIGHT, true, true, id, middle)

	for i in data.buildings.size():
		var outline := data.buildings[i]
		floors.add_flat(outline, 0.02, Vector2.ZERO, Vector2.ZERO)
		# Just above the walls, so the tops of the inner ones do not show the layout.
		darkness.add_prism(outline, WALL_HEIGHT + 0.02, Vector2(0, i))

	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.4, 0.29, 0.2)
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh("Walls", walls.commit(), walls_material, true)
	_add_mesh("Floors", floors.commit(), wood, false)
	_add_mesh("Darkness", darkness.commit(), darkness_material, false)


## A straight piece of wall between two points. Ends are stretched by half the
## wall's thickness, so walls meeting at a corner leave no gap.
func _add_wall_box(mesh: _MeshBuilder, body: StaticBody3D, a: Vector2, b: Vector2, bottom: float, top: float,
		stretch_a: bool, stretch_b: bool, id: float, middle: Vector2, above_door := false) -> void:
	var along := (b - a).normalized()
	var p := a - along * (WALL_THICKNESS / 2.0 if stretch_a else 0.0)
	var q := b + along * (WALL_THICKNESS / 2.0 if stretch_b else 0.0)
	mesh.add_box(p, q, bottom, top, WALL_THICKNESS, Vector2(1.0 if above_door else 0.0, id), middle)
	if body:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(p.distance_to(q), top - bottom, WALL_THICKNESS)
		shape.shape = box
		var centre := (p + q) / 2.0
		shape.position = Vector3(centre.x, (top + bottom) / 2.0, centre.y)
		shape.rotation.y = -along.angle()
		body.add_child(shape)


func _add_roads() -> void:
	var roads := _MeshBuilder.new()
	var paths := _MeshBuilder.new()
	for road in data.roads:
		var target := paths if road.footpath else roads
		var points: PackedVector2Array = road.points
		var half_width: float = road.width / 2.0
		for i in points.size():
			target.add_flat(_circle(points[i], half_width), 0.0, Vector2.ZERO, Vector2.ZERO)
			if i > 0:
				var side := (points[i] - points[i - 1]).orthogonal().normalized() * half_width
				target.add_flat(PackedVector2Array([points[i - 1] - side, points[i] - side, points[i] + side, points[i - 1] + side]), 0.0, Vector2.ZERO, Vector2.ZERO)
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_color = Color("34383a")
	asphalt.cull_mode = BaseMaterial3D.CULL_DISABLED
	var paving := asphalt.duplicate()
	paving.albedo_color = Color("6f6a5e")
	var road_mesh := _add_mesh("Roads", roads.commit(), asphalt, false)
	var path_mesh := _add_mesh("Footpaths", paths.commit(), paving, false)
	if road_mesh:
		road_mesh.position.y = 0.012
	if path_mesh:
		path_mesh.position.y = 0.006


func _circle(middle: Vector2, radius: float) -> PackedVector2Array:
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


func _add_box(at: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	visual.mesh = mesh
	body.add_child(visual)
	add_child(body)


## Collects triangles for one big mesh.
class _MeshBuilder:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()

	func add_triangle(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, uv: Vector2, uv2: Vector2) -> void:
		vertices.append_array([a, b, c])
		for i in 3:
			normals.append(normal)
			uvs.append(uv)
			uv2s.append(uv2)

	func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, uv: Vector2, uv2: Vector2) -> void:
		add_triangle(a, b, c, normal, uv, uv2)
		add_triangle(a, c, d, normal, uv, uv2)

	## A flat shape lying on the ground at `height`.
	func add_flat(outline: PackedVector2Array, height: float, uv: Vector2, uv2: Vector2) -> void:
		var triangles := Geometry2D.triangulate_polygon(outline)
		for i in range(0, triangles.size(), 3):
			var a := outline[triangles[i]]
			var b := outline[triangles[i + 1]]
			var c := outline[triangles[i + 2]]
			add_triangle(Vector3(a.x, height, a.y), Vector3(b.x, height, b.y), Vector3(c.x, height, c.y), Vector3.UP, uv, uv2)

	## An outline raised into a solid with a lid.
	func add_prism(outline: PackedVector2Array, height: float, uv: Vector2) -> void:
		add_flat(outline, height, uv, Vector2.ZERO)
		for i in outline.size():
			var a := outline[i - 1]
			var b := outline[i]
			var normal := Vector3((b - a).orthogonal().x, 0, (b - a).orthogonal().y).normalized()
			add_quad(Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, height, b.y), Vector3(a.x, height, a.y), normal, uv, Vector2.ZERO)

	## A box standing on the line from a to b.
	func add_box(a: Vector2, b: Vector2, bottom: float, top: float, thickness: float, uv: Vector2, uv2: Vector2) -> void:
		var along := (b - a).normalized()
		var side := along.orthogonal() * thickness / 2.0
		var corners := [a + side, b + side, b - side, a - side]
		var low: Array[Vector3] = []
		var high: Array[Vector3] = []
		for c: Vector2 in corners:
			low.append(Vector3(c.x, bottom, c.y))
			high.append(Vector3(c.x, top, c.y))
		add_quad(high[0], high[1], high[2], high[3], Vector3.UP, uv, uv2)
		var outward := [Vector3(side.x, 0, side.y), Vector3(along.x, 0, along.y), Vector3(-side.x, 0, -side.y), Vector3(-along.x, 0, -along.y)]
		for i in 4:
			var j := (i + 1) % 4
			add_quad(low[i], low[j], high[j], high[i], outward[i].normalized(), uv, uv2)
		if bottom > 0.0:
			add_quad(low[3], low[2], low[1], low[0], Vector3.DOWN, uv, uv2)

	func commit() -> ArrayMesh:
		if vertices.is_empty():
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh
