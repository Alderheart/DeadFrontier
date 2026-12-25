extends SceneTree
## Makes the broken-down cars in res://map/street/cars.glb: a sedan, a pickup
## truck, an SUV, a minivan and a sports car, and three of them crashed. Also
## makes clean ones in clean_cars.glb, for vehicles that work. Run:
##   tools/godot.sh --script res://tools/make_cars.gd
##   tools/godot.sh --import
##
## Like the street objects, they are flat-faced and share one pixel-art texture,
## cars.png. The bodywork is painted in greys with half its alpha, which tells
## map/street/car.gdshader to tint it, so one model comes in every color.
##
## The clean ones have their own texture, clean_cars.png, and each has its four
## wheels as children, with their origins at the hubs, so they can turn and steer.
##
## The lid of each trunk is a mesh of its own, called after its car ("SedanTrunk"): a hatch
## on an SUV and a minivan, and the tailgate on a pickup. It lies closed, just proud of the
## bodywork, so that the game can highlight it.
##
## Each car stands on the origin and faces -Z. Sizes are world units: about a
## quarter over life size, to match the player and the doubled streets. The
## sizes in Cars.SOLIDS go with them.

const Sculptor := preload("res://tools/model_sculptor.gd")

# Pixel-art palettes, dark to light.
const PAINT := ["989898", "b6b6b6", "cecece", "e4e4e4", "f8f8f8"]
const TRIM := ["121416", "1b1e21", "272b2f", "363b40"]
const TIRE := ["0f1011", "191a1c", "242628"]
const STEEL := ["3a3f45", "565d64", "757d84", "959da2", "b4babd"]
const RUST := ["37211a", "4a2b1e", "5f3825", "74482e"]
const GLASS := ["10171c", "18232a", "22323b", "324752"]
const SHINE := ["5d7884", "86a0aa"]
const LAMP := ["a9a795", "cfcdb8", "eeecd9"]
const RED := ["4f0f10", "7c1918", "a32622"]
const PLATE := ["b5b7b0", "d6d8cf"]
const BED := ["1d1f21", "282b2e", "34383b"]
const SOOT := ["0e0e0f", "18181a", "242325"]

const NONE := {}
## Says "tint this" to the shader. See map/street/car.gdshader.
const TINTED := 0.5

## How worn a car is.
const CLEAN := -1.0
const STOPPED := 0.0
const CRASHED := 1.0

var _noise := FastNoiseLite.new()
## Rust and dirt gather below this height. Lower cars set it lower.
var _grime := 0.62
## Clean cars leave their wheels off, and list them here instead: [place, radius, width].
var _hubs: Array[Array] = []
## Makes the lid of the car being made, and where that car has come to lie.
var _lid := Callable()
var _lies := Transform3D.IDENTITY


func _init() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.25
	_make("res://map/street/cars", {
		"Sedan": _sedan.bind(STOPPED), "Pickup": _pickup.bind(STOPPED), "SUV": _suv.bind(STOPPED),
		"Minivan": _minivan.bind(STOPPED), "SportsCar": _sports_car.bind(STOPPED),
		"CrashedSedan": _sedan.bind(CRASHED), "CrashedPickup": _pickup.bind(CRASHED), "CrashedSUV": _suv.bind(CRASHED),
	})
	_make("res://map/street/clean_cars", {
		"Sedan": _sedan.bind(CLEAN), "Pickup": _pickup.bind(CLEAN), "SUV": _suv.bind(CLEAN),
		"Minivan": _minivan.bind(CLEAN), "SportsCar": _sports_car.bind(CLEAN),
	})
	quit()


## Makes some cars that share a texture, as `path`.glb and `path`.png.
func _make(path: String, cars: Dictionary) -> void:
	var s := Sculptor.new()
	s.atlas_width = 1024
	s.any_height = true
	s.see_through = true
	var names: Array[String] = []
	var starts: Array[int] = []
	var hubs := {}
	for car: String in cars:
		_grime = 0.62
		_hubs = []
		_lies = Transform3D.IDENTITY
		names.append(car)
		starts.append(s.mark())
		cars[car].call(s)
		if _hubs.is_empty():
			s.drop_undersides(starts[-1], 0.6)
		else:
			# One wheel does for all four.
			names.append(car + "Wheel")
			starts.append(s.mark())
			hubs[car] = _hubs
			_add_wheel(s, Vector3.ZERO, _hubs[0][1], _hubs[0][2])
		names.append(car + "Trunk")
		starts.append(s.mark())
		_lid.call(s)
		s.transform_from(starts[-1], _lies)
	var made := s.finish_apart(hash("cars"), starts)
	_save(path, names, made.meshes, made.image, hubs)


# --- Painting ---

## Picks a colour from a palette: 0 is darkest and 1 lightest, plus some grain.
func _shade(palette: Array, light: float, noise: float, grain := 0.25) -> Color:
	var v := light + (noise - 0.5) * grain
	return Color(palette[clampi(int(v * palette.size()), 0, palette.size() - 1)])


## Uneven blotches from 0 to 1. A bigger scale makes smaller ones.
func _blotch(p: Vector3, scale: float, seed_value: float) -> float:
	return clampf(_noise.get_noise_3dv(p * scale + Vector3.ONE * seed_value * 31.0) * 0.5 + 0.5, 0.0, 1.0)


## Bodywork left outside for years: dusty on top, dirty below, rusting through
## in places. `wear` is CLEAN, STOPPED or CRASHED.
func _body(p: Vector3, n: Vector3, noise: float, wear: float) -> Color:
	if wear == CLEAN:
		var shiny := _shade(PAINT, 0.66 + n.y * 0.2 - maxf(0.0, _grime + 0.1 - p.y) * 0.5, noise, 0.12)
		shiny.a = TINTED
		return shiny
	var rust := _blotch(p, 5.5, 3.0) + (noise - 0.5) * 0.1
	if rust > 0.83 - wear * 0.08 or (p.y < _grime and rust > 0.64):
		return _shade(RUST, 0.55, noise, 0.8)
	var light := 0.56 + n.y * 0.26 + (_blotch(p, 2.0, 8.0) - 0.5) * 0.3
	if p.y < _grime + 0.13:
		light -= (_grime + 0.13 - p.y) * 0.8
	var color := _shade(PAINT, light, noise)
	color.a = TINTED
	return color


## A dark window. `cracks` is where it was hit, or INF.
func _glass(at: Vector2, noise: float, cracks: Vector2) -> Color:
	if cracks != Vector2.INF:
		var from := at - cracks
		var away := from.length()
		# Lines out from the hit, and rings around it.
		var spoke := absf(fposmod(from.angle() / TAU * 11.0 + sin(away * 9.0) * 0.12, 1.0) - 0.5) * away
		if away < 0.09 or (away < 0.85 and (spoke < 0.035 or absf(fposmod(away, 0.24) - 0.12) < 0.012)):
			return _shade(SHINE, 0.6, noise, 0.8)
	var streak := fposmod(at.x + at.y * 0.8, 1.5)
	if streak < 0.1 or (streak > 0.16 and streak < 0.2):
		return _shade(SHINE, 0.2, noise, 0.4)
	return _shade(GLASS, 0.45 + at.y * 0.2, noise, 0.35)


func _seam(value: float, at: float) -> bool:
	return absf(value - at) < 0.0126


# --- Shapes ---

## A straight bar with six sides, `width` by `height`.
func _bar(s: Sculptor, from: Vector3, to: Vector3, width: float, height: float, paint: Callable) -> void:
	var along := (to - from).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.FORWARD).normalized()
	var up := side.cross(along)
	var rings := []
	for end: Vector3 in [from, to]:
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(0.6, -1), Vector2(1, 0), Vector2(0.6, 1), Vector2(-0.6, 1), Vector2(-1, 0), Vector2(-0.6, -1)]:
			ring.append(end + (side * corner.x * width + up * corner.y * height) / 2.0)
		rings.append([ring, NONE])
	s.loft(rings, paint)


## A box between two corners, for panels.
func _panel(s: Sculptor, low: Vector3, high: Vector3, paint: Callable) -> void:
	var rings := []
	for y: float in [low.y, high.y]:
		rings.append([PackedVector3Array([Vector3(low.x, y, low.z), Vector3(high.x, y, low.z), Vector3(high.x, y, high.z), Vector3(low.x, y, high.z)]), NONE])
	s.loft(rings, paint)


## The body below the windows, as outlines from front to back. Rows are
## [z, half width, bottom, top, (left side's top), (sideways shift)].
func _hull(s: Sculptor, rows: Array, paint: Callable) -> void:
	var rings := []
	for row: Array in rows:
		var half: float = row[1]
		var low: float = row[2]
		var right: float = row[3]
		var left: float = row[4] if row.size() > 4 else right
		var shift: float = row[5] if row.size() > 5 else 0.0
		var ring := PackedVector3Array()
		for corner: Array in [[0.88, low], [1.0, low + 0.14], [0.98, right - 0.16], [0.86, right], [-0.86, left], [-0.98, left - 0.16], [-1.0, low + 0.14], [-0.88, low]]:
			ring.append(Vector3(half * corner[0] + shift, corner[1], row[0]))
		rings.append([ring, NONE])
	s.loft(rings, paint)


## The lid of a trunk or a hatch: a thin sheet that follows the bodywork. Rows are
## [height, z, half width], from its hinge to where it opens.
func _trunk_lid(s: Sculptor, rows: Array, paint: Callable) -> void:
	var rings := []
	for i in rows.size():
		var before: Array = rows[maxi(i - 1, 0)]
		var after: Array = rows[mini(i + 1, rows.size() - 1)]
		var along := Vector2(after[0] - before[0], after[1] - before[1]).normalized()
		var out := Vector3(0, along.y, -along.x) * 0.02
		var middle := Vector3(0, rows[i][0], rows[i][1])
		var side := Vector3(rows[i][2], 0, 0)
		rings.append([PackedVector3Array([middle + side + out, middle - side + out, middle - side - out, middle + side - out]), NONE])
	s.loft(rings, func(p: Vector3, n: Vector3, noise: float) -> Color:
		return paint.call(p, n, noise) if n.z > 0.1 or n.y > 0.5 else _shade(TRIM, 0.4, noise))


## A hatch's paint: the bodywork, and a window above `sill`. `foot` and `roof` are those of
## the cabin.
func _hatch_paint(plain: Callable, sill: float, foot: Array, roof: Array, wear: float) -> Callable:
	return func(p: Vector3, n: Vector3, noise: float) -> Color:
		if p.y < sill:
			return plain.call(p, n, noise)
		var up: float = (p.y - foot[0]) / (roof[0] - foot[0])
		var half := lerpf(foot[1], roof[1], up) - 0.24
		if up < 0.14 or up > 0.86 or absf(p.x) > half:
			return _body(p, n, noise, wear)
		return _shade(TRIM, 0.5, noise) if absf(p.x) > half - 0.04 else _glass(Vector2(p.x, p.y * 1.6), noise, Vector2.INF)


## The part with the windows. `foot` and `roof` are [height, half width, front z,
## back z], and `dent` pushes the roof in at one front corner.
func _cabin(s: Sculptor, foot: Array, roof: Array, pillars: Array, wear: float, cracks: Vector2, dent := 0.0) -> void:
	var rings := []
	for row: Array in [foot, roof]:
		var half: float = row[1]
		var front: float = row[2]
		var back: float = row[3]
		var cut := 0.13
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(half - cut, front), Vector2(half, front + cut), Vector2(half, back - cut), Vector2(half - cut, back),
				Vector2(cut - half, back), Vector2(-half, back - cut), Vector2(-half, front + cut), Vector2(cut - half, front)]:
			ring.append(Vector3(corner.x, row[0], corner.y))
		rings.append([ring, NONE])
	if dent > 0.0:
		for k: int in [0, 1, 7]:
			rings[1][0][k] += Vector3(-0.1, -dent * (1.0 if k < 7 else 0.4), 0.08)
	var paint := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y > 0.93:
			return _body(p, n, noise, wear)
		var up := clampf((p.y - foot[0]) / (roof[0] - foot[0]), 0.0, 1.0)
		if up < 0.1 or up > 0.86:
			return _body(p, n, noise, wear)
		if absf(n.z) > 0.35:
			var half := lerpf(foot[1], roof[1], up) - 0.2
			if absf(p.x) > half:
				return _shade(TRIM, 0.5, noise) if absf(p.x) < half + 0.04 else _body(p, n, noise, wear)
			return _glass(Vector2(p.x, p.y * 1.6), noise, cracks if n.z < 0.0 else Vector2.INF)
		if absf(n.x) > 0.8:
			var from := lerpf(foot[2], roof[2], up) + 0.24
			var to := lerpf(foot[3], roof[3], up) - 0.24
			if p.z < from or p.z > to or pillars.any(func(z: float) -> bool: return absf(p.z - z) < 0.06):
				return _body(p, n, noise, wear)
			if wear > 0.5 and n.x > 0.0 and p.z < pillars[0]:
				return _shade(TRIM, 0.1, noise) # smashed out
			return _glass(Vector2(p.z, p.y * 1.6), noise, Vector2.INF)
		return _body(p, n, noise, wear)
	s.loft(rings, paint)


## The four wheels of a car that is not crashed.
func _wheels(s: Sculptor, places: Array, aside: float, radius: float, width: float, wear: float) -> void:
	for z: float in places:
		for side: float in [-1.0, 1.0]:
			var middle := Vector3(side * aside, radius, z)
			if wear == CLEAN:
				_hubs.append([middle, radius, width])
			else:
				_add_wheel(s, middle, radius, width)


## A wheel lying along X. `turn` steers it.
func _add_wheel(s: Sculptor, middle: Vector3, radius: float, width: float, turn := Vector3.ZERO) -> void:
	var from := s.mark()
	var rings := []
	for x: float in [-width / 2.0, width / 2.0]:
		var ring := PackedVector3Array()
		for i in 8:
			var angle := TAU * (i + 0.5) / 8.0
			ring.append(Vector3(x, sin(angle) * radius, cos(angle) * radius))
		rings.append([ring, NONE])
	s.loft(rings, func(p: Vector3, n: Vector3, noise: float) -> Color:
		var away := Vector2(p.y, p.z).length()
		if absf(n.x) > 0.9 and away < radius * 0.58:
			if away < radius * 0.14 or absf(fposmod(Vector2(p.y, p.z).angle() / TAU * 5.0, 1.0) - 0.5) < 0.22:
				return _shade(STEEL, 0.6, noise, 0.5)
			return _shade(TRIM, 0.3, noise)
		return _shade(TIRE, 0.75 if absf(p.x) < 0.02 or absf(n.x) > 0.9 else 0.45, noise, 0.5))
	s.transform_from(from, Transform3D(Basis.from_euler(turn), middle))


func _mirrors(s: Sculptor, half: float, y: float, z: float, sides: Array, wear: float) -> void:
	for side: float in sides:
		_panel(s, Vector3(minf(side * half, side * (half + 0.2)), y, z), Vector3(maxf(side * half, side * (half + 0.2)), y + 0.15, z + 0.11), func(p: Vector3, n: Vector3, noise: float) -> Color:
			return _shade(GLASS, 0.9, noise) if n.z > 0.5 else _body(p, n, noise, wear))


# --- Cars ---

## 6 long, 2.4 wide and 1.8 tall.
func _sedan(s: Sculptor, wear: float) -> void:
	var start := s.mark()
	var crashed := wear == CRASHED
	var wheels := [-1.85, 1.8]
	var paint := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y < -0.6:
			return _shade(TRIM, 0.2, noise)
		if crashed and p.z < -1.2 and _blotch(p, 3.0, 5.0) > 0.42 + (p.z + 2.6) * 0.3 + (noise - 0.5) * 0.15:
			return _shade(SOOT, 0.6, noise, 0.6)
		if absf(n.x) > 0.6:
			for z: float in wheels:
				if Vector2(p.z - z, p.y - 0.42).length() < 0.56:
					return _shade(TRIM, 0.1, noise)
			if p.y < 0.44:
				return _shade(TRIM, 0.6, noise)
			if p.z > -1.05 and p.z < 1.32 and (_seam(p.z, -1.02) or _seam(p.z, 0.3) or _seam(p.z, 1.28)):
				return _shade(TRIM, 0.3, noise)
			if absf(p.y - 0.92) < 0.03 and (absf(p.z - 0.1) < 0.1 or absf(p.z - 1.1) < 0.1):
				return _shade(STEEL, 0.8, noise)
			if p.y > 0.6 and p.y < 0.82 and (p.z < -2.7 or p.z > 2.72):
				return _shade(LAMP, 0.4, noise) if p.z < 0.0 else _shade(RED, 0.6, noise)
		elif n.z < -0.5:
			return _front(p, noise, 0.72, 0.62, wear)
		elif n.z > 0.5:
			return _rear(p, noise, 0.72, 0.6, wear)
		elif n.y > 0.5:
			# Around the hood and the trunk lid, and a crease down each side.
			if (absf(absf(p.x) - 0.9) < 0.0126 and (p.z < -1.25 or p.z > 2.1)) or _seam(p.z, -1.25) or _seam(p.z, 2.1):
				return _shade(TRIM, 0.4, noise)
			if p.z < -1.25 and absf(absf(p.x) - 0.45 - (p.z + 2.8) * 0.08) < 0.02:
				return _body(p, Vector3.DOWN * 0.3, noise, minf(wear, STOPPED))
		return _body(p, n, noise, wear)
	if crashed:
		# The front right has hit something: pushed back, and the hood buckled up.
		_hull(s, [[-2.35, 0.95, 0.42, 0.66, 0.92, -0.16], [-2.2, 1.12, 0.36, 0.86, 0.98, -0.12], [-1.85, 1.14, 0.32, 1.3, 1.02, -0.06],
				[-1.5, 1.18, 0.3, 1.02, 1.2], [-1.1, 1.2, 0.3, 1.14, 1.12], [1.95, 1.2, 0.3, 1.14], [2.8, 1.16, 0.34, 1.06], [3.0, 1.06, 0.42, 0.92]], paint)
	else:
		_hull(s, [[-3.0, 1.04, 0.42, 0.84], [-2.8, 1.15, 0.34, 0.95], [-1.1, 1.2, 0.3, 1.12], [1.95, 1.2, 0.3, 1.14], [2.8, 1.16, 0.34, 1.06], [3.0, 1.06, 0.42, 0.92]], paint)
	_cabin(s, [1.1, 1.06, -1.2, 2.1], [1.8, 0.84, -0.3, 1.3], [0.38], wear, Vector2(0.35, 2.25) if crashed else Vector2.INF, 0.2 if crashed else 0.0)
	_lid = _trunk_lid.bind([[1.127, 2.12, 0.9], [1.06, 2.8, 0.9], [0.955, 2.95, 0.84]], paint)
	_mirrors(s, 1.08, 1.12, -0.78, [-1.0] if crashed else [-1.0, 1.0], wear)
	var bumper := func(_p: Vector3, n: Vector3, noise: float) -> Color: return _shade(TRIM, 0.6 + n.y * 0.3, noise)
	_bar(s, Vector3(-1.05, 0.48, 3.0), Vector3(1.05, 0.48, 3.0), 0.18, 0.2, bumper)
	if crashed:
		# Hanging by one end, on the ground at the other.
		_bar(s, Vector3(-1.2, 0.5, -2.3), Vector3(0.75, 0.12, -2.85), 0.18, 0.2, bumper)
		# The hood has come loose and stands open.
		_loose_hood(s, Vector3(-0.08, 1.12, -1.3), 0.86, 1.15, Vector3(0.62, 0.1, 0.12))
	else:
		_bar(s, Vector3(-1.05, 0.48, -3.0), Vector3(1.05, 0.48, -3.0), 0.18, 0.2, bumper)
	_wheels(s, wheels.slice(1) if crashed else wheels, 1.1, 0.42, 0.26, wear)
	if crashed:
		_add_wheel(s, Vector3(-1.1, 0.42, wheels[0]), 0.42, 0.26, Vector3(0, -0.45, 0))
		_add_wheel(s, Vector3(1.1, 0.42, wheels[0] + 0.12), 0.42, 0.26, Vector3(0, -0.45, 0.3))
		_lies = Transform3D(Basis.from_euler(Vector3(-0.025, 0, -0.03)), Vector3(0, 0.02, 0))
		s.transform_from(start, _lies)


## 6.8 long, 2.6 wide and 2.25 tall, with an open bed behind the cab.
func _pickup(s: Sculptor, wear: float) -> void:
	var start := s.mark()
	var crashed := wear == CRASHED
	var wheels := [-2.1, 2.05]
	var paint := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y < -0.6:
			return _shade(TRIM, 0.2, noise)
		if crashed and p.z < -1.4 and _blotch(p, 3.0, 6.0) > 0.42 + (p.z + 2.9) * 0.3 + (noise - 0.5) * 0.15:
			return _shade(SOOT, 0.6, noise, 0.6)
		if absf(n.x) > 0.6:
			for z: float in wheels:
				if Vector2(p.z - z, p.y - 0.5).length() < 0.66:
					return _shade(TRIM, 0.1, noise)
			if p.y < 0.56:
				return _shade(TRIM, 0.6, noise)
			if _seam(p.z, -1.3) or _seam(p.z, 0.05) or _seam(p.z, 0.75):
				return _shade(TRIM, 0.3, noise)
			if absf(p.y - 1.12) < 0.035 and absf(p.z + 0.15) < 0.11:
				return _shade(TRIM, 0.5, noise)
			if p.y > 0.8 and p.y < 1.1 and (p.z < -3.15 or p.z > 3.2):
				return _shade(LAMP, 0.4, noise) if p.z < 0.0 else _shade(RED, 0.6, noise)
		elif n.z < -0.5:
			return _front(p, noise, 0.92, 0.72, wear)
		elif n.z > 0.5 and p.z > 1.0:
			return _rear(p, noise, 0.92, 0.95, wear)
		elif n.y > 0.5 and p.z < -1.4:
			if absf(absf(p.x) - 1.0) < 0.0126 or _seam(p.z, -1.52):
				return _shade(TRIM, 0.4, noise)
			if absf(absf(p.x) - 0.5) < 0.02:
				return _body(p, Vector3.DOWN * 0.3, noise, minf(wear, STOPPED))
		return _body(p, n, noise, wear)
	if crashed:
		# Hit square on: the whole front is folded in and up.
		_hull(s, [[-2.7, 1.1, 0.5, 1.0, 0.86, 0.1], [-2.5, 1.24, 0.46, 1.2, 1.1, 0.06], [-2.2, 1.26, 0.44, 1.24, 1.58, 0.03],
				[-1.8, 1.28, 0.42, 1.5, 1.3], [-1.35, 1.3, 0.42, 1.4, 1.42], [0.8, 1.3, 0.42, 1.4]], paint)
	else:
		_hull(s, [[-3.4, 1.18, 0.5, 1.16], [-3.2, 1.27, 0.46, 1.28], [-1.35, 1.3, 0.42, 1.4], [0.8, 1.3, 0.42, 1.4]], paint)
	_cabin(s, [1.36, 1.16, -1.45, 0.78], [2.25, 0.98, -0.6, 0.62], [0.05], wear, Vector2(-0.3, 2.85) if crashed else Vector2.INF, 0.16 if crashed else 0.0)
	_mirrors(s, 1.18, 1.42, -1.0, [1.0] if crashed else [-1.0, 1.0], wear)
	# The bed: a ribbed floor between two sides and a tailgate.
	var ribbed := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if wear != CLEAN and _blotch(p, 3.0, 4.0) > 0.7:
			return _shade(RUST, 0.45, noise, 0.8)
		return _shade(BED, 0.25 if fposmod(p.x, 0.25) < 0.05 and n.y > 0.5 else 0.65, noise, 0.5)
	_panel(s, Vector3(-1.14, 0.5, 0.8), Vector3(1.14, 0.82, 3.36), ribbed)
	var side_paint := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if absf(n.x) > 0.6 and n.x * p.x < 0.0:
			return ribbed.call(Vector3(p.z, p.y, p.x), Vector3.ZERO, noise)
		return paint.call(p, n, noise) if n.y < 0.5 else _shade(TRIM, 0.7, noise)
	for side: float in [-1.0, 1.0]:
		var dented := 0.22 if crashed and side > 0.0 else 0.0
		var rings := []
		for row: Array in [[0.8, 0.0], [2.0, dented], [2.7, dented * 0.6], [3.38, 0.0]]:
			var ring := PackedVector3Array()
			for corner: Vector2 in [Vector2(1.12, 0.44), Vector2(1.22, 0.44), Vector2(1.3, 0.58), Vector2(1.28 - row[1], 1.24), Vector2(1.22 - row[1], 1.4), Vector2(1.1 - row[1], 1.4)]:
				ring.append(Vector3(corner.x * side, corner.y - row[1] * 0.4 * float(corner.y > 1.0), row[0]))
			rings.append([ring, NONE])
		s.loft(rings, side_paint)
	var gate := func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.z < -0.5:
			return ribbed.call(p, Vector3.ZERO, noise)
		return paint.call(p, n, noise)
	_lid = func(into: Sculptor) -> void:
		if not crashed:
			_panel(into, Vector3(-1.12, 0.5, 3.28), Vector3(1.12, 1.38, 3.4), gate)
			return
		# Dropped open.
		var from := into.mark()
		_panel(into, Vector3(-1.1, 0.55, 3.3), Vector3(1.1, 1.36, 3.4), gate)
		into.transform_from(from, Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 3.35)) * Transform3D(Basis(Vector3.RIGHT, 1.75), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, -0.6, -3.35)))
	var bumper := func(_p: Vector3, n: Vector3, noise: float) -> Color: return _shade(STEEL, 0.45 + n.y * 0.3, noise)
	_bar(s, Vector3(-1.2, 0.56, 3.46), Vector3(1.2, 0.56, 3.46), 0.2, 0.22, bumper)
	if crashed:
		_bar(s, Vector3(-1.2, 0.5, -2.5), Vector3(0.1, 0.58, -2.8), 0.2, 0.24, bumper)
		_bar(s, Vector3(0.1, 0.58, -2.8), Vector3(1.25, 0.66, -2.35), 0.2, 0.24, bumper)
		_loose_hood(s, Vector3(0.05, 1.42, -1.55), 0.96, 1.1, Vector3(0.75, -0.12, -0.1))
	else:
		_bar(s, Vector3(-1.2, 0.6, -3.42), Vector3(1.2, 0.6, -3.42), 0.2, 0.24, bumper)
	_wheels(s, wheels.slice(1) if crashed else wheels, 1.17, 0.5, 0.3, wear)
	if crashed:
		_add_wheel(s, Vector3(-1.17, 0.5, wheels[0]), 0.5, 0.3, Vector3(0, 0.3, 0))
		# Down on the corner whose wheel was torn off. It lies beside the truck.
		_lies = Transform3D(Basis.from_euler(Vector3(-0.07, 0, -0.1)), Vector3(0, -0.02, 0))
		s.transform_from(start, _lies)
		_add_wheel(s, Vector3(1.62, 0.16, -2.95), 0.5, 0.3, Vector3(0.0, 0.5, PI / 2.0 - 0.08))


## How the body of a car is painted. `look` holds places along the car and heights:
## "wheels", "radius", "sill", "doors" (the gaps between them), "handles",
## "handle_y", "lamps" (front and back ends of the side), "lamp_y", "inner"
## (where the front and rear lamps begin), "hood" (its half width and back end)
## and "trunk" (where its lid begins, if it has one).
func _bodywork(look: Dictionary, wear: float) -> Callable:
	return func(p: Vector3, n: Vector3, noise: float) -> Color:
		if n.y < -0.6:
			return _shade(TRIM, 0.2, noise)
		if wear == CRASHED and p.z < look.hood[1] and _blotch(p, 3.0, 7.0) > 0.42 + (p.z + 2.6) * 0.3 + (noise - 0.5) * 0.15:
			return _shade(SOOT, 0.6, noise, 0.6)
		if absf(n.x) > 0.6:
			for z: float in look.wheels:
				if Vector2(p.z - z, p.y - look.radius).length() < look.radius * 1.32:
					return _shade(TRIM, 0.1, noise)
			if p.y < look.sill:
				return _shade(TRIM, 0.6, noise)
			if look.doors.any(func(z: float) -> bool: return _seam(p.z, z)):
				return _shade(TRIM, 0.3, noise)
			if absf(p.y - look.handle_y) < 0.03 and look.handles.any(func(z: float) -> bool: return absf(p.z - z) < 0.1):
				return _shade(STEEL, 0.8, noise)
			if absf(p.y - look.lamp_y) < 0.12 and (p.z < look.lamps[0] or p.z > look.lamps[1]):
				return _shade(LAMP, 0.4, noise) if p.z < 0.0 else _shade(RED, 0.6, noise)
		elif n.z < -0.5:
			return _front(p, noise, look.lamp_y, look.inner[0], wear)
		elif n.z > 0.5:
			return _rear(p, noise, look.lamp_y, look.inner[1], wear)
		elif n.y > 0.5:
			var hood: bool = p.z < look.hood[1]
			if (absf(absf(p.x) - look.hood[0]) < 0.0126 and (hood or p.z > look.trunk)) or _seam(p.z, look.hood[1]) or _seam(p.z, look.trunk):
				return _shade(TRIM, 0.4, noise)
			if hood and absf(absf(p.x) - look.hood[0] * 0.55) < 0.02:
				return _body(p, Vector3.DOWN * 0.3, noise, minf(wear, STOPPED))
		return _body(p, n, noise, wear)


## 6.1 long, 2.5 wide and 2.2 tall.
func _suv(s: Sculptor, wear: float) -> void:
	var start := s.mark()
	var crashed := wear == CRASHED
	var wheels := [-1.95, 1.95]
	var plain := _bodywork({ "wheels": wheels, "radius": 0.48, "sill": 0.6, "doors": [-1.15, 0.3, 1.5], "handles": [0.1, 1.3], "handle_y": 1.12,
			"lamps": [-2.75, 2.85], "lamp_y": 0.92, "inner": [0.7, 0.85], "hood": [0.95, -1.42], "trunk": INF }, wear)
	var paint := plain
	if crashed:
		# The driver's door is open, onto a dark inside.
		paint = func(p: Vector3, n: Vector3, noise: float) -> Color:
			if n.x < -0.6 and p.z > -1.12 and p.z < 0.28 and p.y > 0.6:
				return _shade(TRIM, 0.1, noise)
			return plain.call(p, n, noise)
		# The front left has hit something, so the other side than on the sedan.
		_hull(s, [[-2.4, 1.0, 0.5, 1.06, 0.74, 0.16], [-2.25, 1.18, 0.46, 1.16, 0.96, 0.12], [-1.95, 1.2, 0.44, 1.2, 1.5, 0.05],
				[-1.65, 1.23, 0.42, 1.42, 1.22], [-1.35, 1.25, 0.42, 1.32, 1.36], [2.9, 1.25, 0.44, 1.34], [3.05, 1.16, 0.5, 1.22]], paint)
	else:
		_hull(s, [[-3.0, 1.12, 0.5, 1.08], [-2.8, 1.22, 0.46, 1.2], [-1.35, 1.25, 0.42, 1.34], [2.9, 1.25, 0.44, 1.34], [3.05, 1.16, 0.5, 1.22]], paint)
	_cabin(s, [1.3, 1.13, -1.45, 2.96], [2.15, 0.95, -0.6, 2.62], [0.35, 1.5], wear, Vector2(0.25, 2.8) if crashed else Vector2.INF, 0.18 if crashed else 0.0)
	_lid = _trunk_lid.bind([[2.08, 2.648, 0.78], [1.31, 2.956, 0.93], [1.22, 3.05, 0.94], [0.78, 3.05, 0.98]],
			_hatch_paint(plain, 1.3, [1.3, 1.13], [2.15, 0.95], wear))
	_mirrors(s, 1.15, 1.36, -1.0, [1.0] if crashed else [-1.0, 1.0], wear)
	var dark := func(_p: Vector3, n: Vector3, noise: float) -> Color: return _shade(TRIM, 0.6 + n.y * 0.3, noise)
	# Rails for luggage. One has come off the crashed one.
	for side: float in [-1.0] if crashed else [-1.0, 1.0]:
		_bar(s, Vector3(side * 0.78, 2.2, -0.2), Vector3(side * 0.78, 2.2, 2.4), 0.07, 0.09, _metal_bar(wear))
	_bar(s, Vector3(-1.14, 0.6, 3.05), Vector3(1.14, 0.6, 3.05), 0.2, 0.24, dark)
	_wheels(s, wheels.slice(1) if crashed else wheels, 1.14, 0.48, 0.3, wear)
	if not crashed:
		_bar(s, Vector3(-1.14, 0.6, -3.0), Vector3(1.14, 0.6, -3.0), 0.2, 0.24, dark)
		return
	_bar(s, Vector3(-0.8, 0.16, -2.8), Vector3(1.25, 0.6, -2.4), 0.2, 0.24, dark)
	_loose_hood(s, Vector3(0.04, 1.36, -1.5), 0.94, 1.15, Vector3(0.7, -0.1, -0.14))
	_add_wheel(s, Vector3(1.14, 0.48, wheels[0]), 0.48, 0.3, Vector3(0, 0.4, 0))
	_add_wheel(s, Vector3(-1.1, 0.42, wheels[0] + 0.14), 0.48, 0.3, Vector3(0, 0.4, -0.3))
	var door := s.mark()
	_panel(s, Vector3(-0.05, 0.6, 0.0), Vector3(0.05, 1.3, 1.38), func(p: Vector3, n: Vector3, noise: float) -> Color:
		return _shade(TRIM, 0.5, noise) if n.x > 0.5 else _body(p, n, noise, wear))
	_panel(s, Vector3(-0.04, 1.3, 0.12), Vector3(0.04, 1.95, 1.34), func(p: Vector3, n: Vector3, noise: float) -> Color:
		if absf(n.x) < 0.5 or p.y > 1.87 or p.z < 0.2 or p.z > 1.26:
			return _body(p, n, noise, wear)
		return _glass(Vector2(p.z, p.y * 1.6), noise, Vector2.INF))
	s.transform_from(door, Transform3D(Basis(Vector3.UP, -0.95), Vector3(-1.24, 0, -1.12)))
	_lies = Transform3D(Basis.from_euler(Vector3(-0.03, 0, 0.035)), Vector3(0, 0.02, 0))
	s.transform_from(start, _lies)


## 6.5 long, 2.5 wide and 2.15 tall, with a short sloping hood and a long cabin.
func _minivan(s: Sculptor, wear: float) -> void:
	var wheels := [-2.1, 2.05]
	var plain := _bodywork({ "wheels": wheels, "radius": 0.44, "sill": 0.5, "doors": [-1.3, 0.2, 1.65], "handles": [0.02, 0.4], "handle_y": 1.02,
			"lamps": [-2.95, 3.05], "lamp_y": 0.82, "inner": [0.6, 0.88], "hood": [0.92, -2.0], "trunk": INF }, wear)
	_hull(s, [[-3.2, 1.04, 0.44, 0.9], [-3.0, 1.18, 0.38, 1.0], [-1.8, 1.24, 0.36, 1.24], [3.1, 1.25, 0.38, 1.28], [3.25, 1.16, 0.46, 1.16]], func(p: Vector3, n: Vector3, noise: float) -> Color:
		# The rail the sliding door runs along.
		if absf(n.x) > 0.6 and absf(p.y - 1.05) < 0.014 and p.z > 1.68 and p.z < 2.95:
			return _shade(TRIM, 0.4, noise)
		return plain.call(p, n, noise))
	_cabin(s, [1.24, 1.14, -2.05, 3.16], [2.12, 0.94, -0.65, 2.9], [-0.75, 0.25, 1.7], wear, Vector2.INF)
	_lid = _trunk_lid.bind([[2.05, 2.92, 0.78], [1.25, 3.157, 0.93], [1.16, 3.25, 0.94], [0.7, 3.25, 0.98]],
			_hatch_paint(plain, 1.24, [1.24, 1.14], [2.12, 0.94], wear))
	_mirrors(s, 1.14, 1.3, -1.15, [-1.0, 1.0], wear)
	var dark := func(_p: Vector3, n: Vector3, noise: float) -> Color: return _shade(TRIM, 0.6 + n.y * 0.3, noise)
	_bar(s, Vector3(-1.05, 0.5, -3.2), Vector3(1.05, 0.5, -3.2), 0.18, 0.2, dark)
	_bar(s, Vector3(-1.1, 0.52, 3.25), Vector3(1.1, 0.52, 3.25), 0.18, 0.22, dark)
	_wheels(s, wheels, 1.14, 0.44, 0.27, wear)


## 5.8 long, 2.5 wide and 1.5 tall: a long low hood, wide hips and a wing.
func _sports_car(s: Sculptor, wear: float) -> void:
	_grime = 0.4
	var wheels := [-1.85, 1.75]
	var plain := _bodywork({ "wheels": wheels, "radius": 0.44, "sill": 0.36, "doors": [-0.75, 0.75], "handles": [0.55], "handle_y": 0.8,
			"lamps": [-2.6, 2.7], "lamp_y": 0.56, "inner": [0.6, 0.45], "hood": [0.86, -0.95], "trunk": 2.0 }, wear)
	_hull(s, [[-2.95, 0.96, 0.32, 0.6], [-2.7, 1.13, 0.26, 0.74], [-1.85, 1.22, 0.24, 0.92], [-0.9, 1.17, 0.24, 0.98], [0.5, 1.16, 0.24, 1.0],
			[1.75, 1.25, 0.24, 1.06], [2.65, 1.18, 0.3, 1.0], [2.88, 1.08, 0.36, 0.84]], func(p: Vector3, n: Vector3, noise: float) -> Color:
		# Vents in the hood, and air intakes ahead of the rear wheels.
		if n.y > 0.5 and absf(absf(p.x) - 0.3) < 0.1 and p.z > -1.7 and p.z < -1.25:
			return _shade(TRIM, 0.2 if posmod(floori(p.z * PixelSize.PER_UNIT), 4) < 2 else 0.8, noise)
		if absf(n.x) > 0.6 and p.z > 0.85 and p.z < 1.12 and absf(p.y - 0.66) < 0.12:
			return _shade(TRIM, 0.1, noise)
		return plain.call(p, n, noise))
	_cabin(s, [0.98, 0.98, -0.85, 1.95], [1.5, 0.74, 0.05, 0.95], [], wear, Vector2.INF)
	# Between the struts of the wing.
	_lid = _trunk_lid.bind([[1.044, 2.02, 0.68], [1.0, 2.65, 0.68], [0.875, 2.83, 0.66]], plain)
	_mirrors(s, 0.98, 0.98, -0.45, [-1.0, 1.0], wear)
	var dark := func(_p: Vector3, n: Vector3, noise: float) -> Color: return _shade(TRIM, 0.6 + n.y * 0.3, noise)
	_bar(s, Vector3(-1.0, 0.3, -2.94), Vector3(1.0, 0.3, -2.94), 0.24, 0.1, dark)
	_bar(s, Vector3(-1.0, 0.4, 2.86), Vector3(1.0, 0.4, 2.86), 0.2, 0.18, dark)
	for side: float in [-1.0, 1.0]:
		_bar(s, Vector3(side * 0.75, 0.95, 2.55), Vector3(side * 0.75, 1.24, 2.62), 0.06, 0.14, dark)
	_bar(s, Vector3(-1.08, 1.27, 2.62), Vector3(1.08, 1.27, 2.62), 0.36, 0.07, func(p: Vector3, n: Vector3, noise: float) -> Color: return _body(p, n, noise, wear))
	_wheels(s, wheels, 1.12, 0.44, 0.3, wear)


func _metal_bar(wear: float) -> Callable:
	return func(p: Vector3, n: Vector3, noise: float) -> Color:
		if wear != CLEAN and _blotch(p, 5.0, 2.0) > 0.7:
			return _shade(RUST, 0.5, noise, 0.8)
		return _shade(STEEL, 0.6 + n.y * 0.2, noise)


## Headlights, a grille and a number plate. `y` is their height.
func _front(p: Vector3, noise: float, y: float, inner: float, wear: float) -> Color:
	var up := absf(p.y - y)
	if up < 0.12 and absf(p.x) > inner:
		if wear == CRASHED and p.x > 0.0:
			return _shade(TRIM, 0.1, noise) # smashed
		return _shade(LAMP, 0.65, noise, 0.6)
	if up < 0.13 and absf(p.x) < inner - 0.06:
		return _shade(STEEL, 0.5, noise) if posmod(floori(p.y * PixelSize.PER_UNIT), 3) == 0 else _shade(TRIM, 0.2, noise)
	return _body(p, Vector3.FORWARD, noise, wear)


func _rear(p: Vector3, noise: float, y: float, inner: float, wear: float) -> Color:
	if absf(p.y - y) < 0.12 and absf(p.x) > inner:
		return _shade(RED, 0.6, noise, 0.6)
	if absf(p.y - y) < 0.09 and absf(p.x) < 0.22:
		return _shade(TRIM, 0.4, noise) if absf(p.y - y) < 0.04 and absf(p.x) < 0.17 and posmod(floori(p.x * PixelSize.PER_UNIT), 3) != 0 else _shade(PLATE, 0.7, noise)
	return _body(p, Vector3.BACK, noise, wear)


## A hood bent along the middle, hinged at `hinge` and thrown open by `turn`.
func _loose_hood(s: Sculptor, hinge: Vector3, half: float, length: float, turn: Vector3) -> void:
	var from := s.mark()
	var rings := []
	for row: Array in [[0.0, 0.0, 1.0], [-length * 0.5, 0.16, 1.0], [-length, 0.02, 0.88]]:
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(1, 0), Vector2(0.9, 0.05), Vector2(-0.9, 0.05), Vector2(-1, 0)]:
			ring.append(Vector3(corner.x * half * row[2], corner.y + row[1], row[0]))
		rings.append([ring, NONE])
	s.loft(rings, func(p: Vector3, n: Vector3, noise: float) -> Color:
		return _body(p + Vector3.ONE, n, noise, 1.0) if n.y > 0.0 else _shade(SOOT, 0.5, noise, 0.6))
	s.transform_from(from, Transform3D(Basis.from_euler(turn), hinge))


# --- Saving ---

## Saves models as nodes of one scene. A name in `hubs` gets its wheel, the next
## mesh, four times over as children.
func _save(path: String, names: Array[String], meshes: Array[ArrayMesh], image: Image, hubs: Dictionary) -> void:
	image.save_png(path + ".png")
	var material := StandardMaterial3D.new()
	material.resource_name = path.get_file()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.roughness = 0.95
	var scene := Node3D.new()
	scene.name = "Cars"
	var add := func(parent: Node, named: String, mesh: ArrayMesh) -> MeshInstance3D:
		var instance := MeshInstance3D.new()
		instance.name = named
		instance.mesh = mesh
		parent.add_child(instance)
		instance.owner = scene
		return instance
	for i in names.size():
		meshes[i].surface_set_material(0, material)
		print("%s: %d triangles, %s" % [names[i], meshes[i].surface_get_array_len(0) / 3, meshes[i].get_aabb()])
	for i in names.size():
		if names[i].ends_with("Wheel"):
			continue
		var car: MeshInstance3D = add.call(scene, names[i], meshes[i])
		var places: Array = hubs.get(names[i], [])
		for n in places.size():
			var wheel: MeshInstance3D = add.call(car, ["FrontLeft", "FrontRight", "RearLeft", "RearRight"][n], meshes[i + 1])
			wheel.position = places[n][0]
	print("texture: ", image.get_size())
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_scene(scene, state)
	if error == OK:
		error = document.write_to_filesystem(state, path + ".glb")
	print("made %s.glb" % path if error == OK else "FAILED: %s" % error_string(error))
	scene.free()
