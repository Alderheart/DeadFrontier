class_name WallFinishes
extends RefCounted
## What the walls of each building are made of outside, and the paint inside. It depends
## on the kind of building and its place, never on the run. houses/walls.png holds the
## pictures (tools/make_textures.gd) and houses/building_walls.gdshader lays them.

## In the order of the pictures. PAINT is for the inside.
enum Kind { PAINT, SIDING, BRICK, STUCCO, BLOCKS }

## Kind of building (WorldMap.kind_of()) -> what it can be made of. More than once is
## more likely.
const OF := {
	"house": [Kind.SIDING, Kind.SIDING, Kind.SIDING, Kind.BRICK, Kind.BRICK, Kind.STUCCO],
	"flats": [Kind.BRICK, Kind.BRICK, Kind.BRICK, Kind.SIDING, Kind.STUCCO],
	"shop": [Kind.BRICK, Kind.BRICK, Kind.STUCCO, Kind.BLOCKS],
	"offices": [Kind.BRICK, Kind.BRICK, Kind.STUCCO],
	"school": [Kind.BRICK],
	"church": [Kind.BRICK, Kind.BRICK, Kind.SIDING],
	"depot": [Kind.BLOCKS, Kind.BLOCKS, Kind.BRICK],
	# Garages and sheds.
	"": [Kind.SIDING, Kind.SIDING, Kind.BRICK, Kind.BLOCKS],
}
const COLORS := {
	Kind.PAINT: [Color("c2b8a3"), Color("b9b5ab"), Color("a9b1a4"), Color("a7b0b6"), Color("c4b398"), Color("b8a9a0")],
	Kind.SIDING: [Color("d0cdc2"), Color("bfb294"), Color("93a2ab"), Color("94a08a"), Color("aaa59b"), Color("c4b27c"), Color("8a6f63")],
	Kind.BRICK: [Color("98563f"), Color("84493a"), Color("a56d4e"), Color("8f6a56")],
	Kind.STUCCO: [Color("c9bb9e"), Color("bdb3a3"), Color("c4a98a"), Color("aeb0ab")],
	Kind.BLOCKS: [Color("9b9a95"), Color("a8a294"), Color("8d9296")],
}


## The outside of a building: { "kind", "color" }.
static func outside_of(world: WorldMap, id: int) -> Dictionary:
	return outside(world.kind_of(id), world._place_seed(id))


static func outside(building: String, place_seed: int) -> Dictionary:
	var choices: Array = OF.get(building, OF.shop)
	var kind: Kind = choices[posmod(hash([place_seed, "walls"]), choices.size())]
	return { "kind": kind, "color": _color(kind, place_seed) }


static func paint_of(place_seed: int) -> Color:
	return _color(Kind.PAINT, place_seed)


static func _color(kind: Kind, place_seed: int) -> Color:
	return COLORS[kind][posmod(hash([place_seed, "wall color", kind]), COLORS[kind].size())]


## Gives the triangles added to `walls` since it had `from` corners their finish, where
## they face `out`.
static func finish(walls: MeshBuilder, from: int, out: Vector2, made: Dictionary) -> void:
	var facing := Vector3(out.x, 0.0, out.y)
	for i in range(from, walls.vertices.size()):
		if walls.normals[i].dot(facing) > 0.5:
			walls.colors[i] = made.color
			walls.uv2s[i].y = made.kind


## The way out of a building through one of its outer walls.
static func way_out(a: Vector2, b: Vector2, outline: PackedVector2Array) -> Vector2:
	var out := (b - a).orthogonal().normalized()
	return -out if Geometry2D.is_point_in_polygon((a + b) / 2.0 + out * 0.05, outline) else out
