class_name MapLoader
extends Node
## Downloads OpenStreetMap buildings and roads as vector tiles. In a game made by the
## backend (see ServedGame) they come from there, and everyone in the game gets
## exactly the same. Without a backend they come straight from OpenFreeMap, which is
## free and needs no key, and are kept on the device afterwards.
## Ask for tiles with `request()`. Each one arrives through `tile_loaded`, with
## `ok` false if it could not be downloaded. From the backend, each tile also
## brings extras: "entrances", the doors and trees OpenStreetMap marks on it as
## [lat, lon, kind], "overture", building types, fences and businesses, and
## "canopy", how much of it is under trees, and "medical", the buildings that are
## hospitals and clinics, and "building_shapes" and "building_details", what was picked
## for single buildings (see BuildingDetails).

signal tile_loaded(at: Vector2i, bytes: PackedByteArray, ok: bool, extras: Dictionary)

## Lists in a tile's extras that can have thousands of rows, and how many to read at once.
const LISTS := ["buildings", "fences", "places", "street"]
const ROWS_AT_ONCE := 100
const TILEJSON := "https://tiles.openfreemap.org/planet"
const CACHE := "user://map_tiles"
const TIMEOUT := 12.0
## The first to ask for a tile waits for the backend to fetch it.
const PARTS_TIMEOUT := 25.0
## Someone who goes without a tile, or part of one, has other streets than the rest of
## the game, so the backend is asked again before giving up.
const TRIES := 3
const RETRY_WAIT := 1.0
## Downloads at once. More would slow the first tiles down.
const PARALLEL := 2

var _template := ""
## Where this game's tiles are listed. Empty without a backend.
var _game_url := ""
var _queue: Array[Vector2i] = []
var _busy := {}


## Finds where to get tiles, for a game of the backend's if given its id. False when
## there is no network and nothing saved.
func prepare(game := "") -> bool:
	if not game.is_empty():
		_game_url = "%s/api/games/%s/tiles/%d/" % [Backend.url(), game, WorldMap.ZOOM]
		return true
	DirAccess.make_dir_recursive_absolute(CACHE)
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
	var reply := { "ok": false, "bytes": PackedByteArray() }
	var extras := {}
	if _game_url.is_empty():
		reply = await _tile_bytes(at)
	else:
		for i in TRIES:
			var parts := await _parts(at)
			if not parts.is_empty():
				reply = { "ok": true, "bytes": parts.tile }
				extras = await read_extras(parts, FrameBudget.new(get_tree()))
				break
			await get_tree().create_timer(RETRY_WAIT).timeout
	_busy.erase(at)
	tile_loaded.emit(at, reply.bytes, reply.ok, extras)
	_next()


## Each part of a tile as this game has it, by name. Empty unless all of them arrive:
## a tile without its buildings would not match what others see.
func _parts(at: Vector2i) -> Dictionary:
	var listed: Dictionary = await _fetch("%s%d/%d.json" % [_game_url, at.x, at.y], PARTS_TIMEOUT)
	var hashes: Variant = JSON.parse_string(listed.bytes.get_string_from_utf8()) if listed.ok else null
	if not hashes is Dictionary or not hashes.get("tile") is String:
		return {}
	var got := {}
	for part: String in hashes:
		if hashes[part] is String:
			_fetch_part(part, hashes[part], got)
	while got.size() < hashes.values().filter(func(named: Variant) -> bool: return named is String).size():
		await get_tree().process_frame
	return {} if got.values().has(null) else got


## What the full map needs of a tile: { "ok", "bytes", "overture" }. Much less than
## request() gets, and it does not make the backend look up the rest or fix it for the game.
func outlines(at: Vector2i) -> Dictionary:
	if _game_url.is_empty():
		return await _tile_bytes(at)
	var name_of := "%d/%d/%d" % [WorldMap.ZOOM, at.x, at.y]
	var got := await _fetch("%s/api/tiles/%s.pbf" % [Backend.url(), name_of], PARTS_TIMEOUT)
	if got.ok:
		# Has the buildings that OpenStreetMap lacks.
		var reply := await _fetch("%s/api/overture/%s.json" % [Backend.url(), name_of], PARTS_TIMEOUT)
		if reply.ok:
			got.overture = await read_json(reply.bytes.get_string_from_utf8(), FrameBudget.new(get_tree()))
	return got


func _fetch_part(part: String, named: String, into: Dictionary) -> void:
	# The browser keeps these by itself, as what is at one address never changes.
	var reply := await _fetch(Backend.url() + "/api/map/" + named)
	into[part] = reply.bytes if reply.ok else null


## The extras among the parts of a tile, as WorldMap.add_tile() takes them.
static func read_extras(parts: Dictionary, budget: FrameBudget = null) -> Dictionary:
	var extras := {}
	for part: String in parts:
		if part != "tile":
			var json: Variant = await read_json(parts[part].get_string_from_utf8(), budget)
			if json is Dictionary:
				extras[part] = json
	var doors: Variant = extras.get("entrances", {}).get("points")
	extras.entrances = doors.filter(func(point: Variant) -> bool: return point is Array and point.size() >= 2) if doors is Array else []
	return extras


## Reads JSON as JSON.parse_string() does, but the long lists in it a few rows at a time,
## because all the buildings of a city at once would hold up the game.
static func read_json(text: String, budget: FrameBudget = null) -> Variant:
	var short := text
	var lists := {}
	for called: String in LISTS:
		var opening := '"%s":[' % called
		var from := short.find(opening)
		if from < 0:
			continue
		from += opening.length()
		var ends: Array[int] = [short.find('}],"', from), short.find("}]}", from)]
		ends = ends.filter(func(at: int) -> bool: return at >= 0)
		if short[from] != "{" or ends.is_empty():
			continue
		var to: int = ends.min() + 1
		var rows: Variant = await _read_rows(short.substr(from, to - from), budget)
		if rows == null:
			return JSON.parse_string(text) # not laid out as expected
		lists[called] = rows
		short = short.left(from) + short.substr(to)
	var json: Variant = JSON.parse_string(short)
	if json is Dictionary:
		json.merge(lists, true)
	return json


## The objects in a list, given without its brackets. Null when they cannot be read.
static func _read_rows(text: String, budget: FrameBudget) -> Variant:
	const GAP := "},{"
	var rows := []
	var pieces := text.split(GAP)
	var parser := JSON.new()
	var i := 0
	while i < pieces.size():
		# A name can hold what looks like a gap. Then this fails, and more is read at once.
		var upto := i
		var read := false
		while not read:
			if upto >= pieces.size():
				return null
			upto = mini(upto + ROWS_AT_ONCE, pieces.size())
			var part := GAP.join(pieces.slice(i, upto))
			read = parser.parse("[" + ("{" if i > 0 else "") + part + ("}" if upto < pieces.size() else "") + "]") == OK
		rows.append_array(parser.data)
		i = upto
		if budget:
			await budget.check()
	return rows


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
