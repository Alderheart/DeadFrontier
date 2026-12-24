extends RefCounted
## Sculpts the player's open hands, for make_characters.gd: a palm, four fingers and a
## thumb, each with joints that HandPoses bends. At rest a hand hangs with its fingers
## straight down, its thumb side to the front and its palm to the body.

const Sculptor := preload("res://tools/model_sculptor.gd")
const FINGERS: Array[String] = ["index", "middle", "ring", "little"]
## For each finger: where its knuckle is from the wrist (down, and to the back), how long
## its three bones are and how thick it is, all in meters.
const SHAPES := {
	"index": [0.094, -0.0325, [0.045, 0.027, 0.023], 0.0098],
	"middle": [0.098, -0.0105, [0.050, 0.031, 0.024], 0.0102],
	"ring": [0.094, 0.0115, [0.046, 0.029, 0.024], 0.0096],
	"little": [0.085, 0.0320, [0.035, 0.022, 0.021], 0.0084],
}
## The same for the thumb, which starts towards the palm and stands off to the front.
const THUMB_AT := Vector3(-0.010, -0.022, -0.024)
const THUMB_ALONG := Vector3(-0.30, -0.72, -0.62)
const THUMB_LENGTHS := [0.045, 0.034, 0.029]
const THUMB_THICK := 0.0122


## The bones of one hand, as in make_characters.gd's BONES. The wrist is at `wrist`.
## `side` is 1 for the right hand and -1 for the left.
static func bones(suffix: String, side: float, wrist: Vector3) -> Dictionary:
	var made := {"palm" + suffix: ["hand" + suffix, wrist]}
	for finger in FINGERS:
		var shape: Array = SHAPES[finger]
		var at := wrist + Vector3(0, -shape[0], shape[1])
		for i in 3:
			made["%s%d%s" % [finger, i + 1, suffix]] = ["palm" + suffix if i == 0 else "%s%d%s" % [finger, i, suffix], at]
			at.y -= shape[2][i]
	var along := THUMB_ALONG.normalized() * Vector3(side, 1, 1)
	var thumb := wrist + THUMB_AT * Vector3(side, 1, 1)
	for i in 3:
		made["thumb%d%s" % [i + 1, suffix]] = ["palm" + suffix if i == 0 else "thumb%d%s" % [i, suffix], thumb]
		thumb += along * THUMB_LENGTHS[i]
	return made


## `on` gives the weights of a bone by its name. `skin` takes (light from 0 to 4, position
## from the wrist in millimeters, normal, noise). `size` makes a slighter hand, though
## no shorter, since the bones are shared.
static func sculpt(s: Sculptor, suffix: String, side: float, wrist: Vector3, on: Callable, skin: Callable, size := 1.0) -> void:
	var mirror := Vector3(side, 1, 1)
	var half := func(a: String, b: String) -> Dictionary:
		var both: Dictionary = {}
		both[on.call(a + suffix).keys()[0]] = 0.5
		both[on.call(b + suffix).keys()[0]] = 0.5
		return both
	var painted := func(marks: Callable) -> Callable:
		return func(at: Vector3, n: Vector3, noise: float) -> Color:
			# As on a right hand: the palm is towards -x.
			var p := (at - wrist) * mirror * 1000.0
			var out := n * mirror
			return skin.call(marks.call(p, out), p, out, noise)

	# The palm, thicker at the heel and along the thumb.
	var palm: Dictionary = on.call("palm" + suffix)
	var slice := func(y: float, back: float, front: float, ahead: float, behind: float) -> PackedVector3Array:
		var points := PackedVector3Array()
		for c: Vector2 in [Vector2(back, -ahead * 0.55), Vector2(back * 0.35, -ahead), Vector2(-front * 0.5, -ahead * 0.96), Vector2(-front, -ahead * 0.5),
				Vector2(-front, behind * 0.6), Vector2(-front * 0.4, behind), Vector2(back * 0.4, behind), Vector2(back, behind * 0.5)]:
			points.append(wrist + Vector3(c.x * size * side, y, c.y * size))
		return points
	# It starts on the forearm, or its end would stick out where the wrist bends far.
	s.loft([[slice.call(0.034, 0.021, 0.021, 0.029, 0.028), on.call("forearm" + suffix)],
		[slice.call(0.006, 0.020, 0.020, 0.030, 0.029), half.call("forearm", "palm")],
		[slice.call(-0.022, 0.018, 0.025, 0.036, 0.036), palm],
		[slice.call(-0.052, 0.016, 0.023, 0.041, 0.042), palm],
		[slice.call(-0.080, 0.014, 0.018, 0.0435, 0.0425), palm],
		[slice.call(-0.092, 0.011, 0.013, 0.0425, 0.0405), palm]],
		painted.call(func(p: Vector3, n: Vector3) -> float:
			if n.x < -0.6:
				# The lines of the palm, and the lighter pads under the fingers.
				if absf(p.y + 58.0 - p.z * 0.25) < 1.9 or absf(p.y + 73.0 + p.z * 0.2) < 1.9 and p.z > -22.0:
					return 1.7
				return 3.4
			if n.x > 0.5 and p.y < -40.0:
				# Tendons run to the knuckles.
				var between := absf(fposmod(p.z + 43.5, 22.0) - 11.0)
				return 2.4 if between > 8.6 else 3.0
			return 2.8))

	for finger in FINGERS:
		var shape: Array = SHAPES[finger]
		var thick: float = shape[3] * size
		_digit(s, wrist, Vector3(0, -shape[0], shape[1] * size), Basis(), shape[2], thick, side, ["palm", finger + "1", finger + "2", finger + "3"], suffix, on, half, painted)
	var down := THUMB_ALONG.normalized()
	# The nail of the thumb looks to the front and out, not the way the others do.
	var back := (Vector3(0.45, 0, -0.9) - down * down.dot(Vector3(0.45, 0, -0.9))).normalized()
	_digit(s, wrist, THUMB_AT, Basis(back, -down, back.cross(-down)), THUMB_LENGTHS, THUMB_THICK * size, side, ["palm", "thumb1", "thumb2", "thumb3"], suffix, on, half, painted)


## A finger from its knuckle, which is at `base` from the wrist of a right hand, to its
## tip. In `frame` it hangs down with its nail towards +x.
static func _digit(s: Sculptor, wrist: Vector3, base: Vector3, frame: Basis, lengths: Array, thick: float, side: float, names: Array, suffix: String, on: Callable, half: Callable, painted: Callable) -> void:
	var mirror := Vector3(side, 1, 1)
	var rings := []
	var add := func(along: float, wide: float, back: float, front: float, weights: Dictionary) -> void:
		var points := PackedVector3Array()
		for c: Vector2 in [Vector2(back, -0.50), Vector2(back * 0.1, -1.0), Vector2(-front, -0.55), Vector2(-front, 0.55), Vector2(back * 0.1, 1.0), Vector2(back, 0.50)]:
			points.append(wrist + (base + frame * (Vector3(c.x, 0, c.y * wide) * thick + Vector3(0, -along, 0))) * mirror)
		rings.append([points, weights])
	var thumb: bool = names[1] == "thumb1"
	add.call(-0.014, 1.0, 0.8, 0.9, on.call(names[0] + suffix))
	add.call(0.0, 1.25 if thumb else 1.05, 1.05, 1.4 if thumb else 0.95, half.call(names[0], names[1]))
	var start := 0.0
	for i in 3:
		var long: float = lengths[i]
		var bone: Dictionary = on.call(names[i + 1] + suffix)
		var slim := 1.0 - 0.06 * i
		if i < 2:
			add.call(start + long * 0.5, (1.2 if thumb and i == 0 else 0.96) * slim, 0.92 * slim, (1.35 if thumb and i == 0 else 1.0) * slim, bone)
			add.call(start + long - 0.006, 0.98 * slim, 1.0 * slim, 0.90 * slim, bone)
			add.call(start + long, 1.04 * slim, 1.18 * slim, 0.90 * slim, half.call(names[i + 1], names[i + 2]))
			start += long
			add.call(start + 0.006, 0.97 * slim, 0.98 * slim, 0.90 * slim, on.call(names[i + 2] + suffix))
		else:
			add.call(start + long * 0.55, 0.96 * slim, 0.86 * slim, 1.0 * slim, bone)
			add.call(start + long * 0.86, 0.80 * slim, 0.62 * slim, 0.84 * slim, bone)
			add.call(start + long, 0.42 * slim, 0.22 * slim, 0.40 * slim, bone)
	var first: float = lengths[0] * 1000.0
	var second: float = first + lengths[1] * 1000.0
	var whole: float = second + lengths[2] * 1000.0
	s.loft(rings, painted.call(func(p: Vector3, n: Vector3) -> float:
		var along := -(p - base * 1000.0).dot(frame.y)
		var up := n.dot(frame.x)
		if up > 0.75 and along > whole - 16.0 and along < whole - 2.0:
			# The nail, with a dark rim under it.
			return 1.6 if along < whole - 13.0 else 4.0
		for joint: float in [first, second]:
			if absf(along - joint) < 2.0 and absf(up) > 0.5:
				return 2.0 # creased over the joints
		if absf(n.dot(frame.z)) > 0.8:
			return 2.3 # darker between the fingers
		return 3.5 if up < -0.5 else 3.0), false, true)
