class_name MapLoader
extends Node
## Downloads OpenStreetMap buildings and roads as vector tiles. In a browser
## they come from our own backend, which keeps them on the server. Elsewhere, or
## when the backend is down, they come straight from OpenFreeMap, which is free
## and needs no key. Tiles are kept on the device afterwards.
## Ask for tiles with `request()`. Each one arrives through `tile_loaded`, with
## `ok` false if it could not be downloaded. From the backend, each tile also
## brings extras: "entrances", the doors and trees OpenStreetMap marks on it as
## [lat, lon, kind], "overture", building types, fences and businesses, and
## "medical", the buildings that are hospitals and clinics.

signal tile_loaded(at: Vector2i, bytes: PackedByteArray, ok: bool, extras: Dictionary)

const TILEJSON := "https://tiles.openfreemap.org/planet"
const CACHE := "user://map_tiles"
const TIMEOUT := 12.0
## Marked doors are a bonus: never hold a tile up long for them.
const ENTRANCES_TIMEOUT := 5.0
## Downloads at once. More would slow the first tiles down.
const PARALLEL := 2

var _template := ""
var _entrances_url := ""
var _overture_url := ""
var _canopy_url := ""
var _medical_url := ""
var _queue: Array[Vector2i] = []
var _busy := {}


## Finds where to get tiles. False when there is no network and nothing saved.
func prepare() -> bool:
	DirAccess.make_dir_recursive_absolute(CACHE)
	var backend := Backend.url()
	if not backend.is_empty() and (await _fetch(backend + "/api/health")).ok:
		_template = backend + "/api/tiles/{z}/{x}/{y}.pbf"
		_entrances_url = backend + "/api/entrances/{z}/{x}/{y}.json"
		_overture_url = backend + "/api/overture/{z}/{x}/{y}.json"
		_canopy_url = backend + "/api/canopy/{z}/{x}/{y}.json"
		_medical_url = backend + "/api/medical/{z}/{x}/{y}.json"
		return true
	_template = await _tile_url_template()
	return not _template.is_empty()


## Asks for a tile. Urgent ones skip the queue.
func request(at: Vector2i, urgent := false) -> void:
	if _busy.has(at) or _queue.has(at):
		if urgent and _queue.has(at):
			_queue.erase(at)
			_queue.push_front(at)
		return
	if urgent:
		_queue.push_front(at)
	else:
		_queue.append(at)
	_next()


func is_waiting_for(at: Vector2i) -> bool:
	return _busy.has(at) or _queue.has(at)


func _next() -> void:
	while _busy.size() < PARALLEL and not _queue.is_empty():
		var at: Vector2i = _queue.pop_front()
		_busy[at] = true
		_load.call_deferred(at)


func _load(at: Vector2i) -> void:
	# All downloads at once.
	var doors := { "done": false, "points": [] }
	var overture := { "done": false, "data": {} }
	var canopy := { "done": false, "data": {} }
	var medical := { "done": false, "data": {} }
	_load_entrances(at, doors)
	_load_json(_overture_url, at, overture)
	_load_json(_canopy_url, at, canopy)
	_load_json(_medical_url, at, medical)
	var reply: Dictionary = await _tile_bytes(at)
	while not doors.done or not overture.done or not canopy.done or not medical.done:
		await get_tree().process_frame
	_busy.erase(at)
	tile_loaded.emit(at, reply.bytes, reply.ok, { "entrances": doors.points, "overture": overture.data, "canopy": canopy.data, "medical": medical.data })
	_next()


## Backend data that says { "available": true, ... } for a tile, or nothing.
func _load_json(template: String, at: Vector2i, into: Dictionary) -> void:
	if not template.is_empty():
		var url := template.replace("{z}", str(WorldMap.ZOOM)).replace("{x}", str(at.x)).replace("{y}", str(at.y))
		var reply: Dictionary = await _fetch(url, ENTRANCES_TIMEOUT)
		var json: Variant = JSON.parse_string(reply.bytes.get_string_from_utf8()) if reply.ok else null
		if json is Dictionary and json.get("available", false):
			into.data = json
	into.done = true


func _load_entrances(at: Vector2i, into: Dictionary) -> void:
	if not _entrances_url.is_empty():
		var url := _entrances_url.replace("{z}", str(WorldMap.ZOOM)).replace("{x}", str(at.x)).replace("{y}", str(at.y))
		var reply: Dictionary = await _fetch(url, ENTRANCES_TIMEOUT)
		var json: Variant = JSON.parse_string(reply.bytes.get_string_from_utf8()) if reply.ok else null
		if json is Dictionary and json.get("points") is Array:
			for point: Variant in json.points:
				if point is Array and point.size() >= 2:
					into.points.append(point)
	into.done = true


## The address of the newest tiles, like ".../planet/20261214_190122_pt/{z}/{x}/{y}.pbf".
## The weekly version is part of it, so a new week downloads fresh tiles.
func _tile_url_template() -> String:
	var saved := CACHE + "/template.txt"
	var reply: Dictionary = await _fetch(TILEJSON)
	var json: Variant = JSON.parse_string(reply.bytes.get_string_from_utf8()) if reply.ok else null
	if json is Dictionary and json.get("tiles") is Array and not json.tiles.is_empty():
		var template: String = json.tiles[0]
		FileAccess.open(saved, FileAccess.WRITE).store_string(template)
		return template
	# Offline, but tiles from an earlier visit may be enough.
	return FileAccess.get_file_as_string(saved) if FileAccess.file_exists(saved) else ""


## { "ok": bool, "bytes": PackedByteArray }. Empty land can be ok with no bytes.
func _tile_bytes(at: Vector2i) -> Dictionary:
	if _template.is_empty():
		return { "ok": false, "bytes": PackedByteArray() }
	var url := _template.replace("{z}", str(WorldMap.ZOOM)).replace("{x}", str(at.x)).replace("{y}", str(at.y))
	var path := CACHE + "/" + url.md5_text() + ".pbf"
	if FileAccess.file_exists(path):
		return { "ok": true, "bytes": FileAccess.get_file_as_bytes(path) }
	var reply: Dictionary = await _fetch(url)
	if reply.ok:
		FileAccess.open(path, FileAccess.WRITE).store_buffer(reply.bytes)
	return reply


func _fetch(url: String, timeout := TIMEOUT) -> Dictionary:
	var failed := { "ok": false, "bytes": PackedByteArray() }
	var request_node := HTTPRequest.new()
	request_node.timeout = timeout
	# Browsers unpack gzip themselves, and unpacking it again fails.
	request_node.accept_gzip = not OS.has_feature("web")
	add_child(request_node)
	if request_node.request(url) != OK:
		request_node.queue_free()
		return failed
	var reply: Array = await request_node.request_completed
	request_node.queue_free()
	if reply[0] != HTTPRequest.RESULT_SUCCESS or (reply[1] != 200 and reply[1] != 204):
		push_warning("Map download failed (%d, HTTP %d): %s" % [reply[0], reply[1], url])
		return failed
	return { "ok": true, "bytes": reply[3] }
