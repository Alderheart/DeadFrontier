extends RefCounted
## Sculpts what the player holds, for make_characters.gd: each gun after the real one,
## measured from its photo in tools/gun-art/photos, in the colors of its painted picture.
##
## A gun is measured in millimeters from the web of the hand, which is the top of its
## grip at the back: z goes back from there, so the barrel points to -z, and y goes up.
## Its left side is at -x.

const Sculptor := preload("res://tools/model_sculptor.gd")
## A millimeter, as large as things are held.
const MM := 0.001 * PlayerModel.HELD_SCALE
## Melee weapons match their painted pictures. Double the detail on hands and firearms
## so that a notch or a cuticle still spans several pixels up close.
const PIXELS := 1.0 / Item.METERS_PER_PIXEL / PlayerModel.HELD_SCALE
const CLOSE_PIXELS := PIXELS * 2.0
## Where a pistol's and a rifle's zero is, from the right wrist, with the hand pointing
## forward.
const PISTOL_AT := Sights.PISTOL_AT
const RIFLE_AT := Sights.RIFLE_AT

# The colors of tools/gun-art/styles.py, dark to light.
const STEEL := ["14161b", "1d1f24", "2b2e35", "3d424b", "5a606b", "7d8590", "a9b0b8", "d6dadd"]
const WOOD := ["20140f", "2e2018", "412d21", "573d2c", "75492f", "965f38", "b67c4a", "d29d66"]
const BRASS := ["6b4a22", "a3783a", "d3aa60"]

var s := Sculptor.new()

var _hand: Dictionary
var _magazine: Dictionary
var _slide: Dictionary


## Bone weights for the frame and the two independently moving parts.
func _init(hand: Dictionary, magazine: Dictionary, slide: Dictionary) -> void:
	_hand = hand
	_magazine = magazine
	_slide = slide
	s.pixels_per_meter = PIXELS


# --- Painting ---

## A color as the pictures have them: a few flat tones in patches, lighter on top and
## darker below. `light` picks the tone, from 0 to 7.
static func tone(palette: Array, light: float, p: Vector3, n: Vector3, noise: float) -> Color:
	light += 2.4 * maxf(n.y, 0.0) + 1.2 * minf(n.y, 0.0)
	# Strokes along the gun, one row of pixels at a time.
	var row := floorf(p.y / 2.84) + floorf(p.x / 2.84) * 0.5 * absf(n.y)
	var stroke := sin(row * 2.3 + p.z * 0.05) + sin(row * 1.1 - p.z * 0.083 + 2.0)
	light += 0.6 * float(stroke > 1.35) - 0.6 * float(stroke < -1.45)
	light += 0.6 * (float(noise > 0.985) - float(noise < 0.015))
	return Color(palette[clampi(roundi(light), 0, palette.size() - 1)])


## Paint of one material. `marks` may paint something over it: it takes (position in
## millimeters, normal) and returns a color, or null for none.
func _of(palette: Array, light: float, marks := Callable()) -> Callable:
	return func(at: Vector3, n: Vector3, noise: float) -> Color:
		var p := at / MM
		var mark: Variant = marks.call(p, n) if marks.is_valid() else null
		return mark if mark != null else tone(palette, light, p, n, noise)


## True on every other pixel along `along`.
static func _striped(along: float, period := 5.7) -> bool:
	return fposmod(along, period) < period / 2.0


## True inside a circle on the side of a gun.
static func _round(p: Vector3, z: float, y: float, radius: float) -> bool:
	return Vector2(p.z - z, p.y - y).length() < radius


# --- Shapes, in millimeters ---

func _plate(profile: Array, half_width: float, paint: Callable, bevel := 1.0, middle := 0.0, bones := _hand) -> void:
	s.plate(PackedVector2Array(profile.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]) * MM)), middle * MM, half_width * MM, bevel * MM, bones, paint)


## Joins slices across the gun, each [z, bottom, top, half width]. `top_cut` and
## `bottom_cut` are how far its corners are cut off there.
func _bar(slices: Array, paint: Callable, top_cut := 3.0, bottom_cut := 1.0, middle := 0.0, bones := _hand) -> void:
	s.loft(slices.map(func(slice: Array) -> Array:
		var w: float = slice[3]
		var top := minf(top_cut, minf(w, slice[2] - slice[1]) * 0.7)
		var bottom := minf(bottom_cut, minf(w, slice[2] - slice[1]) * 0.7)
		var points := PackedVector3Array()
		for corner: Vector2 in [Vector2(w - bottom, slice[1]), Vector2(w, slice[1] + bottom), Vector2(w, slice[2] - top), Vector2(w - top, slice[2]),
				Vector2(top - w, slice[2]), Vector2(-w, slice[2] - top), Vector2(-w, slice[1] + bottom), Vector2(bottom - w, slice[1])]:
			points.append(Vector3(middle + corner.x, corner.y, slice[0]) * MM)
		return [points, bones]), paint)


## A round bar along the gun, of slices [z, radius].
func _rod(slices: Array, y: float, paint: Callable, middle := 0.0, sides := 10) -> void:
	s.loft(slices.map(func(slice: Array) -> Array:
		var points := PackedVector3Array()
		for i in sides:
			var way := (i + 0.5) * TAU / sides
			points.append(Vector3(middle + sin(way) * slice[1], y + cos(way) * slice[1], slice[0]) * MM)
		return [points, _hand]), paint)


## A pin or screw head that sticks out of both sides, or of one (`way` -1 or 1).
func _pin(z: float, y: float, radius: float, reach: float, paint: Callable, way := 0) -> void:
	var rings := []
	for x: float in [-reach if way <= 0 else 0.0, reach if way >= 0 else 0.0]:
		var points := PackedVector3Array()
		for i in 8:
			var turn := (i + 0.5) * TAU / 8.0
			points.append(Vector3(x, y + cos(turn) * radius, z + sin(turn) * radius) * MM)
		rings.append([points, _hand])
	s.loft(rings, paint)


## A bent strip of metal seen from the side, such as a trigger guard: [z, y] along its
## middle, and half as thick as `half_thick` says.
func _strip(path: Array, half_width: float, half_thick: float, paint: Callable) -> void:
	var points: Array = path.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	var rings := []
	for i in points.size():
		var before: Vector2 = (points[i] - points[i - 1]).normalized() if i > 0 else Vector2.ZERO
		var after: Vector2 = (points[i + 1] - points[i]).normalized() if i + 1 < points.size() else Vector2.ZERO
		var side := (before + after).normalized().orthogonal() * half_thick
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
			var p: Vector2 = points[i] + side * corner.y
			ring.append(Vector3(corner.x * half_width, p.y, p.x) * MM)
		rings.append([ring, _hand])
	s.loft(rings, paint)


## Hangs everything on the hand, whose wrist is at `wrist` and which points forward when
## `pointing`.
func hang(wrist: Vector3, pointing: Basis, at: Vector3) -> Sculptor:
	s.transform_from(0, Transform3D(Basis(), wrist) * Transform3D(pointing.inverse(), Vector3.ZERO) * Transform3D(Basis(), at))
	return s


## A magazine on a bone of its own: from its floor up to the round on top, both [z, y].
## `slope` is how much the bottom of the grip rises towards the back.
func _box_magazine(floor_at: Array, top: Array, half_width: float, half_depth: float, base := 4.0, slope := 0.0) -> void:
	var from := Vector2(floor_at[0], floor_at[1])
	var up := (Vector2(top[0], top[1]) - from).normalized()
	var across := Vector2(up.y, -up.x)
	var length := from.distance_to(Vector2(top[0], top[1]))
	var box := func(low: float, high: float, deep: float) -> Array:
		return [[low, -deep], [low, deep], [high, deep], [high, -deep]].map(func(c: Array) -> Array:
			var p: Vector2 = from + up * c[0] + across * c[1]
			return [p.x, p.y])
	var out := half_depth + 2.0
	_plate([[from.x - out, from.y - slope * out], [from.x + out, from.y + slope * out], [from.x + out, from.y + slope * out + base], [from.x - out, from.y - slope * out + base]], half_width + 1.5, _of(STEEL, 1.6), 1.0, 0.0, _magazine)
	_plate(box.call(base, length, half_depth), half_width, _of(STEEL, 4.6, func(p: Vector3, n: Vector3) -> Variant:
		# The holes that show how many rounds are left.
		var along := (Vector2(p.z, p.y) - from).dot(up)
		return Color(STEEL[1]) if absf(n.x) > 0.8 and absf((Vector2(p.z, p.y) - from).dot(across) - half_depth * 0.4) < 1.6 and along > base + 8.0 and _striped(along, 11.4) else null), 1.5, 0.0, _magazine)
	# The round on top lies along the gun.
	var tip := Vector2(top[0], top[1]) + up * 1.5
	_bar([[tip.x + half_depth * 0.8, tip.y - half_width * 0.6, tip.y + half_width * 0.6, half_width * 0.62], [tip.x - half_depth * 0.3, tip.y - half_width * 0.6, tip.y + half_width * 0.6, half_width * 0.62],
		[tip.x - half_depth * 0.95, tip.y - half_width * 0.25, tip.y + half_width * 0.25, half_width * 0.25]],
		func(at: Vector3, _n: Vector3, noise: float) -> Color:
			return Color(BRASS[1 + int(noise > 0.4)]) if at.z / MM > tip.x - half_depth * 0.3 else Color(STEEL[4]), 2.0, 2.0, 0.0, _magazine)


# --- The guns ---

## Broad bands of reflected sky on blued metal, broken where the finish has worn
## through. Only the chamfers catch the brightest light.
static func _blued(p: Vector3, n: Vector3, top: float, dark: int) -> Color:
	var across := absf(p.x)
	var row := floorf((across if n.y > 0.5 else top - p.y) * 0.7)
	var nick := sin(row * 2.8 + p.z * 0.14) + cos(row * 1.1 - p.z * 0.072)
	var value := dark
	if n.y > 0.95:
		value += 1 if across < 6.0 else 2
	elif n.y > 0.4:
		value += 3 if nick > -0.6 else 2
	elif n.y < -0.2:
		value -= 1
	elif n.z > 0.9:
		value -= 1
	elif p.y > top - 9.0:
		value += 1
	if nick > 1.7 or nick < -1.65:
		value += 1 if nick > 0.0 else -1
	return Color(STEEL[clampi(value, 0, 6)])


## Each machined groove has a dark floor and a lip facing the light.
static func _flutes(z: float, step: float) -> Color:
	var phase := fposmod(z, step) / step
	return Color(STEEL[1 if phase < 0.45 else (5 if phase < 0.7 else 3)])


## Dull blued steel with a bright worn top, and walnut grips.
func m1911() -> void:
	var port := func(p: Vector3, n: Vector3) -> Variant:
		if n.z < -0.9:
			var out := Vector2(p.x, p.y - 38.5).length()
			return Color(STEEL[0]) if out < 5.0 else (Color(STEEL[6]) if out < 8.0 else null) # the muzzle
		if p.z > -112.0 and p.z < -70.0 and p.y > 35.0 and p.x > -5.5:
			var edge := p.z < -109.0 or p.z > -73.0 or p.y < 38.0 or p.x < -4.0
			return Color(STEEL[0] if edge else STEEL[6]) # the ejection port, on the right
		if absf(n.x) > 0.8 and p.z > -48.0 and p.z < -14.0 and p.y > 26.0:
			return _flutes(p.z + p.y * 0.12, 5.4)
		if absf(n.x) > 0.8 and p.y < 28.5:
			return Color(STEEL[4]) # light along the lower edge
		if n.z > 0.95 and absf(p.x) < 5.0:
			return Color(STEEL[0])
		return _blued(p, n, 50.0, 3)
	_bar([[-193.0, 25.0, 48.5, 10.5], [-190.0, 24.0, 50.0, 11.7], [-10.0, 24.0, 50.0, 11.7], [-6.0, 24.0, 47.0, 11.7]], _of(STEEL, 3.6, port), 5.0, 0.6, 0.0, _slide)
	_rod([[-195.0, 8.0], [-150.0, 8.6]], 38.5, _of(STEEL, 5.6, port))
	# The housing of the spring, under the barrel.
	_bar([[-191.0, 13.5, 27.0, 7.5], [-187.0, 12.5, 27.0, 9.0], [-150.0, 12.5, 27.0, 9.0]], _of(STEEL, 2.0), 1.0, 4.0, 0.0, _slide)
	# The frame, in one piece from the dust cover to the bottom of the grip.
	_plate([[-152, 24.5], [-152, 11.5], [-98, 9], [-58, 9], [-51, 4], [-50, -18], [-31, -82], [20, -79], [21, -73], [5, -28], [2, -8], [6, 1], [23, 8], [22, 12], [6, 13], [-4, 24.5]],
		10.0, _of(STEEL, 3.2, func(p: Vector3, n: Vector3) -> Variant:
			if absf(n.x) > 0.8 and p.y > 21.0:
				return Color(STEEL[1]) # the line under the slide
			# The housing at the back of the grip is grooved.
			return Color(STEEL[1]) if n.z > 0.5 and p.y < -30.0 and _striped(p.y) else null), 1.4)
	# The walnut on either side, checkered, with a smooth light diamond round each screw.
	for way: float in [-1.0, 1.0]:
		_plate([[-43, 5], [-16, 6], [-8, -10], [-1, -30], [13, -72], [8, -77], [-25, -79], [-40, -28]], 3.2, _of(WOOD, 4.0, func(p: Vector3, n: Vector3) -> Variant:
			if absf(n.x) < 0.8:
				return null
			for screw: Vector2 in [Vector2(-27, -6), Vector2(-9, -65)]:
				var off := (Vector2(p.z, p.y) - screw).abs()
				if off.x * 1.5 + off.y < 15.0:
					return Color(WOOD[7] if p.z < screw.x - 1.0 else WOOD[6])
			return Color(WOOD[3]) if posmod(int(floorf(p.y / 2.84)) - int(floorf(p.z / 2.84)), 3) == 0 else null), 1.6, 12.2 * way)
	for screw: Vector2 in [Vector2(-27, -6), Vector2(-9, -65)]:
		_pin(screw.x, screw.y, 3.4, 16.4, _of(STEEL, 2.6))
	_strip([[-99, 11], [-103, 2], [-100, -11], [-90, -18], [-60, -19], [-49, -14]], 4.8, 1.8, _of(STEEL, 3.6))
	_plate([[-62, 9], [-55, 9], [-56, -2], [-61, -13], [-65, -12], [-62, -2]], 3.4, _of(STEEL, 5.0), 0.8)
	# On the left: the slide stop, the button for the magazine and the thumb safety.
	_plate([[-90, 23], [-52, 23], [-52, 19], [-72, 17], [-90, 18]], 1.4, _of(STEEL, 4.6), 0.7, -11.4)
	_pin(-50.0, -8.0, 4.0, 12.0, _of(STEEL, 2.0), -1)
	_plate([[-14, 25], [5, 20], [5, 14], [-4, 13], [-20, 18]], 1.8, _of(STEEL, 4.8), 0.8, -11.6)
	_pin(-83.0, 20.0, 3.0, 11.4, _of(STEEL, 2.0), 1)
	# The spur of the hammer, above the tang of the grip safety.
	_plate([[-7, 28], [-7, 42], [2, 42], [10, 47], [14, 45], [6, 36], [2, 28]], 4.2, _of(STEEL, 2.0, func(p: Vector3, n: Vector3) -> Variant:
		if p.y > 41.0 and n.y > 0.3:
			return _flutes(p.z, 3.8)
		return Color(STEEL[5]) if absf(p.x) > 3.1 else null), 1.0)
	_plate([[-2, 12], [4, 13], [22, 11], [27, 7], [23, 5], [7, -1], [4, -10], [6, -28], [2, -30], [-6, -8]], 6.0, _of(STEEL, 2.2, func(p: Vector3, n: Vector3) -> Variant:
		if n.y > 0.45 and absf(p.x) < 4.0 and p.z < 18.0:
			return Color(STEEL[1 if absf(p.x) < 2.7 else 3])
		return null), 1.4)
	_plate([[-186, 49], [-184, 54.5], [-178, 54.5], [-174, 49]], 1.8, _of(STEEL, 4.0), 0.5, 0.0, _slide)
	_rear_sight(-22.0, 50.0, 5.6)
	_box_magazine([-6.0, -85.0], [-31.0, 21.0], 7.0, 16.0, 6.0, 0.06)


## A dark shoe under two posts. Leave the notch clear and keep its edges dark
## even in direct sunlight. On the Glock the white inlay wraps round the notch.
func _rear_sight(z: float, y: float, high: float, inlay := false) -> void:
	var ink := func(p: Vector3, n: Vector3) -> Variant:
		if n.z > 0.85:
			var x := absf(p.x)
			var h := p.y - y
			if inlay and x < 4.9 and h > 0.55 and h < high - 0.35 and (x > 3.2 or h < 1.9):
				return Color(STEEL[7])
			return Color(STEEL[0])
		return Color(STEEL[3 if n.y > 0.8 else 1])
	var paint := _of(STEEL, 1.0, ink)
	_bar([[z - 6.0, y - 1.4, y + 0.6, 8.5], [z + 4.0, y - 1.4, y + 0.6, 9.5]], _of(STEEL, 1.0), 0.7, 1.0, 0.0, _slide)
	for way: float in [-1.0, 1.0]:
		_bar([[z - 4.0, y - 0.6, y + 0.7, 3.0], [z - 1.0, y - 0.6, y + high, 3.0],
			[z + 5.0, y - 0.6, y + high, 3.0]], paint, minf(1.3, high * 0.35), 0.3, 5.2 * way, _slide)
	_bar([[z - 3.0, y - 0.5, y + high * 0.4, 2.2], [z + 5.0, y - 0.5, y + high * 0.4, 2.2]], paint, 0.0, 0.0, 0.0, _slide)


## A square slide of dark grey steel on a black frame.
func g19() -> void:
	var slide := func(p: Vector3, n: Vector3) -> Variant:
		if n.z < -0.9:
			var out := Vector2(p.x, p.y - 28.0).length()
			return Color(STEEL[0]) if out < 4.6 else (Color(STEEL[5]) if out < 7.4 else null)
		if p.x > -7.0 and p.z > -101.0 and p.z < -62.0 and p.y > 24.5:
			var edge := p.z < -98.5 or p.z > -64.0 or p.x < -5.5 or (p.y < 27.0 and n.x > 0.8)
			return Color(STEEL[0] if edge else STEEL[5]) # the ejection port
		if absf(n.x) > 0.8 and p.z > -28.0 and p.z < 9.0:
			return _flutes(p.z, 5.8)
		if absf(n.x) > 0.8 and p.z < -30.0 and p.y < 16.5:
			return Color(STEEL[4]) # the light line round the flat of the slide
		if n.z > 0.9:
			return Color(STEEL[0 if absf(p.x) < 9.0 else 3])
		return _blued(p, n, 36.0, 2)
	_bar([[-160.0, 14.5, 34.0, 11.0], [-157.0, 13.0, 36.0, 12.7], [11.0, 13.0, 36.0, 12.7], [14.0, 14.0, 35.0, 12.0]], _of(STEEL, 4.0, slide), 3.4, 0.6, 0.0, _slide)
	# The slide cover sits inside a dark rebate. Its lower edge has two little feet.
	var cover := _of(STEEL, 1.0, func(p: Vector3, n: Vector3) -> Variant:
		if n.z > 0.9:
			if p.y < 17.0 or p.y > 31.0:
				return Color(STEEL[1])
			return Color(STEEL[1 if _striped(p.y, 3.4) else 2])
		return Color(STEEL[4 if n.y > 0.35 else 2]))
	_bar([[13.6, 15.5, 32.0, 8.5], [15.1, 15.5, 32.0, 8.5], [15.7, 16.0, 31.2, 7.7]], cover, 2.3, 1.0, 0.0, _slide)
	for way: float in [-1.0, 1.0]:
		_bar([[13.5, 13.6, 17.0, 1.5], [15.5, 13.6, 17.0, 1.5]], cover, 0.4, 0.4, way * 6.2, _slide)
	_rod([[-162.0, 6.6], [-123.0, 7.2]], 28.0, _of(STEEL, 3.0, slide))
	_bar([[-160.5, 12.0, 16.0, 3.4], [-156.0, 12.0, 16.0, 3.4]], _of(STEEL, 1.0))
	# The frame, with a rail under the muzzle.
	_plate([[-158, 13.5], [-158, 4], [-154, 2], [-148, 2], [-147, 4], [-143, 4], [-142, -1], [-104, -2], [-58, -4], [-50, -10], [-49, -18],
		[-46, -30], [-43, -33], [-42, -43], [-38, -46], [-37, -56], [-34, -59], [-32, -78], [23, -72], [26, -68], [12, -36], [4, -16], [1, -6], [3, 0], [13, 6], [15, 13.5]],
		11.6, _of(STEEL, 2.6, func(p: Vector3, n: Vector3) -> Variant:
			if absf(n.x) > 0.8:
				if p.y > 10.5:
					return Color(STEEL[1])
				if p.z < -100.0 and p.y > 1.0 and p.y < 5.0 and p.z > -156.0:
					return Color(STEEL[1]) # the groove of the rail
			# Ridges down the front and the back of the grip.
			return Color(STEEL[1]) if absf(n.z) > 0.5 and p.y < -14.0 and p.y > -68.0 and p.z > -52.0 and _striped(p.y) else null), 2.0)
	# The grip is a little thicker, and rough on its sides.
	_plate([[-46, -14], [-10, -10], [-1, -20], [10, -42], [19, -64], [15, -70], [-28, -74], [-35, -50]], 14.6, _of(STEEL, 1.4, func(p: Vector3, n: Vector3) -> Variant:
		if absf(n.x) < 0.8:
			return null
		return Color(STEEL[2]) if posmod(int(floorf(p.y / 2.84)) + int(floorf(p.z / 2.84)), 3) == 0 else null), 2.6)
	_strip([[-103, 0], [-105, -10], [-104, -26], [-99, -29], [-64, -28], [-48, -22]], 5.0, 1.9, _of(STEEL, 3.2))
	_plate([[-68, -2], [-59, -2], [-60, -12], [-66, -24], [-70, -23], [-67, -12]], 3.6, _of(STEEL, 2.6, func(p: Vector3, n: Vector3) -> Variant:
		return Color(STEEL[6]) if n.z < -0.4 and absf(p.x) < 1.5 else null), 1.0)
	_plate([[-74, 11], [-54, 11], [-54, 7.5], [-74, 7.5]], 1.2, _of(STEEL, 4.0), 0.5, -12.0)
	_pin(-48.0, -13.0, 3.4, 14.4, _of(STEEL, 3.4), -1)
	for pin: Vector2 in [Vector2(-66, 5), Vector2(-51, 2)]:
		_pin(pin.x, pin.y, 1.9, 12.4, _of(STEEL, 4.6))
	_plate([[-153, 35], [-152, 40.5], [-147, 40.5], [-146, 35]], 1.9, _of(STEEL, 1.6, func(p: Vector3, n: Vector3) -> Variant:
		return Color(STEEL[7] if n.z > 0.8 and Vector2(p.x, p.y - 38.7).length() < 1.55 else STEEL[0])), 0.4, 0.0, _slide)
	_rear_sight(5.0, 36.0, 4.8, true)
	_box_magazine([-4.5, -80.5], [-24.0, 9.0], 9.0, 20.0, 7.0, 0.11)


## Bright steel, a black barrel that lies open on top, and black grips.
func bobcat() -> void:
	_rod([[-112.5, 5.2], [-110.0, 5.8], [-48.0, 5.8]], 23.0, _of(STEEL, 2.4, func(p: Vector3, n: Vector3) -> Variant:
		return Color(STEEL[0]) if n.z < -0.9 and Vector2(p.x, p.y - 23.0).length() < 3.2 else null))
	# The slide runs along both sides of the barrel, and closes over it at the back.
	for way: float in [-1.0, 1.0]:
		_plate([[-97, 12], [-97, 20], [-94, 23], [-48, 23], [-48, 12]], 2.4, _of(STEEL, 6.0, func(p: Vector3, n: Vector3) -> Variant:
			return Color(STEEL[3]) if absf(n.x) > 0.8 and p.z < -91.0 else (Color(STEEL[5]) if absf(n.x) > 0.8 and p.y < 14.5 else null)), 1.0, 7.8 * way, _slide)
	_bar([[-50.0, 12.0, 29.5, 10.2], [-12.0, 12.0, 30.5, 10.2], [-4.0, 12.0, 25.0, 10.2], [-1.0, 12.0, 19.0, 9.6]], _of(STEEL, 6.0, func(p: Vector3, n: Vector3) -> Variant:
		if n.z > 0.5 and absf(p.x) < 4.4:
			return Color(STEEL[0])
		if n.y > 0.9 or p.y > 24.0:
			return Color(STEEL[3] if n.y > 0.5 else STEEL[2]) # black on top
		if absf(n.x) > 0.8 and p.z > -36.0:
			return _flutes(p.z, 4.8)
		if n.z > 0.4:
			return Color(STEEL[4 if n.y > 0.2 else 3])
		return null), 3.6, 0.6, 0.0, _slide)
	# The frame, round at the nose where the barrel tips up.
	_plate([[-104, 23], [-108, 18], [-108, 9], [-104, 4], [-96, 3], [-58, 4], [-51, 0], [-49, -20], [-30, -62], [10, -62], [13, -56], [4, -28], [0, -9], [4, 1], [13, 5], [13, 8], [2, 9], [-2, 13], [-94, 13], [-98, 23]],
		9.6, _of(STEEL, 4.4, func(p: Vector3, n: Vector3) -> Variant:
			if n.y > 0.4 and p.z > 0.0:
				return Color(STEEL[2 if absf(p.x) < 3.4 else 5])
			if absf(n.x) > 0.8:
				if _round(p, -103.0, 11.0, 1.9):
					return Color(STEEL[1]) # the hinge
				if p.y > 10.4 and p.z > -95.0:
					return Color(STEEL[3])
			return null), 1.4)
	for way: float in [-1.0, 1.0]:
		_plate([[-50, 11], [-12, 11], [-2, 0], [0, -14], [8, -44], [10, -58], [6, -61], [-27, -61], [-32, -52], [-46, -20]], 3.4, _of(STEEL, 1.4, func(p: Vector3, n: Vector3) -> Variant:
			if absf(n.x) < 0.8:
				return null
			var badge := Vector2(p.z + 32.0, p.y + 3.0).length()
			if badge < 8.0:
				return Color(STEEL[4] if badge > 5.4 else STEEL[3])
			if p.y > -10.0 and p.z > -20.0:
				return null
			return Color(STEEL[2]) if posmod(int(floorf(p.y / 2.84)) + int(floorf(p.z / 2.84)), 3) == 0 else null), 1.8, 10.8 * way)
	for screw: Vector2 in [Vector2(-8, -16), Vector2(3, -56)]:
		_pin(screw.x, screw.y, 2.8, 14.8, _of(STEEL, 5.6))
	_strip([[-94, 4], [-96, -6], [-90, -16], [-76, -22], [-58, -21], [-48, -17]], 4.0, 1.5, _of(STEEL, 5.4))
	_plate([[-69, 4], [-62, 4], [-66, -6], [-74, -15], [-77, -13], [-71, -5]], 2.8, _of(STEEL, 3.4), 0.7)
	# The lever that tips the barrel, the safety and the button for the magazine.
	_plate([[-60, 12], [-52, 12], [-50, 0], [-55, -2], [-58, 3]], 1.4, _of(STEEL, 2.0), 0.6, -10.6)
	_plate([[-9, 14], [2, 9], [4, 4], [-6, 1], [-11, 7]], 2.4, _of(STEEL, 1.8), 0.8, -11.2)
	_pin(2.0, -41.0, 4.0, 14.6, _of(STEEL, 3.0), -1)
	_plate([[-5, 17], [-6, 27], [0, 30], [4, 28], [4, 22], [0, 16]], 3.4, _of(STEEL, 1.8, func(p: Vector3, n: Vector3) -> Variant:
		if n.z > 0.75:
			return Color(STEEL[3 if _striped(p.y, 3.6) else 1])
		return null), 0.8)
	_plate([[-104, 27], [-101, 31.5], [-96, 31.5], [-91, 27]], 1.6, _of(STEEL, 3.0), 0.4)
	_rear_sight(-14.0, 29.6, 2.6)
	_box_magazine([-10.0, -65.5], [-27.0, 9.0], 5.6, 13.0, 5.0)


## A walnut stock with a light top edge, and black metal.
func ruger1022() -> void:
	# Long cathedral grain rolls over the comb and narrows beside the receiver.
	var grain := func(p: Vector3, n: Vector3) -> Variant:
		var t := p.z * 0.026
		var ring := p.y * 0.62 + absf(p.x) * 0.75 + sin(t) * 2.1 + sin(0.6 * t + p.y * 0.08)
		var vein := sin(ring) + 0.46 * sin(ring * 2.2 + t)
		var value := 3 if n.y < 0.25 else 4
		if n.y > 0.82:
			value = 5
		if p.y > 31.0 and p.z < -26.0 and absf(p.x) < 14.0:
			value -= 2
		elif vein < -0.83:
			value -= 1
		elif vein > 0.97:
			value += 1
		return Color(WOOD[value])
	_bar([[292.0, -122.0, -17.0, 18.0], [270.0, -118.0, -14.0, 20.0], [180.0, -86.0, -3.0, 20.0], [98.0, -57.0, 6.0, 19.0], [72.0, -52.0, 5.5, 18.0],
		[56.0, -57.0, 5.0, 17.5], [44.0, -61.0, 9.0, 17.5], [34.0, -58.0, 14.0, 17.0], [20.0, -42.0, 22.0, 16.5], [4.0, -25.0, 30.0, 17.0], [-14.0, -15.0, 36.0, 18.5], [-34.0, -12.0, 38.0, 20.0],
		[-215.0, -8.0, 38.0, 20.5], [-300.0, -4.0, 38.0, 19.5], [-440.0, 5.0, 38.0, 16.5], [-455.0, 9.0, 37.0, 15.0], [-459.0, 14.0, 34.0, 11.0]], _of(WOOD, 3.5, grain), 9.0, 10.0)
	_bar([[296.0, -124.0, -16.0, 18.4], [291.5, -124.0, -16.0, 18.6]], _of(STEEL, 1.4, func(p: Vector3, n: Vector3) -> Variant:
		return Color(STEEL[0]) if n.z > 0.8 and _striped(p.y) else null), 9.0, 10.0)
	# The receiver, with the bolt in its port on the right.
	var port := func(p: Vector3, n: Vector3) -> Variant:
		if p.x > 0.0 and p.z > -158.0 and p.z < -88.0 and p.y > 37.0 and p.y < 50.5 and n.y < 0.95:
			var edge := p.z < -155.0 or p.z > -91.0
			return Color(STEEL[0]) if edge else (Color(STEEL[7]) if p.y > 46.0 else Color(STEEL[6]))
		if n.z > 0.3:
			# On the rounded heel the facets themselves catch the light. A thin
			# dark line seats the metal against the wood.
			if p.y < 39.0:
				return Color(STEEL[0])
			if absf(n.x) > 0.25:
				return Color(STEEL[3 if n.y > 0.6 else 2])
			var light := 3 if n.y > 0.75 else (2 if n.y > 0.4 else 1)
			if absf(p.x) > 7.0 and p.y > 48.0:
				light += 1
			return Color(STEEL[light])
		if n.y > 0.95:
			# Four flush, slotted plug screws on the crown.
			for z: float in [-57.0, -82.0, -169.0, -194.0]:
				var r := Vector2(p.x, p.z - z).length()
				if r < 3.3:
					return Color(STEEL[0 if r > 2.4 or absf(p.x + (p.z - z) * 0.45) < 0.8 else 4])
			if absf(p.x) > 9.0:
				return Color(STEEL[5])
		return _blued(p, n, 55.5, 2)
	_bar([[-24.0, 34.0, 38.5, 10.5], [-25.5, 34.0, 43.0, 12.0], [-30.0, 34.0, 49.0, 14.2],
		[-36.0, 34.0, 53.5, 15.0], [-43.0, 34.0, 55.5, 15.5], [-212.0, 34.0, 55.5, 15.5], [-216.0, 34.0, 53.0, 14.0]], _of(STEEL, 2.6, port), 5.0)
	_bar([[-112.0, 41.0, 46.0, 4.0], [-120.0, 40.0, 47.0, 4.0]], _of(STEEL, 6.0), 1.5, 1.5, 20.0, _slide)
	_rod([[-210.0, 10.5], [-300.0, 9.4], [-642.0, 7.6], [-646.0, 6.8]], 41.0, _of(STEEL, 2.8, func(p: Vector3, n: Vector3) -> Variant:
		return Color(STEEL[0]) if n.z < -0.9 and Vector2(p.x, p.y - 41.0).length() < 3.4 else null))
	# The band that ties the barrel to the stock.
	_bar([[-413.0, 4.0, 52.0, 18.6], [-428.0, 5.0, 51.5, 18.2]], _of(STEEL, 2.0), 7.0, 9.0)
	_pin(-420.0, 14.0, 4.0, 20.4, _of(STEEL, 5.0))
	# The sights: a folding leaf at the back and a gold bead in front.
	_bar([[-269.0, 47.0, 51.0, 7.0], [-243.0, 47.0, 51.0, 7.0]], _of(STEEL, 1.0), 1.0)
	_pin(-256.0, 51.0, 2.5, 7.5, _of(STEEL, 2.6))
	_plate([[-262, 49], [-256, 53], [-250, 60], [-246, 60], [-246, 49]], 6.0, _of(STEEL, 2.0, func(p: Vector3, n: Vector3) -> Variant:
		if n.z > 0.8:
			var notch := absf(p.x)
			if p.y > 54.0 and notch < 1.7:
				return Color(STEEL[0])
			if p.y > 52.5 and p.y < 58.0 and notch < 3.4:
				return Color(STEEL[6])
		return null), 0.6)
	_plate([[-640, 47], [-637, 60], [-630, 60], [-618, 47]], 2.6, _of(STEEL, 2.4, func(p: Vector3, n: Vector3) -> Variant:
		return Color(BRASS[2]) if n.z > 0.4 and p.y > 55.0 else null), 0.6)
	# The guard and the trigger in it, then the lever that lets the magazine go.
	_bar([[-34.0, -16.0, -8.0, 10.0], [-122.0, -14.0, -6.0, 10.0]], _of(STEEL, 2.0))
	_strip([[-40, -13], [-45, -26], [-54, -36], [-72, -40], [-90, -37], [-101, -27], [-108, -14]], 6.4, 1.9, _of(STEEL, 3.4))
	_plate([[-66, -13], [-58, -13], [-60, -22], [-68, -33], [-72, -31], [-66, -22]], 3.6, _of(STEEL, 4.4), 0.8)
	_plate([[-108, -13], [-118, -13], [-120, -20], [-114, -21]], 5.0, _of(STEEL, 3.0), 0.8)
	_magazine_1022()


## Ten rounds go round a spool in it, so it is a short block that hardly shows.
func _magazine_1022() -> void:
	_plate([[-162, -13.5], [-124, -13.5], [-124, 18], [-129, 22], [-162, 22]], 11.5, _of(STEEL, 1.8, func(p: Vector3, n: Vector3) -> Variant:
		if n.y < -0.8:
			return Color(STEEL[3])
		if absf(n.x) > 0.8:
			var out := Vector2(p.z + 143.0, p.y - 4.0).length()
			return Color(STEEL[4]) if out > 9.0 and out < 12.0 else (Color(STEEL[6]) if out < 3.0 else null)
		return null), 2.2, 0.0, _magazine)
	_bar([[-130.0, 22.0, 27.5, 2.8], [-146.0, 22.0, 27.5, 2.8], [-154.0, 24.0, 26.0, 1.2]], _of(BRASS, 1.4), 1.8, 1.8, 0.0, _magazine)


# --- The other weapons, drawn in the hanging hand ---
#
# Their zero is the middle of the fist. They point forward out of its thumb side, and
# down is the way the knuckles face when the arm is raised.

## A claw hammer with a wooden handle on a steel neck. The striking face looks down: with
## the forearm level, that puts the head up and the face forward.
func hammer() -> void:
	_bar([[91.0, -15.0, 15.0, 10.0], [84.0, -20.0, 19.0, 13.5], [60.0, -17.0, 17.0, 12.5], [0.0, -15.0, 16.0, 11.5], [-60.0, -16.0, 16.0, 12.0], [-100.0, -15.0, 15.0, 11.5], [-114.0, -13.0, 13.0, 10.0]],
		_of(WOOD, 4.0, func(p: Vector3, n: Vector3) -> Variant:
			if absf(n.x) > 0.8 and p.z < 40.0 and p.z > -96.0 and p.y > 2.0 and p.y < 8.0:
				return Color(WOOD[7]) # worn light where it is held
			if p.z < -104.0:
				return Color(WOOD[3])
			return Color(WOOD[3]) if sin(p.z * 0.05 + p.y * 0.4) > 0.8 else null), 6.0, 6.0)
	_bar([[-112.0, -9.0, 9.0, 6.0], [-214.0, -9.0, 9.0, 6.0]], _of(STEEL, 5.6), 3.0, 3.0)
	var head := _of(STEEL, 5.2, func(p: Vector3, n: Vector3) -> Variant:
		if n.y < -0.8 and p.y < -60.0:
			return Color(STEEL[7 if Vector2(p.x, p.z + 234.0).length() < 9.0 else 6]) # the worn striking face
		return Color(STEEL[4]) if absf(p.y + 56.0) < 2.0 else null)
	var slab := func(y: float, wide: float, deep: float) -> Array:
		var points := PackedVector3Array()
		for i in 8:
			var way := (i + 0.5) * TAU / 8.0
			points.append(Vector3(sin(way) * wide * 1.08, y, -234.0 + cos(way) * deep * 1.08) * MM)
		return [points, _hand]
	s.loft([slab.call(-73.0, 14.0, 14.0), slab.call(-70.0, 16.5, 16.5), slab.call(-56.0, 16.5, 16.5), slab.call(-52.0, 11.0, 11.0), slab.call(-28.0, 10.0, 11.5),
		slab.call(-16.0, 14.0, 20.0), slab.call(14.0, 14.0, 20.0), slab.call(22.0, 13.5, 15.0)], head)
	# Two claws that bend back over the handle, with a gap between for nails.
	for way: float in [-1.0, 1.0]:
		_plate([[-250, 14], [-250, 26], [-244, 44], [-230, 60], [-210, 71], [-194, 76], [-196, 71], [-212, 60], [-224, 46], [-226, 30], [-219, 14]], 5.4,
			_of(STEEL, 5.4), 1.6, 8.0 * way)


## An open pocket knife with the edge down.
func knife() -> void:
	_plate([[38, -5], [36, 7], [20, 8.5], [-40, 8], [-46, 6], [-46, -6], [-30, -8], [10, -8.5], [34, -9]], 6.4, _of(WOOD, 4.0, func(p: Vector3, n: Vector3) -> Variant:
		return Color(STEEL[5 if n.y < 0.5 else 7]) if p.z > 28.0 or p.z < -37.0 else (Color(WOOD[6]) if p.y > 4.5 and absf(n.x) > 0.8 else null)), 1.8)
	for z: float in [18.0, -20.0]:
		_pin(z, 0.0, 1.7, 7.0, _of(STEEL, 6.0))
	_pin(-42.0, 0.0, 3.0, 7.4, _of(STEEL, 6.0))
	_plate([[-44, -5], [-44, 5.5], [-84, 5.5], [-100, 1.5], [-112, -4], [-98, -7.5], [-50, -7.5]], 1.7, _of(STEEL, 5.6, func(p: Vector3, n: Vector3) -> Variant:
		if absf(n.x) > 0.8 and p.y < -2.0:
			return Color(STEEL[7]) # the ground edge
		return Color(STEEL[3]) if absf(n.x) > 0.8 and p.y > 1.5 and p.y < 4.5 and p.z < -52.0 and p.z > -66.0 else null), 0.8)
