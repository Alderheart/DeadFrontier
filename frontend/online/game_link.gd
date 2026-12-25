class_name GameLink
extends Node
## The phone's connection to the game server, which it opens through the backend. Says
## where the player is and what their attacks hit, and shows the others and the zombies.
## The player is moved here, at once, and the server only puts them back if they could
## not have got there.
##
## The server runs the zombies. When it falls silent for a moment the phone goes on by
## itself, the zombies too, and afterwards everything moves to where the server has it. If the
## silence lasts, the game stands still, and if the connection does not come back, this
## gives up and the player goes on alone.

## Seconds between tries.
const FIRST_WAIT := 1.0
const LONGEST_WAIT := 4.0
## A connection that has not opened by then never will. The server may have to start.
const OPENING_TIME := 25.0
## Seconds of trying to get back in before the player goes on alone.
const PATIENCE := 25.0
## So many tries that fail at once, before ever getting in, and there is no server.
const MOST_TRIES := 3
## The server says something many times a second. Once what is shown is this many seconds
## past the last it said, the phone goes on by itself, ...
const ON_ITS_OWN := 0.15
## ... after this long without a word the player is told, ...
const UNSTEADY := 1.0
## ... then the game stands still, as it would be too far from what the server has, ...
const QUIET := 5.0
## ... and after this long the connection counts as gone.
const DEAF := 10.0
## How quickly the idea of the server's clock follows when messages take longer.
const CLOCK_DRIFT := 0.02
## What is shown is OtherPlayer.DELAY old, or up to this much if messages come unevenly.
const LONGEST_DELAY := 0.5
## Seconds between two messages, and a little more.
const BETWEEN := 0.08
## A message later than this was held up by a stall and says nothing about the others.
const HELD_UP := 0.6
## How quickly the delay may change, in seconds a second. What is seen gets faster or slower by as much.
const DELAY_CHANGE := 0.1
## The server mentions each zombie several times a second. One it has not for this long is
## not there any more, and one that it goes on about for this long should be here.
const LOST := 3.0
const STRANGE := 1.5

## Tells the player something, for some seconds.
signal said(text: String, seconds: float)
## What time of day it is in the game.
signal time_told(hour: float)
## The first others have come, the last have gone, or someone watched has left.
signal others_changed
## Someone joined or left the game, while the player was in it.
signal came(other: OtherPlayer)
signal went(other: OtherPlayer)
## `holding` or `unsteady` changed.
signal held
## There is no getting back in. Not sent before start().
signal gave_up
## The player is dead and sees this one now.
signal watching(other: OtherPlayer)
## Everyone is dead. `next` is for ServedGame.go_on_to().
signal ended(next: Dictionary)
## In the game now, or again. The server then tells of every car anew.
signal welcomed
## The server says how a working car is: see Wire.
signal car_told(told: Dictionary)
## The player was somewhere they cannot be.
signal put_back(at: Vector3)
## The admin menu's item is in this place, or Belongings.NOWHERE.
signal given(place: Vector3i)
## What is in the container the player asked for or has open, and containers that someone
## opened: see Wire.
signal found(told: Dictionary)
signal searched(all: Array)
signal friend_fired(here: Vector3, gun_id: String, power: float)
signal friend_struck(weapon: MeleeWeapon, here: Vector3)

## The same person after a dropped connection or a reload of the page. Only this game's
## server hears it, and it does not give away the id in PlayerRecord, which is secret.
static var _key := ""

var player: Player
## The number the server knows this player by.
var my_id := 0
## Where the server wants the player to begin, or INF.
var begins_at := Vector3.INF
## True if others were there when the player came. They themselves show up a moment later.
var found_friends := false
## Where the zombies go. It must be in the scene by start().
var horde: Horde
var others := {}
## What the server last said of each working car, by its number.
var cars := {}
## Every container the server says was opened, for whoever comes to listen later.
var searched_before := []
## True while the game has to stand still, waiting for the server.
var holding := false
## True while the server has said nothing for a while, but the game goes on.
var unsteady := false
var _zombies := {}
## Zombies the server speaks of that are not here: number -> since when.
var _strangers := {}
## Where bodies got up before there was a horde to tell.
var _risen: Array[Vector3] = []
var _address := ""
var _socket: WebSocketPeer
var _greeted := false
var _welcomed := false
var _started := false
var _given_up := false
var _tries := 0
var _opening := 0.0
var _wait := 0.0
var _next_wait := FIRST_WAIT
## Seconds since the server last said something, and since it was last there at all.
var _silence := 0.0
var _gone_for := 0.0
var _since_sent := 0.0
var _look := {}
## See ServerPlayer.version.
var _version := 0
var _invincible := false
var _put_back := 0
## How far the server's clock is ahead of this one, in seconds.
var _clock := 0.0
var _has_clock := false
## The server's time in the newest message, in milliseconds.
var _heard := 0
## Seconds the game has run. On a phone too slow for it, less than have passed.
var _played := 0.0
## How uneven the messages come lately, in seconds, and how old what is shown is because of it.
var _unevenness := 0.0
var _delay := OtherPlayer.DELAY
var _other_builds := 0


func _init() -> void:
	# The others play on while a menu is open.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_physics_process(false)


## Joins the server of a game of the backend's.
func open(game: String, who: Player) -> void:
	_key = (PlayerRecord.player_id() + game).sha256_text()
	open_at("%s/api/games/%s/play" % [Backend.url().replace("http", "ws"), game], who)


func open_at(address: String, who: Player) -> void:
	if _key.is_empty():
		_key = Crypto.new().generate_random_bytes(16).hex_encode()
	_address = address
	player = who
	player.fired.connect(_on_fired)
	player.struck.connect(_on_struck)
	player.acted.connect(_act)
	set_physics_process(true)
	_connect()


## Waits until it is in the game. False if that takes longer, or cannot be.
func join(seconds: float) -> bool:
	var until := _now() + seconds
	while not _welcomed and not _given_up and _now() < until:
		await get_tree().physics_frame
	return _welcomed


## The player is on their streets now, so the server may hear where.
func start(whose: Horde) -> void:
	horde = whose
	horde.risen_at.append_array(_risen)
	_started = true
	_silence = 0.0
	if _welcomed:
		_say_how_player_is()


func _say_how_player_is() -> void:
	_invincible = false
	_version = 0
	_say(Wire.FromPhone.START, { "condition": player.vitals(), "carries": player.belongings.save(), "hand": player.hand() })


## Tells the server what the player did with what they carry.
func _act(what: Dictionary) -> void:
	if _started:
		_say_with_version(Wire.FromPhone.ACT, what)


func _say_with_version(kind: Wire.FromPhone, value: Dictionary) -> void:
	value["version"] = _version
	_say(kind, value)


## Opens a container, or shuts the one that is open.
func search(what: Dictionary) -> void:
	_say(Wire.FromPhone.SEARCH, what)


## The admin menu's.
func give(id: String) -> void:
	_say(Wire.FromPhone.GIVE, { "id": id })


func _connect() -> void:
	_socket = WebSocketPeer.new()
	# Many zombies can come near at once.
	_socket.inbound_buffer_size = 1 << 18
	_greeted = false
	_welcomed = false
	_has_clock = false
	_opening = 0.0
	_silence = 0.0
	_put_back = 0
	_heard = 0
	_unevenness = 0.0
	if _socket.connect_to_url(_address) != OK:
		_lost()


func is_open() -> bool:
	return _welcomed


func _physics_process(delta: float) -> void:
	_played += delta
	if _started and not _welcomed:
		_gone_for += delta
		if _gone_for > PATIENCE:
			_give_up("The connection was lost, so you are on your own now.")
			return
	if _socket == null:
		_wait -= delta
		if _wait <= 0.0:
			_connect()
		return
	_socket.poll()
	var state := _socket.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN and not _greeted:
		_greeted = true
		_look = OtherPlayer.look_of(player)
		_say(Wire.FromPhone.HELLO, { "build": Wire.build(), "key": _key, "look": _look })
	_silence += delta
	while _socket and _socket.get_available_packet_count() > 0:
		_silence = 0.0
		_hear(_socket.get_packet())
	if state == WebSocketPeer.STATE_CLOSED:
		_lost()
		return
	if not _welcomed:
		_opening += delta
		if _opening > OPENING_TIME:
			_lost()
		return
	if not _started:
		return
	if _silence > DEAF:
		_lost()
		return
	_hold(_silence > QUIET, _silence > UNSTEADY)
	_delay = move_toward(_delay, clampf(BETWEEN + _unevenness, OtherPlayer.DELAY, LONGEST_DELAY), DELAY_CHANGE * delta)
	_since_sent += delta
	if _since_sent >= 1.0 / Wire.RATE - 0.001:
		_since_sent = 0.0
		_tell()
	var now := shown_time()
	for other: OtherPlayer in others.values():
		other.show_at(now)


func _hold(wait: bool, bad := false) -> void:
	if wait == holding and bad == unsteady:
		return
	holding = wait
	unsteady = bad
	held.emit()


func _say(kind: Wire.FromPhone, value: Dictionary) -> void:
	if _socket and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_socket.send(Wire.json(kind, value))


## Sends where the player is, and how they look if that changed.
func _tell() -> void:
	var look := OtherPlayer.look_of(player)
	if look != _look:
		_look = look
		_say(Wire.FromPhone.LOOK, look)
	var pose := Wire.Pose.new()
	pose.at = player.global_position
	pose.turn = player.global_rotation.y
	pose.swing = player.swing_point()
	pose.reload = player.reload_point()
	pose.supply = player.supply_point()
	pose.lift = player.lift
	pose.lowered = player.lowered
	if player.model.aiming:
		pose.flags |= Wire.Pose.AIMING
	if player.model.tracking:
		pose.flags |= Wire.Pose.TRACKING
	if player.sprinting:
		pose.flags |= Wire.Pose.SPRINTING
	if AdminMenu.invincible != _invincible:
		_invincible = AdminMenu.invincible
		_act({ "do": "invincible", "on": _invincible })
	if player.seated:
		pose.flags |= Wire.Pose.SEATED
	if not player.is_alive():
		pose.flags |= Wire.Pose.DEAD
	if get_tree().paused and not holding:
		pose.flags |= Wire.Pose.PAUSED
	_socket.send(Wire.moved(_put_back, _heard, roundi(_played * 1000.0), pose))


func _on_fired(with: Gun, to: Vector3, zombie: Zombie, in_head: bool) -> void:
	var shot := { "gun": with.id, "to": Wire.list(to) }
	if zombie and zombie.remote:
		shot.zombie = zombie.remote.id
		shot.at = Wire.list(to)
		shot.head = in_head
	_say_with_version(Wire.FromPhone.SHOT, shot)


func _on_struck(with: MeleeWeapon, hits: Array[Array]) -> void:
	var told := []
	for hit in hits:
		if hit[0].remote:
			told.append({ "zombie": hit[0].remote.id, "at": Wire.list(hit[1]) })
	_say_with_version(Wire.FromPhone.BLOW, { "weapon": with.id, "hits": told })


## Asks the server for something about a working car: see ServerVehicles.
func ask_car(what: String, more: Dictionary) -> void:
	more["do"] = what
	_say(Wire.FromPhone.CAR, more)


## Says that the player's car ran into zombies at this speed. Those that `die` for sure do
## so at once, as a moment later the car has long passed.
func ran_over(zombies: Array[Zombie], middle: Vector3, velocity: Vector3) -> void:
	var told := []
	for zombie in zombies:
		if zombie.remote:
			told.append({ "zombie": zombie.remote.id, "at": Wire.list(zombie.global_position) })
			if Vehicle.damage_at(velocity.length()) >= zombie.max_health:
				_zombies.erase(zombie.remote.id)
				zombie.die(Vehicle.throw(zombie, middle, velocity), zombie.global_position + Vector3.UP * 0.8)
	if not told.is_empty():
		_say(Wire.FromPhone.RAN_OVER, { "speed": velocity.length(), "hits": told })


## The admin menu's.
func set_hour(hour: float) -> void:
	_say(Wire.FromPhone.TIME, { "hour": hour })


## The admin menu's.
func clear_zombies() -> void:
	_say(Wire.FromPhone.CLEAR, {})


func _hear(message: PackedByteArray) -> void:
	if message.is_empty():
		return
	var from := StreamPeerBuffer.new()
	from.data_array = message
	var kind := from.get_u8()
	match kind:
		Wire.FromServer.OTHERS:
			var time := from.get_u32() / 1000.0
			_set_clock(time)
			while from.get_available_bytes() >= 2 + Wire.POSE_BYTES:
				var id := from.get_u16()
				var pose := Wire.get_pose(from)
				_other(id).hear(time, pose)
		Wire.FromServer.ZOMBIES:
			var time := from.get_u32() / 1000.0
			_set_clock(time)
			while from.get_available_bytes() >= 2 + Wire.ZOMBIE_BYTES:
				var id := from.get_u16()
				var state := Wire.get_zombie(from)
				if is_instance_valid(_zombies.get(id)):
					_zombies[id].remote.hear(time, state)
				elif horde:
					_wonder_about(id)
			for id: int in _zombies.keys():
				if not is_instance_valid(_zombies[id]) or time - _zombies[id].remote.heard_at > LOST:
					_remove_zombie(id)
		Wire.FromServer.PUT_BACK:
			_put_back = from.get_u8()
			player.global_position = Wire.get_place(from)
			put_back.emit(player.global_position)
			player.velocity = Vector3.ZERO
			player.reset_physics_interpolation()
		_:
			_hear_of(kind, Wire.read_json(message))


## The server speaks of a zombie that is not here. That is normal for a moment after it
## died here first. After that it must not go on unseen, so the server has to introduce it.
func _wonder_about(id: int) -> void:
	if not _strangers.has(id):
		_strangers[id] = _now()
	elif _now() - _strangers[id] > STRANGE:
		_strangers[id] = _now()
		_say(Wire.FromPhone.WHO, { "id": id })


## The same for what comes as JSON.
func _hear_of(kind: int, told: Dictionary) -> void:
	var id := int(told.get("id", 0))
	match kind:
		Wire.FromServer.WELCOME:
			_welcomed = true
			my_id = id
			found_friends = told.get("friends", false)
			begins_at = Wire.place(told.at) if told.has("at") else Vector3.INF
			cars.clear()
			_next_wait = FIRST_WAIT
			_other_builds = 0
			_tries = 0
			_gone_for = 0.0
			if told.has("hour"):
				time_told.emit(told.hour)
			_strangers.clear()
			for known: int in _zombies.keys():
				_remove_zombie(known) # the server tells of them anew
			for at: Array in told.get("risen", []):
				_remove_body(Wire.place(at))
			_hold(false)
			if _started:
				_say_how_player_is()
			welcomed.emit()
		Wire.FromServer.LOOKS:
			var is_new := not others.has(id)
			_other(id).use_look(told.get("look"))
			if is_new and _started and told.get("new", false):
				came.emit(others[id])
		Wire.FromServer.LEFT:
			if _started and others.has(id):
				went.emit(others[id])
			_forget(id)
		Wire.FromServer.ZOMBIE:
			_add_zombie(id, told)
		Wire.FromServer.GONE:
			_remove_zombie(id)
		Wire.FromServer.DIED:
			if is_instance_valid(_zombies.get(id)):
				_zombies[id].die(Wire.place(told.push), Wire.place(told.at))
			_zombies.erase(id)
			_strangers.erase(id)
		Wire.FromServer.TIME:
			time_told.emit(told.hour)
		Wire.FromServer.RISEN:
			_remove_body(Wire.place(told.at))
		Wire.FromServer.HURT:
			player.use_health(told.health)
		Wire.FromServer.CONDITION:
			player.use_health(told.health)
			player.condition.follow(told)
		Wire.FromServer.CARRIED:
			_version = int(told.version)
			player.use_belongings(told.carries, told.reload)
		Wire.FromServer.GIVEN:
			given.emit(Belongings.read_place(told.place))
		Wire.FromServer.FOUND:
			found.emit(told)
		Wire.FromServer.SEARCHED:
			searched_before.append_array(told.all)
			searched.emit(told.all)
		Wire.FromServer.STAGGERED:
			if id == my_id:
				player.stagger(told.seconds, Wire.place(told.push))
			elif others.has(id):
				others[id].show_hit(told.seconds, Wire.place(told.push))
		Wire.FromServer.SHOTS:
			var to := Wire.place(told.to)
			if others.has(id):
				others[id].show_shot(to, told.power, told.reach)
				friend_fired.emit(others[id].global_position, told.get("gun", ""), told.power)
				if told.hit and Blood.current:
					Blood.current.shot(to, others[id].global_position.direction_to(to), told.power * (Gun.HEADSHOT if told.head else 1.0))
		Wire.FromServer.BLOWS:
			_show_blows(id, told)
		Wire.FromServer.WATCH:
			watching.emit(_other(id))
		Wire.FromServer.OVER:
			ended.emit(told)
		Wire.FromServer.CAR:
			cars[id] = told
			car_told.emit(told)


func _show_blows(id: int, told: Dictionary) -> void:
	if not others.has(id) or not Blood.current:
		return
	for item in Item.all():
		if item.id == told.weapon and item is MeleeWeapon:
			if not told.hits.is_empty():
				friend_struck.emit(item, Wire.place(told.hits[0].at))
			for hit: Dictionary in told.hits:
				Blood.current.struck(Wire.place(hit.at), Wire.place(hit.away), -others[id].global_basis.x, item)


func _add_zombie(id: int, told: Dictionary) -> void:
	if horde == null or _zombies.has(id):
		return
	var zombie: Zombie = Horde.ZOMBIE.instantiate()
	zombie.remote = ZombiePuppet.new()
	zombie.remote.id = id
	zombie.remote.clock = shown_time
	zombie.remote.is_left_alone = _is_left_alone
	zombie.remote.heard_at = _heard / 1000.0
	zombie.remote.health = told.health
	zombie.kind = int(told.kind) as Zombie.Kind
	zombie.walk = int(told.walk)
	zombie.outfit = clampi(int(told.get("outfit", 0)), 0, ZombieModel.LOOKS - 1)
	zombie.pace = told.pace
	zombie.run_luck = told.luck
	zombie.rises_with = told.rises
	zombie.rises_facing = told.turn
	horde.add(zombie, Wire.place(told.at))
	zombie.rotation.y = told.turn
	_zombies[id] = zombie
	_strangers.erase(id)
	# It can die here first, while the server is silent.
	zombie.killed.connect(func(_push: Vector3, _at: Vector3) -> void: _zombies.erase(id))


func _remove_zombie(id: int) -> void:
	if is_instance_valid(_zombies.get(id)):
		_zombies[id].queue_free()
	_zombies.erase(id)
	_strangers.erase(id)


func _remove_body(at: Vector3) -> void:
	if horde:
		horde.remove_body(at)
	else:
		_risen.append(at)


## The message that took the least time says best what the server's clock is.
func _set_clock(time: float) -> void:
	var ahead := time - _now()
	_clock = ahead if not _has_clock or ahead > _clock else lerpf(_clock, ahead, CLOCK_DRIFT)
	_has_clock = true
	_heard = maxi(_heard, roundi(time * 1000.0))
	var late := _clock - ahead
	if late < HELD_UP:
		_unevenness = maxf(late, _unevenness - _unevenness * CLOCK_DRIFT)


## What time it is on the server's clock for what is seen here.
func shown_time() -> float:
	return _now() + _clock - _delay


## Whether a zombie, last heard of in that state, has to go on by itself. One that is after a
## friend stands still instead, as nobody here knows where they go.
func _is_left_alone(zombie: Zombie, state: Zombie.State, already: bool) -> bool:
	if not is_on_its_own():
		return false
	if already or state != Zombie.State.CHASING:
		return true
	var away := zombie.global_position.distance_to(player.global_position)
	return player.is_alive() and not others.values().any(func(other: OtherPlayer) -> bool:
		return zombie.global_position.distance_to(other.global_position) < away)


## True while the server has not said yet what should be shown now.
func is_on_its_own() -> bool:
	return _started and _has_clock and shown_time() > _heard / 1000.0 + ON_ITS_OWN


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _other(id: int) -> OtherPlayer:
	if not others.has(id):
		var other := OtherPlayer.new()
		other.id = id
		other.name = "Other%d" % id
		other.model.walk_speed = player.speed
		other.model.run_speed = player.speed * player.sprint_boost
		others[id] = other
		# Beside the player and not in here, so that they stand still with the rest of
		# the picture while the game is paused.
		player.get_parent().add_child(other)
		others_changed.emit()
	return others[id]


func _forget(id: int) -> void:
	if others.has(id):
		others[id].leave()
		others.erase(id)
		others_changed.emit()


func _lost() -> void:
	var code := _socket.get_close_code()
	var reason := _socket.get_close_reason()
	_socket.close()
	_socket = null
	_welcomed = false
	for id: int in others.keys():
		_forget(id)
	_tries += 1
	if code == Wire.CLOSE_FULL:
		_give_up("This game is full, so you are on your own.")
		return
	if code == Wire.CLOSE_REPLACED:
		_give_up("You are playing this game somewhere else now, so you are on your own here.")
		return
	if code == Wire.CLOSE_OTHER_BUILD:
		# The first time it may be the server that is old, and then it makes way.
		_other_builds += 1
		if reason == "others":
			_give_up("The game was updated, so you are on your own. Everyone must reload the page to play together.")
			return
		if _other_builds > 2:
			_give_up("The game was updated. Reload the page to play with others.")
			return
	elif not _started and _tries >= MOST_TRIES:
		_give_up("Couldn't reach the game server, so you are on your own.")
		return
	if _started:
		_hold(true)
	_wait = _next_wait
	_next_wait = minf(_next_wait * 2.0, LONGEST_WAIT)


## Ends all this. The player goes on without the others.
func _give_up(why: String) -> void:
	_given_up = true
	close()
	said.emit(why, 8.0)
	if _started:
		gave_up.emit()


func close() -> void:
	set_physics_process(false)
	_welcomed = false
	if _socket:
		_socket.close()
		_socket = null
	for id: int in others.keys():
		_forget(id)
	for id: int in _zombies.keys():
		_remove_zombie(id)
	_hold(false)


func _exit_tree() -> void:
	if _socket:
		_socket.close()
