extends SceneTree
## Makes the player and zombie models in res://player and res://zombies, and
## the textures of what they hold in the folders in HELD. Run:
##   tools/godot.sh --script res://tools/make_characters.gd
##   tools/godot.sh --import
##
## Each .glb holds a flat-faced mesh, a skeleton and its animations, and opens in
## Blender. The matching .png is its pixel-art texture, used by the .tres material.
## Characters are 1.8 m tall and face -Z. Edit shapes and colours in `_player`
## and `_zombie_...`, and movement in the `..._pose` functions.

## The folder for the texture of what a character holds or wears, by its name in the
## model.
const PART_FOLDERS := {
	"Bobcat": "res://guns/models", "G19": "res://guns/models", "M1911": "res://guns/models",
	"Ruger1022": "res://guns/models", "Hammer": "res://items/models",
	"Knife": "res://items/models",
	"Backpack": "res://player/clothes", "Vest": "res://player/clothes", "Jacket": "res://player/clothes",
	"Pants": "res://player/clothes", "Boots": "res://player/clothes",
	"Jeans": "res://player/clothes", "Cargo_pants": "res://player/clothes", "Tshirt": "res://player/clothes",
}

const Sculptor := preload("res://tools/model_sculptor.gd")
const Held := preload("res://tools/held_models.gd")
const Hand := preload("res://tools/hand_model.gd")
const Joints := preload("res://player/player_joints.gd")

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
## The magazine follows the support hand during a reload. The pistol slide
## or rifle bolt travels along the barrel, relative to the firing hand.
const GUN_PARTS := {
	"magazine": ["hand.R", Vector3(0.21, 0.84, 0)],
	"slide": ["hand.R", Vector3(0.21, 0.84, 0)],
}
const ARM_BONES := ["upper_arm.R", "forearm.R", "hand.R", "upper_arm.L", "forearm.L", "hand.L"]
const LEG_BONES := ["thigh.R", "shin.R", "foot.R", "thigh.L", "shin.L", "foot.L"]
const UPPER_BONES := ["spine", "chest", "head"] + ARM_BONES
const SIDES := {"R": 1.0, "L": -1.0}
## The ball of the foot, which it rolls over, from the ankle.
const BALL := Vector3(0, -0.09, -0.12)

## A skirt hangs from the hips at the first height and follows the legs below the second.
## This far from the middle it follows one leg alone. All in meters.
const SKIRT_TOP := 0.95
const SKIRT_FREE := 0.72
const SKIRT_SPAN := 0.30
## How far a skirt follows the legs. At 0 bending thighs poke through it, and at 1 it is
## thrown open when a body lies with its knees apart.
const SKIRT_FOLLOWS := 0.8

const KEYS_PER_LOOP := 20
## As long as PlayerModel.DYING_TIME.
const DYING_SECONDS := 1.3
const RISING_SECONDS := 2.4
const RISING_KEYS := 24

# Pixel-art palettes, dark to light.
const SKIN := ["8a5a40", "a8714f", "c58d67", "dba67e", "ebbf98"]
const GREY_HAIR := ["3f3b38", "5b5652", "7a746e", "98918a"]
const HAIR := ["23160f", "33211a", "463024", "5c4030"]
const LONG_HAIR := ["3a1f14", "55301c", "734527", "8f5c36"]
const JACKET := ["1c3a63", "254d82", "2f62a3", "3f79c0", "5b95d8"]
const JACKET_TRIM := ["131f33", "1b2c47", "24395a"]
const LEATHER := ["2e2018", "412d21", "573d2c", "6d4f39"]
const TROUSERS := ["4c4433", "605640", "756a4f", "8b7f61"]
const CANVAS := ["6b4a22", "86602d", "a3783a", "bd9149", "d3aa60"]
const RUBBER := ["8f8a7e", "aaa598"]
const METAL := ["1d1f24", "2b2e35", "3d424b", "5a606b"]
# Dead skin, his and hers.
const UNDERWEAR := ["34383f", "444951", "565c65", "69707a"]
const WAISTBAND := ["a3a6a8", "bcbfc0"]
## Cloth that the game tints with the garment's own colour.
const PALE := ["a6a6a6", "bcbcbc", "d2d2d2", "e6e6e6", "ffffff"]
const WEBBING := ["22261f", "2f352a", "3d4436", "4d5545"]
const PALLID := ["66524a", "85695c", "a28475", "bb9f8e", "cfb8a6"]
const ASHEN := ["65544e", "836e65", "9f887c", "b8a194", "ccb8aa"]
const BRUISE := ["3b2a30", "54404a", "6d555c", "856a6c"]
const ROT_HAIR := ["1c1a17", "2b2722", "3b362e"]
const MATTED_HAIR := ["2e1a12", "46291a", "5f3a24", "7a4e30"]
const SHIRT := ["66625c", "827d74", "9e988c", "b8b2a4", "cdc7b8"]
const BLOUSE := ["4a2f42", "62405a", "7b5471", "946b88"]
const LEGGINGS := ["1f2024", "2a2b31", "36383f", "44464e"]
const WORK_SHIRT := ["4a5360", "616c79", "7b8792", "97a1a9", "b0b8bc"]
const BRACES := ["3a2219", "4f2f22", "66402e"]
const CORDUROY := ["3b2f27", "4e3f34", "625144", "776455"]
const DRESS := ["6b5636", "877047", "a28a5d", "b8a176", "cbb78f"]
const SLIPPER := ["7d4a55", "9a616c", "b57d86"]
const TRACKSUIT := ["3f1618", "571f20", "702a2a", "8a3a37"]
const LYCRA := ["17181c", "212329", "2d3038"]
const PIPING := ["a8622a", "c67a38"]
const CLAMMY := ["3f4344", "5d605c", "7e7d74", "9f9b8d", "bcb6a5"]
const GOWN := ["4c5a5c", "667678", "829193", "9dabab"]
const JEANS := ["232a38", "303a4c", "3f4c61", "516078"]
const BLOOD := ["4a0d10", "6b1417", "8c1f20"]
const BONE := ["b7ab8c", "d6cbab"]

var _ids := {}
## How much further out than in BONES the shoulders and hips sit, in meters, and how
## far the belly keeps the hands from the middle. "girth" is how much thicker it is
## when lying down. Set while making a wide body.
var _build := {"shoulders": 0.0, "hips": 0.0, "belly": 0.0, "girth": 0.0}


func _init() -> void:
	for bone: String in BONES:
		_ids[bone] = _ids.size()
	for bone: String in _more_bones():
		_ids[bone] = _ids.size()
	_player()
	_zombie_male()
	_zombie_female()
	_zombie_crawler()
	_build = {"shoulders": 0.065, "hips": 0.03, "belly": 0.40, "girth": 0.10}
	_zombie_fat_male()
	_zombie_fat_female()
	_build = {"shoulders": 0.060, "hips": 0.020, "belly": 0.30, "girth": 0.05}
	_zombie_muscular_male()
	_zombie_muscular_female()
	quit()


## `height` is how many times its size it is drawn, on top of how people are.
func _sculptor(height := 1.0) -> Sculptor:
	var s := Sculptor.new()
	s.pixels_per_meter = PixelSize.for_scale(ZombieModel.SCALE * height)
	return s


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


## Where a bone is at rest in the body being made.
func _rest(bone: String) -> Vector3:
	var out: float = 0.0
	if bone.contains("arm") or bone.begins_with("hand"):
		out = _build.shoulders
	elif bone.contains("."):
		out = _build.hips
	if out == 0.0:
		return BONES[bone][1]
	return BONES[bone][1] + Vector3(out * SIDES.get(bone.get_extension(), 0.0), 0, 0)


func _on(bone: String) -> Dictionary:
	return {_ids[bone]: 1.0}


func _between(a: String, b: String) -> Dictionary:
	return {_ids[a]: 0.5, _ids[b]: 0.5}


# --- The player ---

## The bodies wear only underwear. Clothes are meshes of their own over them, one for
## each slot, so any mix can be worn. Everything is cut to the same outlines, a
## little further out for each layer: body, shirt or pants, jacket, vest. Keep the
## heights of a layer's rings where they are in the one below, so that both bend the
## same and nothing pokes through.
func _player() -> void:
	var parts := {"Woman": _woman(), "Pants": _pants(), "Jeans": _jeans(), "Cargo_pants": _cargo_pants(), "Boots": _boots(),
		"Tshirt": _tshirt(), "Jacket": _jacket(), "Vest": _vest(),
		"Backpack": _backpack()}
	for weapon: String in ["Bobcat", "G19", "M1911", "Ruger1022", "Hammer", "Knife"]:
		parts[weapon] = _held(weapon)

	var animations := {}
	animations["idle-loop"] = _animate(2.8, func(t: float) -> Dictionary: return _player_idle_pose(t))
	# One of each for every way the player can move while aiming ahead, clockwise
	# from forward. "run_aim" is for shooting on the run.
	for i in 8:
		var way := deg_to_rad(i * 45.0)
		animations["walk_%d-loop" % (i * 45)] = _animate(1.0, _player_walk_pose.bind(way))
		animations["run_%d-loop" % (i * 45)] = _animate(1.0, _player_run_pose.bind(way, false))
		animations["run_aim_%d-loop" % (i * 45)] = _animate(1.0, _player_run_pose.bind(way, true))
	# The same with a rifle at the shoulder, for the upper body alone.
	animations["rifle_idle-loop"] = _animate(2.8, _with_rifle.bind(_player_idle_pose, true), KEYS_PER_LOOP, UPPER_BONES)
	for i in 8:
		var way := deg_to_rad(i * 45.0)
		animations["rifle_walk_%d-loop" % (i * 45)] = _animate(1.0, _with_rifle.bind(_player_walk_pose.bind(way), true), KEYS_PER_LOOP, UPPER_BONES)
		animations["rifle_run_%d-loop" % (i * 45)] = _animate(1.0, _with_rifle.bind(_player_run_pose.bind(way, false), false), KEYS_PER_LOOP, UPPER_BONES)
		animations["rifle_run_aim_%d-loop" % (i * 45)] = _animate(1.0, _with_rifle.bind(_player_run_pose.bind(way, true), true), KEYS_PER_LOOP, UPPER_BONES)
	# The clips above hold a gun. These are the arms alone, laid over them for
	# everything else. They keep step with the legs.
	for grip: String in ["melee", "empty"]:
		animations["arms_%s_idle-loop" % grip] = _animate(2.8, _player_arms_pose.bind(grip, "idle"), KEYS_PER_LOOP, ARM_BONES)
		for gait: String in ["walk", "run"]:
			animations["arms_%s_%s-loop" % [grip, gait]] = _animate(1.0, _player_arms_pose.bind(grip, gait), KEYS_PER_LOOP, ARM_BONES)
	# One second for each part of a swing: winding up, striking and recovering.
	# PlayerModel plays each at the pace of the weapon in hand.
	animations["melee_swing"] = _animate(3.0, _player_swing_pose, 60, UPPER_BONES)
	# How far a reload is, and not seconds: PlayerModel plays it as fast as the gun reloads.
	for weapon: String in RELOADS:
		animations["reload_" + weapon] = _reload_clip(RELOADS[weapon])
	# The legs alone. The upper body goes on with what it holds.
	animations["crouch_idle-loop"] = _animate(2.8, _player_crouch_pose, KEYS_PER_LOOP, ["hips"] + LEG_BONES)
	for i in 8:
		animations["crouch_walk_%d-loop" % (i * 45)] = _animate(1.0, _player_crouch_walk_pose.bind(deg_to_rad(i * 45.0)), KEYS_PER_LOOP, ["hips"] + LEG_BONES)
	# How far a jump is, and not seconds: up until 0.5, and then down.
	animations["jump"] = _animate(1.0, _player_jump_pose, 20, LEG_BONES)
	animations["die"] = _animate(DYING_SECONDS, _player_dying_pose, 40)
	_save("player", _man(), animations, parts, "res://player", _more_bones())


func _man() -> Sculptor:
	var s := _sculptor()
	var torso := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y < 0.955:
			return _shade(WAISTBAND, 0.5, noise) if p.y > 0.925 else _shade(UNDERWEAR, 0.45, noise)
		var light := 0.62
		if n.z < -0.4:
			# Chest and stomach, in a few flat shadows.
			if p.y > 1.19 and p.y < 1.215 and absf(p.x) > 0.02 and absf(p.x) < 0.12:
				light = 0.42
			elif absf(p.x) < 0.013 and p.y < 1.36:
				light = 0.45
			elif p.y > 1.215 and p.y < 1.34:
				light = 0.70
		elif n.z > 0.4 and absf(p.x) < 0.013:
			light = 0.47 # spine
		return _shade(SKIN, light, noise, 0.2)
	_torso(s, [[0.80, 0.105, 0.085, 0.085], [0.88, 0.158, 0.104, 0.118], [0.96, 0.150, 0.100, 0.100], [1.08, 0.137, 0.091, 0.087],
		[1.24, 0.172, 0.117, 0.103], [1.36, 0.186, 0.111, 0.104], [1.43, 0.120, 0.072, 0.083], [1.49, 0.062, 0.058, 0.064]], torso)
	_head(s, func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.5 and absf(p.y - 1.655) < 0.016 and absf(absf(p.x) - 0.045) < 0.017:
			return Color("1b1412") # eyes
		if n.z < -0.4 and absf(p.y - 1.565) < 0.015 and absf(p.x) < 0.032:
			return _shade(SKIN, 0.1, noise) # mouth
		if p.y < 1.58:
			return _shade(SKIN, 0.38 if p.y > 1.51 else 0.55, noise) # stubble
		return _shade(SKIN, 0.7, noise))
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
	_bare_limbs(s, 0.88, 0.89, 1.0, 0.70)
	return s


func _woman() -> Sculptor:
	var s := _sculptor()
	var torso := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y < 0.975:
			return _shade(WAISTBAND, 0.5, noise) if p.y > 0.945 else _shade(UNDERWEAR, 0.45, noise)
		# A plain sports bra: a wide band with two straps.
		if p.y > 1.15 and p.y < 1.315 or p.y >= 1.315 and p.y < 1.45 and absf(absf(p.x) - 0.070) < 0.020:
			return _shade(WAISTBAND, 0.2, noise) if p.y < 1.175 else _shade(UNDERWEAR, 0.6, noise)
		if n.z > 0.4 and absf(p.x) < 0.013:
			return _shade(SKIN, 0.52, noise, 0.2) # spine
		return _shade(SKIN, 0.68, noise, 0.2)
	_torso(s, [[0.80, 0.108, 0.085, 0.092], [0.88, 0.162, 0.103, 0.121], [0.96, 0.146, 0.094, 0.103], [1.08, 0.108, 0.076, 0.078],
		[1.24, 0.140, 0.112, 0.092], [1.36, 0.160, 0.088, 0.098], [1.43, 0.102, 0.060, 0.078], [1.49, 0.052, 0.048, 0.054]], torso)
	_head(s, func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.5 and absf(p.y - 1.655) < 0.016 and absf(absf(p.x) - 0.045) < 0.017:
			return Color("1b1412") # eyes
		if n.z < -0.4 and absf(p.y - 1.560) < 0.012 and absf(p.x) < 0.026:
			return Color("a9655a") # mouth
		return _shade(SKIN, 0.55 if p.y < 1.55 else 0.75, noise, 0.2))
	var head := _on("head")
	var hair := func(p: Vector3, _n: Vector3, noise: float) -> Color:
		return _shade(LONG_HAIR, 0.25 + (p.y - 1.55) * 2.0, noise, 0.6)
	# Swept back into a ponytail, short enough to clear a backpack.
	s.loft([
		[_tilted(Sculptor.octagon(1.60, 0.106, -0.025, 0.122), 0.0), head],
		[_tilted(Sculptor.octagon(1.71, 0.115, 0.095, 0.135), 0.30), head],
		[_tilted(Sculptor.octagon(1.78, 0.100, 0.100, 0.114), 0.15), head],
		[_tilted(Sculptor.octagon(1.818, 0.050, 0.052, 0.056), 0.08), head]], hair)
	s.loft([
		[_shifted(Sculptor.octagon(1.690, 0.040, 0.034, 0.034), 0.175), head],
		[_shifted(Sculptor.octagon(1.745, 0.052, 0.045, 0.045), 0.165), head],
		[_shifted(Sculptor.octagon(1.785, 0.028, 0.030, 0.030), 0.125), head]], hair)
	for lock: Array in [
			[Vector3(0.0, 1.70, 0.175), 0.046, Vector3(0.012, 1.49, 0.215)],
			[Vector3(-0.088, 1.70, -0.045), 0.026, Vector3(-0.112, 1.55, -0.075)],
			[Vector3(0.088, 1.70, -0.045), 0.026, Vector3(0.112, 1.55, -0.075)],
			[Vector3(0.030, 1.765, -0.085), 0.036, Vector3(-0.072, 1.700, -0.130)]]:
		_lock(s, lock, hair)
	_bare_limbs(s, 0.74, 0.86, 0.86, 0.64)
	return s


## Bare arms, hands, legs and feet, with the underwear's legs down to `hem`.
func _bare_limbs(s: Sculptor, arms: float, legs: float, hands: float, hem: float) -> void:
	var skin := func(p: Vector3, _n: Vector3, noise: float) -> Color:
		return _shade(SKIN, 0.62 if p.y > 0.12 else 0.52, noise, 0.2)
	for side: String in SIDES:
		var cuff := _player_arm(s, side, skin, arms)
		Hand.sculpt(s, cuff, "." + side, SIDES[side], BONES["hand." + side][1], _on, func(light: float, p: Vector3, n: Vector3, noise: float) -> Color:
			return _fine_skin(light, p, n, noise), hands)
		s.pixels_per_meter = PixelSize.for_scale(ZombieModel.SCALE)
		_leg(s, side, func(p: Vector3, n: Vector3, noise: float) -> Color:
			if p.y > hem:
				return _shade(UNDERWEAR, 0.45, noise)
			if absf(p.y - 0.49) < 0.03 and n.z < -0.2:
				return _shade(SKIN, 0.48, noise, 0.2) # knees
			return skin.call(p, n, noise), legs)
		var x: float = SIDES[side] * 0.095
		var foot := _on("foot." + side)
		s.loft([
			[Sculptor.octagon(0.005, 0.040, 0.155, 0.055, x), foot],
			[Sculptor.octagon(0.035, 0.046, 0.162, 0.060, x), foot],
			[Sculptor.octagon(0.075, 0.042, 0.100, 0.058, x), foot],
			[Sculptor.octagon(0.130, 0.040, 0.046, 0.052, x), foot]], func(p: Vector3, n: Vector3, noise: float) -> Color:
				if p.z < -0.125 and posmod(int((p.x + 1.0) * 40.0), 2) == 0:
					return _shade(SKIN, 0.38, noise, 0.2) # between the toes
				return skin.call(p, n, noise))


## An arm as other people have it, but with a forearm as fine as the hand, since it is
## right before the eyes in first person. Leaves the sculptor at those fine pixels.
func _player_arm(s: Sculptor, side: String, skin: Callable, thickness: float) -> Array:
	var x: float = SIDES[side] * 0.21
	var upper := "upper_arm." + side
	var fore := "forearm." + side
	var ring := func(y: float, wide: float, deep: float, bones: Dictionary, inset := 0.0) -> Array:
		return [Sculptor.hexagon(Vector3(x - SIDES[side] * inset, y, 0), wide * thickness, deep * thickness), bones]
	# Lower at the shoulder, to stay inside sleeves.
	var elbow: Array = ring.call(1.10, 0.053, 0.058, _between(upper, fore))
	s.loft([ring.call(1.415, 0.040, 0.045, _on(upper), 0.035), ring.call(1.365, 0.080, 0.085, _on(upper), 0.010), ring.call(1.27, 0.068, 0.072, _on(upper)),
		ring.call(1.15, 0.055, 0.058, _on(upper)), elbow], skin, true, false)
	# Keep the six sleeve corners at the elbow. The extra vertices let the two
	# muscles taper separately into the asymmetric cross section of the wrist.
	var elbow_edge := PackedVector3Array()
	var rim: PackedVector3Array = elbow[0]
	var sign_x: float = SIDES[side]
	for i in 6:
		var k := posmod(1 - i if sign_x > 0 else 4 + i, 6)
		var next := posmod(k - int(sign_x), 6)
		elbow_edge.append(rim[k])
		elbow_edge.append(rim[k].lerp(rim[next], 0.5))
	var wrist: Vector3 = BONES["hand." + side][1]
	var section := func(y: float, wide: float, front: float, back: float, offset: float) -> Array:
		var points := Hand.section(wrist, sign_x, y, wide, wide, front, back, thickness)
		for i in points.size():
			points[i].z += offset * 0.001
		return [points, _on(fore)]
	var cuff: Array = section.call(38, 28, 37, 36, 0)
	s.atlas_width = 256
	s.pixels_per_meter = Held.CLOSE_PIXELS
	s.loft([[elbow_edge, elbow[1]], section.call(222, 54, 60, 57, -3),
		section.call(188, 52, 61, 56, -5), section.call(148, 45, 55, 49, -5),
		section.call(97, 35, 45, 41, -3), section.call(62, 30, 39, 37, -1), cuff],
		func(at: Vector3, n: Vector3, noise: float) -> Color:
			var p := (at - wrist) * 1000.0
			# Two planes either side of the radius, picked out in long patches.
			var across := p.z + 0.10 * p.y
			var light := 2.18 - 0.17 * n.z
			if absf(n.x) > 0.45:
				var ridge := absf(across) - 6.0 - p.y * 0.085
				light += 0.29 * (1.0 - smoothstep(1.0, 6.0, absf(ridge)))
				light -= 0.27 * smoothstep(5.0, 11.0, ridge)
			return _fine_skin(light, p, n, noise), false, false)
	return cuff


## Cluster the brush marks along the arm. Keep the brightest tone for nails and knuckles.
func _fine_skin(light: float, p: Vector3, n: Vector3, noise: float) -> Color:
	const FLESH := ["714034", "94533c", "a36549", "b27655", "bf8460", "cb916a", "dba67e", "ebbf98", "f2cda8"]
	var row := floorf((p.x + p.z + p.y * 0.09) / 3.6)
	var stroke := sin(row * 1.9 + p.y * 0.055) + sin(row * 0.8 - p.y * 0.034 + n.x)
	var patch := sin(p.z * 0.14 + p.y * 0.06) + cos(p.x * 0.16 - p.y * 0.09)
	var value := 2.0 * light + 0.27 * patch + 0.16 * stroke + (noise - 0.5) * 0.2
	return Color(FLESH[clampi(roundi(value), 0, FLESH.size() - 1)])


func _pants() -> Sculptor:
	var s := _sculptor()
	_seat(s, func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y > 0.95:
			return _shade(METAL, 0.9, noise) if n.z < -0.5 and absf(p.x) < 0.02 else _shade(LEATHER, 0.4, noise) # belt
		return _shade(TROUSERS, 0.65, noise))
	for side: String in SIDES:
		var trousers := func(p: Vector3, n: Vector3, noise: float) -> Color:
			if absf(p.y - 0.49) < 0.055 and n.z < -0.2:
				return _shade(LEATHER, 0.75, noise) # knee pads
			if n.x * SIDES[side] > 0.5 and p.y > 0.62 and p.y < 0.76:
				return _shade(TROUSERS, 0.2, noise) # thigh pocket
			return _shade(TROUSERS, 0.35 + p.y * 0.45, noise)
		_leg(s, side, trousers, 1.0)
	return s


## Worn with any trousers, since there is no slot for shoes.
func _boots() -> Sculptor:
	var s := _sculptor()
	for side: String in SIDES:
		var boot := func(p: Vector3, _n: Vector3, noise: float) -> Color:
			if p.y < 0.03:
				return _shade(RUBBER, 0.5, noise)
			return _shade(LEATHER, 0.45 + p.y * 2.0, noise)
		_boot(s, side, boot, true, true)
	return s


## The seat of a pair of trousers, a little out from the hips.
func _seat(s: Sculptor, paint: Callable) -> void:
	_torso(s, [[0.80, 0.116, 0.094, 0.096], [0.88, 0.169, 0.114, 0.130], [0.96, 0.159, 0.108, 0.110], [0.985, 0.155, 0.106, 0.106]], paint)


## Worn pale down the front of the thighs, with hems that fall over the boots.
func _jeans() -> Sculptor:
	var s := _sculptor()
	_seat(s, func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y > 0.955:
			return _shade(PALE, 0.05 if absf(absf(p.x) - 0.10) < 0.013 else 0.6, noise) # belt loops
		if n.z > 0.4 and p.y > 0.85 and absf(absf(p.x) - 0.075) < 0.045 and (p.y > 0.915 or absf(absf(p.x) - 0.075) > 0.030):
			return _shade(PALE, 0.1, noise) # the edges of the back pockets
		return _shade(PALE, 0.45, noise))
	for side: String in SIDES:
		var x: float = SIDES[side] * 0.095
		var at := func(y: float, w: float, d: float, z := 0.0) -> PackedVector3Array:
			return Sculptor.hexagon(Vector3(x, y, z), w, d)
		s.loft([
			[at.call(0.94, 0.066, 0.073), _on("thigh." + side)],
			[at.call(0.80, 0.081, 0.089), _on("thigh." + side)],
			[at.call(0.55, 0.066, 0.073), _on("thigh." + side)],
			[at.call(0.49, 0.064, 0.072, -0.004), _between("thigh." + side, "shin." + side)],
			[at.call(0.43, 0.063, 0.071), _on("shin." + side)],
			[at.call(0.30, 0.065, 0.075, 0.010), _on("shin." + side)],
			[at.call(0.20, 0.077, 0.094, 0.004), _on("shin." + side)],
			[at.call(0.085, 0.078, 0.098, 0.004), _on("shin." + side)]], func(p: Vector3, n: Vector3, noise: float) -> Color:
				if p.y < 0.11 or absf(n.x) > 0.6 and absf(p.z) < 0.013:
					return _shade(PALE, 0.1, noise) # hems and side seams
				if n.z < -0.3 and p.y > 0.42 and p.y < 0.80:
					return _shade(PALE, 0.95 if absf(p.x - x) < 0.035 else 0.7, noise)
				return _shade(PALE, 0.42, noise))
	return s


## Loose, tucked into the boots, with a bulging pocket on each thigh.
func _cargo_pants() -> Sculptor:
	var s := _sculptor()
	_seat(s, func(p: Vector3, _n: Vector3, noise: float) -> Color:
		return _shade(PALE, 0.15 if p.y > 0.955 else 0.6, noise))
	for side: String in SIDES:
		var out: float = SIDES[side]
		var x := out * 0.095
		var thigh := _on("thigh." + side)
		var shin := _on("shin." + side)
		var at := func(y: float, w: float, d: float, z := 0.0) -> PackedVector3Array:
			return Sculptor.hexagon(Vector3(x, y, z), w, d)
		s.loft([
			[at.call(0.94, 0.069, 0.076), thigh],
			[at.call(0.80, 0.088, 0.096), thigh],
			[at.call(0.55, 0.078, 0.086), thigh],
			[at.call(0.49, 0.073, 0.082, -0.004), _between("thigh." + side, "shin." + side)],
			[at.call(0.43, 0.075, 0.082), shin],
			[at.call(0.27, 0.080, 0.088, 0.008), shin],
			[at.call(0.19, 0.058, 0.064, 0.002), shin],
			[at.call(0.12, 0.046, 0.050, 0.002), shin]], func(p: Vector3, n: Vector3, noise: float) -> Color:
				if absf(p.y - 0.545) < 0.013 or absf(p.y - 0.42) < 0.013:
					return _shade(PALE, 0.1, noise) # seams round a doubled knee
				if n.z < -0.3 and p.y > 0.43 and p.y < 0.54:
					return _shade(PALE, 0.85, noise)
				return _shade(PALE, 0.6 - 0.3 * float(_blotch(p, 15.0, 6.0) > 0.7), noise))
		var pocket := func(p: Vector3, _n: Vector3, noise: float) -> Color:
			if p.y > 0.70:
				return _shade(PALE, 0.95 if p.y > 0.72 else 0.05, noise) # the flap and its shadow
			return _shade(PALE, 0.5, noise)
		s.loft([
			[Sculptor.octagon(0.585, 0.018, 0.045, 0.050, x + out * 0.072, 0.3), thigh],
			[Sculptor.octagon(0.605, 0.028, 0.055, 0.060, x + out * 0.076, 0.3), thigh],
			[Sculptor.octagon(0.735, 0.028, 0.055, 0.060, x + out * 0.082, 0.3), thigh],
			[Sculptor.octagon(0.760, 0.016, 0.050, 0.055, x + out * 0.080, 0.3), thigh]], pocket)
	return s


func _tshirt() -> Sculptor:
	var s := _sculptor()
	_torso(s, [[0.86, 0.178, 0.123, 0.137], [0.96, 0.166, 0.114, 0.113], [1.08, 0.145, 0.099, 0.095],
		[1.24, 0.179, 0.124, 0.110], [1.36, 0.193, 0.118, 0.110], [1.43, 0.128, 0.079, 0.090], [1.455, 0.090, 0.066, 0.075]], func(p: Vector3, _n: Vector3, noise: float) -> Color:
		if p.y > 1.445 or p.y < 0.88:
			return _shade(PALE, 0.1, noise)
		return _shade(PALE, 0.45 + (p.y - 0.9) * 0.6 - 0.25 * float(_blotch(p, 14.0, 3.0) > 0.7), noise))
	for side: String in SIDES:
		var x: float = SIDES[side] * 0.21
		var upper := _on("upper_arm." + side)
		s.loft([
			[Sculptor.hexagon(Vector3(x - SIDES[side] * 0.035, 1.437, 0), 0.040, 0.044), upper],
			[Sculptor.hexagon(Vector3(x - SIDES[side] * 0.010, 1.387, 0), 0.077, 0.081), upper],
			[Sculptor.hexagon(Vector3(x, 1.27, 0), 0.068, 0.072), upper],
			[Sculptor.hexagon(Vector3(x, 1.17, 0), 0.066, 0.070), upper]], func(p: Vector3, _n: Vector3, noise: float) -> Color:
				return _shade(PALE, 0.2 if p.y < 1.195 else 0.6, noise))
	return s


func _jacket() -> Sculptor:
	var s := _sculptor()
	var jacket := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y < 0.92:
			return _shade(JACKET_TRIM, 0.5, noise)
		if p.y > 1.42:
			return _shade(JACKET_TRIM, 0.7, noise) # collar
		if n.z < -0.5 and absf(p.x) < 0.017:
			return _shade(METAL, 0.8, noise) # zip
		if n.z < -0.4 and absf(p.y - 1.03) < 0.017 and absf(p.x) > 0.05:
			return _shade(JACKET_TRIM, 0.6, noise) # pockets
		return _shade(JACKET, 0.3 + (p.y - 0.9) * 0.75, noise)
	_torso(s, [[0.84, 0.200, 0.145, 0.140], [0.96, 0.172, 0.120, 0.115], [1.08, 0.150, 0.105, 0.100],
		[1.24, 0.185, 0.130, 0.115], [1.36, 0.200, 0.125, 0.115], [1.43, 0.135, 0.085, 0.095], [1.49, 0.075, 0.070, 0.075]], jacket)
	for side: String in SIDES:
		var sleeve := func(p: Vector3, n: Vector3, noise: float) -> Color:
			if p.y < 0.895:
				return _shade(JACKET_TRIM, 0.6, noise)
			if absf(p.y - 1.10) < 0.045 and n.z > 0.2:
				return _shade(LEATHER, 0.7, noise) # elbow patches
			return _shade(JACKET, 0.35 + (p.y - 0.85) * 0.65, noise)
		_arm(s, side, sleeve, 1.0, 0.86)
	return s


## A canvas vest with pouches, over whatever else is worn.
func _vest() -> Sculptor:
	var s := _sculptor()
	var chest := _on("chest")
	_torso(s, [[0.98, 0.186, 0.132, 0.126], [1.08, 0.170, 0.124, 0.114], [1.24, 0.196, 0.146, 0.128], [1.36, 0.206, 0.139, 0.128], [1.44, 0.130, 0.090, 0.104]],
		func(p: Vector3, n: Vector3, noise: float) -> Color:
			if n.z < -0.4 and absf(p.x) < 0.017:
				return _shade(METAL, 0.8, noise) # zip
			if posmod(int(p.y * 40.0), 4) == 0 and p.y < 1.34 and absf(n.y) < 0.5:
				return _shade(WEBBING, 0.2, noise) # rows of webbing
			return _shade(WEBBING, 0.35 + (p.y - 1.0) * 0.7, noise))
	var pouch := func(p: Vector3, _n: Vector3, noise: float) -> Color:
		return _shade(WEBBING, 0.25 if absf(p.y - 1.205) < 0.013 else 0.8, noise)
	for x: float in [-0.105, 0.105]:
		s.loft([
			[_shifted(Sculptor.octagon(1.10, 0.042, 0.018, 0.03, x, 0.3), -0.130), chest],
			[_shifted(Sculptor.octagon(1.12, 0.048, 0.030, 0.03, x, 0.3), -0.132), chest],
			[_shifted(Sculptor.octagon(1.23, 0.048, 0.024, 0.03, x, 0.3), -0.138), chest],
			[_shifted(Sculptor.octagon(1.24, 0.042, 0.010, 0.03, x, 0.3), -0.138), chest]], pouch)
	return s


func _backpack() -> Sculptor:
	var s := _sculptor()
	var strap := func(_p: Vector3, _n: Vector3, noise: float) -> Color: return _shade(LEATHER, 0.6, noise)
	# Deep enough to reach the body with or without a jacket and vest under them.
	for x: float in [-0.115, 0.115]:
		var rings := []
		for at: Vector4 in [Vector4(1.08, -0.100, 0.000, 0.034), Vector4(1.24, -0.126, 0.000, 0.034), Vector4(1.36, -0.118, 0.006, 0.034),
				Vector4(1.425, -0.050, 0.030, 0.014), Vector4(1.43, 0.040, 0.030, 0.000), Vector4(1.36, 0.115, 0.020, 0.020)]:
			rings.append([PackedVector3Array([Vector3(x - 0.022, at.x + at.z, at.y - at.w), Vector3(x + 0.022, at.x + at.z, at.y - at.w),
				Vector3(x + 0.022, at.x - at.z, at.y + at.w), Vector3(x - 0.022, at.x - at.z, at.y + at.w)]), _on("spine" if at.x < 1.16 else "chest")])
		s.loft(rings, strap)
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
	return s


## What only the player has, besides the magazine: a palm and three joints in each finger.
func _more_bones() -> Dictionary:
	var more := GUN_PARTS.duplicate()
	for side: String in SIDES:
		more.merge(Hand.bones("." + side, SIDES[side], BONES["hand." + side][1]))
	return more


## A weapon on the hand at rest. Those that point forward from the wrist are drawn that
## way and then hung.
func _held(weapon: String) -> Sculptor:
	var made := Held.new(_on("hand.R"), _on("magazine"), _on("slide"))
	if Sights.PLACES.has(weapon.to_lower()):
		made.s.pixels_per_meter = Held.CLOSE_PIXELS
		made.s.atlas_width = 256
	made.call(weapon.to_lower())
	var wrist: Vector3 = BONES["hand.R"][1]
	match weapon:
		"Hammer", "Knife":
			return made.hang(wrist, Basis(), PlayerModel.FIST)
		"Ruger1022":
			made.s.atlas_width = 512
			return made.hang(wrist, _pointing_hand(), Held.RIFLE_AT)
	return made.hang(wrist, _pointing_hand(), Held.PISTOL_AT)


# --- The zombies ---
#
# Decaying people, not monsters: skin that has lost its colour, bruised and
# rotting through, in the clothes they died in. Never green.

func _spattered(p: Vector3, at: Vector3, size: float, noise: float) -> bool:
	return p.distance_to(at) < size * (0.55 + noise * 0.75)


## Dead skin in the tones of `palette`, with bruises and patches rotted open.
func _flesh(palette: Array, p: Vector3, light: float, noise: float) -> Color:
	var rot := _blotch(p, 31.0, 5.0)
	if rot > 0.93:
		return _shade(BLOOD, 0.2, noise)
	if rot > 0.87:
		return _shade(BRUISE, 0.4, noise)
	var skin := _shade(palette, light, noise, 0.22)
	var bruise := smoothstep(0.62, 0.85, _blotch(p, 17.0, 1.0))
	return skin.lerp(_shade(BRUISE, light, noise), snappedf(bruise * 0.7, 0.35))


## Clouded eyes in dark sockets, a slack mouth and a wound in one cheek that
## shows the teeth. `wound` is the side it is on: 1 for the right, -1 for the left.
func _dead_face(palette: Array, wound: float, p: Vector3, n: Vector3, noise: float) -> Color:
	var eye := Vector2(absf(p.x) - 0.045, p.y - 1.655)
	if n.z < -0.4 and absf(eye.x) < 0.017 and absf(eye.y) < 0.016:
		return Color("e4e0d2") if p.x > 0.0 else Color("b9b8b0")
	if n.z < -0.4 and absf(eye.x) < 0.030 and eye.y < 0.030 and eye.y > -0.036:
		return _shade(BRUISE, 0.05, noise)
	if n.z < -0.3 and p.y < 1.595 and absf(p.x) < 0.034:
		return _shade(BONE, 0.5, noise) if p.y > 1.575 and noise > 0.35 else _shade(BLOOD, 0.1, noise)
	if n.z < 0.5 and Vector2(p.z + 0.045, p.y - 1.575).length() < 0.036 and p.x * wound > 0.05:
		return _shade(BONE, 0.6, noise) if absf(p.y - 1.575) < 0.013 else _shade(BLOOD, 0.45, noise)
	if _spattered(p, Vector3(0.02, 1.52, -0.10), 0.035, noise):
		return _shade(BLOOD, 0.5, noise)
	return _flesh(palette, p, 0.42 + (p.y - 1.5) * 1.2, noise)


## A balding man in a torn, bloodied shirt and jeans, with one shoe left.
func _zombie_male() -> void:
	var s := _sculptor(ZombieModel.HEIGHTS[Zombie.Kind.MALE])
	var shirt := func(p: Vector3, n: Vector3, noise: float) -> Color:
		# Torn open over the ribs on one side of the front, and at one shoulder blade.
		var tear := Vector2(p.x + 0.075, (p.y - 1.17) * 0.75).length()
		if n.z < -0.3 and tear < 0.085:
			if tear > 0.06:
				return _shade(BLOOD, 0.4, noise)
			return _shade(BONE, 0.6, noise) if posmod(int(p.y * 32.0), 3) == 0 else _shade(BLOOD, 0.6, noise)
		if n.z > 0.2 and Vector2(p.x - 0.09, p.y - 1.29).length() < 0.06:
			return _flesh(PALLID, p, 0.5, noise)
		if _spattered(p, Vector3(0.05, 1.41, -0.10), 0.10, noise) or _spattered(p, Vector3(-0.12, 1.30, 0.10), 0.09, noise):
			return _shade(BLOOD, 0.65, noise)
		if p.y > 1.45:
			return _flesh(PALLID, p, 0.5, noise)
		return _shade(SHIRT, 0.35 + (p.y - 0.85) * 0.75 - 0.3 * float(_blotch(p, 15.0, 4.0) > 0.68), noise)
	_torso(s, [[0.84, 0.180, 0.120, 0.120], [0.96, 0.160, 0.110, 0.105], [1.08, 0.148, 0.098, 0.095],
		[1.24, 0.185, 0.122, 0.120], [1.36, 0.200, 0.110, 0.128], [1.43, 0.128, 0.074, 0.098], [1.49, 0.066, 0.060, 0.064]], shirt, 0.055)

	var face := func(p: Vector3, n: Vector3, noise: float) -> Color:
		# An open wound on top of the head.
		var wound := Vector2(p.x - 0.045, p.z - 0.02).length()
		if p.y > 1.74 and wound < 0.05:
			return _shade(BONE, 0.3, noise) if wound < 0.018 else _shade(BLOOD, 0.7, noise)
		return _dead_face(PALLID, -1.0, p, n, noise)
	_head(s, face, 0.03)
	var head := _on("head")
	var hair := func(_p: Vector3, _n: Vector3, noise: float) -> Color: return _shade(ROT_HAIR, 0.5, noise, 0.9)
	# What hair is left hangs in ragged points.
	for lock: Array in [
			[Vector3(-0.055, 1.77, 0.03), 0.055, Vector3(-0.135, 1.60, 0.07)],
			[Vector3(-0.03, 1.77, -0.04), 0.050, Vector3(-0.10, 1.68, -0.125)],
			[Vector3(-0.02, 1.77, 0.07), 0.055, Vector3(-0.03, 1.56, 0.135)],
			[Vector3(0.06, 1.75, 0.075), 0.040, Vector3(0.10, 1.59, 0.115)]]:
		_lock(s, lock, hair)

	for side: String in SIDES:
		# One sleeve is torn off at the shoulder, the other above the elbow.
		var torn := 1.30 if side == "L" else 1.14
		var arm := func(p: Vector3, _n: Vector3, noise: float) -> Color:
			if p.y > torn + (noise - 0.5) * 0.05:
				return _shade(SHIRT, 0.65, noise)
			if side == "L" and _spattered(p, Vector3(-0.21, 1.02, 0.03), 0.09, noise):
				return _shade(BLOOD, 0.7, noise)
			if p.y < 0.93 and noise > 0.55:
				return _shade(BLOOD, noise * 0.7, noise)
			return _flesh(PALLID, p, 0.55, noise)
		_arm(s, side, arm, 0.94, 0.84)
		_claw(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color:
			return _shade(BLOOD, 0.4, noise) if p.y < 0.73 else _flesh(PALLID, p, 0.45, noise))
		var trousers := func(p: Vector3, n: Vector3, noise: float) -> Color:
			if side == "R" and p.y < 0.33 + (noise - 0.5) * 0.06:
				return _flesh(PALLID, p, 0.45, noise) # ripped off below the knee
			if side == "L" and n.z < -0.2 and absf(p.y - 0.50) < 0.06 and noise > 0.2:
				return _flesh(PALLID, p, 0.5, noise) # bare knee
			if _spattered(p, Vector3(-0.1, 0.72, -0.08), 0.08, noise):
				return _shade(BLOOD, 0.4, noise)
			return _shade(JEANS, 0.3 + p.y * 0.5, noise)
		_leg(s, side, trousers, 0.94)
		var shoe := func(p: Vector3, _n: Vector3, noise: float) -> Color:
			return _flesh(PALLID, p, 0.4, noise) if side == "R" else _shade(LEATHER, 0.4 + p.y * 1.5, noise)
		_boot(s, side, shoe, side == "L")
	_save("zombie", s, _zombie_animations())


## A slighter woman with long matted hair, in a torn blouse and leggings, barefoot.
func _zombie_female() -> void:
	var s := _sculptor(ZombieModel.HEIGHTS[Zombie.Kind.FEMALE])
	var blouse := func(p: Vector3, n: Vector3, noise: float) -> Color:
		# Bitten open at the waist, with one shoulder bare.
		var bite := Vector2(p.x - 0.085, p.y - 1.06).length()
		if n.z < 0.3 and p.x > 0.0 and bite < 0.075 + noise * 0.02:
			return _shade(BONE, 0.4, noise) if bite < 0.045 and posmod(int(p.y * 32.0), 3) == 0 else _shade(BLOOD, 0.5, noise)
		if p.y > 1.44 or p.y > 1.33 - p.x * 0.7 + (noise - 0.5) * 0.03:
			if _spattered(p, Vector3(0.05, 1.45, -0.05), 0.07, noise):
				return _shade(BLOOD, 0.6, noise)
			return _flesh(ASHEN, p, 0.6, noise)
		if _spattered(p, Vector3(-0.05, 1.33, -0.11), 0.09, noise) or _spattered(p, Vector3(0.05, 1.12, 0.10), 0.10, noise):
			return _shade(BLOOD, 0.4, noise)
		return _shade(BLOUSE, 0.35 + (p.y - 0.85) * 0.7 - 0.3 * float(_blotch(p, 15.0, 2.0) > 0.68), noise)
	_torso(s, [[0.84, 0.178, 0.112, 0.128], [0.96, 0.150, 0.098, 0.106], [1.08, 0.112, 0.078, 0.082],
		[1.24, 0.150, 0.124, 0.098], [1.36, 0.165, 0.092, 0.108], [1.43, 0.105, 0.062, 0.084], [1.49, 0.052, 0.048, 0.054]], blouse, 0.045)

	_head(s, func(p: Vector3, n: Vector3, noise: float) -> Color:
		return _dead_face(ASHEN, 1.0, p, n, noise), 0.02)
	var head := _on("head")
	var hair := func(p: Vector3, _n: Vector3, noise: float) -> Color:
		# A bald patch where the scalp has gone.
		if Vector2(p.x + 0.05, p.z - 0.01).length() < 0.032 and p.y > 1.76:
			return _shade(BLOOD, 0.5, noise)
		return _shade(MATTED_HAIR, 0.15 + (p.y - 1.25) * 1.1, noise, 0.7)
	s.loft([
		[_tilted(Sculptor.octagon(1.62, 0.108, -0.035, 0.125), 0.0), head],
		[_tilted(Sculptor.octagon(1.71, 0.116, 0.085, 0.135), 0.30), head],
		[_tilted(Sculptor.octagon(1.775, 0.100, 0.095, 0.112), 0.15), head],
		[_tilted(Sculptor.octagon(1.812, 0.050, 0.050, 0.055), 0.05), head]], hair)
	# Down the back in a flat sheet that ends in points.
	s.loft([
		[_shifted(Sculptor.octagon(1.40, 0.090, 0.012, 0.022), 0.150), head],
		[_shifted(Sculptor.octagon(1.52, 0.112, 0.030, 0.030), 0.110), head],
		[_shifted(Sculptor.octagon(1.70, 0.105, 0.050, 0.050), 0.080), head]], hair)
	for lock: Array in [
			[Vector3(-0.055, 1.41, 0.150), 0.036, Vector3(-0.085, 1.24, 0.165)],
			[Vector3(0.005, 1.41, 0.155), 0.036, Vector3(0.000, 1.19, 0.175)],
			[Vector3(0.060, 1.41, 0.150), 0.034, Vector3(0.080, 1.27, 0.160)],
			[Vector3(-0.092, 1.69, -0.020), 0.034, Vector3(-0.125, 1.40, -0.060)],
			[Vector3(0.092, 1.69, 0.000), 0.034, Vector3(0.120, 1.45, -0.030)],
			[Vector3(-0.070, 1.755, -0.055), 0.030, Vector3(-0.108, 1.60, -0.105)]]:
		_lock(s, lock, hair)

	for side: String in SIDES:
		var arm := func(p: Vector3, n: Vector3, noise: float) -> Color:
			# One sleeve reaches the elbow. The other went with the shoulder.
			if side == "L" and p.y > 1.13 + (noise - 0.5) * 0.06:
				return _shade(BLOUSE, 0.6, noise)
			if side == "R" and n.x > -0.2 and absf(p.y - 0.985) < 0.055:
				return _shade(BONE, 0.7, noise) if absf(p.z) < 0.014 else _shade(BLOOD, 0.5, noise) # down to the bone
			return _flesh(ASHEN, p, 0.6, noise)
		_arm(s, side, arm, 0.76, 0.84)
		_claw(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color:
			return _shade(BLOOD, 0.4, noise) if p.y < 0.73 else _flesh(ASHEN, p, 0.5, noise))
		var leggings := func(p: Vector3, n: Vector3, noise: float) -> Color:
			var hem := 0.24 if side == "R" else 0.40
			if p.y < hem + (noise - 0.5) * 0.06:
				return _flesh(ASHEN, p, 0.5, noise)
			if side == "R" and n.z < 0.2 and Vector2(p.x - 0.12, p.y - 0.66).length() < 0.05:
				return _flesh(ASHEN, p, 0.5, noise) # a hole in the thigh
			return _shade(LEGGINGS, 0.35 + p.y * 0.4, noise)
		_leg(s, side, leggings, 0.86)
		_boot(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color:
			return _shade(BRUISE, 0.3, noise) if p.y < 0.03 else _flesh(ASHEN, p, 0.5, noise), false)
	_save("zombie_female", s, _zombie_animations())


## A starved thing that goes on all fours: bald, all spine and ribs, with the rags of a
## hospital gown round its hips. Its back is what the camera sees.
func _zombie_crawler() -> void:
	var s := _sculptor(ZombieModel.HEIGHTS[Zombie.Kind.CRAWLER])
	var torso := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y < 0.93 + (noise - 0.5) * 0.05:
			return _shade(BLOOD, 0.4, noise) if _spattered(p, Vector3(0.10, 0.86, 0.10), 0.08, noise) else _shade(GOWN, 0.55, noise)
		var light := 0.62
		if n.z > 0.2:
			# Ribs, slanting down from the spine.
			if p.y > 1.08 and p.y < 1.40 and absf(p.x) > 0.03 and fposmod(p.y + absf(p.x) * 0.55, 0.062) < 0.022:
				light = 0.22
			elif absf(p.x) < 0.030:
				light = 0.85
			if Vector2(p.x + 0.085, p.y - 1.20).length() < 0.050 + noise * 0.02:
				return _shade(BONE, 0.7, noise) if fposmod(p.y, 0.05) < 0.020 else _shade(BLOOD, 0.4, noise)
		elif p.y < 1.14 and n.z < -0.2:
			light = 0.35 # an empty belly
		if _spattered(p, Vector3(0.0, 1.40, -0.10), 0.10, noise):
			return _shade(BLOOD, 0.6, noise)
		return _flesh(CLAMMY, p, light, noise)
	_torso(s, [[0.80, 0.120, 0.085, 0.095], [0.88, 0.150, 0.095, 0.110], [0.96, 0.112, 0.066, 0.086], [1.06, 0.090, 0.050, 0.078],
		[1.18, 0.140, 0.108, 0.098], [1.30, 0.165, 0.112, 0.108], [1.39, 0.145, 0.080, 0.098], [1.45, 0.080, 0.055, 0.070], [1.50, 0.046, 0.042, 0.048]], torso, 0.05)
	# The spine stands out in points.
	for i in 9:
		var y := 0.98 + i * 0.053
		var bone := "spine" if y < 1.16 else "chest"
		var back := 0.074 + 0.032 * smoothstep(1.06, 1.24, y) - 0.012 * smoothstep(1.32, 1.42, y)
		s.spike(PackedVector3Array([Vector3(-0.022, y, back), Vector3(0.0, y - 0.022, back), Vector3(0.022, y, back), Vector3(0.0, y + 0.022, back)]),
			Vector3(0, y + 0.012, back + 0.034), _on(bone), func(_p: Vector3, _n: Vector3, noise: float) -> Color: return _shade(CLAMMY, 0.9, noise))

	_head(s, func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y < 1.60 and n.z < -0.2 and absf(p.x) < 0.070:
			return _shade(BONE, 0.7, noise) if absf(p.y - 1.572) < 0.009 and posmod(int((p.x + 1.0) * 70.0), 2) == 0 else _shade(BLOOD, 0.3, noise)
		if p.y > 1.70 and Vector2(p.x - 0.05, p.z - 0.03).length() < 0.042:
			return _shade(BLOOD, 0.5, noise)
		return _dead_face(CLAMMY, 1.0, p, n, noise), 0.055)
	var head := _on("head")
	var hair := func(_p: Vector3, _n: Vector3, noise: float) -> Color: return _shade(ROT_HAIR, 0.5, noise, 0.9)
	for lock: Array in [
			[Vector3(-0.070, 1.72, 0.070), 0.022, Vector3(-0.125, 1.55, 0.130)],
			[Vector3(0.020, 1.74, 0.095), 0.022, Vector3(0.030, 1.53, 0.170)],
			[Vector3(0.085, 1.68, 0.060), 0.020, Vector3(0.140, 1.54, 0.100)]]:
		_lock(s, lock, hair)

	for side: String in SIDES:
		_arm(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color:
			if p.y < (1.00 if side == "R" else 0.90) + (noise - 0.5) * 0.08:
				return _shade(BLOOD, 0.4, noise)
			return _flesh(CLAMMY, p, 0.35 if absf(p.y - 1.10) < 0.03 else 0.6, noise), 0.78, 0.84)
		_long_claw(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color:
			return _shade(BONE, 0.35, noise) if p.y < 0.70 else _shade(BLOOD, 0.3, noise))
		_leg(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color:
			if p.y > (0.72 if side == "R" else 0.82) + (noise - 0.5) * 0.07:
				return _shade(GOWN, 0.4, noise)
			return _flesh(CLAMMY, p, 0.35 if absf(p.y - 0.49) < 0.03 else 0.55, noise), 0.80)
		_boot(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color:
			return _shade(BRUISE, 0.4, noise) if p.z < -0.13 else _flesh(CLAMMY, p, 0.45, noise), false)
	_save("zombie_crawler", s, _crawler_animations())


## Like _claw(), but broad and with fingers spread far enough to run on.
func _long_claw(s: Sculptor, side: String, paint: Callable) -> void:
	var x: float = SIDES[side] * (0.21 + _build.shoulders)
	var inward: float = -SIDES[side]
	var hand := _on("hand." + side)
	s.loft([
		[Sculptor.hexagon(Vector3(x, 0.87, 0), 0.026, 0.034), hand],
		[Sculptor.hexagon(Vector3(x, 0.770, 0), 0.026, 0.064), hand]], paint)
	for z: float in [-0.050, -0.016, 0.018, 0.050]:
		s.spike(Sculptor.hexagon(Vector3(x, 0.78, z), 0.018, 0.018), Vector3(x + inward * 0.045, 0.595, z * 2.3), hand, paint)
	s.spike(Sculptor.hexagon(Vector3(x, 0.83, -0.045), 0.018, 0.018), Vector3(x + inward * 0.04, 0.740, -0.135), hand, paint)


## A bald man whose belly hangs out from under a work shirt with braces, split
## open on one side.
func _zombie_fat_male() -> void:
	var s := _sculptor(ZombieModel.HEIGHTS[Zombie.Kind.FAT_MALE])
	var shirt := func(p: Vector3, n: Vector3, noise: float) -> Color:
		var split := Vector2(p.x + 0.13, (p.y - 1.0) * 0.8)
		if n.z < 0.2 and p.z < 0.0 and split.length() < 0.085 + noise * 0.02:
			return _shade(BLOOD, 0.75 if posmod(int((p.y + p.x * 0.6) * 26.0), 3) == 0 else 0.25, noise)
		if p.y < 0.83:
			return _shade(LEATHER, 0.4, noise) if p.y > 0.80 else _shade(CORDUROY, 0.5, noise)
		if p.y > 1.46:
			return _flesh(PALLID, p, 0.45, noise)
		var hem := 0.94 if n.z < 0.3 else 0.87
		if p.y < hem + (noise - 0.5) * 0.03:
			return _flesh(PALLID, p, 0.5, noise)
		if absf(absf(p.x) - 0.125) < 0.024 and absf(n.x) < 0.9:
			return _shade(BRACES, 0.5, noise)
		if _spattered(p, Vector3(0.03, 1.38, -0.17), 0.12, noise) or _spattered(p, Vector3(0.12, 1.20, 0.18), 0.09, noise):
			return _shade(BLOOD, 0.55, noise)
		return _shade(WORK_SHIRT, 0.35 + (p.y - 0.9) * 0.7 - 0.25 * float(_blotch(p, 13.0, 4.0) > 0.66), noise)
	_torso(s, [[0.75, 0.215, 0.150, 0.180], [0.84, 0.275, 0.250, 0.215], [0.94, 0.305, 0.325, 0.215], [1.05, 0.310, 0.335, 0.205],
		[1.17, 0.290, 0.290, 0.190], [1.28, 0.270, 0.220, 0.185], [1.38, 0.235, 0.155, 0.170], [1.45, 0.150, 0.095, 0.125], [1.50, 0.095, 0.080, 0.090]], shirt)

	var face := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y > 1.62 and p.y < 1.70 and p.z > 0.0:
			return _shade(GREY_HAIR, 0.4, noise, 0.8) # what is left round the back
		if p.y < 1.60 and p.y > 1.52 and absf(p.x) > 0.040 and n.z < 0.0 and noise > 0.45:
			return _shade(GREY_HAIR, 0.3, noise) # stubble
		if p.y > 1.73 and Vector2(p.x + 0.04, p.z + 0.02).length() < 0.045:
			return _shade(BLOOD, 0.6, noise)
		return _dead_face(PALLID, 1.0, p, n, noise)
	_head(s, face, 0.025)
	_jowls(s, func(p: Vector3, _n: Vector3, noise: float) -> Color: return _flesh(PALLID, p, 0.42, noise))

	for side: String in SIDES:
		var arm := func(p: Vector3, _n: Vector3, noise: float) -> Color:
			if p.y > (1.13 if side == "R" else 1.20) + (noise - 0.5) * 0.04:
				return _shade(WORK_SHIRT, 0.6, noise)
			if side == "R" and _spattered(p, Vector3(0.33, 1.0, -0.03), 0.08, noise):
				return _shade(BLOOD, 0.6, noise)
			return _flesh(PALLID, p, 0.55, noise)
		_arm(s, side, arm, 1.32, 0.85)
		_claw(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color:
			return _shade(BLOOD, 0.4, noise) if p.y < 0.73 else _flesh(PALLID, p, 0.45, noise))
		var trousers := func(p: Vector3, n: Vector3, noise: float) -> Color:
			if side == "L" and n.z < 0.0 and absf(p.y - 0.47) < 0.07 and noise > 0.25:
				return _flesh(PALLID, p, 0.5, noise)
			return _shade(CORDUROY, 0.3 + p.y * 0.5, noise)
		_leg(s, side, trousers, 1.42)
		_boot(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color:
			return _shade(ROT_HAIR if p.y > 0.03 else RUBBER, 0.5, noise), true)
	_save("zombie_fat", s, _zombie_animations())


## A grey-haired woman in a torn house dress, with one slipper left.
func _zombie_fat_female() -> void:
	var s := _sculptor(ZombieModel.HEIGHTS[Zombie.Kind.FAT_FEMALE])
	var dress := func(p: Vector3, n: Vector3, noise: float) -> Color:
		var bite := Vector2(p.x - 0.14, p.y - 1.02).length()
		if n.z < 0.2 and p.z < 0.0 and bite < 0.075 + noise * 0.025:
			return _shade(BLOOD, 0.8 if posmod(int((p.y - p.x * 0.6) * 26.0), 3) == 0 else 0.25, noise)
		if p.y > 1.42 or (n.z < 0.0 and p.y > 1.31 + absf(p.x) * 0.9):
			return _flesh(ASHEN, p, 0.55, noise)
		if _spattered(p, Vector3(-0.06, 1.30, -0.20), 0.13, noise) or _spattered(p, Vector3(-0.13, 0.80, -0.22), 0.11, noise) or _spattered(p, Vector3(0.10, 1.18, 0.18), 0.10, noise):
			return _shade(BLOOD, 0.45, noise)
		# Small flowers in staggered rows.
		var row := floorf(p.y * 11.0)
		var along := (p.x if absf(n.z) > 0.5 else p.z) * 11.0 + 0.5 * fposmod(row, 2.0)
		if Vector2(fposmod(along, 1.0) - 0.5, fposmod(p.y * 11.0, 1.0) - 0.5).length() < 0.24:
			return _shade(SLIPPER, 0.6, noise)
		return _shade(DRESS, 0.25 + (p.y - 0.6) * 0.65 - 0.25 * float(_blotch(p, 13.0, 2.0) > 0.68), noise)
	_torso(s, [[0.64, 0.325, 0.290, 0.290], [0.80, 0.315, 0.290, 0.270], [0.93, 0.310, 0.300, 0.240], [1.04, 0.280, 0.280, 0.200],
		[1.14, 0.265, 0.255, 0.180], [1.26, 0.255, 0.265, 0.170], [1.37, 0.220, 0.150, 0.155], [1.44, 0.135, 0.085, 0.110], [1.50, 0.080, 0.070, 0.080]], dress, 0.05, true)

	_head(s, func(p: Vector3, n: Vector3, noise: float) -> Color:
		return _dead_face(ASHEN, -1.0, p, n, noise), 0.02)
	_jowls(s, func(p: Vector3, _n: Vector3, noise: float) -> Color: return _flesh(ASHEN, p, 0.45, noise))
	var head := _on("head")
	var hair := func(p: Vector3, _n: Vector3, noise: float) -> Color:
		if Vector2(p.x - 0.06, p.z + 0.01).length() < 0.030 and p.y > 1.74:
			return _shade(BLOOD, 0.5, noise)
		return _shade(GREY_HAIR, 0.35 + (p.y - 1.6) * 1.6, noise, 0.8)
	s.loft([
		[_tilted(Sculptor.octagon(1.59, 0.112, -0.030, 0.125), 0.0), head],
		[_tilted(Sculptor.octagon(1.70, 0.124, 0.095, 0.145), 0.25), head],
		[_tilted(Sculptor.octagon(1.78, 0.104, 0.095, 0.115), 0.15), head],
		[_tilted(Sculptor.octagon(1.815, 0.050, 0.050, 0.055), 0.05), head]], hair)
	# A bun that has half come down.
	s.loft([
		[_shifted(Sculptor.octagon(1.735, 0.040, 0.035, 0.035), 0.125), head],
		[_shifted(Sculptor.octagon(1.775, 0.064, 0.058, 0.058), 0.120), head],
		[_shifted(Sculptor.octagon(1.840, 0.058, 0.052, 0.052), 0.105), head],
		[_shifted(Sculptor.octagon(1.870, 0.028, 0.026, 0.026), 0.095), head]], hair)
	for lock: Array in [
			[Vector3(-0.095, 1.66, -0.01), 0.032, Vector3(-0.140, 1.46, -0.05)],
			[Vector3(0.075, 1.63, 0.105), 0.036, Vector3(0.110, 1.43, 0.150)],
			[Vector3(0.095, 1.68, -0.02), 0.028, Vector3(0.130, 1.55, -0.07)]]:
		_lock(s, lock, hair)

	for side: String in SIDES:
		var arm := func(p: Vector3, _n: Vector3, noise: float) -> Color:
			if p.y > (1.26 if side == "L" else 1.32) + (noise - 0.5) * 0.04:
				return _shade(DRESS, 0.55, noise)
			if side == "L" and _spattered(p, Vector3(-0.30, 1.0, -0.04), 0.07, noise):
				return _shade(BLOOD, 0.5, noise)
			return _flesh(ASHEN, p, 0.58, noise)
		_arm(s, side, arm, 1.25, 0.85)
		_claw(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color:
			return _shade(BLOOD, 0.4, noise) if p.y < 0.73 else _flesh(ASHEN, p, 0.5, noise))
		_leg(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color: return _flesh(ASHEN, p, 0.5, noise), 1.36)
		var slipper := func(p: Vector3, _n: Vector3, noise: float) -> Color:
			if side == "R" or p.y > 0.10:
				return _flesh(ASHEN, p, 0.45, noise)
			return _shade(SLIPPER, 0.6 if p.y > 0.03 else 0.1, noise)
		_boot(s, side, slipper, true)
	_save("zombie_fat_female", s, _zombie_animations())


## Folds of fat under the jaw, in place of a neck.
func _jowls(s: Sculptor, paint: Callable) -> void:
	s.loft([
		[Sculptor.octagon(1.43, 0.115, 0.085, 0.105), _between("chest", "head")],
		[Sculptor.octagon(1.50, 0.112, 0.098, 0.100), _on("head")],
		[Sculptor.octagon(1.57, 0.104, 0.100, 0.100), _on("head")],
		[Sculptor.octagon(1.62, 0.085, 0.080, 0.090), _on("head")]], paint)


## A huge man, bare-chested, in torn tracksuit trousers, with a strip of hair.
func _zombie_muscular_male() -> void:
	var s := _sculptor(ZombieModel.HEIGHTS[Zombie.Kind.MUSCULAR_MALE])
	var torso := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y < 0.90:
			return _shade(PIPING, 0.4, noise) if p.y > 0.87 else _shade(TRACKSUIT, 0.5, noise)
		# A chunk is missing from one side, down to the ribs.
		var gash := Vector2(p.x - 0.13, (p.y - 1.13) * 0.8).length()
		if n.z < 0.3 and p.z < 0.04 and gash < 0.062 + noise * 0.02:
			return _shade(BONE, 0.6, noise) if gash < 0.05 and posmod(int(p.y * 30.0), 3) == 0 else _shade(BLOOD, 0.4, noise)
		if _spattered(p, Vector3(-0.03, 1.40, -0.16), 0.11, noise):
			return _shade(BLOOD, 0.6, noise)
		return _flesh(PALLID, p, _muscle(p, n), noise)
	_torso(s, [[0.80, 0.165, 0.125, 0.150], [0.92, 0.160, 0.120, 0.125], [1.04, 0.170, 0.125, 0.115], [1.16, 0.222, 0.150, 0.150],
		[1.26, 0.262, 0.200, 0.172], [1.36, 0.262, 0.190, 0.178], [1.43, 0.205, 0.115, 0.150], [1.49, 0.115, 0.085, 0.110]], torso)
	_bull_neck(s, PALLID, 1.0)

	_head(s, func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y > 1.60 and n.y > -0.5 and p.z > -0.06 and noise > 0.2:
			return _shade(ROT_HAIR, 0.95, noise) # shaved
		return _dead_face(PALLID, 1.0, p, n, noise), 0.02)
	var head := _on("head")
	var hair := func(_p: Vector3, _n: Vector3, noise: float) -> Color: return _shade(ROT_HAIR, 0.45, noise, 0.9)
	for tuft: Array in [[-0.060, 1.865, -0.085], [-0.010, 1.890, 0.000], [0.045, 1.870, 0.085], [0.090, 1.780, 0.165]]:
		var z: float = tuft[0]
		var y := 1.77 if z < 0.08 else 1.70
		s.spike(PackedVector3Array([Vector3(-0.026, y, z - 0.045), Vector3(0.026, y, z - 0.045), Vector3(0.026, y, z + 0.045), Vector3(-0.026, y, z + 0.045)]), Vector3(0, tuft[1], tuft[2]), head, hair)

	for side: String in SIDES:
		_strong_arm(s, side, func(p: Vector3, n: Vector3, noise: float) -> Color:
			if side == "L" and _spattered(p, Vector3(-0.27, 0.98, -0.03), 0.09, noise):
				return _shade(BLOOD, 0.6, noise)
			return _flesh(PALLID, p, _arm_muscle(p, n), noise), 1.0)
		_fist(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color:
			return _shade(BLOOD, 0.5, noise) if p.y < 0.79 else _flesh(PALLID, p, 0.5, noise), 1.5)
		var trousers := func(p: Vector3, n: Vector3, noise: float) -> Color:
			var torn := 0.44 if side == "R" else 0.20
			if p.y < torn + (noise - 0.5) * 0.07:
				return _flesh(PALLID, p, 0.5, noise)
			if n.x * SIDES[side] > 0.5 and absf(p.z) < 0.022:
				return _shade(PIPING, 0.5, noise)
			if side == "L" and _spattered(p, Vector3(-0.12, 0.66, -0.10), 0.08, noise):
				return _shade(BLOOD, 0.3, noise)
			return _shade(TRACKSUIT, 0.3 + p.y * 0.5, noise)
		_leg(s, side, trousers, 1.28)
		_boot(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color: return _flesh(PALLID, p, 0.45, noise), true)
	_save("zombie_muscular", s, _zombie_animations())


## A tall athlete in a sports top and shorts, with a high ponytail.
func _zombie_muscular_female() -> void:
	var s := _sculptor(ZombieModel.HEIGHTS[Zombie.Kind.MUSCULAR_FEMALE])
	var torso := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y < 0.93:
			return _shade(PIPING, 0.5, noise) if p.y > 0.90 else _shade(LYCRA, 0.5, noise)
		var gash := Vector2(p.x + 0.10, (p.y - 1.05) * 0.8).length()
		if n.z < 0.3 and p.z < 0.04 and gash < 0.045 + noise * 0.02:
			return _shade(BLOOD, 0.4, noise)
		var strap := absf(absf(p.x) - 0.100) < 0.028 and p.y < 1.47
		if (p.y > 1.18 and p.y < 1.35 - absf(p.x) * 0.2) or (p.y >= 1.18 and strap):
			if _spattered(p, Vector3(0.03, 1.33, -0.16), 0.10, noise):
				return _shade(BLOOD, 0.4, noise)
			return _shade(PIPING, 0.5, noise) if p.y < 1.21 else _shade(LYCRA, 0.55, noise)
		if _spattered(p, Vector3(0.02, 1.42, -0.12), 0.08, noise):
			return _shade(BLOOD, 0.6, noise)
		return _flesh(ASHEN, p, _muscle(p, n), noise)
	_torso(s, [[0.80, 0.180, 0.120, 0.150], [0.92, 0.155, 0.108, 0.120], [1.04, 0.142, 0.102, 0.100], [1.15, 0.180, 0.125, 0.122],
		[1.26, 0.215, 0.172, 0.140], [1.36, 0.215, 0.140, 0.145], [1.43, 0.160, 0.092, 0.120], [1.49, 0.085, 0.068, 0.085]], torso)
	_bull_neck(s, ASHEN, 0.80)

	_head(s, func(p: Vector3, n: Vector3, noise: float) -> Color: return _dead_face(ASHEN, -1.0, p, n, noise), 0.02)
	var head := _on("head")
	var hair := func(p: Vector3, _n: Vector3, noise: float) -> Color:
		if absf(p.y - 1.80) < 0.022 and p.z > 0.09 and p.z < 0.15:
			return _shade(PIPING, 0.6, noise) # what ties it
		return _shade(ROT_HAIR, 0.5, noise, 0.9)
	s.loft([
		[_tilted(Sculptor.octagon(1.62, 0.106, -0.045, 0.122), 0.0), head],
		[_tilted(Sculptor.octagon(1.71, 0.110, 0.080, 0.130), 0.30), head],
		[_tilted(Sculptor.octagon(1.775, 0.092, 0.088, 0.108), 0.15), head],
		[_tilted(Sculptor.octagon(1.808, 0.046, 0.046, 0.050), 0.05), head]], hair)
	s.loft([
		[_shifted(Sculptor.octagon(1.775, 0.026, 0.026, 0.026), 0.105), head],
		[_shifted(Sculptor.octagon(1.835, 0.036, 0.032, 0.036), 0.150), head],
		[_shifted(Sculptor.octagon(1.780, 0.048, 0.030, 0.045), 0.215), head],
		[_shifted(Sculptor.octagon(1.640, 0.042, 0.026, 0.036), 0.235), head]], hair)
	for lock: Array in [
			[Vector3(-0.012, 1.645, 0.235), 0.030, Vector3(-0.040, 1.40, 0.225)],
			[Vector3(0.016, 1.645, 0.230), 0.028, Vector3(0.045, 1.47, 0.250)]]:
		_lock(s, lock, hair)

	for side: String in SIDES:
		_strong_arm(s, side, func(p: Vector3, n: Vector3, noise: float) -> Color:
			if side == "R" and n.x > -0.2 and absf(p.y - 1.22) < 0.05:
				return _shade(BLOOD, 0.4, noise)
			if p.y < 0.925 and p.y > 0.875:
				return _shade(PIPING, 0.4, noise) # a wristband
			return _flesh(ASHEN, p, _arm_muscle(p, n), noise), 0.80)
		_fist(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color:
			return _shade(BLOOD, 0.5, noise) if p.y < 0.79 else _flesh(ASHEN, p, 0.5, noise), 1.2)
		var shorts := func(p: Vector3, n: Vector3, noise: float) -> Color:
			if p.y > 0.66 + (noise - 0.5) * 0.02:
				return _shade(PIPING, 0.5, noise) if n.x * SIDES[side] > 0.5 and absf(p.z) < 0.022 else _shade(LYCRA, 0.5, noise)
			if side == "L" and n.z < 0.2 and absf(p.y - 0.45) < 0.06 and noise > 0.3:
				return _shade(BLOOD, 0.5, noise)
			return _flesh(ASHEN, p, 0.50 + 0.18 * cos((p.y - 0.60) * 22.0), noise)
		_leg(s, side, shorts, 1.14)
		_boot(s, side, func(p: Vector3, _n: Vector3, noise: float) -> Color:
			if p.y < 0.035:
				return _shade(RUBBER, 0.6, noise)
			return _shade(LYCRA, 0.8, noise) if p.y < 0.13 else _shade(RUBBER, 0.9, noise), true)
	_save("zombie_muscular_female", s, _zombie_animations())


## How lit bare skin of the trunk is, from 0 to 1, with the muscles shaded in.
func _muscle(p: Vector3, n: Vector3) -> float:
	var light := 0.62
	if n.z < -0.25:
		if absf(p.x) < 0.013:
			light -= 0.28 # down the middle
		if p.y > 1.18 and p.y < 1.23:
			light -= 0.32 # under the chest
		elif p.y <= 1.18 and absf(p.x) < 0.105 and fposmod(p.y - 0.93, 0.075) < 0.018:
			light -= 0.25 # between the rows of the belly
		elif p.y <= 1.18 and absf(absf(p.x) - 0.110) < 0.013:
			light -= 0.22
	elif n.z > 0.25:
		if absf(p.x) < 0.018:
			light -= 0.30 # the spine
		elif absf(p.y - (1.25 + absf(p.x) * 0.5)) < 0.016:
			light -= 0.22 # below the shoulder blades
	return light


func _arm_muscle(p: Vector3, n: Vector3) -> float:
	if absf(p.y - 1.285) < 0.014 or absf(p.y - 1.085) < 0.014:
		return 0.34 # below the shoulder, and at the elbow
	return 0.52 - 0.16 * float(absf(n.z) < 0.3 and p.y > 1.10 and p.y < 1.28)


## Muscles that slope from behind the ears to the shoulders.
func _bull_neck(s: Sculptor, palette: Array, size: float) -> void:
	s.loft([
		[_shifted(Sculptor.octagon(1.40, 0.215 * size, 0.070, 0.090), 0.030), _on("chest")],
		[_shifted(Sculptor.octagon(1.47, 0.140 * size, 0.070, 0.080), 0.020), _on("chest")],
		[_shifted(Sculptor.octagon(1.56, 0.088 * size, 0.070, 0.075), 0.015), _on("head")]],
		func(p: Vector3, _n: Vector3, noise: float) -> Color: return _flesh(palette, p, 0.55, noise))


## An arm that swells at the shoulder, the biceps and below the elbow.
func _strong_arm(s: Sculptor, side: String, paint: Callable, size: float) -> void:
	var x: float = SIDES[side] * (0.21 + _build.shoulders)
	var upper := _on("upper_arm." + side)
	var fore := _on("forearm." + side)
	var at := func(y: float, w: float, d: float, inset := 0.0, z := 0.0) -> PackedVector3Array:
		return Sculptor.hexagon(Vector3(x - SIDES[side] * inset, y, z), w * size, d * size)
	s.loft([
		[at.call(1.465, 0.055, 0.060, 0.045), upper],
		[at.call(1.420, 0.108, 0.112, 0.015), upper],
		[at.call(1.350, 0.118, 0.122), upper],
		[at.call(1.285, 0.088, 0.096), upper],
		[at.call(1.215, 0.098, 0.116, 0.0, -0.008), upper],
		[at.call(1.120, 0.068, 0.074), upper],
		[at.call(1.085, 0.068, 0.074), _between("upper_arm." + side, "forearm." + side)],
		[at.call(1.020, 0.086, 0.092), fore],
		[at.call(0.900, 0.052, 0.056), fore],
		[at.call(0.850, 0.050, 0.054), fore]], paint)


## A pointed lock of hair: [where it grows, half its thickness, its tip].
func _lock(s: Sculptor, lock: Array, paint: Callable) -> void:
	var at: Vector3 = lock[0]
	var r: float = lock[1]
	s.spike(PackedVector3Array([at + Vector3(-r, 0, -r * 0.7), at + Vector3(r, 0.01, -r * 0.5), at + Vector3(r * 0.3, 0.02, r), at + Vector3(-r * 0.9, -0.01, r * 0.6)]), lock[2], _on("head"), paint)


## The walks are named in ZombieModel.WALKS, with the length of their strides.
func _zombie_animations() -> Dictionary:
	return {
		"idle-loop": _animate(3.6, _zombie_idle_pose),
		"walk_lurch-loop": _animate(1.0, _zombie_lurch_pose),
		"walk_stagger-loop": _animate(1.0, _zombie_stagger_pose),
		"walk_limp-loop": _animate(1.0, _zombie_limp_pose),
		"run-loop": _animate(1.0, _zombie_run_pose),
		# One second each for winding up, striking and recovering, as in melee_swing.
		"attack": _animate(3.0, _zombie_attack_pose, 48),
		"hit": _animate(0.6, _zombie_hit_pose, 24),
	}.merged(_risings(_standing_up()))


## Its two ways of running are named in ZombieModel.
func _crawler_animations() -> Dictionary:
	return {
		"idle-loop": _animate(3.6, _crawler_idle_pose),
		"scurry-loop": _animate(1.0, _crawler_scurry_pose),
		"gallop-loop": _animate(1.0, _crawler_gallop_pose),
		"attack": _animate(3.0, _crawler_attack_pose, 48),
		"hit": _animate(0.6, _crawler_hit_pose, 24),
	}.merged(_risings(_crawling_up()))


## Getting up from every way of lying. `up` gives the last keys, which are the same for all.
func _risings(up: Array) -> Dictionary:
	var clips := {}
	var from := {"rise_back": _rise_from_back(), "rise_front": _rise_from_front(), "rise_side": _rise_from_side(),
		"rise_slumped": _rise_from_slumped(), "rise_leaning": _rise_from_leaning()}
	for clip: String in from:
		var keys: Array = from[clip] + up
		clips[clip] = _animate(RISING_SECONDS, func(t: float) -> Dictionary: return _between_poses(t * RISING_SECONDS, keys), RISING_KEYS)
	return clips


# --- Body parts, shared ---

## Rows are [height, half width, front, back], from the hem up. A `skirt` moves with
## the legs below the hips, each side with its own.
func _torso(s: Sculptor, rows: Array, paint: Callable, ragged := 0.0, skirt := false) -> void:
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
		if skirt and row[0] < SKIRT_TOP:
			rings.append([outline, Array(outline).map(_skirt_bones.bind(row[0]))])
		else:
			rings.append([outline, bones])
	s.loft(rings, paint)


## The bones that move one corner of a skirt: more the thighs than the hips further
## down, and both thighs alike in the middle, where it spans the gap between them.
func _skirt_bones(corner: Vector3, height: float) -> Dictionary:
	var legs := SKIRT_FOLLOWS * smoothstep(SKIRT_TOP, SKIRT_FREE, height)
	var right := clampf(corner.x / SKIRT_SPAN / 2.0 + 0.5, 0.0, 1.0)
	return {_ids["hips"]: 1.0 - legs, _ids["thigh.R"]: legs * right, _ids["thigh.L"]: legs * (1.0 - right)}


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


func _arm(s: Sculptor, side: String, paint: Callable, thickness: float, end: float, top := 1.435) -> void:
	var x: float = SIDES[side] * (0.21 + _build.shoulders)
	var upper := "upper_arm." + side
	var fore := "forearm." + side
	var at := func(y: float, w: float, d: float, inset := 0.0) -> PackedVector3Array:
		return Sculptor.hexagon(Vector3(x - SIDES[side] * inset, y, 0), w * thickness, d * thickness)
	s.loft([
		[at.call(top, 0.040, 0.045, 0.035), _on(upper)],
		[at.call(top - 0.05, 0.080, 0.085, 0.010), _on(upper)],
		[at.call(1.27, 0.068, 0.072), _on(upper)],
		[at.call(1.15, 0.055, 0.058), _on(upper)],
		[at.call(1.10, 0.053, 0.058), _between(upper, fore)],
		[at.call(1.05, 0.056, 0.060), _on(fore)],
		[at.call(0.90, 0.044, 0.046), _on(fore)],
		[at.call(end, 0.048, 0.050), _on(fore)]], paint)


## A closed hand. The thumb side faces forward at rest.
func _fist(s: Sculptor, side: String, paint: Callable, size := 1.0) -> void:
	var x: float = SIDES[side] * (0.21 + _build.shoulders)
	var hand := _on("hand." + side)
	s.loft([
		[Sculptor.hexagon(Vector3(x, 0.87, 0), 0.032 * size, 0.036 * size), hand],
		[Sculptor.hexagon(Vector3(x, 0.81, -0.005), 0.042 * size, 0.052 * size), hand],
		[Sculptor.hexagon(Vector3(x, 0.755, -0.005), 0.038 * size, 0.046 * size), hand],
		[Sculptor.hexagon(Vector3(x, 0.735, 0), 0.022 * size, 0.028 * size), hand]], paint)


## An open hand with three long pointed fingers and a thumb.
func _claw(s: Sculptor, side: String, paint: Callable) -> void:
	var x: float = SIDES[side] * (0.21 + _build.shoulders)
	var inward: float = -SIDES[side]
	var hand := _on("hand." + side)
	s.loft([
		[Sculptor.hexagon(Vector3(x, 0.87, 0), 0.028, 0.034), hand],
		[Sculptor.hexagon(Vector3(x, 0.785, 0), 0.026, 0.056), hand]], paint)
	for z: float in [-0.038, 0.0, 0.038]:
		s.spike(Sculptor.hexagon(Vector3(x, 0.79, z), 0.018, 0.020), Vector3(x + inward * 0.035, 0.665, z * 1.7), hand, paint)
	s.spike(Sculptor.hexagon(Vector3(x, 0.82, -0.045), 0.018, 0.018), Vector3(x + inward * 0.04, 0.745, -0.105), hand, paint)


func _leg(s: Sculptor, side: String, paint: Callable, thickness: float) -> void:
	var x: float = SIDES[side] * (0.095 + _build.hips)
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


## A wedge that slopes up from the toe to the ankle. A `laced` boot is held to the shin,
## so that it does not lift the hem of what is worn over it.
func _boot(s: Sculptor, side: String, paint: Callable, heavy: bool, laced := false) -> void:
	var x: float = SIDES[side] * (0.095 + _build.hips)
	var foot := _on("foot." + side)
	var size := 1.0 if heavy else 0.84
	var rings := [
		[Sculptor.octagon(0.0, 0.054 * size, 0.185, 0.075, x), foot],
		[Sculptor.octagon(0.035, 0.060 * size, 0.195, 0.080, x), foot],
		[Sculptor.octagon(0.075, 0.054 * size, 0.130, 0.076, x), foot],
		[Sculptor.octagon(0.130, 0.050 * size, 0.055, 0.065, x), foot]]
	if heavy:
		rings.append([Sculptor.octagon(0.20, 0.060, 0.066, 0.072, x), _on("shin." + side) if laced else foot])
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


## Place both wrists from one frame. The support hand cups the knuckles,
## moving with the pistol even when the barrel is tipped down on a run.
func _pistol(wrist: Vector3, gun: Basis) -> Dictionary:
	return {
		"R": {"at": wrist, "pole": Vector3(0.35, -1, 0.1), "turn": gun * _pointing_hand()},
		"L": {"at": wrist + gun * Vector3(-0.052, -0.037, -0.012), "pole": Vector3(-0.35, -1, 0.1),
			"turn": gun * _turn(9, -19) * _pointing_hand()},
	}


## The stock braces against the shoulder. Most of the motion is at the
## muzzle, with a smaller arc than the pistol under the same stride.
func _with_rifle(t: float, pose_at: Callable, raised: bool) -> Dictionary:
	var pose: Dictionary = pose_at.call(t)
	var base := Vector3(0.020, 1.27, -0.445) if raised else Vector3(0.048, 1.16, -0.34)
	var swing: Vector3 = pose.arms.R.at - base
	var gun := _turn(0.5, 6, -2) if raised else _turn(6, 30, -13)
	gun = _turn(swing.y * 65.0, -swing.x * 52.0, swing.x * 70.0) * gun
	var wrist := (Vector3(0.106, 1.294, -0.271) if raised else Vector3(0.132, 1.115, -0.208)) + swing * 0.55
	pose.chest_turn = pose.chest_turn * _turn(0, -26 if raised else -10)
	var fingers := gun * Vector3(0.6, 0.1, -0.8).normalized()
	var under := wrist + gun * Vector3(-0.012, -0.005, -0.263)
	pose.arms = {
		"R": {"at": wrist, "pole": Vector3(0.5, -1, 0.2), "turn": gun * _pointing_hand()},
		"L": _hand(under - fingers * 0.075, Vector3(-0.25, -1, 0.1), fingers, (gun * Vector3.UP).cross(fingers)),
	}
	return pose


func _standing(side: String, x: float, z: float, yaw := 0.0) -> Dictionary:
	return {"at": Vector3(SIDES[side] * x, 0.09, z), "turn": _turn(0, yaw)}


func _player_idle_pose(t: float) -> Dictionary:
	var phase := t * TAU
	var breath := sin(phase) + 0.16 * sin(phase * 2.0 - 0.7)
	var lift := Vector3(0.020 + 0.0018 * cos(phase), 1.27 + breath * 0.004, -0.445 + 0.002 * cos(phase - 0.6))
	return {
		"hips": Vector3(0, -0.035 + breath * 0.003, 0.01), "hips_turn": _turn(0, -8),
		"chest_turn": _turn(-5 + breath * 0.8, -4), "head_turn": _turn(-3),
		"arms": _pistol(lift, _turn(0.25 * sin(phase - 0.6), 5.5, -2.5 + 0.32 * cos(phase))),
		"legs": {"R": _standing("R", 0.15, 0.10, -22), "L": _standing("L", 0.13, -0.09, 6)},
	}


## `way` is the direction of travel, clockwise from where the player aims.
func _player_walk_pose(t: float, way: float) -> Dictionary:
	var bounce := cos(t * TAU * 2.0 - 0.9)
	var pose := _striding_pose(t, way, 7.0, 9.0, func(phase: float) -> Dictionary:
		return _step(phase, 0.32, 0.30, -0.50, 0.24, 48.0))
	pose.hips = Vector3(0, -0.055 - bounce * 0.022, 0)
	# The hands settle just after the foot loads, then coast up on the next step.
	var swing := sin(t * TAU - 0.65)
	var dip := cos(t * TAU * 2.0 - 1.9)
	var carried := Vector3(swing * 0.006, -dip * 0.006, -bounce * 0.004)
	pose.arms = _pistol(Vector3(0.020, 1.27, -0.445) + carried, _turn(-0.45 * dip, 5.5 - swing * 0.55, -2.5 + swing))
	return pose


## Standing still in a crouch: one foot ahead, flat, and the other back on its toes. The
## hips are right below where they are when standing, as the upper body stays on them.
func _player_crouch_pose(t: float) -> Dictionary:
	var pose := _player_idle_pose(t)
	pose.hips.y -= Joints.CROUCH
	pose.legs = {
		"R": _placed_foot(Vector3(0.15, 0, 0.24), 0.0, _turn(0, -18), -38.0),
		"L": _placed_foot(Vector3(-0.14, 0, -0.17), 0.0, _turn(0, 8), 0.0)}
	return pose


## Creeping: short, low steps, with a foot on the ground nearly all the time.
func _player_crouch_walk_pose(t: float, way: float) -> Dictionary:
	var pose := _player_walk_pose(t, way)
	pose.hips.y -= Joints.CROUCH
	pose.legs = _striding_pose(t, way, 7.0, 9.0, func(phase: float) -> Dictionary:
		return _step(phase, 0.48, 0.36, -0.34, 0.13, 46.0)).legs
	return pose


## The legs push off behind, tuck in at the top, and reach for the ground again. Seen from
## hips that are as high as when standing.
func _player_jump_pose(t: float) -> Dictionary:
	var hips := _player_idle_pose(0.0)
	var legs := func(right: Dictionary, left: Dictionary) -> Dictionary:
		var pose := hips.duplicate(true)
		pose.legs = {"R": right, "L": left}
		return pose
	var pushed: Dictionary = legs.call(_placed_foot(Vector3(0.12, -0.03, 0.18), 0.0, _turn(0, -8), -55.0), _placed_foot(Vector3(-0.12, -0.02, 0.05), 0.0, _turn(0, 4), -48.0))
	var tucked: Dictionary = legs.call(_placed_foot(Vector3(0.13, 0.27, 0.24), 0.0, _turn(0, -8), -48.0), _placed_foot(Vector3(-0.13, 0.33, -0.10), 0.0, _turn(0, 6), -16.0))
	var reaching: Dictionary = legs.call(_placed_foot(Vector3(0.14, 0.04, 0.02), 0.0, _turn(0, -12), -14.0), _placed_foot(Vector3(-0.13, 0.03, -0.14), 0.0, _turn(0, 6), 4.0))
	return _between_poses(t, [[0.0, pushed, 1.0], [0.12, pushed, 1.0], [0.5, tucked, 0.7], [0.88, reaching, 1.2], [1.0, hips, 1.0]])


## Pull the grip back towards the ribs when sprinting. The arms absorb the
## rise of the hips and keep the muzzle low until the player takes a shot.
func _player_run_pose(t: float, way: float, aiming: bool) -> Dictionary:
	var swing := sin(t * TAU - 0.9)
	var bounce := cos(t * TAU * 2.0 - 0.9)
	var pose := _striding_pose(t, way, 13.0, 13.0, func(phase: float) -> Dictionary:
		return _step(phase, 0.25, 0.36, -0.60, 0.40, 62.0))
	pose.hips = Vector3(0, -0.085 - bounce * 0.042, 0)
	var load := cos(t * TAU * 2.0 - 2.05)
	var step := Vector3(swing * 0.007, -load * 0.005, bounce * 0.006)
	if aiming:
		pose.arms = _pistol(Vector3(0.020, 1.27, -0.445) + step, _turn(-load * 0.45, 5.5, -2.5 + swing))
	else:
		pose.arms = _pistol(Vector3(0.048, 1.16, -0.34) + step, _turn(-11 - load, 21 - swing, -15 + 1.6 * swing))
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
	var phase := t * TAU
	var ahead := cos(phase - 0.32)
	var follow := cos(phase - 0.87)
	pose.arms = {}
	for side: String in SIDES:
		var forward := -ahead if side == "R" else ahead # from -1 to 1
		if side == "R" and melee:
			# The weapon stays up and ready, so this arm swings less.
			pose.arms[side] = _hanging_arm(side, 8.0 + forward * 16.0, 90.0 + follow * 6.0, 15.0, 8.0 + follow * 4.0) if run \
				else _hanging_arm(side, 12.0 + forward * 7.0, 81.0 + follow * 3.0, 14.0, 9.0 + follow * 2.0)
		else:
			pose.arms[side] = _hanging_arm(side, 8.0 + forward * 38.0, 81.0 - SIDES[side] * follow * 19.0, 13.0) if run \
				else _hanging_arm(side, 4.0 + forward * 23.0, 25.0 - SIDES[side] * follow * 14.0, 9.0)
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


## One heavy swing of a melee weapon: drawn back over the right shoulder with the
## body coiled, whipped down across the front to the left hip, held there by its
## own weight, and brought back on guard.
func _player_swing_pose(t: float) -> Dictionary:
	var guard := _player_idle_pose(0.0)
	guard.arms = {
		"R": _hand(Vector3(0.30, 1.06, -0.34), Vector3(0.7, -1, 0.5), Vector3(0, -0.4, -1), Vector3(0, 1, -0.4)),
		"L": _hand(Vector3(-0.27, 1.02, -0.26), Vector3(-0.8, -0.6, 0.6), Vector3(0.2, 0.1, -1), Vector3.UP)}
	var drawn := guard.duplicate(true)
	drawn.merge({
		"chest_turn": _turn(9, -44, -5), "head_turn": _turn(-4, 4),
		"arms": {
			"R": _hand(Vector3(0.40, 1.60, 0.20), Vector3(1, -0.2, 0.5), Vector3(0.1, 0.6, -0.8), Vector3(0.25, 0.75, 0.6)),
			"L": _hand(Vector3(-0.06, 1.34, -0.50), Vector3(-0.8, -1, 0), Vector3(0.2, 0.2, -1), Vector3.UP)}}, true)
	# A little further still, as the arm lags behind the body at the start of the strike.
	var coiled := drawn.duplicate(true)
	coiled.chest_turn = _turn(12, -52, -7)
	coiled.arms.R = _hand(Vector3(0.38, 1.58, 0.27), Vector3(1, -0.1, 0.4), Vector3(0.1, 0.8, -0.6), Vector3(0.25, 0.5, 0.85))
	var landing := guard.duplicate(true)
	landing.merge({
		"chest_turn": _turn(-20, 14, 4), "head_turn": _turn(-8, 2),
		"arms": {
			"R": _hand(Vector3(0.12, 1.33, -0.62), Vector3(1, -0.4, 0.2), Vector3(-0.7, -0.65, -0.25), Vector3(0.05, 0.25, -1)),
			"L": _hand(Vector3(-0.42, 1.12, -0.10), Vector3(-0.6, -0.4, 1), Vector3(-0.3, -0.6, -0.7), Vector3(0, 0.6, -0.8))}}, true)
	var through := guard.duplicate(true)
	through.merge({
		"chest_turn": _turn(-30, 50, 8), "head_turn": _turn(-12, 8),
		"arms": {
			"R": _hand(Vector3(-0.34, 0.86, -0.42), Vector3(0.6, 0.6, -0.6), Vector3(-0.5, -0.6, 0.6), Vector3(-0.75, -0.35, -0.55)),
			"L": _hand(Vector3(-0.46, 1.02, 0.18), Vector3(-0.6, 0.2, 1), Vector3(-0.4, -0.8, 0.3), Vector3(-0.4, 0, -1))}}, true)
	var sunk := through.duplicate(true)
	sunk.chest_turn = _turn(-34, 56, 9)
	sunk.arms.R = _hand(Vector3(-0.38, 0.80, -0.34), Vector3(0.6, 0.6, -0.6), Vector3(-0.4, -0.6, 0.7), Vector3(-0.85, -0.35, -0.3))
	return _between_poses(t * 3.0, [[0.0, guard, 1.0], [0.6, drawn, 0.6], [1.0, coiled, 1.0],
		[1.45, landing, 1.5], [2.0, through, 0.7], [2.15, sunk, 0.6], [2.4, sunk, 1.0], [3.0, guard, 0.8], [4.0, guard, 1.0]])


## How broad an arc the elbow makes, how far the wrist turns to expose
## the magazine well, and how soon it gets there. The stock shortens the arc.
const RELOADS := {
	"bobcat": {"arc": Vector3(1.12, 1.04, 1.0), "turn": Vector3(27, 27, -35), "roll_end": 0.12, "pull": 0.117, "travel": 0.029},
	"g19": {"arc": Vector3.ONE, "turn": Vector3(21, 33, -42), "roll_end": 0.14, "pull": 0.146, "travel": 0.042},
	"m1911": {"arc": Vector3(0.96, 0.94, 0.9), "turn": Vector3(18, 36, -48), "roll_end": 0.155, "pull": 0.152, "travel": 0.048},
	"ruger1022": {"arc": Vector3(0.68, 0.92, 0.4), "turn": Vector3(12, 27, -46), "roll_end": 0.17, "pull": 0.101, "travel": 0.055, "rifle": true},
}


## Join unevenly spaced poses with a common velocity on either side of each
## key. Only the very first and last poses are at rest.
func _through(t: float, keys: Array) -> Vector3:
	for i in range(1, keys.size()):
		if t > keys[i][0]:
			continue
		var start: float = keys[i - 1][0]
		var end: float = keys[i][0]
		var a: Vector3 = keys[i - 1][1]
		var b: Vector3 = keys[i][1]
		var into := Vector3.ZERO
		var away := Vector3.ZERO
		if i > 1:
			into = (b - keys[i - 2][1]) / (end - keys[i - 2][0])
		if i + 1 < keys.size():
			away = (keys[i + 1][1] - a) / (keys[i + 1][0] - start)
		var third := (end - start) / 3.0
		return a.bezier_interpolate(a + into * third, b - away * third, b, inverse_lerp(start, end, t))
	return keys[-1][1]


## Millimetres relative to ready. Follow the old magazine down a little,
## swing out as the free hand leaves, then meet the new magazine halfway.
## One shallow draw towards the body lasts until the hands push apart.
func _grip_arc(t: float, profile: Dictionary) -> Vector3:
	var high: float = profile.roll_end - 0.018
	var path := _through(t, [
		[0.0, Vector3.ZERO], [0.035, Vector3(-9, 3, 3)],
		[high, Vector3(-29, 69, 14)], [0.19, Vector3(-19, 62, 17)],
		[0.245, Vector3(-13, 51, 18)], [0.345, Vector3(17, 42, 20)],
		[0.425, Vector3(28, 46, 21)], [0.515, Vector3(11, 57, 22)],
		[0.565, Vector3(3, 53, 22)], [0.60, Vector3(11, 70, 22)],
		[0.64, Vector3(8, 66, 21)], [0.735, Vector3(-35, 36, 19)],
		[0.795, Vector3(-43, 43, 14)], [0.835, Vector3(-41, 47, 11)],
		[0.89, Vector3(-17, 31, 5)], [0.955, Vector3(4, 4, 0)],
		[1.0, Vector3.ZERO],
	])
	return path * profile.arc * 0.001


## Let the muzzle trail the forearm going up and lead it back to aim.
## After the magazine seats the wrist yields, then braces against the pull.
func _grip_turn(t: float, profile: Dictionary, rest: Basis) -> Basis:
	var well: Vector3 = profile.turn
	var over := Vector3(7, 12, 21) if profile.get("rifle", false) else Vector3(10, 16, 22)
	var angle := _through(t, [
		[0.0, Vector3.ZERO], [0.04, Vector3(-3, 2, 4)],
		[profile.roll_end, well + Vector3(6, -4, -5)],
		[0.22, well + Vector3(1, 2, -2)], [0.29, well + Vector3(-5, 6, 4)],
		[0.405, well + Vector3(-4, 8, 10)], [0.50, well + Vector3(1, 1, 2)],
		[0.565, well], [0.605, well + Vector3(7, -2, -7)],
		[0.645, well + Vector3(3, -2, -2)], [0.735, over],
		[0.80, over + Vector3(-5, -2, 6)], [Joints.RACK_RELEASE, over + Vector3(-4, -3, 5)],
		[0.87, over + Vector3(4, -5, -6)], [0.955, Vector3(-2, -1, -3)],
		[1.0, Vector3.ZERO],
	])
	var raised := smoothstep(0.0, profile.roll_end, t) - smoothstep(0.85, 0.98, t)
	return rest.slerp(Basis.IDENTITY, raised) * _turn(angle.x, angle.y, angle.z)


## Hold at the rear stop for one key, then let the spring drive the slide
## home in a single interval. The importer samples the one-second clip at 30 Hz.
const ACTION_STEP := 1.0 / 30.0


func _slide_pull(t: float) -> float:
	return smoothstep(Joints.RACK_START, Joints.RACK_RELEASE - ACTION_STEP, t)


func _slide_return(t: float) -> float:
	return smoothstep(Joints.RACK_RELEASE, Joints.RACK_RELEASE + ACTION_STEP, t)


func _reload_clip(profile: Dictionary) -> Animation:
	# Four keys per imported sample keep the hands and slide in sync.
	const KEYS := 120
	var clip := _animate(1.0, _player_reload_pose.bind(profile), KEYS, UPPER_BONES)
	var slide := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(slide, "Skeleton3D:slide")
	for i in KEYS + 1:
		var t := float(i) / KEYS
		clip.position_track_insert_key(slide, t, Vector3.UP * profile.travel * (_slide_pull(t) - _slide_return(t)))
	return clip


func _player_reload_pose(t: float, profile: Dictionary) -> Dictionary:
	var rifle: bool = profile.get("rifle", false)
	var kind := "rifle" if rifle else "gun"
	var pose := _with_rifle(0.0, _player_idle_pose, true) if rifle else _player_idle_pose(0.0)
	var ready: Vector3 = pose.arms.R.at
	var rest: Basis = pose.arms.R.turn * _pointing_hand().inverse()
	var wrist := ready + _grip_arc(t, profile)
	if rifle:
		# Bring the stock inside the shoulder as the gun rolls.
		wrist.x -= 0.029 * (smoothstep(0.015, profile.roll_end, t) - smoothstep(0.845, 1.0, t))
	var gun := _grip_turn(t, profile, rest)
	var hand := gun * _pointing_hand()
	var on_gun: Dictionary = pose.arms.L.duplicate()
	on_gun.at = wrist + gun * rest.inverse() * (on_gun.at - ready)
	on_gun.turn = gun * rest.inverse() * on_gun.turn
	var left := on_gun
	# Pull straight out of the well, swing to the belt, then slow to line up
	# the fresh magazine before the final short, quick push.
	var out := Vector3.DOWN if rifle else Vector3(0, -0.94, 0.34)
	var strip := smoothstep(Joints.MAGAZINE_TAKEN + Joints.MAGAZINE_PASSES, 0.255, t)
	var contact := Joints.MAGAZINE_IN - Joints.MAGAZINE_PASSES
	var align := smoothstep(0.44, 0.515, t)
	var push := pow(smoothstep(0.515, contact, t), 1.7)
	var distance := strip - 0.32 * align - 0.68 * push
	var mag := {"at": wrist - hand * Joints.MAGAZINE_HELD[kind] + gun * out * profile.pull * distance,
		"pole": Vector3(-0.65, -1, 0.25), "turn": hand}
	if t < Joints.MAGAZINE_IN:
		left = _mix(on_gun, mag, smoothstep(0.03, 0.14, t))
		var belt := _hand(Vector3(-0.255, 0.968, -0.18), Vector3(-0.8, 0, 1), Vector3(0.16, -0.6, -0.8), Vector3(0.1, 0.8, -0.6))
		# The elbow swings out on the way back up. The new magazine comes
		# round from the side, then straightens just before finding the well.
		var down := smoothstep(0.235, 0.35, t)
		var up := smoothstep(0.37 if rifle else 0.355, 0.49, t)
		left = _mix(left, belt, down - up)
		left.at += Vector3(0.05, -0.055, 0.025) * sin(PI * down)
		# Approach the rifle from below to clear the stock.
		left.at += Vector3(-0.07, 0.018 if rifle else 0.075, -0.035) * sin(PI * up)
		left.turn = left.turn * _turn(0, -12, 24).slerp(Basis.IDENTITY, 1.0 - sin(PI * up))
	else:
		# Clear the near side of the frame before the fingers hook over it.
		var reach := smoothstep(0.635, Joints.RACK_START - 0.015, t)
		var off := smoothstep(0.845, 0.98, t)
		var catch := Vector3(-0.067, 0.14, -0.183) if rifle else Vector3(-0.078, 0.115, -0.038)
		catch.z += profile.travel * _slide_pull(t) + 0.052 * smoothstep(Joints.RACK_RELEASE, 0.895, t)
		var over := _hand(wrist + gun * catch, Vector3(-1, -0.35, 0.2), gun * Vector3(1, -0.08, -0.51), gun * Vector3.BACK)
		left = _mix(_mix(mag, over, reach), on_gun, off)
		var around := smoothstep(0.615, 0.67, t) - smoothstep(0.67, Joints.RACK_START - 0.015, t)
		left.at += gun * Vector3(-0.117, 0.024, 0.04) * around
		left.at += Vector3(-0.137, -0.061, 0.025) * sin(PI * off)
	var chest := _turn(-7.0, -20.0 if rifle else -9.0)
	var lean := smoothstep(0.0, 0.25, t) - smoothstep(0.76, 1.0, t)
	pose.chest_turn = pose.chest_turn.slerp(chest, lean)
	pose.head_turn = pose.head_turn.slerp(_turn(-14, 6), lean)
	pose.arms.R.at = wrist
	pose.arms.R.turn = hand
	pose.arms.L = left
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


## Both arms out. The right foot drags while the body heaves over the left.
func _zombie_lurch_pose(t: float) -> Dictionary:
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


## Drunk on its feet: legs wide, arms dangling, and the whole body swinging
## from one foot to the other.
func _zombie_stagger_pose(t: float) -> Dictionary:
	var swing := sin(t * TAU + 0.4)
	var late := sin(t * TAU - 0.6) # what hangs follows the body
	var bounce := cos(t * TAU * 2.0 - 0.7)
	var pose := {
		"hips": Vector3(-swing * 0.075, -0.075 - bounce * 0.022, 0.0), "hips_turn": _turn(2, swing * 14.0, swing * 7.0),
		"chest_turn": _turn(-9 + bounce * 4.0, -swing * 16.0, swing * 13.0),
		"head_turn": _turn(-20 + bounce * 5.0, -late * 12.0, late * 24.0),
		"arms": {}, "legs": {},
	}
	for side: String in SIDES:
		var s: float = SIDES[side]
		pose.arms[side] = {"at": Vector3(s * 0.33 - late * 0.13, 0.90 + absf(late) * 0.04, -0.06 - s * late * 0.26),
			"pole": Vector3(s * 0.4, 0, 1), "turn": _turn(10 + s * late * 24.0, 0, late * 14.0)}
		var foot := _step(fposmod(t + (0.5 if side == "L" else 0.0), 1.0), 0.50, 0.30, -0.42, 0.12, 34.0)
		pose.legs[side] = _placed_foot(Vector3(s * 0.165, 0, -foot.along), foot.lift, _turn(0, -s * 20.0), foot.pitch)
	return pose


## Hunched over a bad left leg, which is stiff and trails turned out. The body
## drops onto the good one. One arm reaches out, the other is held to the belly.
func _zombie_limp_pose(t: float) -> Dictionary:
	# 1 while the bad leg has to carry the weight, -1 on the good leg.
	var hobble := cos((t - 0.72) * TAU)
	var late := cos((t - 0.80) * TAU)
	var pose := {
		"hips": Vector3(0.03 - hobble * 0.045, -0.115 + hobble * 0.040, 0.03), "hips_turn": _turn(-8, 10 + hobble * 8.0, hobble * 8.0),
		"chest_turn": _turn(-38 + late * 7.0, -8 - hobble * 8.0, -8 + late * 10.0),
		"head_turn": _turn(-8 - late * 7.0, 6, -14 + late * 8.0),
		"arms": {
			"R": {"at": Vector3(0.20, 1.12 + late * 0.07, -0.66), "pole": Vector3(0.8, -1, 0.2), "turn": _turn(78 + late * 14.0, 6)},
			"L": _hand(Vector3(-0.04, 0.99 + late * 0.02, -0.30), Vector3(-1, -0.3, 0.4), Vector3(1, 0.1, -0.2), Vector3.UP)},
		"legs": {},
	}
	# The good leg stays down longer. Both cover the ground at the same speed.
	var good := _step(t, 0.62, 0.34, -0.434, 0.15, 40.0)
	var bad := _step(fposmod(t + 0.45, 1.0), 0.40, 0.08, -0.42, 0.025, 14.0)
	pose.legs.R = _placed_foot(Vector3(0.10, 0, -good.along), good.lift, _turn(0, -8), good.pitch)
	pose.legs.L = _placed_foot(Vector3(-0.17, 0, -bad.along), bad.lift, _turn(0, 48), bad.pitch)
	return pose


## Flat out: bent far forward with the head up, long bounding strides, and the
## arms clawing ahead in turn, each with the opposite leg.
func _zombie_run_pose(t: float) -> Dictionary:
	# The right foot is furthest ahead when the loop starts.
	var ahead := cos(t * TAU)
	var bounce := cos(t * TAU * 2.0 - 0.9)
	var pose := _striding_pose(t, 0.0, 16.0, 12.0, func(phase: float) -> Dictionary:
		return _step(phase, 0.25, 0.36, -0.60, 0.36, 62.0))
	pose.hips = Vector3(0, -0.095 - bounce * 0.045, 0)
	pose.chest_turn = _turn(-36 + bounce * 4.0, -ahead * 20.0, ahead * 7.0)
	pose.head_turn = _turn(-2 - bounce * 5.0, ahead * 8.0, 9 + ahead * 9.0)
	pose.arms = {}
	for side: String in SIDES:
		var s: float = SIDES[side]
		var reach := -ahead * s # from -1, drawn back, to 1, clawing ahead
		pose.arms[side] = {
			"at": Vector3(s * (0.27 - reach * 0.08), 1.15 + reach * 0.13, -0.42 - reach * 0.30),
			"pole": Vector3(s, -0.7, 0.4), "turn": _turn(72 + reach * 26.0, -s * 6.0)}
	return pose


## Struck from its left: the head and chest snap round and back, the arms fly up
## after them, and it catches itself on a step back before hunching over again.
func _zombie_hit_pose(t: float) -> Dictionary:
	var standing := _zombie_idle_pose(0.0)
	var struck := standing.duplicate(true)
	struck.merge({
		"hips": Vector3(0.03, -0.07, 0.10), "hips_turn": _turn(10, -14, -5),
		"chest_turn": _turn(24, -34, -14), "head_turn": _turn(34, -58, -22),
		"arms": {
			"R": _hand(Vector3(0.52, 1.36, 0.02), Vector3(0.6, -1, 0.6), Vector3(0.8, 0.5, -0.4), Vector3(0, 0.6, -1)),
			"L": _hand(Vector3(-0.34, 1.42, -0.42), Vector3(-0.8, -1, 0.2), Vector3(-0.3, 0.6, -0.8), Vector3.UP)},
		"legs": {"R": {"at": Vector3(0.17, 0.20, 0.20), "turn": _turn(-24, -24)}, "L": _standing("L", 0.12, -0.14, 14)}}, true)
	var reeling := standing.duplicate(true)
	reeling.merge({
		"hips": Vector3(0.05, -0.13, 0.14), "hips_turn": _turn(4, -18, 4),
		"chest_turn": _turn(8, -30, 10), "head_turn": _turn(6, -44, 20),
		"arms": {
			"R": _hand(Vector3(0.50, 1.12, 0.16), Vector3(0.6, -0.6, 1), Vector3(0.5, -0.5, 0.3), Vector3(0.2, 0.4, -1)),
			"L": _hand(Vector3(-0.30, 1.20, -0.46), Vector3(-0.8, -1, 0.2), Vector3(0.1, -0.2, -1), Vector3.UP)},
		"legs": {"R": _standing("R", 0.20, 0.34, -34), "L": _standing("L", 0.12, -0.12, 14)}}, true)
	return _between_poses(t, [[0.0, standing, 1.0], [0.14, struck, 0.6], [0.42, reeling, 0.9], [1.0, standing, 1.3], [2.0, standing, 1.0]])


## How getting up off the ground ends: up from a crouch. The _rise_from_ functions give
## the keys before that, of which the first is how the body lies while it is dead.
func _standing_up() -> Array:
	var up := _zombie_idle_pose(0.0)
	for side: String in SIDES:
		# What _solve() would choose. Named here, since the other poses name theirs.
		var knee: Vector3 = up.legs[side].turn * Vector3.FORWARD
		up.legs[side].knee = knee + up.hips_turn * Vector3.FORWARD
	var crouching := up.duplicate(true)
	crouching.merge({
		"hips": Vector3(0.02, -0.46, 0.10), "hips_turn": _turn(-22, 8, -4), "chest_turn": _turn(-62, 12, -6), "head_turn": _turn(-34, 8, 14),
		"arms": {
			"R": _hand(Vector3(0.28, 0.24, -0.36), Vector3(0.7, 0.2, 1), Vector3(0.1, -1, -0.4), Vector3(0, 0.4, -1)),
			"L": _hand(Vector3(-0.24, 0.48, -0.30), Vector3(-0.8, 0.2, 1), Vector3(0, -0.8, -0.6), Vector3(0.3, 0.6, -0.8))}}, true)
	var heaving := up.duplicate(true)
	heaving.merge({
		"hips": Vector3(-0.03, -0.17, 0.05), "hips_turn": _turn(-12, 2, 4), "chest_turn": _turn(-48, -10, 10), "head_turn": _turn(-50, -4, -12),
		"arms": {
			"R": _hand(Vector3(0.26, 0.62, -0.34), Vector3(0.5, 0, 1), Vector3(0, -1, -0.2), Vector3(0, 0.2, -1)),
			"L": _hand(Vector3(-0.28, 0.66, -0.30), Vector3(-0.5, 0, 1), Vector3(0, -1, -0.1), Vector3(0, 0.1, -1))}}, true)
	return [[1.45, crouching, 0.9], [1.95, heaving, 0.8], [RISING_SECONDS, up, 0.8], [RISING_SECONDS + 1.0, up, 1.0]]


## On its back, one arm flung out. It sits up with a jerk.
func _rise_from_back() -> Array:
	var lying := {
		"hips": Vector3(0, -0.78 + _build.girth, 0.22), "hips_turn": _turn(90), "chest_turn": _turn(90) * _turn(0, 0, 7), "head_turn": _turn(90) * _turn(6, 48, 10),
		"arms": {
			"R": _hand(Vector3(0.66, 0.06, 0.56), Vector3(0.2, -0.2, 1), Vector3(1, 0, -0.5), Vector3(0.4, 0, 1)),
			"L": _hand(Vector3(-0.06, 0.29 + _build.girth * 1.5, 0.34), Vector3(-1, -0.4, 0), Vector3(1, -0.2, -0.2), Vector3(0, 0.2, 1))},
		"legs": {
			"R": {"at": Vector3(0.17, 0.09, -0.56), "turn": _turn(0, -35) * _turn(62), "knee": Vector3(0.5, 1, 0)},
			"L": {"at": Vector3(-0.26, 0.09, -0.36), "turn": _turn(0, 60) * _turn(40), "knee": Vector3(-1, 0.6, -0.2)}},
	}
	var stirring := lying.duplicate(true)
	stirring.chest_turn = _turn(76) * _turn(0, 0, 3)
	stirring.head_turn = _turn(44) * _turn(0, 10, 0)
	var sitting := {
		"hips": Vector3(0, -0.78 + _build.girth * 0.5, 0.20), "hips_turn": _turn(18), "chest_turn": _turn(-22, 10, 4), "head_turn": _turn(-6, -14, 18),
		"arms": {
			"R": _hand(Vector3(0.42, 0.07, 0.30), Vector3(0.8, 0.2, 1), Vector3(0.5, -0.4, -0.6), Vector3(-0.5, 0, -1)),
			"L": _hand(Vector3(-0.32, 0.34, -0.22), Vector3(-1, -0.2, 0.4), Vector3(0, -0.3, -1), Vector3(0.6, 0.8, 0))},
		"legs": {
			"R": {"at": Vector3(0.17, 0.09, -0.32), "turn": _turn(0, -20), "knee": Vector3(0.3, 1, -0.4)},
			"L": {"at": Vector3(-0.17, 0.09, -0.26), "turn": _turn(0, 18), "knee": Vector3(-0.4, 1, -0.4)}},
	}
	return [[0.0, lying, 1.0], [0.35, stirring, 0.7], [0.85, sitting, 1.4]]


## On its face. It pushes itself up onto its knees.
func _rise_from_front() -> Array:
	var lying := {
		"hips": Vector3(0, -0.77 + _build.girth, 0.02), "hips_turn": _turn(-90), "chest_turn": _turn(-90) * _turn(0, -4, -6), "head_turn": _turn(-90) * _turn(0, 66, -8),
		"arms": {
			"R": _hand(Vector3(0.42, 0.055, -0.68), Vector3(1, 0.2, 0.3), Vector3(0.2, 0, -1), Vector3.LEFT),
			"L": _hand(Vector3(-0.44, 0.055, 0.04), Vector3(-1, 0.2, -0.3), Vector3(-0.3, 0, 1), Vector3.DOWN)},
		"legs": {
			"R": {"at": Vector3(0.15, 0.13, 0.82), "turn": _turn(-155), "knee": Vector3(0.5, -0.7, 0)},
			"L": {"at": Vector3(-0.26, 0.13, 0.62), "turn": _turn(-155), "knee": Vector3(-1, 0.05, 0)}},
	}
	var pushing := lying.duplicate(true)
	pushing.merge({
		"hips": Vector3(0, -0.72 + _build.girth * 0.8, 0.06), "hips_turn": _turn(-80), "chest_turn": _turn(-58, 0, -6), "head_turn": _turn(-30, 6, -16),
		"arms": {
			"R": _hand(Vector3(0.34, 0.07, -0.46), Vector3(1, 0.4, 0.8), Vector3(0, -0.2, -1), Vector3.LEFT),
			"L": _hand(Vector3(-0.34, 0.07, -0.38), Vector3(-1, 0.4, 0.8), Vector3(0, -0.2, -1), Vector3.RIGHT)}}, true)
	var kneeling := {
		"hips": Vector3(0, -0.44, 0.22), "hips_turn": _turn(-52), "chest_turn": _turn(-68, 6, 4), "head_turn": _turn(-40, 0, 14),
		"arms": {
			"R": _hand(Vector3(0.28, 0.08, -0.40), Vector3(1, 0.2, 0.8), Vector3(0, -0.4, -1), Vector3.LEFT),
			"L": _hand(Vector3(-0.28, 0.08, -0.36), Vector3(-1, 0.2, 0.8), Vector3(0, -0.4, -1), Vector3.RIGHT)},
		"legs": {
			"R": {"at": Vector3(0.14, 0.13, 0.50), "turn": _turn(-135), "knee": Vector3(0.15, -0.3, -1)},
			"L": {"at": Vector3(-0.14, 0.13, 0.48), "turn": _turn(-135), "knee": Vector3(-0.15, -0.3, -1)}},
	}
	return [[0.0, lying, 1.0], [0.45, pushing, 0.8], [0.95, kneeling, 1.0]]


## Curled up on its left side, its head towards its left. It rolls over its arm to sit.
func _rise_from_side() -> Array:
	var down := _turn(0, 0, 84)
	var lying := {
		"hips": Vector3(0.26, -0.75 + _build.girth * 0.6, 0.12), "hips_turn": down * _turn(0, 8), "chest_turn": _turn(0, 0, 76) * _turn(-24, 24), "head_turn": _turn(0, 0, 98) * _turn(-34, 14),
		"arms": {
			"R": _hand(Vector3(-0.06, 0.07, -0.42), Vector3(0.6, 1, -0.4), Vector3(-0.5, -0.3, -1), Vector3(-1, 0.3, 0.4)),
			"L": _hand(Vector3(-0.44, 0.06, -0.42), Vector3(0.4, 0, -1), Vector3(-0.8, 0, -0.6), Vector3(0, 1, 0))},
		"legs": {
			"R": {"at": Vector3(0.62, 0.12, -0.14), "turn": down * _turn(-30), "knee": Vector3(-0.2, 0.15, -1)},
			"L": {"at": Vector3(0.80, 0.08, 0.10), "turn": down * _turn(-50), "knee": Vector3(-0.1, 0.05, -1)}},
	}
	var stirring := lying.duplicate(true)
	stirring.chest_turn = _turn(0, 0, 60) * _turn(-20, 10)
	stirring.head_turn = _turn(0, 0, 44) * _turn(-10, 0)
	stirring.arms.L = _hand(Vector3(-0.42, 0.06, -0.22), Vector3(-0.6, 0.6, 0.4), Vector3(-0.6, -0.2, -0.8), Vector3(1, 0, -0.6))
	var sitting := {
		"hips": Vector3(0.12, -0.74 + _build.girth * 0.5, 0.14), "hips_turn": _turn(-6, 0, 20), "chest_turn": _turn(-34, 0, 26), "head_turn": _turn(-24, 0, 6),
		"arms": {
			"R": _hand(Vector3(0.10, 0.10, -0.42), Vector3(1, 0.4, 0.2), Vector3(-0.2, -0.6, -1), Vector3.LEFT),
			"L": _hand(Vector3(-0.38, 0.07, -0.10), Vector3(-1, 0.3, 0.6), Vector3(-0.3, -0.4, -1), Vector3.RIGHT)},
		"legs": {
			"R": {"at": Vector3(0.20, 0.10, -0.26), "turn": _turn(0, -10), "knee": Vector3(0.4, 1, -0.6)},
			"L": {"at": Vector3(0.12, 0.10, 0.02), "turn": _turn(0, 20, 30), "knee": Vector3(-0.7, 0.3, -1)}},
	}
	return [[0.0, lying, 1.0], [0.40, stirring, 0.8], [0.95, sitting, 1.0]]


## How far a body with its back to a wall sits forward, for its thicker back.
func _off_wall() -> Vector3:
	return Vector3(0, _build.girth * 0.4, -_build.girth)


## Sitting against a wall behind it, legs out and chin on its chest. The wall must
## be Corpse.WALL_GAP behind where it stands.
func _rise_from_slumped() -> Array:
	var sitting := {
		"hips": Vector3(0, -0.80, 0.24) + _off_wall(), "hips_turn": _turn(10), "chest_turn": _turn(-8, 4, 5), "head_turn": _turn(-48, 8, 12),
		"arms": {
			"R": _hand(Vector3(0.36, 0.06, 0.02), Vector3(0.8, 0, 1), Vector3(0.3, -0.1, -1), Vector3(1, 0, 0.3)),
			"L": _hand(Vector3(-0.33, 0.06, 0.06), Vector3(-0.8, 0, 1), Vector3(-0.2, -0.1, -1), Vector3(-1, 0, 0.3))},
		"legs": {
			"R": {"at": Vector3(0.21, 0.09, -0.54), "turn": _turn(0, -30) * _turn(64), "knee": Vector3(0.3, 1, 0)},
			"L": {"at": Vector3(-0.18, 0.09, -0.52), "turn": _turn(0, 34) * _turn(60), "knee": Vector3(-0.4, 1, 0)}},
	}
	var stirring := sitting.duplicate(true)
	stirring.head_turn = _turn(8, -10, -10)
	stirring.chest_turn = _turn(-2, 0, -2)
	return [[0.0, sitting, 1.0], [0.45, stirring, 0.8], [1.0, _gathering(), 1.2]]


## Against a wall, sagging to its right with its left knee drawn up.
func _rise_from_leaning() -> Array:
	var sitting := {
		"hips": Vector3(0.04, -0.80, 0.24) + _off_wall(), "hips_turn": _turn(8, 0, -8), "chest_turn": _turn(-4, -8, -30), "head_turn": _turn(-26, -16, -52),
		"arms": {
			"R": _hand(Vector3(0.56, 0.06, 0.08), Vector3(0.6, 0.2, 1), Vector3(0.8, -0.1, -0.8), Vector3(0.6, 0, 1)),
			"L": _hand(Vector3(-0.16, 0.50, -0.16), Vector3(-1, 0.2, 0.3), Vector3(0.3, -0.6, -1), Vector3(1, 0.2, 0))},
		"legs": {
			"R": {"at": Vector3(0.34, 0.09, -0.48), "turn": _turn(0, -50) * _turn(56), "knee": Vector3(0.6, 1, 0)},
			"L": {"at": Vector3(-0.17, 0.09, -0.20), "turn": _turn(0, 12), "knee": Vector3(-0.3, 1, -0.5)}},
	}
	var stirring := sitting.duplicate(true)
	stirring.chest_turn = _turn(-6, 0, -12)
	stirring.head_turn = _turn(2, 8, 8)
	return [[0.0, sitting, 1.0], [0.45, stirring, 0.8], [1.0, _gathering(), 1.2]]


## Drawing its feet in and leaning over them, from sitting.
func _gathering() -> Dictionary:
	return {
		"hips": Vector3(0, -0.70, 0.18) + _off_wall() * 0.5, "hips_turn": _turn(-8), "chest_turn": _turn(-50, 6, 0), "head_turn": _turn(-20, 0, 12),
		"arms": {
			"R": _hand(Vector3(0.38, 0.08, 0.00), Vector3(1, 0.3, 0.8), Vector3(0.2, -0.5, -1), Vector3.LEFT),
			"L": _hand(Vector3(-0.38, 0.08, 0.02), Vector3(-1, 0.3, 0.8), Vector3(-0.2, -0.5, -1), Vector3.RIGHT)},
		"legs": {
			"R": {"at": Vector3(0.16, 0.09, -0.14), "turn": _turn(0, -20), "knee": Vector3(0.4, 1, -0.8)},
			"L": {"at": Vector3(-0.14, 0.09, -0.18), "turn": _turn(0, 14), "knee": Vector3(-0.4, 1, -0.8)}},
	}


## One heavy rake of the right claw. It rears back with the arm high, which is the
## player's warning, throws its whole body into the blow, and hangs there spent
## before it straightens up.
func _zombie_attack_pose(t: float) -> Dictionary:
	var standing := _zombie_idle_pose(0.0)
	var reared := standing.duplicate(true)
	reared.merge({
		"hips": Vector3(0.03, -0.06, 0.08), "hips_turn": _turn(6, -16, -3),
		"chest_turn": _turn(12, -44, -8), "head_turn": _turn(4, -8, 10),
		"arms": {
			"R": _hand(Vector3(0.46, 1.74, 0.16), Vector3(1, -0.2, 0.6), Vector3(0.1, 0.8, -0.5), Vector3(-0.6, 0.4, 0.6)),
			"L": _hand(Vector3(-0.12, 1.30, -0.50), Vector3(-0.9, -0.8, 0), Vector3(0.1, 0.3, -1), Vector3.UP)},
		"legs": {"R": _standing("R", 0.17, 0.24, -30), "L": _standing("L", 0.13, -0.12, 10)}}, true)
	# It sinks back a little further just before it lets go.
	var coiled := reared.duplicate(true)
	coiled.hips += Vector3(0, -0.04, 0.03)
	coiled.chest_turn = _turn(18, -52, -10)
	coiled.arms.R = _hand(Vector3(0.44, 1.76, 0.24), Vector3(1, -0.1, 0.5), Vector3(0.1, 0.9, 0.2), Vector3(-0.6, 0.2, 0.7))
	var landing := standing.duplicate(true)
	landing.merge({
		"hips": Vector3(0, -0.13, -0.10), "hips_turn": _turn(-12, 8, 2),
		"chest_turn": _turn(-38, 16, 6), "head_turn": _turn(-6, 4, -6),
		"arms": {
			"R": _hand(Vector3(0.10, 1.24, -0.72), Vector3(1, -0.2, 0.2), Vector3(-0.4, -0.3, -1), Vector3(-0.7, 0.6, 0)),
			"L": _hand(Vector3(-0.44, 1.02, -0.08), Vector3(-0.6, 0, 1), Vector3(-0.2, -0.8, -0.5), Vector3(0, 0.5, -0.8))},
		"legs": {"R": _standing("R", 0.14, 0.26, -30), "L": _standing("L", 0.13, -0.28, 6)}}, true)
	var spent := landing.duplicate(true)
	spent.merge({
		"hips": Vector3(-0.02, -0.19, -0.08), "hips_turn": _turn(-16, 20, 4),
		"chest_turn": _turn(-54, 42, 12), "head_turn": _turn(-22, 22, 4),
		"arms": {
			"R": _hand(Vector3(-0.28, 0.72, -0.52), Vector3(0.8, 0.5, -0.2), Vector3(-0.5, -0.9, -0.1), Vector3(-0.4, 0.2, -1)),
			"L": _hand(Vector3(-0.48, 0.98, 0.14), Vector3(-0.6, 0.2, 1), Vector3(-0.3, -0.9, 0.2), Vector3(-0.2, 0, -1))}}, true)
	return _between_poses(t * 3.0, [[0.0, standing, 1.0], [0.65, reared, 0.6], [1.0, coiled, 1.0],
		[1.5, landing, 1.4], [2.0, spent, 0.7], [2.35, spent, 1.0], [3.0, standing, 0.8], [4.0, standing, 1.0]])


## A pose on hands and feet. `high` is how far the hips are off the ground and `pitch`
## how far the back leans forward. Give it "arms" and "legs" with _paw() and _hind().
func _on_all_fours(high: float, back: float, pitch: float) -> Dictionary:
	return {
		"hips": Vector3(0, high - 0.92, back), "hips_turn": _turn(-pitch + 8.0), "chest_turn": _turn(-pitch), "head_turn": _turn(-22),
		"arms": {}, "legs": {},
	}


## A hand on the ground at `x` and `z`, or `lift` above it, bent back by `curl` degrees as it leaves.
func _paw(side: String, x: float, z: float, lift := 0.0, curl := 0.0) -> Dictionary:
	var s: float = SIDES[side]
	var fingers := _turn(-curl) * Vector3(-s * 0.05, -0.28, -1)
	return _hand(Vector3(s * x, 0.10 + lift + sin(deg_to_rad(maxf(curl, 0.0))) * 0.12, z), Vector3(s * 0.9, 0.5, 0.8), fingers, Vector3(-s, 0, 0))


## A foot on its ball, with the knee up and out.
func _hind(side: String, x: float, z: float, lift := 0.0, pitch := -24.0) -> Dictionary:
	var s: float = SIDES[side]
	var foot := _placed_foot(Vector3(s * x, 0, z), lift, _turn(0, -s * 12.0), pitch)
	foot.knee = Vector3(s * 0.55, 0.5, -1)
	return foot


## Crouched low, swaying, its head going from side to side.
func _crawler_idle_pose(t: float) -> Dictionary:
	var sway := sin(t * TAU)
	var slow := sin(t * TAU + 1.3)
	var pose := _on_all_fours(0.50 + slow * 0.012, 0.26, 72)
	pose.hips.x = sway * 0.025
	pose.chest_turn = _turn(-74 + slow * 2.0, sway * 4.0, sway * 3.0)
	pose.head_turn = _turn(-20 + slow * 5.0, sway * 22.0, 12 + slow * 9.0)
	pose.arms = {"R": _paw("R", 0.27, -0.36), "L": _paw("L", 0.24, -0.26)}
	pose.legs = {"R": _hind("R", 0.21, 0.24), "L": _hind("L", 0.23, 0.34)}
	return pose


## How a four-legged run places one limb: along the way of travel, planted for `duty`.
func _limb(phase: float, duty: float, span: float, middle: float, height: float) -> Dictionary:
	var step := _step(fposmod(phase, 1.0), duty, span / 2.0, -span / 2.0, height, 40.0)
	step.along = middle - step.along
	return step


## A four-legged run: each hand goes with the opposite foot, the back stays level and
## twists a little, and the head stays on the player.
func _crawler_scurry_pose(t: float) -> Dictionary:
	var ahead := cos(t * TAU) # the right hand and left foot
	var bounce := cos(t * TAU * 2.0 - 1.0)
	var pose := _on_all_fours(0.50 - bounce * 0.025, 0.24, 74)
	pose.hips_turn = _turn(-66, ahead * 9.0, ahead * 7.0)
	pose.chest_turn = _turn(-76 + bounce * 3.0, ahead * 13.0, -ahead * 8.0)
	pose.head_turn = _turn(-16 - bounce * 4.0, -ahead * 6.0, ahead * 8.0)
	for side: String in SIDES:
		var phase := t + (0.0 if side == "R" else 0.5)
		var hand := _limb(phase, 0.28, 0.72, -0.27, 0.20)
		pose.arms[side] = _paw(side, 0.21, hand.along, hand.lift, -hand.pitch)
		var foot := _limb(phase + 0.5, 0.28, 0.72, 0.26, 0.17)
		pose.legs[side] = _hind(side, 0.17, foot.along, foot.lift, foot.pitch - 12.0)
	return pose


## A gallop: both feet drive it off the ground nearly together, it flies stretched out,
## lands on its hands one after the other, and folds up as the feet come through.
func _crawler_gallop_pose(t: float) -> Dictionary:
	# 1 when stretched out, -1 when folded up.
	var stretch := cos((t - 0.42) * TAU)
	var rock := sin((t - 0.42) * TAU)
	var pose := _on_all_fours(0.56 + stretch * 0.015 - rock * 0.055, 0.22 + stretch * 0.05, 74)
	pose.hips_turn = _turn(-64 + stretch * -18.0 - rock * 6.0, 0, 0)
	pose.chest_turn = _turn(-78 + stretch * 12.0 - rock * 12.0, 4, 0)
	pose.head_turn = _turn(-12 + rock * 8.0, 0, 4)
	for side: String in SIDES:
		var late := 0.0 if side == "R" else 0.09
		var foot := _limb(t - late * 0.6, 0.20, 0.80, 0.24, 0.24)
		pose.legs[side] = _hind(side, 0.18, foot.along, foot.lift, foot.pitch - 14.0)
		var hand := _limb(t - 0.50 - late, 0.20, 0.80, -0.26, 0.30)
		pose.arms[side] = _paw(side, 0.19, hand.along, hand.lift, -hand.pitch)
	return pose


## A leap at the chest. It sinks back on its haunches with both claws drawn up, which
## is the player's warning, springs up and rakes down with both, and lands on its hands.
func _crawler_attack_pose(t: float) -> Dictionary:
	var ready := _crawler_idle_pose(0.0)
	var reared := ready.duplicate(true)
	reared.merge({
		"hips": Vector3(0, -0.50, 0.26), "hips_turn": _turn(-18), "chest_turn": _turn(-14, -6), "head_turn": _turn(-2, 6, 14),
		"arms": {
			"R": _hand(Vector3(0.44, 1.08, 0.02), Vector3(1, -0.4, 0.6), Vector3(0.2, 0.8, -0.6), Vector3(-0.7, 0.4, 0.4)),
			"L": _hand(Vector3(-0.42, 1.02, -0.08), Vector3(-1, -0.4, 0.6), Vector3(-0.2, 0.7, -0.7), Vector3(0.7, 0.4, 0.4))},
		"legs": {"R": _hind("R", 0.22, 0.20), "L": _hind("L", 0.22, 0.28)}}, true)
	var coiled := reared.duplicate(true)
	coiled.hips = Vector3(0, -0.56, 0.32)
	coiled.chest_turn = _turn(-4, -8)
	coiled.arms.R = _hand(Vector3(0.46, 1.10, 0.14), Vector3(1, -0.3, 0.5), Vector3(0.2, 0.9, 0.0), Vector3(-0.7, 0.2, 0.6))
	coiled.arms.L = _hand(Vector3(-0.44, 1.05, 0.06), Vector3(-1, -0.3, 0.5), Vector3(-0.2, 0.9, -0.1), Vector3(0.7, 0.2, 0.6))
	var landing := ready.duplicate(true)
	landing.merge({
		"hips": Vector3(0, -0.22, 0.02), "hips_turn": _turn(-34), "chest_turn": _turn(-42), "head_turn": _turn(4, 0, -6),
		"arms": {
			"R": _hand(Vector3(0.13, 1.16, -0.68), Vector3(1, -0.2, 0.2), Vector3(-0.2, -0.2, -1), Vector3(-0.8, 0.5, 0)),
			"L": _hand(Vector3(-0.15, 1.10, -0.66), Vector3(-1, -0.2, 0.2), Vector3(0.2, -0.2, -1), Vector3(0.8, 0.5, 0))},
		"legs": {"R": _hind("R", 0.17, 0.34, 0.0, -52), "L": _hind("L", 0.17, 0.44, 0.0, -58)}}, true)
	var spent := ready.duplicate(true)
	spent.merge({
		"hips": Vector3(0, -0.42, 0.14), "hips_turn": _turn(-70), "chest_turn": _turn(-88), "head_turn": _turn(-52, 10, 10),
		"arms": {"R": _paw("R", 0.24, -0.50), "L": _paw("L", 0.28, -0.42)},
		"legs": {"R": _hind("R", 0.19, 0.26), "L": _hind("L", 0.21, 0.36)}}, true)
	return _between_poses(t * 3.0, [[0.0, ready, 1.0], [0.65, reared, 0.6], [1.0, coiled, 1.0],
		[1.5, landing, 1.3], [2.0, spent, 1.4], [2.4, spent, 1.0], [3.0, ready, 0.8], [4.0, ready, 1.0]])


## Struck from its left: thrown half over onto its right side, then scrabbling back.
func _crawler_hit_pose(t: float) -> Dictionary:
	var ready := _crawler_idle_pose(0.0)
	var struck := ready.duplicate(true)
	struck.merge({
		"hips": Vector3(0.10, -0.52, 0.30), "hips_turn": _turn(-58, -12, -20), "chest_turn": _turn(-46, -26, -36), "head_turn": _turn(16, -56, -30),
		"arms": {
			"R": _paw("R", 0.42, -0.20),
			"L": _hand(Vector3(-0.30, 0.86, -0.42), Vector3(-1, -0.2, 0.4), Vector3(-0.3, 0.6, -0.8), Vector3(0.4, 0.8, 0))},
		"legs": {"R": _hind("R", 0.30, 0.20), "L": _hind("L", 0.16, 0.36, 0.06)}}, true)
	var reeling := ready.duplicate(true)
	reeling.merge({
		"hips": Vector3(0.08, -0.56, 0.32), "hips_turn": _turn(-60, -8, -8), "chest_turn": _turn(-78, -18, -10), "head_turn": _turn(-60, -30, 20),
		"arms": {"R": _paw("R", 0.40, -0.16), "L": _paw("L", 0.16, -0.24)},
		"legs": {"R": _hind("R", 0.30, 0.26), "L": _hind("L", 0.18, 0.40)}}, true)
	return _between_poses(t, [[0.0, ready, 1.0], [0.14, struck, 0.6], [0.45, reeling, 0.9], [1.0, ready, 1.3], [2.0, ready, 1.0]])


## Like _standing_up(), but it only gets as far as its hands and feet.
func _crawling_up() -> Array:
	var up := _crawler_idle_pose(0.0)
	var low := up.duplicate(true)
	low.merge({
		"hips": Vector3(0.02, -0.60, 0.24), "hips_turn": _turn(-48, 8, -6), "chest_turn": _turn(-70, 12, -8), "head_turn": _turn(-64, 8, 14),
		"arms": {"R": _paw("R", 0.32, -0.28), "L": _paw("L", 0.30, -0.20)}}, true)
	var bristling := up.duplicate(true)
	bristling.merge({
		"hips": Vector3(-0.02, -0.33, 0.20), "hips_turn": _turn(-72, 0, 4), "chest_turn": _turn(-86, -8, 6), "head_turn": _turn(-40, -10, -22)}, true)
	return [[1.45, low, 0.9], [1.95, bristling, 0.8], [RISING_SECONDS, up, 0.8], [RISING_SECONDS + 1.0, up, 1.0]]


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


## Fits a pose to a fat body: the feet go as far out as the hips, and the arms
## reach round the belly instead of through it.
func _make_room(pose: Dictionary) -> Dictionary:
	if _build.belly == 0.0:
		return pose
	# The belly leans with the back.
	var middle: Vector3 = pose.hips + (pose.hips_turn as Basis) * Vector3(0, 0.12, -0.02)
	for side: String in SIDES:
		pose.legs[side].at.x += SIDES[side] * _build.hips
		var arm: Dictionary = pose.arms[side]
		arm.at.x += SIDES[side] * _build.shoulders * 0.7
		arm.pole.x += SIDES[side] * 0.9
		# Hands held above it are free.
		var away := Vector3(arm.at.x - middle.x, 0, arm.at.z - middle.z)
		var gap: float = _build.belly * (1.0 - smoothstep(1.15, 1.40, arm.at.y))
		if away.length() < gap:
			arm.at += away.normalized() * (gap - away.length())
	return pose


## Turns a pose into {bone: rotation} plus the hips' position.
func _solve(pose: Dictionary) -> Dictionary:
	var turns := {"hips": pose.hips_turn, "chest": pose.chest_turn, "head": pose.head_turn}
	turns.spine = Basis(Quaternion(pose.hips_turn).slerp(Quaternion(pose.chest_turn), 0.5))
	var at := {"hips": _rest("hips") + pose.hips}
	at.spine = at.hips + turns.hips * (_rest("spine") - _rest("hips"))
	at.chest = at.spine + turns.spine * (_rest("chest") - _rest("spine"))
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
	var start: Vector3 = at[parent] + turns[parent] * (_rest(chain[0]) - _rest(parent))
	var upper: float = _rest(chain[0]).distance_to(_rest(chain[1]))
	var lower: float = _rest(chain[1]).distance_to(_rest(chain[2]))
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
		var solved := _solve(_make_room(pose_at.call(t)))
		for bone: String in bones:
			animation.rotation_track_insert_key(tracks[bone], t * seconds, solved.turns[bone])
		if hips >= 0:
			animation.position_track_insert_key(hips, t * seconds, solved.hips)
	return animation


func _bone_name(bone: String) -> String:
	return bone.replace(".", "_")


func _save(model_name: String, body: Sculptor, animations: Dictionary, extras := {}, folder := "res://zombies", more_bones := {}) -> void:
	var scene := Node3D.new()
	scene.name = model_name.capitalize()
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	scene.add_child(skeleton)
	skeleton.owner = scene
	var bones := BONES.merged(more_bones)
	for bone: String in bones:
		skeleton.add_bone(_bone_name(bone))
	var at_rest := func(bone: String) -> Vector3: return bones[bone][1] if more_bones.has(bone) else _rest(bone)
	for bone: String in bones:
		var parent: String = bones[bone][0]
		var place: Vector3 = at_rest.call(bone)
		if parent != "":
			skeleton.set_bone_parent(_ids[bone], _ids[parent])
			place -= at_rest.call(parent)
		skeleton.set_bone_rest(_ids[bone], Transform3D(Basis(), place))
	skeleton.reset_bone_poses()
	var skin := skeleton.create_skin_from_rest_transforms()
	var parts := {"Body": body}
	parts.merge(extras)
	for part: String in parts:
		var made: Dictionary = parts[part].finish(hash(model_name + part))
		var file := model_name if part == "Body" else part.to_lower()
		made.image.save_png("%s/%s.png" % [PART_FOLDERS.get(part, folder), file])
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
	var path := "%s/%s.glb" % [folder, model_name]
	var error := document.append_from_scene(scene, state)
	if error == OK:
		error = document.write_to_filesystem(state, path)
	print("made " + path if error == OK else "FAILED: %s" % error_string(error))
	scene.free()
