class_name ServedGame
extends Node
## The game the player is in, as the backend made it. Everyone in one game gets the
## same seed, the same starting place, which positions are measured from, and the
## same map data. Its id is in the page's address, so reloading the page or opening
## the address on another device comes back to the same streets.

const TIMEOUT := 10.0
const TRIES := 3

# Kept between runs, because the next game follows from the last one.
static var _last_id := ""
static var _last_lat := 0.0
static var _last_lon := 0.0
static var _last_place := Vector2.INF
## Only the first run on a page joins the game in its address.
static var _has_begun := false
## The game that everyone in the last one goes on to: { "next", "same_map" }.
static var _next := {}

var id := ""
var run_seed := 0
## Plain numbers, since a Vector2 is only good to a meter or so here and every
## phone must have exactly the same.
var lat := 0.0
var lon := 0.0
## How high that place is above sea level, in real meters. Heights in the game are counted
## from there (see Terrain.datum). NAN where the backend does not know.
var ground := NAN
## True when the map is exactly that of the game before, so what was read of it still holds.
var same_map := false
## Seconds since it was made, as the backend counts them, since phones' clocks differ.
var age := 0.0
## True if the game is the one in the page's address, which others may be playing already.
var came_by_link := false
## True if the page's address has a game, but the backend could not be reached to ask for it.
var missed_link := false
var _unreached := false


## Joins the game in the page's address, or else starts one at a place. False
## without a backend, and then the player is on their own.
func begin(place: Vector2) -> bool:
	if Backend.url().is_empty():
		return false
	var found := {}
	if not _has_begun:
		found = await _join(_newest(_id_from_page()))
		came_by_link = found.has("id")
		missed_link = _unreached
	elif not _next.is_empty():
		found = await _join(_newest(_next.next))
		found.same_map = _next.same_map
	_next = {}
	if not found.has("id"):
		var wanted := { "lat": place.x, "lon": place.y }
		if place == _last_place:
			wanted = { "lat": _last_lat, "lon": _last_lon, "after": _last_id }
		found = await _ask(HTTPClient.METHOD_POST, "", JSON.stringify(wanted))
	if not read(found):
		return false
	_has_begun = true
	_last_id = id
	_last_lat = lat
	_last_lon = lon
	_last_place = place
	_name_in_page(id)
	_place_in_page(lat, lon)
	return true


## Joins a game by its id alone, as the game server does. False when there is none.
func join(wanted: String) -> bool:
	return read(await _join(wanted))


## The next run goes on in this game, unless the player goes to another place.
static func go_on_to(next: Dictionary) -> void:
	_next = next if next.get("next") is String and not next.next.is_empty() and next.get("same_map") is bool else {}


## Makes a game at the same place with the same map, for everyone in this one.
func make_next() -> Dictionary:
	return await _ask(HTTPClient.METHOD_POST, "", JSON.stringify({ "lat": lat, "lon": lon, "after": id, "ended": true }))


## Reads the backend's answer. False when it is not a game.
func read(found: Dictionary) -> bool:
	if not (found.get("id") is String and found.get("seed") is float and found.get("lat") is float and found.get("lon") is float):
		return false
	id = found.id
	run_seed = int(found.seed)
	lat = found.lat
	lon = found.lon
	ground = found.ground if found.get("ground") is float else NAN
	same_map = found.get("same_map", false) == true
	age = found.age if found.get("age") is float else 0.0
	return true


## The run is over, so a page reload starts a new one, or the one the others go on to.
static func leave_page() -> void:
	_name_in_page(_next.get("next", ""))


## People may have gone on to another game since the address was made.
static func _newest(wanted: String) -> String:
	return "" if wanted.is_empty() else wanted + "/newest"


func _join(wanted: String) -> Dictionary:
	return {} if wanted.is_empty() else await _ask(HTTPClient.METHOD_GET, "/" + wanted)


## The backend's answer, or nothing. A game that is gone is not asked for again.
func _ask(method: HTTPClient.Method, path: String, body := "") -> Dictionary:
	for i in TRIES:
		var request := HTTPRequest.new()
		request.timeout = TIMEOUT
		# Browsers unpack gzip themselves, and unpacking it again fails.
		request.accept_gzip = not OS.has_feature("web")
		add_child(request)
		var reply := [HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray()]
		if request.request(Backend.url() + "/api/games" + path, ["Content-Type: application/json"], method, body) == OK:
			reply = await request.request_completed
		request.queue_free()
		if reply[0] == HTTPRequest.RESULT_SUCCESS:
			var json: Variant = JSON.parse_string(reply[3].get_string_from_utf8())
			return json if reply[1] == 200 and json is Dictionary else {}
		push_warning("Asking for a game failed (%d)" % reply[0])
	_unreached = true
	return {}


static func _id_from_page() -> String:
	if not OS.has_feature("web"):
		return ""
	var found: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('game')")
	# Only what an id can hold, as it becomes part of an address.
	return found if found is String and ("_" + found).is_valid_ascii_identifier() else ""


static func _name_in_page(which: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""(() => {
			const query = new URLSearchParams(location.search);
			query.delete('game');
			if ('%s') query.set('game', '%s');
			history.replaceState(null, '', query.size ? '?' + query : location.pathname);
		})()""" % [which, which])


## So that the next run of someone who came by another's link starts in the same town,
## and so does a link to a game that is long gone.
static func _place_in_page(at_lat: float, at_lon: float) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""(() => {
			const query = new URLSearchParams(location.search);
			query.set('lat', '%.6f');
			query.set('lon', '%.6f');
			history.replaceState(null, '', '?' + query);
		})()""" % [at_lat, at_lon])
