class_name SupplyModels
extends RefCounted
## Angular props, in the same meters as the held weapons. Materials are shared
## between players; props are built lazily the first time they are held.

const SODAS := ["soda_crown_cola", "soda_coast_cola", "soda_lime_rush", "soda_orange_pop"]
const FOOD_TINS := ["canned_beans", "canned_corn", "canned_tomato"]
const SNACK_BAGS := ["bag_of_chips", "bag_of_trail_mix", "bag_of_pretzels"]
const IDS := ["water_bottle", "bandages", "bandaids", "dressing"] + SODAS + FOOD_TINS + SNACK_BAGS
const LABELS := {
	"soda_crown_cola": preload("res://items/models/soda_crown_cola_label.png"),
	"soda_coast_cola": preload("res://items/models/soda_coast_cola_label.png"),
	"soda_lime_rush": preload("res://items/models/soda_lime_rush_label.png"),
	"soda_orange_pop": preload("res://items/models/soda_orange_pop_label.png"),
	"canned_beans": preload("res://items/models/beans_label.png"),
	"canned_corn": preload("res://items/models/canned_corn_label.png"),
	"canned_tomato": preload("res://items/models/canned_tomato_label.png"),
	"bag_of_chips": preload("res://items/models/chips_packet.png"),
	"bag_of_trail_mix": preload("res://items/models/bag_of_trail_mix_packet.png"),
	"bag_of_pretzels": preload("res://items/models/bag_of_pretzels_packet.png"),
}
const TIN_CONTENTS := {
	"canned_beans": ["9a583e", "b27452"],
	"canned_corn": ["c29a41", "ebcd75"],
	"canned_tomato": ["8b3930", "c65d45"],
}
const BAG_COLORS := {
	"bag_of_chips": ["cba354", "ab803b", "e7c46a", "9c783e"],
	"bag_of_trail_mix": ["b5a16c", "375d51", "d2ba7f", "6e7f5d"],
	"bag_of_pretzels": ["456589", "283f61", "d09c56", "3c506d"],
}
const SCALE := 1.25
static var _materials := {}

## Each package has its own grip. Cylinders sit outside the palm, with
## clearance for the curled fingers; foil is gripped at its edge.
static func grip_transform(id: String) -> Transform3D:
	var at := Vector3(-.061, -.085, 0)
	if id in FOOD_TINS:
		at = Vector3(-.066, -.083, 0)
	elif id in SNACK_BAGS or id == "dressing":
		at = Vector3(-.091, -.09, 0)
	elif id == "bandaids":
		at = Vector3(-.071, -.091, -.026)
	elif id == "bandages":
		at = Vector3(-.055, -.086, -.015)
	return Transform3D(Basis(Vector3.RIGHT, -PI / 2).scaled(Vector3.ONE * SCALE), at)


static func support_transform(id: String) -> Transform3D:
	var at := SupplyMotion.PINCH
	if id == "water_bottle":
		return Transform3D(Basis(Vector3.RIGHT, -PI / 2), at + Vector3(0, .006, .003))
	if id in FOOD_TINS:
		return Transform3D(Basis(Vector3.BACK, -PI / 2) * Basis(Vector3.UP, PI), Vector3(.077, -.084, -.029))
	return Transform3D(Basis(Vector3.BACK, -PI / 2), at + Vector3(.008, 0, 0))


static func cap_height(point: float) -> float:
	return .132 + .022 * smoothstep(.14, .32, point)


static func cap_turn(point: float) -> float:
	return TAU * 1.5 * smoothstep(.13, .32, point)


static func tab_angle(point: float) -> float:
	return 1.1 * smoothstep(.13, .23, point) * (1.0 - smoothstep(.24, .31, point))


static func lid_angle(point: float) -> float:
	return -1.78 * smoothstep(.13, .30, point)


static func _paint(col: String, picture: Texture2D = null) -> StandardMaterial3D:
	var key := col + (picture.resource_path if picture else "")
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(col)
		mat.albedo_texture = picture
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		mat.roughness = 0.87
		_materials[key] = mat
	return _materials[key]


static func _piece(parent: Node3D, label: String, mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	parent.add_child(node)
	return node


static func _box(parent: Node3D, label: String, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _piece(parent, label, mesh, at, mat)


static func _tube(parent: Node3D, label: String, bottom: float, top: float, height: float, at: Vector3, mat: Material, sides := 12, open_top := false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 0
	mesh.cap_top = not open_top
	return _piece(parent, label, mesh, at, mat)


static func _rim(parent: Node3D, label: String, outer: float, inner: float, at: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.outer_radius = outer
	mesh.inner_radius = inner
	mesh.rings = 16
	mesh.ring_segments = 6
	return _piece(parent, label, mesh, at, mat)


## A beveled, tapering packet. Each cross section has eight angular corners.
static func _packet(parent: Node3D, label: String, rings: Array, mat: Material, open_top := false) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var sections: Array[PackedVector3Array] = []
	for ring: Vector3 in rings:
		var points := PackedVector3Array()
		for corner: Vector2 in [Vector2(-0.8, 1), Vector2(0.8, 1), Vector2(1, 0.55), Vector2(1, -0.55), Vector2(0.8, -1), Vector2(-0.8, -1), Vector2(-1, -0.55), Vector2(-1, 0.55)]:
			points.append(Vector3(corner.x * ring.x, ring.y, corner.y * ring.z))
		sections.append(points)
	for j in sections.size() - 1:
		for i in 8:
			var k := (i + 1) % 8
			var a := sections[j][i]
			var b := sections[j][k]
			var c := sections[j + 1][k]
			var d := sections[j + 1][i]
			var u0 := float(i) / 8
			var u1 := float(i + 1) / 8
			var v0 := 1.0 - float(j) / (sections.size() - 1)
			var v1 := 1.0 - float(j + 1) / (sections.size() - 1)
			for vertex: Array in [[a, Vector2(u0, v0)], [c, Vector2(u1, v1)], [b, Vector2(u1, v0)], [a, Vector2(u0, v0)], [d, Vector2(u0, v1)], [c, Vector2(u1, v1)]]:
				surface.set_uv(vertex[1])
				surface.add_vertex(vertex[0])
	for end in ([0] if open_top else [0, sections.size() - 1]):
		var ring := sections[end]
		var center := Vector3(0, ring[0].y, 0)
		for i in 8:
			var k := (i + 1) % 8
			for v: Vector3 in ([center, ring[i], ring[k]] if end == 0 else [center, ring[k], ring[i]]):
				surface.set_uv(Vector2(0.5, 0.5))
				surface.add_vertex(v)
	surface.generate_normals()
	return _piece(parent, label, surface.commit(), Vector3.ZERO, mat)


## A printed side follows the shape of the foil instead of standing off it like a card.
static func _print(parent: Node3D, label: String, rings: Array, mat: Material, back := false) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var sign_z := -1.0 if back else 1.0
	for j in rings.size() - 1:
		var a: Vector3 = rings[j]
		var b: Vector3 = rings[j + 1]
		var y0 := 1.0 - inverse_lerp(rings[0].y, rings[-1].y, a.y)
		var y1 := 1.0 - inverse_lerp(rings[0].y, rings[-1].y, b.y)
		var left := Vector3(-a.x * 0.8, a.y, (a.z + 0.0005) * sign_z)
		var right := Vector3(a.x * 0.8, a.y, (a.z + 0.0005) * sign_z)
		var upper_left := Vector3(-b.x * 0.8, b.y, (b.z + 0.0005) * sign_z)
		var upper_right := Vector3(b.x * 0.8, b.y, (b.z + 0.0005) * sign_z)
		var vertices := [[left, Vector2(0, y0)], [upper_right, Vector2(1, y1)], [right, Vector2(1, y0)], [left, Vector2(0, y0)], [upper_left, Vector2(0, y1)], [upper_right, Vector2(1, y1)]]
		if back:
			vertices.reverse()
		for vertex: Array in vertices:
			surface.set_uv(vertex[1])
			surface.add_vertex(vertex[0])
	surface.generate_normals()
	_piece(parent, label, surface.commit(), Vector3.ZERO, mat)


## The object stands up along its own Y. Its origin is around the place a hand grips it.
static func make(id: String) -> Node3D:
	var prop := Node3D.new()
	prop.name = id
	prop.scale = Vector3.ONE * SCALE
	var metal := _paint("92968b")
	var dark_metal := _paint("515a55")
	if id in SODAS:
		_soda(prop, id, metal, dark_metal)
		return prop
	if id in FOOD_TINS:
		_food_tin(prop, id, metal, dark_metal)
		return prop
	if id in SNACK_BAGS:
		_snack_bag(prop, id)
		return prop
	match id:
		"water_bottle":
			var plastic := _paint("a0c4cb")
			var rib := _paint("7298a4")
			_tube(prop, "Bottle", .031, .032, .135, Vector3(0, .013, 0), plastic)
			_tube(prop, "Shoulder", .032, .014, .032, Vector3(0, .0965, 0), plastic)
			_tube(prop, "Neck", .014, .014, .014, Vector3(0, .119, 0), plastic, 16, true)
			_rim(prop, "Mouth rim", .0145, .010, Vector3(0,.126,0), plastic)
			_tube(prop, "Inside neck", .010, .010, .001, Vector3(0,.119,0), _paint("354a50"), 16)
			for y in [-.049, -.039, -.029, .065, .074]:
				_tube(prop, "Rib", .033, .033, .004, Vector3(0, y, 0), rib)
			_tube(prop, "Label", .033, .033, .050, Vector3(0, .017, 0), _paint("ffffff", preload("res://items/models/water_label.png")))
			_tube(prop, "Cap", .016, .016, .018, Vector3(0, .132, 0), _paint("406c93"), 12)
			for i in 12:
				var angle := float(i) * TAU / 12
				var p := _box(prop.get_node("Cap"), "Flute", Vector3(.003, .014, .002), Vector3(sin(angle) * .016, 0, cos(angle) * .016), _paint("6a93aa"))
				p.rotation.y = angle
		"bandages":
			var gauze := _paint("ffffff", preload("res://items/models/gauze_weave.png"))
			var roll := _tube(prop, "Gauze roll", .029, .029, .050, Vector3(0, .021, 0), gauze)
			roll.rotation.x = PI / 2
			for z in [-.026, .026]:
				var edge := _tube(prop, "Spiral", .025, .025, .002, Vector3(0, .021, z), _paint("b1b09a"))
				edge.rotation.x = PI / 2
				var core := _tube(prop, "Core", .010, .010, .003, Vector3(0, .021, z * 1.06), _paint("5d6258"))
				core.rotation.x = PI / 2
			_box(prop, "Loose end", Vector3(.047, .002, .057), Vector3(0, -.012, .016), gauze).rotation.x = -.22
		"bandaids":
			var fabric := _paint("ffffff", preload("res://items/models/adhesive.png"))
			for i in 2:
				var strip := Node3D.new()
				strip.name = "Strip%d" % i
				prop.add_child(strip)
				strip.position = Vector3(.005 * i, .016, .003 * i)
				strip.rotation.z = -.16 if i == 0 else .31
				_box(strip, "Strip", Vector3(.021, .077, .002), Vector3.ZERO, fabric)
				_box(strip, "Pad", Vector3(.019, .024, .003), Vector3(0, 0, .002), _paint("e7d5b9"))
		"dressing":
			var rings := [Vector3(.039, -.035, .006), Vector3(.041, -.027, .011), Vector3(.041, .055, .011), Vector3(.039, .063, .006)]
			var wrapping := Node3D.new()
			wrapping.name = "Pouch"
			prop.add_child(wrapping)
			_packet(wrapping, "Wrapper", rings, _paint("aaa791"))
			for back in [false, true]:
				_print(wrapping, "Print", rings, _paint("ffffff", preload("res://items/models/dressing_packet.png")), back)
			var pad := _box(prop, "Pad", Vector3(.047, .064, .009), Vector3(0,.015,0), _paint("ffffff", preload("res://items/models/gauze_weave.png")))
			pad.hide()
	return prop


## An aluminum drink can: narrower and taller than a tin of food, with a stay-tab.
static func _soda(prop: Node3D, id: String, metal: Material, dark_metal: Material) -> void:
	var bright := _paint("c6c7b9")
	_tube(prop, "Can", .032, .032, .111, Vector3(0, .012, 0), metal, 16)
	_tube(prop, "Label", .0325, .0325, .104, Vector3(0, .012, 0), _paint("ffffff", LABELS[id]), 16)
	_tube(prop, "Base taper", .028, .032, .007, Vector3(0, -.046, 0), bright, 16)
	_tube(prop, "Bottom rim", .028, .028, .003, Vector3(0, -.051, 0), dark_metal, 16)
	_tube(prop, "Shoulder", .032, .027, .009, Vector3(0, .072, 0), metal, 16)
	_tube(prop, "Top rim", .029, .029, .005, Vector3(0, .079, 0), bright, 16)
	_tube(prop, "Inset", .026, .026, .002, Vector3(0, .082, 0), metal, 16)
	var opening := _tube(prop, "Opening", .010, .010, .001, Vector3(0, .084, .012), dark_metal)
	opening.scale.z = .82
	opening.hide()
	var tab := Node3D.new()
	tab.name = "Tab"
	tab.position = Vector3(0, .085, -.001)
	prop.add_child(tab)
	# A small open ring, not a solid slab; its hinge stays attached.
	_box(tab, "Stem", Vector3(.010, .002, .008), Vector3(0, 0, .004), bright)
	for x in [-.006, .006]:
		_box(tab, "Side", Vector3(.003, .002, .013), Vector3(x, 0, -.006), bright)
	_box(tab, "End", Vector3(.011, .002, .004), Vector3(0, 0, -.013), bright)
	_tube(prop, "Rivet", .003, .003, .002, Vector3(0, .086, -.001), dark_metal, 8)


## A food tin with the correct printed label and contents beneath its hinged lid.
static func _food_tin(prop: Node3D, id: String, metal: Material, dark_metal: Material) -> void:
	var colors: Array = TIN_CONTENTS[id]
	_tube(prop, "Tin", .036, .036, .095, Vector3(0, .015, 0), metal, 16, true)
	_tube(prop, "Label", .037, .037, .080, Vector3(0, .015, 0), _paint("ffffff", LABELS[id]), 16, true)
	_tube(prop, "Bottom rim", .039, .039, .006, Vector3(0, -.034, 0), dark_metal)
	_rim(prop, "Rim", .039, .032, Vector3(0, .064, 0), metal)
	_tube(prop, "Contents", .033, .033, .003, Vector3(0, .054, 0), _paint(colors[0]))
	var count := 12 if id == "canned_corn" else 8
	for i in count:
		var angle := i * TAU / count
		var size := Vector3(.010, .004, .006)
		if id == "canned_corn":
			size = Vector3(.006, .005, .007)
		elif id == "canned_tomato":
			size = Vector3(.014, .006, .010)
		var food := _box(prop, "Piece", size, Vector3(sin(angle) * .022, .058, cos(angle) * .022), _paint(colors[1]))
		food.rotation.y = angle
	var pivot := Node3D.new()
	pivot.name = "Lid"
	pivot.position = Vector3(0, .068, -.035)
	prop.add_child(pivot)
	_tube(pivot, "Top", .036, .036, .004, Vector3(0, 0, .035), metal)
	_tube(pivot, "Inset", .030, .030, .001, Vector3(0, .003, .035), _paint("b1b2a1"))
	_box(pivot, "Pull tab", Vector3(.014, .002, .022), Vector3(0, .006, .04), dark_metal)


## Foil packets share their shape but have their own printed faces, seams and contents.
static func _snack_bag(prop: Node3D, id: String) -> void:
	var colors: Array = BAG_COLORS[id]
	var lower := [Vector3(.044, -.065, .008), Vector3(.046, -.055, .009), Vector3(.040, -.048, .018), Vector3(.044, -.012, .025), Vector3(.047, .039, .023), Vector3(.039, .069, .014)]
	var closed := Node3D.new()
	closed.name = "Seal"
	prop.add_child(closed)
	var rings := lower + [Vector3(.044, .078, .005), Vector3(.045, .089, .005)]
	_packet(closed, "Packet", rings, _paint(colors[0]))
	for back in [false, true]:
		_print(closed, "Print", rings, _paint("ffffff", LABELS[id]), back)
	_box(closed, "Crimp", Vector3(.090, .008, .014), Vector3(0, .084, 0), _paint(colors[1]))
	var top := _box(closed, "Tear edge", Vector3(.087, .006, .012), Vector3(0, .091, 0), _paint(colors[2]))
	for i in 12:
		_box(top, "Crinkle", Vector3(.002, .007, .001), Vector3(-.039 + i * .007, 0, .006), _paint(colors[3]))
	var opened := Node3D.new()
	opened.name = "Open packet"
	prop.add_child(opened)
	var open_rings := lower + [Vector3(.043, .081, .021)]
	_packet(opened, "Packet", open_rings, _paint(colors[0]), true)
	for back in [false, true]:
		_print(opened, "Print", open_rings, _paint("ffffff", LABELS[id]), back)
	# Foil folds inward at the torn edge, leaving a genuinely open mouth.
	var inside := _paint("77766b")
	_packet(opened, "Lining", [Vector3(.038,.063,.012), Vector3(.042,.081,.020)], inside, true)
	_box(opened, "Shadow inside", Vector3(.073,.002,.027), Vector3(0,.062,0), _paint("3b3930"))
	opened.hide()
	_box(prop, "Bottom crimp", Vector3(.090, .006, .013), Vector3(0, -.061, 0), _paint(colors[1]))


static func has_morsel(id: String) -> bool:
	return id in FOOD_TINS or id in SNACK_BAGS or id == "water_bottle"


## A pinch-sized piece of food or a simple spoon, in the support hand during the use.
static func morsel(id: String) -> Node3D:
	var prop := Node3D.new()
	if id == "water_bottle":
		_tube(prop, "Cap", .016, .016, .018, Vector3.ZERO, _paint("406c93"), 12)
	elif id == "bag_of_chips":
		# A thin, irregular curved crisp instead of a square block.
		var points := [Vector3(-.015,-.009,.006), Vector3(-.010,.013,.002),
			Vector3(.004,.019,.001), Vector3(.015,.009,.004), Vector3(.016,-.005,.007),
			Vector3(.005,-.016,.004), Vector3(-.011,-.014,.002)]
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in points.size():
			var next := (i + 1) % points.size()
			for v: Vector3 in [Vector3.ZERO, points[i], points[next], Vector3(0,0,-.002), points[next] - Vector3(0,0,.002), points[i] - Vector3(0,0,.002)]:
				surface.add_vertex(v)
		surface.generate_normals()
		_piece(prop, "Chip", surface.commit(), Vector3.ZERO, _paint("e8c273"))
	elif id in FOOD_TINS:
		_box(prop, "Handle", Vector3(.007, .065, .003), Vector3(0, .010, 0), _paint("a5ada7"))
		var bowl_mesh := SphereMesh.new()
		bowl_mesh.radius = .012
		bowl_mesh.height = .006
		bowl_mesh.radial_segments = 10
		bowl_mesh.rings = 4
		var bowl := _piece(prop, "Bowl", bowl_mesh, Vector3(0,.049,0), _paint("bac1b5"))
		bowl.rotation.x = PI / 2
		bowl.scale.z = 1.3
		var food := Node3D.new()
		food.name = "Food"
		prop.add_child(food)
		if id == "canned_beans":
			_box(food, "Beans", Vector3(.014, .017, .005), Vector3(0, .049, .005), _paint("aa694d"))
		else:
			var color: String = TIN_CONTENTS[id][1]
			for i in 4:
				var at := Vector3(-.004 + .008 * (i % 2), .044 + .009 * floori(i / 2.0), .005)
				_box(food, "Bite", Vector3(.007, .009, .005), at, _paint(color))
	elif id == "bag_of_trail_mix":
		_box(prop, "Peanut", Vector3(.012, .020, .008), Vector3(-.004, .002, 0), _paint("c99a65")).rotation.z = -.3
		_box(prop, "Raisin", Vector3(.011, .010, .008), Vector3(.008, .007, 0), _paint("69463e")).rotation.z = .2
		_box(prop, "Seed", Vector3(.007, .012, .005), Vector3(.006, -.005, .002), _paint("dfbd74"))
	elif id == "bag_of_pretzels":
		# An angular pretzel loop with an actual gap and two crossing legs.
		var points := [Vector2(0, -.012), Vector2(-.015, .001), Vector2(-.014, .013), Vector2(-.005, .017), Vector2(.010, -.004), Vector2(.015, .009), Vector2(.010, .016), Vector2(.002, .016), Vector2(-.010, -.004), Vector2(0, -.012)]
		for i in points.size() - 1:
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			var mid := (a + b) / 2
			var edge := _box(prop, "Twist", Vector3(.004, a.distance_to(b) + .003, .005), Vector3(mid.x, mid.y, 0), _paint("b77d46"))
			edge.rotation.z = Vector2.UP.angle_to(b - a)
			if i % 3 == 0:
				_box(prop, "Salt", Vector3(.002, .002, .001), Vector3(mid.x, mid.y, .003), _paint("e8dfbc"))
	return prop


static func bandage_tail() -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(.044, 1., .0015)
	var strip := MeshInstance3D.new()
	strip.mesh = mesh
	strip.material_override = _paint("ffffff", preload("res://items/models/gauze_weave.png"))
	strip.hide()
	return strip


## Temporary cloth placed on the posed forearm. Keeping the treatment layer
## on the bone prevents it sliding through the arm as the wrist turns.
static func treatment(id: String) -> Node3D:
	var applied := Node3D.new()
	var gauze := _paint("ffffff", preload("res://items/models/gauze_weave.png"))
	if id == "bandages":
		for i in 3:
			var y := -.145 - .020 * i
			var rad := .041 - .004 * i
			var wrap := _tube(applied, "Wrap%d" % i, rad - .002, rad + .002, .023, Vector3(0,y,-.003), gauze, 12)
			wrap.scale.z = 1.22
			_rim(applied, "Fold%d" % i, rad + .002, rad - .002, Vector3(0,y + .010,-.003), _paint("d0cbb5")).scale.z = 1.22
	else:
		var mat := _paint("ffffff", preload("res://items/models/adhesive.png")) if id == "bandaids" else gauze
		var size := Vector3(.003,.061,.025) if id == "bandaids" else Vector3(.004,.065,.047)
		_box(applied, "Applied", size, Vector3(.039,-.169,-.003), mat).rotation.z = -.13
	applied.hide()
	return applied


static func animate_treatment(applied: Node3D, id: String, point: float) -> void:
	applied.visible = point >= (.47 if id == "bandages" else .64) and point < .98
	if id == "bandages":
		for i in 3:
			var show := point >= .47 + .09 * i
			applied.get_node("Wrap%d" % i).visible = show
			applied.get_node("Fold%d" % i).visible = show


## Package changes during the use are purely visual. Reset them when the item is put away.
static func animate(prop: Node3D, id: String, point: float) -> void:
	if id == "water_bottle":
		var cap: Node3D = prop.get_node("Cap")
		cap.rotation.y = cap_turn(point)
		cap.position.y = cap_height(point)
		cap.visible = point < .32
	elif id in SODAS:
		# The stay-tab lifts, punches the opening, then rests back on the lid.
		prop.get_node("Tab").rotation.x = tab_angle(point)
		prop.get_node("Opening").visible = point >= .24
	elif id in FOOD_TINS:
		prop.get_node("Lid").rotation.x = lid_angle(point)
	elif id in SNACK_BAGS:
		prop.get_node("Seal").visible = point < .26
		prop.get_node("Open packet").visible = point >= .26
	elif id == "bandages":
		var unwind := smoothstep(.35, .77, point)
		prop.get_node("Gauze roll").rotation.y = unwind * TAU
		var loose: Node3D = prop.get_node("Loose end")
		loose.scale.z = 1.0 - unwind * .84
		loose.position.z = .016 - unwind * .005
		loose.visible = point < .42
	elif id == "bandaids":
		var backing: Node3D = prop.get_node("Strip1")
		backing.position.x = .005 + smoothstep(.14, .36, point) * .025
		backing.rotation.z = .31 + smoothstep(.14, .36, point) * .75
		backing.visible = point < .27
		prop.get_node("Strip0").visible = point < .65
	elif id == "dressing":
		prop.get_node("Pouch").visible = point < .27
		prop.get_node("Pad").visible = point >= .27 and point < .65
