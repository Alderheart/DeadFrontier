class_name Foliage
extends RefCounted
## Ready-made pieces of tree crowns: flat cards with a picture of leaves on them, put
## together into clumps and boughs. TreeKit sets them at the ends of its branches. Each
## piece is made once and then only copied into place, which is quick enough for a phone
## to grow every tree on its own.

const PICTURE := preload("res://map/trees/foliage.png")
const SHEET := Vector2(256, 192)
## Where each spray is in the picture. tools/make_textures.gd draws them.
const PLACES := {
	"broad": [Rect2i(0, 0, 64, 64), Rect2i(64, 0, 64, 64), Rect2i(128, 0, 64, 64), Rect2i(192, 0, 64, 64)],
	"fine": [Rect2i(0, 64, 64, 64), Rect2i(64, 64, 64, 64), Rect2i(128, 64, 64, 64), Rect2i(192, 64, 64, 64)],
	"needles": [Rect2i(0, 128, 128, 64), Rect2i(128, 128, 128, 64)],
}
## How many different clumps there are of each kind of leaf.
const CLUMPS := 6
## How many cards a clump has.
const CARDS := 5
## How far a clump reaches from its middle, in world units.
const CLUMP_REACH := 1.25
## Boughs come in lengths this far apart, up to a whole picture's.
const BOUGH_STEP := 0.3

static var _made := {}


## A round clump of leaves, its cards facing outwards. Up is the way out of the crown.
static func clump(leaves: String, number: int) -> Array:
	var key := [leaves, number % CLUMPS]
	if _made.has(key):
		return _made[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var piece := [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]
	var half := 32.0 / PixelSize.PER_UNIT
	for i in CARDS:
		# Spread evenly round a ball, though none faces straight back into the crown.
		var up := lerpf(0.95, -0.45, (i + 0.5) / CARDS)
		var round_way := Vector2.from_angle(i * 2.4 + rng.randf_range(-0.4, 0.4)) * sqrt(1.0 - up * up)
		var out := Vector3(round_way.x, up, round_way.y)
		var right := out.cross(Vector3.UP if absf(up) < 0.9 else Vector3.RIGHT).normalized().rotated(out, rng.randf_range(-0.6, 0.6))
		var down := right.cross(out)
		var middle := out * rng.randf_range(0.1, 0.4) + Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.35, 0.35))
		_add_card(piece, middle - right * half - down * half, right * half * 2.0, down * half * 2.0, Rect2(PLACES[leaves][rng.randi() % 4]))
	# Lit like a ball that bulges out of the crown.
	for point: Vector3 in piece[0]:
		piece[1].append((point * 0.55 + Vector3.UP * 0.8).normalized())
	_made[key] = piece
	return piece


## A conifer's bough of about some length, growing along +X, its two halves hanging to
## either side like a roof.
static func bough(length: float, number: int) -> Array:
	var step := clampi(roundi(length / BOUGH_STEP), 1, floori(128.0 / PixelSize.PER_UNIT / BOUGH_STEP))
	var key := ["needles", step, number % 2]
	if _made.has(key):
		return _made[key]
	var place := Rect2(PLACES.needles[number % 2])
	var pixels := step * BOUGH_STEP * PixelSize.PER_UNIT
	var along := Vector3(step * BOUGH_STEP, 0, 0)
	var piece := [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]
	for side: int in [-1, 1]:
		var across := Vector3(0, -0.64, side * 0.768) * 32.0 / PixelSize.PER_UNIT
		# A short bough is the tip of a long one.
		var part := Rect2(place.end.x - pixels, place.get_center().y, pixels, side * 32.0)
		_add_card(piece, Vector3.ZERO, along, across, part)
		for i in 6:
			piece[1].append(Vector3(0.45, 0.75, side * 0.4).normalized())
	_made[key] = piece
	return piece


static func add(piece: Array, to: MeshBuilder, where: Transform3D) -> void:
	to.add_piece(piece[0], piece[1], piece[2], where)


## What a clump casts its shadow with: a plain ball of eight sides. A shadow drawn from
## the leaves themselves took as long as everything else in the woods together.
static func clump_shade() -> PackedVector3Array:
	if not _made.has("clump shade"):
		var points := PackedVector3Array()
		for up: int in [-1, 1]:
			for i in 4:
				points.append_array([Vector3(0, up * 0.75, 0), _corner(i), _corner(i + 1)])
		_made["clump shade"] = points
	return _made["clump shade"]


static func _corner(i: int) -> Vector3:
	return Vector3(1.05, 0, 0).rotated(Vector3.UP, i * PI / 2.0)


## The same for a bough: a kite, narrow at the trunk and the tip.
static func bough_shade(length: float) -> PackedVector3Array:
	var side := Vector3(length * 0.45, -0.25, minf(length * 0.35, 0.7))
	var other := side * Vector3(1, 1, -1)
	var tip := Vector3(length * 0.95, 0, 0)
	return PackedVector3Array([Vector3.ZERO, side, tip, Vector3.ZERO, tip, other])


static func _add_card(piece: Array, corner: Vector3, right: Vector3, down: Vector3, place: Rect2) -> void:
	var from := place.position / SHEET
	var to := (place.position + place.size) / SHEET
	piece[0].append_array([corner, corner + right, corner + right + down, corner, corner + right + down, corner + down])
	piece[2].append_array([from, Vector2(to.x, from.y), to, from, to, Vector2(from.x, to.y)])
