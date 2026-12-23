class_name Backend
## Where the game's backend is. In a browser it sits beside the page, under
## /api. Other builds have none unless this variable says where, such as
## http://127.0.0.1:8070, and go to map services directly.

const VARIABLE := "DEAD_FRONTIER_BACKEND"


static func url() -> String:
	if not OS.has_feature("web"):
		return OS.get_environment(VARIABLE)
	var origin: Variant = JavaScriptBridge.eval("location.origin")
	return origin if origin is String and origin.begins_with("http") else ""
