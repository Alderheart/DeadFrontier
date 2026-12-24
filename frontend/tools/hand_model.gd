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
const THUMB_LENGTHS := [0.041, 0.030, 0.024]
const THUMB_THICK := 0.0115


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


## A ring in millimeters, starting on the back of the hand and passing the
## thumb first. The broad back and cupped palm share this outline with the arm.
static func section(wrist: Vector3, side: float, y: float, back: float, pad: float, radial: float, ulnar: float, size: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for point: Vector2 in [Vector2(back, 0), Vector2(back * 0.88, -radial * 0.55),
			Vector2(back * 0.53, -radial * 0.9), Vector2(0, -radial),
			Vector2(-pad * 0.68, -radial * 0.88), Vector2(-pad, -radial * 0.48),
			Vector2(-pad * 0.84, 0), Vector2(-pad * 0.90, ulnar * 0.51),
			Vector2(-pad * 0.56, ulnar * 0.87), Vector2(-pad * 0.04, ulnar),
			Vector2(back * 0.58, ulnar * 0.90), Vector2(back * 0.91, ulnar * 0.54)]:
		points.append(wrist + Vector3(point.x * side * size, y, point.y * size) * 0.001)
	return points


## `on` gives the weights of a bone by its name. `skin` takes (light from 0 to 4, position
## from the wrist in millimeters, normal, noise). `size` makes a slighter hand, though
## no shorter, since the bones are shared.
static func sculpt(s: Sculptor, cuff: Array, suffix: String, side: float, wrist: Vector3, on: Callable, skin: Callable, size := 1.0) -> void:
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

	# Share the forearm's last ring. Spread wrist flexion over the heel of
	# the hand so the silhouette stays continuous even when the palm turns.
	var palm: Dictionary = on.call("palm" + suffix)
	var fore: Dictionary = on.call("forearm" + suffix)
	var rings := [cuff]
	for row: Array in [[19, 21, 22, 32, 31, 0.20], [7, 21, 22, 32, 30, 0.40],
			[-6, 21, 24, 33, 31, 0.64], [-20, 20, 26, 35, 34, 0.86],
			[-38, 18, 28, 39, 39, 1.0], [-58, 17, 23, 43, 42, 1.0],
			[-76, 16, 19, 44, 42, 1.0], [-91, 12, 14, 42, 40, 1.0]]:
		var points := section(wrist, side, row[0], row[1], row[2], row[3], row[4], size)
		# The little finger starts nearer the wrist. Let the heel of the thumb
		# stand proud and the middle knuckle rise above its neighbours.
		if row[0] < -55:
			points[0].x += 0.002 * side
			for i in range(7, 12):
				points[i].y += 0.008 * (points[i].z - wrist.z) / 0.042
		elif row[0] < 0:
			points[5].x -= side * 0.003 * size
		var weight: float = row[5]
		rings.append([points, palm if weight == 1.0 else {fore.keys()[0]: 1.0 - weight, palm.keys()[0]: weight}])
	s.loft(rings,
		painted.call(func(p: Vector3, n: Vector3) -> float:
			if n.x < -0.55:
				var thenar := p.z + 3.0 + 0.012 * (p.y + 33.0) ** 2
				if absf(thenar) < 2.0 and p.y > -68.0 and p.y < -15.0:
					return 1.8
				if absf(p.y + 69.0 + p.z * 0.2) < 1.5:
					return 1.6
				return 2.55 if thenar < 0.0 else 2.3
			if n.x > 0.4 and p.y < -20.0:
				# Tendons fan out to the knuckles, with hollows between them.
				var spread := clampf(-p.y / 90.0, 0.0, 1.0)
				var pitch := lerpf(12.0, 22.0, spread) * size
				var ridge := absf(fposmod(p.z, pitch) - pitch * 0.5)
				if ridge < 3.0 + spread and p.y > -85.0:
					return 2.95 if p.y < -68.0 else 2.55
				if ridge > pitch * 0.35:
					return 1.85
				return 2.4
			if p.z < -18.0 and p.y < -18.0:
				return 1.8 # under the thumb
			return 2.35 - n.z * 0.2), false, true)

	for finger in FINGERS:
		var shape: Array = SHAPES[finger]
		var thick: float = shape[3] * size * 1.04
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
		for c: Vector2 in [Vector2(back, -0.47), Vector2(back * 0.52, -0.93), Vector2(-front * 0.34, -1.0), Vector2(-front, -0.55),
				Vector2(-front, 0.55), Vector2(-front * 0.34, 1.0), Vector2(back * 0.52, 0.93), Vector2(back, 0.47)]:
			points.append(wrist + (base + frame * (Vector3(c.x, 0, c.y * wide) * thick + Vector3(0, -along, 0))) * mirror)
		rings.append([points, weights])
	var thumb: bool = names[1] == "thumb1"
	if thumb:
		# A broad wedge at the palm, a narrow waist at the joint and a
		# flat thumbnail above the pad. Keep the silhouette in a few planes.
		var root: Dictionary = on.call(names[1] + suffix)
		var knuckle: Dictionary = on.call(names[2] + suffix)
		var tip: Dictionary = on.call(names[3] + suffix)
		var base_joint: float = lengths[0]
		var hinge: float = base_joint + lengths[1]
		var end: float = hinge + lengths[2]
		add.call(-0.014, 1.12, 0.83, 1.0, on.call(names[0] + suffix))
		add.call(0.0, 1.63, 1.0, 1.60, half.call(names[0], names[1]))
		add.call(base_joint * 0.48, 1.62, 1.08, 1.58, root)
		add.call(base_joint - 0.008, 1.21, 1.0, 1.12, root)
		add.call(base_joint, 1.14, 1.17, 0.95, half.call(names[1], names[2]))
		add.call(base_joint + 0.009, 1.0, 0.91, 0.91, knuckle)
		add.call(hinge - 0.006, 0.90, 0.79, 0.78, knuckle)
		add.call(hinge, 0.96, 0.95, 0.74, half.call(names[2], names[3]))
		add.call(hinge + 0.007, 0.90, 0.72, 0.93, tip)
		add.call(end - 0.006, 0.86, 0.68, 0.98, tip)
		add.call(end, 0.60, 0.46, 0.52, tip)
	else:
		add.call(-0.018, 1.0, 0.80, 0.90, on.call(names[0] + suffix))
		add.call(-0.009, 1.04, 1.0, 1.25, on.call(names[0] + suffix))
		add.call(0.0, 1.06, 1.18, 0.95, half.call(names[0], names[1]))
		var start := 0.0
		for i in 3:
			var long: float = lengths[i]
			var bone: Dictionary = on.call(names[i + 1] + suffix)
			var slim := 1.0 - 0.06 * i
			if i < 2:
				add.call(start + long * 0.5, 0.98 * slim, 0.92 * slim, 1.06 * slim, bone)
				add.call(start + long - 0.006, 0.98 * slim, 1.0 * slim, 0.90 * slim, bone)
				add.call(start + long, 1.04 * slim, 1.18 * slim, 0.90 * slim, half.call(names[i + 1], names[i + 2]))
				start += long
				add.call(start + 0.006, 0.97 * slim, 0.98 * slim, 0.90 * slim, on.call(names[i + 2] + suffix))
			else:
				add.call(start + long * 0.36, 1.02 * slim, 0.92 * slim, 1.03 * slim, bone)
				add.call(start + long * 0.65, 0.97 * slim, 0.84 * slim, 1.10 * slim, bone)
				add.call(start + long * 0.86, 0.80 * slim, 0.62 * slim, 0.84 * slim, bone)
				add.call(start + long, 0.42 * slim, 0.22 * slim, 0.40 * slim, bone)
	var first: float = lengths[0] * 1000.0
	var second: float = first + lengths[1] * 1000.0
	var whole: float = second + lengths[2] * 1000.0
	s.loft(rings, painted.call(func(p: Vector3, n: Vector3) -> float:
		var along := -(p - base * 1000.0).dot(frame.y)
		var up := n.dot(frame.x)
		var across := absf((p - base * 1000.0).dot(frame.z)) / (thick * 1000.0)
		var tip := whole - along
		if thumb and up > 0.48 and tip < 18.0:
			var edge := maxf(across * 1.52, absf(tip - 9.5) / 7.6)
			if edge < 0.95:
				return 3.75 if tip < 6.0 else 3.05
			return 1.85 if edge < 1.16 else 2.3
		if up > 0.52 and tip < 18.0:
			# A clipped nail with a crescent of shadow at the cuticle and a pale tip.
			var length := 13.0
			var rim := maxf(across * 1.59, absf(tip - length * 0.61) / (length * 0.51) + across * 0.38)
			if rim < 0.86:
				return 4.0 if tip < 5.0 else 3.35
			if rim < 1.07:
				return 1.55
		if thumb:
			if absf(along - second) < 1.6 and up < -0.25:
				return 1.7
			return 2.45 if up > 0.1 else 2.08
		for joint: float in [0.0, first, second]:
			var fold := along - joint + across * 2.5
			if absf(up) > 0.48 and absf(fold) < 1.6:
				return 1.55
			if up > 0.5 and absf(fold + 3.6) < 2.0:
				return 3.1
		if absf(n.dot(frame.z)) > 0.8:
			return 1.75 # darker between the fingers
		return 2.55 if up < -0.5 else 2.35), false, true)
