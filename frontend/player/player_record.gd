class_name PlayerRecord
extends Node
## Keeps the player's health, energy, thirst and hunger in the backend, so that
## reloading the page carries on with them. Without a backend, or if it does not
## answer, the game plays on with the numbers in player.gd and saves nothing.

signal _answered

## Seconds between saves. Energy changes all the time, so not at every change.
const SAVE_EVERY := 5.0
const TIMEOUT := 10.0
## Starting up can stall a slow phone past the timeout, so one miss is not the end.
const TRIES := 3

## Says which player this is. There are no accounts, so it is made up once and
## kept in this browser.
static var _id := ""
## The backend's maximums and rates, by vital. Kept between runs.
static var _rules := {}
## Only the first run on a page carries on from what was saved. Later ones come
## after dying or going to another place, and start fresh.
static var _has_begun := false

var player: Player

var _saved := {}
var _asking := false
var _sending := false
var _send_again := false
var _since_save := 0.0


func _ready() -> void:
	set_process(false)


## Asks the backend for this player. begin() waits for the answer.
func fetch() -> void:
	if Backend.url().is_empty() or (_has_begun and not _rules.is_empty()):
		return
	_asking = true
	for i in TRIES:
		var reply := await _request(HTTPClient.METHOD_GET)
		if reply[0] == HTTPRequest.RESULT_SUCCESS and reply[1] == 200:
			read(reply[3].get_string_from_utf8())
			break
	_asking = false
	_answered.emit()


## Reads the backend's answer: { "vitals": { "health": { "head": { "max": ... } } }, "saved": { "health": { "head": ... } } }.
func read(text: String) -> void:
	var json: Variant = JSON.parse_string(text)
	if json is Dictionary and json.get("vitals") is Dictionary:
		_rules = json.vitals
		_saved = json.saved if json.get("saved") is Dictionary else {}


## Only the rules are wanted, for a game server. Nothing is kept in a file.
static func be_nobody() -> void:
	_id = Crypto.new().generate_random_bytes(16).hex_encode()


## The backend's maximums and rates, once fetch() has them.
static func rules() -> Dictionary:
	return _rules


## Gives the player what was saved, and saves from now on.
func begin() -> void:
	if _asking:
		await _answered
	player.use_vitals(_rules, {} if _has_begun else _saved)
	_has_begun = true
	player.died.connect(save)
	set_process(_can_save())


## Without an answer this run is not saved, or it would replace values that the
## backend has and this page never saw.
func _can_save() -> bool:
	return not Backend.url().is_empty() and not _rules.is_empty()


func _process(delta: float) -> void:
	_since_save += delta
	if _since_save >= SAVE_EVERY and player.health > 0.0:
		save()


## Sends the player's values. One at a time, so an older one never lands last.
func save() -> void:
	_since_save = 0.0
	if not _can_save():
		return
	if _sending:
		_send_again = true
		return
	_sending = true
	await _request(HTTPClient.METHOD_PUT, JSON.stringify(player.vitals()))
	_sending = false
	if _send_again:
		_send_again = false
		save()


func _request(method: HTTPClient.Method, body := "") -> Array:
	var request := HTTPRequest.new()
	request.timeout = TIMEOUT
	# Browsers unpack gzip themselves, and unpacking it again fails.
	request.accept_gzip = not OS.has_feature("web")
	add_child(request)
	var reply := [HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray()]
	if request.request("%s/api/players/%s" % [Backend.url(), _player_id()], ["Content-Type: application/json"], method, body) == OK:
		reply = await request.request_completed
	request.queue_free()
	if reply[0] != HTTPRequest.RESULT_SUCCESS or reply[1] != 200:
		push_warning("The player's record failed (%d, HTTP %d)" % [reply[0], reply[1]])
	return reply


static func _player_id() -> String:
	if _id.is_empty():
		var settings := ConfigFile.new()
		settings.load(TouchControls.SETTINGS) # keeps whatever else is in it
		var kept: Variant = settings.get_value("player", "id", "")
		if kept is String and kept.length() == 32 and kept.is_valid_hex_number():
			_id = kept
		else:
			_id = Crypto.new().generate_random_bytes(16).hex_encode()
			settings.set_value("player", "id", _id)
			settings.save(TouchControls.SETTINGS)
	return _id
