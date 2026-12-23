class_name Vehicle
extends StaticBody3D
## A car that works, unlike the wrecks in Cars: one of the clean models, painted, with
## wheels of its own. It stands still, as there is no driving yet. With the engine
## running it shakes a little and smokes from the exhaust. What it allows is up to
## VehicleState.

const MODELS := preload("res://map/street/clean_cars.glb")
const PICTURE := preload("res://map/street/clean_cars.png")
const SMOKE := preload("res://vehicles/exhaust_mesh.tres")
## The kinds there are, as named in MODELS, and what to call them.
const KINDS := { "Sedan": "Sedan", "SUV": "SUV", "Pickup": "Pickup truck", "Minivan": "Minivan", "SportsCar": "Sports car" }
const PUFFS := 5
const PUFF_TIME := 1.1

var kind: String
var state: VehicleState
## Where it stands, as in Cars.stand().
var place: Dictionary

var _model: Node3D
var _material := ShaderMaterial.new()
var _puffs: Array[MeshInstance3D] = []
var _time := 0.0


func _init(of_kind: String, at: Dictionary, with: VehicleState) -> void:
	kind = of_kind
	place = at
	state = with
	collision_layer = 1
	collision_mask = 0
	position = Vector3(at.at.x, 0, at.at.y)
	rotation.y = at.turn
	StreetObjects.add_boxes(self, Cars.SOLIDS[kind], Vector2.ZERO, 0.0)
	var all: Node = MODELS.instantiate()
	_model = all.get_node(NodePath(kind))
	all.remove_child(_model)
	all.free()
	_model.owner = null
	add_child(_model)
	_material.shader = preload("res://map/street/car.gdshader")
	_material.set_shader_parameter("albedo_texture", PICTURE)
	_material.set_shader_parameter("paint", at.color)
	(_model as MeshInstance3D).material_override = _material
	for wheel: MeshInstance3D in _model.get_children():
		wheel.material_override = _material
	for i in PUFFS:
		var puff := MeshInstance3D.new()
		puff.mesh = SMOKE
		puff.hide()
		add_child(puff)
		_puffs.append(puff)


## How far a spot on the ground is from its sides.
func distance_to(spot: Vector2) -> float:
	var outline: PackedVector2Array = place.outline
	if Geometry2D.is_point_in_polygon(spot, outline):
		return 0.0
	var least := INF
	for i in outline.size():
		least = minf(least, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, outline[i], outline[(i + 1) % outline.size()])))
	return least


## The shader thins the car out where it would hide the player. In first person it does not.
func show_player_at(at: Vector3, first_person := false) -> void:
	_material.set_shader_parameter("clear_radius", 0.001 if first_person else Town.CLEAR_RADIUS)
	_material.set_shader_parameter("player_pos", at)


func _process(delta: float) -> void:
	if not state.running:
		return
	_time += delta
	_model.position.y = sin(_time * 47.0) * 0.012
	_model.rotation.z = sin(_time * 31.0) * 0.004
	var tail: Vector2 = Cars.SOLIDS[kind][0][1]
	for i in PUFFS:
		var age := fposmod(_time / PUFF_TIME - float(i) / PUFFS, 1.0)
		var puff := _puffs[i]
		puff.visible = _time > PUFF_TIME * i / PUFFS
		puff.position = Vector3(tail.x * 0.55 + sin(i * 2.4) * age * 0.3, 0.35 + age * age * 0.9, tail.y + 0.1 + age * 0.9)
		puff.rotation = Vector3(age * 2.0 + i, i * 1.3, age)
		# It grows, then thins to nothing.
		puff.scale = Vector3.ONE * (0.6 + age * 1.6) * minf(1.0, (1.0 - age) * 3.0)
