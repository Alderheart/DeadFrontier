class_name Steeple
## A steeple on a building's roof, near its front: a square foot of what the walls are
## made of, a white belfry, a spire and a cross. BuildingDetails has it for single
## buildings, and it goes on a flat roof as well as on a ridge.

## Half of how wide each part is, and how high, in world units.
const FOOT := 1.5
const FOOT_HIGH := 1.5
const BELFRY := 1.12
const BELFRY_HIGH := 2.6
const LANTERN := 0.8
const LANTERN_HIGH := 1.1
const SPIRE_HIGH := 6.0
## How far the foot stands back from the front wall.
const BACK := 0.9
const RAIL := 0.42


## Adds it to the walls of a chunk, on the `roof` of its building.
static func draw(world: WorldMap, id: int, walls: MeshBuilder, roof: RoofMaker, finish: Dictionary) -> void:
	var color: Color = BuildingDetails.STEEPLES[world.shape_of(id).get("steeple", "none")].color
	var door := world.front_door(id)
	if color.a == 0.0 or not door.is_finite():
		return
	var on_wall := world.on_outline(id, door)
	var stand := roof.ridge_near(on_wall.at, on_wall.out, BACK + FOOT)
	var parts := PartMaker.new(walls, stand.at, on_wall.out, Vector2(world.floors_seen(id), id))
	var up: float = stand.height
	parts.use(finish.kind, finish.color)
	parts.ring(Vector2.ZERO, 4, Vector2.ONE * FOOT, Vector2(up - stand.sink, up + FOOT_HIGH))
	up += FOOT_HIGH
	parts.use(WallFinishes.Kind.PAINT, PartMaker.WHITE)
	up = _add_ledge(parts, 4, FOOT, up)
	_add_railing(parts, up)
	up = _add_tier(parts, BELFRY, BELFRY_HIGH, up)
	up = _add_tier(parts, LANTERN, LANTERN_HIGH, up)
	parts.use(WallFinishes.Kind.PAINT, color)
	parts.ring(Vector2.ZERO, 8, Vector2(LANTERN + 0.08, 0.05), Vector2(up, up + SPIRE_HIGH))
	up += SPIRE_HIGH - 0.1
	parts.use(WallFinishes.Kind.PAINT, PartMaker.WHITE)
	parts.box(Vector2(-0.05, 0.05), Vector2(-0.05, 0.05), Vector2(up, up + 1.2))
	parts.box(Vector2(-0.35, 0.35), Vector2(-0.05, 0.05), Vector2(up + 0.72, up + 0.82))


## A ledge that stands out in two steps. Returns the height of its top.
static func _add_ledge(parts: PartMaker, sides: int, radius: float, up: float) -> float:
	parts.ring(Vector2.ZERO, sides, Vector2.ONE * (radius + 0.08), Vector2(up, up + 0.12))
	parts.ring(Vector2.ZERO, sides, Vector2.ONE * (radius + 0.18), Vector2(up + 0.12, up + 0.26))
	return up + 0.26


static func _add_railing(parts: PartMaker, up: float) -> void:
	for turn in 4:
		var side := PartMaker.new(parts.builder, parts.at, parts.out.rotated(turn * PI / 2.0), parts.tag)
		side.use(WallFinishes.Kind.PAINT, PartMaker.WHITE)
		side.box(Vector2(-FOOT, FOOT), Vector2(FOOT, FOOT + 0.08), Vector2(up + RAIL - 0.08, up + RAIL))
		for i in 9:
			var t := lerpf(-FOOT + 0.05, FOOT - 0.05, i / 8.0)
			side.box(Vector2(t - 0.04, t + 0.04), Vector2(FOOT + 0.01, FOOT + 0.07), Vector2(up, up + RAIL - 0.08))
		side.box(Vector2(FOOT - 0.06, FOOT + 0.12), Vector2(FOOT - 0.06, FOOT + 0.12), Vector2(up, up + RAIL + 0.16))


## Eight sides, each with a dark pointed opening, and a ledge on top.
static func _add_tier(parts: PartMaker, radius: float, high: float, up: float) -> float:
	parts.use(WallFinishes.Kind.PAINT, PartMaker.WHITE)
	parts.ring(Vector2.ZERO, 8, Vector2.ONE * radius, Vector2(up, up + high))
	var wide := radius * tan(PI / 8.0) * 0.58
	for turn in 8:
		var side := PartMaker.new(parts.builder, parts.at, parts.out.rotated(turn * PI / 4.0), parts.tag)
		side.use(WallFinishes.Kind.PAINT, PartMaker.DARK)
		var opening: Array[Vector3] = []
		for corner: Vector2 in [Vector2(-1.0, 0.16), Vector2(1.0, 0.16), Vector2(1.0, 0.66), Vector2(0.55, 0.8), Vector2(0.0, 0.88), Vector2(-0.55, 0.8), Vector2(-1.0, 0.66)]:
			opening.append(side.place(corner.x * wide, radius + 0.012, up + corner.y * high))
		side.face(opening, side.place(0.0, 0.0, up + high / 2.0))
	parts.use(WallFinishes.Kind.PAINT, PartMaker.WHITE)
	return _add_ledge(parts, 8, radius, up + high)
