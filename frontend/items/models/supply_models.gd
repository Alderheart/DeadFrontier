class_name SupplyModels
extends RefCounted
## Angular props, in the same meters as the held weapons. Materials are shared
## between players; props are built lazily the first time they are held.

const IDS := ["water_bottle", "bandages", "bandaids", "canned_beans", "bag_of_chips", "dressing"]
const SCALE := 1.25
static var _materials := {}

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


static func _tube(parent: Node3D, label: String, bottom: float, top: float, height: float, at: Vector3, mat: Material, sides := 12) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 0
	return _piece(parent, label, mesh, at, mat)


## A beveled, tapering packet. Each cross section has eight angular corners.
static func _packet(parent: Node3D, label: String, rings: Array, mat: Material) -> MeshInstance3D:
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
	for end in [0, sections.size() - 1]:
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
	match id:
		"water_bottle":
			var plastic := _paint("a0c4cb")
			var rib := _paint("7298a4")
			_tube(prop, "Bottle", .031, .032, .135, Vector3(0, .013, 0), plastic)
			_tube(prop, "Shoulder", .032, .014, .032, Vector3(0, .0965, 0), plastic)
			_tube(prop, "Neck", .014, .014, .014, Vector3(0, .119, 0), plastic)
			for y in [-.049, -.039, -.029, .065, .074]:
				_tube(prop, "Rib", .033, .033, .004, Vector3(0, y, 0), rib)
			_tube(prop, "Label", .033, .033, .050, Vector3(0, .017, 0), _paint("ffffff", preload("res://items/models/water_label.png")))
			_tube(prop, "Cap", .016, .016, .018, Vector3(0, .132, 0), _paint("406c93"), 12)
			for i in 12:
				var angle := float(i) * TAU / 12
				var p := _box(prop.get_node("Cap"), "Flute", Vector3(.003, .014, .002), Vector3(sin(angle) * .016, 0, cos(angle) * .016), _paint("6a93aa"))
				p.rotation.y = angle
		"canned_beans":
			_tube(prop, "Tin", .036, .036, .095, Vector3(0, .015, 0), metal)
			_tube(prop, "Label", .037, .037, .080, Vector3(0, .015, 0), _paint("ffffff", preload("res://items/models/beans_label.png")))
			for y in [-.034, .064]:
				_tube(prop, "Rim", .039, .039, .006, Vector3(0, y, 0), dark_metal)
			_tube(prop, "Contents", .033, .033, .003, Vector3(0, .061, 0), _paint("9a583e"))
			for i in 8:
				var angle := i * TAU / 8
				var bean := _box(prop, "Bean", Vector3(.010, .004, .006), Vector3(sin(angle) * .022, .064, cos(angle) * .022), _paint("b27452"))
				bean.rotation.y = angle
			var pivot := Node3D.new()
			pivot.name = "Lid"
			pivot.position = Vector3(0, .068, -.035)
			prop.add_child(pivot)
			_tube(pivot, "Top", .036, .036, .004, Vector3(0, 0, .035), metal)
			_tube(pivot, "Inset", .030, .030, .001, Vector3(0, .003, .035), _paint("b1b2a1"))
			_box(pivot, "Pull tab", Vector3(.014, .002, .022), Vector3(0, .006, .04), dark_metal)
		"bag_of_chips":
			var foil := _paint("cba354")
			var rings := [Vector3(.044, -.065, .008), Vector3(.046, -.055, .009), Vector3(.040, -.048, .018), Vector3(.044, -.012, .025), Vector3(.047, .039, .023), Vector3(.039, .069, .014), Vector3(.044, .078, .005), Vector3(.045, .089, .005)]
			_packet(prop, "Packet", rings, foil)
			for back in [false, true]:
				_print(prop, "Print", rings, _paint("ffffff", preload("res://items/models/chips_packet.png")), back)
			for y in [-.061, .084]:
				_box(prop, "Crimp", Vector3(.090, .006, .013), Vector3(0, y, 0), _paint("ab803b"))
			var top := _box(prop, "Seal", Vector3(.087, .007, .012), Vector3(0, .090, 0), _paint("e7c46a"))
			for i in 12:
				_box(top, "Crinkle", Vector3(.002, .007, .001), Vector3(-.039 + i * .007, 0, .006), _paint("9c783e"))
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
			_packet(prop, "Pouch", rings, _paint("aaa791"))
			for back in [false, true]:
				_print(prop, "Print", rings, _paint("ffffff", preload("res://items/models/dressing_packet.png")), back)
	return prop


## A pinch-sized piece of food or a simple spoon, in the support hand during the use.
static func morsel(id: String) -> Node3D:
	var prop := Node3D.new()
	if id == "bag_of_chips":
		_box(prop, "Chip", Vector3(.028, .033, .004), Vector3.ZERO, _paint("e8c273")).rotation.z = .22
	elif id == "canned_beans":
		_box(prop, "Handle", Vector3(.007, .065, .003), Vector3(0, .010, 0), _paint("a5ada7"))
		_box(prop, "Bowl", Vector3(.020, .029, .005), Vector3(0, .049, 0), _paint("bac1b5"))
		_box(prop, "Beans", Vector3(.014, .017, .005), Vector3(0, .049, .005), _paint("aa694d"))
	return prop


## Package changes during the use are purely visual. Reset them when the item is put away.
static func animate(prop: Node3D, id: String, point: float) -> void:
	if id == "water_bottle":
		var cap: Node3D = prop.get_node("Cap")
		cap.rotation.y = smoothstep(.10, .25, point) * TAU
		cap.position.y = .132 + smoothstep(.10, .28, point) * .017
		cap.visible = point < .28
	elif id == "canned_beans":
		prop.get_node("Lid").rotation.x = -1.95 * smoothstep(.13, .32, point)
	elif id == "bag_of_chips":
		prop.get_node("Seal").visible = point < .28
	elif id == "bandages":
		var unwind := smoothstep(.20, .70, point)
		prop.get_node("Gauze roll").rotation.y = unwind * TAU
		var loose: Node3D = prop.get_node("Loose end")
		loose.scale.z = 1.0 + unwind * .65
		loose.position.z = .016 + unwind * .014
	elif id == "bandaids":
		var backing: Node3D = prop.get_node("Strip1")
		backing.position.x = .005 + smoothstep(.14, .36, point) * .025
		backing.rotation.z = .31 + smoothstep(.14, .36, point) * .75
		backing.visible = point < .43
