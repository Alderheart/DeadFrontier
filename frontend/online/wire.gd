class_name Wire
## What a phone and the game server say to each other over a WebSocket. Every message
## starts with a byte saying which it is. What is sent many times a second is packed
## tightly, and the rest is JSON.
##
## Read what arrives as if a cheater wrote it: nothing here may fail on nonsense.

## From the phone. HELLO is first: { "build", "key", "look" }, where the key says that
## a new connection is the same person coming back. MOVED is a Pose, and LOOK changes
## how the player looks: { "body", "hand", "size", "outfit" }.
enum FromPhone { HELLO, MOVED, LOOK }
## From the server. WELCOME: { "id" }. OTHERS: the time and everyone else's Pose.
## LOOKS: { "id", "look" }. LEFT: { "id" }. PUT_BACK: where the player really is.
enum FromServer { WELCOME, OTHERS, LOOKS, LEFT, PUT_BACK }

## Times a second that phones and server tell each other who is where.
const RATE := 20.0
## Reasons for the server to close the connection.
const CLOSE_OTHER_BUILD := 4001
const CLOSE_FULL := 4002
const CLOSE_REPLACED := 4003
const CLOSE_NONSENSE := 4004
## Longer messages are not read.
const MAX_BYTES := 4096
const BUILD_FILE := "res://online/build.txt"
const POSE_BYTES := 16


## Where someone is and what their body is doing.
class Pose:
	enum { AIMING = 1, TRACKING = 2, DEAD = 4 }
	var at := Vector3.ZERO
	## Which way they face, in radians.
	var turn := 0.0
	var flags := 0
	## As PlayerModel.swing_at().
	var swing := -1.0

	func has(flag: int) -> bool:
		return flags & flag != 0


## Says which build of the game this is. Two builds may put walls in different places, so
## only equal ones can play together. The export script writes the file.
static func build() -> String:
	return FileAccess.get_file_as_string(BUILD_FILE).strip_edges() if FileAccess.file_exists(BUILD_FILE) else "unbuilt"


static func start(kind: int) -> StreamPeerBuffer:
	var out := StreamPeerBuffer.new()
	out.put_u8(kind)
	return out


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
	# 0 is no swing, and the rest runs from its start to its end.
	out.put_u8(0 if pose.swing < 0.0 else 1 + roundi(clampf(pose.swing / 3.0, 0.0, 1.0) * 254.0))


static func get_pose(from: StreamPeerBuffer) -> Pose:
	var pose := Pose.new()
	pose.at = get_place(from)
	pose.turn = from.get_16() / 32767.0 * PI
	pose.flags = from.get_u8()
	var swing := from.get_u8()
	pose.swing = -1.0 if swing == 0 else (swing - 1) / 254.0 * 3.0
	return pose
