class_name Geocoder
extends Node
## Turns an address into a place on Earth. Our backend does the lookup when it
## can. Otherwise this asks OpenStreetMap's Nominatim, with Photon as a backup.
## "lat, lon" typed as numbers is used as it is.

const NOMINATIM := "https://nominatim.openstreetmap.org/search?format=jsonv2&limit=1&q="
const PHOTON := "https://photon.komoot.io/api/?limit=1&q="
const TIMEOUT := 10.0


## { "ok": bool, "lat": float, "lon": float, "name": String }
func find(text: String) -> Dictionary:
	var query := text.strip_edges()
	var numbers := query.replace(";", ",").split(",")
	if numbers.size() == 2 and numbers[0].strip_edges().is_valid_float() and numbers[1].strip_edges().is_valid_float():
		var at_lat := numbers[0].strip_edges().to_float()
		var at_lon := numbers[1].strip_edges().to_float()
		if absf(at_lat) <= 85.0 and absf(at_lon) <= 180.0:
			return { "ok": true, "lat": at_lat, "lon": at_lon, "name": "%.5f, %.5f" % [at_lat, at_lon] }
	if query.is_empty():
		return { "ok": false }
	var backend := Backend.url()
	if not backend.is_empty():
		var reply: Variant = await _get_json(backend + "/api/geocode?q=" + query.uri_encode())
		if reply is Dictionary and reply.has("lat"):
			return { "ok": true, "lat": float(reply.lat), "lon": float(reply.lon), "name": str(reply.get("name", query)) }
	var json: Variant = await _get_json(NOMINATIM + query.uri_encode())
	if json is Array and not json.is_empty() and json[0] is Dictionary:
		var hit: Dictionary = json[0]
		return { "ok": true, "lat": str(hit.lat).to_float(), "lon": str(hit.lon).to_float(), "name": str(hit.get("display_name", query)) }
	json = await _get_json(PHOTON + query.uri_encode())
	if json is Dictionary and json.get("features") is Array and not json.features.is_empty():
		var feature: Dictionary = json.features[0]
		var where: Array = feature.geometry.coordinates
		var props: Dictionary = feature.get("properties", {})
		var parts := []
		for key in ["name", "housenumber", "street", "city", "state", "country"]:
			if props.has(key):
				parts.append(str(props[key]))
		return { "ok": true, "lat": float(where[1]), "lon": float(where[0]), "name": ", ".join(PackedStringArray(parts)) if parts else query }
	return { "ok": false }


func _get_json(url: String) -> Variant:
	var request := HTTPRequest.new()
	request.timeout = TIMEOUT
	add_child(request)
	if request.request(url, ["Accept: application/json"]) != OK:
		request.queue_free()
		return null
	var reply: Array = await request.request_completed
	request.queue_free()
	if reply[0] != HTTPRequest.RESULT_SUCCESS or reply[1] != 200:
		if reply[1] == 404:
			return null
		push_warning("Address lookup failed (%d, HTTP %d)" % [reply[0], reply[1]])
		return null
	return JSON.parse_string(reply[3].get_string_from_utf8())
