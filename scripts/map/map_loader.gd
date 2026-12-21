class_name MapLoader
extends Node
## Downloads OpenStreetMap buildings and roads as vector tiles from OpenFreeMap,
## which is free and needs no key. Tiles are kept on the device afterwards.

const TILEJSON := "https://tiles.openfreemap.org/planet"
const CACHE := "user://map_tiles"
const TIMEOUT := 12.0
const LAYERS := ["building", "transportation"]


## Returns the map, or null when it cannot be loaded.
func load_area(lat: float, lon: float, half: float) -> MapData:
	DirAccess.make_dir_recursive_absolute(CACHE)
	var template := await _tile_url_template()
	if template.is_empty():
		return null
	var tiles: Array[Dictionary] = []
	for at in MapData.tiles_around(lat, lon, half):
		var bytes := await _tile_bytes(template, at)
		if bytes.is_empty():
			return null
		tiles.append({ "x": at.x, "y": at.y, "tile": VectorTile.decode(bytes, PackedStringArray(LAYERS)) })
	return MapData.from_tiles(tiles, lat, lon, half)


## The address of the newest tiles, like ".../planet/20261214_190122_pt/{z}/{x}/{y}.pbf".
## The weekly version is part of it, so a new week downloads fresh tiles.
func _tile_url_template() -> String:
	var saved := CACHE + "/template.txt"
	var reply := await _fetch(TILEJSON)
	var json: Variant = JSON.parse_string(reply.get_string_from_utf8()) if not reply.is_empty() else null
	if json is Dictionary and json.get("tiles") is Array and not json.tiles.is_empty():
		var template: String = json.tiles[0]
		FileAccess.open(saved, FileAccess.WRITE).store_string(template)
		return template
	# Offline, but tiles from an earlier visit may be enough.
	return FileAccess.get_file_as_string(saved) if FileAccess.file_exists(saved) else ""


func _tile_bytes(template: String, at: Vector2i) -> PackedByteArray:
	var url := template.replace("{z}", str(MapData.ZOOM)).replace("{x}", str(at.x)).replace("{y}", str(at.y))
	var path := CACHE + "/" + url.md5_text() + ".pbf"
	if FileAccess.file_exists(path):
		return FileAccess.get_file_as_bytes(path)
	var bytes := await _fetch(url)
	if not bytes.is_empty():
		FileAccess.open(path, FileAccess.WRITE).store_buffer(bytes)
	return bytes


func _fetch(url: String) -> PackedByteArray:
	var request := HTTPRequest.new()
	request.timeout = TIMEOUT
	add_child(request)
	if request.request(url) != OK:
		request.queue_free()
		return PackedByteArray()
	var reply: Array = await request.request_completed
	request.queue_free()
	if reply[0] != HTTPRequest.RESULT_SUCCESS or reply[1] != 200:
		push_warning("Map download failed (%d, HTTP %d): %s" % [reply[0], reply[1], url])
		return PackedByteArray()
	return reply[3]
