extends SceneTree
## Writes everything in ModelLibrary for the admin site, which draws it in the browser:
##   library.json  the groups, things, options, colors, and which meshes make up each
##   *.bin         the meshes, by where they are from
##   *.png         their pictures
## tools/export_web.sh runs this for every build, so the site always shows the models as
## they are. To see them on a site run from a checkout:
##   tools/godot.sh --import
##   tools/godot.sh --script res://tools/export_library.gd

const OUTPUT := "res://build/library/"
## A corner takes this many bytes: place (3 floats), way it faces (3 signed bytes and one
## unused), place in the picture (2 floats), and what its color is multiplied with (4 bytes).
const CORNER_BYTES := 28
## A color byte of this is 1, so that a leaf can also be lighter than its tree.
const ONE := 64.0

var _files := {}
## Source and mesh -> its surfaces, as library.json has them.
var _meshes := {}
var _pictures := {}
var _failed := false


func _init() -> void:
	var folder := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(folder)
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	# Keeps Godot from importing the pictures as parts of the game.
	FileAccess.open(OUTPUT + ".gdignore", FileAccess.WRITE).close()

	var things := []
	var ids := {}
	for thing in ModelLibrary.things():
		if ids.has(thing.id):
			_fail("two things are called %s" % thing.id)
		ids[thing.id] = true
		things.append(_describe(thing))
	var groups := ModelLibrary.GROUPS.keys().map(func(id: String) -> Dictionary: return { "id": id, "name": ModelLibrary.GROUPS[id] })
	for file: String in _files:
		_write(file + ".bin", _files[file])
	_write("library.json", JSON.stringify({ "groups": groups, "things": things, "meshes": _meshes, "pictures": _pictures }).to_utf8_buffer())
	print("%d things from %d meshes" % [things.size(), _meshes.size()])
	quit(1 if _failed else 0)


func _describe(thing: Dictionary) -> Dictionary:
	var looks := {}
	var parts := []
	for choice in ModelLibrary.choices(thing):
		var pieces := []
		for piece in ModelLibrary.pieces_of(thing, choice):
			for surface: Dictionary in _export(piece, thing.id):
				if surface.look == "pool":
					continue
				var part: String = surface.get("part", piece.part) if not surface.get("part", "").is_empty() else piece.part
				if not parts.has(part):
					parts.append(part)
			var turn := snappedf(piece.turn, 0.0001)
			pieces.append([piece.source + ":" + piece.mesh, piece.part, snappedf(piece.at.x, 0.0001), snappedf(piece.at.y, 0.0001), snappedf(piece.at.z, 0.0001), turn])
		looks["|".join(PackedStringArray(choice.values()))] = pieces
	# The game darkens the colors of what it reads from models, but not of what it builds in code.
	var darkened: bool = looks.values()[0].all(func(piece: Array) -> bool: return not piece[0].begins_with("made:"))
	# What takes no color of its own comes last.
	if parts.has("") and parts.size() > 1:
		parts.erase("")
		parts.append("")
	var from := {}
	for look: Array in looks.values():
		for piece: Array in look:
			from.merge(_made_by(piece[0], thing))
	return {
		"id": thing.id, "name": thing.name, "group": thing.group, "section": thing.section,
		"options": thing.options.keys().map(func(id: String) -> Dictionary: return { "id": id, "name": thing.options[id].name,
				"values": thing.options[id].values.keys().map(func(value: String) -> Dictionary: return { "id": value, "name": thing.options[id].values[value] }) }),
		"parts": parts.map(func(part: String) -> Dictionary: return { "id": part, "name": ModelLibrary.PARTS.get(part, "Tint" if parts.size() == 1 else "The rest"), "darkened": darkened, "colors": ModelLibrary.palette(thing, part) }),
		"looks": looks, "files": from.keys(),
	}


## The files to change to change this thing, so that whoever works on it finds them.
func _made_by(key: String, thing: Dictionary) -> Dictionary:
	var source := key.get_slice(":", 0)
	if ModelLibrary.SOURCES.has(source):
		var it: Dictionary = ModelLibrary.SOURCES[source]
		return { "frontend/tools/" + it.script: true, it.model.replace("res://", "frontend/"): true }
	if source == "hand":
		return { key.trim_prefix("hand:").replace("res://", "frontend/"): true }
	match key.get_slice(":", 1).get_slice("/", 0):
		"tree": return { "frontend/map/trees/tree_kit.gd": true }
		"bush", "plant": return { "frontend/map/plants/plant_bed.gd": true }
		"block": return { "frontend/map/map_chunk.gd": true }
		"rug", "painting", "switch": return { "frontend/tools/make_textures.gd": true, "frontend/map/houses/rugs.png": true }
	return { "frontend/map/yards/yard_art.gd": true }


## Adds a piece's mesh to its file, once, and gives the surfaces.
func _export(piece: Dictionary, thing: String) -> Array:
	var key: String = piece.source + ":" + piece.mesh
	if _meshes.has(key):
		return _meshes[key]
	var file: String = piece.source if ModelLibrary.SOURCES.has(piece.source) else thing
	var bytes: PackedByteArray = _files.get(file, PackedByteArray())
	var made := []
	for surface in ModelLibrary.surfaces(piece.source, piece.mesh):
		var count: int = surface.vertices.size()
		if count == 0 or surface.normals.size() != count or surface.uvs.size() != count:
			_fail("%s has a mesh without corners, normals or a place in the picture" % key)
			continue
		var told := { "file": file, "first": bytes.size() / CORNER_BYTES, "count": count, "look": surface.look, "picture": _picture(surface, thing) }
		if not surface.get("part", "").is_empty():
			told.part = surface.part
		if surface.has("pool"):
			told.pool = surface.pool
		bytes.append_array(_corners(surface))
		made.append(told)
	if made.is_empty():
		_fail(key + " has no mesh")
	_files[file] = bytes
	_meshes[key] = made
	return made


func _corners(surface: Dictionary) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(surface.vertices.size() * CORNER_BYTES)
	for i: int in surface.vertices.size():
		var at := i * CORNER_BYTES
		var point: Vector3 = surface.vertices[i]
		var normal: Vector3 = surface.normals[i].normalized()
		for axis in 3:
			bytes.encode_float(at + axis * 4, point[axis])
			bytes.encode_s8(at + 12 + axis, roundi(normal[axis] * 127.0))
		bytes.encode_float(at + 16, surface.uvs[i].x)
		bytes.encode_float(at + 20, surface.uvs[i].y)
		var color: Color = surface.colors[i] if not surface.colors.is_empty() else Color.WHITE
		for channel in 3:
			bytes.encode_u8(at + 24 + channel, clampi(roundi(color[channel] * ONE), 0, 255))
		bytes.encode_u8(at + 27, 255)
	return bytes


## Copies a surface's picture over, once, and gives its name.
func _picture(surface: Dictionary, thing: String) -> String:
	if surface.has("image"):
		var called := "%s_%d" % [thing, _pictures.size()]
		var image: Image = surface.image
		if image.is_compressed():
			image.decompress()
		_pictures[called] = {}
		_write(called + ".png", image.save_png_to_buffer())
		return called
	if surface.picture.is_empty():
		return ""
	var called: String = surface.picture.get_file().get_basename()
	if not _pictures.has(called):
		_write(called + ".png", FileAccess.get_file_as_bytes(surface.picture))
		var picture := {}
		if surface.look == "rough":
			picture.brightest = Town._brightest(load(surface.picture))
		elif surface.look == "plant":
			picture.average = Town._average_light(Town.GRASS)
		_pictures[called] = picture
	return called


func _write(file: String, bytes: PackedByteArray) -> void:
	var out := FileAccess.open(OUTPUT + file, FileAccess.WRITE)
	if out == null or not out.store_buffer(bytes):
		_fail("cannot write " + file)


func _fail(what: String) -> void:
	push_error(what)
	_failed = true
