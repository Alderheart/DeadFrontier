extends SceneTree
## Makes the player and zombie models in res://models, and the hammer's texture in res://items/models. Run:
##   tools/godot.sh --script res://tools/make_characters.gd
##   tools/godot.sh --import
##
## Each .glb holds a flat-faced mesh, a skeleton and its animations, and opens in
## Blender. The matching .png is its pixel-art texture, used by the .tres material.
## Characters are 1.8 m tall and face -Z. Edit shapes and colours in `_player`
## and `_zombie`, and movement in the `..._pose` functions.

const Sculptor := preload("res://tools/model_sculptor.gd")

## name: [parent, position at rest]. Every bone is unrotated at rest, with arms
## and legs hanging straight down. ".R" is the character's right, +X.
const BONES := {
	"hips": ["", Vector3(0, 0.92, 0)],
	"spine": ["hips", Vector3(0, 1.0, 0)],
	"chest": ["spine", Vector3(0, 1.16, 0)],
	"head": ["chest", Vector3(0, 1.47, 0.01)],
	"upper_arm.R": ["chest", Vector3(0.21, 1.37, 0)],
	"forearm.R": ["upper_arm.R", Vector3(0.21, 1.10, 0)],
	"hand.R": ["forearm.R", Vector3(0.21, 0.84, 0)],
	"upper_arm.L": ["chest", Vector3(-0.21, 1.37, 0)],
	"forearm.L": ["upper_arm.L", Vector3(-0.21, 1.10, 0)],
	"hand.L": ["forearm.L", Vector3(-0.21, 0.84, 0)],
	"thigh.R": ["hips", Vector3(0.095, 0.90, 0)],
	"shin.R": ["thigh.R", Vector3(0.095, 0.49, 0)],
	"foot.R": ["shin.R", Vector3(0.095, 0.09, 0)],
	"thigh.L": ["hips", Vector3(-0.095, 0.90, 0)],
	"shin.L": ["thigh.L", Vector3(-0.095, 0.49, 0)],
	"foot.L": ["shin.L", Vector3(-0.095, 0.09, 0)],
}
const ARM_BONES := ["upper_arm.R", "forearm.R", "hand.R", "upper_arm.L", "forearm.L", "hand.L"]
const SIDES := {"R": 1.0, "L": -1.0}
## The ball of the foot, which it rolls over, from the ankle.
const BALL := Vector3(0, -0.09, -0.12)

const KEYS_PER_LOOP := 20
## As long as PlayerModel.DYING_TIME.
const DYING_SECONDS := 1.3

# Pixel-art palettes, dark to light.
const SKIN := ["8a5a40", "a8714f", "c58d67", "dba67e", "ebbf98"]
const HAIR := ["23160f", "33211a", "463024", "5c4030"]
const JACKET := ["1c3a63", "254d82", "2f62a3", "3f79c0", "5b95d8"]
const JACKET_TRIM := ["131f33", "1b2c47", "24395a"]
const LEATHER := ["2e2018", "412d21", "573d2c", "6d4f39"]
const TROUSERS := ["4c4433", "605640", "756a4f", "8b7f61"]
const CANVAS := ["6b4a22", "86602d", "a3783a", "bd9149", "d3aa60"]
const RUBBER := ["8f8a7e", "aaa598"]
const RUBBER_GRIP := ["5e1716", "7d201d", "9c2b25"]
const STEEL := ["4b515b", "69717d", "8b939e", "b0b7bf", "d2d7db"]
const METAL := ["1d1f24", "2b2e35", "3d424b", "5a606b"]
const ROT := ["3f5236", "546b45", "6c8757", "86a36b", "a3bd83"]
const ROT_HAIR := ["1c1a17", "2b2722", "3b362e"]
const SHIRT := ["5a4238", "765748", "93705c", "ad8a73", "c4a48b"]
const JEANS := ["232a38", "303a4c", "3f4c61", "516078"]
const BLOOD := ["4a0d10", "6b1417", "8c1f20"]
const BONE := ["b7ab8c", "d6cbab"]

var _ids := {}


func _init() -> void:
	for bone: String in BONES:
		_ids[bone] = _ids.size()
	_player()
	_zombie()
	quit()


# --- Painting ---

## Picks a colour from a palette: 0 is darkest and 1 lightest, plus some grain.
func _shade(palette: Array, light: float, noise: float, grain := 0.3) -> Color:
	var v := light + (noise - 0.5) * grain
	return Color(palette[clampi(int(v * palette.size()), 0, palette.size() - 1)])


## Blotches a few pixels wide, the same everywhere on the body, from 0 to 1.
func _blotch(p: Vector3, scale: float, seed_value: float) -> float:
	var q := p * scale
	var v := sin(q.x * 1.7 + seed_value) * cos(q.y * 1.3 + seed_value * 2.1) + sin(q.z * 1.9 + q.y * 0.8 + seed_value * 0.7)
	return clampf(v / 4.0 + 0.5, 0.0, 1.0)


func _on(bone: String) -> Dictionary:
	return {_ids[bone]: 1.0}


func _between(a: String, b: String) -> Dictionary:
	return {_ids[a]: 0.5, _ids[b]: 0.5}


# --- The player ---

func _player() -> void:
	var s := Sculptor.new()
	var jacket := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y < 0.92:
			return _shade(JACKET_TRIM, 0.5, noise)
		if p.y > 1.42 and n.y < 0.95:
			return _shade(JACKET_TRIM, 0.7, noise) # collar
		if n.z < 0.3 and absf(absf(p.x) - 0.115) < 0.022 and p.y > 1.1:
			return _shade(LEATHER, 0.6, noise) # backpack straps
		if n.z < -0.5 and absf(p.x) < 0.017:
			return _shade(METAL, 0.8, noise) # zip
		if n.z < -0.4 and absf(p.y - 1.03) < 0.017 and absf(p.x) > 0.05:
			return _shade(JACKET_TRIM, 0.6, noise) # pockets
		return _shade(JACKET, 0.3 + (p.y - 0.9) * 0.75, noise)
	_torso(s, [[0.84, 0.200, 0.145, 0.140], [0.96, 0.172, 0.120, 0.115], [1.08, 0.150, 0.105, 0.100],
		[1.24, 0.185, 0.130, 0.115], [1.36, 0.200, 0.125, 0.115], [1.43, 0.135, 0.085, 0.095], [1.49, 0.075, 0.070, 0.075]], jacket)

	var face := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.5 and absf(p.y - 1.655) < 0.016 and absf(absf(p.x) - 0.045) < 0.017:
			return Color("1b1412") # eyes
		if n.z < -0.4 and absf(p.y - 1.565) < 0.015 and absf(p.x) < 0.032:
			return _shade(SKIN, 0.1, noise) # mouth
		if p.y < 1.58:
			return _shade(SKIN, 0.38, noise) # stubble
		return _shade(SKIN, 0.7, noise)
	_head(s, face)
	var hair := func(p: Vector3, _n: Vector3, noise: float) -> Color:
		return _shade(HAIR, 0.3 + (p.y - 1.62) * 1.9, noise, 0.6)
	var head := _on("head")
	# A swept, angular haircut: a faceted shell with tufts.
	s.loft([
		[_tilted(Sculptor.octagon(1.62, 0.108, -0.02, 0.125), 0.0), head],
		[_tilted(Sculptor.octagon(1.71, 0.118, 0.105, 0.135), 0.25), head],
		[_tilted(Sculptor.octagon(1.78, 0.105, 0.110, 0.115), 0.15), head],
		[_tilted(Sculptor.octagon(1.825, 0.055, 0.060, 0.060), 0.10), head]], hair)
	s.spike(PackedVector3Array([Vector3(-0.02, 1.72, -0.10), Vector3(0.09, 1.72, -0.09), Vector3(0.05, 1.81, -0.05)]), Vector3(0.075, 1.77, -0.155), head, hair)
	s.spike(PackedVector3Array([Vector3(-0.09, 1.72, -0.09), Vector3(0.02, 1.73, -0.10), Vector3(-0.03, 1.81, -0.05)]), Vector3(-0.035, 1.79, -0.15), head, hair)
	s.spike(PackedVector3Array([Vector3(-0.06, 1.78, 0.02), Vector3(0.05, 1.78, 0.02), Vector3(0.0, 1.77, 0.11)]), Vector3(0.015, 1.865, 0.09), head, hair)

	for side: String in SIDES:
		var sleeve := func(p: Vector3, n: Vector3, noise: float) -> Color:
			if p.y < 0.895:
				return _shade(JACKET_TRIM, 0.6, noise)
			if absf(p.y - 1.10) < 0.045 and n.z > 0.2:
				return _shade(LEATHER, 0.7, noise) # elbow patches
			return _shade(JACKET, 0.35 + (p.y - 0.85) * 0.65, noise)
		_arm(s, side, sleeve, 1.0, 0.86)
		var skin := func(_p: Vector3, _n: Vector3, noise: float) -> Color: return _shade(SKIN, 0.62, noise)
		_fist(s, side, skin)
		var trousers := func(p: Vector3, n: Vector3, noise: float) -> Color:
			if absf(p.y - 0.49) < 0.055 and n.z < -0.2:
				return _shade(LEATHER, 0.75, noise) # knee pads
			if n.x * SIDES[side] > 0.5 and p.y > 0.62 and p.y < 0.76:
				return _shade(TROUSERS, 0.2, noise) # thigh pocket
			return _shade(TROUSERS, 0.35 + p.y * 0.45, noise)
		_leg(s, side, trousers, 1.0)
		var boot := func(p: Vector3, _n: Vector3, noise: float) -> Color:
			if p.y < 0.03:
				return _shade(RUBBER, 0.5, noise)
			return _shade(LEATHER, 0.45 + p.y * 2.0, noise)
		_boot(s, side, boot, true)

	# A backpack with slanted sides, a flap and a bedroll across the top.
	var pack := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y < 0.8 and absf(p.y - 1.27) < 0.017:
			return _shade(CANVAS, 0.05, noise)
		if n.z > 0.4 and absf(absf(p.x) - 0.06) < 0.017 and p.y > 1.14:
			return _shade(LEATHER, 0.6, noise)
		return _shade(CANVAS, 0.3 + (p.y - 1.0) * 1.1, noise)
	var chest := _on("chest")
	s.loft([
		[_shifted(Sculptor.octagon(1.00, 0.115, 0.02, 0.085), 0.10), chest],
		[_shifted(Sculptor.octagon(1.08, 0.145, 0.02, 0.135), 0.10), chest],
		[_shifted(Sculptor.octagon(1.27, 0.140, 0.02, 0.120), 0.10), chest],
		[_shifted(Sculptor.octagon(1.37, 0.095, 0.02, 0.060), 0.10), chest]], pack)
	var roll := func(p: Vector3, _n: Vector3, noise: float) -> Color:
		if absf(absf(p.x) - 0.075) < 0.017:
			return _shade(LEATHER, 0.5, noise)
		return _shade(TROUSERS, 0.75, noise)
	var roll_ring := func(x: float, size: float) -> PackedVector3Array:
		var points := PackedVector3Array()
		for corner: Vector2 in [Vector2(0.5, -1), Vector2(1, 0), Vector2(0.5, 1), Vector2(-0.5, 1), Vector2(-1, 0), Vector2(-0.5, -1)]:
			points.append(Vector3(x, 1.40 + corner.x * size, 0.155 + corner.y * size))
		return points
	s.loft([[roll_ring.call(-0.165, 0.040), chest], [roll_ring.call(-0.140, 0.058), chest],
		[roll_ring.call(0.140, 0.058), chest], [roll_ring.call(0.165, 0.040), chest]], roll)

	var gun := Sculptor.new()
	_pistol(gun)
	var hammer := Sculptor.new()
	_hammer(hammer)

	var animations := {}
	animations["idle-loop"] = _animate(2.8, func(t: float) -> Dictionary: return _player_idle_pose(t))
	# One of each for every way the player can move while aiming ahead, clockwise
	# from forward. "run_aim" is for shooting on the run.
	for i in 8:
		var way := deg_to_rad(i * 45.0)
		animations["walk_%d-loop" % (i * 45)] = _animate(1.0, _player_walk_pose.bind(way))
		animations["run_%d-loop" % (i * 45)] = _animate(1.0, _player_run_pose.bind(way, false))
		animations["run_aim_%d-loop" % (i * 45)] = _animate(1.0, _player_run_pose.bind(way, true))
	# The clips above hold a gun. These are the arms alone, laid over them for
	# everything else. They keep step with the legs.
	for grip: String in ["melee", "empty"]:
		animations["arms_%s_idle-loop" % grip] = _animate(2.8, _player_arms_pose.bind(grip, "idle"), KEYS_PER_LOOP, ARM_BONES)
		for gait: String in ["walk", "run"]:
			animations["arms_%s_%s-loop" % [grip, gait]] = _animate(1.0, _player_arms_pose.bind(grip, gait), KEYS_PER_LOOP, ARM_BONES)
	animations["die"] = _animate(DYING_SECONDS, _player_dying_pose, 40)
	_save("player", s, animations, {"Pistol": gun, "Hammer": hammer})


## Drawn pointing forward from the right wrist, then hung on the hand at rest.
func _pistol(s: Sculptor) -> void:
	var hand := _on("hand.R")
	var slide := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if absf(n.x) > 0.4 and p.z > -0.1 and int(p.z * 64.0) % 2 == 0:
			return _shade(METAL, 0.2, noise) # grip lines
		return _shade(METAL, 0.72 + n.y * 0.2, noise, 0.3)
	var section := func(z: float, bottom: float, top: float, width: float) -> PackedVector3Array:
		var middle := (top + bottom) / 2.0
		return PackedVector3Array([Vector3(width * 0.55, bottom, z), Vector3(width, middle, z), Vector3(width * 0.55, top, z),
			Vector3(-width * 0.55, top, z), Vector3(-width, middle, z), Vector3(-width * 0.55, bottom, z)])
	s.loft([[section.call(-0.035, 0.040, 0.075, 0.018), hand], [section.call(-0.055, 0.030, 0.090, 0.026), hand],
		[section.call(-0.285, 0.036, 0.090, 0.026), hand], [section.call(-0.310, 0.045, 0.078, 0.018), hand]], slide)
	var grip := func(_p: Vector3, _n: Vector3, noise: float) -> Color: return _shade(LEATHER, 0.35, noise)
	s.loft([[Sculptor.hexagon(Vector3(0, -0.055, -0.060), 0.022, 0.030), hand],
		[Sculptor.hexagon(Vector3(0, 0.040, -0.095), 0.022, 0.032), hand]], grip)
	var wrist := Transform3D(Basis(), BONES["hand.R"][1])
	s.transform_from(0, wrist * Transform3D(_pointing_hand().inverse(), Vector3.ZERO))


## A claw hammer, drawn in the hanging right hand: the handle points forward out
## of the thumb side of the fist, and the striking face looks down. With the
## forearm level, that puts the head up and the face forward.
func _hammer(s: Sculptor) -> void:
	var hand := _on("hand.R")
	var handle := func(p: Vector3, _n: Vector3, noise: float) -> Color:
		return _shade(RUBBER_GRIP if p.z > -0.045 else CANVAS, 0.5, noise)
	var steel := func(_p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y < -0.8:
			return _shade(STEEL, 0.95, noise) # the worn striking face
		return _shade(STEEL, 0.5 + n.y * 0.15 - n.z * 0.1, noise, 0.3)
	# A slice across the handle, and one across the head.
	var across := func(z: float, wide: float, tall: float) -> PackedVector3Array:
		var points := PackedVector3Array()
		for corner: Vector2 in [Vector2(0.5, -1), Vector2(1, 0), Vector2(0.5, 1), Vector2(-0.5, 1), Vector2(-1, 0), Vector2(-0.5, -1)]:
			points.append(Vector3(corner.x * wide, corner.y * tall, z))
		return points
	s.loft([[across.call(0.105, 0.016, 0.022), hand], [across.call(0.085, 0.021, 0.028), hand],
		[across.call(-0.045, 0.018, 0.024), hand], [across.call(-0.10, 0.013, 0.017), hand],
		[across.call(-0.285, 0.014, 0.019), hand]], handle)
	var slab := func(y: float, wide: float, deep: float, z := -0.265) -> PackedVector3Array:
		return Sculptor.hexagon(Vector3(0, y, z), wide, deep)
	s.loft([[slab.call(-0.090, 0.028, 0.030), hand], [slab.call(-0.062, 0.030, 0.032), hand],
		[slab.call(-0.050, 0.019, 0.021), hand], [slab.call(-0.028, 0.019, 0.022), hand],
		[slab.call(-0.018, 0.025, 0.030), hand], [slab.call(0.022, 0.025, 0.030), hand],
		[slab.call(0.040, 0.026, 0.020, -0.270), hand]], steel)
	# Two claws that bend back towards the handle, with a gap between for nails.
	for x: float in [-0.015, 0.015]:
		var claw := func(y: float, z: float, wide: float, deep: float) -> PackedVector3Array:
			return Sculptor.hexagon(Vector3(x * (1.0 + (y - 0.03) * 5.0), y, z), wide, deep)
		s.loft([[claw.call(0.030, -0.270, 0.012, 0.018), hand], [claw.call(0.070, -0.258, 0.011, 0.013), hand],
			[claw.call(0.112, -0.226, 0.008, 0.007), hand]], steel)
	s.transform_from(0, Transform3D(Basis(), BONES["hand.R"][1] + Vector3(0, -0.045, 0)))


# --- The zombie ---

func _zombie() -> void:
	var s := Sculptor.new()
	var bloody := func(p: Vector3, at: Vector3, size: float, noise: float) -> bool:
		return p.distance_to(at) < size * (0.55 + noise * 0.75)
	var flesh := func(p: Vector3, light: float, noise: float) -> Color:
		return _shade(ROT, light - 0.28 * float(_blotch(p, 22.0, 1.0) > 0.66), noise)
	var shirt := func(p: Vector3, n: Vector3, noise: float) -> Color:
		# Torn open over the ribs on one side of the front, and at one shoulder blade.
		var tear := Vector2(p.x + 0.075, (p.y - 1.17) * 0.75).length()
		if n.z < -0.3 and tear < 0.085:
			if tear > 0.06:
				return _shade(BLOOD, 0.4, noise)
			return _shade(BONE, 0.6, noise) if posmod(int(p.y * 32.0), 3) == 0 else _shade(BLOOD, 0.6, noise)
		if n.z > 0.2 and Vector2(p.x - 0.09, p.y - 1.29).length() < 0.06:
			return flesh.call(p, 0.5, noise)
		if bloody.call(p, Vector3(0.05, 1.41, -0.10), 0.10, noise) or bloody.call(p, Vector3(-0.12, 1.30, 0.10), 0.09, noise):
			return _shade(BLOOD, 0.65, noise)
		if p.y > 1.45:
			return flesh.call(p, 0.5, noise)
		return _shade(SHIRT, 0.25 + (p.y - 0.85) * 0.75 - 0.3 * float(_blotch(p, 15.0, 4.0) > 0.68), noise)
	_torso(s, [[0.84, 0.175, 0.115, 0.115], [0.96, 0.150, 0.100, 0.100], [1.08, 0.130, 0.085, 0.090],
		[1.24, 0.170, 0.115, 0.115], [1.36, 0.190, 0.105, 0.125], [1.43, 0.120, 0.070, 0.095], [1.49, 0.060, 0.055, 0.060]], shirt, 0.055)

	var face := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.4 and absf(p.y - 1.655) < 0.018 and absf(absf(p.x) - 0.045) < 0.018:
			return Color("ffd75e") if p.x > 0.0 else Color("f2f0c8") # mismatched eyes
		if n.z < -0.4 and absf(p.y - 1.66) < 0.05 and absf(absf(p.x) - 0.045) < 0.034:
			return _shade(ROT, 0.05, noise) # sunken sockets
		if n.z < -0.3 and p.y < 1.60 and absf(p.x) < 0.045:
			return _shade(BONE, 0.5, noise) if p.y > 1.575 and noise > 0.35 else _shade(BLOOD, 0.3, noise) # open mouth
		if bloody.call(p, Vector3(0.03, 1.53, -0.10), 0.07, noise):
			return _shade(BLOOD, 0.6, noise)
		# An open wound on top of the head.
		var wound := Vector2(p.x - 0.045, p.z - 0.02).length()
		if p.y > 1.74 and wound < 0.05:
			return _shade(BLOOD, 0.8, noise)
		return flesh.call(p, 0.35 + (p.y - 1.5) * 1.3, noise)
	_head(s, face, 0.03)
	var head := _on("head")
	var hair := func(_p: Vector3, _n: Vector3, noise: float) -> Color: return _shade(ROT_HAIR, 0.5, noise, 0.9)
	# What hair is left hangs in ragged points.
	for lock: Array in [
			[Vector3(-0.055, 1.77, 0.03), 0.055, Vector3(-0.135, 1.60, 0.07)],
			[Vector3(-0.03, 1.77, -0.04), 0.050, Vector3(-0.10, 1.68, -0.125)],
			[Vector3(-0.02, 1.77, 0.07), 0.055, Vector3(-0.03, 1.56, 0.135)],
			[Vector3(0.06, 1.75, 0.075), 0.040, Vector3(0.10, 1.59, 0.115)]]:
		var at: Vector3 = lock[0]
		var r: float = lock[1]
		s.spike(PackedVector3Array([at + Vector3(-r, 0, -r * 0.7), at + Vector3(r, 0.01, -r * 0.5), at + Vector3(r * 0.3, 0.02, r), at + Vector3(-r * 0.9, -0.01, r * 0.6)]), lock[2], head, hair)

	for side: String in SIDES:
		# One sleeve is torn off at the shoulder, the other above the elbow.
		var torn := 1.30 if side == "L" else 1.14
		var arm := func(p: Vector3, _n: Vector3, noise: float) -> Color:
			if p.y > torn + (noise - 0.5) * 0.05:
				return _shade(SHIRT, 0.55, noise)
			if side == "L" and bloody.call(p, Vector3(-0.21, 1.02, 0.03), 0.09, noise):
				return _shade(BLOOD, 0.7, noise)
			if p.y < 0.93:
				return _shade(BLOOD, 0.3 + noise * 0.4, noise) if noise > 0.55 else flesh.call(p, 0.35, noise)
			return flesh.call(p, 0.6, noise)
		_arm(s, side, arm, 0.86, 0.84)
		_claw(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color:
			return _shade(BLOOD, 0.6, noise) if p.y < 0.76 else flesh.call(p, 0.45, noise))
		var trousers := func(p: Vector3, n: Vector3, noise: float) -> Color:
			if side == "R" and p.y < 0.33 + (noise - 0.5) * 0.06:
				return flesh.call(p, 0.45, noise) # ripped off below the knee
			if side == "L" and n.z < -0.2 and absf(p.y - 0.50) < 0.06 and noise > 0.2:
				return flesh.call(p, 0.5, noise) # bare knee
			if bloody.call(p, Vector3(-0.1, 0.72, -0.08), 0.08, noise):
				return _shade(BLOOD, 0.4, noise)
			return _shade(JEANS, 0.3 + p.y * 0.5, noise)
		_leg(s, side, trousers, 0.88)
		var shoe := func(p: Vector3, _n: Vector3, noise: float) -> Color:
			return flesh.call(p, 0.4, noise) if side == "R" else _shade(LEATHER, 0.4 + p.y * 1.5, noise)
		_boot(s, side, shoe, side == "L")

	_save("zombie", s, {
		"idle-loop": _animate(3.6, _zombie_idle_pose),
		"walk-loop": _animate(1.0, _zombie_walk_pose),
		"attack-loop": _animate(0.8, _zombie_attack_pose),
	})


# --- Body parts, shared ---

## Rows are [height, half width, front, back], from the hem up.
func _torso(s: Sculptor, rows: Array, paint: Callable, ragged := 0.0) -> void:
	var rings := []
	for row: Array in rows:
		var outline := Sculptor.octagon(row[0], row[1], row[2], row[3])
		if ragged > 0.0 and rings.is_empty():
			for i in range(0, outline.size(), 2):
				outline[i].y -= ragged # a hem torn into points
		var bones := _on("chest")
		if row[0] < 0.92:
			bones = _on("hips")
		elif row[0] < 1.0:
			bones = _between("hips", "spine")
		elif row[0] < 1.16:
			bones = _on("spine")
		elif row[0] > 1.47:
			bones = _between("chest", "head")
		rings.append([outline, bones])
	s.loft(rings, paint)


func _head(s: Sculptor, paint: Callable, jaw_drop := 0.0) -> void:
	var head := _on("head")
	s.loft([
		[Sculptor.octagon(1.44, 0.055, 0.045, 0.060), _between("chest", "head")],
		[Sculptor.octagon(1.52, 0.055, 0.050, 0.065), head]], paint, false, false)
	s.loft([
		[Sculptor.octagon(1.515 - jaw_drop, 0.045, 0.105, 0.040), head],
		[Sculptor.octagon(1.565 - jaw_drop * 0.5, 0.080, 0.112, 0.080), head],
		[Sculptor.octagon(1.630, 0.100, 0.108, 0.105), head],
		[Sculptor.octagon(1.705, 0.102, 0.106, 0.115), head],
		[Sculptor.octagon(1.765, 0.085, 0.080, 0.095), head],
		[Sculptor.octagon(1.795, 0.045, 0.040, 0.050), head]], paint)
	s.spike(PackedVector3Array([Vector3(-0.020, 1.605, -0.100), Vector3(0.020, 1.605, -0.100), Vector3(0, 1.665, -0.100)]), Vector3(0, 1.612, -0.142), head, paint)


func _arm(s: Sculptor, side: String, paint: Callable, thickness: float, end: float) -> void:
	var x: float = SIDES[side] * 0.21
	var upper := "upper_arm." + side
	var fore := "forearm." + side
	var at := func(y: float, w: float, d: float, inset := 0.0) -> PackedVector3Array:
		return Sculptor.hexagon(Vector3(x - SIDES[side] * inset, y, 0), w * thickness, d * thickness)
	s.loft([
		[at.call(1.435, 0.040, 0.045, 0.035), _on(upper)],
		[at.call(1.385, 0.080, 0.085, 0.010), _on(upper)],
		[at.call(1.27, 0.068, 0.072), _on(upper)],
		[at.call(1.15, 0.055, 0.058), _on(upper)],
		[at.call(1.10, 0.053, 0.058), _between(upper, fore)],
		[at.call(1.05, 0.056, 0.060), _on(fore)],
		[at.call(0.90, 0.044, 0.046), _on(fore)],
		[at.call(end, 0.048, 0.050), _on(fore)]], paint)


## A closed hand. The thumb side faces forward at rest.
func _fist(s: Sculptor, side: String, paint: Callable) -> void:
	var x: float = SIDES[side] * 0.21
	var hand := _on("hand." + side)
	s.loft([
		[Sculptor.hexagon(Vector3(x, 0.87, 0), 0.032, 0.036), hand],
		[Sculptor.hexagon(Vector3(x, 0.81, -0.005), 0.042, 0.052), hand],
		[Sculptor.hexagon(Vector3(x, 0.755, -0.005), 0.038, 0.046), hand],
		[Sculptor.hexagon(Vector3(x, 0.735, 0), 0.022, 0.028), hand]], paint)


## An open hand with three long pointed fingers and a thumb.
func _claw(s: Sculptor, side: String, paint: Callable) -> void:
	var x: float = SIDES[side] * 0.21
	var inward: float = -SIDES[side]
	var hand := _on("hand." + side)
	s.loft([
		[Sculptor.hexagon(Vector3(x, 0.87, 0), 0.028, 0.034), hand],
		[Sculptor.hexagon(Vector3(x, 0.785, 0), 0.026, 0.056), hand]], paint)
	for z: float in [-0.038, 0.0, 0.038]:
		s.spike(Sculptor.hexagon(Vector3(x, 0.79, z), 0.018, 0.020), Vector3(x + inward * 0.035, 0.665, z * 1.7), hand, paint)
	s.spike(Sculptor.hexagon(Vector3(x, 0.82, -0.045), 0.018, 0.018), Vector3(x + inward * 0.04, 0.745, -0.105), hand, paint)


func _leg(s: Sculptor, side: String, paint: Callable, thickness: float) -> void:
	var x: float = SIDES[side] * 0.095
	var thigh := "thigh." + side
	var shin := "shin." + side
	var at := func(y: float, w: float, d: float, z := 0.0) -> PackedVector3Array:
		return Sculptor.hexagon(Vector3(x, y, z), w * thickness, d * thickness)
	s.loft([
		[at.call(0.94, 0.068, 0.075), _on(thigh)],
		[at.call(0.80, 0.084, 0.092), _on(thigh)],
		[at.call(0.55, 0.068, 0.075), _on(thigh)],
		[at.call(0.49, 0.066, 0.074, -0.004), _between(thigh, shin)],
		[at.call(0.43, 0.064, 0.072), _on(shin)],
		[at.call(0.30, 0.066, 0.076, 0.010), _on(shin)],
		[at.call(0.10, 0.056, 0.060), _on(shin)]], paint)


## A wedge that slopes up from the toe to the ankle.
func _boot(s: Sculptor, side: String, paint: Callable, heavy: bool) -> void:
	var x: float = SIDES[side] * 0.095
	var foot := _on("foot." + side)
	var size := 1.0 if heavy else 0.84
	var rings := [
		[Sculptor.octagon(0.0, 0.054 * size, 0.185, 0.075, x), foot],
		[Sculptor.octagon(0.035, 0.060 * size, 0.195, 0.080, x), foot],
		[Sculptor.octagon(0.075, 0.054 * size, 0.130, 0.076, x), foot],
		[Sculptor.octagon(0.130, 0.050 * size, 0.055, 0.065, x), foot]]
	if heavy:
		rings.append([Sculptor.octagon(0.20, 0.060, 0.066, 0.072, x), foot])
	s.loft(rings, paint)


## Raises the front of an outline, so its edge slants.
func _tilted(outline: PackedVector3Array, slope: float) -> PackedVector3Array:
	for i in outline.size():
		outline[i].y -= outline[i].z * slope
	return outline


func _shifted(outline: PackedVector3Array, back: float) -> PackedVector3Array:
	for i in outline.size():
		outline[i].z += back
	return outline


# --- Poses ---
#
# A pose places the hips, chest and head, and says where the hands and feet go.
# The elbows and knees are then worked out, so feet stay planted while they
# push off, and hands stay on the gun.

func _turn(pitch: float, yaw := 0.0, roll := 0.0) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), deg_to_rad(roll)))


## Fingers forward, thumb up.
func _pointing_hand() -> Basis:
	return Basis(Vector3.RIGHT, PI / 2.0)


func _player_arms(bob: Vector3) -> Dictionary:
	return {
		"R": {"at": Vector3(0.035, 1.27, -0.43) + bob, "pole": Vector3(0.55, -1, 0.2), "turn": _turn(0, 4) * _pointing_hand()},
		"L": {"at": Vector3(-0.055, 1.255, -0.43) + bob, "pole": Vector3(-0.55, -1, 0.2), "turn": _turn(0, -24) * _pointing_hand()},
	}


func _standing(side: String, x: float, z: float, yaw := 0.0) -> Dictionary:
	return {"at": Vector3(SIDES[side] * x, 0.09, z), "turn": _turn(0, yaw)}


func _player_idle_pose(t: float) -> Dictionary:
	var breath := sin(t * TAU)
	return {
		"hips": Vector3(0, -0.035 + breath * 0.003, 0.01), "hips_turn": _turn(0, -8),
		"chest_turn": _turn(-5 + breath * 0.8, -4), "head_turn": _turn(-3),
		"arms": _player_arms(Vector3(0, breath * 0.005, 0)),
		"legs": {"R": _standing("R", 0.15, 0.10, -22), "L": _standing("L", 0.13, -0.09, 6)},
	}


## `way` is the direction of travel, clockwise from where the player aims.
func _player_walk_pose(t: float, way: float) -> Dictionary:
	var bounce := cos(t * TAU * 2.0 - 0.9)
	var pose := _striding_pose(t, way, 7.0, 9.0, func(phase: float) -> Dictionary:
		return _step(phase, 0.32, 0.30, -0.50, 0.24, 48.0))
	pose.hips = Vector3(0, -0.055 - bounce * 0.022, 0)
	pose.arms = _player_arms(Vector3(sin(t * TAU) * 0.008, -bounce * 0.014, 0))
	return pose


## Longer strides than the walk, with knees and heels up, a deeper lean, and
## both feet off the ground between steps. Unless shooting, the gun is pulled in
## to the chest. The hands hardly follow the steps, which come four a second and
## made the gun jitter; PlayerJoints adds a slow drift instead.
func _player_run_pose(t: float, way: float, aiming: bool) -> Dictionary:
	var swing := sin(t * TAU + 0.4)
	var bounce := cos(t * TAU * 2.0 - 0.9)
	var pose := _striding_pose(t, way, 13.0, 13.0, func(phase: float) -> Dictionary:
		return _step(phase, 0.25, 0.36, -0.60, 0.40, 62.0))
	pose.hips = Vector3(0, -0.085 - bounce * 0.042, 0)
	if aiming:
		pose.arms = _player_arms(Vector3(swing * 0.006, -bounce * 0.006, 0))
		return pose
	# Leaning into it moves the chest, and the arms go with it.
	var carried := Vector3(sin(way), 0, -cos(way)) * 0.08 + Vector3(swing * 0.010, -bounce * 0.008, 0)
	pose.arms = {
		"R": {"at": Vector3(0.055, 1.13, -0.27) + carried, "pole": Vector3(1, -0.55, 0.5), "turn": _turn(-16, 14.0 + swing * 1.5) * _pointing_hand()},
		"L": {"at": Vector3(-0.045, 1.115, -0.29) + carried, "pole": Vector3(-1, -0.55, 0.5), "turn": _turn(-16, -24.0 + swing * 1.5) * _pointing_hand()},
	}
	return pose


## Arms for a one-handed melee weapon or for nothing, on the matching body.
## Each swings against the leg on its side.
func _player_arms_pose(t: float, grip: String, gait: String) -> Dictionary:
	var pose := _player_idle_pose(t)
	var melee := grip == "melee"
	if gait == "idle":
		var breath := sin(t * TAU)
		pose.arms = {
			"R": _hanging_arm("R", 12.0 + breath, 82.0 + breath * 2.0, 14.0, 12.0) if melee else _hanging_arm("R", 1.0 + breath, 17.0 + breath, 9.0),
			"L": _hanging_arm("L", 14.0 + breath, 46.0 + breath * 2.0, 16.0) if melee else _hanging_arm("L", 2.0 + breath, 19.0 + breath, 9.0)}
		return pose
	var run := gait == "run"
	pose = _player_run_pose(t, 0.0, false) if run else _player_walk_pose(t, 0.0)
	# The right foot is furthest ahead when the loop starts.
	var ahead := cos(t * TAU)
	pose.arms = {}
	for side: String in SIDES:
		var forward := -ahead if side == "R" else ahead # from -1 to 1
		if side == "R" and melee:
			# The weapon stays up and ready, so this arm swings less.
			pose.arms[side] = _hanging_arm(side, 8.0 + forward * 24.0, 92.0 + forward * 8.0, 16.0, 10.0) if run \
				else _hanging_arm(side, 12.0 + forward * 9.0, 80.0 + forward * 4.0, 14.0, 12.0)
		else:
			pose.arms[side] = _hanging_arm(side, 6.0 + forward * 44.0, 88.0 + forward * 16.0, 13.0) if run \
				else _hanging_arm(side, 3.0 + forward * 24.0, 24.0 + forward * 13.0, 9.0)
	return pose


## An arm by its joints, in degrees: how far it swings forward from the shoulder,
## bends at the elbow, stands out from the side, and tips the hand up.
func _hanging_arm(side: String, swing: float, bend: float, out: float, wrist := 0.0) -> Dictionary:
	return {"shoulder": _turn(swing, 0, SIDES[side] * out), "elbow": _turn(bend, SIDES[side] * bend * 0.12), "wrist": _turn(wrist)}


## What walking and running share: the lean, the twist of the hips and the legs.
## `step` gives a foot's place for its part of the loop.
func _striding_pose(t: float, way: float, lean_degrees: float, twist: float, step: Callable) -> Dictionary:
	var travel := Vector3(sin(way), 0, -cos(way))
	# The hips turn towards the way the legs go, or away from it when backing up.
	var turn := wrapf(way, -PI, PI)
	if absf(turn) > PI / 2.0 + 0.01:
		turn = wrapf(turn + PI, -PI, PI)
	turn *= -0.55
	var hips := Basis(Vector3.UP, turn)
	var swing := sin(t * TAU + 0.4) * twist * cos(way)
	var lean := Basis(Vector3.UP.cross(travel), deg_to_rad(lean_degrees))
	var pose := {
		"hips_turn": lean * hips * _turn(0, swing, sin(t * TAU) * 3.0),
		"chest_turn": lean * _turn(-6, -swing * 0.4), "head_turn": _turn(-3),
		"legs": {},
	}
	for side: String in SIDES:
		var phase := fposmod(t + (0.5 if side == "L" else 0.0), 1.0)
		var foot: Dictionary = step.call(phase)
		var flex := cos(way + turn) # feet roll less when stepping sideways
		var base: Vector3 = travel * foot.along + hips * Vector3(SIDES[side] * 0.075, 0, 0)
		pose.legs[side] = _placed_foot(base, foot.lift, hips, foot.pitch * flex)
	return pose


## The player is knocked back, buckles onto the knees, then topples forward and
## lies face down with the gun still in hand.
func _player_dying_pose(t: float) -> Dictionary:
	var standing := _player_idle_pose(0.0)
	var hit := _player_idle_pose(0.0)
	hit.merge({
		"hips": Vector3(0, -0.05, 0.05), "hips_turn": _turn(8, -8), "chest_turn": _turn(20, 12), "head_turn": _turn(26, -6),
		"arms": {
			"R": _hand(Vector3(0.24, 1.32, -0.34), Vector3(0.8, -1, 0.2), Vector3(0.1, 0.3, -1), Vector3.UP),
			"L": _hand(Vector3(-0.30, 1.22, -0.30), Vector3(-0.8, -1, 0.2), Vector3(-0.5, 0.2, -1), Vector3.UP)}}, true)
	var buckling := {
		"hips": Vector3(0, -0.22, 0.05), "hips_turn": _turn(-4, -4), "chest_turn": _turn(-20, 6, 6), "head_turn": _turn(-34, 0, 6),
		"arms": {
			"R": _hand(Vector3(0.33, 0.84, -0.20), Vector3(0.6, 0, 1), Vector3(0.1, -1, -0.5), Vector3(0, 0.5, -1)),
			"L": _hand(Vector3(-0.05, 1.00, -0.25), Vector3(-1, -0.4, 0.2), Vector3(1, 0.1, -0.1), Vector3.UP)},
		"legs": {"R": {"at": Vector3(0.13, 0.15, 0.17), "turn": _turn(-38, -8)}, "L": {"at": Vector3(-0.12, 0.13, 0.06), "turn": _turn(-28, 6)}},
	}
	var kneeling := {
		"hips": Vector3(0, -0.425, 0.06), "hips_turn": _turn(-2, 2), "chest_turn": _turn(-26, 5, 7), "head_turn": _turn(-46, 0, 8),
		"arms": {
			"R": _hand(Vector3(0.32, 0.46, -0.14), Vector3(0.6, 0, 1), Vector3(0.1, -1, -0.6), Vector3(0, 0.6, -1)),
			"L": _hand(Vector3(-0.27, 0.46, -0.16), Vector3(-0.6, 0, 1), Vector3(0, -1, -0.1), Vector3(0, 0, -1))},
		"legs": {"R": {"at": Vector3(0.12, 0.13, 0.35), "turn": _turn(-135, -6), "knee": Vector3(0.15, -0.3, -1)}, "L": {"at": Vector3(-0.13, 0.13, 0.33), "turn": _turn(-135, 8), "knee": Vector3(-0.15, -0.3, -1)}},
	}
	var tipping := kneeling.duplicate(true)
	tipping.hips = Vector3(0, -0.43, 0.02)
	tipping.hips_turn = _turn(-16, 2)
	tipping.chest_turn = _turn(-44, 4, 5)
	var lying := {
		"hips": Vector3(0, -0.765, -0.26), "hips_turn": _turn(-90, 0, 0), "chest_turn": _turn(-90) * _turn(0, -4, -6), "head_turn": _turn(-90) * _turn(0, 66, -8),
		"arms": {
			"R": _hand(Vector3(0.44, 0.055, -0.94), Vector3(1, 0.35, 0.3), Vector3(0.35, 0, -1), Vector3.LEFT),
			"L": _hand(Vector3(-0.50, 0.055, -0.52), Vector3(-1, 0.35, -0.6), Vector3(-0.5, 0, 1), Vector3.DOWN)},
		"legs": {
			"R": {"at": Vector3(0.15, 0.13, 0.55), "turn": _turn(-155, 0, 0), "knee": Vector3(0.5, -0.7, 0)},
			"L": {"at": Vector3(-0.24, 0.13, 0.36), "turn": _turn(-155, 0, 0), "knee": Vector3(-1, 0.05, 0)}},
	}
	var bouncing := lying.duplicate(true)
	bouncing.hips += Vector3(0, 0.025, 0)
	bouncing.chest_turn = _turn(-86) * _turn(0, -4, -6)
	# [when, pose, how it gets there: over 1 speeds up like a fall, under 1 slows down]
	return _between_poses(t * DYING_SECONDS, [[0.0, standing, 1.0], [0.10, hit, 0.6], [0.36, buckling, 1.3],
		[0.56, kneeling, 1.6], [0.70, tipping, 0.8], [0.98, lying, 1.9], [1.06, bouncing, 0.6], [1.18, lying, 1.6], [2.0, lying, 1.0]])


## A hand at `at`, with the fingers along `fingers` and the thumb towards `thumb`.
func _hand(at: Vector3, elbow: Vector3, fingers: Vector3, thumb: Vector3) -> Dictionary:
	return {"at": at, "pole": elbow, "turn": _aim(fingers, thumb, Vector3.FORWARD)}


func _between_poses(at: float, keys: Array) -> Dictionary:
	for i in range(1, keys.size()):
		if at <= keys[i][0]:
			var share := inverse_lerp(keys[i - 1][0], keys[i][0], at)
			return _mix(keys[i - 1][1], keys[i][1], pow(share, keys[i][2]))
	return keys[-1][1]


func _mix(from: Dictionary, to: Dictionary, share: float) -> Dictionary:
	var mixed := {}
	for key: String in to:
		var b: Variant = to[key]
		var a: Variant = from.get(key, b)
		if b is Dictionary:
			mixed[key] = _mix(a, b, share)
		elif b is Basis:
			mixed[key] = Basis(Quaternion((a as Basis).orthonormalized()).slerp(Quaternion((b as Basis).orthonormalized()), share))
		else:
			mixed[key] = a.lerp(b, share)
	return mixed


func _zombie_idle_pose(t: float) -> Dictionary:
	var sway := sin(t * TAU)
	var slow := sin(t * TAU + 1.3)
	return {
		"hips": Vector3(sway * 0.025, -0.05, 0.03), "hips_turn": _turn(0, 6, sway * 2.0),
		"chest_turn": _turn(-24 + slow * 2.5, -6, 5 + sway * 3.0), "head_turn": _turn(-26 + slow * 5.0, 8, 16 + sway * 5.0),
		"arms": {
			"R": {"at": Vector3(0.27 + sway * 0.02, 0.86, -0.24 + slow * 0.03), "pole": Vector3(0.4, 0, 1), "turn": _turn(8, 10)},
			"L": {"at": Vector3(-0.24 + sway * 0.02, 0.83, -0.20 - slow * 0.03), "pole": Vector3(-0.4, 0, 1), "turn": _turn(4, -10)}},
		"legs": {"R": _standing("R", 0.14, 0.05, -24), "L": _standing("L", 0.12, -0.05, 14)},
	}


## A lurching limp: the right foot drags while the body heaves over the left.
func _zombie_walk_pose(t: float) -> Dictionary:
	var heave := sin(t * TAU + 0.5)
	var bounce := cos(t * TAU * 2.0 - 0.7)
	var pose := {
		"hips": Vector3(-heave * 0.035, -0.075 - bounce * 0.018, 0.02), "hips_turn": _turn(-4, heave * 9.0, heave * 4.0),
		"chest_turn": _turn(-24 + bounce * 2.5, -heave * 11.0, -heave * 7.0 + 3.0),
		"head_turn": _turn(-10 - bounce * 4.0, heave * 5.0, 14 + heave * 8.0),
		"arms": {
			"R": {"at": Vector3(0.17, 1.10 + heave * 0.05, -0.50 + heave * 0.04), "pole": Vector3(0.8, -1, 0.2), "turn": _turn(74 + heave * 10.0, 8)},
			"L": {"at": Vector3(-0.15, 1.28 - heave * 0.05, -0.54 - heave * 0.04), "pole": Vector3(-0.8, -1, 0.2), "turn": _turn(84 - heave * 12.0, -6)}},
		"legs": {},
	}
	for side: String in SIDES:
		var dragging := side == "R"
		var phase := fposmod(t + (0.5 if side == "L" else 0.0), 1.0)
		var foot := _step(phase, 0.52, 0.28, -0.42, 0.03 if dragging else 0.13, 22.0 if dragging else 38.0)
		var base := Vector3(SIDES[side] * 0.11, 0, foot.along)
		pose.legs[side] = _placed_foot(base * Vector3(1, 1, -1), foot.lift, _turn(0, -28.0 if dragging else 10.0), foot.pitch)
	return pose


## Two raking swipes, one with each arm.
func _zombie_attack_pose(t: float) -> Dictionary:
	var pose := _zombie_idle_pose(0.25)
	var lunge := absf(sin(t * TAU))
	pose.hips = Vector3(0, -0.08, -0.03 - lunge * 0.04)
	pose.chest_turn = _turn(-20 - lunge * 12.0, sin(t * TAU) * 16.0)
	pose.head_turn = _turn(4 - lunge * 14.0, 0, sin(t * TAU) * 12.0)
	for side: String in SIDES:
		var s: float = SIDES[side]
		var a := t * TAU + (PI if side == "L" else 0.0)
		pose.arms[side] = {"at": Vector3(s * (0.17 + 0.07 * cos(a)), 1.24 + 0.20 * cos(a), -0.45 - 0.10 * sin(a)),
			"pole": Vector3(s, -0.8, 0.2), "turn": _turn(80 + 35.0 * cos(a), s * 8.0)}
	pose.legs = {"R": _standing("R", 0.15, 0.16, -24), "L": _standing("L", 0.13, -0.16, 8)}
	return pose


## Where a foot is along the way of travel: planted for `duty` of the loop,
## sliding back from `front` to `back` with the ground, then swinging forward.
func _step(phase: float, duty: float, front: float, back: float, height: float, push: float) -> Dictionary:
	if phase < duty:
		var s := phase / duty
		return {"along": lerpf(front, back, s), "lift": 0.0,
			"pitch": lerpf(12.0, 0.0, minf(s * 5.0, 1.0)) - push * smoothstep(0.55, 1.0, s)}
	var s := (phase - duty) / (1.0 - duty)
	return {"along": lerpf(back, front, smoothstep(0.0, 1.0, s)), "lift": sin(s * PI) * height,
		"pitch": lerpf(-push, 12.0, smoothstep(0.1, 0.9, s))}


## Rolls a foot over its ball (heel up) or its heel (toe up).
func _placed_foot(at: Vector3, lift: float, facing: Basis, pitch: float) -> Dictionary:
	var pivot := BALL if pitch < 0.0 else Vector3(0, -0.09, 0.07)
	var roll := _turn(pitch)
	var ankle := pivot - roll * pivot
	return {"at": at + facing * ankle + Vector3(0, 0.09 + lift, 0), "turn": facing * roll}


## Turns a pose into {bone: rotation} plus the hips' position.
func _solve(pose: Dictionary) -> Dictionary:
	var rest := func(bone: String) -> Vector3: return BONES[bone][1]
	var turns := {"hips": pose.hips_turn, "chest": pose.chest_turn, "head": pose.head_turn}
	turns.spine = Basis(Quaternion(pose.hips_turn).slerp(Quaternion(pose.chest_turn), 0.5))
	var at := {"hips": rest.call("hips") + pose.hips}
	at.spine = at.hips + turns.hips * (rest.call("spine") - rest.call("hips"))
	at.chest = at.spine + turns.spine * (rest.call("chest") - rest.call("spine"))
	for side: String in SIDES:
		var arm: Dictionary = pose.arms[side]
		if arm.has("shoulder"):
			turns["upper_arm." + side] = pose.chest_turn * arm.shoulder
			turns["forearm." + side] = turns["upper_arm." + side] * arm.elbow
			turns["hand." + side] = turns["forearm." + side] * arm.wrist
		else:
			_bend(turns, at, "chest", ["upper_arm." + side, "forearm." + side, "hand." + side], arm.at, arm.pole, Vector3.BACK)
			turns["hand." + side] = arm.turn
		var leg: Dictionary = pose.legs[side]
		var knee: Vector3 = leg.turn * Vector3.FORWARD
		_bend(turns, at, "hips", ["thigh." + side, "shin." + side, "foot." + side], leg.at, leg.get("knee", Vector3(knee.x, 0, knee.z).normalized() + pose.hips_turn * Vector3.FORWARD), Vector3.FORWARD)
		turns["foot." + side] = leg.turn
	var local := {}
	for bone: String in BONES:
		var parent: String = BONES[bone][0]
		var own := Quaternion((turns[bone] as Basis).orthonormalized())
		local[bone] = own if parent == "" else (Quaternion((turns[parent] as Basis).orthonormalized()).inverse() * own).normalized()
	return {"turns": local, "hips": at.hips}


## Two-bone reach: turns `chain`'s first two bones so the third lands on `target`.
func _bend(turns: Dictionary, at: Dictionary, parent: String, chain: Array, target: Vector3, pole: Vector3, rest_pole: Vector3) -> void:
	var start: Vector3 = at[parent] + turns[parent] * (BONES[chain[0]][1] - BONES[parent][1])
	var upper: float = BONES[chain[0]][1].distance_to(BONES[chain[1]][1])
	var lower: float = BONES[chain[1]][1].distance_to(BONES[chain[2]][1])
	var reach := target - start
	var length := clampf(reach.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.998)
	reach = reach.normalized()
	var out := (pole - reach * pole.dot(reach)).normalized()
	var along := (upper * upper - lower * lower + length * length) / (2.0 * length)
	var joint := start + reach * along + out * sqrt(maxf(upper * upper - along * along, 0.0))
	turns[chain[0]] = _aim(joint - start, out, rest_pole)
	turns[chain[1]] = _aim(start + reach * length - joint, out, rest_pole)


## Turns a bone that hangs down at rest to point along `to`.
func _aim(to: Vector3, pole: Vector3, rest_pole: Vector3) -> Basis:
	var frame := func(down: Vector3, side: Vector3) -> Basis:
		down = down.normalized()
		side = (side - down * side.dot(down)).normalized()
		return Basis(down, side, down.cross(side))
	return frame.call(to, pole) * frame.call(Vector3.DOWN, rest_pole).inverse()


# --- Saving ---

## Makes a clip of the whole body, or of only some `bones`.
func _animate(seconds: float, pose_at: Callable, keys := KEYS_PER_LOOP, bones: Array = BONES.keys()) -> Animation:
	var animation := Animation.new()
	animation.length = seconds
	animation.loop_mode = Animation.LOOP_LINEAR
	var tracks := {}
	for bone: String in bones:
		tracks[bone] = animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(tracks[bone], NodePath("Skeleton3D:" + _bone_name(bone)))
	var hips := -1
	if bones.has("hips"):
		hips = animation.add_track(Animation.TYPE_POSITION_3D)
		animation.track_set_path(hips, NodePath("Skeleton3D:hips"))
	for key in keys + 1:
		var t := float(key) / keys
		var solved := _solve(pose_at.call(t))
		for bone: String in bones:
			animation.rotation_track_insert_key(tracks[bone], t * seconds, solved.turns[bone])
		if hips >= 0:
			animation.position_track_insert_key(hips, t * seconds, solved.hips)
	return animation


func _bone_name(bone: String) -> String:
	return bone.replace(".", "_")


func _save(model_name: String, body: Sculptor, animations: Dictionary, extras := {}) -> void:
	var scene := Node3D.new()
	scene.name = model_name.capitalize()
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	scene.add_child(skeleton)
	skeleton.owner = scene
	for bone: String in BONES:
		skeleton.add_bone(_bone_name(bone))
	for bone: String in BONES:
		var parent: String = BONES[bone][0]
		var place: Vector3 = BONES[bone][1]
		if parent != "":
			skeleton.set_bone_parent(_ids[bone], _ids[parent])
			place -= BONES[parent][1]
		skeleton.set_bone_rest(_ids[bone], Transform3D(Basis(), place))
	skeleton.reset_bone_poses()
	var skin := skeleton.create_skin_from_rest_transforms()
	var parts := {"Body": body}
	parts.merge(extras)
	for part: String in parts:
		var made: Dictionary = parts[part].finish(hash(model_name + part))
		var file := model_name if part == "Body" else part.to_lower()
		made.image.save_png("res://%s/%s.png" % ["items/models" if part == "Hammer" else "models", file])
		var material := StandardMaterial3D.new()
		material.resource_name = file
		material.albedo_texture = ImageTexture.create_from_image(made.image)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.roughness = 0.95
		made.mesh.surface_set_material(0, material)
		var instance := MeshInstance3D.new()
		instance.name = part
		instance.mesh = made.mesh
		instance.skin = skin
		skeleton.add_child(instance)
		instance.owner = scene
		instance.skeleton = NodePath("..")
		print("%s %s: %d triangles, %s texture" % [model_name, part, made.mesh.surface_get_array_len(0) / 3, made.image.get_size()])
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	scene.add_child(player)
	player.owner = scene
	var library := AnimationLibrary.new()
	for key: String in animations:
		library.add_animation(key, animations[key])
	player.add_animation_library("", library)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_scene(scene, state)
	if error == OK:
		error = document.write_to_filesystem(state, "res://models/%s.glb" % model_name)
	print("made res://models/%s.glb" % model_name if error == OK else "FAILED: %s" % error_string(error))
	scene.free()
