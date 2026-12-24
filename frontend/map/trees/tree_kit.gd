class_name TreeKit
extends RefCounted
## Trees that grow from a seed. A trunk bends its way up, limbs spiral out of it as far
## as the shape of the crown lets them, twigs fork off the limbs, and clumps of leaves
## sit at the ends (see Foliage). A kind of tree ("species") is a recipe for all that. To
## add one, add a recipe to SPECIES and give it a share in MIX.
##
## No two trees are alike, but a place grows the same tree every visit. Sizes are game
## units, like the rest of the map.

## What a recipe says:
##   height, width: ranges of the whole tree's height and its crown's radius
##   crown: its shape, one of SHAPES
##   crown_base: how far up the crown starts, as a share of the height
##   trunk_width: the trunk's radius near the ground
##   stems: how many the trunk splits into where the crown starts, at least and at most
##   lean: how far the trunk strays sideways, as a share of the height
##   limbs: how many grow from the trunk, for each unit of the crown's height
##   rise: how steeply they climb, as a share of their length
##   leaves: a kind of spray in Foliage. "needles" makes a conifer, with whorls of
##           boughs in place of limbs
##   bark, tint: colors, varied a little per tree
const SPECIES := {
	"oak": { "height": [5.7, 7.9], "width": [2.8, 3.8], "crown": "round", "crown_base": 0.3, "trunk_width": 0.34, "stems": [2, 3], "lean": 0.05,
			"limbs": 2.8, "rise": 0.35, "leaves": "broad", "bark": Color("5a4838"), "tint": Color("48672f") },
	"maple": { "height": [6.0, 7.9], "width": [2.4, 3.2], "crown": "egg", "crown_base": 0.32, "trunk_width": 0.28, "stems": [1, 2], "lean": 0.04,
			"limbs": 2.6, "rise": 0.65, "leaves": "broad", "bark": Color("635141"), "tint": Color("527637") },
	"pine": { "height": [7.0, 9.6], "width": [1.6, 2.4], "crown": "cone", "crown_base": 0.18, "trunk_width": 0.26, "stems": [1, 1], "lean": 0.015,
			"limbs": 0.0, "rise": -0.14, "leaves": "needles", "bark": Color("5a4434"), "tint": Color("3d5a30") },
	"birch": { "height": [5.5, 7.4], "width": [1.4, 2.0], "crown": "egg", "crown_base": 0.36, "trunk_width": 0.17, "stems": [1, 2], "lean": 0.1,
			"limbs": 3.0, "rise": 0.8, "leaves": "fine", "bark": Color("a19c8e"), "tint": Color("6d9143") },
	"elm": { "height": [6.4, 8.5], "width": [3.0, 3.8], "crown": "vase", "crown_base": 0.36, "trunk_width": 0.3, "stems": [3, 4], "lean": 0.04,
			"limbs": 2.6, "rise": 0.7, "leaves": "broad", "bark": Color("5e4d3e"), "tint": Color("5d833e") },
	"poplar": { "height": [7.4, 9.6], "width": [1.1, 1.5], "crown": "column", "crown_base": 0.16, "trunk_width": 0.22, "stems": [1, 1], "lean": 0.02,
			"limbs": 2.8, "rise": 1.6, "leaves": "fine", "bark": Color("6c5a48"), "tint": Color("577f3d") },
}

## How wide a crown is on its way up, as shares of its radius from bottom to top.
const SHAPES := {
	"round": [0.62, 0.95, 1.0, 0.85, 0.35],
	"egg": [0.6, 1.0, 0.9, 0.65, 0.2],
	"vase": [0.3, 0.6, 0.9, 1.0, 0.55],
	"column": [0.65, 1.0, 1.0, 0.8, 0.3],
	"cone": [1.0, 0.8, 0.56, 0.32, 0.08],
}

## Leaves start about this high, so that they do not hang in the face of whoever walks by.
const HEADROOM := 2.3

## Which kinds of tree grow where, by share. Keys are the map's tree places.
const MIX := {
	"wood": { "pine": 0.35, "oak": 0.3, "maple": 0.2, "birch": 0.15 },
	"park": { "oak": 0.3, "maple": 0.3, "elm": 0.2, "birch": 0.1, "pine": 0.1 },
	"grass": { "maple": 0.3, "oak": 0.25, "pine": 0.2, "birch": 0.15, "poplar": 0.1 },
	"yard": { "maple": 0.35, "oak": 0.2, "pine": 0.15, "birch": 0.15, "poplar": 0.15 },
	"street": { "maple": 0.4, "elm": 0.35, "oak": 0.15, "poplar": 0.1 },
}

## Young and old trees: each tree is scaled by a random factor in this range.
const AGE_SCALE := [0.8, 1.2]


## A new tree at a spot: { "at", "kind", "species", "height", "radius", "seed" }.
static func grow(at: Vector2, kind: String, rng: RandomNumberGenerator) -> Dictionary:
	return grow_as(pick(kind, rng), at, kind, rng)


## The same of a species already picked.
static func grow_as(species: String, at: Vector2, kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var recipe: Dictionary = SPECIES[species]
	var age := rng.randf_range(AGE_SCALE[0], AGE_SCALE[1])
	return {
		"at": at, "kind": kind, "species": species,
		"height": rng.randf_range(recipe.height[0], recipe.height[1]) * age,
		"radius": rng.randf_range(recipe.width[0], recipe.width[1]) * age,
		"seed": rng.randi(),
	}


static func pick(kind: String, rng: RandomNumberGenerator) -> String:
	var shares: Dictionary = MIX.get(kind, MIX.yard)
	var roll := rng.randf()
	for species: String in shares:
		roll -= shares[species]
		if roll <= 0.0:
			return species
	return shares.keys()[-1]


## Adds a tree's trunk and branches to `wood` and its leaves to `leaves`. `shade` gets
## the plain shapes that the leaves' shadow is cast with, as points alone.
static func build(tree: Dictionary, wood: MeshBuilder, leaves: MeshBuilder, shade: MeshBuilder) -> void:
	var recipe: Dictionary = SPECIES[tree.get("species", "maple")]
	var rng := RandomNumberGenerator.new()
	rng.seed = tree.get("seed", hash(tree.at))
	wood.color = recipe.bark.lightened(rng.randf_range(-0.08, 0.08))
	var tint: Color = recipe.tint.lightened(rng.randf_range(-0.08, 0.08))
	# Some trees are a little yellower and some a little bluer.
	tint.h += rng.randf_range(-0.025, 0.02)
	var foot := Vector3(tree.at.x, 0.0, tree.at.y)
	var width: float = recipe.trunk_width * clampf(tree.height / 7.5, 0.8, 1.25) * rng.randf_range(0.9, 1.15)
	if recipe.leaves == "needles":
		_grow_conifer(tree, recipe, foot, width, tint, rng, wood, leaves, shade)
	else:
		_grow_broadleaf(tree, recipe, foot, width, tint, rng, wood, leaves, shade)


static func _grow_broadleaf(tree: Dictionary, recipe: Dictionary, foot: Vector3, width: float, tint: Color, rng: RandomNumberGenerator, wood: MeshBuilder, leaves: MeshBuilder, shade: MeshBuilder) -> void:
	# Branches stop where their clumps still fit inside the tree's size.
	var high: float = tree.height - Foliage.CLUMP_REACH * 0.8
	var low := minf(maxf(tree.height * recipe.crown_base, HEADROOM) + Foliage.CLUMP_REACH * 0.8, high - 0.3)
	var reach := maxf(tree.radius - Foliage.CLUMP_REACH * 0.75, 0.25)
	var turn := rng.randf() * TAU
	var fork: float = tree.height * recipe.crown_base * rng.randf_range(0.7, 0.95)
	var astray: Vector3 = _flat(rng.randf() * TAU) * tree.height * recipe.lean * rng.randf_range(0.4, 1.0)
	var neck := foot + astray * 0.4 + Vector3.UP * fork
	var stems := rng.randi_range(recipe.stems[0], recipe.stems[1])
	var stem_width := width * (0.72 if stems == 1 else 0.6)
	_trunk(wood, foot, neck, width, width * 0.8, turn, rng)

	var tips := PackedVector3Array()
	var limbs := maxi(roundi((high - low) * recipe.limbs / stems), 2)
	for stem in stems:
		var way := _flat(turn + TAU * stem / stems + rng.randf_range(-0.35, 0.35))
		var out := 0.0 if stems == 1 else reach * _width_at(recipe.crown, 0.8) * rng.randf_range(0.35, 0.6)
		var top := foot + astray + way * out + Vector3.UP * (high - rng.randf_range(0.0, 0.7) * signf(out))
		# A stem of several swings outwards first and then up.
		var bend := neck.lerp(top, 0.5) + way * out * 0.22 + _stray(rng, 0.16)
		_branch(wood, neck - Vector3.UP * stem_width * 0.5, bend, stem_width, stem_width * 0.6, 5)
		_branch(wood, bend, top, stem_width * 0.6, stem_width * 0.2, 5)
		tips.append(top)
		for i in limbs:
			# Turned by the golden angle each time, so that no limb grows right above another.
			var share := (i + rng.randf_range(0.2, 0.8)) / limbs
			var from := neck.lerp(bend, share * 2.0) if share < 0.5 else bend.lerp(top, share * 2.0 - 1.0)
			var limb_way := _flat(turn + stem * 1.3 + i * 2.4 + rng.randf_range(-0.3, 0.3))
			if out > 0.0:
				limb_way = (limb_way + way * 0.9).normalized()
			var up := clampf(lerpf(low, high, share * 0.85), low, high)
			var edge := foot + limb_way * reach * _width_at(recipe.crown, inverse_lerp(low, high, up)) * rng.randf_range(0.82, 1.0)
			var span := Vector2(edge.x - from.x, edge.z - from.z).length()
			var tip := Vector3(edge.x, clampf(lerpf(from.y + span * recipe.rise * rng.randf_range(0.7, 1.2), up, 0.5), low, high), edge.z)
			var knee := from.lerp(tip, 0.55) + Vector3.UP * span * rng.randf_range(-0.05, 0.12) + _stray(rng, 0.1 * span)
			var limb_width := clampf(stem_width * lerpf(0.55, 0.28, share), 0.045, 0.16)
			_branch(wood, from, knee, limb_width, limb_width * 0.65, 4)
			_branch(wood, knee, tip, limb_width * 0.65, limb_width * 0.25, 3)
			tips.append(tip)
			if knee.y >= low:
				tips.append(knee)
			if span < 0.9:
				continue
			for side: int in [-1, 1]:
				var twig_way := (tip - knee).rotated(Vector3.UP, side * rng.randf_range(0.7, 1.2)).normalized()
				var twig := knee + twig_way * span * rng.randf_range(0.4, 0.55) + Vector3.UP * rng.randf_range(0.0, 0.35)
				twig.y = clampf(twig.y, low, high)
				_branch(wood, knee, twig, limb_width * 0.5, limb_width * 0.2, 3)
				tips.append(twig)

	var heart := foot + astray * 0.7 + Vector3.UP * lerpf(low, high, 0.35)
	var kept := PackedVector3Array()
	var apart := 0.4 if reach > 1.0 else 0.22
	for tip in tips:
		# Clumps right on top of each other would only cost time to draw.
		var crowded := false
		for other in kept:
			crowded = crowded or tip.distance_squared_to(other) < apart
		if crowded:
			continue
		kept.append(tip)
		# Out of the crown, but never down: the sky lights the low leaves too.
		var out := Vector3(tip.x - heart.x, maxf(tip.y - heart.y, 0.0), tip.z - heart.z).normalized()
		# Darker inside and below, where less of the sky gets in.
		var depth := clampf(tip.distance_to(heart) / maxf(reach, 1.0), 0.0, 1.0)
		var light := lerpf(-0.12, 0.08, depth * 0.5 + clampf(inverse_lerp(low, high, tip.y), 0.0, 1.0) * 0.5) + rng.randf_range(-0.05, 0.05)
		leaves.color = tint.lightened(light) if light > 0.0 else tint.darkened(-light)
		var where := Transform3D(_facing((out + Vector3.UP * 0.7).normalized(), rng.randf() * TAU), tip)
		Foliage.add(Foliage.clump(recipe.leaves, rng.randi()), leaves, where)
		shade.vertices.append_array(where * Foliage.clump_shade())


static func _grow_conifer(tree: Dictionary, recipe: Dictionary, foot: Vector3, width: float, tint: Color, rng: RandomNumberGenerator, wood: MeshBuilder, leaves: MeshBuilder, shade: MeshBuilder) -> void:
	var top: Vector3 = foot + _flat(rng.randf() * TAU) * tree.height * recipe.lean + Vector3.UP * tree.height * 0.94
	var middle := foot.lerp(top, 0.4)
	_trunk(wood, foot, middle, width, width * 0.6, rng.randf() * TAU, rng)
	_branch(wood, middle, top, width * 0.6, 0.03, 5)
	var low := maxf(tree.height * recipe.crown_base * rng.randf_range(0.9, 1.3), HEADROOM) + 0.9
	var up := low
	var turn := rng.randf() * TAU
	while up < tree.height - 0.25:
		var share := inverse_lerp(low, tree.height, up)
		var whole: float = tree.radius * _width_at(recipe.crown, share)
		var boughs := roundi(lerpf(6.0, 4.0, share))
		for i in boughs:
			var length := maxf(whole * rng.randf_range(0.78, 1.05), 0.5)
			var steep: float = lerpf(recipe.rise, 0.5, share * share) + rng.randf_range(-0.1, 0.1)
			var way := (_flat(turn + TAU * i / boughs + rng.randf_range(-0.2, 0.2)) + Vector3.UP * steep).normalized()
			var side := way.cross(Vector3.UP).normalized()
			var light := lerpf(-0.12, 0.08, share) + rng.randf_range(-0.07, 0.07)
			leaves.color = tint.lightened(light) if light > 0.0 else tint.darkened(-light)
			var where := Transform3D(Basis(way, side.cross(way), side), foot.lerp(top, up / tree.height) + Vector3.UP * rng.randf_range(-0.22, 0.22))
			Foliage.add(Foliage.bough(length, rng.randi()), leaves, where)
			shade.vertices.append_array(where * Foliage.bough_shade(length))
		turn += 0.6
		up += lerpf(0.52, 0.3, share) * rng.randf_range(0.85, 1.15)
	# The tip: a few boughs that point almost straight up.
	leaves.color = tint.lightened(0.1)
	for i in 3:
		var way := (_flat(turn + TAU * i / 3.0) * 0.1 + Vector3.UP).normalized()
		var side := way.cross(_flat(turn + TAU * i / 3.0)).normalized()
		Foliage.add(Foliage.bough(0.6, i), leaves, Transform3D(Basis(way, side.cross(way), side), top - Vector3.UP * 0.6))


static func _flat(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))


static func _stray(rng: RandomNumberGenerator, most: float) -> Vector3:
	return Vector3(rng.randf_range(-most, most), rng.randf_range(-most, most), rng.randf_range(-most, most))


static func _width_at(shape: String, share: float) -> float:
	var widths: Array = SHAPES[shape]
	var at := clampf(share, 0.0, 1.0) * (widths.size() - 1)
	var before := mini(int(at), widths.size() - 2)
	return lerpf(widths[before], widths[before + 1], at - before)


## Turned so that up points along `out`, and then round that by `turn`.
static func _facing(out: Vector3, turn: float) -> Basis:
	var right := out.cross(Vector3.FORWARD if absf(out.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(right, out, right.cross(out)).rotated(out, turn)


## The part of the trunk below the crown: wider at the foot, with a bend on the way.
static func _trunk(wood: MeshBuilder, foot: Vector3, neck: Vector3, low_width: float, high_width: float, turn: float, rng: RandomNumberGenerator) -> void:
	const SIDES := 7
	var bend := foot.lerp(neck, 0.55) + _stray(rng, 0.08) * Vector3(1, 0, 1)
	var rings: Array[PackedVector3Array] = [
		_ring(foot - Vector3.UP * 0.05, Vector3.UP, low_width * 1.45, SIDES, turn, rng), _ring(foot + Vector3.UP * 0.4, Vector3.UP, low_width, SIDES, turn, rng),
		_ring(bend, Vector3.UP, lerpf(low_width, high_width, 0.5), SIDES, turn, rng), _ring(neck, Vector3.UP, high_width, SIDES, turn, rng),
		# Closed above, where the stems come out of it.
		_ring(neck + Vector3.UP * 0.35, Vector3.UP, high_width * 0.5, SIDES, turn, rng)]
	for i in rings.size() - 1:
		_wrap(wood, rings[i], rings[i + 1])


static func _branch(wood: MeshBuilder, from: Vector3, to: Vector3, low_width: float, high_width: float, sides: int) -> void:
	var way := (to - from).normalized()
	_wrap(wood, _ring(from, way, low_width, sides, 0.0), _ring(to, way, high_width, sides, 0.0))


## Points round a branch that grows along `way`. With `rng` they are uneven, like a trunk.
static func _ring(middle: Vector3, way: Vector3, width: float, sides: int, turn: float, rng: RandomNumberGenerator = null) -> PackedVector3Array:
	var right := way.cross(Vector3.FORWARD if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
	var forward := right.cross(way)
	var points := PackedVector3Array()
	for i in sides:
		var angle := turn + TAU * i / sides
		points.append(middle + (right * cos(angle) + forward * sin(angle)) * width * (rng.randf_range(0.88, 1.12) if rng else 1.0))
	return points


## Flat sides between two rings of as many points.
static func _wrap(wood: MeshBuilder, low: PackedVector3Array, high: PackedVector3Array) -> void:
	var count := low.size()
	for i in count:
		var j := (i + 1) % count
		var normal := (high[i] - low[i]).cross(low[j] - low[i]).normalized()
		wood.add_side(low[i], low[j], high[j], high[i], normal)


## A triangle whose normal points away from `centre`.
static func _face(builder: MeshBuilder, a: Vector3, b: Vector3, c: Vector3, centre: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	if normal.dot((a + b + c) / 3.0 - centre) < 0.0:
		normal = -normal
	builder.add_triangle(a, b, c, normal, Vector2.ZERO, Vector2.ZERO)
