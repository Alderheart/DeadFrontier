class_name TreeKit
extends RefCounted
## Trees built from parts. A kind of tree ("species") is a recipe: one trunk
## part, one crown part, and the sizes and colours to use. Every part is made of
## flat, angled faces, never curves, and the pixel textures in the tree shader
## do the rest. To add a kind of tree, add a recipe to SPECIES and give it a
## share in MIX; to add a new shape, write a part below and name it in a recipe.
##
## Each tree is drawn from its own seed, so a place grows the same tree every
## visit. Sizes are game units, like the rest of the map.

## How the parts are put together:
##   trunk: "straight", "leaning" or "forked" (splits into limbs under the crown)
##   crown: "blob" (one faceted ball), "cluster" (several small balls),
##          "tiers" (stacked cones, for conifers), "column" (tall and narrow),
##          "umbrella" (wide and flat, a vase-shaped street tree)
##   height: overall height range; width: crown radius range
##   crown_base: how far up the trunk the crown starts, as a share of height
##   trunk_width: trunk radius at the ground
##   bark, leaves: colours, varied a little per tree
const SPECIES := {
	"oak": { "trunk": "forked", "crown": "cluster", "height": [5.7, 7.9], "width": [2.8, 3.8], "crown_base": 0.32,
			"trunk_width": 0.34, "bark": Color("4a3a2c"), "leaves": Color("435f30") },
	"maple": { "trunk": "straight", "crown": "blob", "height": [6.0, 7.9], "width": [2.4, 3.2], "crown_base": 0.36,
			"trunk_width": 0.28, "bark": Color("51402f"), "leaves": Color("4b6d35") },
	"pine": { "trunk": "straight", "crown": "tiers", "height": [7.0, 9.6], "width": [1.6, 2.4], "crown_base": 0.18,
			"trunk_width": 0.26, "bark": Color("5a3e2c"), "leaves": Color("2f4c32") },
	"birch": { "trunk": "leaning", "crown": "cluster", "height": [5.5, 7.4], "width": [1.4, 2.0], "crown_base": 0.42,
			"trunk_width": 0.18, "bark": Color("b8b2a2"), "leaves": Color("62843e") },
	"elm": { "trunk": "forked", "crown": "umbrella", "height": [6.4, 8.5], "width": [3.0, 3.8], "crown_base": 0.48,
			"trunk_width": 0.3, "bark": Color("4d3d2e"), "leaves": Color("557a3a") },
	"poplar": { "trunk": "straight", "crown": "column", "height": [7.4, 9.6], "width": [1.1, 1.5], "crown_base": 0.16,
			"trunk_width": 0.22, "bark": Color("5b4a38"), "leaves": Color("4f7438") },
}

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
	var species := pick(kind, rng)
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


## Adds a tree's trunk to `trunks` and its crown to `crowns`.
static func build(tree: Dictionary, trunks: MeshBuilder, crowns: MeshBuilder) -> void:
	var recipe: Dictionary = SPECIES[tree.get("species", "maple")]
	var rng := RandomNumberGenerator.new()
	rng.seed = tree.get("seed", hash(tree.at))
	var at: Vector2 = tree.at
	var height: float = tree.height
	var radius: float = tree.radius
	var turn := rng.randf() * TAU
	var base := Vector3(at.x, 0.0, at.y)
	var crown_low: float = height * recipe.crown_base
	var trunk_width: float = recipe.trunk_width * clampf(height / 7.5, 0.8, 1.25)
	trunks.color = recipe.bark.lightened(rng.randf_range(-0.06, 0.06))
	crowns.color = recipe.leaves.lightened(rng.randf_range(-0.08, 0.1))

	# The trunk runs up into the crown, so no gap shows between them.
	var top := base + Vector3.UP * lerpf(crown_low, height, 0.45)
	var anchors: Array[Vector3] = [top]
	match recipe.trunk:
		"leaning":
			var lean := Vector2.from_angle(rng.randf() * TAU) * height * 0.08
			top += Vector3(lean.x, 0.0, lean.y)
			anchors = [top]
			prism(trunks, base, top, trunk_width, trunk_width * 0.55, 5, turn)
		"forked":
			var fork := base + Vector3.UP * crown_low * 0.8
			prism(trunks, base, fork, trunk_width, trunk_width * 0.8, 6, turn)
			anchors = []
			var limbs := 2 + rng.randi() % 2
			for i in limbs:
				var out := Vector2.from_angle(turn + TAU * i / limbs + rng.randf_range(-0.3, 0.3)) * radius * 0.45
				var end := Vector3(at.x + out.x, lerpf(crown_low, height, 0.4), at.y + out.y)
				prism(trunks, fork, end, trunk_width * 0.6, trunk_width * 0.3, 5, turn + i)
				anchors.append(end)
		_:
			prism(trunks, base, top, trunk_width, trunk_width * 0.6, 6, turn)

	var middle := Vector3(at.x, 0.0, at.y)
	match recipe.crown:
		"tiers":
			var tiers := 3
			var step := (height - crown_low) / (tiers + 0.6)
			for i in tiers:
				var low := crown_low + step * i * 0.9
				var width := radius * lerpf(1.0, 0.45, float(i) / tiers)
				cone(crowns, middle + Vector3.UP * low, width, step * 1.9, 7, turn + i * 0.4, rng)
		"cluster":
			gem(crowns, middle + Vector3.UP * lerpf(crown_low, height, 0.55), radius * 0.75, (height - crown_low) * 0.45, 6, turn, 0.45, rng)
			var puffs := 2 + rng.randi() % 2
			for i in puffs:
				var out := Vector2.from_angle(turn + TAU * i / puffs + rng.randf_range(-0.4, 0.4)) * radius * rng.randf_range(0.45, 0.6)
				var size := radius * rng.randf_range(0.45, 0.6)
				var mid := lerpf(crown_low, height, rng.randf_range(0.4, 0.62))
				gem(crowns, Vector3(at.x + out.x, mid, at.y + out.y), size, size * 1.6, 5, turn + i, 0.45, rng)
		"column":
			gem(crowns, middle + Vector3.UP * lerpf(crown_low, height, 0.45), radius, (height - crown_low) * 0.5, 7, turn, 0.4, rng)
		"umbrella":
			gem(crowns, middle + Vector3.UP * lerpf(crown_low, height, 0.6), radius, (height - crown_low) * 0.32, 8, turn, 0.55, rng)
			for anchor in anchors:
				gem(crowns, anchor + Vector3.UP * 0.4, radius * 0.45, radius * 0.5, 6, turn, 0.5, rng)
		_:
			gem(crowns, middle + Vector3.UP * lerpf(crown_low, height, 0.5), radius, (height - crown_low) * 0.5, 8, turn, 0.42, rng)


## A tapered post from `bottom` to `top`, with flat sides.
static func prism(builder: MeshBuilder, bottom: Vector3, top: Vector3, low_radius: float, high_radius: float, sides: int, turn: float) -> void:
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for i in sides:
		var d := Vector2.from_angle(turn + TAU * i / sides)
		low.append(bottom + Vector3(d.x, 0, d.y) * low_radius)
		high.append(top + Vector3(d.x, 0, d.y) * high_radius)
	var centre := (bottom + top) / 2.0
	for i in sides:
		var j := (i + 1) % sides
		_face(builder, low[i], low[j], high[j], centre)
		_face(builder, low[i], high[j], high[i], centre)
	for i in range(1, sides - 1):
		_face(builder, high[0], high[i], high[i + 1], centre)


## A faceted ball: a ring of `sides` points around `middle` joined to a point
## above and below. `waist` is how far up the ball its widest ring is, from 0
## to 1. Ring points are nudged in and out a little, so no two look alike.
static func gem(builder: MeshBuilder, middle: Vector3, radius: float, height: float, sides: int, turn: float, waist: float, rng: RandomNumberGenerator) -> void:
	var bottom := middle - Vector3.UP * height * waist
	var top := middle + Vector3.UP * height * (1.0 - waist)
	var ring: Array[Vector3] = []
	for i in sides:
		var d := Vector2.from_angle(turn + TAU * i / sides) * radius * rng.randf_range(0.85, 1.12)
		ring.append(Vector3(middle.x + d.x, middle.y + rng.randf_range(-0.12, 0.12) * height, middle.z + d.y))
	var peak := top + Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1)) * radius
	for i in sides:
		var j := (i + 1) % sides
		_face(builder, ring[i], ring[j], peak, middle)
		_face(builder, ring[i], bottom, ring[j], middle)


## A cone with a flat underside, for one tier of a conifer.
static func cone(builder: MeshBuilder, base: Vector3, radius: float, height: float, sides: int, turn: float, rng: RandomNumberGenerator) -> void:
	var ring: Array[Vector3] = []
	for i in sides:
		var d := Vector2.from_angle(turn + TAU * i / sides) * radius * rng.randf_range(0.88, 1.1)
		ring.append(base + Vector3(d.x, rng.randf_range(-0.15, 0.1), d.y))
	var peak := base + Vector3.UP * height
	var centre := base + Vector3.UP * height * 0.3
	for i in sides:
		var j := (i + 1) % sides
		_face(builder, ring[i], ring[j], peak, centre)
		_face(builder, ring[i], base, ring[j], centre)


## A triangle whose normal points away from `centre`.
static func _face(builder: MeshBuilder, a: Vector3, b: Vector3, c: Vector3, centre: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	if normal.dot((a + b + c) / 3.0 - centre) < 0.0:
		normal = -normal
	builder.add_triangle(a, b, c, normal, Vector2.ZERO, Vector2.ZERO)
