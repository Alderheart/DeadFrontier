class_name Wire
## What a phone and the game server say to each other over a WebSocket. Every message
## starts with a byte saying which it is. What is sent many times a second is packed
## tightly, and the rest is JSON.
##
## Read what arrives as if a cheater wrote it: nothing here may fail on nonsense.

## From the phone. HELLO is first: { "build", "key", "look" }, where the key says that
## a new connection is the same person coming back. MOVED is the last PUT_BACK the phone
## knows of, the server's time in the newest message it has, how long its game has run, and a Pose. LOOK changes
## how the player looks: { "name", "body", "hand", "weapon", "outfit" }. The phone says what its
## player's attacks hit, as only it knows what they saw, and the server checks that they
## can have. SHOT: { "gun", "to", "zombie", "at", "head" }, the last three only for a hit. BLOW:
## { "weapon", "hits": [{ "zombie", "at" }] }. Both also have the "version" of ACT. CLEAR is the admin menu's.
## CAR: { "do" } and what goes with it, see ServerVehicles. RAN_OVER: { "speed", "hits":
## [{ "zombie", "at" }] }, by the car the player drives. START comes before the first
## MOVED of each connection: { "condition", "carries", "hand" }, how the player is, for a
## server that does not know. ACT: see ServerPlayer.act(). GIVE: { "id" }, an item from the
## admin menu. TIME: { "hour" }, which is the admin menu's too. WHO: { "id" }, a zombie
## the phone hears of but does not have. SEARCH: { "kind", "at", "count" }, a container (see
## Containers) that the player opens, or an empty one when they shut it.
enum FromPhone { HELLO, MOVED, LOOK, SHOT, BLOW, CLEAR, CAR, RAN_OVER, START, ACT, GIVE, TIME, WHO, SEARCH }
## From the server. WELCOME: { "id", "risen", "friends", "at" }: where bodies that got up had been
## lying, whether anyone else is there, and where the player is to begin, if the server has a
## place for them. OTHERS: the time and everyone else's Pose.
## LOOKS: { "id", "look", "new" }, the last being true for someone who just came. LEFT: { "id" }. PUT_BACK: where the player really is.
## ZOMBIE: { "id", "at", "kind", "walk", "pace", "luck", "rises", "turn", "health" }, one that comes
## near. ZOMBIES: the time and the ZombieState of those that did something. GONE: { "id" },
## no longer near. DIED: { "id", "push", "at" }. RISEN: { "at" }. HURT: { "health" } and
## STAGGERED: { "id", "seconds", "push" }, which player a zombie hit. SHOTS: { "id", "gun", "to",
## "power", "reach", "hit", "head" } and BLOWS: { "id", "weapon", "hits": [{ "at", "away" }] },
## someone else's attacks. WATCH: { "id" }, who the dead player sees now. OVER: { "next",
## "same_map" }, all are dead, and this is the game they go on to.
## CAR: a working car, new or changed: { "id", "kind", "color", "at", "turn" } and
## VehicleState.tell(), with the driver by their number.
## CONDITION: { "health", "energy", "thirst", "hunger", "tired" }, now and then. CARRIED:
## { "version", "carries", "reload" }, what the player really has. GIVEN: { "id", "place" }.
## TIME: { "hour" }, when someone changed it. WELCOME has the hour as well.
## FOUND: { "count", "holds" }, what is in the container the player has open, with the count
## of the SEARCH that opened it, or "refused" instead of "holds". SEARCHED: { "all": [{ "key",
## "at", "level", "empty" }] }, containers someone has opened.
enum FromServer { WELCOME, OTHERS, LOOKS, LEFT, PUT_BACK, ZOMBIE, ZOMBIES, GONE, DIED, RISEN, HURT, STAGGERED, SHOTS, BLOWS, WATCH, OVER, CAR, CONDITION, CARRIED, GIVEN, TIME, FOUND, SEARCHED }

## Times a second that phones and server tell each other who is where.
const RATE := 20.0
## Reasons for the server to close the connection.
const CLOSE_OTHER_BUILD := 4001
const CLOSE_FULL := 4002
const CLOSE_REPLACED := 4003
const CLOSE_NONSENSE := 4004
## Phone and server no longer agree. Coming back starts both afresh.
const CLOSE_OUT_OF_STEP := 4005
## Longer messages are not read.
const MAX_BYTES := 16384
const BUILD_FILE := "res://online/build.txt"
const POSE_BYTES := 20
const MOVED_BYTES := 10 + POSE_BYTES
const ZOMBIE_BYTES := 17


## Where someone is and what their body is doing.
class Pose:
	## PAUSED is someone alone in the game with a menu open. SEATED says that this is the
	## seat of the car they are in, and the way the car points.
	enum { AIMING = 1, TRACKING = 2, DEAD = 4, PAUSED = 8, SEATED = 16, SPRINTING = 32 }
	var at := Vector3.ZERO
	## Which way they face, in radians.
	var turn := 0.0
	var flags := 0
	## As PlayerModel.swing_at().
	var swing := -1.0
	## As PlayerModel.reload_at().
	var reload := -1.0
	## As PlayerModel.supply_at().
	var supply := -1.0
	## As PlayerModel.stand_at(). `at` stays on the ground.
	var lift := 0.0
	var lowered := 0.0

	func has(flag: int) -> bool:
		return flags & flag != 0


## The same for a zombie.
class ZombieState:
	var at := Vector3.ZERO
	var turn := 0.0
	var act := Zombie.Act.IDLE
	## Tells two of the same act in a row apart.
	var count := 0
	## How long the act takes, for one with an end.
	var seconds := 0.0
	var state := Zombie.State.IDLE
	## Overhead: see ZombiePuppet.MARKS.
	var mark := 0


## Says which build of the game this is. Two builds may put walls in different places, so
## only equal ones can play together. The export script writes the file.
static func build() -> String:
	return FileAccess.get_file_as_string(BUILD_FILE).strip_edges() if FileAccess.file_exists(BUILD_FILE) else "unbuilt"


static func start(kind: int) -> StreamPeerBuffer:
	var out := StreamPeerBuffer.new()
	out.put_u8(kind)
	return out


## Everything a phone says when it says where its player is.
static func moved(put_back: int, heard: int, played: int, pose: Pose) -> PackedByteArray:
	var out := start(FromPhone.MOVED)
	out.put_u8(put_back)
	out.put_u32(heard)
	out.put_u32(played)
	put_pose(out, pose)
	return out.data_array


static func json(kind: int, value: Dictionary) -> PackedByteArray:
	var out := PackedByteArray([kind])
	out.append_array(JSON.stringify(value).to_utf8_buffer())
	return out


## The rest of a message as JSON, or an empty Dictionary.
static func read_json(message: PackedByteArray) -> Dictionary:
	var parser := JSON.new() # parse_string() would print an error for each bad one
	if parser.parse(message.slice(1).get_string_from_utf8()) == OK and parser.data is Dictionary:
		return parser.data
	return {}


static func put_place(out: StreamPeerBuffer, at: Vector3) -> void:
	out.put_float(at.x)
	out.put_float(at.y)
	out.put_float(at.z)


static func get_place(from: StreamPeerBuffer) -> Vector3:
	var x := from.get_float()
	var y := from.get_float()
	return Vector3(x, y, from.get_float())


static func put_pose(out: StreamPeerBuffer, pose: Pose) -> void:
	put_place(out, pose.at)
	out.put_16(roundi(wrapf(pose.turn, -PI, PI) / PI * 32767.0))
	out.put_u8(pose.flags)
	_put_part(out, pose.swing / 3.0)
	_put_part(out, pose.reload)
	_put_part(out, pose.supply)
	_put_part(out, pose.lift / Player.JUMP_HEIGHT)
	_put_part(out, pose.lowered)


static func get_pose(from: StreamPeerBuffer) -> Pose:
	var pose := Pose.new()
	pose.at = get_place(from)
	pose.turn = from.get_16() / 32767.0 * PI
	pose.flags = from.get_u8()
	pose.swing = _get_part(from, 3.0)
	pose.reload = _get_part(from)
	pose.supply = _get_part(from)
	pose.lift = maxf(_get_part(from, Player.JUMP_HEIGHT), 0.0)
	pose.lowered = maxf(_get_part(from), 0.0)
	return pose


## How far something is, from 0 to 1, in a byte. Below 0, it is not going on.
static func _put_part(out: StreamPeerBuffer, part: float) -> void:
	out.put_u8(0 if part < 0.0 else 1 + roundi(clampf(part, 0.0, 1.0) * 254.0))


static func _get_part(from: StreamPeerBuffer, whole := 1.0) -> float:
	var part := from.get_u8()
	return -1.0 if part == 0 else (part - 1) / 254.0 * whole


static func put_zombie(out: StreamPeerBuffer, zombie: Zombie) -> void:
	put_place(out, zombie.global_position)
	out.put_16(roundi(wrapf(zombie.global_rotation.y, -PI, PI) / PI * 32767.0))
	out.put_u8(zombie.act | (zombie.act_count % 16) << 4)
	out.put_u8(clampi(roundi(zombie.act_time * 50.0), 0, 255))
	var mark := maxi(ZombiePuppet.MARKS.find(zombie.alert_mark.text), 0) if zombie.alert_mark.visible else 0
	out.put_u8(zombie.state | mark << 4)


static func get_zombie(from: StreamPeerBuffer) -> ZombieState:
	var found := ZombieState.new()
	found.at = get_place(from)
	found.turn = from.get_16() / 32767.0 * PI
	var doing := from.get_u8()
	found.act = (doing & 15) as Zombie.Act
	found.count = doing >> 4
	found.seconds = from.get_u8() / 50.0
	var state := from.get_u8()
	found.state = (state & 15) as Zombie.State
	found.mark = mini(state >> 4, ZombiePuppet.MARKS.size() - 1)
	return found


## A place as JSON has it.
static func list(at: Vector3) -> Array:
	return [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)]


## And back. INF when it is not one.
static func place(sent: Variant) -> Vector3:
	if sent is Array and sent.size() == 3 and sent.all(func(n: Variant) -> bool: return n is float and absf(n) < 1e6):
		return Vector3(sent[0], sent[1], sent[2])
	return Vector3.INF
