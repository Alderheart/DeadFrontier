class_name AdminKey
## Lets this device change the world for everyone, such as what a building is. A link
## made on the admin site brings it, and the browser keeps it. Everything else in the
## admin menu works without.

## For a build that is not in a browser.
const VARIABLE := "DEAD_FRONTIER_ADMIN_KEY"

static var _key := ""
static var _is_read := false


static func get_own() -> String:
	if not _is_read:
		_is_read = true
		var settings := ConfigFile.new()
		settings.load(TouchControls.SETTINGS)
		_key = str(settings.get_value("admin", "key", OS.get_environment(VARIABLE)))
	return _key


## Keeps the key in the page's address, if there is one, and takes it out of there so
## that it is not passed on with the address. True if there was one.
static func take_from_page() -> bool:
	if not OS.has_feature("web"):
		return false
	var found: Variant = JavaScriptBridge.eval("""(() => {
		const key = (location.hash.match(/^#admin=([0-9a-f]{32})$/) || [])[1];
		if (key) history.replaceState(null, '', location.pathname + location.search);
		return key || '';
	})()""")
	if not found is String or found.is_empty():
		return false
	_key = found
	_is_read = true
	var settings := ConfigFile.new()
	settings.load(TouchControls.SETTINGS) # keeps whatever else is in it
	settings.set_value("admin", "key", _key)
	settings.save(TouchControls.SETTINGS)
	return true
