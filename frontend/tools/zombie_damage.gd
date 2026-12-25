extends "res://tools/model_sculptor.gd"
## Bake alternate skinned surfaces, keeping unchanged faces on the same atlas.
## The skeleton and clothing shader are shared with the original GLB.
const Injury := ZombieModel.Injury
const Paint := preload("res://tools/zombie_paint.gd")

var kind: Zombie.Kind
var paint: Paint
var library: MeshLibrary
var ids: Dictionary
var shoulder: float
var hip: float


## Torn tails pick up the shirt pattern and follow the same joints as the hem.
func fray(hem: Array) -> void:
	var rim: PackedVector3Array = hem[0]
	for i in rim.size():
		var k := (i * 3 + int(kind)) % 7
		if k == 2 or k == 5:
			continue
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		var start := a.lerp(b, 0.12)
		var end := a.lerp(b, 0.75 if k % 2 else 0.48)
		var out := Vector3(start.x, 0, start.z).normalized()
		var tip := start.lerp(end, 0.22 + 0.12 * k) + out * 0.035 - Vector3.UP * (0.048 + 0.015 * k)
		spike(PackedVector3Array([start, end, start.lerp(end, 0.5) + out * 0.012]), tip, _bones_at(hem, i), paint.torso)


func finish(noise_seed: int) -> Dictionary:
	var whole := _faces.duplicate()
	var variants := [whole]
	for injury in range(1, ZombieModel.INJURIES):
		var start := mark()
		var kept: Array[Dictionary] = []
		if injury in [Injury.FLANK, Injury.THIGH]:
			_gouge(whole, kept, injury == Injury.FLANK)
		else:
			_sever(whole, kept, injury)
		kept.append_array(_faces.slice(start))
		variants.append(kept)
	var image := _pack_and_paint(noise_seed)
	var size := Vector2(image.get_size())
	for injury in range(1, variants.size()):
		var index := ZombieModel.damage_index(kind, injury)
		library.create_item(index)
		library.set_item_mesh(index, _mesh_of(variants[injury], size, true))
	return {"mesh": _mesh_of(whole, size, true), "image": image}


## Pull the shared corners of a ring inward, including every adjoining face.
## This leaves a closed hollow with the same bone weights as the surrounding skin.
func _gouge(whole: Array, kept: Array[Dictionary], flank: bool) -> void:
	var side := 1.0 if int(kind) % 2 == 0 else -1.0
	var target := paint.torso if flank else paint.leg
	var level := 1.08 if flank else 0.55
	for face: Dictionary in whole:
		if face.paint != target:
			kept.append(face)
			continue
		var points: Array = face.points.duplicate()
		var changed := false
		for i in points.size():
			var p: Vector3 = points[i]
			if absf(p.y - level) > (0.061 if flank else 0.001) or p.x * side <= 0:
				continue
			if flank:
				p.x *= 0.38 if p.z < 0 else 0.52
				p.z *= 0.56
			elif p.z < 0.0 or absf(p.x) > hip:
				p.x = lerpf(p.x, side * hip, 0.57)
				p.z *= 0.26
			else:
				continue
			points[i] = p
			changed = true
		if changed:
			var inside: Vector3 = _average(PackedVector3Array(points)) - face.normal
			_add_face(points, face.weights.duplicate(), inside, paint.wound)
		else:
			kept.append(face)


## Keep both planted legs on walkers and both reaching arms on crawlers.
func _sever(whole: Array, kept: Array[Dictionary], injury: int) -> void:
	var leg := kind == Zombie.Kind.CRAWLER
	var side := "L" if injury == Injury.LEFT else "R"
	var root := ("thigh." if leg else "upper_arm.") + side
	var removed := [ids[root], ids[("shin." if leg else "forearm.") + side], ids[("foot." if leg else "hand.") + side]]
	for face: Dictionary in whole:
		if face.weights[0].keys()[0] not in removed:
			kept.append(face)
	var sign_x := -1.0 if side == "L" else 1.0
	var x := sign_x * (hip if leg else shoulder)
	var y := 0.9 if leg else 1.37
	var width := 0.065 if leg else (0.094 if shoulder > 0.25 else 0.069)
	var bones := {ids[root]: 1.0}
	var end := y - (0.29 if injury == Injury.LOWER_RIGHT else 0.048)
	var top := hexagon(Vector3(x * 0.87, y + 0.059, 0), width * 0.55, width * 0.65)
	var joint := hexagon(Vector3(x, y, 0), width, width)
	var torn := hexagon(Vector3(x, end, 0), width * 0.81, width * 0.88)
	for i in torn.size():
		torn[i].y -= [0.035, 0.006, 0.019, 0.052, 0.012, 0.0][i]
	loft([[top, bones], [joint, bones], [torn, bones]], paint.leg if leg else paint.arm, true, false)
	var core := hexagon(Vector3(x, end - 0.04, 0), width * 0.48, width * 0.52)
	loft([[torn, bones], [core, bones]], paint.wound, false)
	var splinter := hexagon(Vector3(x, end - 0.025, 0), 0.016, 0.015)
	spike(splinter, Vector3(x + 0.012, end - 0.094, -0.014), bones, paint.bone)
