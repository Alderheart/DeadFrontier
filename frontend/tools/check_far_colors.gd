extends SceneTree
## Checks that the far view shows walls, roofs and ground in the colors they have nearby
## (see FarLook, which works those out by rules of its own). It draws a patch of each
## with the material that chunks use, from as far off as chunks end, then the same patch
## as the far view has it, and prints both colors. Run it after changing a shader that
## FarLook follows, or a picture of one. It draws, so unlike most tools it needs a screen,
## and the renderer that browsers have. From frontend/:
##   xvfb-run -a godot --rendering-method gl_compatibility --script res://tools/check_far_colors.gd
##
## Both are drawn without sun or shadow, only their own colors: far.gdshader lights
## them as the shaders nearby do, which a look at the game shows well enough.

## The side of a patch, and how far off it is seen from, in meters.
const SIDE := 40.0
const AWAY := 100.0
const ABOVE := 60.0
## How far apart the two may be, in the 256 steps of a color on the screen.
const CLOSE_ENOUGH := 6.0

var _town: Town
var _look := FarLook.new()
var _camera := Camera3D.new()
var _drawn := MeshInstance3D.new()
var _off := 0


func _initialize() -> void:
	_town = Town.new()
	root.add_child(_town)
	await process_frame # until it has made its materials
	while not _look.work(Time.get_ticks_usec() + 100000):
		pass
	_camera.fov = 75.0
	_camera.far = 1000.0
	root.add_child(_camera)
	_camera.make_current()
	root.add_child(_drawn)
	# Every surface gets the same white light from all sides, so the screen shows
	# its color alone.
	root.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	for kind: int in WallFinishes.COLORS:
		for color: Color in [WallFinishes.COLORS[kind][0], WallFinishes.COLORS[kind][-1]]:
			var near := _patch(true, color, Vector2(0.0, 5.0), Vector2(0.0, kind), false)
			await _compare("%s wall %s" % [WallFinishes.Kind.keys()[kind].to_lower(), color.to_html(false)],
					near, _town.walls_material, true, _look.wall(kind, color))
	var roofs := [[RoofMaker.Cover.GRAVEL, RoofMaker.GRAVEL_COLOR]]
	for cover: int in RoofMaker.COLORS:
		roofs.append([cover, RoofMaker.COLORS[cover][0]])
		roofs.append([cover, RoofMaker.COLORS[cover][-1]])
	for roof: Array in roofs:
		var color: Color = roof[1]
		var near := _patch(true, Color(color, roof[0] / 10.0), Vector2(1.0, 5.0), Vector2.ZERO, true)
		await _compare("%s roof %s" % [RoofMaker.Cover.keys()[roof[0]].to_lower(), color.to_html(false)],
				near, _town.roofs_material, true, _look.roof(roof[0], color))
	# So wide that ground.gdshader leaves its sides whole.
	var road := _patch(false, Color.WHITE, Vector2(0.0, 1000.0), Vector2.ZERO, false)
	await _compare("road", road, _town._materials.asphalt, false, _look.road)
	await _compare("footpath", road, _town._materials.paving, false, _look.footpath)
	await _compare("sidewalk", _paths(), _town._materials.sidewalk, false, _look.sidewalk)
	await _compare("driveway", _paths(), _town._materials.driveway, false, _look.driveway)
	for kind: String in WorldMap.AREA_COLORS:
		if kind == "water":
			await _compare("water", _patch(false, Color.WHITE, Vector2.ZERO, Vector2.ZERO, false), _town._materials.water, false, _look.water)
		else:
			var color: Color = WorldMap.AREA_COLORS[kind]
			await _compare(kind, _patch(false, color, Vector2.ZERO, Vector2.ZERO, false), _town._materials.land, false, _look.land(color))
	print("All far colors are those nearby." if _off == 0 else "%d far colors are off: see FarLook." % _off)
	quit(1 if _off > 0 else 0)


## A square patch, standing up or lying flat, with one color and UV at every corner.
## With `sloped`, UV2 is the place on it in meters, as roofs have it.
func _patch(upright: bool, color: Color, uv: Vector2, uv2: Vector2, sloped: bool) -> MeshBuilder:
	var builder := MeshBuilder.new()
	builder.color = color
	var half := SIDE / 2.0
	# A wall begins above the dirt at its foot.
	var corners := [Vector3(-half, 1.0, 0.0), Vector3(half, 1.0, 0.0), Vector3(half, 1.0 + SIDE, 0.0), Vector3(-half, 1.0 + SIDE, 0.0)]
	if not upright:
		corners = [Vector3(-half, 0.5, half), Vector3(half, 0.5, half), Vector3(half, 0.5, -half), Vector3(-half, 0.5, -half)]
	# Clockwise as the camera sees them, or the far view would not draw their backs.
	for i: int in [0, 2, 1, 0, 3, 2]:
		var corner: Vector3 = corners[i]
		builder.vertices.append(corner)
		builder.normals.append(Vector3.BACK if upright else Vector3.UP)
		builder.colors.append(color)
		builder.uvs.append(uv)
		builder.uv2s.append(Vector2(corner.x, corner.y) if sloped else uv2)
	return builder


## Twenty paths side by side, as sidewalk.gdshader takes them: each has slabs of a shade
## of its own.
func _paths() -> MeshBuilder:
	var builder := MeshBuilder.new()
	var half := SIDE / 2.0
	for path in 20:
		var middle := -half + 1.0 + path * 2.0
		for corner: Vector2 in [Vector2(-1, 0), Vector2(1, 1), Vector2(1, 0), Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 1)]:
			builder.vertices.append(Vector3(middle + corner.x, 0.5, half - corner.y * SIDE))
			builder.normals.append(Vector3.UP)
			builder.colors.append(Color.WHITE)
			builder.uvs.append(Vector2(corner.x, 1.0))
			builder.uv2s.append(Vector2(corner.y * SIDE, path))
	return builder


## Draws a patch with the material it has nearby, then as the far view has it in
## `stored`, and prints what the screen shows of each.
func _compare(what: String, patch: MeshBuilder, material: Material, upright: bool, stored: Color) -> void:
	if upright:
		_camera.position = Vector3(0.0, 1.0 + SIDE / 2.0, AWAY)
		_camera.look_at(Vector3(0.0, 1.0 + SIDE / 2.0, 0.0))
	else:
		_camera.position = Vector3(0.0, ABOVE, 0.0)
		_camera.look_at(Vector3(0.0, 0.0, 0.0), Vector3.FORWARD)
	_drawn.mesh = patch.commit()
	_drawn.material_override = material
	var near := await _seen()
	var far := MeshBuilder.new()
	far.vertices = patch.vertices
	far.normals = patch.normals
	for corner in patch.vertices:
		far.colors.append(stored)
		# No windows, and as high up as it is, where no dirt darkens a wall.
		far.uvs.append(Vector2(FarCell.BLIND, corner.y))
		far.uv2s.append(Vector2.ZERO)
	_drawn.mesh = far.commit()
	_drawn.material_override = _town.far.solid_material
	var afar := await _seen()
	var apart := maxf(absf(near.r - afar.r), maxf(absf(near.g - afar.g), absf(near.b - afar.b))) * 255.0
	if apart > CLOSE_ENOUGH:
		_off += 1
	print("%-26s near %3d %3d %3d   far %3d %3d %3d   %s" % [what, roundi(near.r * 255.0), roundi(near.g * 255.0), roundi(near.b * 255.0),
			roundi(afar.r * 255.0), roundi(afar.g * 255.0), roundi(afar.b * 255.0), "" if apart <= CLOSE_ENOUGH else "OFF"])


## The color in the middle of the screen: what its pixels there add up to as light.
func _seen() -> Color:
	for i in 3:
		await process_frame
	var shot := root.get_texture().get_image()
	var middle := shot.get_size() / 2
	var reach := shot.get_height() / 12
	var light := Color(0, 0, 0)
	var read := 0
	for y in range(middle.y - reach, middle.y + reach):
		for x in range(middle.x - reach, middle.x + reach):
			light += shot.get_pixel(x, y).srgb_to_linear()
			read += 1
	light /= float(read)
	return Color(light.r, light.g, light.b).linear_to_srgb()
