class_name GameLink
extends Node
## The phone's connection to the game server, which it opens through the backend. Says
## where the player is, and shows the others. The player is moved here, at once, and the
## server only puts them back if they could not have got there.
##
## Without a connection the game plays on alone, and this keeps trying.

const FIRST_WAIT := 1.0
const LONGEST_WAIT := 60.0
## Most seconds between tries while the others have another build of the game.
const OTHER_BUILD_WAIT := 8.0
## A connection that has not opened by then never will. The server may have to start.
const OPENING_TIME := 25.0
## How quickly the idea of the server's clock follows when messages take longer.
const CLOCK_DRIFT := 0.02

## Tells the player something, for some seconds.
signal said(text: String, seconds: float)

## The same person after a dropped connection. Not the id in PlayerRecord, which is
## secret and the same in every tab.
static var _key := ""

var player: Player
var others := {}
var _address := ""
var _socket: WebSocketPeer
var _greeted := false
var _welcomed := false
var _opening := 0.0
var _wait := 0.0
var _next_wait := FIRST_WAIT
var _since_sent := 0.0
var _look := {}
var _put_back := 0
## How far the server's clock is ahead of this one, in seconds.
var _clock := 0.0
var _has_clock := false
var _other_builds := 0


func _init() -> void:
	# The others play on while a menu is open.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_physics_process(false)


## Joins the server of a game of the backend's.
func open(game: String, who: Player) -> void:
	open_at("%s/api/games/%s/play" % [Backend.url().replace("http", "ws"), game], who)


func open_at(address: String, who: Player) -> void:
	if _key.is_empty():
		_key = Crypto.new().generate_random_bytes(16).hex_encode()
	_address = address
	player = who
	set_physics_process(true)
	_connect()


func _connect() -> void:
	_socket = WebSocketPeer.new()
	_greeted = false
	_welcomed = false
	_has_clock = false
	_opening = 0.0
	_put_back = 0
	if _socket.connect_to_url(_address) != OK:
		_lost()


func is_open() -> bool:
	return _welcomed


func _physics_process(delta: float) -> void:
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
		_socket.send(Wire.json(Wire.FromPhone.HELLO, { "build": Wire.build(), "key": _key, "look": _look }))
	while _socket.get_available_packet_count() > 0:
		_hear(_socket.get_packet())
	if state == WebSocketPeer.STATE_CLOSED:
		_lost()
		return
	if not _welcomed:
		_opening += delta
		if _opening > OPENING_TIME:
			_lost()
		return
	_since_sent += delta
	if _since_sent >= 1.0 / Wire.RATE - 0.001:
		_since_sent = 0.0
		_tell()
	var now := _now() + _clock - OtherPlayer.DELAY
	for other: OtherPlayer in others.values():
		other.show_at(now)


## Sends where the player is, and how they look if that changed.
func _tell() -> void:
	var look := OtherPlayer.look_of(player)
	if look != _look:
		_look = look
		_socket.send(Wire.json(Wire.FromPhone.LOOK, look))
	var pose := Wire.Pose.new()
	pose.at = player.global_position
	pose.turn = player.global_rotation.y
	pose.swing = player.swing_point()
	if player.model.aiming:
		pose.flags |= Wire.Pose.AIMING
	if player.model.tracking:
		pose.flags |= Wire.Pose.TRACKING
	if player.health <= 0.0:
		pose.flags |= Wire.Pose.DEAD
	var out := Wire.start(Wire.FromPhone.MOVED)
	out.put_u8(_put_back)
	Wire.put_pose(out, pose)
	_socket.send(out.data_array)


func _hear(message: PackedByteArray) -> void:
	if message.is_empty():
		return
	var from := StreamPeerBuffer.new()
	from.data_array = message
	match from.get_u8():
		Wire.FromServer.WELCOME:
			_welcomed = true
			_next_wait = FIRST_WAIT
			_other_builds = 0
		Wire.FromServer.OTHERS:
			var time := from.get_u32() / 1000.0
			_set_clock(time)
			while from.get_available_bytes() >= 2 + Wire.POSE_BYTES:
				var id := from.get_u16()
				var pose := Wire.get_pose(from)
				_other(id).hear(time, pose)
		Wire.FromServer.LOOKS:
			var told := Wire.read_json(message)
			_other(int(told.get("id", 0))).use_look(told.get("look"))
		Wire.FromServer.LEFT:
			_forget(int(Wire.read_json(message).get("id", 0)))
		Wire.FromServer.PUT_BACK:
			_put_back = from.get_u8()
			player.global_position = Wire.get_place(from)
			player.velocity = Vector3.ZERO
			player.reset_physics_interpolation()


## The message that took the least time says best what the server's clock is.
func _set_clock(time: float) -> void:
	var ahead := time - _now()
	_clock = ahead if not _has_clock or ahead > _clock else lerpf(_clock, ahead, CLOCK_DRIFT)
	_has_clock = true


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
	return others[id]


func _forget(id: int) -> void:
	if others.has(id):
		others[id].leave()
		others.erase(id)


func _lost() -> void:
	var code := _socket.get_close_code()
	var reason := _socket.get_close_reason()
	_socket = null
	_welcomed = false
	for id: int in others.keys():
		_forget(id)
	if code == Wire.CLOSE_FULL:
		said.emit("This game is full, so you are on your own.", 6.0)
		set_physics_process(false)
		return
	if code == Wire.CLOSE_REPLACED:
		set_physics_process(false)
		return
	if code == Wire.CLOSE_OTHER_BUILD:
		# The first time it may be the server that is old, and then it makes way.
		_other_builds += 1
		if reason == "others":
			# Whichever of them is behind, this helps. Keep asking until they have.
			if _other_builds == 1:
				said.emit("The game was updated. Everyone here must reload the page to play together.", 10.0)
			_next_wait = minf(_next_wait, OTHER_BUILD_WAIT)
		elif _other_builds > 2:
			set_physics_process(false)
			return
	_wait = _next_wait
	_next_wait = minf(_next_wait * 2.0, LONGEST_WAIT)


func _exit_tree() -> void:
	if _socket:
		_socket.close()
