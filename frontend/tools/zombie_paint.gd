extends RefCounted
## Paint in rest space so folds and markings continue across the atlas seams.
## Colours are the lightest tone of each material. Skin has its own shadow colours.

enum Outfit { ROAD, FLANNEL, MECHANIC, APRON, CANVAS, KNIT, CRAWLER }

const INK := Color("211c1a")
const BONE := Color("c3b596")
const RUST := Color("792d20")
const GOLD := Color("c69750")
const DENIM := Color("505954")
const CHARCOAL := Color("393532")
const TEAL := Color("586c60")
const MAROON := Color("71372c")
const SKIN := [Color("bca27e"), Color("cdb79b"), Color("ac9276"), Color("c0aa87"),
	Color("a08a6b"), Color("b69a80"), Color("c2b18a")]

## Keep the original face for each body. The first shirt in each
## row is also what the standalone model wears in the admin preview.
const TOPS := [
	[Outfit.ROAD, Outfit.CANVAS, Outfit.KNIT, Outfit.FLANNEL, Outfit.MECHANIC],
	[Outfit.FLANNEL, Outfit.APRON, Outfit.CANVAS, Outfit.KNIT, Outfit.ROAD],
	[Outfit.MECHANIC, Outfit.FLANNEL, Outfit.ROAD, Outfit.CANVAS, Outfit.KNIT],
	[Outfit.APRON, Outfit.KNIT, Outfit.FLANNEL, Outfit.MECHANIC, Outfit.CANVAS],
	[Outfit.CANVAS, Outfit.MECHANIC, Outfit.FLANNEL, Outfit.ROAD, Outfit.KNIT],
	[Outfit.KNIT, Outfit.CANVAS, Outfit.APRON, Outfit.FLANNEL, Outfit.MECHANIC],
	[Outfit.CRAWLER, Outfit.FLANNEL, Outfit.MECHANIC, Outfit.KNIT, Outfit.ROAD],
]
enum Shoe { LEATHER, CANVAS, RUBBER, OXFORD, HIKING }
enum Bottom { WORK, JEANS, CARGO, CUT_OFFS, CHINOS }

var outfit: Outfit
var _decay := FastNoiseLite.new()


func _init(style: Outfit) -> void:
	outfit = style
	_decay.seed = 137 + style * 31
	_decay.frequency = 1.0
	_decay.fractal_octaves = 3


## Broad, stepped brush marks. Sample on a coarse grid to keep thin marks stable.
func _brush(p: Vector3) -> float:
	var q := (p * 90.0).floor()
	return sin(q.y * 0.83 + q.x * 0.34 + q.z * 0.41) * 0.55 + cos(q.x * 1.07 - q.y * 0.57 + q.z) * 0.45


func _tone(base: Color, p: Vector3, n: Vector3, light := 0.7) -> Color:
	var value := light + n.y * 0.18 - absf(n.x) * 0.08 + _brush(p) * 0.045 + _decay.get_noise_3dv(p * 21.0) * 0.18
	return INK.lerp(base, snappedf(clampf(value, 0.0, 1.0), 0.08))


## Sallow skin with broad patches of lividity. A second scale breaks up the
## edges of the lesions without scattering individual bright pixels.
func _flesh(p: Vector3, n: Vector3, noise: float, light: float) -> Color:
	var stain := _decay.get_noise_3dv(p * 10.0)
	var fleck := _decay.get_noise_3dv(p * 53.0)
	var rot := stain + fleck * 0.52 + (noise - 0.5) * 0.09
	var base: Color = SKIN[outfit].lerp(Color("81754b"), smoothstep(-0.13, 0.49, -stain) * 0.77)
	base = base.lerp(Color("775044"), smoothstep(0.04, 0.41, rot))
	base = base.lerp(Color("452c27"), smoothstep(0.36, 0.55, rot))
	if rot > 0.56:
		base = Color("281b16") if fleck < 0.18 else Color("68291b")
	var shade := light + n.y * 0.16 + fleck * 0.18 + (noise - 0.5) * 0.075
	return Color("2b201b").lerp(base, snappedf(clampf(shade, 0.0, 1.0), 0.06))


func skin(p: Vector3, n: Vector3, noise: float) -> Color:
	var light := 0.84
	if p.y > 1.42 and p.y < 1.565:
		light -= 0.3
	light -= 0.17 * (1.0 - smoothstep(0.0, 0.066, minf(absf(p.y - 1.09), absf(p.y - 0.48))))
	return _flesh(p, n, noise, light)


func face(p: Vector3, n: Vector3, noise: float) -> Color:
	var x := p.x if outfit % 2 == 0 else -p.x
	var y := p.y
	var a := absf(x)
	if p.z > -0.052 or y < 1.49:
		return skin(p, n, noise)
	var grain := _decay.get_noise_3dv(p * 66.0)
	var eye := Vector2(a - 0.042, y - 1.653 - (x * 0.045))
	var socket := (eye * Vector2(0.88, 1.16)).length() + grain * 0.005
	var light := 0.87
	if socket < 0.048:
		# A cloudy cornea partly obscured by the lids.
		if (eye * Vector2(0.74, 1.55)).length() < 0.009 and (x > 0 or outfit in [Outfit.CRAWLER, Outfit.FLANNEL, Outfit.KNIT]):
			return Color("a2977b") if eye.y < 0.001 else Color("766958")
		light -= 0.8 * (1.0 - smoothstep(0.012, 0.046, socket))
	if p.z < -0.115 and y < 1.621:
		return Color("35251c")
	# The gums recede unevenly, with dried blood streaking down one cheek.
	var lip := 1.576 + x * 0.13 - a * 0.14 + grain * 0.009
	var gap := 0.059 if outfit == Outfit.CRAWLER else 0.024 + outfit % 3 * 0.007
	if y < lip + 0.008 and a < 0.045 + grain * 0.015:
		if y < lip and y > lip - gap + a * 0.32:
			if y > lip - 0.008 and fposmod(x, 0.012) < 0.008 and x > -0.021:
				return Color("ab926e").lerp(Color("72553b"), noise)
			return Color("231510")
		if y > lip - gap - 0.01 or x > 0.014 + grain * 0.015:
			return Color("502216").lerp(Color("321913"), noise)
	if a > 0.032:
		light -= 0.36 * (1.0 - smoothstep(0.0, 0.038, absf(y - 1.585)))
	if outfit in [Outfit.ROAD, Outfit.MECHANIC] and y < 1.55 + a * 0.78:
		light -= 0.24
	return _flesh(p, n, noise, light)


## Neutral strands take their colour from the shared material at spawn.
func hair(p: Vector3, n: Vector3, noise: float) -> Color:
	var strands := sin(p.x * 190.0 + p.y * 17.0 + p.z * 107.0 + 2.2 * _decay.get_noise_3dv(p * 35.0))
	return _tone(Color.WHITE, p, n, 0.72 + strands * 0.09 + (noise - 0.5) * 0.08)


func _plaid(p: Vector3) -> Color:
	var across := fposmod(p.x + p.z * 0.45, 0.092)
	var down := fposmod(p.y + p.x * 0.12, 0.092)
	if across < 0.006 or down < 0.006:
		return Color("b07a51")
	if across < 0.036 and down < 0.036:
		return CHARCOAL
	return MAROON if across < 0.036 or down < 0.036 else Color("a1422d")


func _fabric(base: Color, p: Vector3, n: Vector3) -> Color:
	var crease := sin(p.y * 58.0 + absf(p.x) * 19.0 + p.z * 12.0 + _decay.get_noise_3dv(p * 9.0) * 2.5)
	var light := 0.8 - 0.17 * smoothstep(0.43, 1.0, -crease) - 0.32 * (1.0 - smoothstep(0.1, 0.41, p.y))
	return _tone(base, p, n, light)


## Faded hospital print, with a split up the back for the protruding spine.
func _hospital(p: Vector3) -> Color:
	var dot_at := Vector2(fposmod(p.x + p.z * 0.8, 0.045), fposmod(p.y, 0.045))
	return TEAL if dot_at.distance_to(Vector2.ONE * 0.0225) < 0.007 else Color("a3a896")


func torso(p: Vector3, n: Vector3, noise: float, choice: int) -> Color:
	var cloth := _torso(p, n, noise, choice)
	if p.y > 1.45:
		return cloth
	var x := p.x if (choice + outfit) % 2 == 0 else -p.x
	var y := p.y + 0.47 * x
	var rip := Vector2((x - 0.067) * (0.52 + 0.17 * choice), y - 1.21 - 0.056 * (choice % 4)).length() - 0.072
	if choice == 2 or choice == 4:
		rip = Vector2(x - 0.102, (p.y - 1.18) * 0.45).length() - 0.065
	var hem := 0.66 if outfit == Outfit.APRON else 0.84
	var split := Vector2(x + 0.085, (p.y - hem - 0.043) * 0.46).length() - 0.072
	var collar := 1.39 - p.y + absf(x + 0.028) * 0.85
	return _tear(p, n, noise, cloth, minf(minf(rip, split), collar))


func _torso(p: Vector3, n: Vector3, noise: float, choice: int) -> Color:
	var top: Outfit = TOPS[outfit][choice]
	var x := absf(p.x)
	var y := p.y
	var front := n.z < -0.25
	var grain := _brush(p)
	var base := CHARCOAL
	if y > 1.452 or (front and y > 1.355 + x * 1.2):
		return skin(p, n, noise)
	# The crawler's spine protrudes through the fabric at the back.
	if outfit == Outfit.CRAWLER and n.z > 0.0 and x < 0.035 + grain * 0.023 and y > 0.97:
		return _tone(BONE if x < 0.017 else MAROON, p, n)
	# Three slashes cut across the side, with a dark core and a rust edge.
	var cut := y - p.x * 0.63 + grain * 0.008 - (0.19 if top == Outfit.KNIT else 0.0)
	if front and top in [Outfit.ROAD, Outfit.KNIT] and p.x < -0.024 and p.x > -0.175 + grain * 0.04 and cut > 1.12 and cut < 1.234:
		var edge := fposmod(cut, 0.038)
		if edge < 0.022:
			return INK if edge < 0.011 else RUST
	# Stains follow the collar and break into long runs along the cloth.
	if front and top in [Outfit.FLANNEL, Outfit.MECHANIC, Outfit.APRON]:
		var offset := p.x - (0.064 if top == Outfit.MECHANIC else -0.036)
		var streak := sin(174.0 * offset + 4.0 * y) * 0.043 + grain * 0.035
		if y > 1.195 + absf(offset) * 2.2 + streak and y < 1.445:
			return _tone(MAROON, p, n, 0.38 if y > 1.34 else 0.8)
	if top == Outfit.CANVAS and p.x > 0.076 and y > 1.275 + grain * 0.043 and front:
		return _tone(Color("4e2119"), p, n, 0.72)
	match top:
		Outfit.ROAD:
			base = Color("bd652f")
			if absf(y - 1.04) < 0.033 or absf(y - 1.126) < 0.016 or absf(x - 0.107) < 0.025 and y > 1.04:
				base = BONE
			if front and x < 0.021 + maxf(y - 1.21, 0.0) * 0.27:
				base = CHARCOAL
		Outfit.FLANNEL:
			base = _plaid(p)
			if front and x < 0.032 + absf(y - 1.1) * 0.14:
				base = BONE if x < 0.025 + absf(y - 1.1) * 0.14 else INK
		Outfit.MECHANIC:
			base = DENIM
			if y < 0.93 or front and x < 0.009:
				base = CHARCOAL
			elif front and absf(p.x - 0.115) < 0.056 and absf(y - 1.303) < 0.024:
				base = BONE if absf(y - 1.303) > 0.008 else MAROON
			elif absf(y - 1.234) < 0.016 or absf(y - 1.19) < 0.008:
				base = GOLD
		Outfit.APRON:
			base = TEAL
			if front and (x < 0.154 and y < 1.34 or absf(x - 0.114) < 0.024 and y > 1.28) or absf(y - 1.032) < 0.028:
				base = BONE
			if front and y < 0.94 - p.x * 0.55 + grain * 0.053 and x < 0.154:
				base = MAROON if y > 0.77 else Color("52281e")
		Outfit.CANVAS:
			# Open tobacco canvas overshirt with breast pockets and brass press studs.
			base = Color("886442")
			if front:
				var opening := 0.022 + maxf(0.0, y - 1.08) * 0.36
				var pocket := absf(x - 0.128)
				if x < opening:
					base = Color("aca18b") if x < opening - 0.011 else CHARCOAL
				elif absf(x - opening - 0.016) < 0.007 and fposmod(y, 0.094) < 0.014:
					base = GOLD
				elif pocket < 0.05 and y > 1.15 and y < 1.26:
					base = Color("543e30") if y > 1.233 or pocket > 0.044 else Color("755435")
		Outfit.KNIT:
			base = _knit(p)
			if y > 1.32 + x * 1.2 and front or y < 0.9:
				base = Color("463333")
		Outfit.CRAWLER:
			var tear := Vector2(p.x + 0.066, (y - 1.18) * 0.67).length()
			if tear < 0.064 + grain * 0.022:
				var rib := fposmod(y + x * 0.58, 0.055)
				if x < 0.021 or rib < 0.01 and y > 1.1 and y < 1.4:
					return _tone(BONE, p, n)
				return _flesh(p, n, noise, 0.42 if rib < 0.026 else 0.76)
			base = _hospital(p) if y < 1.414 else TEAL
	# Darken the ragged hem where it bunches at the waist.
	var hem := 0.74 if outfit == Outfit.APRON else 0.915
	if y < hem + grain * 0.045:
		base = base.lerp(INK, 0.48)
	return _fabric(base, p, n)


func _knit(p: Vector3) -> Color:
	var row := fposmod(p.y + p.z * 0.09, 0.11)
	if row < 0.012:
		return Color("ac9278")
	return Color("744344") if row < 0.064 else Color("553135")


func arm(p: Vector3, n: Vector3, noise: float, choice: int) -> Color:
	var cloth := _arm(p, n, noise, choice)
	var high := (p.x > 0) == (choice % 2 == 0)
	var y := 1.32 if high else 1.105 + choice * 0.026
	var gap := absf(p.y - y + p.z * 0.65) + maxf(0, p.z) * 0.52
	return _tear(p, n, noise, cloth, gap - (0.063 if high else 0.045))


func _arm(p: Vector3, n: Vector3, noise: float, choice: int) -> Color:
	var top: Outfit = TOPS[outfit][choice]
	var y := p.y
	if top == Outfit.FLANNEL and y > 1.085:
		return _fabric(_plaid(p), p, n)
	if top == Outfit.MECHANIC and y > 1.16:
		return _fabric(GOLD if y < 1.195 else DENIM, p, n)
	if top == Outfit.ROAD and y > 1.22:
		return _fabric(CHARCOAL, p, n)
	if top == Outfit.APRON and y > 1.23:
		return _fabric(TEAL, p, n)
	if top == Outfit.CANVAS and y > 1.035:
		return _fabric(Color("63442f") if y < 1.11 else Color("886442"), p, n)
	if top == Outfit.KNIT and y > 0.89 + 0.03 * _brush(p):
		return _fabric(Color("463333") if y < 0.96 else _knit(p), p, n)
	if top == Outfit.CRAWLER and y > 1.18 + _brush(p) * 0.036:
		return _fabric(_hospital(p), p, n)
	if top == Outfit.CRAWLER and p.x > 0 and y < 0.96:
		return _tone(BONE, p, n, 0.42 if fposmod(y + p.z * 0.27, 0.033) < 0.008 else 0.77)
	return hand(p, n, noise)


func hand(p: Vector3, n: Vector3, noise: float) -> Color:
	var stain := 1.0 - smoothstep(0.69, 0.87, p.y + _brush(p) * 0.025)
	return skin(p, n, noise).lerp(Color("401f14"), stain)


func _bottom(choice: int) -> Bottom:
	return ((choice + outfit) % Bottom.size()) as Bottom


func leg(p: Vector3, n: Vector3, noise: float, choice: int) -> Color:
	var cloth := _leg(p, n, noise, choice)
	var high := (p.x > 0) == (choice % 2 == 0)
	var y := 0.56 + choice * 0.038 if high else 0.43 - choice * 0.044
	var across := absf(p.x) - (0.13 if choice % 3 else 0.075)
	var slope := -0.65 if high else 0.37
	var cut := Vector2((p.y - y + across * slope) * (0.7 if high else 1.15), across * 0.87).length()
	cut += maxf(0, p.z) * 0.85
	var shred := absf(p.y - 0.17 + p.z * 0.52) + absf(p.x + 0.11) * 0.6
	return _tear(p, n, noise, cloth, minf(cut - 0.058, shred - 0.034))


func _leg(p: Vector3, n: Vector3, noise: float, choice: int) -> Color:
	var y := p.y
	var outside := n.x * p.x > 0.0
	var base := CHARCOAL
	var grain := _brush(p)
	match _bottom(choice):
		Bottom.WORK:
			if absf(y - 0.29) < 0.028 or absf(y - 0.35) < 0.009:
				base = Color("afa894")
			elif n.z < -0.4 and absf(y - 0.51) < 0.096:
				base = Color("252423")
		Bottom.JEANS:
			base = Color("475769")
			if absf(y - 0.5) < 0.037 + grain * 0.025 and p.x > 0 and n.z < -0.25:
				return skin(p, n, noise)
			if outside and absf(p.z) < 0.006:
				base = Color("867858")
			elif n.z < -0.45 and absf(y - 0.54) < 0.105 + grain * 0.041:
				base = Color("697683")
		Bottom.CARGO:
			base = Color("656344")
			if outside and y > 0.548 and y < 0.726 and absf(p.z) < 0.059:
				base = Color("434530") if y > 0.681 or absf(p.z) > 0.05 else Color("7b7651")
				if absf(p.z) < 0.009 and absf(y - 0.7) < 0.008:
					base = INK
		Bottom.CUT_OFFS:
			var edge := 0.59 + grain * 0.024 + (0.062 if p.x > 0 else 0.0)
			if y < edge:
				return skin(p, n, noise)
			base = Color("99846a") if y < edge + 0.018 else Color("654734")
		Bottom.CHINOS:
			base = Color("a48a65")
			if y < 0.255 or n.z < -0.45 and absf(y - 0.48) < 0.065 and p.x < 0:
				base = Color("69533e")
	return _fabric(base, p, n)


## Each pair has its own toe, sole and ankle treatment. The low shoes expose
## part of a sock above the collar on the taller boot meshes.
func shoe(p: Vector3, n: Vector3, noise: float, choice: int) -> Color:
	var y := p.y
	var toe := -p.z
	var base := CHARCOAL
	var laces := false
	match choice:
		Shoe.LEATHER:
			base = Color("8d5933")
			if y < 0.034 or y > 0.156:
				base = INK
			elif y < 0.045:
				base = Color("c39362")
			elif toe > 0.134:
				base = Color("553a25")
			laces = true
		Shoe.CANVAS:
			base = Color("933e32")
			if y > 0.126:
				base = Color("918572")
			elif y < 0.038 or toe > 0.136:
				base = BONE
			elif absf(y - 0.045) < 0.005:
				base = INK
			laces = true
		Shoe.RUBBER:
			base = Color("535a3c")
			if y < 0.042 or y > 0.171:
				base = Color("262820")
			elif absf(y - 0.147) < 0.013 or absf(y - 0.053) < 0.006:
				base = GOLD
		Shoe.OXFORD:
			base = Color("332b27")
			if y > 0.107 and toe < 0.078:
				base = Color("655a50")
			elif absf(toe - 0.121) < 0.006 or y < 0.026:
				base = Color("161414")
			elif y < 0.038:
				base = Color("735038")
		Shoe.HIKING:
			base = Color("99886b")
			if y < 0.036 or toe > 0.149 or y > 0.161:
				base = Color("342f29")
			elif absf(toe + y * 0.56 - 0.087) < 0.025:
				base = Color("584633")
			laces = true
	if laces and toe > 0.055 and toe < 0.125 and n.y > 0.3 and fposmod(toe, 0.022) < 0.008:
		base = BONE if choice == Shoe.CANVAS else INK
	var mud := 1.0 - smoothstep(0.008, 0.072, y + _brush(p) * 0.019)
	return _tone(base.lerp(Color("473328"), mud * 0.51), p, n, 0.84 + (noise - 0.5) * 0.08)


func bone(p: Vector3, n: Vector3, noise: float) -> Color:
	return _tone(BONE if noise > 0.16 else Color("94674a"), p, n, 0.88)


func wound(p: Vector3, n: Vector3, noise: float) -> Color:
	var grain := _brush(p)
	var depth := _decay.get_noise_3dv(p * 22.0) + grain * 0.31
	var band := fposmod(p.y + absf(p.x) * 0.36 + p.z * 0.27 + grain * 0.007, 0.043)
	if p.y > 1.06 and p.y < 1.28 and band < 0.012 and depth > -0.25:
		return bone(p, n, noise)
	var red := Color("ae4931") if band < 0.017 else Color("7b251b")
	return _tone(Color("270f0e") if depth < -0.12 else red, p, n, 0.85)


## Distort the edge at two scales. Flecks of pale yarn surround the opening,
## and the dried stain below it breaks into narrow vertical runs.
func _tear(p: Vector3, n: Vector3, noise: float, cloth: Color, distance: float) -> Color:
	var grain := _brush(p)
	var edge := distance + grain * 0.017 + _decay.get_noise_3dv(p * 26.0) * 0.042
	if edge < -0.026:
		if p.y < 0.82 and (p.x > 0 or p.y < 0.38):
			return skin(p, n, noise)
		return wound(p, n, noise)
	if edge < -0.006:
		return skin(p, n, noise).lerp(RUST, 0.35)
	if edge < 0.004:
		return cloth.lerp(BONE, 0.55) if grain > 0.16 else INK
	var drip := _decay.get_noise_3dv(p * Vector3(82, 6, 82))
	if edge < 0.046 + drip * 0.069:
		return cloth.lerp(Color("471612"), 0.76 if edge < 0.024 else 0.47)
	return cloth
