class_name SupplyMotion
extends RefCounted
## Wrist paths seen from the eye in skeleton meters. The same normalized progress
## is sent to friends. Separate paths for opening, eating, drinking and treatment.

const REST := Vector3(.175, -.185, -.37)
const LEFT_REST := Vector3(-.25, -.48, -.12)

static func _wrist(at: Vector3, pitch := 0.0, roll := 0.0, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)) * Basis(Vector3.RIGHT, PI / 2), at)


## Curves ease in and out of each gesture, without sudden wrist turns.
static func _path(keys: Array, t: float) -> Transform3D:
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if t <= b[0]:
			var share := smoothstep(a[0], b[0], t)
			return _wrist(a[1], a[2], a[3], a[4]).interpolate_with(_wrist(b[1], b[2], b[3], b[4]), share)
	var last: Array = keys[-1]
	return _wrist(last[1], last[2], last[3], last[4])


## New flavors have their own model and the gesture of their packaging.
static func _motion_kind(id: String) -> String:
	if id in SupplyModels.SODAS:
		return "soda"
	if SupplyModels.has_morsel(id):
		return "food"
	return id


static func right(id: String, point: float) -> Transform3D:
	var t := maxf(point, 0.0)
	var start := [0.0, REST, 0.10, -.08, -.12]
	var end := [1.0, REST, 0.10, -.08, -.12]
	match _motion_kind(id):
		"water_bottle":
			return _path([start, [.16, Vector3(.10, -.23, -.34), .08, 0.08, 0.0],
				[.31, Vector3(.10, -.21, -.29), .24, .05, .0],
				[.45, Vector3(.12, -.14, -.26), +.85, .12, .12],
				[.67, Vector3(.10, -.14, -.27), 1.14, .08, .06],
				[.79, Vector3(.13, -.22, -.31), -.25, .05, -.08], end], t)
		"soda":
			return _path([start, [.15, Vector3(.095, -.20, -.34), -.05, .04, -.06],
				[.30, Vector3(.075, -.18, -.30), .20, .08, .0],
				[.45, Vector3(.08, -.11, -.21), .80, .08, .10],
				[.68, Vector3(.07, -.10, -.22), 1.10, .07, .08],
				[.83, Vector3(.13, -.19, -.31), .08, -.05, -.08], end], t)
		"food":
			return _path([start, [.20, Vector3(.07, -.24, -.36), -.08, .10, -.18],
				[.35, Vector3(.07, -.27, -.36), -.10, .13, -.2],
				[.55, Vector3(.10, -.24, -.34), .09, .15, -.15],
				[.76, Vector3(.07, -.25, -.36), -.06, .12, -.18], end], t)
		"bandaids":
			return _path([start, [.14, Vector3(.07, -.22, -.32), -.20, .16, 0.0],
				[.32, Vector3(-.11, -.22, -.37), -.45, .65, -.20],
				[.51, Vector3(-.16, -.23, -.39), -.40, .35, -.10],
				[.68, Vector3(-.16, -.23, -.38), -.45, .38, -.10],
				[.83, Vector3(.03, -.25, -.34), .0, .2, .0], end], t)
		_:
			return _path([start, [.18, Vector3(.07, -.22, -.35), -.16, .16, 0.0],
				[.37, Vector3(-.12, -.23, -.36), -.30, .65, -.2],
				[.52, Vector3(-.14, -.29, -.31), -.8, -.35, -.55],
				[.67, Vector3(-.06, -.22, -.37), -.3, .55, .1],
				[.83, Vector3(.03, -.25, -.34), .0, .2, .0], end], t)


static func left(id: String, point: float) -> Transform3D:
	var t := maxf(point, 0.0)
	var start := [0.0, LEFT_REST, .10, .1, .10]
	var end := [1.0, LEFT_REST, .10, .1, .10]
	match _motion_kind(id):
		"water_bottle":
			return _path([start, [.13, Vector3(.025, -.10, -.36), -.65, .1, -.42],
				[.25, Vector3(.035, -.095, -.32), -.65, -.55, -.35],
				[.37, Vector3(-.12, -.32, -.25), .15, .25, .15], end], t)
		"soda":
			return _path([start, [.13, Vector3(.02, -.13, -.34), -.55, .28, -.35],
				[.21, Vector3(.035, -.11, -.31), -.85, -.10, -.28],
				[.32, Vector3(.005, -.17, -.30), -.35, .20, -.15],
				[.43, Vector3(-.14, -.33, -.24), .12, .12, .1], end], t)
		"food":
			return _path([start, [.14, Vector3(-.018, -.15, -.36), -.55, .25, -.35],
				[.29, Vector3(.005, -.16, -.36), -.65, -.1, -.25],
				[.40, Vector3(.015, -.21, -.35), -.25, .1, -.35],
				[.53, Vector3(-.05, -.075, -.15), 1.10, .15, .25],
				[.64, Vector3(.025, -.19, -.36), -.3, .1, -.4],
				[.77, Vector3(-.045, -.075, -.16), 1.1, .15, .25],
				[.87, Vector3(-.14, -.27, -.27), .3, .2, .0], end], t)
		_:
			return _path([start, [.18, Vector3(-.12, -.23, -.39), -.15, -.65, .15],
				[.41, Vector3(-.17, -.20, -.42), -.15, -.80, .10],
				[.72, Vector3(-.15, -.21, -.40), -.15, -.75, .20], end], t)


static func support_grip(id: String, point: float) -> String:
	if point < .08 or point > .90:
		return "empty"
	return "pinch" if _motion_kind(id) in ["water_bottle", "soda", "food", "bandaids"] else "empty"


static func food_visible(id: String, point: float) -> bool:
	if id in SupplyModels.FOOD_TINS:
		return point >= .37 and point < .86
	return id in SupplyModels.SNACK_BAGS and ((point >= .43 and point < .53) or (point >= .66 and point < .77))
