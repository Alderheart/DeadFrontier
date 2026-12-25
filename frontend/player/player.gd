class_name Player
extends Survivor

signal health_changed(health: float, max_health: float)
signal died
## A zombie hit the player and pushed them this way, whether or not it threw them off balance.
signal was_hit(push: Vector3)
## Dies in a vehicle, and is about to fall beside it.
signal falls_out
## Shot a round that flew to `to`, and hit `zombie` or nobody.
## A shot ended at `to`, in `zombie` if that is not null, and perhaps in its head.
signal fired(with: Gun, to: Vector3, zombie: Zombie, in_head: bool)
## Did something with what they carry, or began a swing: see ServerPlayer.act().
signal acted(what: Dictionary)
## The game server gave the player other things than they had.
signal belongings_replaced
## Struck with a weapon: [zombie, at] for each one hit.
signal struck(with: MeleeWeapon, hits: Array[Array])

## What a new run starts out wearing.
const OUTFIT: Array[Gear] = [preload("res://gear/tshirt.tres"), preload("res://gear/jeans.tres")]
## Seconds to get most of the way (63%) to a new speed, and to a stop. Kept short:
## enough to give the body some weight without making the controls feel slow.
const START_TIME := 0.06
const STOP_TIME := 0.045
const RANGE := 30.0
## How high the model holds the gun.
const MUZZLE_HEIGHT := 1.6
const HIT_MASK := 0b101 | MapChunk.LAND_LAYER # world, zombies and the hills
## From above nobody can aim up or down, so shots are meant for the top of the chest,
## this far below the middle of the head, in meters. How far they stray up decides
## whether they hit the head.
const BELOW_HEAD := 0.24
## Seen through the player's eyes. Shots that go up or down also stop at the floors of buildings.
const EYE_HEIGHT := 1.9
## How much lower the eyes are in a crouch, how many seconds it takes to get there, and how
## fast the player then walks, as a share of the usual.
const CROUCH_DROP := PlayerJoints.CROUCH * 1.21 # the model's scale, as in player.tscn
const CROUCH_TIME := 0.2
const CROUCH_SPEED := 0.5
## How high a jump goes, in meters, and how many seconds it takes. In a doorway the eyes
## must stay under the top of it (MapChunk.DOOR_TOP).
const JUMP_HEIGHT := 0.75
const JUMP_TIME := 0.62
const FALL := 8.0 * JUMP_HEIGHT / (JUMP_TIME * JUMP_TIME)
## Landing bends the knees by this much of a crouch, this many seconds down and up again.
const LANDING_BEND := 0.24
const LANDING_DOWN := 0.07
const LANDING_UP := 0.24
const EYES_HIT_MASK := HIT_MASK | 0b1000
## The furthest the head tilts up and down, in radians.
const MOST_PITCH := 1.45
## With thumbs, a shot that would pass this close to a zombie hits it, in degrees.
const EYES_ASSIST_DEGREES := 3.5
## Looking down the sights: how many seconds they take to come up, how fast the player then
## walks, as a share of the usual, and how many times as far the gun sways at full speed.
const SIGHTS_TIME := 0.18
const SIGHTS_SPEED := 0.6
const MOVING_SWAY := 2.0
## Seconds to get most of the way (63%) to a gun's moving accuracy after setting off, and
## back to its standing accuracy after stopping.
const UNSTEADY_TIME := 0.08
const STEADY_AIM_TIME := 0.12
## Seconds a shot takes to throw the aim off, and then to get most of the way (63%) back.
const RECOIL_TIME := 0.04
const RECOIL_BACK_TIME := 0.2
## The muzzle flash is this much smaller there, as it is so close.
const EYES_FLASH := 0.3
const AIM_ASSIST_DEGREES := 12.0
## Enough that a new shot never cuts short a trail still in the air.
const TRAIL_COUNT := 6
## How long the gun stays raised once it could fire again, in seconds.
const GUN_UP_TIME := 0.25
## The aim stick turns the player from its first push and fires only at the
## end of its reach. These are shares of it: just under all of it, to allow for
## rounding, and where firing stops, so that a trembling thumb does not stutter.
const FIRE_PUSH := 0.99
const FIRE_KEEP := 0.95
## A tap this close to a zombie on screen, in pixels, is meant for it.
const TAP_RADIUS := 45.0
## A tap waits this long for the gun to be ready, and keeps the player facing it.
const TAP_TIME := 0.3
## Zombies on the stairs this close, in meters, are shot at up or down the slope.
const STAIRS_REACH := 9.0
## How far the dead body reaches from where the player stood, in meters: ahead
## to the hands, and back to the feet.
const BODY_AHEAD := 1.49
const BODY_BEHIND := 0.83
## What a falling body should not end up inside: walls, trees, railings and fences.
const FALL_MASK := 0b10001
## The parts of a swing with a melee weapon. Once the strike starts, the player is
## committed: no turning or sprinting until it has recovered.
enum Swing { NONE, WINDUP, STRIKE, RECOVERY }
## How far into the strike the weapon lands, from 0 to 1.
const CONTACT := 0.45
## A swing hits zombies up to this far to either side of the aim, in degrees.
const SWING_ARC := 50.0
## Walking speed during each part, as a share of the usual.
const SWING_SPEED := {Swing.WINDUP: 0.5, Swing.STRIKE: 0.3, Swing.RECOVERY: 0.35}
## The step into the strike, in meters a second.
const STEP_IN := 2.4
## Everything about the swing stands still this long when it lands, which is what
## makes the blow feel heavy.
const HIT_STOP := 0.07
## A press this long before the player has recovered starts the next swing.
const SWING_BUFFER := 0.3
## A zombie this much higher or lower, on stairs, is out of a swing's reach.
const SWING_CLIMB := 1.2
const WALL_MASK := 0b1
## What stops a blow: a window does too.
const BLOW_MASK := WALL_MASK | MapChunk.PANE_LAYER
## Walking speed while staggered, as a share of the usual.
const STAGGER_SPEED := 0.25
## How quickly being pushed back wears off: higher is quicker.
const PUSH_FADE := 7.0
## After a stagger, hits only hurt for this long. Otherwise a crowd could keep the
## player from ever acting again.
const STEADY_TIME := 0.7


@export var speed := 5.4
## Sprinting multiplies the speed by this.
@export var sprint_boost := 1.6
## The gun a run starts with, and then the one in hand. With an empty slot
## or something else in hand, it stays the last one held.
@export var gun: Gun
## The melee weapon a run starts with, in the second slot.
@export var melee: MeleeWeapon

## Tests turn this off and call aim_at() themselves.
var mouse_aim := true
## True while the hands are at an InteractionMenu. The player then stands still and
## cannot attack or reload, but can be hurt.
var busy := false:
	set(value):
		busy = value
		if value:
			cancel_supply_use()
## Seen through the player's own eyes, see FirstPerson. The player then faces where
## `look` says, and shots go to the crosshair.
var first_person := false
## The way the head points, in radians: round, and up from level. In a car, round is
## from straight ahead.
var look := Vector2.ZERO
## False while the mouse button is down for something else than shooting.
var trigger_free := true
## True while a thumb is on the fire button, which first person has instead of an aim stick.
var fire_held := false
## True while a player with thumbs wants to look down the sights. See AimButton. With a
## mouse, its right button is held for that.
var aim_on := false
## How far the sights are up, from 0 to 1.
var sights := 0.0
## Where the gun points then, in radians to the left and up from the middle of the screen.
## Shots go there.
var sway := Vector2.ZERO
## How much walking spoils the aim, from 0 for the gun's standing accuracy to 1 for its
## moving accuracy.
var unsteady := 0.0
## True while the player sits in a vehicle, which carries them: see Vehicles. They are
## not drawn.
var seated := false:
	set(value):
		seated = value
		if value:
			cancel_supply_use()
		model.visible = not value
## The one they sit in, or null.
var car: Vehicle
## True while the player drives it, so that the move stick steers it and the sprint button
## is its brake.
var driving := false
## Set by TouchControls. The sticks are in screen space, up to length 1.
var touch_mode := false
## Off while a menu is open, so clicking a button does not waste a round.
var can_fire := true
## False while the hotbar has an empty slot or something other than a gun in hand.
var holding_gun := true
var move_stick := Vector2.ZERO
var aim_stick := Vector2.ZERO:
	set(value):
		aim_stick = value
		stick_firing = value.length() >= (FIRE_KEEP if stick_firing else FIRE_PUSH)
## True while the aim stick is pushed far enough to fire.
var stick_firing := false
## Where on the screen a finger is held down to shoot, or INF. See also tap().
var held_tap := Vector2.INF
## Says how high the player stands indoors, on stairs and upper floors.
var town: Town
## Health, energy, thirst and hunger. The names below are its own.
var condition := Condition.new()
var body: BodyHealth:
	get:
		return condition.body
var max_energy: float:
	get:
		return condition.max_energy
	set(value):
		condition.max_energy = value
var energy: float:
	get:
		return condition.energy
	set(value):
		condition.energy = value
var max_thirst: float:
	get:
		return condition.max_thirst
	set(value):
		condition.max_thirst = value
var thirst: float:
	get:
		return condition.thirst
	set(value):
		condition.thirst = value
var thirst_loss: float:
	get:
		return condition.thirst_loss
	set(value):
		condition.thirst_loss = value
var max_hunger: float:
	get:
		return condition.max_hunger
	set(value):
		condition.max_hunger = value
var hunger: float:
	get:
		return condition.hunger
	set(value):
		condition.hunger = value
var hunger_loss: float:
	get:
		return condition.hunger_loss
	set(value):
		condition.hunger_loss = value
var tired_until: float:
	get:
		return condition.tired_until
	set(value):
		condition.tired_until = value
## The health of all parts together. Setting it gives each part its share.
var health: float:
	get:
		return body.total()
	set(value):
		body.share_out(value)
var max_health: float:
	get:
		return body.most_in_all()
	set(value):
		body.resize(value)
var belongings := Belongings.new()
## What is in each slot, or null: weapons, hands and then what is worn.
var items: Array[Item]:
	get:
		return belongings.slots
## What is in hand, or null. Change it with hold().
var held: Item
var supply_use := SupplyUse.new()
## Rounds in the magazine of the gun in hand.
var ammo: int:
	get:
		return gun.ammo
	set(value):
		gun.ammo = value
## True while the player crouches, or will again once they land. A press of the key or the
## button changes it. It is no key to hold: in a browser, Ctrl and W together close the page.
var crouching := false
## How far down the body is, from 0 standing to 1 in a full crouch.
var lowered := 0.0
## How far the feet are above the ground, in meters. `global_position` stays on the ground,
## because its height says which floor of a house the player is on.
var lift := 0.0
var _lift_speed := 0.0
var _crouch := 0.0
var _since_landing := INF
## Set by SprintButton.
var sprint_held := false
var sprinting := false
var _cooldown := 0.0
## How far recoil still has to throw the aim, how fast it does, in radians a second, and how
## far off it is because of that. Across to the left and up, as `look`.
var _jump := Vector2.ZERO
var _sway_time := 0.0
var _jump_speed := 0.0
var _thrown_off := Vector2.ZERO
var _reload_left := 0.0
## The hotbar slot last taken in hand.
var _hand := -1
var _trails: Array[BulletTrail] = []
var _next_trail := 0
var _aim_line := AimLine.new()
var _tap_spot := Vector2.ZERO
var _tap_left := 0.0
var _tap_waiting := false
var _swing := Swing.NONE
## Seconds into the current part of the swing.
var _swing_time := 0.0
var _has_struck := false
var _hit_stop := 0.0
## Seconds that a press still counts for.
var _swing_asked := 0.0
var _was_firing := false
var _stagger_left := 0.0
var _steady_left := 0.0
var _pushed := Vector3.ZERO

@onready var muzzle_flash: MuzzleFlash = $MuzzleFlash
@onready var model: PlayerModel = $Visual


func _ready() -> void:
	process_priority = -1 # `look` must be settled before the camera and the arms follow it
	use_vitals({}, {})
	put_item(0, gun)
	put_item(1, melee)
	for gear in OUTFIT:
		belongings.add(Belongings.new_item(gear))
	belongings.stow(Belongings.new_item(preload("res://items/dressing.tres")))
	model.wear(belongings.outfit())
	hold(0)
	for i in TRAIL_COUNT:
		var trail := BulletTrail.new()
		trail.hide()
		_trails.append(trail)
		add_child(trail)
	_aim_line.hide()
	add_child(_aim_line)
	model.walk_speed = speed
	model.run_speed = speed * sprint_boost


func _process(delta: float) -> void:
	_update_recoil(delta)


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if touch_mode:
		input = move_stick
	if is_occupied():
		input = Vector2.ZERO
	# Turn the input by the camera's yaw, so "up" is up on the screen.
	var camera := get_viewport().get_camera_3d()
	var yaw := look.x if first_person else camera.global_rotation.y if camera else 0.0
	_update_stagger(delta)
	sights = move_toward(sights, float(is_using_sights()), delta / SIGHTS_TIME)
	_sway_time += delta
	sway = Gun.sway_at(_sway_time) * max_sway() * sights if first_person else Vector2.ZERO
	model.sights_at(sights, sway)
	_update_sprint(input != Vector2.ZERO, delta)
	_update_stance(delta)
	var wanted := Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw) * speed * body.keeps("move_speed")
	wanted *= lerpf(1.0, SIGHTS_SPEED, sights) * lerpf(1.0, CROUCH_SPEED, _crouch)
	if supply_use.active():
		wanted *= .55
	if sprinting:
		wanted *= sprint_boost
	if is_staggered():
		wanted = wanted * STAGGER_SPEED + _pushed
	elif is_swinging():
		wanted *= SWING_SPEED[_swing]
		if _hit_stop > 0.0:
			wanted = Vector3.ZERO
		elif _swing == Swing.STRIKE:
			wanted -= global_basis.z * STEP_IN
	var ease_time := STOP_TIME if wanted == Vector3.ZERO else START_TIME
	velocity = velocity.lerp(wanted, 1.0 - exp(-delta / ease_time))
	if velocity.distance_to(wanted) < 0.05:
		velocity = wanted # the curve alone never quite gets there
	if seated:
		velocity = Vector3.ZERO # the car moves them, and a hit cannot push them out
	else:
		move_and_slide()
		if town:
			global_position.y = town.height_at(global_position)
	var pace := minf(Vector2(velocity.x, velocity.z).length() / speed, 1.0)
	unsteady = lerpf(unsteady, pace, 1.0 - exp(-delta / (UNSTEADY_TIME if pace > unsteady else STEADY_AIM_TIME)))
	model.velocity = velocity
	model.stand_at(lift, lowered)
	model.hold(held)
	model.wear(belongings.outfit())

	var firing := false
	if first_person:
		firing = fire_held if touch_mode else Input.is_action_pressed("shoot") and trigger_free
		if not seated:
			rotation = Vector3(0, look.x, 0)
		model.pitch = look.y
	elif touch_mode:
		# In touch mode every tap also counts as a left click, so ignore "shoot".
		if held_tap.is_finite():
			_tap_spot = held_tap
			_tap_left = TAP_TIME
		else:
			_tap_left -= delta
		firing = stick_firing or held_tap.is_finite() or (_tap_waiting and _tap_left > 0.0)
		if is_committed():
			pass
		elif aim_stick != Vector2.ZERO:
			_aim_along(Vector3(aim_stick.x, 0, aim_stick.y).rotated(Vector3.UP, yaw))
		elif _tap_left > 0.0 and camera:
			_aim_at_screen(_tap_spot, camera)
		elif velocity.length() > 0.5 and not is_swinging():
			aim_at(global_position + velocity)
	else:
		firing = Input.is_action_pressed("shoot")
	firing = firing and not is_occupied()
	if mouse_aim and not first_person and not touch_mode and not is_occupied() and camera and not is_committed():
		var mouse := get_viewport().get_mouse_position()
		var hit: Variant = _under_screen(mouse, camera)
		if hit != null:
			aim_at(hit)

	# The gun stays up a moment after a shot, or a single tap would hardly raise it.
	model.tracking = first_person or not touch_mode
	var aiming := firing or (touch_mode and aim_stick != Vector2.ZERO)
	model.aiming = can_fire and holding_gun and (aiming or sights > 0.0 or _cooldown > -GUN_UP_TIME)

	if is_staggered():
		pass # a reload waits too
	elif is_reloading():
		_reload_left -= delta
		if not is_reloading():
			ammo = gun.magazine_size
	elif Input.is_action_just_pressed("reload") and not is_occupied():
		reload()

	_cooldown -= delta
	if firing and can_fire and not is_staggered() and holding_gun and _cooldown <= 0.0 and not is_reloading():
		_cooldown = gun.fire_interval
		_tap_waiting = false
		shoot()
		ammo -= 1
		if ammo == 0:
			reload()

	model.reload_at(reload_point())
	if held is MeleeWeapon:
		_update_swing(held, firing, delta)
	_update_supply_use(firing, delta)
	_was_firing = firing
	_update_aim_line(firing, delta)


## Shoots once at a spot on the screen, even if the finger is already gone by the
## next physics frame.
func tap(at: Vector2) -> void:
	_tap_spot = at
	_tap_left = TAP_TIME
	_tap_waiting = true


## Takes the backend's stats for every weapon and piece of gear carried, which can arrive mid-run.
func refresh_gun() -> void:
	belongings.refresh_stats()


## Puts a new item of this kind in a slot, in place of what was there. Guns come loaded.
func put_item(slot: int, kind: Item) -> void:
	items[slot] = Belongings.new_item(kind)


## Gives the player a new item of this kind. Returns its place, see Belongings, or
## Belongings.NOWHERE when there is no room.
func take_item(kind: Item) -> Vector3i:
	return belongings.add(Belongings.new_item(kind))


## Moves a thing: see Belongings.move().
func move_item(from: Vector3i, to: Vector3i, turned: bool) -> bool:
	if not belongings.move(from, to, turned):
		return false
	if supply_use.active() and not supply_use.still_held(belongings, hand()):
		cancel_supply_use()
	acted.emit({ "do": "move", "from": [from.x, from.y, from.z], "to": [to.x, to.y, to.z], "turned": turned })
	return true


func treat(part: String, place: Vector3i) -> bool:
	cancel_supply_use()
	if not belongings.treat(body, part, place):
		return false
	acted.emit({ "do": "treat", "part": part, "from": [place.x, place.y, place.z] })
	health_changed.emit(health, max_health)
	return true


## Eats or drinks one accessible supply, using the same rules on the game server.
func consume(target: String, place: Vector3i) -> bool:
	cancel_supply_use()
	if not belongings.consume(condition, target, place):
		return false
	acted.emit({ "do": "consume", "target": target, "from": [place.x, place.y, place.z] })
	return true


## Takes something out of the open container: see Belongings.take().
func take_found(from: Vector3i) -> bool:
	if belongings.take(from) == Belongings.NOWHERE:
		return false
	acted.emit({ "do": "take", "from": [from.x, from.y, from.z] })
	return true


## See Belongings.turn().
func turn_item(place: Vector3i) -> bool:
	if not belongings.turn(place):
		return false
	acted.emit({ "do": "turn", "from": [place.x, place.y, place.z] })
	return true


## Takes over what the game server says the player carries.
func use_belongings(carries: Array, reload_left: float) -> void:
	supply_use.cancel()
	model.supply_at(-1.0)
	belongings.restore(carries)
	_hand = -1
	belongings_replaced.emit()
	_reload_left = reload_left if holding_gun else 0.0


## Takes what is in a hotbar slot in hand. Changing guns breaks off a reload, so the
## magazine of the one put away stays as it was.
func hold(slot: int) -> void:
	if supply_use.active() and not supply_use.still_held(belongings, slot):
		cancel_supply_use()
	if slot != _hand:
		_hand = slot
		acted.emit({ "do": "hold", "slot": slot })
	if items[slot] != held:
		_break_off_swing()
		aim_on = false
	held = items[slot]
	holding_gun = held is Gun
	if held != gun:
		_reload_left = 0.0
	if holding_gun:
		gun = held
		if ammo == 0:
			reload()


## The normal attack button uses the supply in one of the two hand slots.
func start_supply_use() -> bool:
	if not can_fire or not is_alive() or is_occupied() or is_staggered() or sprinting:
		return false
	if not supply_use.begin(belongings, condition, hand()):
		return false
	acted.emit({ "do": "start_supply", "target": supply_use.target })
	model.supply_at(0.0)
	return true


func cancel_supply_use() -> void:
	if supply_use.active():
		supply_use.cancel()
		model.supply_at(-1.0)
		acted.emit({ "do": "cancel_supply" })


func supply_point() -> float:
	return supply_use.progress()


func _update_supply_use(firing: bool, delta: float) -> void:
	if supply_use.active():
		if not supply_use.still_held(belongings, hand()) or is_occupied() or is_staggered() or not is_alive():
			cancel_supply_use()
			return
		supply_use.tick(delta)
		model.supply_at(supply_point())
		if supply_point() >= 1.0:
			if supply_use.complete(belongings, condition, hand()):
				acted.emit({ "do": "finish_supply" })
				health_changed.emit(health, max_health)
				hold(hand())
				model.hold(held)
				belongings_replaced.emit()
			else:
				acted.emit({ "do": "cancel_supply" })
			model.supply_at(-1.0)
	elif held is Consumable and firing and not _was_firing:
		_tap_waiting = false
		start_supply_use()


func hand() -> int:
	return maxi(_hand, 0)


func can_reload() -> bool:
	return holding_gun and not seated and not is_reloading() and ammo < gun.magazine_size


func reload() -> void:
	if can_reload():
		_reload_left = gun.reload_time
		acted.emit({ "do": "reload" })


func is_reloading() -> bool:
	return _reload_left > 0.0


## From 0 to 1.
func reload_progress() -> float:
	return 1.0 - _reload_left / gun.reload_time if is_reloading() else 0.0


## How far the reload is, as PlayerModel.reload_at() takes it.
func reload_point() -> float:
	return clampf(reload_progress(), 0.0, 1.0) if is_reloading() else -1.0


## True while the player wants to look down the sights, and nothing keeps them from it.
## A reload brings the gun down, and it comes up again after.
func is_using_sights() -> bool:
	var wanted := aim_on if touch_mode else Input.is_action_pressed("aim")
	return wanted and first_person and holding_gun and can_fire and not is_occupied() and not is_staggered() and not is_reloading()


## How many times nearer things look now than with the gun down.
func zoom() -> float:
	return lerpf(1.0, gun.zoom(), model.sights_shown())


## Turns the head by this much, seen on the screen: to the right and down. Things that
## look nearer pass no faster.
func turn_head(by: Vector2) -> void:
	if is_alive():
		by /= zoom()
		_turn_look(-by)
		# Pulling against the recoil does its work for it. Otherwise the aim would
		# settle past where the player has brought it.
		_thrown_off = _less(_thrown_off, by)


func _turn_look(by: Vector2) -> void:
	look = Vector2(wrapf(look.x + by.x, -PI, PI), clampf(look.y + by.y, -MOST_PITCH, MOST_PITCH))


## `from` with as much of `by` taken off as goes against it, and no more than there is.
static func _less(from: Vector2, by: Vector2) -> Vector2:
	return Vector2(from.x - clampf(by.x, minf(from.x, 0.0), maxf(from.x, 0.0)), from.y - clampf(by.y, minf(from.y, 0.0), maxf(from.y, 0.0)))


## Throws the aim off after a shot, and brings it back.
func _update_recoil(delta: float) -> void:
	if not is_alive() or seated or not first_person:
		_jump = Vector2.ZERO
		_thrown_off = Vector2.ZERO
	elif _jump != Vector2.ZERO:
		var before := look
		_turn_look(_jump.limit_length(_jump_speed * delta))
		_thrown_off += Vector2(angle_difference(before.x, look.x), look.y - before.y)
		_jump = _jump.move_toward(Vector2.ZERO, _jump_speed * delta)
	elif _thrown_off != Vector2.ZERO:
		var left := _thrown_off * exp(-delta / RECOIL_BACK_TIME)
		if left.length() < 0.0001:
			left = Vector2.ZERO
		_turn_look(left - _thrown_off)
		_thrown_off = left


## How far the gun can drift now behind the sights, in radians. Walking and lost arms do to
## it what they do to accuracy without the sights.
func max_sway() -> float:
	return deg_to_rad(gun.sway) * lerpf(1.0, MOVING_SWAY, unsteady) / body.keeps("accuracy")


## How far to any side a shot can go now from where the player aims, in radians. Behind the
## sights it goes right where they point.
func max_stray() -> float:
	return gun.max_stray(body.keeps("accuracy"), unsteady) * (1.0 - sights)


func aim_at(point: Vector3) -> void:
	point.y = global_position.y
	if point.distance_to(global_position) > 0.1:
		look_at(point)


## The point under a spot on the screen, at the height shots fly. Null when none is.
func _under_screen(at: Vector2, camera: Camera3D) -> Variant:
	var plane := Plane(Vector3.UP, global_position.y + MUZZLE_HEIGHT)
	# Camera3D.project_ray_normal() forgets that CameraRig slides the picture
	# sideways, and would aim from the middle of the screen. The projection knows.
	var across := at / camera.get_viewport().get_visible_rect().size * 2.0 - Vector2.ONE
	var ahead := camera.get_camera_projection().inverse() * Vector4(across.x, -across.y, 0.0, 1.0)
	var way := camera.global_basis * (Vector3(ahead.x, ahead.y, ahead.z) / ahead.w)
	return plane.intersects_ray(camera.global_position, way.normalized())


## Aims at the zombie under a finger, or else the way the finger is.
func _aim_at_screen(at: Vector2, camera: Camera3D) -> void:
	var best := TAP_RADIUS
	var tapped: Zombie = null
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		var middle := zombie.global_position + Vector3.UP
		if not zombie.visible or camera.is_position_behind(middle):
			continue
		var distance := camera.unproject_position(middle).distance_to(at)
		if distance < best:
			best = distance
			tapped = zombie
	if tapped:
		aim_at(tapped.global_position)
		return
	var hit: Variant = _under_screen(at, camera)
	if hit != null:
		var direction: Vector3 = hit - global_position
		direction.y = 0.0
		if direction.length() > 0.1:
			_aim_along(direction)


## Thumbs are imprecise, so snap to the zombie nearest the aimed direction.
func _aim_along(direction: Vector3) -> void:
	var best := deg_to_rad(AIM_ASSIST_DEGREES)
	var point := global_position + direction
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		if not zombie.visible:
			continue # hidden in a dark building
		var toward := zombie.global_position - global_position
		toward.y = 0.0
		var angle := direction.angle_to(toward)
		if angle < best:
			best = angle
			point = zombie.global_position
	aim_at(point)


func shoot() -> void:
	var from := global_position + Vector3.UP * (eyes_over(lift, lowered) if first_person else MUZZLE_HEIGHT)
	var to := _looked_to(from) if first_person else _aimed_to(from)
	var astray := Gun.stray(max_stray())
	if first_person:
		# Turned about the line of sight, or looking up or down would narrow the circle.
		var ahead := (to - from).normalized()
		var right := ahead.cross(Vector3.UP).normalized()
		to = from + (to - from).rotated(right, astray.y).rotated(right.cross(ahead), astray.x)
		if to.y < 0.0:
			to = from.lerp(to, from.y / (from.y - to.y)) # the ground has no collider
	else:
		# From above, up or down would not show.
		to = from + (to - from).rotated(Vector3.UP, astray.x)
	var query := PhysicsRayQueryParameters3D.create(from, to, EYES_HIT_MASK if first_person else HIT_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var zombie: Zombie = null
	var way := from.direction_to(to)
	if hit:
		to = hit.position
		zombie = hit.collider as Zombie
	var in_head := Vector3.INF
	if first_person:
		# A head can stick out of the body that shots are tested against.
		for other: Zombie in get_tree().get_nodes_in_group("zombies"):
			var spot := other.head_hit(from, to + way * Zombie.RADIUS * 2.0 if other == zombie else to)
			if spot.is_finite() and (not in_head.is_finite() or from.distance_to(spot) < from.distance_to(in_head)):
				in_head = spot
				zombie = other
	elif zombie:
		in_head = zombie.head_hit(from, _strays_up_to(from, way, zombie))
	if zombie:
		to = in_head if in_head.is_finite() else zombie.hit_spot(to)
		zombie.take_damage(gun.damage_to(in_head.is_finite()), way * gun.knockback(), to, self)
		if Blood.current:
			Blood.current.shot(to, way, gun.splash(in_head.is_finite()))
	# The shot is tested from the body, so it cannot start inside a wall, but drawn from the barrel.
	var muzzle := model.muzzle() if first_person else from.move_toward(to, gun.muzzle_reach())
	muzzle_flash.flash(muzzle, from.direction_to(to), gun.power, EYES_FLASH if first_person else 1.0)
	_trails[_next_trail].fly(muzzle, to, gun.power)
	_next_trail = (_next_trail + 1) % TRAIL_COUNT
	_make_noise(gun.hearing_range)
	model.fired(gun.vertical_recoil)
	if first_person:
		# Through the sights it jumps as far on the screen, as looking around does.
		_jump += gun.recoil() / zoom()
		_jump_speed = _jump.length() / RECOIL_TIME
	fired.emit(gun, to, zombie, in_head.is_finite())


## Where a level shot at a zombie really goes: at the top of its chest, and up or down from
## there by as much as the gun strays. It hits the body even if that is over the head,
## because a miss like that could not be seen from above.
func _strays_up_to(from: Vector3, way: Vector3, zombie: Zombie) -> Vector3:
	var head := zombie.model.head()
	var away := Vector2(head.x - from.x, head.z - from.z).length()
	var flat := Vector3(way.x, 0.0, way.z).normalized()
	var there := from + flat * away
	there.y = head.y - BELOW_HEAD + away * tan(Gun.stray(max_stray()).y)
	return there + from.direction_to(there) * Zombie.RADIUS


## The same for someone looking through the player's eyes: where the crosshair points,
## or a zombie right beside it for thumbs, which are imprecise. Behind the sights there is
## no such help, as shots go exactly where those point.
func _looked_to(from: Vector3) -> Vector3:
	var way := Basis.from_euler(Vector3(look.y, look.x, 0.0)) * Basis.from_euler(Vector3(sway.y, sway.x, 0.0)) * Vector3.FORWARD
	var to := from + way * RANGE
	if not touch_mode or sights >= 1.0:
		return to
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to, EYES_HIT_MASK)
	var ahead := space.intersect_ray(query)
	if ahead and ahead.collider is Zombie:
		return to
	var best := deg_to_rad(EYES_ASSIST_DEGREES) / zoom() * (1.0 - sights)
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		# The nearest part of its body to where the shot would pass.
		var feet := zombie.global_position
		var away := Vector2(feet.x - from.x, feet.z - from.z).length()
		if away > RANGE:
			continue
		var spot := feet
		spot.y += clampf(from.y + away * tan(look.y) - feet.y, 0.3, Zombie.LOW_BACK if zombie.kind == Zombie.Kind.CRAWLER else MUZZLE_HEIGHT)
		var off := way.angle_to(spot - from) - atan2(Zombie.RADIUS, away)
		if off >= best:
			continue
		query.to = spot
		var between := space.intersect_ray(query)
		if between and between.collider == zombie:
			best = off
			to = from + from.direction_to(spot) * RANGE
	return to


## Zombies this close, in meters, come to look.
func _make_noise(hearing_range: float) -> void:
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		zombie.hear(global_position, hearing_range)


## Where a shot from there flies to if nothing is in the way and it does not stray.
func _aimed_to(from: Vector3) -> Vector3:
	var uphill := _zombie_on_stairs()
	if uphill:
		return from + (uphill.global_position + Vector3.UP * MUZZLE_HEIGHT - from).normalized() * RANGE
	return from - global_basis.z * RANGE


## Shows where the gun points while the aim stick is pushed, but not far enough to fire.
func _update_aim_line(firing: bool, delta: float) -> void:
	if firing or first_person or not touch_mode or aim_stick == Vector2.ZERO or not holding_gun or not can_fire:
		_aim_line.hide()
		return
	var from := global_position + Vector3.UP * MUZZLE_HEIGHT
	var to := from + _aim_line.turn_to(_aimed_to(from) - from, delta)
	var query := PhysicsRayQueryParameters3D.create(from, to, HIT_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	while hit and hit.collider is Zombie and not hit.collider.visible:
		# Stopping there would give away a zombie hidden in a dark building.
		query.exclude += [hit.rid]
		hit = get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		to = hit.position
	_aim_line.point(from.move_toward(to, gun.muzzle_reach()), to)


## Winds up, strikes and recovers, one swing at a time. Holding the button down
## swings again after each recovery.
func _update_swing(weapon: MeleeWeapon, firing: bool, delta: float) -> void:
	_swing_asked = SWING_BUFFER if firing and not _was_firing else _swing_asked - delta
	if not is_swinging():
		if (firing or _swing_asked > 0.0) and can_fire and not is_staggered() and _cooldown <= 0.0 and not is_tired():
			_tap_waiting = false
			_swing_asked = 0.0
			_has_struck = false
			condition.use_energy(weapon.energy_cost())
			acted.emit({ "do": "swing" })
			_swing = Swing.WINDUP
			_swing_time = 0.0
			model.swing_at(0.0)
		return
	if _hit_stop > 0.0:
		_hit_stop -= delta
		model.swing_at(swing_point())
		return
	_swing_time += delta
	if _swing_time >= _swing_part(weapon):
		_swing_time -= _swing_part(weapon)
		if _swing == Swing.RECOVERY:
			_end_swing()
			return
		_swing = (_swing + 1) as Swing
	if _swing == Swing.STRIKE and not _has_struck and _swing_time >= _swing_part(weapon) * CONTACT:
		_has_struck = true
		if strike(weapon) > 0:
			_hit_stop = HIT_STOP
			if Blood.current:
				Blood.current.hold(HIT_STOP)
	model.swing_at(swing_point())


## Seconds the current part of the swing takes. At half the speed it takes twice as long.
func _swing_part(weapon: MeleeWeapon) -> float:
	var seconds := weapon.recovery_time()
	match _swing:
		Swing.WINDUP: seconds = weapon.windup_time()
		Swing.STRIKE: seconds = weapon.strike_time()
	return seconds / body.keeps("swing_speed")


## Hits the zombies in front of the player, the most squarely faced first.
## Returns how many. Nothing solid may stand between.
func strike(weapon: MeleeWeapon) -> int:
	var found := []
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		var toward := zombie.global_position - global_position
		var climb := absf(toward.y)
		toward.y = 0.0
		if climb > SWING_CLIMB or toward.length() - Zombie.RADIUS > weapon.reach():
			continue
		var angle := (-global_basis.z).angle_to(toward)
		if angle > deg_to_rad(SWING_ARC):
			continue
		var chest := Vector3.UP * MUZZLE_HEIGHT
		var query := PhysicsRayQueryParameters3D.create(global_position + chest, zombie.global_position + chest, BLOW_MASK)
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			found.append([angle, zombie])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	found.resize(mini(found.size(), weapon.targets()))
	var hits: Array[Array] = []
	for hit: Array in found:
		var zombie: Zombie = hit[1]
		var away := zombie.global_position - global_position
		away.y = 0.0
		# The swing comes round from the right, so it carries them a little to the left.
		away = (away.normalized() - global_basis.x * 0.35).normalized()
		var at := zombie.hit_spot(zombie.global_position + Vector3.UP * MUZZLE_HEIGHT - away * Zombie.RADIUS * 0.5)
		zombie.take_damage(weapon.damage * body.keeps("melee_damage"), away * weapon.knockback(), at, self)
		zombie.stagger(weapon.stagger_time(), away * weapon.push())
		if Blood.current:
			Blood.current.struck(at, away, -global_basis.x, weapon)
		hits.append([zombie, at])
	# A swing through the air is silent.
	if not found.is_empty():
		_make_noise(weapon.hearing_range)
		struck.emit(weapon, hits)
	return found.size()


func is_swinging() -> bool:
	return _swing != Swing.NONE


## How far the swing is, as PlayerModel.swing_at() takes it.
func swing_point() -> float:
	return _swing - 1 + _swing_time / _swing_part(held as MeleeWeapon) if is_swinging() else -1.0


## True once a swing can no longer be turned.
func is_committed() -> bool:
	return _swing > Swing.WINDUP


func _end_swing() -> void:
	_swing = Swing.NONE
	_hit_stop = 0.0
	model.swing_at(-1.0)


## Changing what is in hand drops the swing, but not the wait for it to be over,
## so it is no way around the recovery.
func _break_off_swing() -> void:
	if is_swinging():
		var weapon: MeleeWeapon = held
		_cooldown = maxf(_cooldown, weapon.recovery_time() / body.keeps("swing_speed"))
		_end_swing()
	_swing_asked = 0.0


## Shots fly level, which would miss a zombie higher or lower on the stairs.
## This finds one the player is facing, to tilt the shot at. Null when none is.
func _zombie_on_stairs() -> Zombie:
	var best: Zombie = null
	for zombie: Zombie in get_tree().get_nodes_in_group("zombies"):
		var toward := zombie.global_position - global_position
		var climb := absf(toward.y)
		toward.y = 0.0
		if climb < 0.3 or not zombie.visible or toward.length() > STAIRS_REACH:
			continue
		# How far the aimed line passes from the middle of the zombie.
		var ahead := toward.dot(-global_basis.z)
		if ahead > 0.0 and (toward + global_basis.z * ahead).length() < 0.6 \
				and (best == null or ahead < (best.global_position - global_position).length()):
			best = zombie
	return best


func is_alive() -> bool:
	return health > 0.0


## A hit lands on a part of the body by chance, or on the one given.
func take_damage(amount: float, part := "") -> void:
	if health <= 0.0 or AdminMenu.invincible:
		return
	if part.is_empty():
		part = body.pick_part()
	cancel_supply_use()
	body.hurt(part, amount * (1.0 - belongings.protection() / 100.0))
	_feel_hurt()


## Takes over the health of each part from the game server.
func use_health(left: Dictionary) -> void:
	if not is_alive() or left == body.left:
		return
	for each: String in left:
		if body.left.has(each):
			if left[each] < body.left[each]:
				cancel_supply_use()
			body.left[each] = left[each]
	_feel_hurt()


func _feel_hurt() -> void:
	health_changed.emit(health, max_health)
	if health == 0.0:
		cancel_supply_use()
		set_physics_process(false)
		_end_swing()
		muzzle_flash.hide()
		_aim_line.hide()
		if seated:
			falls_out.emit()
		var way := _way_to_fall()
		model.die(way.x, way.y)
		died.emit()


## Knocks the player off balance for some seconds, pushed back at first at the speed
## `push`. It breaks off a swing, and until it ends the player can neither attack,
## reload nor sprint.
func stagger(seconds: float, push: Vector3) -> void:
	# Every hit shows, also one that kills or comes too soon to stagger again.
	was_hit.emit(push)
	if Blood.current and not seated:
		Blood.current.wounded(global_position, push)
	if health <= 0.0 or seated or seconds <= 0.0 or is_staggered() or _steady_left > 0.0:
		return
	cancel_supply_use()
	_stagger_left = seconds
	_pushed = push
	_break_off_swing()
	model.stagger(seconds, push)


## True while the player can neither walk nor attack nor reload, because of what they do.
func is_occupied() -> bool:
	return busy or seated


func is_staggered() -> bool:
	return _stagger_left > 0.0


func _update_stagger(delta: float) -> void:
	_steady_left -= delta
	if not is_staggered():
		return
	_stagger_left -= delta
	_pushed *= exp(-PUSH_FADE * delta)
	if not is_staggered():
		_steady_left = STEADY_TIME


## Finds room for the body to lie: the way the hips face if it fits there, or else the
## nearest way round that does. Returns the turn from straight ahead and the
## slope of the ground that way, both in radians.
func _way_to_fall() -> Vector2:
	var best := Vector2.ZERO
	var most_room := -1.0
	for degrees: float in [0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180]:
		var ahead := (-model.global_basis.z).normalized().rotated(Vector3.UP, deg_to_rad(degrees))
		var front := _room_along(ahead, BODY_AHEAD)
		var back := _room_along(-ahead, BODY_BEHIND)
		var room := front + back
		if room > most_room + 0.01:
			most_room = room
			var climb := _ground_along(ahead, front).y - _ground_along(-ahead, back).y
			best = Vector2(deg_to_rad(degrees), atan2(climb, maxf(room, 0.1)))
	return best


## How far a body can lie that way before something solid, measured for both shoulders.
func _room_along(way: Vector3, reach: float) -> float:
	var room := reach
	for side: float in [-0.33, 0.33]:
		var from := global_position + way.cross(Vector3.UP) * side
		var to := _ground_along(way, reach) + way.cross(Vector3.UP) * side
		var query := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.5, to + Vector3.UP * 0.5, FALL_MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit:
			var offset: Vector3 = hit.position - from
			offset.y = 0.0
			room = minf(room, offset.length())
	return room


## The ground `reach` meters along, followed in short steps so that it stays on
## the same stairs or floor.
func _ground_along(way: Vector3, reach: float) -> Vector3:
	var at := global_position
	for i in 5:
		at += way * reach / 5.0
		if town:
			at.y = town.height_at(at)
	return at


## See Condition.use().
func use_vitals(rules: Dictionary, saved: Dictionary) -> void:
	condition.use(rules, saved)


## The current values, as the backend keeps them.
func vitals() -> Dictionary:
	return condition.values()


## How high the eyes are above the ground.
static func eyes_over(feet: float, down: float) -> float:
	return EYE_HEIGHT - CROUCH_DROP * down + feet


func is_in_air() -> bool:
	return lift > 0.0 or _lift_speed > 0.0


func can_jump() -> bool:
	return is_alive() and not is_in_air() and not is_occupied() and not is_staggered()


func jump() -> void:
	if can_jump():
		_lift_speed = FALL * JUMP_TIME / 2.0


## Crouches, or stands up again.
func toggle_crouch() -> void:
	if is_alive() and not is_occupied():
		crouching = not crouching


## Moves the body up and down: jumping, landing and crouching.
func _update_stance(delta: float) -> void:
	# just_pressed() is only true in one step, so a held key does not go on jumping.
	if Input.is_action_just_pressed("jump"):
		jump()
	if Input.is_action_just_pressed("crouch"):
		toggle_crouch()
	if seated:
		crouching = false
		lift = 0.0
		_lift_speed = 0.0
	_since_landing += delta
	if is_in_air():
		lift += _lift_speed * delta - FALL * delta * delta / 2.0
		_lift_speed -= FALL * delta
		if lift <= 0.0:
			lift = 0.0
			_lift_speed = 0.0
			_since_landing = 0.0
	# The legs stretch for a jump, and the crouch goes on after it.
	_crouch = move_toward(_crouch, float(crouching and not is_in_air()), delta / CROUCH_TIME)
	var landing := smoothstep(0.0, LANDING_DOWN, _since_landing) * (1.0 - smoothstep(LANDING_DOWN, LANDING_DOWN + LANDING_UP, _since_landing))
	lowered = maxf(smoothstep(0.0, 1.0, _crouch), landing * LANDING_BEND)


func _update_sprint(moving: bool, delta: float) -> void:
	var asked := sprint_held if touch_mode else Input.is_action_pressed("sprint")
	if asked and moving and condition.can_sprint():
		crouching = false # sprinting gets up
	sprinting = asked and moving and condition.can_sprint() and not is_swinging() and not is_staggered() and not is_using_sights() and not supply_use.active()
	condition.pass_time(delta, sprinting, is_swinging())


## True from running out of energy until enough is back to sprint again.
func is_tired() -> bool:
	return condition.tired
