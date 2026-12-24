class_name RoomFloors
extends RefCounted
## What the floor of each room is made of, and its color. Each house has one color of
## boards, one of carpet and so on, picked by its place, so its rooms go together.
## houses/floors.png holds the pictures (tools/make_textures.gd) and
## houses/building_floor.gdshader lays them.

## In the order of the pictures. PLASTER is for ceilings.
enum Kind { BOARDS, TILES, SMALL_TILES, CARPET, CONCRETE, PLASTER }

## Room type -> what its floor can be. One is picked for the whole house. Rooms not
## listed get boards.
const OF := {
	"kitchen": [Kind.TILES, Kind.TILES, Kind.BOARDS],
	"laundry": [Kind.TILES],
	"foyer": [Kind.TILES, Kind.BOARDS],
	"entry": [Kind.TILES, Kind.BOARDS],
	"sunroom": [Kind.TILES, Kind.BOARDS],
	"bath": [Kind.SMALL_TILES], "ensuite": [Kind.SMALL_TILES], "half_bath": [Kind.SMALL_TILES],
	"main_bedroom": [Kind.CARPET, Kind.CARPET, Kind.BOARDS],
	"bedroom": [Kind.CARPET, Kind.CARPET, Kind.BOARDS],
	"closet": [Kind.CARPET, Kind.CARPET, Kind.BOARDS],
	"family": [Kind.BOARDS, Kind.CARPET],
	"meeting": [Kind.CARPET],
	"shop": [Kind.TILES], "classroom": [Kind.TILES],
	"garage": [Kind.CONCRETE], "stock": [Kind.CONCRETE], "storage": [Kind.CONCRETE, Kind.BOARDS],
}
const COLORS := {
	Kind.BOARDS: [Color("8a6545"), Color("7d5a3e"), Color("a17c54"), Color("6b4a33"), Color("94714f"), Color("7c6a58")],
	Kind.TILES: [Color("b3aa98"), Color("9c9a94"), Color("b08a6c"), Color("8d8f8c"), Color("a59c86")],
	Kind.SMALL_TILES: [Color("b9c4c4"), Color("a5b8bb"), Color("a9b8a4"), Color("c0bbb0")],
	Kind.CARPET: [Color("a08f78"), Color("7c8492"), Color("8d7f8e"), Color("7e8a74"), Color("8f7466"), Color("928c84")],
	Kind.CONCRETE: [Color("858481"), Color("7b7c7e")],
}


## The floor of a type of room in the building with this seed (WorldMap._place_seed()):
## { "kind", "color" }.
static func of(type: String, place_seed: int) -> Dictionary:
	var choices: Array = OF.get(type, [Kind.BOARDS])
	# Bedrooms are asked for one at a time, and must come out alike.
	var asked := "bedroom" if type in ["main_bedroom", "closet"] else type
	var kind: Kind = choices[posmod(hash([place_seed, "floor", asked]), choices.size())]
	return { "kind": kind, "color": color_of(kind, place_seed) }


static func color_of(kind: Kind, place_seed: int) -> Color:
	return COLORS[kind][posmod(hash([place_seed, "floor color", kind]), COLORS[kind].size())]


## Which way the boards and tiles of a building lie: along its longest wall, in radians.
static func direction_of(outline: PackedVector2Array) -> float:
	var longest := Vector2.RIGHT * 0.01
	for i in outline.size():
		var side := outline[i] - outline[i - 1]
		if side.length_squared() > longest.length_squared():
			longest = side
	return fposmod(longest.angle(), PI)
