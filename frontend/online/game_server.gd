class_name GameServer
extends Node3D
## One game, run on the server without a screen for everyone in it. The backend starts
## a process like this for each game that someone is in (backend/rooms.js), and it ends
## itself when everyone has left.
##
## It knows where the players are, builds the same streets as their phones around all of
## them, and refuses moves that are too fast or go through a wall. It runs the zombies
## (ServerCombat), keeps what every player has and how they are (ServerPlayer), and notices
## when everyone is dead. See docs/multiplayer.md.

## Which game to run. The backend's address is in Backend.VARIABLE.
const GAME_VARIABLE := "DEAD_FRONTIER_GAME"
## The backend waits for this line, followed by the port.
const READY_LINE := "GAME SERVER READY"
const STEPS_PER_SECOND := 30
## Seconds without anyone before the process ends.
const CLOSE_AFTER := 60.0
## The same once the run is over. There is room for only a few games.
const CLOSE_ENDED_AFTER := 5.0
## A phone sends many times a second, so one this quiet is gone or asleep.
const SILENCE := 20.0
## The same before the first word of where they are, as a slow phone first builds its streets.
const LOADING := 90.0
## The run goes on this long for someone alive whose connection was lost.
const COMES_BACK := 30.0
## Our pick, not Mark's. It can be raised: see docs/multiplayer.md for what it costs.
const MAX_PLAYERS := 4
## Meters a second. Sprinting is 8.6, and hits push a little.
const MAX_SPEED := 10.5
## The same for someone who is not sprinting. Walking is 5.4.
const MAX_WALK := 7.5
## Seconds between telling a phone how its player is.
const TELL_CONDITION := 1.0
## A bad connection holds messages up and then delivers them all at once. Seconds of
## moving that may arrive together.
const MOST_AT_ONCE := 5.0
## Corners are cut a little between two messages, so the way may end this far off.
const SLACK := 0.35
const MAX_SLIDES := 4
## Someone who joins begins this far from a friend, in meters, or from a friend's car.
const BESIDE := 1.5
const BESIDE_CAR := 3.0
## A phone may begin this far from where it was told to. After a dropped connection its
## player may have run on for GameLink.QUIET seconds.
const BEGINS_WITHIN := MAX_SPEED * GameLink.QUIET
## What stops a player: walls, water and fences. Zombies do too, but only on the phone,
## where they are seen a moment later.
const SOLID := 0b10001
const MAX_COORDINATE := 1e6

## Someone in the game.
class Guest:
	var id := 0
	var socket := WebSocketPeer.new()
	## Empty until they have said hello.
	var key := ""
	var look := {}
	## Null until they have said where they are.
	var pose: Wire.Pose
	var body: StandIn
	## Null until their phone has said how they are.
	var me: ServerPlayer
	var since_told := 0.0
	## Meters they may still move.
	var allowance := 0.0
	## Where they were told to begin, or INF.
	var begins_at := Vector3.INF
	var silent := 0.0
	## Counts how often they were put back. Moves sent before they knew of it are ignored.
	var put_back := 0
	## Zombies their phone knows of: number -> [what was last said, when].
	var zombies := {}
	## Seconds of attacks they may still make.
	var attack_time := 0.0
	## Who they look at, being dead.
	var watched: Guest
	## The car they sit in.
	var car: Vehicle

	func is_alive() -> bool:
		return body != null and body.alive

	## Where what they see is seen from, or INF.
	func seen_from() -> Vector3:
		if watched and watched.body:
			return watched.body.global_position
		return body.global_position if body else Vector3.INF

	func send(message: PackedByteArray) -> void:
		if socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
			socket.send(message)

var town := Town.new()
var guests: Array[Guest] = []
var port := 0
## True once the streets are being built, and so moves can be checked for walls.
var has_world := false
var combat: ServerCombat
var vehicles: ServerVehicles
## The game everyone goes on to once all are dead: { "next", "same_map" }.
var ended := {}
## What time of day it is, for everyone.
var clock: DayClock

var _game: ServedGame
var _ending := false
## Seconds left for those who were alive when their connection was lost, by key.
var _away := {}
## Everyone who has been in the game, by key, also those who may come back.
var _known := {}
## The backend's rules for health and the bars.
var _rules := {}
var _listener := TCPServer.new()
var _next_id := 1
var _empty_for := 0.0
var _since_sent := 0.0


func _ready() -> void:
	add_child(town)
	combat = ServerCombat.new(self)
	add_child(combat)
	vehicles = ServerVehicles.new(self)
	add_child(vehicles)


## Lets players in, on a free port of this computer only. Returns false when it cannot.
func listen() -> bool:
	if _listener.listen(0, "127.0.0.1") != OK:
		return false
	port = _listener.get_local_port()
	return true


## Starts building streets around the players.
func use_world(map: WorldMap, run_seed: int, loader: MapLoader = null) -> void:
	town.open(map, loader)
	has_world = true
	if clock == null:
		clock = DayClock.new(run_seed)
	combat.begin(run_seed)


## Gets the game from the backend. False when it is gone.
func load_game(id: String) -> bool:
	var game := ServedGame.new()
	add_child(game)
	var stats := ServedStats.new()
	add_child(stats)
	stats.loaded.connect(func() -> void:
		combat.refresh_stats()
		for one: ServerPlayer in _known.values():
			one.belongings.refresh_stats())
	stats.fetch()
	var record := PlayerRecord.new()
	PlayerRecord.be_nobody()
	add_child(record)
	await record.fetch()
	_rules = PlayerRecord.rules()
	if not await game.join(id):
		return false
	_game = game
	clock = DayClock.new(game.run_seed, game.age)
	var map := WorldMap.new(game.lat, game.lon)
	map.begin_run(game.run_seed)
	var loader := MapLoader.new()
	add_child(loader)
	await loader.prepare(id)
	use_world(map, game.run_seed, loader)
	return true


## Moves are checked against walls, which only works in a physics step.
func _physics_process(delta: float) -> void:
	while _listener.is_connection_available():
		_let_in(_listener.take_connection())
	for guest: Guest in guests.duplicate():
		_listen_to(guest, delta)
	_since_sent += delta
	if _since_sent >= 1.0 / Wire.RATE - 0.001:
		_since_sent = 0.0
		_tell_where_everyone_is()
		combat.tell(Time.get_ticks_msec())
		_check_end()
	for key: String in _away.keys():
		_away[key] -= delta
		if _away[key] <= 0.0:
			_away.erase(key)
	_empty_for = _empty_for + delta if guests.is_empty() else 0.0


func is_abandoned() -> bool:
	return _empty_for >= (CLOSE_AFTER if ended.is_empty() else CLOSE_ENDED_AFTER)


func _let_in(stream: StreamPeerTCP) -> void:
	var guest := Guest.new()
	guest.socket.inbound_buffer_size = 1 << 16
	guest.socket.outbound_buffer_size = 1 << 16
	stream.set_no_delay(true)
	if guest.socket.accept_stream(stream) != OK:
		return
	guest.id = _next_id
	_next_id += 1
	guests.append(guest)


func _listen_to(guest: Guest, delta: float) -> void:
	guest.socket.poll()
	var fastest := guest.car.motion.top * ServerVehicles.FASTER if guest.car else MAX_SPEED if _may_sprint(guest) else MAX_WALK
	guest.allowance = minf(guest.allowance + fastest * delta, fastest * MOST_AT_ONCE)
	guest.silent += delta
	guest.attack_time = minf(guest.attack_time + delta, ServerCombat.SAVED_UP)
	if guest.is_alive() and not guest.pose.has(Wire.Pose.PAUSED):
		guest.me.pass_time(delta, guest.pose.has(Wire.Pose.SPRINTING), guest.pose.swing >= 0.0)
		guest.since_told += delta
		if guest.since_told >= TELL_CONDITION:
			_tell_condition(guest)
	while guest.socket.get_available_packet_count() > 0:
		var message := guest.socket.get_packet()
		if not _hear(guest, message):
			return
	if guest.socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		_drop(guest)
	elif guest.silent > (SILENCE if guest.pose else LOADING):
		_drop(guest, 1000)


## Acts on a message. False when the guest had to go because of it.
func _hear(guest: Guest, message: PackedByteArray) -> bool:
	var kind := message[0] if not message.is_empty() and message.size() <= Wire.MAX_BYTES else -1
	if guest.key.is_empty() and kind != Wire.FromPhone.HELLO:
		return _drop(guest, Wire.CLOSE_NONSENSE)
	match kind:
		Wire.FromPhone.HELLO:
			return _greet(guest, Wire.read_json(message))
		Wire.FromPhone.MOVED:
			if message.size() != 2 + Wire.POSE_BYTES:
				return _drop(guest, Wire.CLOSE_NONSENSE)
			var from := StreamPeerBuffer.new()
			from.data_array = message
			from.seek(1)
			var knows := from.get_u8()
			guest.silent = 0.0
			if knows == guest.put_back:
				_move(guest, Wire.get_pose(from))
		Wire.FromPhone.LOOK:
			guest.look = OtherPlayer.clean_look(Wire.read_json(message))
			tell_others(guest, _look_of(guest))
		Wire.FromPhone.SHOT:
			combat.shot(guest, Wire.read_json(message))
		Wire.FromPhone.BLOW:
			combat.blow(guest, Wire.read_json(message))
		Wire.FromPhone.CLEAR:
			combat.horde.clear()
		Wire.FromPhone.TIME:
			var hour: Variant = Wire.read_json(message).get("hour")
			if clock and DayClock.is_hour(hour):
				clock.set_hour(hour)
				tell_others(guest, Wire.json(Wire.FromServer.TIME, { "hour": hour }))
		Wire.FromPhone.CAR:
			vehicles.asked(guest, Wire.read_json(message))
		Wire.FromPhone.RAN_OVER:
			vehicles.ran_over(guest, Wire.read_json(message))
		Wire.FromPhone.START:
			_start(guest, Wire.read_json(message))
		Wire.FromPhone.ACT:
			if guest.me:
				guest.me.act(Wire.read_json(message))
		Wire.FromPhone.GIVE:
			if guest.is_alive():
				var id := str(Wire.read_json(message).get("id"))
				var place := guest.me.give(id)
				guest.send(Wire.json(Wire.FromServer.GIVEN, { "id": id, "place": [place.x, place.y, place.z] }))
		_:
			return _drop(guest, Wire.CLOSE_NONSENSE)
	return true


func _greet(guest: Guest, hello: Dictionary) -> bool:
	var key: Variant = hello.get("key")
	if not guest.key.is_empty() or not key is String or key.length() < 16:
		return _drop(guest, Wire.CLOSE_NONSENSE)
	if hello.get("build") != Wire.build():
		# Says whether others are here, as then it matters that they cannot meet.
		var others := guests.any(func(other: Guest) -> bool: return not other.key.is_empty())
		_drop(guest, Wire.CLOSE_OTHER_BUILD, "others" if others else "")
		if not others:
			# This process may be the old one. The next will be of the build now live.
			_empty_for = CLOSE_AFTER
		return false
	for other: Guest in guests.duplicate():
		if other.key == key:
			_drop(other, Wire.CLOSE_REPLACED)
	if guests.filter(func(other: Guest) -> bool: return not other.key.is_empty()).size() >= MAX_PLAYERS:
		return _drop(guest, Wire.CLOSE_FULL)
	guest.key = key
	guest.silent = 0.0
	_away.erase(key)
	guest.look = OtherPlayer.clean_look(hello.get("look"))
	guest.begins_at = _place_for(guest)
	var welcome := { "id": guest.id, "risen": combat.horde.risen_at.map(Wire.list), "friends": guests.any(func(other: Guest) -> bool: return other != guest and not other.key.is_empty()) }
	if clock:
		welcome.hour = clock.hour()
	if guest.begins_at.is_finite():
		welcome.at = Wire.list(guest.begins_at)
	guest.send(Wire.json(Wire.FromServer.WELCOME, welcome))
	for other in guests:
		if other != guest and not other.key.is_empty():
			guest.send(_look_of(other))
	tell_others(guest, _look_of(guest, true))
	vehicles.introduce(guest)
	if not ended.is_empty():
		guest.send(Wire.json(Wire.FromServer.OVER, ended))
	return true


## Where someone begins: where they were before, or beside a friend. INF for the first one
## in, who begins where the game does.
func _place_for(guest: Guest) -> Vector3:
	if _known.has(guest.key) and _known[guest.key].at.is_finite():
		return _known[guest.key].at
	for other in guests:
		if other != guest and other.is_alive():
			return _beside(other)
	return Vector3.INF


func _beside(friend: Guest) -> Vector3:
	var away := BESIDE_CAR if friend.car else BESIDE
	var from := friend.pose.at
	for i in 8:
		var to := from + Vector3(away, 0.0, 0.0).rotated(Vector3.UP, i * TAU / 8.0)
		if _is_clear(friend.body, from, to):
			return to
	return from


## True when nothing solid is on the straight way there.
func _is_clear(body: StandIn, from: Vector3, to: Vector3) -> bool:
	if not has_world or not town.is_built(from) or not town.is_built(to):
		return false
	return not body.test_move(Transform3D(Basis.IDENTITY, from), to - from)


## Someone's phone says how they are. That counts only the first time: after a dropped
## connection it hears how this server has them.
func _start(guest: Guest, told: Dictionary) -> void:
	if guest.me:
		return
	var is_back := _known.has(guest.key)
	guest.me = _known[guest.key] if is_back else ServerPlayer.new()
	_known[guest.key] = guest.me
	guest.me.hurt.connect(_on_hurt.bind(guest))
	guest.me.condition_changed.connect(_tell_condition.bind(guest))
	guest.me.refused.connect(_tell_carried.bind(guest))
	if is_back:
		_tell_condition(guest)
		guest.me.refuse()
	else:
		guest.me.adopt(_rules, told)


func _on_hurt(guest: Guest) -> void:
	guest.send(Wire.json(Wire.FromServer.HURT, { "health": guest.me.condition.body.left }))
	if not guest.me.condition.is_alive():
		_die(guest)


func _die(guest: Guest) -> void:
	guest.me.condition.body.share_out(0.0)
	guest.body.alive = false
	# Their phone says nothing more that counts.
	guest.pose.flags |= Wire.Pose.DEAD


func _tell_condition(guest: Guest) -> void:
	guest.since_told = 0.0
	var told := guest.me.condition.values()
	told.tired = guest.me.condition.tired
	guest.send(Wire.json(Wire.FromServer.CONDITION, told))


func _tell_carried(guest: Guest) -> void:
	guest.send(Wire.json(Wire.FromServer.CARRIED, guest.me.carried()))


func _may_sprint(guest: Guest) -> bool:
	return guest.pose == null or guest.me == null or (guest.pose.has(Wire.Pose.SPRINTING) and guest.me.may_sprint())


## Lets someone be where their phone says, if they can have got there. The first place
## is taken as it is if this server did not tell them where to begin.
func _move(guest: Guest, pose: Wire.Pose) -> void:
	if not pose.at.is_finite() or pose.at.abs()[pose.at.abs().max_axis_index()] > MAX_COORDINATE:
		_put_back(guest)
		return
	if guest.me == null:
		return
	if pose.has(Wire.Pose.SEATED) != (guest.car != null):
		return # sent before they knew that they got in or out
	if guest.pose == null:
		if guest.begins_at.is_finite() and pose.at.distance_to(guest.begins_at) > BEGINS_WITHIN:
			_put_back(guest)
			return
		guest.pose = pose
		guest.me.at = pose.at
		guest.body = _new_body(guest, pose.at)
		if pose.has(Wire.Pose.DEAD) or not guest.me.condition.is_alive():
			_die(guest)
		_follow_everyone()
		combat.welcome(guest.body)
		return
	if not guest.body.alive:
		return # the dead stay dead, and where they are
	var way := pose.at - guest.pose.at
	var length := Vector2(way.x, way.z).length()
	if length > guest.allowance or not _can_walk(guest, pose.at):
		_put_back(guest)
		return
	guest.allowance -= length
	guest.pose = pose
	guest.me.at = pose.at
	guest.body.global_position = pose.at
	if pose.has(Wire.Pose.DEAD):
		_die(guest)
	if guest.car:
		vehicles.carry(guest.car, pose)


## True when nothing solid is on the way. Streets that are not built yet have no walls.
func _can_walk(guest: Guest, to: Vector3) -> bool:
	var from := guest.pose.at
	if not has_world or not town.is_built(from) or not town.is_built(to):
		return true
	var body := guest.body
	body.global_position = from
	# Level, as the height comes from the stairs and not from what is solid.
	var left := Vector3(to.x - from.x, 0.0, to.z - from.z)
	for i in MAX_SLIDES:
		if left.length_squared() < 0.0001:
			break
		var hit := body.move_and_collide(left)
		if hit == null:
			break
		left = hit.get_remainder().slide(hit.get_normal())
		left.y = 0.0
	return Vector2(body.global_position.x - to.x, body.global_position.z - to.z).length() <= SLACK


func _put_back(guest: Guest) -> void:
	guest.put_back = (guest.put_back + 1) % 256
	var out := Wire.start(Wire.FromServer.PUT_BACK)
	out.put_u8(guest.put_back)
	Wire.put_place(out, guest.pose.at if guest.pose else guest.begins_at if guest.begins_at.is_finite() else Vector3.ZERO)
	guest.send(out.data_array)
	if guest.body:
		guest.body.global_position = guest.pose.at


func _new_body(guest: Guest, at: Vector3) -> StandIn:
	var body := StandIn.new()
	body.collision_mask = SOLID
	body.position = at
	body.hurt.connect(guest.me.take_damage)
	body.staggered.connect(func(seconds: float, push: Vector3) -> void:
		tell_all(Wire.json(Wire.FromServer.STAGGERED, { "id": guest.id, "seconds": seconds, "push": Wire.list(push) })))
	add_child(body)
	return body


func _follow_everyone() -> void:
	var bodies: Array[Node3D] = []
	for guest in guests:
		if guest.body:
			bodies.append(guest.body)
	town.followed = bodies


func _tell_where_everyone_is() -> void:
	for guest in guests:
		var out := Wire.start(Wire.FromServer.OTHERS)
		out.put_u32(Time.get_ticks_msec())
		var others := guests.filter(func(other: Guest) -> bool: return other != guest and other.pose != null)
		if others.is_empty() or guest.key.is_empty():
			continue
		for other: Guest in others:
			out.put_u16(other.id % 65536)
			Wire.put_pose(out, other.pose)
		guest.send(out.data_array)


## Lets the dead watch someone alive, stops the zombies while everyone has a menu open,
## and ends the run when nobody is left.
func _check_end() -> void:
	var players := guests.filter(func(guest: Guest) -> bool: return not guest.key.is_empty())
	var living := players.filter(func(guest: Guest) -> bool: return guest.is_alive())
	combat.pause(not living.is_empty() and living.all(func(guest: Guest) -> bool: return guest.pose.has(Wire.Pose.PAUSED)))
	for guest: Guest in players:
		if guest.body == null or guest.body.alive or living.is_empty() or living.has(guest.watched):
			continue
		guest.watched = living[0]
		for other: Guest in living:
			if other.pose.at.distance_to(guest.pose.at) < guest.watched.pose.at.distance_to(guest.pose.at):
				guest.watched = other
		guest.send(Wire.json(Wire.FromServer.WATCH, { "id": guest.watched.id }))
	# Someone whose streets are still being built counts as alive.
	if not players.is_empty() and _away.is_empty() and players.all(func(guest: Guest) -> bool: return guest.body and not guest.body.alive):
		_end()


func _end() -> void:
	if _ending:
		return
	_ending = true
	# Everyone goes on to the same next game, whenever they press the button.
	var next := await _game.make_next() if _game else {}
	ended = { "next": next.get("id", ""), "same_map": next.get("same_map", false) == true }
	tell_all(Wire.json(Wire.FromServer.OVER, ended))


func _look_of(guest: Guest, is_new := false) -> PackedByteArray:
	return Wire.json(Wire.FromServer.LOOKS, { "id": guest.id, "look": guest.look, "new": is_new })


func tell_all(message: PackedByteArray) -> void:
	tell_others(null, message)


func tell_others(guest: Guest, message: PackedByteArray) -> void:
	for other in guests:
		if other != guest and not other.key.is_empty():
			other.send(message)


## Always false, for _hear().
func _drop(guest: Guest, code := -1, reason := "") -> bool:
	guests.erase(guest)
	if guest.me:
		guest.me.hurt.disconnect(_on_hurt)
		guest.me.condition_changed.disconnect(_tell_condition)
		guest.me.refused.disconnect(_tell_carried)
	vehicles.get_out(guest)
	if code >= 0:
		guest.socket.close(code, reason)
		_finish_closing(guest.socket, get_tree())
	if guest.is_alive():
		_away[guest.key] = COMES_BACK
	if guest.body:
		combat.horde.survivors.erase(guest.body)
		guest.body.queue_free()
		_follow_everyone()
	if not guest.key.is_empty():
		tell_others(guest, Wire.json(Wire.FromServer.LEFT, { "id": guest.id }))
	return false


## A socket only says goodbye while it is polled.
static func _finish_closing(socket: WebSocketPeer, tree: SceneTree) -> void:
	for i in STEPS_PER_SECOND * 2:
		socket.poll()
		if socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			break
		await tree.physics_frame
