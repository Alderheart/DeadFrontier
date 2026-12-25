class_name Shelter
## Roofs on posts with no walls: a flat one, as over a drive-through, a loading yard or a
## gas station, and one with four slopes, as over picnic tables. BuildingDetails has them
## near single buildings, as rings of four corners that make up a rectangle of any size.
##
## The posts are street objects (Grounds puts them there), so they stop people and stand on
## whatever ground is under each. The roof is drawn with the building that it was given to.

## World units. The posts reach a little into the roof.
const UNDER := 3.95
const FASCIA := 0.45
const POST_IN := 0.35
const POSTS_APART := 7.0
const EAVES := 0.5
const STEEP := 0.42
const WHITE := Color("d6d3c8")
const TAN := Color("a8987a")
## A post this close to a wall is left out, as the building holds that side up.
const AT_WALL := 0.7


## Where its posts stand. `corners` go round it.
static func posts_of(world: WorldMap, corners: PackedVector2Array) -> PackedVector2Array:
	var posts := PackedVector2Array()
	var middle := WorldMap._middle(corners)
	var inner := PackedVector2Array()
	for corner in corners:
		inner.append(corner + corner.direction_to(middle) * POST_IN * sqrt(2.0))
	for i in inner.size():
		var a := inner[i]
		var b := inner[(i + 1) % inner.size()]
		var count := maxi(ceili(a.distance_to(b) / POSTS_APART), 1)
		for n in count:
			var spot := a.lerp(b, float(n) / count)
			if world.building_at(spot, AT_WALL) < 0:
				posts.append(spot)
	return posts


## Adds its roof to a chunk's walls. `tag` is the building's.
static func draw(walls: MeshBuilder, corners: PackedVector2Array, sloped: bool, tag: Vector2) -> void:
	var out := corners[0].direction_to(corners[3])
	var parts := PartMaker.new(walls, corners[0], out, tag)
	var wide := (corners[1] - corners[0]).dot(parts.along)
	var deep := corners[0].distance_to(corners[3])
	if not sloped:
		parts.use(WallFinishes.Kind.STUCCO, WHITE)
		parts.box(Vector2(0.0, wide), Vector2(0.0, deep), Vector2(UNDER, UNDER + FASCIA))
		parts.use(WallFinishes.Kind.STUCCO, WHITE.darkened(0.35))
		var past := 0.04 * signf(wide)
		parts.box(Vector2(-past, wide + past), Vector2(-0.04, deep + 0.04), Vector2(UNDER + FASCIA - 0.1, UNDER + FASCIA + 0.02))
		return
	var past := EAVES * signf(wide)
	var t := Vector2(-past, wide + past)
	var s := Vector2(-EAVES, deep + EAVES)
	var half := minf(absf(t.y - t.x), s.y - s.x) / 2.0
	var top := UNDER + 0.2 + half * STEEP
	# The ridge runs along the longer side, and is a point on a square one.
	var ridge_t := Vector2(t.x + half * signf(wide), t.y - half * signf(wide))
	var ridge_s := Vector2(s.x + half, s.y - half)
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
		low.append(parts.place(t[corner.x], s[corner.y], UNDER + 0.2))
		high.append(parts.place(ridge_t[corner.x], ridge_s[corner.y], top))
	parts.use(WallFinishes.Kind.STUCCO, WHITE)
	parts.box(t, s, Vector2(UNDER, UNDER + 0.2))
	var inside := parts.place(wide / 2.0, deep / 2.0, UNDER + 0.25)
	for i in 4:
		var j := (i + 1) % 4
		parts.use(WallFinishes.Kind.STUCCO, TAN if i % 2 == 0 else TAN.darkened(0.06))
		if high[i].distance_to(high[j]) < 0.01:
			parts.face([low[i], low[j], high[j]] as Array[Vector3], inside)
		else:
			parts.face([low[i], low[j], high[j], high[i]] as Array[Vector3], inside)
