class_name Arena
extends NavigationRegion3D
## Builds a walled arena with a house and random crates, then bakes the zombies' navmesh.

const HALF_SIZE := 30.0
const CRATE_COUNT := 55
const CLEAR_RADIUS := 4.0
## Crates stay this far apart, so they never close off a pocket of the arena.
const CRATE_GAP := 1.6
const HOUSE := preload("res://house/house.tscn")
## Up the screen from where the player starts, with its front door in view.
const HOUSE_AT := Vector3(-10, 0, -10)

var house: House
# Ground taken by crates and the house.
var _blocked: Array[Rect2] = []


func generate(rng: RandomNumberGenerator) -> void:
	var span := HALF_SIZE * 2.0
	_add_box(Vector3(0, -0.5, 0), Vector3(span, 1, span), Color("4a5240"))
	for side: float in [-1.0, 1.0]:
		var edge := side * (HALF_SIZE + 0.5)
		# Low walls, so the ones nearest the camera do not hide the action.
		_add_box(Vector3(edge, 0.5, 0), Vector3(1, 1, span + 2), Color("5c5a55"))
		_add_box(Vector3(0, 0.5, edge), Vector3(span, 1, 1), Color("5c5a55"))
	house = HOUSE.instantiate()
	house.position = HOUSE_AT
	add_child(house)
	_blocked.append(house.footprint())
	for i in CRATE_COUNT:
		var size := Vector3(rng.randf_range(1.0, 3.0), rng.randf_range(1.0, 1.8), rng.randf_range(1.0, 3.0))
		var spot: Variant = _find_crate_spot(rng, size)
		if spot == null:
			continue
		_add_box(spot + Vector3.UP * size.y / 2.0, size, Color("7a5c3a").darkened(rng.randf_range(0.0, 0.35)))

	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.agent_radius = 0.5
	navigation_mesh = mesh
	bake_navigation_mesh(false)


## A free point outdoors, at least `min_distance` from `avoid`.
func random_open_point(rng: RandomNumberGenerator, avoid: Vector3, min_distance: float) -> Vector3:
	var reach := HALF_SIZE - 1.0
	while true:
		var point := Vector3(rng.randf_range(-reach, reach), 0, rng.randf_range(-reach, reach))
		if point.distance_to(avoid) >= min_distance and not _is_blocked(Rect2(point.x, point.z, 0, 0), 0.8):
			return point
	return Vector3.ZERO


## Returns a Vector3, or null when no free spot turned up.
func _find_crate_spot(rng: RandomNumberGenerator, size: Vector3) -> Variant:
	var reach := HALF_SIZE - 4.0
	for attempt in 30:
		var point := Vector3(rng.randf_range(-reach, reach), 0, rng.randf_range(-reach, reach))
		var rect := Rect2(point.x - size.x / 2.0, point.z - size.z / 2.0, size.x, size.z)
		if point.length() >= CLEAR_RADIUS and not _is_blocked(rect, CRATE_GAP):
			_blocked.append(rect)
			return point
	return null


func _is_blocked(rect: Rect2, gap: float) -> bool:
	return _blocked.any(func(taken: Rect2) -> bool: return taken.grow(gap).intersects(rect, true))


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
