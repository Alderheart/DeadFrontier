class_name Arena
extends NavigationRegion3D
## Builds a walled arena with random crates, then bakes the zombies' navmesh.

const HALF_SIZE := 18.0
const CRATE_COUNT := 22
const CLEAR_RADIUS := 4.0


func generate(rng: RandomNumberGenerator) -> void:
	var span := HALF_SIZE * 2.0
	_add_box(Vector3(0, -0.5, 0), Vector3(span, 1, span), Color("4a5240"))
	for side: float in [-1.0, 1.0]:
		var edge := side * (HALF_SIZE + 0.5)
		# Low walls, so the ones nearest the camera do not hide the action.
		_add_box(Vector3(edge, 0.5, 0), Vector3(1, 1, span + 2), Color("5c5a55"))
		_add_box(Vector3(0, 0.5, edge), Vector3(span, 1, 1), Color("5c5a55"))
	for i in CRATE_COUNT:
		var spot := _random_crate_point(rng)
		var size := Vector3(rng.randf_range(1.0, 3.0), rng.randf_range(1.0, 1.8), rng.randf_range(1.0, 3.0))
		_add_box(spot + Vector3.UP * size.y / 2.0, size, Color("7a5c3a").darkened(rng.randf_range(0.0, 0.35)))

	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.agent_radius = 0.5
	navigation_mesh = mesh
	bake_navigation_mesh(false)


## A point just inside the walls, at least `min_distance` from `avoid`.
## Crates never reach the outer ring, so the point is always free.
func random_edge_point(rng: RandomNumberGenerator, avoid: Vector3, min_distance: float) -> Vector3:
	var edge := HALF_SIZE - 1.0
	while true:
		var along := rng.randf_range(-edge, edge)
		var side := -edge if rng.randf() < 0.5 else edge
		var point := Vector3(along, 0, side) if rng.randf() < 0.5 else Vector3(side, 0, along)
		if point.distance_to(avoid) >= min_distance:
			return point
	return Vector3.ZERO


func _random_crate_point(rng: RandomNumberGenerator) -> Vector3:
	var reach := HALF_SIZE - 4.0
	while true:
		var point := Vector3(rng.randf_range(-reach, reach), 0, rng.randf_range(-reach, reach))
		if point.length() >= CLEAR_RADIUS:
			return point
	return Vector3.ZERO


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
