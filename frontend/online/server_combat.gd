class_name ServerCombat
extends Node
## The zombies of a game on its server: tells each phone about those near its player,
## and checks what the players' attacks hit. See GameServer.
##
## A phone shows zombies a moment late, and its player hits what they see. So the phone
## says what was hit, and this checks that it can have been: that the weapon can do it
## that often and that far, that no wall is between, and that the zombie was about there.

## Zombies this near a player are shown to them, in meters, ...
const SHOW := 60.0
## ... until they are this far.
const FORGET := 72.0
## No more than this many, so a phone keeps up. The nearest come first.
const MOST_SHOWN := 50
## One that does nothing new is only told about this often, in seconds.
const REMIND := 0.5
## How far a zombie can have come since the phone saw it where it was hit, in meters.
const LATE := 3.0
## Seconds that messages may take before it can also have come further than that.
const SOON := 0.3
## A phone that this many bytes still wait for gets no news of what moved. It would only
## be old by the time it came, and hold up what matters.
const TOO_MUCH := 1 << 14
## How much higher or lower its head can be than here, where it only stands about.
const NODS := 0.7
## An attack counts for this share of the time it takes, and what they have not used can
## be saved up, to this many seconds. Messages do not come evenly.
const EARLY := 0.8
const SAVED_UP := 1.5
## See Player.WALL_MASK. A hill stops a shot too.
const WALL_MASK := 0b1 | MapChunk.LAND_LAYER
## See Player.BLOW_MASK.
const BLOW_MASK := Player.BLOW_MASK

var horde := Horde.new()
var server: GameServer
## Zombies by the number phones know them by.
var _zombies := {}
var _next_id := 1
var _since_frozen := 0.0


func _init(whose: GameServer) -> void:
	server = whose
	name = "Combat"
	var place := Node3D.new()
	place.name = "Zombies"
	add_child(place)
	horde.place = place
	horde.town = server.town
	horde.has_screen = false
	horde.zombie_group = "served_zombies"
	horde.corpse_group = "served_corpses"
	# Phones may draw the player far to one side.
	horde.view_shift = 6.0
	horde.spawned.connect(_number)
	horde.body_rose.connect(func(at: Vector3) -> void:
		server.tell_all(Wire.json(Wire.FromServer.RISEN, { "at": Wire.list(at) })))
	add_child(horde)


func begin(run_seed: int) -> void:
	horde.run_seed = run_seed
	horde.begin()


## The backend's stats can arrive once the game is under way.
func refresh_stats() -> void:
	get_tree().call_group(horde.zombie_group, "refresh_type")


## Stops the zombies while everyone has a menu open.
func pause(paused: bool) -> void:
	horde.place.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT


## Someone new in the game. If nobody was near, nothing may stand right beside them.
func welcome(who: StandIn) -> void:
	var others := horde.survivors.any(func(one: Survivor) -> bool:
		return one.is_alive() and one.global_position.distance_to(who.global_position) < Horde.MIN_SPAWN_DISTANCE)
	horde.survivors.append(who)
	if not others:
		for zombie: Zombie in horde.zombies():
			if zombie.global_position.distance_to(who.global_position) < Horde.MIN_INDOOR_DISTANCE:
				zombie.queue_free()
	horde.populate_all()


func _number(zombie: Zombie) -> void:
	var id := _next_id
	_next_id = _next_id % 65535 + 1
	_zombies[id] = zombie
	zombie.killed.connect(func(push: Vector3, at: Vector3) -> void:
		_zombies.erase(id)
		var died := Wire.json(Wire.FromServer.DIED, { "id": id, "push": Wire.list(push), "at": Wire.list(at) })
		for guest in server.guests:
			if guest.zombies.erase(id):
				guest.send(died))


func _physics_process(delta: float) -> void:
	_since_frozen -= delta
	if _since_frozen <= 0.0:
		_since_frozen = 0.1
		for zombie: Zombie in horde.zombies():
			zombie.frozen = not server.town.is_built(zombie.global_position)


## Tells everyone about the zombies near whoever they are looking at.
func tell(time: int) -> void:
	for id: int in _zombies.keys():
		if not is_instance_valid(_zombies[id]) or _zombies[id].is_queued_for_deletion():
			_zombies.erase(id)
	var states := {}
	for guest in server.guests:
		if guest.seen_from().is_finite() and guest.socket.get_current_outbound_buffered_amount() < TOO_MUCH:
			_tell(guest, time, states)


func _tell(guest: GameServer.Guest, time: int, states: Dictionary) -> void:
	var here := guest.seen_from()
	var near := []
	for id: int in _zombies:
		var away: float = _zombies[id].global_position.distance_to(here)
		if away < (FORGET if guest.zombies.has(id) else SHOW):
			near.append([away, id])
	if near.size() > MOST_SHOWN:
		near.sort()
		near.resize(MOST_SHOWN)
	var shown := {}
	for one: Array in near:
		shown[one[1]] = true
	for id: int in guest.zombies.keys():
		if not shown.has(id):
			guest.zombies.erase(id)
			guest.send(Wire.json(Wire.FromServer.GONE, { "id": id }))
	var out := Wire.start(Wire.FromServer.ZOMBIES)
	out.put_u32(time)
	for id: int in shown:
		if not guest.zombies.has(id):
			guest.zombies[id] = [PackedByteArray(), 0]
			guest.send(_introduce(id))
		if not states.has(id):
			var packed := StreamPeerBuffer.new()
			packed.big_endian = out.big_endian
			Wire.put_zombie(packed, _zombies[id])
			states[id] = packed.data_array
		var last: Array = guest.zombies[id]
		if states[id] != last[0] and not _only_sways(states[id], last[0]) or time - last[1] >= REMIND * 1000.0:
			guest.zombies[id] = [states[id], time]
			out.put_u16(id)
			out.put_data(states[id])
	# Also when it says nothing, so that the phone knows that it still has a connection.
	guest.send(out.data_array)


## True when nothing but the way it faces is different, which is no hurry for one that
## just stands about.
func _only_sways(now: PackedByteArray, before: PackedByteArray) -> bool:
	return not before.is_empty() and now[14] & 15 == Zombie.Act.IDLE \
			and now.slice(0, 12) == before.slice(0, 12) and now.slice(14) == before.slice(14)


func _introduce(id: int) -> PackedByteArray:
	var zombie: Zombie = _zombies[id]
	return Wire.json(Wire.FromServer.ZOMBIE, {
		"id": id, "at": Wire.list(zombie.global_position), "kind": zombie.kind, "walk": zombie.walk, "outfit": zombie.outfit,
		"pace": zombie.pace, "luck": zombie.run_luck, "turn": zombie.global_rotation.y, "health": zombie.health,
		# Only one still getting up plays that clip.
		"rises": zombie.rises_with if zombie.state == Zombie.State.RISING else "" })


## A guest says that they shot.
func shot(guest: GameServer.Guest, sent: Dictionary) -> void:
	var to := Wire.place(sent.get("to"))
	if not to.is_finite() or not _may_attack(guest):
		return
	var gun := guest.me.fire(sent)
	if gun == null:
		return
	guest.attack_time -= gun.fire_interval * EARLY
	var here := guest.body.global_position
	var zombie := _hit(guest, sent, Player.RANGE, WALL_MASK)
	var in_head := zombie != null and _can_be_head(zombie, sent)
	server.tell_others(guest, Wire.json(Wire.FromServer.SHOTS, {
		"id": guest.id, "to": Wire.list(to), "power": gun.power, "reach": gun.muzzle_reach(), "hit": zombie != null, "head": in_head }))
	if zombie:
		var at := Wire.place(sent.at)
		zombie.take_damage(gun.damage_to(in_head), _chest(here).direction_to(at) * gun.knockback(), at, guest.body)
	make_noise(here, gun.hearing_range)


## A guest says that a swing hit something.
func blow(guest: GameServer.Guest, sent: Dictionary) -> void:
	if not sent.get("hits") is Array or not _may_attack(guest):
		return
	var weapon := guest.me.land_blow(sent)
	if weapon == null:
		return
	guest.attack_time -= (weapon.windup_time() + weapon.strike_time() + weapon.recovery_time()) * EARLY
	# Hurt arms hit less hard.
	var keeps := guest.me.condition.body.keeps("melee_damage")
	var here := guest.body.global_position
	var hits := []
	for hit: Variant in sent.hits.slice(0, weapon.targets()):
		var zombie := _hit(guest, hit, weapon.reach() + Zombie.RADIUS, BLOW_MASK) if hit is Dictionary else null
		if zombie == null or hits.any(func(other: Dictionary) -> bool: return other.zombie == zombie):
			continue
		var at := Wire.place(hit.at)
		var away := at - here
		away.y = 0.0
		away = away.normalized()
		hits.append({ "zombie": zombie, "at": Wire.list(at), "away": Wire.list(away) })
		zombie.take_damage(weapon.damage * keeps, away * weapon.knockback(), at, guest.body)
		zombie.stagger(weapon.stagger_time(), away * weapon.push())
	if hits.is_empty():
		return
	for hit: Dictionary in hits:
		hit.erase("zombie")
	server.tell_others(guest, Wire.json(Wire.FromServer.BLOWS, { "id": guest.id, "weapon": weapon.id, "hits": hits }))
	make_noise(here, weapon.hearing_range)


## The zombie phones know by that number, or null.
func zombie_of(id: int) -> Zombie:
	return _zombies[id] if is_instance_valid(_zombies.get(id)) else null


## The zombie a guest says they hit, if they can have. Else null.
func _hit(guest: GameServer.Guest, sent: Dictionary, reach: float, mask := WALL_MASK) -> Zombie:
	var at := Wire.place(sent.get("at"))
	if not sent.get("zombie") is float or not at.is_finite():
		return null
	var zombie: Variant = _zombies.get(int(sent.zombie))
	if not is_instance_valid(zombie) or zombie.health <= 0.0:
		return null
	var from := _chest(guest.body.global_position)
	var flat := Vector2(at.x - zombie.global_position.x, at.z - zombie.global_position.z)
	if flat.length() > _late(guest, zombie) or Vector2(at.x - from.x, at.z - from.z).length() > reach + GameServer.SLACK:
		return null
	var space := server.get_world_3d().direct_space_state
	# As high as shots fly, since a crawler is hit lower down than that.
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, Vector3(at.x, maxf(at.y, zombie.global_position.y + Player.MUZZLE_HEIGHT), at.z), mask)).is_empty():
		return zombie
	# Or straight from the eyes, as a shot up or down through a window goes.
	var eyes := guest.body.global_position + Vector3.UP * Player.eyes_over(guest.pose.lift, guest.pose.lowered)
	return zombie if space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, at, mask)).is_empty() else null


## How far a zombie can be from where the phone showed it. While the connection stalls, the
## phone goes on with what it last heard, and all it says of that time comes at once later.
func _late(guest: GameServer.Guest, zombie: Zombie) -> float:
	if guest.me == null or guest.me.mercy <= 0.0:
		return LATE
	return LATE + maxf(zombie.speed, zombie.run_speed) * clampf(guest.behind() - SOON, 0.0, GameLink.QUIET)


## Whether a hit can have been in the head, as the phone says. It was already checked that
## the zombie was about there.
func _can_be_head(zombie: Zombie, sent: Dictionary) -> bool:
	return sent.get("head") is bool and sent.head and absf(Wire.place(sent.at).y - zombie.model.head().y) <= NODS


## True if enough time has passed since their last attacks.
func _may_attack(guest: GameServer.Guest) -> bool:
	return guest.is_alive() and guest.car == null and guest.attack_time >= 0.0


func _chest(feet: Vector3) -> Vector3:
	return feet + Vector3.UP * Player.MUZZLE_HEIGHT


func make_noise(at: Vector3, hearing_range: float) -> void:
	for zombie: Zombie in horde.zombies():
		zombie.hear(at, hearing_range)
