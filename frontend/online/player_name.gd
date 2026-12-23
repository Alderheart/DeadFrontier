class_name PlayerName
## What the others call the player, kept in this browser. It is not a proof of who
## someone is: two people may have the same.

const LONGEST := 16

static var _name := ""
static var _is_read := false


static func get_own() -> String:
	if not _is_read:
		_is_read = true
		var settings := ConfigFile.new()
		settings.load(TouchControls.SETTINGS)
		_name = clean(settings.get_value("player", "name", ""))
	return _name


static func set_own(text: String) -> void:
	_name = clean(text)
	_is_read = true
	var settings := ConfigFile.new()
	settings.load(TouchControls.SETTINGS) # keeps whatever else is in it
	settings.set_value("player", "name", _name)
	settings.save(TouchControls.SETTINGS)


## Only what fits over a head. Someone else may have sent it.
static func clean(sent: Variant) -> String:
	return sent.strip_escapes().strip_edges().left(LONGEST).strip_edges() if sent is String else ""
