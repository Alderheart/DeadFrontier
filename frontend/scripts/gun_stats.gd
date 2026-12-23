class_name GunStats
extends Node
## Gets the stats of guns and melee weapons from the backend. Without one, or if
## it does not answer, they keep the stats in their own files.

signal loaded

const TIMEOUT := 10.0
## What to ask for, each at /api/ and its name. The answer has a list by that name.
const LISTS := ["guns", "melee"]

## Stats by weapon id. Kept between runs, so a page asks for them once.
static var _by_id := {}
## The lists that have been answered.
static var _read := {}


## Asks the backend, unless it has answered before. `loaded` tells when it has,
## once for each list.
func fetch() -> void:
	for list: String in LISTS:
		if not _read.has(list):
			_fetch(list)


func _fetch(list: String) -> void:
	var backend := Backend.url()
	if backend.is_empty():
		return
	var request := HTTPRequest.new()
	request.timeout = TIMEOUT
	# Browsers unpack gzip themselves, and unpacking it again fails.
	request.accept_gzip = not OS.has_feature("web")
	add_child(request)
	if request.request(backend + "/api/" + list) != OK:
		request.queue_free()
		return
	var reply: Array = await request.request_completed
	request.queue_free()
	if reply[0] != HTTPRequest.RESULT_SUCCESS or reply[1] != 200:
		push_warning("Stats of %s failed (%d, HTTP %d)" % [list, reply[0], reply[1]])
		return
	read(reply[3].get_string_from_utf8())


## Reads the backend's answer, { "guns": [{ "id": ..., "damage": ... }] }.
func read(text: String) -> void:
	var json: Variant = JSON.parse_string(text)
	for list: String in LISTS:
		if json is Dictionary and json.get(list) is Array:
			_read[list] = true
			for stats: Variant in json[list]:
				if stats is Dictionary and stats.get("id") is String:
					_by_id[stats.id] = stats
	loaded.emit()


## The backend's stats for a gun or melee weapon. Empty when there are none.
static func of(item: Item) -> Dictionary:
	return _by_id.get(item.id, {})
