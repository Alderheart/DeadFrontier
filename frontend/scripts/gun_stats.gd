class_name GunStats
extends Node
## Gets the guns' stats from the backend. Without one, or if it does not answer,
## guns keep the stats in their own files.

signal loaded

const TIMEOUT := 10.0

## Stats by gun id. Kept between runs, so a page asks for them once.
static var _by_id := {}


## Asks the backend, unless it has answered before. `loaded` tells when it has.
func fetch() -> void:
	var backend := Backend.url()
	if backend.is_empty() or not _by_id.is_empty():
		return
	var request := HTTPRequest.new()
	request.timeout = TIMEOUT
	# Browsers unpack gzip themselves, and unpacking it again fails.
	request.accept_gzip = not OS.has_feature("web")
	add_child(request)
	if request.request(backend + "/api/guns") != OK:
		request.queue_free()
		return
	var reply: Array = await request.request_completed
	request.queue_free()
	if reply[0] != HTTPRequest.RESULT_SUCCESS or reply[1] != 200:
		push_warning("Gun stats failed (%d, HTTP %d)" % [reply[0], reply[1]])
		return
	read(reply[3].get_string_from_utf8())


## Reads the backend's answer, { "guns": [{ "id": ..., "damage": ... }] }.
func read(text: String) -> void:
	var json: Variant = JSON.parse_string(text)
	if json is Dictionary and json.get("guns") is Array:
		for stats: Variant in json.guns:
			if stats is Dictionary and stats.get("id") is String:
				_by_id[stats.id] = stats
	loaded.emit()


## The backend's stats for a gun. Empty when there are none.
static func of(gun: Gun) -> Dictionary:
	return _by_id.get(gun.id, {})
