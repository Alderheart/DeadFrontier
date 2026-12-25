extends SceneTree
## Makes the street objects in res://map/street/street_objects.glb: traffic lights,
## stop signs, street lights, bus stops, hydrants, benches, mailboxes and trash cans,
## the things that stand in backyards, and those around shops, schools and other public
## buildings: dumpsters, flagpoles, playgrounds and the like. Run:
##   tools/godot.sh --script res://tools/make_street_objects.gd
##   tools/godot.sh --import
##
## The .glb holds one flat-faced mesh per object and opens in Blender. They all
## share one pixel-art texture, street_objects.png, so a map chunk can draw every
## object in it at once. Sizes are world units, to match the 2 m tall player.
##
## Each object stands on the origin and faces -Z: signs and lights show their
## front that way, benches are sat on from there, and street lights reach out
## over it. The arm of a traffic light reaches out along +X.

const Sculptor := preload("res://tools/model_sculptor.gd")

# Pixel-art palettes, dark to light.
const STEEL := ["3a3f45", "4d545b", "646c73", "7e878d", "9aa2a6"]
const DARK_STEEL := ["17191c", "23272b", "31363b", "434a50"]
const SIGNAL_YELLOW := ["8a5d12", "b07a18", "d39a22", "ebb634"]
const RUST := ["4b2616", "6b3820", "8a4d2b"]
const RED := ["6d1414", "8f1b1a", "b02522", "c93a31"]
const WHITE := ["a9aba4", "c8cac2", "e3e4dc"]
const BLUE := ["16294a", "1f3b6b", "2a5190", "3b6bb3"]
const WOOD := ["4a2f1c", "61402a", "7a5336", "926845"]
const CONCRETE := ["5b5953", "716e67", "86837b", "9a978f"]
const GLASS := ["8fb3bd", "b2d0d6"]
const LEAVES := ["22401c", "2f5a26", "3f7431", "569040"]
const SOIL := ["2c1e14", "3a281b", "4a3424"]
const GREEN := ["14261d", "1f3a2b", "2c4f3b", "3c664d"]
const CARDBOARD := ["7a5a3a", "96724c", "ad8860", "c09c74"]
const DUMPSTER := ["16301f", "1f442b", "2c5a3a", "3b714b"]
const POLE := ["3a3128", "4f4438", "665a4b", "7d7060", "938776"]
const CERAMIC := ["3b2119", "5a3226", "7a4736"]
const LAMP := ["c9b98a", "e6d8a8", "f5ecc8"]

const LETTERS := {
	"S": ["0111", "1000", "0110", "0001", "1110"],
	"T": ["1111", "0110", "0110", "0110", "0110"],
	"O": ["0110", "1001", "1001", "1001", "0110"],
	"P": ["1110", "1001", "1110", "1000", "1000"],
	"B": ["1110", "1001", "1110", "1001", "1110"],
	"U": ["1001", "1001", "1001", "1001", "0110"],
	"M": ["1001", "1111", "1111", "1001", "1001"],
	"A": ["0110", "1001", "1111", "1001", "1001"],
	"I": ["1110", "0100", "0100", "0100", "1110"],
	"L": ["1000", "1000", "1000", "1000", "1111"],
}
## A bus seen from the front.
const BUS := [
	"0111111110",
	"1111111111",
	"1000000001",
	"1000000001",
	"1000000001",
	"1111111111",
	"1011111101",
	"1111111111",
	"0110000110"]

const NONE := {}

var _noise := FastNoiseLite.new()


func _init() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.25
	var s := Sculptor.new()
	s.atlas_width = 256
	s.see_through = true
	s.any_height = true
	var names: Array[String] = []
	var starts: Array[int] = []
	var objects := {
		"TrafficLight": _traffic_light, "StopSign": _stop_sign, "StreetLight": _street_light, "BusStop": _bus_stop,
		"BusShelter": _bus_shelter, "Hydrant": _hydrant, "Bench": _bench, "Mailbox": _mailbox,
		"TrashCan": _trash_can,
		"PowerPole": _power_pole, "Transformers": _transformers, "SideArm": _side_arm,
		"PatioTable": _patio_table, "PoolLadder": _pool_ladder, "GardenGreens": _garden.bind("greens"),
		"GardenTomatoes": _garden.bind("tomatoes"), "GardenFlowers": _garden.bind("flowers"),
		"Dumpster": _dumpster, "Pallets": _pallets, "Bollard": _bollard, "LampPost": _lamp_post, "FlagPole": _flag_pole,
		"ShelterPost": _shelter_post, "PicnicTable": _picnic_table, "Swings": _swings, "PlaySet": _play_set,
	}
	for object: String in objects:
		names.append(object)
		starts.append(s.mark())
		objects[object].call(s)
	var made := s.finish_apart(hash("street objects"), starts)
	_save(names, made.meshes, made.image)
	quit()


# --- Painting ---

## Picks a colour from a palette: 0 is darkest and 1 lightest, plus some grain.
func _shade(palette: Array, light: float, noise: float, grain := 0.3) -> Color:
	var v := light + (noise - 0.5) * grain
	return Color(palette[clampi(int(v * palette.size()), 0, palette.size() - 1)])


## Uneven blotches a few pixels wide, from 0 to 1. A bigger scale makes smaller ones.
func _blotch(p: Vector3, scale: float, seed_value: float) -> float:
	return clampf(_noise.get_noise_3dv(p * scale + Vector3.ONE * seed_value * 31.0) * 0.5 + 0.5, 0.0, 1.0)


## Painted metal: rusty at the foot and in a few chipped spots.
func _metal(palette: Array, light := 0.55, rust_height := 0.35, chips := 0.78) -> Callable:
	return func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y < rust_height * (0.35 + noise * 0.65) or _blotch(p, 16.0, 3.0) > chips + (noise - 0.5) * 0.12:
			return _shade(RUST, 0.5, noise, 0.8)
		return _shade(palette, light + n.y * 0.22 - n.z * 0.05, noise)


func _plain(palette: Array, light := 0.55, grain := 0.3) -> Callable:
	return func(_p: Vector3, n: Vector3, noise: float) -> Color: return _shade(palette, light + n.y * 0.2, noise, grain)


## True where a word covers a pixel. `at` counts pixels right and down from the
## word's middle, and `size` is how many pixels each dot of a letter takes.
func _in_word(word: String, at: Vector2, size := 1) -> bool:
	var width := (word.length() * 5 - 1) * size
	var x := floori(at.x + width / 2.0) / size
	var y := floori(at.y + 2.5 * size) / size
	if at.x < -width / 2.0 or at.y < -2.5 * size or y > 4 or x >= width / size or x % 5 == 4:
		return false
	return LETTERS[word[x / 5]][y][x % 5] == "1"


func _in_picture(picture: Array, at: Vector2, size: int) -> bool:
	var x := floori(at.x / size + picture[0].length() / 2.0)
	var y := floori(at.y / size + picture.size() / 2.0)
	return y >= 0 and y < picture.size() and x >= 0 and x < picture[0].length() and picture[y][x] == "1"


## Where a point on a sign facing -Z is, in pixels right and down from `middle`
## as someone in front of it reads it.
func _read_at(p: Vector3, middle: Vector3) -> Vector2:
	return Vector2(middle.x - p.x, middle.y - p.y) * PixelSize.PER_UNIT


# --- Shapes ---

## A straight bar with six sides, `width` by `height` at one end and `taper` of
## that at the other.
func _bar(s: Sculptor, from: Vector3, to: Vector3, width: float, height: float, paint: Callable, taper := 1.0) -> void:
	var along := (to - from).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.FORWARD).normalized()
	var up := side.cross(along)
	var rings := []
	for end: Array in [[from, 1.0], [to, taper]]:
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(0.5, -1), Vector2(1, 0), Vector2(0.5, 1), Vector2(-0.5, 1), Vector2(-1, 0), Vector2(-0.5, -1)]:
			ring.append(end[0] + (side * corner.x * width + up * corner.y * height) * end[1] / 2.0)
		rings.append([ring, NONE])
	s.loft(rings, paint)


## A shape drawn from the front, `depth` thick, with its back a little smaller.
func _plate(s: Sculptor, outline: PackedVector2Array, middle: Vector3, depth: float, paint: Callable, back := 0.92) -> void:
	var front := PackedVector3Array()
	var rear := PackedVector3Array()
	for p in outline:
		front.append(middle + Vector3(p.x, p.y, -depth / 2.0))
		rear.append(middle + Vector3(p.x * back, p.y * back, depth / 2.0))
	s.loft([[front, NONE], [rear, NONE]], paint)


## A rectangle with its corners cut off.
static func _cut_corners(half: Vector2, cut: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(half.x - cut, -half.y), Vector2(half.x, -half.y + cut), Vector2(half.x, half.y - cut), Vector2(half.x - cut, half.y),
		Vector2(-half.x + cut, half.y), Vector2(-half.x, half.y - cut), Vector2(-half.x, -half.y + cut), Vector2(-half.x + cut, -half.y)])


## A stack of octagons: rows are [height, half width].
func _turned(s: Sculptor, rows: Array, paint: Callable, middle := Vector2.ZERO) -> void:
	var rings := []
	for row: Array in rows:
		var ring := Sculptor.octagon(row[0], row[1], row[1], row[1])
		for i in ring.size():
			ring[i] += Vector3(middle.x, 0, middle.y)
		rings.append([ring, NONE])
	s.loft(rings, paint)


# --- Objects ---

func _traffic_light(s: Sculptor) -> void:
	var steel := _metal(STEEL, 0.6)
	_turned(s, [[0.0, 0.27], [0.12, 0.27], [0.34, 0.14], [0.9, 0.115], [5.1, 0.08], [5.2, 0.04]], steel)
	# The arm rises a little to an elbow, then runs level over the lanes.
	_bar(s, Vector3(0, 4.3, 0), Vector3(1.3, 4.95, 0), 0.15, 0.15, steel, 0.9)
	_bar(s, Vector3(1.2, 4.93, 0), Vector3(5.1, 5.0, 0), 0.135, 0.135, steel, 0.75)
	for at: Vector3 in [Vector3(4.75, 4.6, -0.08), Vector3(2.7, 4.57, -0.08), Vector3(0, 2.9, -0.27)]:
		_signal_head(s, at)
	# The control box on the pole.
	_plate(s, _cut_corners(Vector2(0.17, 0.26), 0.05), Vector3(0, 1.35, 0.2), 0.2, _metal(STEEL, 0.75, 0.0))


func _signal_head(s: Sculptor, at: Vector3) -> void:
	var lights := [[0.36, "e0342b", "ff8a6e"], [0.0, "e8a51f", "ffd97a"], [-0.36, "2fae5f", "90f0a8"]]
	var housing := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.9:
			for light: Array in lights:
				var off := Vector2(p.x - at.x, p.y - at.y - light[0]).abs()
				# An eight-sided lens with a glint.
				if maxf(maxf(off.x, off.y), (off.x + off.y) * 0.72) < 0.125:
					return Color(light[2]) if p.x > at.x + 0.01 and p.y - at.y - light[0] > 0.03 else Color(light[1])
			return _shade(DARK_STEEL, 0.3, noise)
		return _shade(SIGNAL_YELLOW, 0.6 + n.y * 0.3, noise)
	_plate(s, _cut_corners(Vector2(0.24, 0.60), 0.09), at, 0.32, housing, 0.8)
	# A slanted hood over each lens.
	var hood := _plain(SIGNAL_YELLOW, 0.5)
	for light: Array in lights:
		var y: float = at.y + light[0] + 0.15
		var z := at.z - 0.15
		s.spike(PackedVector3Array([Vector3(at.x - 0.15, y - 0.05, z), Vector3(at.x - 0.08, y + 0.03, z), Vector3(at.x + 0.08, y + 0.03, z), Vector3(at.x + 0.15, y - 0.05, z)]),
				Vector3(at.x, y + 0.01, z - 0.2), NONE, hood)


func _stop_sign(s: Sculptor) -> void:
	_bar(s, Vector3.ZERO, Vector3(0, 2.75, 0), 0.09, 0.09, _metal(STEEL, 0.7, 0.25))
	var middle := Vector3(0, 2.35, 0)
	var size := 0.5
	var face := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z > -0.5:
			return _shade(STEEL, 0.7, noise)
		var at := Vector2(p.x, p.y).abs()
		if maxf(maxf(at.x, at.y), (at.x + at.y) / sqrt(2.0)) > size - 0.055:
			return _shade(WHITE, 0.75, noise)
		if _in_word("STOP", _read_at(p, Vector3.ZERO) * Vector2(1.0, 0.5)):
			return _shade(WHITE, 0.95, noise)
		if _blotch(p, 11.0, 5.0) > 0.8:
			return _shade(RUST, 0.6, noise, 0.8)
		return _shade(RED, 0.65, noise)
	var from := s.mark()
	_plate(s, _cut_corners(Vector2(size, size), size * (2.0 - sqrt(2.0))), Vector3.ZERO, 0.05, face, 0.97)
	# Leaning back a little, so it can be read from above.
	s.transform_from(from, Transform3D(Basis(Vector3.RIGHT, 0.2), middle + Vector3(0, 0, -0.08)))


func _street_light(s: Sculptor) -> void:
	var steel := _metal(STEEL, 0.4)
	_turned(s, [[0.0, 0.22], [0.1, 0.22], [0.3, 0.12], [0.8, 0.10], [5.2, 0.065]], steel)
	_bar(s, Vector3(0, 5.1, 0.02), Vector3(0, 5.75, -0.75), 0.12, 0.12, steel, 0.85)
	_bar(s, Vector3(0, 5.72, -0.68), Vector3(0, 5.85, -1.75), 0.10, 0.10, steel, 0.9)
	# A flat, faceted head with the lens underneath.
	var head := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y < -0.6 and p.z < -1.75:
			return _shade(LAMP, 0.6, noise, 0.5)
		return _shade(STEEL, 0.65 + n.y * 0.2, noise)
	var rings := []
	for row: Array in [[-1.6, 0.06, 5.82, 0.05], [-1.85, 0.19, 5.84, 0.10], [-2.35, 0.17, 5.86, 0.09], [-2.6, 0.08, 5.86, 0.04]]:
		rings.append([PackedVector3Array([
			Vector3(row[1] * 0.6, row[2] - row[3], row[0]), Vector3(row[1], row[2], row[0]), Vector3(row[1] * 0.5, row[2] + row[3], row[0]),
			Vector3(-row[1] * 0.5, row[2] + row[3], row[0]), Vector3(-row[1], row[2], row[0]), Vector3(-row[1] * 0.6, row[2] - row[3], row[0])]), NONE])
	s.loft(rings, head)


## A wooden pole 12 high, weathered gray, with a crossarm along X for cables that run along
## Z. PowerLines.HOOKS says where those hang.
func _power_pole(s: Sculptor) -> void:
	var timber := func(p: Vector3, n: Vector3, noise: float) -> Color:
		# Long cracks, and tar soaked up from the ground.
		var angle := atan2(p.x, p.z)
		var grain := _noise.get_noise_3d(angle * 22.0, p.y * 2.2, 5.0)
		var light := 0.55 + grain * 0.55 + n.x * 0.08 - 0.3 * clampf(1.0 - p.y / 2.2, 0.0, 1.0)
		# A metal tag with the pole's number.
		if n.z < -0.9 and absf(p.y - 2.1) < 0.09 and absf(p.x) < 0.06:
			return _shade(STEEL, 0.8, noise)
		return _shade(POLE, light, noise)
	_turned(s, [[0.0, 0.21], [6.0, 0.175], [12.0, 0.13], [12.06, 0.09]], timber)
	_arm(s, Vector3(1, 0, 0), 11.35, -0.17)
	_insulator(s, Vector3(0, 12.06, 0))
	# The clamps of the three lower cables, on the side they pass.
	var steel := _metal(DARK_STEEL, 0.7, 0.0)
	for y: float in [9.5, 8.3, 7.8]:
		for x: float in [-1.0, 1.0]:
			_bar(s, Vector3(x * 0.1, y, 0), Vector3(x * 0.22, y, 0), 0.09, 0.11, steel)
	# A ground wire in its plastic guard.
	_bar(s, Vector3(0.0, 0.0, 0.2), Vector3(0.0, 2.6, 0.195), 0.06, 0.05, _plain(STEEL, 0.75))


## A crossarm with its two braces and an insulator at each end. `off` is how far in
## front of the pole's middle it is bolted on.
func _arm(s: Sculptor, along: Vector3, height: float, off: float) -> void:
	var front := along.cross(Vector3.UP) * off
	var middle := Vector3(0, height, 0) + front
	_bar(s, middle - along * 1.28, middle + along * 1.28, 0.13, 0.15, _planks_along(along))
	var steel := _metal(STEEL, 0.5, 0.0)
	for side: float in [-1.0, 1.0]:
		_bar(s, middle + along * side * 0.75 - Vector3(0, 0.05, 0), Vector3(0, height - 0.75, 0) + front * 0.9, 0.04, 0.05, steel)
		_insulator(s, middle + along * side * 1.12 + Vector3(0, 0.05, 0))


func _planks_along(along: Vector3) -> Callable:
	return func(p: Vector3, n: Vector3, noise: float) -> Color:
		return _shade(POLE, 0.6 + n.y * 0.2 + _noise.get_noise_3d(p.dot(along) * 2.0, p.y * 26.0, 9.0) * 0.4, noise)


## A pin with a brown ceramic bell on it, 0.32 high.
func _insulator(s: Sculptor, foot: Vector3) -> void:
	var from := s.mark()
	_turned(s, [[0.0, 0.03], [0.1, 0.03]], _plain(STEEL, 0.5))
	_turned(s, [[0.09, 0.085], [0.15, 0.07], [0.2, 0.09], [0.26, 0.055], [0.32, 0.05]], _plain(CERAMIC, 0.6, 0.5))
	s.transform_from(from, Transform3D(Basis.IDENTITY, foot))


## Two gray cans, one on each side of the pole.
func _transformers(s: Sculptor) -> void:
	var can := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y < 10.05 and _blotch(p, 9.0, 4.0) > 0.62:
			return _shade(RUST, 0.5, noise, 0.7)
		return _shade(STEEL, 0.68 + n.y * 0.2 + n.x * 0.06, noise)
	var steel := _metal(DARK_STEEL, 0.7, 0.0)
	for side: float in [-1.0, 1.0]:
		var middle := Vector2(side * 0.56, 0.0)
		_turned(s, [[9.85, 0.24], [9.95, 0.29], [10.6, 0.29], [10.66, 0.31], [10.74, 0.31], [10.82, 0.16]], can, middle)
		for y: float in [10.05, 10.5]:
			_bar(s, Vector3(side * 0.12, y, 0), Vector3(side * 0.32, y, 0), 0.1, 0.08, steel)
		# The bushing on its lid, and the wire up to the crossarm.
		var from := s.mark()
		_turned(s, [[0.0, 0.05], [0.08, 0.07], [0.16, 0.045], [0.24, 0.03]], _plain(CERAMIC, 0.6, 0.5))
		s.transform_from(from, Transform3D(Basis.IDENTITY, Vector3(side * 0.56, 10.8, 0)))
		_bar(s, Vector3(side * 0.56, 11.0, 0), Vector3(side * 1.05, 11.5, 0), 0.03, 0.03, _plain(DARK_STEEL, 0.4))


## A second crossarm below the first, for cables that leave to the side. Its middle
## cable hangs on the pole itself.
func _side_arm(s: Sculptor) -> void:
	_arm(s, Vector3(0, 0, 1), 10.25, 0.17)


func _bus_sign(s: Sculptor, middle: Vector3) -> void:
	var face := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if absf(n.z) < 0.5:
			return _shade(STEEL, 0.6, noise)
		# The same on both sides, the right way round on each.
		var at := _read_at(p, middle)
		if n.z > 0.0:
			at.x = -at.x
		if absf(at.x) > 10.5 or absf(at.y) > 15.5:
			return _shade(WHITE, 0.8, noise)
		if _in_picture(BUS, at + Vector2(0, 4), 2) or _in_word("BUS", at - Vector2(0, 11)):
			return _shade(WHITE, 0.95, noise)
		return _shade(BLUE, 0.65, noise)
	_plate(s, _cut_corners(Vector2(0.35, 0.51), 0.085), middle, 0.05, face, 1.0)


func _bus_stop(s: Sculptor) -> void:
	_bar(s, Vector3.ZERO, Vector3(0, 3.0, 0), 0.09, 0.09, _metal(STEEL, 0.65, 0.25))
	var from := s.mark()
	_bus_sign(s, Vector3.ZERO)
	s.transform_from(from, Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 2.55, -0.08)))


## 3.6 long and 1.4 deep, open towards -Z.
func _bus_shelter(s: Sculptor) -> void:
	var frame := _metal(DARK_STEEL, 0.6, 0.2, 0.82)
	for x: float in [-1.7, 1.7]:
		_bar(s, Vector3(x, 0, 0.6), Vector3(x, 2.3, 0.6), 0.1, 0.1, frame)
		_bar(s, Vector3(x, 0, -0.35), Vector3(x, 2.5, -0.5), 0.1, 0.1, frame)
	_bar(s, Vector3(0, 0, 0.6), Vector3(0, 2.3, 0.6), 0.07, 0.07, frame)
	for y: float in [0.3, 2.2]:
		_bar(s, Vector3(-1.7, y, 0.6), Vector3(1.7, y, 0.6), 0.07, 0.07, frame)
	# Glass is every other pixel, with streaks of light and a crack.
	var glass := func(p: Vector3, _n: Vector3, noise: float) -> Color:
		var x := floori((p.x + p.z) * PixelSize.PER_UNIT)
		var y := floori(p.y * PixelSize.PER_UNIT)
		if absf(p.y - 1.1 - absf(fposmod(p.x * 2.3, 1.2) - 0.6) * 0.9) < 0.013 and p.x > 0.4:
			return _shade(WHITE, 0.9, noise)
		if posmod(x + y, 34) < 5:
			return Color(GLASS[1]) if (x + y) % 2 == 0 else Color(0, 0, 0, 0)
		return Color(GLASS[0]) if x % 2 == 0 and y % 2 == 0 else Color(0, 0, 0, 0)
	for x: float in [-0.85, 0.85]:
		_plate(s, _cut_corners(Vector2(0.8, 0.92), 0.02), Vector3(x, 1.25, 0.6), 0.02, glass, 1.0)
	# A poster at one end.
	var poster := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if absf(n.x) < 0.5 or absf(p.z - 0.1) > 0.34 or absf(p.y - 1.25) > 0.72:
			return _shade(DARK_STEEL, 0.5, noise)
		if _blotch(p, 7.0, 9.0) > 0.72:
			return _shade(WHITE, 0.3, noise) # torn
		return _shade(RED, 0.5, noise) if p.y > 1.0 + (p.z - 0.1) * 0.9 else _shade(LAMP, 0.4, noise)
	var from := s.mark()
	_plate(s, _cut_corners(Vector2(0.42, 0.8), 0.06), Vector3.ZERO, 0.08, func(p: Vector3, n: Vector3, noise: float) -> Color:
		return poster.call(Vector3(0, p.y + 1.25, p.x + 0.1), Vector3(n.z, n.y, n.x), noise), 1.0)
	s.transform_from(from, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(1.7, 1.25, 0.1)))
	# The roof slopes down to the back, with its long edges cut at an angle.
	var roof := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if absf(n.y) < 0.5 or absf(p.z + 0.62) < 0.05:
			return _shade(BLUE, 0.7, noise)
		if absf(fposmod(p.x + 0.45, 0.9) - 0.45) < 0.03:
			return _shade(STEEL, 0.3, noise)
		if _blotch(p, 5.0, 2.0) > 0.74:
			return _shade(RUST, 0.5, noise, 0.8)
		return _shade(STEEL, 0.62, noise)
	var under := PackedVector3Array([Vector3(1.9, 2.52, -0.6), Vector3(1.9, 2.28, 0.6), Vector3(1.7, 2.25, 0.75), Vector3(-1.7, 2.25, 0.75),
		Vector3(-1.9, 2.28, 0.6), Vector3(-1.9, 2.52, -0.6), Vector3(-1.7, 2.55, -0.8), Vector3(1.7, 2.55, -0.8)])
	var over := PackedVector3Array()
	for p in under:
		over.append(Vector3(p.x * 0.97, p.y + 0.12, p.z * 0.95))
	s.loft([[under, NONE], [over, NONE]], roof)
	# A bench along the back.
	_bar(s, Vector3(-1.4, 0.52, 0.3), Vector3(1.1, 0.52, 0.3), 0.42, 0.07, _planks(WOOD, 0.3))
	for x: float in [-1.1, 0.8]:
		_bar(s, Vector3(x, 0, 0.35), Vector3(x, 0.5, 0.3), 0.07, 0.07, frame)


## Boards running along X, `width` deep each.
func _planks(palette: Array, light: float) -> Callable:
	return func(p: Vector3, n: Vector3, noise: float) -> Color:
		var grain := sin(p.x * 9.0 + floorf(p.z * 9.0) * 2.0) * 0.12
		return _shade(palette, light + 0.2 + n.y * 0.2 + grain, noise, 0.35)


func _hydrant(s: Sculptor) -> void:
	var red := _metal(RED, 0.6, 0.12, 0.8)
	var cap := _metal(WHITE, 0.5, 0.0, 0.8)
	_turned(s, [[0.0, 0.22], [0.07, 0.22], [0.09, 0.145], [0.52, 0.135], [0.55, 0.19], [0.61, 0.19]], red)
	_turned(s, [[0.61, 0.165], [0.72, 0.14], [0.80, 0.07], [0.81, 0.045], [0.88, 0.04]], cap)
	for side: float in [-1.0, 1.0]:
		_bar(s, Vector3(side * 0.10, 0.43, 0), Vector3(side * 0.22, 0.43, 0), 0.14, 0.14, red)
		_bar(s, Vector3(side * 0.21, 0.43, 0), Vector3(side * 0.27, 0.43, 0), 0.17, 0.17, cap, 0.8)
	_bar(s, Vector3(0, 0.38, -0.10), Vector3(0, 0.38, -0.22), 0.19, 0.19, red)
	_bar(s, Vector3(0, 0.38, -0.21), Vector3(0, 0.38, -0.28), 0.23, 0.23, cap, 0.8)


func _bench(s: Sculptor) -> void:
	var iron := _metal(DARK_STEEL, 0.55, 0.1, 0.82)
	for x: float in [-0.75, 0.75]:
		_bar(s, Vector3(x, 0, -0.28), Vector3(x, 0.46, -0.2), 0.07, 0.07, iron)
		_bar(s, Vector3(x, 0, 0.3), Vector3(x, 0.44, 0.16), 0.07, 0.07, iron)
		_bar(s, Vector3(x, 0.40, 0.16), Vector3(x, 0.98, 0.36), 0.07, 0.07, iron)
		_bar(s, Vector3(x, 0.43, -0.26), Vector3(x, 0.43, 0.2), 0.06, 0.05, iron)
	for i in 3:
		var z := -0.2 + i * 0.17
		_bar(s, Vector3(-0.95, 0.49, z), Vector3(0.95, 0.49, z), 0.15, 0.06, _planks(WOOD, 0.35 + 0.08 * (i % 2)))
	for i in 2:
		var up := Vector3(0, 0.66 + i * 0.22, 0.21 + i * 0.076)
		_bar(s, up + Vector3(-0.95, 0, 0), up + Vector3(0.95, 0, 0), 0.06, 0.17, _planks(WOOD, 0.45 - 0.08 * i))


func _mailbox(s: Sculptor) -> void:
	var blue := _metal(BLUE, 0.55, 0.0, 0.8)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_bar(s, Vector3(corner.x * 0.26, 0, corner.y * 0.24), Vector3(corner.x * 0.24, 0.24, corner.y * 0.22), 0.07, 0.07, _metal(DARK_STEEL, 0.5, 0.1))
	var body := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.9:
			var at := _read_at(p, Vector3(0, 0.66, 0))
			if _in_word("MAIL", at):
				return _shade(WHITE, 0.95, noise)
			if absf(at.y - 6.0) < 1.0 and absf(at.x) < 9.0:
				return _shade(RED, 0.7, noise)
		if absf(n.x) > 0.9 and absf(p.y - 0.75) < 0.09 and absf(p.z) < 0.2:
			return _shade(WHITE, 0.7, noise)
		return blue.call(p, n, noise)
	# Seen from the side: a box with a lid of four flat faces.
	var outline := [Vector2(-0.30, 0.2), Vector2(0.30, 0.2), Vector2(0.30, 0.98), Vector2(0.23, 1.17), Vector2(0.09, 1.28), Vector2(-0.09, 1.28), Vector2(-0.23, 1.17), Vector2(-0.30, 0.98)]
	var rings := []
	for row: Array in [[-0.33, 0.93], [-0.29, 1.0], [0.29, 1.0], [0.33, 0.93]]:
		var ring := PackedVector3Array()
		for p: Vector2 in outline:
			ring.append(Vector3(row[0], 0.7 + (p.y - 0.7) * row[1], p.x * row[1]))
		rings.append([ring, NONE])
	s.loft(rings, body)
	# The pull-down door's handle and its lip.
	_bar(s, Vector3(-0.2, 1.06, -0.30), Vector3(0.2, 1.06, -0.30), 0.05, 0.07, _plain(STEEL, 0.7))


## A city trash can: a slatted steel basket, wider at the top, with a bag's edge
## showing under a rim and litter on top.
func _trash_can(s: Sculptor) -> void:
	var green := _metal(GREEN, 0.6, 0.12, 0.8)
	var slats := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if absf(n.y) > 0.8:
			return _shade(DARK_STEEL, 0.4, noise)
		# Gaps between upright slats show the dark bag inside.
		var around := absf(p.x) if absf(n.z) > absf(n.x) else absf(p.z)
		if p.y > 0.16 and p.y < 0.86 and fposmod(around * PixelSize.PER_UNIT, 4.0) < 1.3 and absf(p.y - 0.5) > 0.04:
			return _shade(DARK_STEEL, 0.15, noise)
		return green.call(p, n, noise)
	_turned(s, [[0.0, 0.23], [0.1, 0.25], [0.88, 0.31]], slats)
	_turned(s, [[0.86, 0.35], [0.95, 0.35], [0.98, 0.31]], green)
	# The heap inside, lower at its edge.
	var bag := func(p: Vector3, n: Vector3, noise: float) -> Color:
		return _shade(DARK_STEEL, 0.35 + n.y * 0.2 + (_blotch(p, 9.0, 4.0) - 0.5), noise)
	_turned(s, [[0.96, 0.28], [1.04, 0.2], [1.09, 0.08]], bag)
	_bar(s, Vector3(-0.12, 1.02, -0.12), Vector3(0.06, 1.12, -0.03), 0.1, 0.1, _plain(WHITE, 0.6), 0.85) # a cup
	_bar(s, Vector3(0.1, 1.04, 0.14), Vector3(-0.08, 1.09, 0.08), 0.17, 0.05, _plain(WOOD, 0.6)) # cardboard
	_bar(s, Vector3(0.14, 1.03, -0.06), Vector3(0.19, 1.1, 0.06), 0.08, 0.08, _plain(RED, 0.7), 0.95) # a can


# --- In backyards ---

## A round table, or as round as eight sides make it, with four chairs. One has been
## knocked askew.
func _patio_table(s: Sculptor) -> void:
	var iron := _metal(DARK_STEEL, 0.6, 0.12, 0.8)
	_turned(s, [[0.0, 0.26], [0.05, 0.24], [0.08, 0.06], [0.7, 0.05]], iron)
	var top := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y > 0.5 and maxf(maxf(absf(p.x), absf(p.z)), (absf(p.x) + absf(p.z)) * 0.72) < 0.1:
			return _shade(DARK_STEEL, 0.2, noise)
		return _planks(WOOD, 0.45).call(p, n, noise)
	_turned(s, [[0.7, 0.58], [0.78, 0.62]], top)
	for i in 4:
		var from := s.mark()
		for x: float in [-0.2, 0.2]:
			_bar(s, Vector3(x, 0, -0.2), Vector3(x, 0.42, -0.18), 0.05, 0.05, iron)
			_bar(s, Vector3(x, 0, 0.22), Vector3(x, 0.95, 0.27), 0.05, 0.05, iron)
		_bar(s, Vector3(0, 0.44, -0.23), Vector3(0, 0.44, 0.23), 0.5, 0.06, _planks(WOOD, 0.4))
		for y: float in [0.66, 0.86]:
			_bar(s, Vector3(-0.23, y, 0.25), Vector3(0.23, y, 0.25), 0.05, 0.13, _planks(WOOD, 0.45))
		var askew := 0.5 if i == 1 else 0.0
		s.transform_from(from, Transform3D(Basis(Vector3.UP, i * PI / 2.0), Vector3.ZERO) * Transform3D(Basis(Vector3.UP, askew), Vector3(0.0, 0.0, 0.88 + askew * 0.1)))


## Two bent rails and the top steps, at the edge of a pool. The water is behind it.
func _pool_ladder(s: Sculptor) -> void:
	var steel := _plain(STEEL, 0.85)
	for x: float in [-0.3, 0.3]:
		_bar(s, Vector3(x, 0, -0.45), Vector3(x, 0.72, -0.4), 0.07, 0.07, steel)
		_bar(s, Vector3(x, 0.7, -0.42), Vector3(x, 0.86, -0.15), 0.07, 0.07, steel)
		_bar(s, Vector3(x, 0.86, -0.17), Vector3(x, 0.66, 0.14), 0.07, 0.07, steel)
		_bar(s, Vector3(x, 0.7, 0.13), Vector3(x, 0.02, 0.17), 0.07, 0.07, steel)
	_bar(s, Vector3(-0.3, 0.14, 0.17), Vector3(0.3, 0.14, 0.17), 0.14, 0.05, steel)


## A raised bed of planks with rows of something growing in it, a little gone wild.
func _garden(s: Sculptor, what: String) -> void:
	var side := _planks(WOOD, 0.35)
	for z: float in [-0.56, 0.56]:
		_bar(s, Vector3(-1.3, 0.17, z), Vector3(1.3, 0.17, z), 0.08, 0.34, side)
	for x: float in [-1.26, 1.26]:
		_bar(s, Vector3(x, 0.17, -0.56), Vector3(x, 0.17, 0.56), 0.08, 0.34, side)
	var soil := PackedVector3Array([Vector3(-1.24, 0.27, -0.54), Vector3(1.24, 0.27, -0.54), Vector3(1.24, 0.27, 0.54), Vector3(-1.24, 0.27, 0.54)])
	s.face(soil, Vector3.ZERO, func(p: Vector3, _n: Vector3, noise: float) -> Color: return _shade(SOIL, 0.35 + 0.3 * float(fposmod(p.z, 0.36) < 0.18), noise, 0.6))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(what)
	match what:
		"greens":
			for i in 12:
				_leafy(s, Vector3(-1.02 + (i % 6) * 0.41, 0.26, -0.27 + (i / 6) * 0.54), rng.randf_range(0.2, 0.27), rng)
		"tomatoes":
			for i in 6:
				var foot := Vector3(-0.85 + (i % 3) * 0.85, 0.26, -0.27 + (i / 3) * 0.54)
				var height := rng.randf_range(0.75, 1.05)
				_bar(s, foot, foot + Vector3(0, height + 0.12, 0), 0.04, 0.04, _plain(WOOD, 0.7))
				var fruit := func(p: Vector3, n: Vector3, noise: float) -> Color:
					return _shade(RED, 0.8, noise) if _blotch(p, 22.0, 6.0) > 0.68 else _shade(LEAVES, 0.45 + n.y * 0.25, noise, 0.5)
				_turned(s, [[0.32, 0.1], [0.45, 0.2], [0.26 + height * 0.7, 0.17], [0.26 + height, 0.04]], fruit, Vector2(foot.x, foot.z))
		"flowers":
			var petals := [["b8872a", "dcae3c", "f0cf62"], ["8a2f4a", "b8496a", "d77a94"], ["c9c8c0", "e2e1da", "f2f1ea"], ["6a4a94", "8c6bb8", "ad92d2"]]
			for i in 12:
				var foot := Vector3(-1.05 + (i % 6) * 0.42 + rng.randf_range(-0.05, 0.05), 0.26, -0.27 + (i / 6) * 0.54 + rng.randf_range(-0.08, 0.08))
				var height := rng.randf_range(0.25, 0.5)
				# Four leaves drawn to a stem, and the petals an open cup on it.
				var stem := foot + Vector3(0, height, 0)
				s.spike(_square(foot, 0.13), stem, NONE, _plain(LEAVES, 0.5, 0.5))
				var colors: Array = petals[rng.randi() % petals.size()]
				s.spike(_square(stem + Vector3(0, 0.04, 0), 0.14), stem - Vector3(0, 0.12, 0), NONE, _plain(colors, 0.6, 0.6))


## Four corners level around a spot.
static func _square(middle: Vector3, half: float) -> PackedVector3Array:
	return PackedVector3Array([middle + Vector3(half, 0, 0), middle + Vector3(0, 0, half), middle + Vector3(-half, 0, 0), middle + Vector3(0, 0, -half)])


## A few pointed leaves leaning out from one foot.
func _leafy(s: Sculptor, foot: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	var turn := rng.randf() * TAU
	for i in 5:
		var out := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / 5.0)
		var side := out.cross(Vector3.UP) * size * 0.35
		s.spike(PackedVector3Array([foot + out * size * 0.25 + side, foot + out * size * 0.25 - side, foot + Vector3(0, size * 0.7, 0)]),
				foot + out * size + Vector3(0, size * 0.8, 0), NONE, _plain(LEAVES, 0.5, 0.5))


# --- Saving ---

# --- Around buildings ---

## A box from its lowest corner to its highest, smaller at the top by `drawn_in` on each side.
func _slab(s: Sculptor, low: Vector3, high: Vector3, paint: Callable, drawn_in := 0.0) -> void:
	var ring := func(y: float, less: float) -> PackedVector3Array:
		return PackedVector3Array([Vector3(low.x + less, y, low.z + less), Vector3(high.x - less, y, low.z + less), Vector3(high.x - less, y, high.z - less), Vector3(low.x + less, y, high.z - less)])
	s.loft([[ring.call(low.y, 0.0), NONE], [ring.call(high.y, drawn_in), NONE]], paint)


## A steel bin as long as a small car, with ribs, pockets for the truck's fork and two
## black lids, one of them open a little.
func _dumpster(s: Sculptor) -> void:
	var green := _metal(DUMPSTER, 0.55, 0.3, 0.76)
	var body := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.8 and absf(p.x) < 0.42 and absf(p.y - 0.8) < 0.2:
			# A sticker, too worn to read.
			var at := _read_at(p, Vector3(0, 0.8, 0))
			return _shade(RED if absf(at.y) > 3.0 else WHITE, 0.6, noise, 0.6) if _blotch(p, 12.0, 8.0) < 0.66 else green.call(p, n, noise)
		return green.call(p, n, noise)
	# Seen from the side it is higher at the back.
	var side := [Vector2(-0.62, 0.14), Vector2(0.7, 0.14), Vector2(0.75, 1.5), Vector2(-0.75, 1.18)]
	var rings := []
	for x: float in [-1.3, 1.3]:
		rings.append([PackedVector3Array(side.map(func(p: Vector2) -> Vector3: return Vector3(x, p.y, p.x))), NONE])
	s.loft(rings, body)
	for x: float in [-0.95, 0.95]:
		_bar(s, Vector3(x, 0.2, -0.68), Vector3(x, 1.12, -0.78), 0.08, 0.07, green)
	for x: float in [-1.36, 1.36]:
		_slab(s, Vector3(x - 0.08, 0.55, -0.45), Vector3(x + 0.08, 0.75, 0.55), green)
		for z: float in [-0.45, 0.5]:
			_turned(s, [[0.0, 0.08], [0.16, 0.08]], _plain(DARK_STEEL, 0.3), Vector2(x * 0.85, z))
	_bar(s, Vector3(-1.34, 1.19, -0.76), Vector3(1.34, 1.19, -0.76), 0.08, 0.08, green)
	for lid: Array in [[-0.66, 0.0], [0.66, 0.22]]:
		var from := s.mark()
		_slab(s, Vector3(-0.63, 0.0, -1.52), Vector3(0.63, 0.06, 0.0), _plain(DARK_STEEL, 0.45))
		for x: float in [-0.35, 0.0, 0.35]:
			_bar(s, Vector3(x, 0.08, -1.46), Vector3(x, 0.08, -0.04), 0.07, 0.05, _plain(DARK_STEEL, 0.6))
		s.transform_from(from, Transform3D(Basis(Vector3.RIGHT, -0.2 + lid[1]), Vector3(lid[0], 1.52, 0.76)))


## Boxes under plastic on a pallet, beside an empty stack.
func _pallets(s: Sculptor) -> void:
	var boards := _planks(WOOD, 0.45)
	for row: Array in [[Vector3(-0.72, 0, 0), 1], [Vector3(0.78, 0, 0.06), 5]]:
		for i: int in row[1]:
			var at: Vector3 = row[0] + Vector3(0.03 * (i % 2), i * 0.2, 0.02 * (i % 3))
			for x: float in [-0.55, 0.0, 0.55]:
				_slab(s, at + Vector3(x - 0.05, 0.0, -0.6), at + Vector3(x + 0.05, 0.14, 0.6), boards)
			for z: float in [-0.5, -0.17, 0.17, 0.5]:
				_slab(s, at + Vector3(-0.62, 0.14, z - 0.1), at + Vector3(0.62, 0.18, z + 0.1), boards)
	var wrapped := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if absf(fposmod(p.y - 0.18, 0.42) - 0.21) > 0.19 or absf(fposmod(p.x + p.z + 0.72, 0.56) - 0.28) > 0.26:
			return _shade(WOOD, 0.25, noise)
		if _blotch(p, 5.0, 2.0) > 0.62:
			return _shade(GLASS, 0.5, noise) # the light on the plastic
		return _shade(CARDBOARD, 0.55 + n.y * 0.2, noise)
	_slab(s, Vector3(-1.3, 0.18, -0.56), Vector3(-0.14, 1.03, 0.56), wrapped, 0.02)
	_slab(s, Vector3(-1.28, 1.03, -0.54), Vector3(-0.6, 1.44, 0.3), wrapped, 0.02)


## A steel post filled with concrete, which keeps trucks off walls and doors.
func _bollard(s: Sculptor) -> void:
	_turned(s, [[0.0, 0.13], [1.12, 0.13], [1.2, 0.07]], _metal(SIGNAL_YELLOW, 0.65, 0.18, 0.76))


## An old-fashioned lamp with a round globe, as along main streets and before town halls.
func _lamp_post(s: Sculptor) -> void:
	var iron := _metal(DARK_STEEL, 0.55, 0.12, 0.84)
	_turned(s, [[0.0, 0.24], [0.14, 0.24], [0.24, 0.15], [0.7, 0.13], [0.8, 0.09], [3.5, 0.065], [3.56, 0.13], [3.66, 0.13]], iron)
	var globe := func(_p: Vector3, n: Vector3, noise: float) -> Color: return _shade(WHITE, 0.75 + n.y * 0.2, noise)
	_turned(s, [[3.66, 0.12], [3.78, 0.23], [3.98, 0.26], [4.16, 0.18], [4.22, 0.08]], globe)
	_turned(s, [[4.22, 0.06], [4.36, 0.02]], iron)


## A flag high on a white pole, hanging in folds: no wind blows here.
func _flag_pole(s: Sculptor) -> void:
	_turned(s, [[0.0, 0.3], [0.12, 0.28]], _plain(CONCRETE, 0.55))
	_turned(s, [[0.12, 0.1], [4.5, 0.08], [8.6, 0.05]], _plain(STEEL, 0.9))
	_turned(s, [[8.6, 0.09], [8.72, 0.12], [8.84, 0.05]], _plain(SIGNAL_YELLOW, 0.8))
	# From the pole out, each strip of the cloth goes the other way and hangs lower.
	var tall := 1.35
	var wide := 2.1
	const FOLDS := 6
	var cloth := func(p: Vector3, n: Vector3, noise: float, left: float, drop: float) -> Color:
		var at := Vector2(left + 0.0, 8.45 - drop - p.y) # along the cloth and down it
		if at.x < wide * 0.4 and at.y < tall * 7.0 / 13.0:
			var star := Vector2(fposmod(at.x, 0.17), fposmod(at.y, 0.17)) - Vector2.ONE * 0.085
			return _shade(WHITE, 0.8, noise) if star.length() < 0.035 else _shade(BLUE, 0.35 + n.x * 0.15, noise)
		return _shade(RED if int(at.y / tall * 13.0) % 2 == 0 else WHITE, 0.62 + n.x * 0.18, noise)
	for i in FOLDS:
		var from := Vector2(0.06 + i * 0.22, 0.1 if i % 2 == 0 else -0.1)
		var to := Vector2(0.06 + (i + 1) * 0.22, -0.1 if i % 2 == 0 else 0.1)
		if i == 0:
			from.y = 0.0
		var drops := Vector2(i, i + 1) * 0.16
		var corners := PackedVector3Array([Vector3(from.x, 8.45 - drops.x, from.y), Vector3(to.x, 8.45 - drops.y, to.y),
				Vector3(to.x, 8.45 - drops.y - tall, to.y), Vector3(from.x, 8.45 - drops.x - tall, from.y)])
		var paint := func(p: Vector3, n: Vector3, noise: float) -> Color:
			var part := (p.x - from.x) / (to.x - from.x)
			return cloth.call(p, n, noise, (i + part) * wide / FOLDS, lerpf(drops.x, drops.y, part))
		var middle := (corners[0] + corners[2]) / 2.0
		var way := (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
		s.face(corners, middle - way, paint)
		s.face(corners, middle + way, paint)


## Holds up the roofs of Shelter.
func _shelter_post(s: Sculptor) -> void:
	var steel := _metal(STEEL, 0.75, 0.25, 0.82)
	_slab(s, Vector3(-0.2, 0.0, -0.2), Vector3(0.2, 0.05, 0.2), steel)
	_slab(s, Vector3(-0.11, 0.05, -0.11), Vector3(0.11, 4.05, 0.11), steel)


func _picnic_table(s: Sculptor) -> void:
	var boards := _planks(WOOD, 0.5)
	var frame := _planks(WOOD, 0.3)
	for x: float in [-0.75, 0.75]:
		for side: float in [-1.0, 1.0]:
			_bar(s, Vector3(x, 0.0, side * 0.72), Vector3(x, 0.8, side * 0.26), 0.07, 0.12, frame)
		_bar(s, Vector3(x, 0.44, -0.85), Vector3(x, 0.44, 0.85), 0.07, 0.11, frame)
	for i in 5:
		_slab(s, Vector3(-1.15, 0.8, -0.44 + i * 0.18), Vector3(1.15, 0.86, -0.28 + i * 0.18), boards)
	for side: float in [-1.0, 1.0]:
		_slab(s, Vector3(-1.15, 0.5, side * 0.76 - 0.14), Vector3(1.15, 0.56, side * 0.76 + 0.14), boards)


## A steel frame with two swings, one hanging by one chain.
func _swings(s: Sculptor) -> void:
	var blue := _metal(BLUE, 0.75, 0.3, 0.74)
	var chain := _plain(STEEL, 0.6)
	for x: float in [-2.0, 2.0]:
		for z: float in [-0.95, 0.95]:
			_bar(s, Vector3(x * 1.08, 0.0, z), Vector3(x, 2.85, 0.0), 0.1, 0.1, blue)
		_bar(s, Vector3(x * 1.05, 0.95, -0.63), Vector3(x * 1.05, 0.95, 0.63), 0.07, 0.07, blue)
	_bar(s, Vector3(-2.1, 2.85, 0.0), Vector3(2.1, 2.85, 0.0), 0.12, 0.12, blue)
	for x: float in [-0.95, 0.95]:
		for side: float in [-0.24, 0.24]:
			var foot := Vector3(x + side, 0.55, 0.0)
			if x > 0.0 and side > 0.0:
				foot = Vector3(x + side, 0.95, 0.05) # broken off
			_bar(s, foot, Vector3(x + side, 2.82, 0.0), 0.035, 0.035, chain)
	_bar(s, Vector3(-1.22, 0.53, 0.0), Vector3(-0.68, 0.53, 0.0), 0.2, 0.05, _plain(DARK_STEEL, 0.6))
	_bar(s, Vector3(0.71, 0.55, 0.0), Vector3(0.8, 0.08, 0.03), 0.2, 0.05, _plain(DARK_STEEL, 0.6))


## A tower with a roof, a slide down one side and a ladder up the other.
func _play_set(s: Sculptor) -> void:
	var blue := _metal(BLUE, 0.8, 0.0, 0.86)
	var yellow := _plain(SIGNAL_YELLOW, 0.75, 0.4)
	for x: float in [-0.75, 0.75]:
		for z: float in [-0.75, 0.75]:
			_slab(s, Vector3(x - 0.08, 0.0, z - 0.08), Vector3(x + 0.08, 3.0, z + 0.08), blue)
	_slab(s, Vector3(-0.8, 1.42, -0.8), Vector3(0.8, 1.52, 0.8), _plain(DARK_STEEL, 0.7))
	# Panels with a round window, but not where the slide and the ladder are.
	for z: float in [-0.76, 0.76]:
		_slab(s, Vector3(-0.68, 1.52, z - 0.03), Vector3(0.68, 2.2, z + 0.03), func(p: Vector3, n: Vector3, noise: float) -> Color:
			return _shade(DARK_STEEL, 0.4, noise) if Vector2(p.x, p.y - 1.88).length() < 0.2 and absf(n.z) > 0.8 else yellow.call(p, n, noise))
	var roof := PackedVector3Array([Vector3(-1.0, 3.0, -1.0), Vector3(1.0, 3.0, -1.0), Vector3(1.0, 3.0, 1.0), Vector3(-1.0, 3.0, 1.0)])
	s.spike(roof, Vector3(0.0, 3.85, 0.0), NONE, _plain(RED, 0.7, 0.4))
	# The slide goes down +X, level at its end.
	var steps := [Vector2(0.8, 1.52), Vector2(1.1, 1.45), Vector2(2.7, 0.42), Vector2(3.2, 0.32)]
	for i in range(1, steps.size()):
		var a: Vector2 = steps[i - 1]
		var b: Vector2 = steps[i]
		_bar(s, Vector3(a.x, a.y, 0.0), Vector3(b.x, b.y, 0.0), 0.72, 0.06, yellow)
		for z: float in [-0.36, 0.36]:
			_bar(s, Vector3(a.x, a.y + 0.12, z), Vector3(b.x, b.y + 0.12, z), 0.07, 0.24, yellow)
	_bar(s, Vector3(2.9, 0.0, 0.0), Vector3(2.9, 0.34, 0.0), 0.1, 0.1, blue)
	for z: float in [-0.3, 0.3]:
		_bar(s, Vector3(-1.25, 0.0, z), Vector3(-0.78, 2.2, z), 0.06, 0.06, blue)
	for i in 5:
		var up := 0.25 + i * 0.28
		_bar(s, Vector3(-1.25 + up * 0.2136, up, -0.3), Vector3(-1.25 + up * 0.2136, up, 0.3), 0.06, 0.06, blue)


func _save(names: Array[String], meshes: Array[ArrayMesh], image: Image) -> void:
	image.save_png("res://map/street/street_objects.png")
	var material := StandardMaterial3D.new()
	material.resource_name = "street_objects"
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.roughness = 0.95
	var scene := Node3D.new()
	scene.name = "StreetObjects"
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
		error = document.write_to_filesystem(state, "res://map/street/street_objects.glb")
	print("made res://map/street/street_objects.glb" if error == OK else "FAILED: %s" % error_string(error))
	scene.free()
