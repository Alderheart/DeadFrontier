class_name Ragdoll
extends Node3D
## A dead zombie's body. It falls as a set of jointed physics bodies, one per
## large bone. Once it lies still those are deleted, which leaves only a posed
## model that costs no physics. Later it sinks into the ground and is gone.

## How long a body lies there before it sinks away, in seconds.
const LIFETIME := 20.0
## With more bodies about than this, the oldest sinks early.
const MAX_BODIES := 20
## With more bodies falling than this, the oldest stops where it is.
const MAX_FALLING := 6
## How much of a hit's speed also lifts the body.
const LIFT := 0.3
## The part that is hit is thrown at the full speed. A part this many meters
## away, or more, gets only FAR_SHARE of it, which makes the body twist and fold.
const SPREAD := 1.32
const FAR_SHARE := 0.35
## The body counts as still when no part moves faster than this, in m/s, ...
const STILL_SPEED := 0.35
## ... for this many seconds.
const STILL_TIME := 0.25
## A body still twitching after this long is stopped anyway.
const MAX_FALL_TIME := 4.0
## A body does not lie down when its back rises this steeply from the hips to the head,
## as the share of its length. A wide one can end up sitting on its belly or its behind.
const SITTING := 0.45
## Nor when both its legs are this steep. Then it is bent over a car or a crate, but
## still on its feet.
const ON_ITS_FEET := 0.5
## A body that something holds up, or that sits, is pushed over this often at most.
## The later pushes let it through whatever is in its way.
const MAX_TOPPLES := 6
const TOPPLES_BLOCKED := 2
## After this many, its arms and legs no longer touch the floor either, since only they
## can still be propping it up. They may sink in a little.
const TOPPLES_PROPPED := 4
const LIMBS: Array[String] = ["upper_arm_R", "forearm_R", "upper_arm_L", "forearm_L", "thigh_R", "shin_R", "thigh_L", "shin_L"]
## The first push is this fast, in m/s, and each one after that so much faster. The
## first comes after so many seconds on its feet, and then one every so many.
const TOPPLE_SPEED := 2.5
const TOPPLE_GAIN := 0.5
const TOPPLE_AFTER := 1.1
const TOPPLE_INTERVAL := 0.6
const SINK_TIME := 2.0
const SINK_DEPTH := 0.66
## Bodies fall this much faster than real ones, which looks less floaty from high up.
const GRAVITY := 1.3
## Only falling bodies touch this layer.
const FLOOR_LAYER := 0b100000
## The world, water edges and fences, and its own floor. Not people, and not other bodies.
const HIT_MASK := 0b110001
const FLOOR_SIZE := Vector3(40, 0.5, 40)

## bone: [part it hangs from, height of the far end, thickness, mass, joint].
## Every bone is upright at rest. Heights are where make_characters.gd has the bones at rest, in meters.
## A joint of [low, high] bends like a knee, by those degrees forward from
## straight. One of [middle, reach] with a third value turns any way: up to
## `reach` degrees from `middle` degrees forward, twisting by up to the third.
const PARTS := {
	"hips": ["", 0.98, 0.12, 14.0, []],
	"chest": ["hips", 1.36, 0.13, 18.0, [15, 40, 25]],
	"head": ["chest", 1.70, 0.10, 5.0, [0, 40, 35]],
	"upper_arm_R": ["chest", 1.12, 0.05, 2.5, [50, 85, 40]],
	"forearm_R": ["upper_arm_R", 0.76, 0.045, 2.0, [0, 135]],
	"upper_arm_L": ["chest", 1.12, 0.05, 2.5, [50, 85, 40]],
	"forearm_L": ["upper_arm_L", 0.76, 0.045, 2.0, [0, 135]],
	"thigh_R": ["hips", 0.52, 0.07, 7.0, [25, 50, 25]],
	"shin_R": ["thigh_R", 0.05, 0.055, 4.0, [-130, 0]],
	"thigh_L": ["hips", 0.52, 0.07, 7.0, [25, 50, 25]],
	"shin_L": ["thigh_L", 0.05, 0.055, 4.0, [-130, 0]],
}

## Multiplies every weapon's knockback. The admin menu changes it, for trying things out.
static var force_scale := 1.0

var falling := true
var _model: ZombieModel
var _skeleton: Skeleton3D
## Everything physical, so that one call deletes it all.
var _physics := Node3D.new()
var _bodies := {}
var _age := 0.0
var _still := 0.0
var _topples := 0
var _next_topple := TOPPLE_AFTER
var _thrown := Vector3.ZERO


## Turns a zombie's model into a body lying in `parent`. `floors` is what it can
## land on besides the ground, in world space. `moving` is how the
## zombie was moving. `knockback` is how fast, and which way, the hit throws the
## part of it nearest to `at`.
static func drop(model: ZombieModel, parent: Node, floors: Array[Shape3D], moving: Vector3, knockback: Vector3, at: Vector3) -> Ragdoll:
	var ragdoll := Ragdoll.new()
	ragdoll.name = "Ragdoll"
	ragdoll.position = model.global_position
	parent.add_child(ragdoll, true)
	ragdoll._make_room()
	ragdoll.add_to_group("ragdolls")
	ragdoll._take(model)
	ragdoll._build(floors)
	ragdoll._throw(moving, knockback * force_scale, at)
	return ragdoll


## Where the body lies, which can be some way from where the zombie died.
func lies_at() -> Vector3:
	return _skeleton.to_global(_skeleton.get_bone_global_pose(_skeleton.find_bone("hips")).origin)


func _make_room() -> void:
	# Groups list nodes in tree order, so the oldest comes first.
	var others: Array = get_tree().get_nodes_in_group("ragdolls").filter(func(r: Ragdoll) -> bool: return not r.is_queued_for_deletion())
	var moving := others.filter(func(r: Ragdoll) -> bool: return r.falling)
	if moving.size() >= MAX_FALLING:
		# Never one still on its feet, which would then stand there dead.
		for other: Ragdoll in moving:
			if not other.is_upright():
				other._settle()
				break
	if others.size() >= MAX_BODIES:
		others[0]._sink()


func _take(model: ZombieModel) -> void:
	_model = model
	# It is moved by hand from here on.
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	model.reparent(self)
	# Off screen, the zombie's model was switched off.
	model.process_mode = Node.PROCESS_MODE_INHERIT
	model.get_node("Model/AnimationPlayer").free()
	_skeleton = model.get_node("Model/Skeleton3D")


func _build(floors: Array[Shape3D]) -> void:
	add_child(_physics)
	# The ground and upper floors have no colliders of their own, since people never fall.
	var ground := StaticBody3D.new()
	ground.collision_layer = FLOOR_LAYER
	ground.collision_mask = 0
	var slab := BoxShape3D.new()
	slab.size = FLOOR_SIZE
	_add_shape(ground, slab, Transform3D(Basis(), Vector3.DOWN * FLOOR_SIZE.y / 2.0))
	for shape in floors:
		_add_shape(ground, shape, Transform3D(Basis(), -Vector3(global_position.x, 0, global_position.z)))
	# On the ground, however high up the zombie died.
	ground.position.y = -global_position.y
	_physics.add_child(ground)

	var size := _skeleton.global_basis.get_scale().x
	var place := _skeleton.global_transform.orthonormalized()
	var surface := PhysicsMaterial.new()
	surface.friction = 0.8
	for bone: String in PARTS:
		var part: Array = PARTS[bone]
		var body := RigidBody3D.new()
		body.name = bone
		body.collision_layer = 0
		body.collision_mask = HIT_MASK
		body.mass = part[3]
		body.gravity_scale = GRAVITY
		body.linear_damp = 0.3
		body.angular_damp = 4.0
		body.physics_material_override = surface
		var length := Vector3(0, part[1] - _rest(bone).y, 0) * size
		var capsule := CapsuleShape3D.new()
		capsule.radius = _model.thickness.get(bone, part[2]) * size
		capsule.height = length.length() + capsule.radius * 2.0
		_add_shape(body, capsule, Transform3D(Basis(), length / 2.0))
		# A joint measures its limits from how its two bodies sit when it is made,
		# so each part is first put at the middle of what its joint allows.
		var joint: Array = _model.joints.get(bone, part[4])
		if joint.is_empty():
			body.transform = Transform3D(Basis(), _rest(bone) * size)
			_physics.add_child(body)
		else:
			var parent: RigidBody3D = _bodies[part[0]]
			var hinge := joint.size() == 2
			var middle: float = (joint[0] + joint[1]) / 2.0 if hinge else float(joint[0])
			body.transform = parent.transform * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(middle)), (_rest(bone) - _rest(part[0])) * size)
			_physics.add_child(body)
			_join(parent, body, joint, length)
		_bodies[bone] = body
	# Then into the pose the zombie died in.
	for bone: String in PARTS:
		var pose := _skeleton.get_bone_global_pose(_skeleton.find_bone(bone))
		var body: RigidBody3D = _bodies[bone]
		body.global_transform = Transform3D(place.basis * pose.basis.orthonormalized(), _skeleton.global_transform * pose.origin)
		body.reset_physics_interpolation()


func _join(parent: RigidBody3D, body: RigidBody3D, limits: Array, along: Vector3) -> void:
	var joint: Joint3D
	if limits.size() == 2:
		var hinge := HingeJoint3D.new()
		var half := deg_to_rad((limits[1] - limits[0]) / 2.0)
		hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
		hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -half)
		hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, half)
		# Hinges turn around their Z, and elbows and knees around the body's X.
		hinge.basis = body.basis * Basis(Vector3.UP, PI / 2.0)
		joint = hinge
	else:
		var cone := ConeTwistJoint3D.new()
		cone.swing_span = deg_to_rad(limits[1])
		cone.twist_span = deg_to_rad(limits[2])
		# Cones point along their X.
		cone.basis = body.basis * Basis(Vector3.BACK, PI / 2.0 * signf(along.y))
		joint = cone
	joint.position = body.position
	joint.node_a = NodePath("../" + parent.name)
	joint.node_b = NodePath("../" + body.name)
	_physics.add_child(joint)


func _throw(moving: Vector3, knockback: Vector3, at: Vector3) -> void:
	_thrown = knockback
	knockback += Vector3.UP * knockback.length() * LIFT
	for body: RigidBody3D in _bodies.values():
		var middle := body.to_global(body.get_child(0).position)
		var share := lerpf(1.0, FAR_SHARE, clampf(middle.distance_to(at) / SPREAD, 0.0, 1.0))
		body.linear_velocity = moving + knockback * share
	# So that no two bodies fall quite alike.
	_bodies.chest.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-3, 3), randf_range(-1, 1))


func _physics_process(delta: float) -> void:
	_age += delta
	if not falling:
		if _age > LIFETIME:
			_sink()
		return
	var fastest := 0.0
	for body: RigidBody3D in _bodies.values():
		fastest = maxf(fastest, body.linear_velocity.length())
	_still = _still + delta if fastest < STILL_SPEED else 0.0
	var still := _still >= STILL_TIME
	# One that lies still is looked at right away. One still moving gets its time.
	if not still and _age < _next_topple:
		return
	_next_topple = _age + TOPPLE_INTERVAL
	if _topples < MAX_TOPPLES and is_upright():
		_topple()
	elif still or _age >= MAX_FALL_TIME:
		_settle()


## True while its back or its legs stand up. How high up it is does not matter, as it may
## well lie flat on top of a car.
func is_upright() -> bool:
	return _is_back_up() or _is_on_its_feet()


func _is_back_up() -> bool:
	return _rise(_bodies.hips.global_position, _bodies.head.global_position) > SITTING


func _is_on_its_feet() -> bool:
	for side: String in ["R", "L"]:
		var shin: RigidBody3D = _bodies["shin_" + side]
		# The shape sits halfway down the shin.
		var foot := shin.to_global(shin.get_child(0).position * 2.0)
		if _rise(foot, _bodies["thigh_" + side].global_position) < ON_ITS_FEET:
			return false
	return true


## How steeply it goes up from one point to another, from -1 to 1. Both are measured from
## the floor below them, so that a body lying on stairs does not count. Whatever else is
## under them must not: over a car's hood, a head is not low.
func _rise(from: Vector3, to: Vector3) -> float:
	return (_height_of(to) - _height_of(from)) / maxf(from.distance_to(to), 0.01)


## How far a point is above the floor.
func _height_of(point: Vector3) -> float:
	# From a little higher, as a foot may have sunk in.
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.3, point + Vector3.DOWN * 3.0, FLOOR_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return point.y - hit.position.y if hit else 3.0


## Pushes over a body that a wall, a fence, a table or its own belly holds up. After a
## few times it falls through whatever that is, since anything looks better than a
## standing corpse.
func _topple() -> void:
	_topples += 1
	_still = 0.0
	# Away from what it leans on: from the head back over the hips.
	var way: Vector3 = _bodies.hips.global_position - _bodies.head.global_position
	way.y = 0.0
	way = way.normalized() if way.length() > 0.1 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	# If that only sat it up, the other way, and then to either side.
	way = way.rotated(Vector3.UP, [0.0, PI, PI / 2.0, -PI / 2.0][(_topples - 1) % 4])
	var speed := TOPPLE_SPEED + TOPPLE_GAIN * (_topples - 1)
	for body: RigidBody3D in _bodies.values():
		body.sleeping = false
		if _topples > TOPPLES_BLOCKED:
			body.collision_mask = 0 if _topples > TOPPLES_PROPPED and String(body.name) in LIMBS else FLOOR_LAYER
	# One bent over something is dragged off it. Its back is low already.
	var pushed: Array = ["head", "chest"] if _is_back_up() else _bodies.keys()
	for bone: String in pushed:
		_bodies[bone].linear_velocity = way * speed


func _process(_delta: float) -> void:
	if falling:
		_pose()


## Bends the model to match the physics. Only the hips take their place from it;
## the other bones just turn, so a joint pulled apart never stretches the model.
func _pose() -> void:
	var inverse := _skeleton.global_transform.affine_inverse()
	var unturn := _skeleton.global_basis.orthonormalized().inverse()
	var turns := {}
	for bone: String in PARTS:
		turns[bone] = (unturn * _bodies[bone].get_global_transform_interpolated().basis).get_rotation_quaternion()
	# The spine has no body. It takes up half the bend between its neighbours.
	turns.spine = turns.hips.slerp(turns.chest, 0.5)
	_skeleton.set_bone_pose_position(_skeleton.find_bone("hips"), inverse * _bodies.hips.get_global_transform_interpolated().origin)
	for bone: String in turns:
		var id := _skeleton.find_bone(bone)
		var parent := _skeleton.get_bone_parent(id)
		var turn: Quaternion = turns[bone]
		if parent >= 0:
			turn = turns[_skeleton.get_bone_name(parent)].inverse() * turn
		_skeleton.set_bone_pose_rotation(id, turn)


## Deletes the physics and leaves the model as it lies.
func _settle() -> void:
	if not falling:
		return
	_pose()
	if Blood.current:
		Blood.current.pool(_bodies.chest.global_position, _thrown)
	falling = false
	_bodies.clear()
	_physics.queue_free()
	set_process(false)


func _sink() -> void:
	_settle()
	remove_from_group("ragdolls")
	set_physics_process(false)
	var sinking := create_tween()
	sinking.tween_property(_model, "position:y", _model.position.y - SINK_DEPTH, SINK_TIME)
	sinking.tween_callback(queue_free)


func _rest(bone: String) -> Vector3:
	return _skeleton.get_bone_global_rest(_skeleton.find_bone(bone)).origin


func _add_shape(body: CollisionObject3D, shape: Shape3D, at: Transform3D) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.transform = at
	body.add_child(node)
