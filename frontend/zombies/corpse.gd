class_name Corpse
extends Node3D
## A dead zombie that was lying or sitting there before the player came. Most are
## only for show. Some get up when the player comes near, and nothing gives those
## away before they move: they are not in the "zombies" group, so the minimap, aim
## assist and gunshots all pass over them, exactly as with the truly dead.

## The clips a body can get up with, by how it lies until then: their first frame.
## The poses are in make_characters.gd.
const LYING := ["rise_back", "rise_front", "rise_side"]
const SITTING := ["rise_slumped", "rise_leaning"]
## The chance that a body can get up.
const RISE_CHANCE := 0.3
## How near the player must come, in meters. Each body has its own distance ...
const WAKE_RANGE := Vector2(3.0, 6.5)
## ... and then takes this long, in seconds, so that some get up behind the player.
const WAKE_DELAY := Vector2(0.0, 1.5)
## Looking for the player is a ray through the world, so it is not done every step.
const LOOK_INTERVAL := 0.15
## From the middle of where it gets up to the face of the wall it sits against.
const WALL_GAP := 0.47

## Its time has come. Whoever listens puts a zombie in its place.
signal woke(corpse: Corpse)

## Set these before adding it to the scene.
var kind := Zombie.Kind.MALE
var clip: String = LYING[0]
## Which place this is, the same in every run. See CorpsePlaces.
var place: Variant
var target: Player
## Whether it can get up, and what decides when.
var rises := false
var wake_range := WAKE_RANGE.x
var wake_delay := 0.0

var _next_look := 0.0
var _noticed := false


func _ready() -> void:
	add_to_group("corpses")
	var model := ZombieModel.new()
	model.name = "Visual"
	model.scale = Vector3.ONE * ZombieModel.SCALE
	add_child(model)
	model.lie_dead(kind, clip)
	# It never moves, and most never do anything at all.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_physics_process(rises)


func _physics_process(delta: float) -> void:
	if target == null or target.health <= 0.0:
		return
	if _noticed:
		wake_delay -= delta
		if wake_delay <= 0.0:
			set_physics_process(false)
			woke.emit(self)
		return
	_next_look -= delta
	if _next_look <= 0.0:
		_next_look = LOOK_INTERVAL
		_noticed = _player_is_near()


## Hidden bodies are in a dark building or on another floor.
func _player_is_near() -> bool:
	if not visible or global_position.distance_to(target.global_position) > wake_range:
		return false
	var up := Vector3.UP * Zombie.EYES
	var query := PhysicsRayQueryParameters3D.create(global_position + up, target.global_position + up, Zombie.WALL_MASK)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
