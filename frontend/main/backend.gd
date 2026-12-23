class_name Backend
## Where the game's backend is. In a browser it sits beside the page, under
## /api. Other builds have none yet, so they go to map services directly.


static func url() -> String:
	if not OS.has_feature("web"):
		return ""
	var origin: Variant = JavaScriptBridge.eval("location.origin")
	return origin if origin is String and origin.begins_with("http") else ""
