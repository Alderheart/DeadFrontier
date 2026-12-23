extends SceneTree
## Makes the furniture in res://map/houses/furniture.glb: dining tables and chairs,
## beds, nightstands, the parts couches are put together from, TV stands, and
## what is in a bathroom. Run:
##   tools/godot.sh --script res://tools/make_furniture.gd
##   tools/godot.sh --import
##
## The .glb holds one flat-faced mesh per piece and opens in Blender. They all
## share one pixel-art texture, furniture.png. The game draws them a
## little bigger than made here (Furniture.SIZE).
##
## Each piece stands on the origin and faces -Z, away from the wall it stands
## at: people sit down, get out of bed and watch TV on that side. Cloth is
## painted pale, because the game tints it (see map/houses/furniture.gd).
## A couch is CouchArm, CouchSeat, ..., CouchArm in a line along X. The end of
## each part is at x = 0 and it reaches towards +X.

const Sculptor := preload("res://tools/model_sculptor.gd")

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

const NONE := {}
const SEAT_WIDTH := 0.78
const COUCH_DEPTH := 0.95

var _noise := FastNoiseLite.new()


func _init() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.25
	var s := Sculptor.new()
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
	}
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
## looks like a plain box. `lean` moves the top.
func _block(s: Sculptor, low: Vector3, high: Vector3, cut: float, drawn_in: float, paint: Callable, lean := Vector3.ZERO) -> void:
	var bevel := minf(drawn_in, (high.y - low.y) * 0.45)
	s.loft([[_outline(low, high, low.y, cut, 0.0), NONE],
			[_moved(_outline(low, high, high.y - bevel, cut, 0.0), lean * (1.0 - bevel / (high.y - low.y))), NONE],
			[_moved(_outline(low, high, high.y, cut, drawn_in), lean), NONE]], paint, false)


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
		var x := floori(along * Sculptor.PIXELS_PER_METER)
		var y := floori(p.y * Sculptor.PIXELS_PER_METER)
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
