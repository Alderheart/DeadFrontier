class_name Player
extends CharacterBody3D

signal health_changed(health: float, max_health: float)
signal died

const RANGE := 30.0
const MUZZLE_HEIGHT := 0.9
const HIT_MASK := 0b101 # world and zombies

@export var max_health := 100.0
@export var speed := 6.0
@export var damage := 15.0
@export var fire_interval := 0.22

## Tests turn this off and call aim_at() themselves.
var mouse_aim := true
var health := 0.0
var _cooldown := 0.0


func _ready() -> void:
	health = max_health


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# Turn the input by the camera's yaw, so "up" is up on the screen.
	var camera := get_viewport().get_camera_3d()
	var yaw := camera.global_rotation.y if camera else 0.0
	velocity = Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw) * speed
	move_and_slide()

	if mouse_aim and camera:
		var mouse := get_viewport().get_mouse_position()
		var plane := Plane(Vector3.UP, global_position.y + MUZZLE_HEIGHT)
		var hit: Variant = plane.intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
		if hit != null:
			aim_at(hit)

	_cooldown -= delta
	if Input.is_action_pressed("shoot") and _cooldown <= 0.0:
		_cooldown = fire_interval
		shoot()


func aim_at(point: Vector3) -> void:
	point.y = global_position.y
	if point.distance_to(global_position) > 0.1:
		look_at(point)


func shoot() -> void:
	var from := global_position + Vector3.UP * MUZZLE_HEIGHT
	var to := from - global_basis.z * RANGE
	var query := PhysicsRayQueryParameters3D.create(from, to, HIT_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		to = hit.position
		if hit.collider is Zombie:
			hit.collider.take_damage(damage)
	_draw_tracer(from, to)


func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	health_changed.emit(health, max_health)
	if health == 0.0:
		set_physics_process(false)
		$Visual.rotation.x = PI / 2.0
		$Visual.position.y = 0.4
		died.emit()


func heal(amount: float) -> void:
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)


func _draw_tracer(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.1:
		return
	var tracer := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.05, 0.05, length)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("ffe08a")
	mesh.material = material
	tracer.mesh = mesh
	get_parent().add_child(tracer)
	tracer.look_at_from_position((from + to) / 2.0, to)
	get_tree().create_timer(0.05).timeout.connect(tracer.queue_free)
