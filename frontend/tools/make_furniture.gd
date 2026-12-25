extends SceneTree
## Makes the furniture in res://map/houses/furniture.glb: dining tables and chairs,
## beds, nightstands, the parts couches are put together from, TV stands, desks,
## bookshelves, coffee tables, stools, what is in foyers, and what is in bathrooms
## and kitchens, pews, a lectern and a cross for churches, and shelves, counters, boxes,
## filing cabinets and plants for shops, offices and more. Run:
##   tools/godot.sh --script res://tools/make_furniture.gd
##   tools/godot.sh --import
##
## The .glb holds one flat-faced mesh per piece and opens in Blender. They all
## share one pixel-art texture, furniture.png. The game draws them a
## little bigger than made here (Furniture.SIZE).
##
## Each piece stands on the origin and faces -Z, away from the wall it stands
## at: people sit down, get out of bed and watch TV on that side. Cloth is
## painted pale, because the game tints it (see map/houses/furniture_rules.gd).
## So are kitchen cabinets and worktops. Whatever keeps its own colours, such as
## the books on a shelf, is a piece of its own at the same spot.
## A couch is CouchArm, CouchSeat, ..., CouchArm in a line along X. The end of
## each part is at x = 0 and it reaches towards +X. A pew is PewEnd, PewSeat, ...,
## PewEnd in the same way.

const Sculptor := preload("res://tools/model_sculptor.gd")
const PIXELS_PER_METER := PixelSize.PER_UNIT * Furniture.SIZE

# Pixel-art palettes, dark to light.
const WOOD := ["5d3f27", "755034", "8d6340", "a5784f", "b98c61"]
const METAL := ["2a2e33", "3c4248", "565e65", "7b848a"]
const CLOTH := ["8f8d88", "b0aea8", "cbc9c3", "e2e0da", "f2f0ea"]
const SHEET := ["b9b7ae", "d0cec5", "e4e2d9", "f1efe7"]
const SCREEN := ["07090d", "0c1016", "121922", "1b2632"]
const PLASTIC := ["101215", "1a1d21", "272b30"]
const SHADE := ["c2a874", "dcc592", "f0dfb4"]
const PAPER := ["8b2f2b", "b8493d", "cf6a55"]

const CERAMIC := ["a9b0b0", "c5cbca", "dde1df", "f0f2f0", "fafbfa"]
const WATER := ["5f8f9f", "7eaebb", "a3cad2"]
const MIRROR := ["6f8790", "8fa8b0", "b3c8cd", "dbe8ea"]
const TILE := ["6f9299", "88aab0", "a2c0c4", "bad3d5"]

const STEEL := ["6d757b", "8a9298", "a5adb2", "bfc6ca", "d6dbde"]
const STONE := ["bdbab2", "d2cfc8", "e2e0da", "eeece7", "f7f6f2"]
const BOOKS := ["8b2f2b", "2f4f73", "3f6b4a", "b58a3a", "5c3f66", "c9bda0", "2e3338", "a8562f", "4a7f80", "7a2f45"]
## The height each shelf of a bookcase stands at, and last its top.
const SHELVES := [0.1, 0.56, 1.0, 1.42, 1.86]
const SHELVES_LOW := [0.1, 0.52, 0.94]

const NONE := {}
const SEAT_WIDTH := 0.78
const COUCH_DEPTH := 0.95
const PEW_SEAT := 1.2

var _noise := FastNoiseLite.new()


func _init() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.25
	var s := Sculptor.new()
	s.pixels_per_meter = PIXELS_PER_METER
	s.atlas_width = 512
	s.see_through = true
	var names: Array[String] = []
	var starts: Array[int] = []
	var pieces := {
		"Table4": _table.bind(1.5, 1.0, false), "Table6": _table.bind(2.2, 1.1, false), "Table8": _table.bind(3.0, 1.2, true),
		"ChairSlats": _chair.bind(true), "ChairPanel": _chair.bind(false),
		"BedDouble": _bed.bind(1.8, true), "BedSingle": _bed.bind(1.15, false),
		"MattressDouble": _mattress.bind(1.8), "MattressSingle": _mattress.bind(1.15),
		"CoverDouble": _cover.bind(1.8), "CoverSingle": _cover.bind(1.15),
		"Nightstand": _nightstand.bind(true), "NightstandPlain": _nightstand.bind(false),
		"TvSmall": _tv.bind(1.6, 1.25), "TvBig": _tv.bind(2.3, 1.7),
		"Toilet": _toilet, "SinkPedestal": _sink_pedestal, "SinkCabinet": _sink_cabinet, "Shower": _shower,
		"Desk": _desk, "Computer": _computer, "OfficeChair": _office_chair,
		"Bookshelf": _bookshelf.bind(1.0, SHELVES), "BooksA": _books.bind(1.0, SHELVES, 1), "BooksB": _books.bind(1.0, SHELVES, 2),
		"BookshelfLow": _bookshelf.bind(1.2, SHELVES_LOW), "BooksLow": _books.bind(1.2, SHELVES_LOW, 3),
		"CounterDoors": _counter.bind(0.7, 2, 0), "CounterDrawers": _counter.bind(0.7, 1, 3), "CounterCorner": _counter.bind(0.66, 0, 0),
		"Worktop": _worktop.bind(Vector2(0.7, 0.66), false), "WorktopSink": _worktop.bind(Vector2(0.7, 0.66), true), "WorktopCorner": _worktop.bind(Vector2(0.66, 0.66), false),
		"KitchenTap": _kitchen_tap, "Stove": _stove, "Hood": _hood, "Fridge": _fridge, "WallCabinet": _wall_cabinet, "Microwave": _microwave,
		"IslandLong": _island.bind(2.1), "IslandShort": _island.bind(1.4), "Stool": _stool,
		"IslandTopLong": _worktop.bind(Vector2(2.2, 0.98), false), "IslandTopShort": _worktop.bind(Vector2(1.5, 0.98), false),
	}
	pieces.merge({
		"TableRound": _round_table, "CoffeeTable": _coffee_table, "CoffeeTableThings": _coffee_table_things,
		"FloorLamp": _floor_lamp, "LampTable": _lamp_table, "TableLamp": _table_lamp.bind(false), "TableLampFoot": _table_lamp.bind(true),
		"VaseFloor": _vase.bind(0.0, 1.0), "VaseBranches": _branches, "VaseTable": _vase.bind(0.8, 0.42), "VaseFlowers": _flowers.bind(0.8),
		"StoolWood": _low_stool, "StoolLegs": _padded_stool.bind(false), "StoolPad": _padded_stool.bind(true),
		"BenchLong": _bench.bind(1.15), "BenchPadLong": _bench_pad.bind(1.15), "BenchShort": _bench.bind(0.85), "BenchPadShort": _bench_pad.bind(0.85),
		"ShoeRackLong": _shoe_rack.bind(0.95), "ShoesLong": _shoes.bind(0.95, 1), "ShoeRackShort": _shoe_rack.bind(0.65), "ShoesShort": _shoes.bind(0.65, 2),
		"ShoeRackNarrow": _shoe_rack.bind(0.42), "ShoesNarrow": _shoes.bind(0.42, 5), "BenchNarrow": _bench.bind(0.6), "BenchPadNarrow": _bench_pad.bind(0.6),
		"PewEnd": _pew_end, "PewSeat": _pew_seat, "PewCushion": _pew_cushion, "PewBooks": _pew_books,
		"StoreShelf": _store_shelf, "GoodsA": _goods.bind(1), "GoodsB": _goods.bind(2), "GoodsC": _goods.bind(7),
		"SalesCounter": _sales_counter, "Register": _register,
		"BoxesBig": _boxes.bind(true), "BoxesSmall": _boxes.bind(false),
		"FilingCabinet": _filing_cabinet, "PlantPot": _plant_pot, "PlantLeaves": _plant_leaves,
		"Lectern": _lectern, "LecternThings": _lectern_things, "Cross": _cross,
	})
	for style in 3:
		pieces["CouchArm%d" % style] = _couch_arm.bind(style)
		pieces["CouchSeat%d" % style] = _couch_seat.bind(style)
		pieces["CouchCorner%d" % style] = _couch_corner.bind(style)
	for piece: String in pieces:
		names.append(piece)
		starts.append(s.mark())
		pieces[piece].call(s)
	var made := s.finish_apart(hash("furniture"), starts)
	_save(names, made.meshes, made.image)
	quit()


# --- Painting ---

## Picks a colour from a palette: 0 is darkest and 1 lightest, plus some grain.
func _shade(palette: Array, light: float, noise: float, grain := 0.3) -> Color:
	var v := light + (noise - 0.5) * grain
	return Color(palette[clampi(int(v * palette.size()), 0, palette.size() - 1)])


func _blotch(p: Vector3, scale: float, seed_value: float) -> float:
	return clampf(_noise.get_noise_3dv(p * scale + Vector3.ONE * seed_value * 31.0) * 0.5 + 0.5, 0.0, 1.0)


func _plain(palette: Array, light := 0.55, grain := 0.3) -> Callable:
	return func(_p: Vector3, n: Vector3, noise: float) -> Color: return _shade(palette, light + n.y * 0.2, noise, grain)


## Wood with its grain along one axis, and a dark seam between boards.
func _wood(along: int, light := 0.5, board := 0.0) -> Callable:
	return func(p: Vector3, n: Vector3, noise: float) -> Color:
		var stretched := p * 14.0
		stretched[along] *= 0.12
		var across := 2 if along == 0 else 0
		if board > 0.0 and n.y > 0.5 and fposmod(p[across] + 0.013, board) < 0.025:
			return Color(WOOD[0])
		var grain := _noise.get_noise_3dv(stretched * 2.0) * 0.5
		return _shade(WOOD, light + n.y * 0.16 + grain * 0.5, noise, 0.12)


## Cloth with soft creases, darker towards the floor.
func _cloth(light := 0.62, palette: Array = CLOTH) -> Callable:
	return func(p: Vector3, n: Vector3, noise: float) -> Color:
		return _shade(palette, light + n.y * 0.16 + (_blotch(p, 9.0, 2.0) - 0.5) * 0.35, noise, 0.16)


# --- Shapes ---

## A block with its upright corners cut off and its top drawn in, so it never
## looks like a plain box. `lean` moves the top. It has no underside unless `bottom` is true.
func _block(s: Sculptor, low: Vector3, high: Vector3, cut: float, drawn_in: float, paint: Callable, lean := Vector3.ZERO, bottom := false) -> void:
	var bevel := minf(drawn_in, (high.y - low.y) * 0.45)
	var rings := [[_outline(low, high, low.y, cut, 0.0), NONE]]
	# Without a bevel this would be the same as the top, which then could not tell up from down.
	if bevel > 0.0:
		rings.append([_moved(_outline(low, high, high.y - bevel, cut, 0.0), lean * (1.0 - bevel / (high.y - low.y))), NONE])
	rings.append([_moved(_outline(low, high, high.y, cut, drawn_in), lean), NONE])
	s.loft(rings, paint, bottom)


static func _outline(low: Vector3, high: Vector3, y: float, cut: float, less: float) -> PackedVector3Array:
	var a := Vector2(low.x + less, low.z + less)
	var b := Vector2(high.x - less, high.z - less)
	return PackedVector3Array([
		Vector3(b.x - cut, y, a.y), Vector3(b.x, y, a.y + cut), Vector3(b.x, y, b.y - cut), Vector3(b.x - cut, y, b.y),
		Vector3(a.x + cut, y, b.y), Vector3(a.x, y, b.y - cut), Vector3(a.x, y, a.y + cut), Vector3(a.x + cut, y, a.y)])


static func _moved(ring: PackedVector3Array, by: Vector3) -> PackedVector3Array:
	for i in ring.size():
		ring[i] += by
	return ring


## A four-sided leg from the floor (or `foot`) up to `top`, thinner at the foot.
func _leg(s: Sculptor, foot: Vector3, top: Vector3, thick: float, paint: Callable, taper := 0.6) -> void:
	var rings := []
	for end: Array in [[foot, thick * taper / 2.0], [top, thick / 2.0]]:
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(0, -1.25), Vector2(1.25, 0), Vector2(0, 1.25), Vector2(-1.25, 0)]:
			ring.append(end[0] + Vector3(corner.x, 0, corner.y).rotated(Vector3.UP, PI / 4.0) * end[1])
		rings.append([ring, NONE])
	s.loft(rings, paint, false, true)


# --- Dining room ---

func _table(s: Sculptor, length: float, width: float, trestle: bool) -> void:
	var x := length / 2.0
	var z := width / 2.0
	_block(s, Vector3(-x, 0.72, -z), Vector3(x, 0.8, z), 0.1, 0.02, _wood(0, 0.55, 0.22))
	_block(s, Vector3(-x + 0.14, 0.62, -z + 0.14), Vector3(x - 0.14, 0.72, z - 0.14), 0.04, 0.0, _wood(0, 0.3))
	if trestle:
		for side: float in [-1.0, 1.0]:
			var at := side * (x - 0.5)
			_leg(s, Vector3(at, 0, -0.34), Vector3(at, 0.66, -0.12), 0.15, _wood(1, 0.4), 0.8)
			_leg(s, Vector3(at, 0, 0.34), Vector3(at, 0.66, 0.12), 0.15, _wood(1, 0.4), 0.8)
		_block(s, Vector3(-x + 0.5, 0.26, -0.05), Vector3(x - 0.5, 0.36, 0.05), 0.02, 0.01, _wood(0, 0.35))
		return
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_leg(s, Vector3(corner.x * (x - 0.12), 0, corner.y * (z - 0.12)), Vector3(corner.x * (x - 0.16), 0.7, corner.y * (z - 0.16)), 0.13, _wood(1, 0.42))


func _chair(s: Sculptor, slats: bool) -> void:
	var wood := _wood(1, 0.45)
	_block(s, Vector3(-0.23, 0.43, -0.23), Vector3(0.23, 0.5, 0.22), 0.06, 0.02, _cloth(0.55, CLOTH) if not slats else _wood(2, 0.55))
	for side: float in [-1.0, 1.0]:
		_leg(s, Vector3(side * 0.21, 0, -0.21), Vector3(side * 0.18, 0.44, -0.18), 0.06, wood)
		_leg(s, Vector3(side * 0.2, 0, 0.25), Vector3(side * 0.19, 0.46, 0.18), 0.06, wood)
		_leg(s, Vector3(side * 0.19, 0.46, 0.18), Vector3(side * 0.2, 1.02, 0.28), 0.06, wood, 1.0)
	if slats:
		_block(s, Vector3(-0.2, 0.9, 0.235), Vector3(0.2, 1.03, 0.285), 0.015, 0.015, _wood(0, 0.55), Vector3(0, 0, 0.015))
		for x: float in [-0.1, 0.0, 0.1]:
			_leg(s, Vector3(x, 0.5, 0.19), Vector3(x, 0.92, 0.255), 0.035, wood, 1.0)
	else:
		_block(s, Vector3(-0.2, 0.6, 0.2), Vector3(0.2, 1.05, 0.25), 0.02, 0.04, _wood(1, 0.55), Vector3(0, 0, 0.055))


# --- Bedroom ---

## A bed with its head at the back, at z = 1.1, and its foot at z = -1.1.
func _bed(s: Sculptor, width: float, panel: bool) -> void:
	var x := width / 2.0
	_block(s, Vector3(-x - 0.04, 0.12, -1.1), Vector3(x + 0.04, 0.34, 1.06), 0.05, 0.02, _wood(0, 0.4))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1)]:
		_leg(s, Vector3(corner.x * (x - 0.06), 0, corner.y * 1.0), Vector3(corner.x * (x - 0.06), 0.2, corner.y * 1.0), 0.12, _wood(1, 0.3))
	# The headboard, cut to an angular crown.
	var boards := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if absf(n.z) > 0.8 and (fposmod(p.x + 0.013, 0.3) < 0.026 or (panel and absf(p.y - 0.62) < 0.014)):
			return Color(WOOD[0])
		return _wood(1, 0.5).call(p, n, noise)
	var crown := PackedVector2Array([Vector2(x + 0.05, 0.0), Vector2(x + 0.05, 0.86), Vector2(x - 0.2, 1.08), Vector2(-x + 0.2, 1.08), Vector2(-x - 0.05, 0.86), Vector2(-x - 0.05, 0.0)])
	var front := PackedVector3Array()
	var back := PackedVector3Array()
	for p in crown:
		front.append(Vector3(p.x, p.y, 1.0))
		back.append(Vector3(p.x, p.y, 1.1))
	s.loft([[front, NONE], [back, NONE]], boards)


## The mattress and pillows, a part of their own so the wood's colour stays off them.
func _mattress(s: Sculptor, width: float) -> void:
	var x := width / 2.0
	_block(s, Vector3(-x, 0.32, -1.06), Vector3(x, 0.56, 1.0), 0.09, 0.05, _cloth(0.6, SHEET))
	var pillows: Array = [-x / 2.0, x / 2.0] if width > 1.4 else [0.0]
	for at: float in pillows:
		var half := minf(x - 0.08, 0.36)
		_block(s, Vector3(at - half, 0.54, 0.5), Vector3(at + half, 0.7, 0.93), 0.1, 0.08, _cloth(0.75, SHEET), Vector3(0, 0, 0.03))


## The blanket, a part of its own so it can have any colour.
func _cover(s: Sculptor, width: float) -> void:
	var x := width / 2.0 + 0.03
	var quilt := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y > 0.7 and p.z > 0.2:
			return _shade(CLOTH, 0.95, noise, 0.1) # folded back
		var seam := absf(fposmod(p.x + p.z, 0.34) - 0.17) < 0.014 or absf(fposmod(p.x - p.z, 0.34) - 0.17) < 0.014
		if n.y > 0.7 and seam:
			return _shade(CLOTH, 0.32, noise, 0.1)
		return _cloth(0.6).call(p, n, noise)
	_block(s, Vector3(-x, 0.26, -1.12), Vector3(x, 0.61, 0.38), 0.1, 0.07, quilt)


func _nightstand(s: Sculptor, lamp: bool) -> void:
	var drawers := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.8:
			for y: float in [0.24, 0.42]:
				if absf(p.x) < 0.045 and absf(p.y - y) < 0.016:
					return Color(METAL[3])
			if absf(p.y - 0.33) < 0.013 or absf(p.x) > 0.205 or p.y < 0.155 or p.y > 0.5:
				return Color(WOOD[0])
		return _wood(0, 0.45).call(p, n, noise)
	_block(s, Vector3(-0.25, 0.12, -0.21), Vector3(0.25, 0.53, 0.21), 0.03, 0.0, drawers)
	_block(s, Vector3(-0.28, 0.53, -0.24), Vector3(0.28, 0.57, 0.23), 0.04, 0.01, _wood(0, 0.6))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_leg(s, Vector3(corner.x * 0.21, 0, corner.y * 0.17), Vector3(corner.x * 0.19, 0.14, corner.y * 0.15), 0.06, _wood(1, 0.3))
	if not lamp:
		_block(s, Vector3(-0.17, 0.57, -0.1), Vector3(0.07, 0.62, 0.08), 0.01, 0.0, _plain(PAPER, 0.4))
		_block(s, Vector3(-0.15, 0.62, -0.09), Vector3(0.05, 0.66, 0.07), 0.01, 0.0, _plain(METAL, 0.8))
		return
	var foot := _plain(METAL, 0.6)
	s.loft([[Sculptor.octagon(0.57, 0.09, 0.09, 0.09), NONE], [Sculptor.octagon(0.63, 0.05, 0.05, 0.05), NONE], [Sculptor.octagon(0.8, 0.025, 0.025, 0.025), NONE]], foot, false)
	s.loft([[Sculptor.octagon(0.76, 0.16, 0.16, 0.16), NONE], [Sculptor.octagon(0.98, 0.1, 0.1, 0.1), NONE]], _plain(SHADE, 0.6))


# --- Living room ---

## Every couch style has its own arms and backs: square, flared, and low with
## wooden arms.
func _couch_arm(s: Sculptor, style: int) -> void:
	var z := COUCH_DEPTH / 2.0
	match style:
		0:
			_block(s, Vector3(0.0, 0.08, -z), Vector3(0.2, 0.64, z), 0.05, 0.05, _cloth(0.58))
		1:
			_block(s, Vector3(0.02, 0.08, -z + 0.03), Vector3(0.2, 0.7, z), 0.06, 0.07, _cloth(0.58), Vector3(-0.07, 0, 0))
		2:
			for at: float in [-z + 0.1, z - 0.12]:
				_leg(s, Vector3(0.1, 0, at), Vector3(0.1, 0.56, at), 0.09, _dark_wood(), 0.8)
			_block(s, Vector3(0.02, 0.54, -z), Vector3(0.18, 0.6, z - 0.04), 0.04, 0.01, _dark_wood())
			return
	for at: float in [-z + 0.09, z - 0.09]:
		_leg(s, Vector3(0.1, 0, at), Vector3(0.1, 0.1, at), 0.08, _dark_wood())


## Dark enough to pass for wood under any tint.
func _dark_wood() -> Callable:
	return _plain(["2c211a", "3a2c22", "4a392c"], 0.45)


func _couch_seat(s: Sculptor, style: int) -> void:
	var z := COUCH_DEPTH / 2.0
	var w := SEAT_WIDTH
	var low := 0.08 if style < 2 else 0.2
	_block(s, Vector3(0, low, -z + 0.04), Vector3(w, 0.3, z), 0.0, 0.0, _cloth(0.42))
	_block(s, Vector3(0.01, 0.29, -z), Vector3(w - 0.01, 0.48, z - 0.22), 0.05, 0.05, _cloth(0.68))
	_couch_back(s, 0.01, w - 0.01, style)


func _couch_back(s: Sculptor, from: float, to: float, style: int) -> void:
	var z := COUCH_DEPTH / 2.0
	var top: float = [0.9, 0.98, 0.8][style]
	_block(s, Vector3(from, 0.28, z - 0.16), Vector3(to, top - 0.06, z), 0.02, 0.03, _cloth(0.45))
	var buttons := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if style == 1 and n.z < -0.6:
			var across := (p.x - from) / (to - from) * 3.0
			if absf(across - roundf(across)) * (to - from) / 3.0 < 0.018 and across > 0.5 and across < 2.5 and absf(fposmod(p.y, 0.16) - 0.08) < 0.02:
				return Color(CLOTH[0])
		return _cloth(0.64).call(p, n, noise)
	_block(s, Vector3(from + 0.01, 0.44, z - 0.34), Vector3(to - 0.01, top, z - 0.12), 0.05, 0.07, buttons, Vector3(0, 0, 0.05))


## Where a couch turns: a square seat with a back on two sides. The next seats
## go on from its front, towards -Z.
func _couch_corner(s: Sculptor, style: int) -> void:
	var z := COUCH_DEPTH / 2.0
	var w := COUCH_DEPTH
	var top: float = [0.9, 0.98, 0.8][style]
	_block(s, Vector3(0, 0.08, -z), Vector3(w, 0.3, z), 0.0, 0.0, _cloth(0.42))
	_block(s, Vector3(0.01, 0.29, -z + 0.01), Vector3(w - 0.22, 0.48, z - 0.22), 0.04, 0.05, _cloth(0.68))
	_couch_back(s, 0.01, w - 0.02, style)
	_block(s, Vector3(w - 0.16, 0.28, -z), Vector3(w, top - 0.06, z - 0.02), 0.02, 0.03, _cloth(0.45))
	_block(s, Vector3(w - 0.34, 0.44, -z + 0.02), Vector3(w - 0.12, top, z - 0.3), 0.05, 0.07, _cloth(0.64), Vector3(0.05, 0, 0))


## A low cabinet with a flat TV on it.
func _tv(s: Sculptor, width: float, screen: float) -> void:
	var x := width / 2.0
	var cabinet := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.8:
			var third := absf(p.x) < width / 6.0
			if absf(absf(p.x) - width / 6.0) < 0.014 or p.y < 0.13 or p.y > 0.47:
				return Color(WOOD[0])
			if third:
				# An open shelf with a player on it, its light still on.
				if p.y > 0.17 and p.y < 0.25 and absf(p.x) < 0.17:
					return Color("3ddc84") if absf(p.x - 0.12) < 0.013 and absf(p.y - 0.21) < 0.013 else _shade(PLASTIC, 0.7, noise)
				return Color(PLASTIC[0])
			if absf(absf(p.x) - width / 6.0 - 0.07) < 0.014 and absf(p.y - 0.3) < 0.05:
				return Color(METAL[3])
		return _wood(0, 0.42).call(p, n, noise)
	_block(s, Vector3(-x, 0.1, -0.21), Vector3(x, 0.5, 0.21), 0.04, 0.02, cabinet)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_leg(s, Vector3(corner.x * (x - 0.1), 0, corner.y * 0.15), Vector3(corner.x * (x - 0.13), 0.12, corner.y * 0.13), 0.07, _wood(1, 0.3))
	_block(s, Vector3(-0.2, 0.5, -0.1), Vector3(0.2, 0.53, 0.1), 0.06, 0.01, _plain(PLASTIC, 0.6))
	_block(s, Vector3(-0.05, 0.52, 0.0), Vector3(0.05, 0.62, 0.05), 0.01, 0.0, _plain(PLASTIC, 0.6))
	var half := screen / 2.0
	var high := screen * 0.57
	var glass := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z > -0.8:
			return _shade(PLASTIC, 0.5, noise)
		if absf(p.x) > half - 0.035 or p.y < 0.6 + 0.035 or p.y > 0.6 + high - 0.035:
			return Color(PLASTIC[2])
		# A slanting glint, as pixel-art glass has.
		var glint := fposmod(p.x * 0.8 + p.y, 0.9)
		return _shade(SCREEN, 0.85 if glint < 0.09 or (glint > 0.14 and glint < 0.17) else 0.35, noise, 0.15)
	_block(s, Vector3(-half, 0.6, -0.03), Vector3(half, 0.6 + high, 0.05), 0.015, 0.015, glass)


# --- Bathroom ---

## An eight-sided ring around (0, y, middle), for bowls and basins.
static func _ring(y: float, half_width: float, half_depth: float, middle: float) -> PackedVector3Array:
	return _moved(Sculptor.octagon(y, half_width, half_depth, half_depth), Vector3(0, 0, middle))


func _toilet(s: Sculptor) -> void:
	var white := _plain(CERAMIC, 0.62, 0.16)
	var bowl := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y > 0.9:
			var off := Vector2(p.x / 0.13, (p.z + 0.1) / 0.17).abs()
			var far := maxf(maxf(off.x, off.y), (off.x + off.y) * 0.72)
			if far < 0.72:
				return _shade(WATER, 0.5, noise)
			if far < 1.0:
				return _shade(CERAMIC, 0.25, noise, 0.1)
		return white.call(p, n, noise)
	s.loft([[_ring(0.0, 0.13, 0.2, 0.02), NONE], [_ring(0.16, 0.11, 0.17, 0.0), NONE], [_ring(0.36, 0.2, 0.27, -0.08), NONE], [_ring(0.42, 0.21, 0.28, -0.08), NONE], [_ring(0.45, 0.19, 0.26, -0.08), NONE]], bowl, false)
	_block(s, Vector3(-0.23, 0.38, 0.15), Vector3(0.23, 0.78, 0.36), 0.05, 0.0, white)
	_block(s, Vector3(-0.25, 0.78, 0.13), Vector3(0.25, 0.84, 0.37), 0.05, 0.02, _plain(CERAMIC, 0.75, 0.16))
	_block(s, Vector3(-0.19, 0.68, 0.11), Vector3(-0.09, 0.71, 0.15), 0.01, 0.0, _plain(METAL, 0.8))
	# The lid, leaning on the tank.
	_block(s, Vector3(-0.19, 0.45, 0.08), Vector3(0.19, 0.86, 0.12), 0.01, 0.05, _plain(CERAMIC, 0.5, 0.16), Vector3(0, 0, 0.02))


func _basin(half: Vector2, middle: float) -> Callable:
	return func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y > 0.9:
			var off := Vector2(p.x / half.x, (p.z - middle) / half.y).abs()
			var far := maxf(maxf(off.x, off.y), (off.x + off.y) * 0.72)
			if absf(p.x) < 0.02 and absf(p.z - middle) < 0.02:
				return Color(METAL[0])
			if far < 1.0:
				return _shade(CERAMIC, 0.12 if p.z > middle + half.y * 0.45 or far > 0.85 else 0.36, noise, 0.1)
		return _shade(CERAMIC, 0.62 + n.y * 0.2, noise, 0.16)


## The tap over a basin and the mirror on the wall behind it.
func _tap_and_mirror(s: Sculptor, back: float, height: float, wide: float) -> void:
	var steel := _plain(METAL, 0.75)
	_leg(s, Vector3(0, height, back - 0.07), Vector3(0, height + 0.17, back - 0.07), 0.05, steel, 1.0)
	_block(s, Vector3(-0.022, height + 0.13, back - 0.2), Vector3(0.022, height + 0.17, back - 0.06), 0.008, 0.0, steel)
	var x := wide / 2.0
	var glass := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z > -0.8 or absf(p.x) > x - 0.035 or p.y < 1.185 or p.y > 1.765:
			return _shade(METAL, 0.8, noise)
		var glint := fposmod(p.x + p.y, 0.55)
		return _shade(MIRROR, 0.95 if glint < 0.07 or (glint > 0.11 and glint < 0.14) else 0.45, noise, 0.12)
	# Only a front, so it does not hide the sink when the wall behind it is cut away.
	var z := back - 0.02
	s.face(PackedVector3Array([Vector3(-x, 1.15, z), Vector3(x, 1.15, z), Vector3(x, 1.8, z), Vector3(-x, 1.8, z)]), Vector3(0, 1.5, back), glass)


func _sink_pedestal(s: Sculptor) -> void:
	var white := _plain(CERAMIC, 0.55, 0.16)
	s.loft([[_ring(0.0, 0.14, 0.12, 0.08), NONE], [_ring(0.1, 0.09, 0.08, 0.08), NONE], [_ring(0.7, 0.1, 0.09, 0.08), NONE]], white, false)
	_block(s, Vector3(-0.2, 0.68, -0.13), Vector3(0.2, 0.78, 0.2), 0.08, 0.0, white)
	_block(s, Vector3(-0.29, 0.76, -0.22), Vector3(0.29, 0.88, 0.23), 0.09, 0.02, _basin(Vector2(0.21, 0.14), -0.04))
	_tap_and_mirror(s, 0.23, 0.88, 0.5)


func _sink_cabinet(s: Sculptor) -> void:
	var doors := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.8:
			if absf(p.x) < 0.013 or absf(p.x) > 0.4 or p.y < 0.14 or p.y > 0.72:
				return Color(WOOD[0])
			if absf(absf(p.x) - 0.06) < 0.014 and absf(p.y - 0.5) < 0.05:
				return Color(METAL[3])
		return _wood(1, 0.5).call(p, n, noise)
	_block(s, Vector3(-0.43, 0.08, -0.22), Vector3(0.43, 0.77, 0.25), 0.03, 0.0, doors)
	_block(s, Vector3(-0.46, 0.77, -0.25), Vector3(0.46, 0.85, 0.26), 0.05, 0.015, _basin(Vector2(0.26, 0.15), -0.04))
	_tap_and_mirror(s, 0.26, 0.85, 0.8)


## A tray with glass on three sides, open at the front, and a tiled back.
func _shower(s: Sculptor) -> void:
	const HALF := 0.49
	const TOP := 1.95
	var steel := _plain(METAL, 0.7)
	var tray := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y > 0.9:
			if maxf(absf(p.x), absf(p.z)) < 0.045:
				return Color(METAL[0]) if fposmod(p.x, 0.05) < 0.025 else Color(METAL[2])
			if maxf(absf(p.x), absf(p.z)) < HALF - 0.09:
				return _shade(TILE, 0.7, noise, 0.15)
		return _shade(CERAMIC, 0.6 + n.y * 0.2, noise, 0.16)
	_block(s, Vector3(-HALF, 0.0, -HALF), Vector3(HALF, 0.12, HALF), 0.05, 0.02, tray)
	var tiles := func(p: Vector3, _n: Vector3, noise: float) -> Color:
		var row := floori(p.y / 0.15)
		if fposmod(p.y, 0.15) < 0.024 or fposmod(p.x + (0.15 if row % 2 else 0.0), 0.3) < 0.024:
			return Color(CERAMIC[3])
		return _shade(TILE, 0.55 + 0.12 * sin(row * 5.0 + floorf(p.x / 0.3) * 3.0), noise, 0.2)
	_block(s, Vector3(-HALF, 0.1, HALF - 0.05), Vector3(HALF, TOP, HALF), 0.01, 0.0, tiles)
	# Glass is mostly holes, with every fourth pixel and a few streaks left in.
	var glass := func(p: Vector3, n: Vector3, noise: float) -> Color:
		var along := p.x if absf(n.z) > 0.8 else p.z
		var x := floori(along * PIXELS_PER_METER)
		var y := floori(p.y * PIXELS_PER_METER)
		if posmod(x + y, 26) < 3:
			return _shade(MIRROR, 0.95, noise, 0.1)
		return _shade(MIRROR, 0.7, noise, 0.1) if posmod(x, 2) == 0 and posmod(y, 2) == 0 else Color.TRANSPARENT
	for side: float in [-1.0, 1.0]:
		var x := side * (HALF - 0.02)
		_block(s, Vector3(x - 0.01, 0.1, -HALF + 0.03), Vector3(x + 0.01, TOP - 0.03, HALF - 0.05), 0.0, 0.0, glass)
		_leg(s, Vector3(x, 0.1, -HALF + 0.03), Vector3(x, TOP, -HALF + 0.03), 0.05, steel, 1.0)
		_block(s, Vector3(x - 0.02, TOP - 0.04, -HALF + 0.02), Vector3(x + 0.02, TOP, HALF - 0.05), 0.0, 0.0, steel)
	_block(s, Vector3(-HALF + 0.02, TOP - 0.04, -HALF + 0.01), Vector3(HALF - 0.02, TOP, -HALF + 0.05), 0.0, 0.0, steel)
	# The pipe, the head and the handle.
	_leg(s, Vector3(0, 0.95, HALF - 0.08), Vector3(0, 1.8, HALF - 0.08), 0.04, steel, 1.0)
	_block(s, Vector3(-0.02, 1.77, HALF - 0.3), Vector3(0.02, 1.81, HALF - 0.06), 0.005, 0.0, steel)
	s.loft([[_ring(1.7, 0.1, 0.1, HALF - 0.3), NONE], [_ring(1.78, 0.04, 0.04, HALF - 0.3), NONE]], steel)
	_block(s, Vector3(-0.07, 0.95, HALF - 0.12), Vector3(0.07, 1.01, HALF - 0.05), 0.02, 0.01, _plain(METAL, 0.95))


# --- Home office ---

## A box with plain corners, for things too small for more.
func _box(s: Sculptor, low: Vector3, high: Vector3, paint: Callable, lean := Vector3.ZERO, bottom := false) -> void:
	var rings := []
	for y: float in [low.y, high.y]:
		var ring := PackedVector3Array([Vector3(high.x, y, low.z), Vector3(high.x, y, high.z), Vector3(low.x, y, high.z), Vector3(low.x, y, low.z)])
		rings.append([_moved(ring, lean) if y == high.y else ring, NONE])
	s.loft(rings, paint, bottom)


func _desk(s: Sculptor) -> void:
	var drawers := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.8:
			for y: float in [0.2, 0.4, 0.59]:
				if absf(p.x - 0.5) < 0.06 and absf(p.y - y) < 0.016:
					return Color(METAL[3])
			if absf(p.y - 0.3) < 0.013 or absf(p.y - 0.5) < 0.013 or absf(p.x - 0.5) > 0.175 or p.y < 0.07:
				return Color(WOOD[0])
		return _wood(0, 0.42).call(p, n, noise)
	_block(s, Vector3(-0.75, 0.7, -0.35), Vector3(0.75, 0.77, 0.35), 0.05, 0.015, _wood(0, 0.58, 0.24))
	_block(s, Vector3(0.3, 0.03, -0.29), Vector3(0.7, 0.7, 0.3), 0.02, 0.0, drawers)
	_block(s, Vector3(-0.7, 0.0, -0.29), Vector3(-0.64, 0.7, 0.3), 0.01, 0.0, _wood(1, 0.42))
	# A panel at the back, seen when the desk looks out into the room.
	_box(s, Vector3(-0.64, 0.25, 0.24), Vector3(0.3, 0.7, 0.28), _wood(0, 0.36))


## What stands on the desk: a screen, a keyboard, a mouse, papers and the computer.
func _computer(s: Sculptor) -> void:
	const TOP := 0.77
	var dark := _plain(PLASTIC, 0.6)
	_block(s, Vector3(-0.15, TOP, 0.06), Vector3(0.15, TOP + 0.02, 0.26), 0.04, 0.005, dark)
	_box(s, Vector3(-0.03, TOP + 0.02, 0.17), Vector3(0.03, TOP + 0.16, 0.21), dark)
	var screen := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z > -0.8 or absf(p.x) > 0.305 or p.y < TOP + 0.135 or p.y > TOP + 0.475:
			return _shade(PLASTIC, 0.6, noise)
		# Still on: a window with lines of text on a blue screen.
		var at := Vector2(p.x + 0.08, p.y - TOP - 0.31)
		if absf(at.x) < 0.17 and absf(at.y) < 0.11:
			if at.y > 0.075:
				return Color("3a6ea8")
			return Color("5d6b78") if fposmod(at.y, 0.05) < 0.025 and at.x < 0.12 and at.x > -0.14 else Color("e4e8ea")
		return _shade(["1d3f63", "28557f", "336a99"], 0.5 + p.y - TOP - 0.3, noise, 0.2)
	_block(s, Vector3(-0.33, TOP + 0.11, 0.12), Vector3(0.33, TOP + 0.5, 0.17), 0.01, 0.01, screen)
	var keys := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y > 0.8 and fposmod(p.x, 0.05) > 0.024 and fposmod(p.z, 0.05) > 0.024:
			return Color(METAL[3])
		return _shade(PLASTIC, 0.7, noise)
	_box(s, Vector3(-0.24, TOP, -0.24), Vector3(0.18, TOP + 0.025, -0.08), keys)
	_block(s, Vector3(0.25, TOP, -0.22), Vector3(0.31, TOP + 0.03, -0.11), 0.015, 0.01, dark)
	var paper := func(p: Vector3, n: Vector3, noise: float) -> Color:
		return Color("8b9298") if n.y > 0.8 and fposmod(p.z, 0.05) < 0.024 and absf(p.x + 0.53) < 0.08 else _shade(SHEET, 0.8, noise, 0.2)
	_box(s, Vector3(-0.64, TOP, -0.18), Vector3(-0.42, TOP + 0.015, 0.12), paper)
	s.loft([[_moved(Sculptor.octagon(TOP, 0.04, 0.04, 0.04), Vector3(-0.5, 0, 0.23)), NONE], [_moved(Sculptor.octagon(TOP + 0.1, 0.045, 0.045, 0.045), Vector3(-0.5, 0, 0.23)), NONE]], _plain(PAPER, 0.6), false)
	var tower := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.8:
			if absf(p.x - 0.56) < 0.015 and absf(p.y - TOP - 0.36) < 0.015:
				return Color("3ddc84")
			if p.y < TOP + 0.22 and p.y > TOP + 0.05 and fposmod(p.y, 0.05) < 0.025:
				return Color(PLASTIC[0])
		return _shade(PLASTIC, 0.75, noise)
	_block(s, Vector3(0.47, TOP, -0.1), Vector3(0.65, TOP + 0.42, 0.3), 0.01, 0.01, tower)


func _office_chair(s: Sculptor) -> void:
	# Nearly black, so the tint of the cloth does not show on it.
	var dark := _plain(PLASTIC, 0.75)
	for i in 5:
		var out := Vector3(0, 0, -0.29).rotated(Vector3.UP, i * TAU / 5.0)
		_leg(s, out * 0.15 + Vector3(0, 0.05, 0), out * 0.15 + Vector3(0, 0.13, 0), 0.05, dark, 1.0)
		var side := out.rotated(Vector3.UP, PI / 2.0) * 0.09
		s.loft([[PackedVector3Array([side + Vector3(0, 0.07, 0), side + Vector3(0, 0.13, 0), -side + Vector3(0, 0.13, 0), -side + Vector3(0, 0.07, 0)]), NONE],
				[PackedVector3Array([out + side + Vector3(0, 0.05, 0), out + side + Vector3(0, 0.09, 0), out - side + Vector3(0, 0.09, 0), out - side + Vector3(0, 0.05, 0)]), NONE]], dark, false)
		_leg(s, out * 0.93, out * 0.93 + Vector3(0, 0.06, 0), 0.06, dark, 1.0)
	_leg(s, Vector3(0, 0.1, 0), Vector3(0, 0.42, 0), 0.07, dark, 1.0)
	_block(s, Vector3(-0.25, 0.42, -0.25), Vector3(0.25, 0.53, 0.23), 0.08, 0.04, _cloth(0.62))
	_box(s, Vector3(-0.04, 0.44, 0.22), Vector3(0.04, 0.68, 0.27), dark, Vector3(0, 0, 0.03))
	_block(s, Vector3(-0.23, 0.6, 0.2), Vector3(0.23, 1.12, 0.28), 0.03, 0.05, _cloth(0.6), Vector3(0, 0, 0.09))
	for side: float in [-1.0, 1.0]:
		_leg(s, Vector3(side * 0.27, 0.46, 0.05), Vector3(side * 0.29, 0.7, 0.05), 0.04, dark, 1.0)
		_block(s, Vector3(side * 0.29 - 0.035, 0.69, -0.13), Vector3(side * 0.29 + 0.035, 0.73, 0.16), 0.015, 0.01, dark)


## An open bookcase. `shelves` holds the height of each board.
func _bookshelf(s: Sculptor, width: float, shelves: Array) -> void:
	var x := width / 2.0
	var top: float = shelves[-1]
	for side: float in [-1.0, 1.0]:
		_box(s, Vector3(side * (x - 0.025) - 0.025, 0, -0.17), Vector3(side * (x - 0.025) + 0.025, top, 0.17), _wood(1, 0.45))
	for y: float in shelves:
		if y == top:
			_block(s, Vector3(-x - 0.02, y, -0.18), Vector3(x + 0.02, y + 0.05, 0.17), 0.02, 0.01, _wood(0, 0.6))
		else:
			_box(s, Vector3(-x + 0.05, y - 0.04, -0.15), Vector3(x - 0.05, y, 0.15), _wood(0, 0.55))
	_box(s, Vector3(-x + 0.05, 0.02, 0.13), Vector3(x - 0.05, top, 0.16), _wood(1, 0.22))


## Books for a bookcase, in bunches of a few that stand, lean or lie.
func _books(s: Sculptor, width: float, shelves: Array, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in shelves.size():
		var y: float = shelves[i] + (0.05 if i == shelves.size() - 1 else 0.0)
		var space: float = shelves[i + 1] - y - 0.09 if i < shelves.size() - 1 else 0.28
		var x := -width / 2.0 + 0.07
		while x < width / 2.0 - 0.14:
			# Only a few things stand on the top.
			if rng.randf() < (0.12 if i < shelves.size() - 1 else 0.6):
				x += rng.randf_range(0.08, 0.2)
				continue
			var wide := minf(rng.randf_range(0.1, 0.26), width / 2.0 - 0.07 - x)
			var first := rng.randi_range(0, BOOKS.size() - 1)
			if rng.randf() < 0.16 and wide > 0.16:
				for k in rng.randi_range(2, 3):
					_box(s, Vector3(x, y + k * 0.055, -0.1), Vector3(x + wide, y + k * 0.055 + 0.05, 0.08), _plain([BOOKS[(first + k * 3) % BOOKS.size()]]))
			else:
				var high := space * rng.randf_range(0.68, 1.0)
				var spines := func(p: Vector3, n: Vector3, _noise: float) -> Color:
					var book := floori((p.x - x) / 0.05)
					var color := Color(BOOKS[posmod(first + book * 7 + book * book, BOOKS.size())])
					if n.y > 0.8:
						return Color(SHEET[2]) if fposmod(p.x - x, 0.05) > 0.024 else color
					if n.z < -0.8 and (absf(p.y - y - high * 0.78) < 0.013 or absf(p.y - y - high * 0.2) < 0.013) and posmod(book, 3) != 1:
						return color.lightened(0.45)
					return color.darkened(0.25) if fposmod(p.x - x, 0.05) < 0.025 else color
				_box(s, Vector3(x, y, -0.12), Vector3(x + wide, y + high, 0.08), spines)
			x += wide + 0.012


# --- Kitchen ---

## The cupboard under a worktop, in pale paint. `drawers` go across it instead
## of `doors`.
func _counter(s: Sculptor, width: float, doors: int, drawers: int) -> void:
	var x := width / 2.0
	var front := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.8:
			if p.y < 0.1:
				return Color(METAL[0])
			if drawers > 0:
				var step := 0.76 / drawers
				var up := fposmod(p.y - 0.1, step)
				if up < 0.025 or absf(p.x) > x - 0.025:
					return Color(CLOTH[0])
				if absf(p.x) < 0.09 and absf(up - step * 0.68) < 0.014:
					return Color(METAL[2])
			elif doors > 0:
				if absf(p.x) < 0.013 or absf(p.x) > x - 0.025 or p.y < 0.125 or p.y > 0.835:
					return Color(CLOTH[0])
				if absf(absf(p.x) - 0.06) < 0.014 and absf(p.y - 0.68) < 0.07:
					return Color(METAL[2])
				# A sunken panel in each door.
				var off := Vector2(absf(absf(p.x) - x / 2.0) - x / 2.0 + 0.09, absf(p.y - 0.48) - 0.27)
				if maxf(off.x, off.y) < 0.0 and maxf(off.x, off.y) > -0.025:
					return Color(CLOTH[1])
		return _shade(CLOTH, 0.72, noise, 0.14)
	_box(s, Vector3(-x, 0.0, -0.29), Vector3(x, 0.86, 0.33), front)


func _worktop(s: Sculptor, size: Vector2, sink: bool) -> void:
	var half := size / 2.0
	var stone := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if sink and n.y > 0.8:
			var off := Vector2(absf(p.x) - 0.25, absf(p.z + 0.05) - 0.18)
			var far := maxf(off.x, off.y)
			if far < 0.0:
				if absf(p.x) < 0.026 and absf(p.z + 0.05) < 0.026:
					return Color(METAL[0])
				return Color(STEEL[4]) if far > -0.026 else _shade(METAL, 0.95 if p.z < -0.05 else 0.7, noise, 0.15)
		var fleck := _blotch(p, 30.0, 4.0)
		return _shade(STONE, (0.62 if n.y > 0.8 else 0.35) + (fleck - 0.5) * 0.5, noise, 0.25)
	_box(s, Vector3(-half.x, 0.86, -half.y), Vector3(half.x, 0.92, half.y), stone, Vector3.ZERO, true)


func _kitchen_tap(s: Sculptor) -> void:
	var steel := _plain(STEEL, 0.7)
	_leg(s, Vector3(0, 0.92, 0.22), Vector3(0, 1.2, 0.22), 0.045, steel, 1.0)
	_box(s, Vector3(-0.02, 1.17, 0.0), Vector3(0.02, 1.21, 0.24), steel, Vector3.ZERO, true)
	_box(s, Vector3(-0.02, 1.11, 0.0), Vector3(0.02, 1.17, 0.04), steel)
	_box(s, Vector3(0.06, 0.92, 0.2), Vector3(0.1, 0.99, 0.24), steel)


## An oven with four burners on top, a pot and a pan.
func _stove(s: Sculptor) -> void:
	var front := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.8:
			if p.y < 0.08:
				return Color(METAL[0])
			if p.y > 0.78:
				var knob := fposmod(p.x + 0.35, 0.14) - 0.07
				return Color(METAL[0]) if Vector2(knob, p.y - 0.84).length() < 0.03 else _shade(STEEL, 0.45, noise, 0.15)
			if absf(p.y - 0.71) < 0.014 and absf(p.x) < 0.26:
				return Color(STEEL[4])
			if absf(p.x) < 0.23 and absf(p.y - 0.44) < 0.14:
				return _shade(SCREEN, 0.85 if fposmod(p.x + p.y, 0.4) < 0.05 else 0.4, noise, 0.15)
			if absf(p.y - 0.235) < 0.013:
				return Color(METAL[1])
		return _shade(STEEL, 0.6, noise, 0.15)
	_box(s, Vector3(-0.345, 0.0, -0.32), Vector3(0.345, 0.9, 0.33), front)
	var top := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y > 0.8:
			var at := Vector2(absf(p.x) - 0.17, absf(p.z + 0.02) - 0.14)
			var far := at.length()
			if far < 0.035 or (far > 0.075 and far < 0.105):
				return Color(METAL[2])
			if far < 0.12 and minf(absf(at.x), absf(at.y)) < 0.013:
				return Color(METAL[3])
		return _shade(PLASTIC, 0.55, noise)
	_box(s, Vector3(-0.345, 0.9, -0.32), Vector3(0.345, 0.925, 0.3), top)
	_box(s, Vector3(-0.345, 0.9, 0.29), Vector3(0.345, 1.06, 0.33), front)
	var pot := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y > 0.8 and Vector2(p.x + 0.17, p.z - 0.12).length() < 0.075:
			return _shade(["7d4a26", "93592f", "a96c3a"], 0.5, noise)
		return _shade(STEEL, 0.7 + n.y * 0.2, noise, 0.15)
	var back := Vector3(-0.17, 0, 0.12)
	s.loft([[_moved(Sculptor.octagon(0.93, 0.095, 0.095, 0.095), back), NONE], [_moved(Sculptor.octagon(1.05, 0.1, 0.1, 0.1), back), NONE]], pot, false)
	var pan := func(p: Vector3, n: Vector3, noise: float) -> Color:
		return _shade(PLASTIC, 0.35 if n.y > 0.8 and Vector2(p.x - 0.17, p.z + 0.16).length() < 0.085 else 0.95, noise)
	var near := Vector3(0.17, 0, -0.16)
	s.loft([[_moved(Sculptor.octagon(0.93, 0.08, 0.08, 0.08), near), NONE], [_moved(Sculptor.octagon(0.965, 0.11, 0.11, 0.11), near), NONE]], pan, false)
	_box(s, Vector3(0.15, 0.95, -0.44), Vector3(0.19, 0.975, -0.26), _plain(PLASTIC, 0.8), Vector3.ZERO, true)


## The hood over the stove, narrow enough to see the burners under it.
func _hood(s: Sculptor) -> void:
	var steel := _plain(STEEL, 0.55, 0.15)
	s.loft([[_outline(Vector3(-0.33, 0, 0.0), Vector3(0.33, 0, 0.33), 1.62, 0.02, 0.0), NONE], [_outline(Vector3(-0.33, 0, 0.0), Vector3(0.33, 0, 0.33), 1.68, 0.02, 0.0), NONE],
			[_outline(Vector3(-0.13, 0, 0.13), Vector3(0.13, 0, 0.33), 1.86, 0.02, 0.0), NONE], [_outline(Vector3(-0.13, 0, 0.13), Vector3(0.13, 0, 0.33), 2.3, 0.02, 0.0), NONE]], steel)


func _fridge(s: Sculptor) -> void:
	var front := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.8:
			if absf(p.y - 1.28) < 0.013 or p.y < 0.06:
				return Color(METAL[0])
			if absf(p.x + 0.33) < 0.014 and ((p.y > 0.85 and p.y < 1.22) or (p.y > 1.34 and p.y < 1.58)):
				return Color(METAL[1])
			# Notes and magnets.
			if absf(p.x - 0.12) < 0.07 and absf(p.y - 1.1) < 0.09:
				return Color(PAPER[2]) if absf(p.x - 0.12) < 0.014 and p.y > 1.16 else Color(SHEET[3])
			if absf(p.x + 0.08) < 0.05 and absf(p.y - 1.02) < 0.05:
				return Color("e8cf6a")
			if absf(p.x - 0.2) < 0.026 and absf(p.y - 1.5) < 0.026:
				return Color("4a7fb0")
		return _shade(STEEL, 0.72 + n.y * 0.15, noise, 0.14)
	_block(s, Vector3(-0.41, 0.0, -0.4), Vector3(0.41, 1.85, 0.32), 0.02, 0.02, front)


func _wall_cabinet(s: Sculptor) -> void:
	var doors := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.8:
			if absf(p.x) < 0.013 or absf(p.x) > 0.325 or p.y < 1.525 or p.y > 2.075:
				return Color(CLOTH[0])
			if absf(absf(p.x) - 0.06) < 0.014 and absf(p.y - 1.62) < 0.05:
				return Color(METAL[2])
		return _shade(CLOTH, 0.72 + n.y * 0.12, noise, 0.14)
	_box(s, Vector3(-0.35, 1.5, 0.03), Vector3(0.35, 2.1, 0.33), doors, Vector3.ZERO, true)


func _microwave(s: Sculptor) -> void:
	var front := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.8:
			if absf(p.x + 0.06) < 0.15 and absf(p.y - 1.06) < 0.09:
				return _shade(SCREEN, 0.5, noise)
			if absf(p.x - 0.18) < 0.04 and absf(p.y - 1.13) < 0.025:
				return Color("3ddc84")
			if absf(p.x - 0.18) < 0.04 and p.y < 1.08 and fposmod(p.y, 0.05) < 0.025:
				return Color(STEEL[4])
		return _shade(METAL, 0.6 + n.y * 0.2, noise, 0.15)
	_block(s, Vector3(-0.25, 0.92, -0.12), Vector3(0.25, 1.2, 0.27), 0.01, 0.01, front)


## The base of an island. The stools are at -Z, under the edge of its top, and the
## doors on the other side.
func _island(s: Sculptor, length: float) -> void:
	var x := length / 2.0
	var panels := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if absf(n.y) < 0.5:
			if p.y < 0.1:
				return Color(METAL[0])
			var across := fposmod((p.x if absf(n.z) > 0.8 else p.z + 0.1) + length / 2.0, 0.7)
			if across < 0.025 or p.y > 0.835 or p.y < 0.125:
				return Color(CLOTH[0])
			if n.z > 0.8 and absf(across - 0.6) < 0.014 and absf(p.y - 0.68) < 0.07:
				return Color(METAL[2])
			if absf(absf(across - 0.36) - 0.24) < 0.013 and p.y > 0.2 and p.y < 0.76:
				return Color(CLOTH[1])
		return _shade(CLOTH, 0.72, noise, 0.14)
	_box(s, Vector3(-x, 0.0, -0.2), Vector3(x, 0.86, 0.44), panels)


func _stool(s: Sculptor) -> void:
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_leg(s, Vector3(corner.x * 0.17, 0, corner.y * 0.17), Vector3(corner.x * 0.11, 0.64, corner.y * 0.11), 0.05, _wood(1, 0.4), 0.9)
	for side: float in [-1.0, 1.0]:
		_box(s, Vector3(-0.14, 0.24, side * 0.145 - 0.015), Vector3(0.14, 0.27, side * 0.145 + 0.015), _wood(0, 0.35))
	s.loft([[Sculptor.octagon(0.63, 0.18, 0.18, 0.18), NONE], [Sculptor.octagon(0.67, 0.19, 0.19, 0.19), NONE], [Sculptor.octagon(0.7, 0.16, 0.16, 0.16), NONE]], _wood(0, 0.6))


# --- Tables, stools and the foyer ---

## A round table on one foot, for four.
func _round_table(s: Sculptor) -> void:
	s.loft([[_round(0.72, 0.58), NONE], [_round(0.75, 0.62), NONE], [_round(0.8, 0.6), NONE]], _wood(0, 0.55, 0.24))
	s.loft([[Sculptor.octagon(0.1, 0.12, 0.12, 0.12), NONE], [Sculptor.octagon(0.3, 0.06, 0.06, 0.06), NONE], [Sculptor.octagon(0.55, 0.075, 0.075, 0.075), NONE],
			[Sculptor.octagon(0.72, 0.2, 0.2, 0.2), NONE]], _wood(1, 0.35), false)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_leg(s, Vector3(corner.x * 0.28, 0, corner.y * 0.28), Vector3(corner.x * 0.05, 0.2, corner.y * 0.05), 0.09, _wood(1, 0.3), 0.9)


## Sixteen corners, which looks round from above.
static func _round(y: float, radius: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in 16:
		# The same way round as the other shapes.
		ring.append(Vector3(0, y, -radius).rotated(Vector3.UP, -(i + 0.5) * TAU / 16.0))
	return ring


## A low table with a shelf under it, to stand in front of a couch.
func _coffee_table(s: Sculptor) -> void:
	_block(s, Vector3(-0.5, 0.36, -0.28), Vector3(0.5, 0.42, 0.28), 0.05, 0.015, _wood(0, 0.6, 0.19))
	_block(s, Vector3(-0.42, 0.13, -0.21), Vector3(0.42, 0.16, 0.21), 0.02, 0.0, _wood(0, 0.35))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_leg(s, Vector3(corner.x * 0.42, 0, corner.y * 0.21), Vector3(corner.x * 0.42, 0.37, corner.y * 0.21), 0.07, _wood(1, 0.4), 1.0)


## Magazines, a mug and the remote control.
func _coffee_table_things(s: Sculptor) -> void:
	_box(s, Vector3(-0.34, 0.42, -0.14), Vector3(-0.1, 0.445, 0.16), _plain(["2f4f73", "3b6189", "e2e0da"], 0.4))
	_box(s, Vector3(-0.31, 0.445, -0.1), Vector3(-0.08, 0.465, 0.18), _plain(PAPER, 0.5), Vector3(0.02, 0, 0.01))
	s.loft([[Sculptor.octagon(0.42, 0.045, 0.045, 0.045), NONE], [Sculptor.octagon(0.53, 0.05, 0.05, 0.05), NONE]], _plain(CERAMIC, 0.6))
	_box(s, Vector3(0.24, 0.42, -0.06), Vector3(0.3, 0.445, 0.13), _plain(PLASTIC, 0.6))


## A plain stool, low enough to sit at a table.
func _low_stool(s: Sculptor) -> void:
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_leg(s, Vector3(corner.x * 0.16, 0, corner.y * 0.16), Vector3(corner.x * 0.11, 0.42, corner.y * 0.11), 0.055, _wood(1, 0.4), 0.9)
	s.loft([[_round(0.41, 0.19), NONE], [_round(0.45, 0.21), NONE], [_round(0.48, 0.19), NONE]], _wood(0, 0.6, 0.14))


## A round stool with a cushion: its legs, or the cushion, which is tinted.
func _padded_stool(s: Sculptor, pad: bool) -> void:
	if pad:
		s.loft([[_round(0.28, 0.24), NONE], [_round(0.32, 0.26), NONE], [_round(0.41, 0.26), NONE], [_round(0.46, 0.2), NONE]], _cloth(0.62))
		return
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_leg(s, Vector3(corner.x * 0.17, 0, corner.y * 0.17), Vector3(corner.x * 0.13, 0.29, corner.y * 0.13), 0.06, _wood(1, 0.35), 0.9)


## A bench to sit on while putting shoes on.
func _bench(s: Sculptor, length: float) -> void:
	var x := length / 2.0
	_block(s, Vector3(-x, 0.38, -0.19), Vector3(x, 0.43, 0.19), 0.03, 0.01, _wood(0, 0.55, 0.13))
	for side: float in [-1.0, 1.0]:
		_box(s, Vector3(side * (x - 0.09) - 0.03, 0, -0.16), Vector3(side * (x - 0.09) + 0.03, 0.38, 0.16), _wood(1, 0.4))
	_box(s, Vector3(-x + 0.1, 0.14, -0.13), Vector3(x - 0.1, 0.17, 0.13), _wood(0, 0.35))


func _bench_pad(s: Sculptor, length: float) -> void:
	var x := length / 2.0 - 0.03
	_block(s, Vector3(-x, 0.43, -0.17), Vector3(x, 0.5, 0.17), 0.05, 0.02, _cloth(0.6))


# --- Lamps and vases ---

## A lamp on a tall pole.
func _floor_lamp(s: Sculptor) -> void:
	var metal := _plain(METAL, 0.45)
	s.loft([[_round(0.0, 0.17), NONE], [_round(0.03, 0.16), NONE], [_round(0.05, 0.05), NONE]], metal)
	_leg(s, Vector3(0, 0.04, 0), Vector3(0, 1.4, 0), 0.045, metal, 1.0)
	s.loft([[_round(1.28, 0.21), NONE], [_round(1.58, 0.14), NONE]], _plain(SHADE, 0.6))


## A small square table with a shelf, to stand beside a couch.
func _lamp_table(s: Sculptor) -> void:
	_block(s, Vector3(-0.24, 0.52, -0.24), Vector3(0.24, 0.57, 0.24), 0.04, 0.01, _wood(0, 0.6, 0.16))
	_block(s, Vector3(-0.19, 0.16, -0.19), Vector3(0.19, 0.19, 0.19), 0.02, 0.0, _wood(0, 0.35))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_leg(s, Vector3(corner.x * 0.2, 0, corner.y * 0.2), Vector3(corner.x * 0.19, 0.53, corner.y * 0.19), 0.05, _wood(1, 0.4), 1.0)


## The shade of the lamp on it, or its foot, which is pale to be tinted.
func _table_lamp(s: Sculptor, foot: bool) -> void:
	if foot:
		s.loft([[_round(0.57, 0.06), NONE], [_round(0.63, 0.09), NONE], [_round(0.72, 0.08), NONE], [_round(0.8, 0.025), NONE], [_round(0.9, 0.02), NONE]], _plain(CERAMIC, 0.55))
		return
	s.loft([[_round(0.84, 0.17), NONE], [_round(1.07, 0.11), NONE]], _plain(SHADE, 0.7))


## A glazed vase, pale so that it can be tinted, `scale` times 0.6 high and standing at `foot`.
func _vase(s: Sculptor, foot: float, scale: float) -> void:
	var glaze := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y > 0.8:
			return Color("3b3a38") # the dark inside
		var up := (p.y - foot) / (0.6 * scale)
		if absf(up - 0.52) < 0.035 or absf(up - 0.3) < 0.03:
			return Color(CERAMIC[0])
		return _shade(CERAMIC, 0.68, noise, 0.25)
	var rings := []
	for ring: Vector2 in [Vector2(0.0, 0.09), Vector2(0.1, 0.13), Vector2(0.27, 0.17), Vector2(0.4, 0.14), Vector2(0.52, 0.075), Vector2(0.6, 0.1)]:
		rings.append([_round(foot + ring.x * scale, ring.y * scale), NONE])
	s.loft(rings, glaze)


## Dry branches for a vase on the floor.
func _branches(s: Sculptor) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 7:
		var out := Vector3(0, 0, -1).rotated(Vector3.UP, i * TAU / 7.0 + rng.randf_range(-0.3, 0.3))
		var top := out * rng.randf_range(0.1, 0.22) + Vector3(0, rng.randf_range(0.95, 1.2), 0)
		_leg(s, out * 0.03 + Vector3(0, 0.55, 0), top, 0.02, _plain(WOOD, 0.3), 1.0)
		# A soft head, as on pampas grass.
		_leg(s, top - Vector3(0, 0.02, 0), top + out * 0.05 + Vector3(0, 0.2, 0), 0.06, _plain(SHADE, 0.65), 0.5)


## Flowers for a vase on a table.
func _flowers(s: Sculptor, foot: float) -> void:
	const PETALS := [["b34a78", "d8759c"], ["d9a441", "f0c869"], ["d8d2c4", "f4f0e6"], ["a83a34", "cf5a4c"]]
	for i in 7:
		var out := Vector3.ZERO if i == 0 else Vector3(0, 0, -0.1).rotated(Vector3.UP, i * TAU / 6.0)
		var top := out + Vector3(0, foot + (0.42 if i == 0 else 0.35 + 0.03 * (i % 2)), 0)
		_leg(s, out * 0.15 + Vector3(0, foot + 0.24, 0), top, 0.015, _plain(["2f5a32", "3f7341"], 0.5), 1.0)
		s.loft([[Sculptor.octagon(top.y - 0.02, 0.02, 0.02, 0.02), NONE], [Sculptor.octagon(top.y + 0.02, 0.055, 0.055, 0.055), NONE], [Sculptor.octagon(top.y + 0.05, 0.03, 0.03, 0.03), NONE]].map(
				func(ring: Array) -> Array: return [_moved(ring[0], out), NONE]), _plain(PETALS[i % PETALS.size()], 0.5))


const SHOE_SHELVES := [0.1, 0.36, 0.62]


## Two open shelves for shoes and a top.
func _shoe_rack(s: Sculptor, length: float) -> void:
	var x := length / 2.0
	for side: float in [-1.0, 1.0]:
		_box(s, Vector3(side * (x - 0.02) - 0.02, 0, -0.15), Vector3(side * (x - 0.02) + 0.02, 0.62, 0.15), _wood(1, 0.45))
	for y: float in SHOE_SHELVES:
		# The shelves reach out under the top, so the shoes show from above.
		_box(s, Vector3(-x + 0.04, y - 0.03, -0.15), Vector3(x - 0.04, y, 0.14), _wood(0, 0.5))


## Pairs of shoes on the shelves and on top.
func _shoes(s: Sculptor, length: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var room := length - 0.12
	var pairs := floori(room / 0.24)
	for y: float in SHOE_SHELVES:
		for i in pairs:
			if rng.randf() < 0.2:
				continue
			var color := Color(BOOKS[rng.randi_range(0, BOOKS.size() - 1)])
			var sole := Color(SHEET[2]) if rng.randf() < 0.5 else Color(PLASTIC[1])
			for foot: float in [-0.05, 0.05]:
				var x := -room / 2.0 + (i + 0.5) * room / pairs + foot
				var paint := func(p: Vector3, _n: Vector3, noise: float) -> Color: return sole if p.y < y + 0.025 else color.darkened(noise * 0.2)
				_box(s, Vector3(x - 0.04, y, -0.14), Vector3(x + 0.04, y + 0.06, 0.11), paint)
				# The heel stands higher, with a dark opening.
				_box(s, Vector3(x - 0.037, y + 0.06, -0.02), Vector3(x + 0.037, y + 0.11, 0.11),
						func(_p: Vector3, n: Vector3, _noise: float) -> Color: return Color(PLASTIC[0]) if n.y > 0.8 else color)


# --- Shops, offices and stores ---

const GOODS_SHELVES := [0.14, 0.52, 0.88, 1.24]
const CARDBOARD := ["7d5c3a", "977148", "ad8556", "c09a69"]
const LEAF := ["234527", "2f5d34", "3f7743", "5a9455"]


## A metal rack with four boards, open in front, as shops have along their walls. Two of
## them back to back make an aisle. Painted pale, so that it can be tinted.
func _store_shelf(s: Sculptor) -> void:
	var metal := func(p: Vector3, n: Vector3, noise: float) -> Color:
		# Holes for the brackets, up the back and the posts.
		if absf(n.z) > 0.8 and p.y > 0.2 and fposmod(p.y, 0.1) < 0.03 and fposmod(p.x + 0.6, 0.4) < 0.03:
			return Color(METAL[1])
		return _shade(CLOTH, 0.55, noise, 0.14)
	_box(s, Vector3(-0.6, 0.0, 0.15), Vector3(0.6, 1.55, 0.19), metal)
	for side: float in [-1.0, 1.0]:
		_box(s, Vector3(side * 0.585 - 0.015, 0.0, -0.19), Vector3(side * 0.585 + 0.015, 0.14, 0.15), metal)
	var board := func(p: Vector3, n: Vector3, noise: float) -> Color:
		# Price tags along the front edge.
		if n.z < -0.8 and fposmod(p.x + 0.6, 0.24) < 0.1:
			return Color("e8d98a") if fposmod(p.x + 0.6, 0.72) < 0.24 else Color(SHEET[3])
		return _shade(CLOTH, 0.7 if n.y > 0.8 else 0.5, noise, 0.14)
	for y: float in GOODS_SHELVES:
		var deep := -0.21 if y < 0.2 else -0.17
		_box(s, Vector3(-0.6, y - 0.045, deep), Vector3(0.6, y, 0.15), board, Vector3.ZERO, true)


## What is left on such a rack: packets, tins and bottles, with gaps where it was looted.
func _goods(s: Sculptor, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for y: float in GOODS_SHELVES:
		var x := -0.56
		while x < 0.44:
			var kind := rng.randi_range(0, 2)
			var color := Color(BOOKS[rng.randi_range(0, BOOKS.size() - 1)])
			var many := rng.randi_range(1, 3)
			var each: float = [0.13, 0.09, 0.075][kind]
			if rng.randf() < 0.38:
				x += rng.randf_range(0.1, 0.3)
				continue
			for i in many:
				if x + each > 0.57:
					break
				var z := rng.randf_range(-0.12, -0.06)
				if kind == 0:
					var high := rng.randf_range(0.17, 0.25)
					var packet := func(p: Vector3, n: Vector3, noise: float) -> Color:
						if n.z < -0.8 and absf(p.y - y - high * 0.6) < 0.035:
							return Color(SHEET[3])
						return color.darkened(noise * 0.15)
					_box(s, Vector3(x, y, z), Vector3(x + each - 0.01, y + high, z + 0.15), packet)
				else:
					var high := 0.12 if kind == 1 else 0.24
					var tin := func(p: Vector3, n: Vector3, noise: float) -> Color:
						if n.y > 0.8 or kind == 1 and (p.y < y + 0.025 or p.y > y + high - 0.025):
							return Color(STEEL[2])
						return color.darkened(noise * 0.15)
					var at := Vector3(x + each / 2.0, 0, z + 0.05)
					var wide := each * 0.45
					var top := wide if kind == 1 else wide * 0.45
					var rings := [[_six(y, wide, at), NONE]]
					if kind == 2:
						rings.append([_six(y + high * 0.65, wide, at), NONE])
					rings.append([_six(y + high, top, at), NONE])
					s.loft(rings, tin, false)
				x += each
			x += 0.03


## Six corners round a point. Shops have so many tins that eight would be too much for a phone.
static func _six(y: float, radius: float, at: Vector3) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in 6:
		ring.append(at + Vector3(0, y, -radius).rotated(Vector3.UP, -(i + 0.5) * TAU / 6.0))
	return ring


## A counter to pay at or to be received at. Whoever stands behind it is at +Z.
func _sales_counter(s: Sculptor) -> void:
	var front := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y < 0.09:
			return Color(METAL[0])
		if n.z < -0.8:
			# Three sunken panels.
			var off := maxf(absf(fposmod(p.x + 0.85, 0.5667) - 0.2833) - 0.22, absf(p.y - 0.5) - 0.3)
			if absf(off) < 0.014:
				return Color(WOOD[0])
			if off < 0.0:
				return _wood(1, 0.42).call(p, n, noise)
		return _wood(1, 0.5).call(p, n, noise)
	_box(s, Vector3(-0.85, 0.0, -0.26), Vector3(0.85, 0.92, 0.26), front)
	_block(s, Vector3(-0.92, 0.92, -0.33), Vector3(0.92, 0.98, 0.3), 0.03, 0.01, _wood(0, 0.68, 0.21))


## What stands on it: a register with its screen, and a bell.
func _register(s: Sculptor) -> void:
	const TOP := 0.98
	var body := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z > 0.8 and absf(p.y - TOP - 0.06) < 0.014 and absf(p.x - 0.4) < 0.05:
			return Color(STEEL[3])
		return _shade(PLASTIC, 0.8, noise)
	_block(s, Vector3(0.18, TOP, -0.2), Vector3(0.62, TOP + 0.13, 0.22), 0.01, 0.01, body)
	var keys := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y > 0.3 and fposmod(p.x, 0.06) > 0.025 and fposmod(p.z, 0.06) > 0.025:
			return Color(SHEET[2]) if p.x < 0.48 else Color(PAPER[1])
		return _shade(PLASTIC, 0.7, noise)
	_block(s, Vector3(0.22, TOP + 0.13, -0.05), Vector3(0.58, TOP + 0.18, 0.2), 0.01, 0.02, keys)
	var screen := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if absf(n.z) > 0.8 and absf(p.x - 0.4) < 0.13 and absf(p.y - TOP - 0.31) < 0.045:
			return Color("6fd08c") if absf(p.y - TOP - 0.31) < 0.018 and fposmod(p.x, 0.05) > 0.02 else Color(SCREEN[1])
		return _shade(PLASTIC, 0.6, noise)
	_box(s, Vector3(0.24, TOP + 0.13, -0.17), Vector3(0.56, TOP + 0.38, -0.1), screen)
	var bell := Vector3(-0.35, 0, -0.1)
	s.loft([[_moved(Sculptor.octagon(TOP, 0.055, 0.055, 0.055), bell), NONE], [_moved(Sculptor.octagon(TOP + 0.05, 0.045, 0.045, 0.045), bell), NONE],
			[_moved(Sculptor.octagon(TOP + 0.075, 0.015, 0.015, 0.015), bell), NONE]], _plain(["8a6a2b", "b58f3c", "d9b862"], 0.7))


## Cardboard boxes: a stack of three with one beside it, or two.
func _boxes(s: Sculptor, big: bool) -> void:
	var put := func(low: Vector3, size: Vector3, opened: bool) -> void:
		var paint := func(p: Vector3, n: Vector3, noise: float) -> Color:
			var off := p - low
			if n.y > 0.8:
				if opened and off.x > 0.03 and off.x < size.x - 0.03 and off.z > 0.03 and off.z < size.z - 0.03:
					return Color("33261a") # empty
				return Color("cdb58a") if absf(off.z - size.z / 2.0) < 0.03 else _shade(CARDBOARD, 0.75, noise)
			# Tape that comes down from the top, and a label.
			if absf(n.x) > 0.8 and absf(off.z - size.z / 2.0) < 0.03 and off.y > size.y - 0.09:
				return Color("cdb58a")
			if n.z < -0.8 and off.x > size.x * 0.58 and off.x < size.x * 0.86 and off.y > size.y * 0.45 and off.y < size.y * 0.75:
				return Color(METAL[1]) if fposmod(off.y, 0.05) < 0.02 else Color(SHEET[3])
			return _shade(CARDBOARD, 0.5 - (0.2 if off.y < 0.025 else 0.0), noise)
		_box(s, low, low + size, paint)
	put.call(Vector3(-0.42 if big else -0.3, 0, -0.22), Vector3(0.52, 0.4, 0.44), false)
	if big:
		put.call(Vector3(-0.37, 0.4, -0.2), Vector3(0.44, 0.34, 0.4), false)
		put.call(Vector3(-0.33, 0.74, -0.15), Vector3(0.32, 0.25, 0.3), true)
		put.call(Vector3(0.13, 0, -0.17), Vector3(0.32, 0.3, 0.36), true)
	else:
		put.call(Vector3(-0.22, 0.4, -0.17), Vector3(0.36, 0.28, 0.32), true)


## A steel cabinet with four drawers, pale enough to be tinted.
func _filing_cabinet(s: Sculptor) -> void:
	var front := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.8:
			var up := fposmod(p.y - 0.04, 0.31)
			if up < 0.02 or absf(p.x) > 0.215 or p.y < 0.04:
				return Color(METAL[1])
			if absf(p.x) < 0.07 and absf(up - 0.13) < 0.014:
				return Color(METAL[2])
			if absf(p.x) < 0.05 and absf(up - 0.215) < 0.024:
				return Color(SHEET[3])
			if absf(p.x - 0.17) < 0.013 and absf(up - 0.26) < 0.013:
				return Color(METAL[0])
		return _shade(STEEL, 0.72 + n.y * 0.15, noise, 0.14)
	_block(s, Vector3(-0.23, 0.0, -0.3), Vector3(0.23, 1.29, 0.28), 0.01, 0.01, front)


func _plant_pot(s: Sculptor) -> void:
	var clay := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y > 0.8 and Vector2(p.x, p.z).length() < 0.155:
			return _shade(["2e2118", "3d2c1f", "4b382a"], 0.5, noise)
		return _shade(CERAMIC, 0.45 if absf(p.y - 0.3) < 0.015 else 0.66, noise, 0.25)
	s.loft([[_round(0.0, 0.13), NONE], [_round(0.3, 0.18), NONE], [_round(0.31, 0.2), NONE], [_round(0.37, 0.2), NONE]], clay)


## Long leaves that bend outward from the middle of the pot, in two rounds.
func _plant_leaves(s: Sculptor) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 13:
		var inner := i >= 8
		var out := Vector3(0, 0, -1).rotated(Vector3.UP, i * TAU / (5.0 if inner else 8.0) + rng.randf_range(-0.25, 0.25))
		var side := out.rotated(Vector3.UP, PI / 2.0)
		var far := rng.randf_range(0.12, 0.2) if inner else rng.randf_range(0.28, 0.36)
		var high := rng.randf_range(1.15, 1.4) if inner else rng.randf_range(0.8, 1.02)
		var spine: Array[Vector3] = [out * 0.03 + Vector3(0, 0.36, 0), out * far * 0.45 + Vector3(0, 0.36 + (high - 0.36) * 0.62, 0), out * far + Vector3(0, high, 0),
				out * (far + (0.06 if inner else 0.13)) + Vector3(0, high - (0.02 if inner else 0.12), 0)]
		var paint := func(p: Vector3, _n: Vector3, noise: float) -> Color:
			var off := absf((p - out * p.dot(out)).dot(side))
			return Color(LEAF[3]) if off < 0.012 else _shade(LEAF, 0.35 + (p.y - 0.4) * 0.45, noise)
		var rings := []
		for k in spine.size():
			var wide: float = [0.018, 0.065, 0.06, 0.008][k]
			var thick := Vector3.UP * 0.006 + out * -0.006
			rings.append([PackedVector3Array([spine[k] + side * wide, spine[k] + thick, spine[k] - side * wide, spine[k] - thick]), NONE])
		s.loft(rings, paint, false)


# --- Churches ---

## The upright board at either end of a pew, with an armrest cut into its shape.
func _pew_end(s: Sculptor) -> void:
	var side := PackedVector2Array([Vector2(-0.27, 0.0), Vector2(-0.3, 0.1), Vector2(-0.24, 0.2), Vector2(-0.24, 0.5), Vector2(-0.31, 0.58), Vector2(-0.28, 0.66),
			Vector2(0.05, 0.68), Vector2(0.13, 0.76), Vector2(0.17, 0.98), Vector2(0.24, 1.02), Vector2(0.31, 0.98), Vector2(0.25, 0.5), Vector2(0.26, 0.1), Vector2(0.3, 0.0)])
	var board := func(p: Vector3, n: Vector3, noise: float) -> Color:
		# A sunken panel, drawn as a line round it.
		if absf(n.x) > 0.8:
			var off := maxf(absf(p.z) - 0.15, absf(p.y - 0.33) - 0.19)
			if absf(off) < 0.014:
				return Color(WOOD[0])
		return _wood(1, 0.42).call(p, n, noise)
	s.plate(side, 0.04, 0.04, 0.012, NONE, board)


## A stretch of pew without its ends: the seat, the back and the rack for books behind it.
func _pew_seat(s: Sculptor) -> void:
	var w := PEW_SEAT
	_box(s, Vector3(0, 0.39, -0.27), Vector3(w, 0.45, 0.17), _wood(0, 0.55, 0.22), Vector3.ZERO, true)
	_box(s, Vector3(0, 0.29, -0.2), Vector3(w, 0.39, -0.17), _wood(0, 0.32))
	_box(s, Vector3(w / 2.0 - 0.03, 0, -0.17), Vector3(w / 2.0 + 0.03, 0.39, 0.15), _wood(1, 0.3))
	var back := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if absf(n.z) > 0.8 and fposmod(p.x + 0.013, w / 4.0) < 0.026:
			return Color(WOOD[0])
		return _wood(1, 0.48).call(p, n, noise)
	_box(s, Vector3(0, 0.12, 0.15), Vector3(w, 0.9, 0.19), back, Vector3(0, 0, 0.07), true)
	_box(s, Vector3(0, 0.88, 0.2), Vector3(w, 0.95, 0.28), _wood(0, 0.62), Vector3.ZERO, true)
	_box(s, Vector3(0.12, 0.56, 0.2), Vector3(w - 0.12, 0.59, 0.31), _wood(0, 0.4), Vector3.ZERO, true)
	_box(s, Vector3(0.12, 0.59, 0.29), Vector3(w - 0.12, 0.66, 0.31), _wood(0, 0.5))


func _pew_cushion(s: Sculptor) -> void:
	_box(s, Vector3(0, 0.45, -0.26), Vector3(PEW_SEAT, 0.5, 0.16), _cloth(0.6))


## Hymn books in the rack of a pew.
func _pew_books(s: Sculptor) -> void:
	for book: Array in [[0.2, 0], [0.42, 1], [0.83, 0]]:
		var cover := Color(BOOKS[book[1]])
		var paint := func(p: Vector3, n: Vector3, noise: float) -> Color:
			if n.y > 0.8:
				return Color(SHEET[1])
			if absf(n.z) > 0.8 and absf(p.x - book[0] - 0.08) < 0.03 and absf(p.y - 0.73) < 0.014:
				return Color(BOOKS[3])
			return cover.darkened(noise * 0.2)
		_box(s, Vector3(book[0], 0.59, 0.245), Vector3(book[0] + 0.16, 0.79, 0.285), paint)


## The stand a pastor speaks from. The pastor is on its +Z side, where the top slopes down to.
func _lectern(s: Sculptor) -> void:
	var front := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.8:
			# A cross in lighter wood, in a panel.
			if (absf(p.x) < 0.028 and absf(p.y - 0.64) < 0.2) or (absf(p.y - 0.71) < 0.028 and absf(p.x) < 0.12):
				return Color(WOOD[4])
			if absf(maxf(absf(p.x) - 0.2, absf(p.y - 0.6) - 0.34)) < 0.014:
				return Color(WOOD[0])
		return _wood(1, 0.36).call(p, n, noise)
	_block(s, Vector3(-0.36, 0.0, -0.27), Vector3(0.36, 0.1, 0.27), 0.05, 0.025, _wood(0, 0.3))
	# The body and the rim round it are cut off along the slope, so the top rests on them.
	var sloped := func(half: Vector2, below: float) -> PackedVector3Array:
		var ring := _outline(Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, half.y), 0.0, 0.04, 0.0)
		for i in ring.size():
			ring[i].y = LECTERN_TOP.origin.y - ring[i].z * LECTERN_TOP.basis.y.z / LECTERN_TOP.basis.y.y - below
		return ring
	const BODY := Vector2(0.28, 0.2)
	const RIM := Vector2(0.33, 0.245)
	s.loft([[_outline(Vector3(-BODY.x, 0, -BODY.y), Vector3(BODY.x, 0, BODY.y), 0.1, 0.04, 0.0), NONE], [sloped.call(BODY, 0.03), NONE]], front, false, false)
	s.loft([[sloped.call(BODY, 0.11), NONE], [sloped.call(RIM, 0.06), NONE], [sloped.call(RIM, -0.005), NONE]], _wood(0, 0.5), false, false)
	var from := s.mark()
	_block(s, Vector3(-0.38, 0.0, -0.3), Vector3(0.38, 0.05, 0.28), 0.03, 0.01, _wood(0, 0.58, 0.24), Vector3.ZERO, true)
	_box(s, Vector3(-0.34, 0.05, 0.24), Vector3(0.34, 0.08, 0.27), _wood(0, 0.35)) # keeps the book from sliding off
	s.transform_from(from, LECTERN_TOP)


## Where the sloping top of the lectern lies.
const LECTERN_TOP := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0.9689, 0.2474), Vector3(0, -0.2474, 0.9689)), Vector3(0, 1.1, 0))


## An open Bible with a ribbon, and a microphone.
func _lectern_things(s: Sculptor) -> void:
	var from := s.mark()
	_box(s, Vector3(-0.21, 0.05, -0.12), Vector3(0.21, 0.065, 0.18), _plain(PLASTIC, 0.5))
	var page := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y > 0.8:
			if absf(p.x) < 0.013:
				return Color(SHEET[0])
			if absf(p.x - 0.03) < 0.013:
				return Color(PAPER[0])
			if absf(absf(p.x) - 0.1) < 0.065 and absf(p.z - 0.03) < 0.11 and fposmod(p.z, 0.05) < 0.025:
				return Color("8b9298")
		return _shade(SHEET, 0.85, noise, 0.15)
	for side: float in [-1.0, 1.0]:
		_box(s, Vector3(minf(0.0, side * 0.195), 0.065, -0.105), Vector3(maxf(0.0, side * 0.195), 0.09, 0.165), page)
	_leg(s, Vector3(0.28, 0.05, -0.22), Vector3(0.24, 0.3, -0.12), 0.02, _plain(PLASTIC, 0.6), 1.0)
	_leg(s, Vector3(0.24, 0.28, -0.13), Vector3(0.21, 0.36, -0.06), 0.05, _plain(METAL, 0.3), 0.8)
	s.transform_from(from, LECTERN_TOP)


## A wooden cross that hangs on a wall, which is at z = 0, with bevelled edges.
func _cross(s: Sculptor) -> void:
	const HALF := 0.075
	var arm := 0.44
	var low := 1.2
	var cross := 2.2
	var high := 2.62
	var shape := PackedVector2Array([Vector2(-HALF, low), Vector2(HALF, low), Vector2(HALF, cross - HALF), Vector2(arm, cross - HALF), Vector2(arm, cross + HALF), Vector2(HALF, cross + HALF),
			Vector2(HALF, high), Vector2(-HALF, high), Vector2(-HALF, cross + HALF), Vector2(-arm, cross + HALF), Vector2(-arm, cross - HALF), Vector2(-HALF, cross - HALF)])
	var beams := func(p: Vector3, n: Vector3, noise: float) -> Color:
		# The plate is made on its side, so across is along Z here. The grain follows each beam.
		var across := absf(p.z) > HALF
		if absf(n.x) > 0.8 and absf(absf(p.z) - HALF) < 0.013 and absf(p.y - cross) < HALF:
			return Color(WOOD[0])
		return _wood(2 if across else 1, 0.5).call(p, n, noise)
	var from := s.mark()
	s.plate(shape, 0.045, 0.045, 0.02, NONE, beams)
	s.transform_from(from, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))


func _save(names: Array[String], meshes: Array[ArrayMesh], image: Image) -> void:
	image.save_png("res://map/houses/furniture.png")
	var material := StandardMaterial3D.new()
	material.resource_name = "furniture"
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.roughness = 0.95
	var scene := Node3D.new()
	scene.name = "Furniture"
	for i in names.size():
		meshes[i].surface_set_material(0, material)
		var instance := MeshInstance3D.new()
		instance.name = names[i]
		instance.mesh = meshes[i]
		scene.add_child(instance)
		instance.owner = scene
		print("%s: %d triangles" % [names[i], meshes[i].surface_get_array_len(0) / 3])
	print("texture: ", image.get_size())
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_scene(scene, state)
	if error == OK:
		error = document.write_to_filesystem(state, "res://map/houses/furniture.glb")
	print("made res://map/houses/furniture.glb" if error == OK else "FAILED: %s" % error_string(error))
	scene.free()
