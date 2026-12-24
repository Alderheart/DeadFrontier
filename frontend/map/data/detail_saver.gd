class_name DetailSaver
extends Node
## Saves what was picked for a building with the backend, for every game from now on.

const TIMEOUT := 10.0
const LOCKED := "This device can't change buildings yet. On the admin site, open Buildings, make a link and open it on this device."


## Changes one of BuildingDetails.FIELDS of the building at a place, [lon, lat]. Empty
## as a value goes back to what the map says. Returns { "details" } with all that is
## saved about the building, or { "problem" } with words for the player.
func save(at: Array, field: String, value: String) -> Dictionary:
	if Backend.url().is_empty():
		return { "problem": "Buildings can only be changed while online." }
	if AdminKey.get_own().is_empty():
		return { "problem": LOCKED }
	var request := HTTPRequest.new()
	request.timeout = TIMEOUT
	# Browsers unpack gzip themselves, and unpacking it again fails.
	request.accept_gzip = not OS.has_feature("web")
	add_child(request)
	var body := JSON.stringify({ "at": at, "change": { field: null if value.is_empty() else value } }, "", true, true)
	var reply := [HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray()]
	if request.request(Backend.url() + "/api/buildings", ["Content-Type: application/json", "Authorization: Bearer " + AdminKey.get_own()], HTTPClient.METHOD_PUT, body) == OK:
		reply = await request.request_completed
	request.queue_free()
	if reply[1] == 403:
		return { "problem": LOCKED }
	var json: Variant = JSON.parse_string(reply[3].get_string_from_utf8()) if reply[1] == 200 else null
	if not json is Dictionary or not json.get("building") is Dictionary:
		return { "problem": "That was not saved. Check the connection and try again." }
	return { "details": BuildingDetails.read(json.building) }
