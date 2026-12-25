class_name SupplyMotion
extends RefCounted
## Staged, eye-relative choreography in skeleton meters. Contact points on the
## props drive the support wrist, not a second unrelated animation track.

const REST := Vector3(.20, -.17, -.39)
const DOWN := Vector3(.20, -.42, -.23)
const LEFT_REST := Vector3(-.24, -.43, -.16)
# Between the pads of the index finger and thumb in HandPoses.supply_pinch.
const PINCH := Vector3(.078, -.088, -.029)
const SPOON_BOWL := Vector3(.126, -.084, -.029)


static func _wrist(at: Vector3, pitch := 0.0, roll := 0.0, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)) * Basis(Vector3.RIGHT, PI / 2), at)


static func _path(keys: Array, t: float) -> Transform3D:
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if t <= b[0]:
			return (a[1] as Transform3D).interpolate_with(b[1], smoothstep(a[0], b[0], t))
	return keys[-1][1]


static func _prop_pose(id: String, at: Vector3, pitch := 0.0, roll := 0.0, yaw := 0.0, anchor := Vector3.ZERO) -> Transform3D:
	var basis := Basis.from_euler(Vector3(pitch, yaw, roll)).scaled(Vector3.ONE * SupplyModels.SCALE)
	return Transform3D(basis, at - basis * anchor) * SupplyModels.grip_transform(id).affine_inverse()


static func medical(id: String) -> bool:
	return id in ["bandages", "bandaids", "dressing"]


static func right(id: String, point: float) -> Transform3D:
	var t := maxf(point, 0.0)
	var rest := _wrist(REST, .08, -.08, -.12)
	var down := _wrist(DOWN, -.15, -.10, 0)
	var show := _wrist(Vector3(.145, -.195, -.40), .10, .06, -.12)
	if id == "water_bottle" or id in SupplyModels.SODAS:
		var water := id == "water_bottle"
		var mouth := Vector3(0, .128 if water else .084, 0)
		var sip := _prop_pose(id, Vector3(.022, -.155, -.13), 1.36, -.08, -.13, mouth)
		var sip_more := _prop_pose(id, Vector3(.013, -.15, -.125), 1.92, -.04, -.10, mouth)
		return _path([[0., rest], [.10, show], [.32, show], [.47, sip],
			[.61, sip], [.75, sip_more], [.82, sip_more], [.93, show], [1., down]], t)
	if id in SupplyModels.FOOD_TINS or id in SupplyModels.SNACK_BAGS:
		var serving := _wrist(Vector3(.155, -.215, -.43), .16, .09, -.13)
		var second := _wrist(Vector3(.15, -.220, -.43), .19, .06, -.13)
		return _path([[0., rest], [.12, serving], [.32, serving], [.58, second],
			[.80, second], [.91, serving], [1., down]], t)
	return _path([[0., rest], [.12, show], [.30, show], [.71, show], [.89, down], [1., down]], t)


static func _contact(target: Vector3, pitch: float, roll: float, yaw: float, anchor := PINCH) -> Transform3D:
	var wrist := _wrist(Vector3.ZERO, pitch, roll, yaw)
	wrist.origin = target - wrist.basis * anchor
	return wrist


static func _on_prop(id: String, point: float, anchor: Vector3, pitch: float, roll: float, yaw: float, finger := PINCH) -> Transform3D:
	return _contact(right(id, point) * SupplyModels.grip_transform(id) * anchor, pitch, roll, yaw, finger)


static func left(id: String, point: float) -> Transform3D:
	var t := maxf(point, 0.0)
	var rest := _wrist(LEFT_REST, .0, -.08, .18)
	var apart := _wrist(Vector3(-.18, -.24, -.32), -.05, .15, -.60)
	if id == "water_bottle":
		var cap_y := SupplyModels.cap_height(t)
		var turns := SupplyModels.cap_turn(t)
		var on_cap := _on_prop(id, t, Vector3(0, cap_y + .006, 0), -.34, -.22 - .25 * sin(turns), -.64)
		var off := _on_prop(id, .32, Vector3(0, SupplyModels.cap_height(.32) + .006, 0), -.34, -.22, -.64)
		if t < .13:
			return _path([[0., rest], [.07, apart], [.13, on_cap]], t)
		if t < .32:
			return on_cap
		return _path([[.32, off], [.40, apart], [.52, rest], [1., rest]], t)
	if id in SupplyModels.SODAS:
		var anchor := Vector3(0, .085, -.001) + Basis(Vector3.RIGHT, SupplyModels.tab_angle(t)) * Vector3(0, .004, -.013)
		var on_tab := _on_prop(id, t, anchor, -.26, -.18, -.68)
		if t < .13:
			return _path([[0., rest], [.07, apart], [.13, on_tab]], t)
		if t < .31:
			return on_tab
		return _path([[.31, _on_prop(id, .31, Vector3(0,.089,-.014), -.26,-.18,-.68)], [.40, apart], [.48, rest]], t)
	if id in SupplyModels.FOOD_TINS:
		var anchor := Vector3(0, .068, -.035) + Basis(Vector3.RIGHT, SupplyModels.lid_angle(t)) * Vector3(0, .008, .04)
		var lid := _on_prop(id, t, anchor, -.3, -.18, -.62)
		if t < .12:
			return _path([[0., rest], [.07, apart], [.12, lid]], t)
		if t < .30:
			return lid
		var last_lid := _on_prop(id, .30, Vector3(0,.068,-.035) + Basis(Vector3.RIGHT, SupplyModels.lid_angle(.30)) * Vector3(0,.008,.04), -.3,-.18,-.62)
		var scoop := _on_prop(id, t, Vector3(-.008, .062, .005), .14, -.32, -.30, SPOON_BOWL)
		var lift := _on_prop(id, t, Vector3(-.01, .112, .01), .16, -.10, -.30, SPOON_BOWL)
		var bite := _contact(Vector3(-.025, -.145, -.19), .12, .05, .11, SPOON_BOWL)
		var mouth := _contact(Vector3(-.015, -.157, -.12), .22, .05, .14, SPOON_BOWL)
		return _path([[.30, last_lid], [.36, rest], [.41, apart], [.46, scoop],
			[.51, lift], [.56, bite], [.60, mouth], [.64, mouth], [.70, lift], [.74, scoop],
			[.79, lift], [.84, bite], [.88, mouth], [.91, mouth], [1., rest]], t)
	if id in SupplyModels.SNACK_BAGS:
		var seam := _on_prop(id, t, Vector3(-.039, .086, .004), -.33, -.21, -.43)
		var torn := _on_prop(id, .29, Vector3(-.075, .105, .014), -.33, -.21, -.43)
		var pick := _on_prop(id, t, Vector3(-.012, .068, .003), -.08, -.34, -.48)
		var lift := _on_prop(id, t, Vector3(-.018, .124, .003), -.04, -.2, -.35)
		var bite := _contact(Vector3(-.025, -.15, -.19), .27, .05, .15)
		var mouth := _contact(Vector3(-.015, -.16, -.12), .35, .05, .15)
		return _path([[0., rest], [.08, apart], [.13, seam], [.21, seam], [.29, torn],
			[.35, apart], [.43, pick], [.49, lift], [.54, bite], [.58, mouth], [.62, mouth],
			[.67, lift], [.72, pick], [.77, lift], [.83, bite], [.87, mouth], [.91, mouth], [1., rest]], t)
	# Present the inside of the arm, with fingers relaxed. The right wrist is
	# subsequently solved against the actual posed left forearm by PlayerJoints.
	var edge := Vector3(-.003, -.012, .038) if id == "bandages" else Vector3(-.008, .042, .005)
	var prep := _on_prop(id, t, edge, -.15, -.24, -.49)
	var pulled := _on_prop(id, .26, edge + Vector3(-.050, .025, 0), -.12, -.24, -.49)
	var arm := _wrist(Vector3(-.062, -.18, -.46), .20, 1.36, -.12)
	var turn := _wrist(Vector3(-.045, -.18, -.45), .15, 1.72, -.12)
	return _path([[0., rest], [.09, apart], [.15, prep], [.20, prep], [.26, pulled],
		[.37, arm], [.50, arm], [.74, turn], [.92, arm], [1., rest]], t)


## Follow the real forearm, so the bandage does not pass through the wrist or
## follow an imaginary second arm when the camera turns.
static func medical_right(id: String, point: float, forearm: Transform3D, wrist: Transform3D) -> Transform3D:
	var ordinary := right(id, point)
	if point < .28 or point > .91:
		return ordinary
	var along := wrist.origin.lerp(forearm.origin, .35)
	var direction := (wrist.origin - forearm.origin).normalized()
	var up := Vector3.UP.slide(direction).normalized()
	var side := direction.cross(up).normalized()
	# The roll travels over the visible face of the arm, while the cloth is
	# laid against the forearm. Never drive the rigid package through it.
	var amount := smoothstep(.42, .77, point)
	var sweep := sin(amount * TAU * (1.35 if id == "bandages" else .65))
	var normal := (up + side * sweep * .64).normalized()
	var contact := along + normal * (.070 if id == "bandages" else .053)
	if id == "bandaids":
		contact += direction * .010
	var apply := _prop_pose(id, contact, -.24, -.76 + .35 * sweep, -.45, Vector3(0, .012, 0))
	var blend := smoothstep(.28, .43, point) * (1.0 - smoothstep(.73, .89, point))
	return ordinary.interpolate_with(apply, blend)


static func right_grip(id: String, point: float) -> String:
	if medical(id) and id != "bandages" and point >= .65:
		return "supply_small" if point < .77 else "empty"
	if id in SupplyModels.SNACK_BAGS or id == "dressing":
		return "supply_bag"
	if id == "bandaids" or id == "bandages":
		return "supply_small"
	return "supply_cylinder"


static func support_grip(id: String, point: float) -> String:
	if point < .07 or point > .94:
		return "empty"
	if medical(id):
		return "supply_pinch" if point < .29 else "supply_arm"
	if id in SupplyModels.FOOD_TINS and point >= .37:
		return "supply_spoon"
	if (id == "water_bottle" and point > .47) or (id in SupplyModels.SODAS and point > .36):
		return "empty"
	return "supply_pinch"


static func food_visible(id: String, point: float) -> bool:
	if id in SupplyModels.FOOD_TINS:
		return point >= .39 and point < .97
	if id == "water_bottle":
		return point >= .32 and point < .53
	return id in SupplyModels.SNACK_BAGS and ((point >= .44 and point < .58) or (point >= .73 and point < .87))


static func spoon_loaded(point: float) -> bool:
	return (point >= .47 and point < .60) or (point >= .75 and point < .88)


## The remote character has a visible mouth behind the first-person camera.
## Only shift the hand that is drinking/eating, after it has left the package.
static func mouth_reach(id: String, point: float, right_hand: bool) -> float:
	if right_hand and (id == "water_bottle" or id in SupplyModels.SODAS):
		return smoothstep(.34, .47, point) * (1.0 - smoothstep(.82, .93, point))
	if not right_hand and (id in SupplyModels.FOOD_TINS or id in SupplyModels.SNACK_BAGS):
		return maxf(smoothstep(.50, .58, point) * (1.0 - smoothstep(.64, .70, point)),
			smoothstep(.78, .87, point) * (1.0 - smoothstep(.91, 1., point)))
	return 0.0
