extends VBoxContainer
## A local fitting room for the admin sidebar. It never spawns an enemy.
const BODY := "Model/Skeleton3D/Headwear/Style"

var _kind := Zombie.Kind.MALE
var _look := 0
var _colour := 0
var _injury := 0
var _damage := Sidebar.button("")
var _stage: SubViewport
var _model: ZombieModel
var _picture := TextureRect.new()
var _type := Sidebar.button("")
var _hair := Sidebar.button("")


func _init() -> void:
	name = "Appearance"
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.custom_minimum_size.y = 224
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	add_child(_type)
	_type.pressed.connect(_next_type)
	var line := HBoxContainer.new()
	add_child(line)
	var change := Sidebar.button("Next outfit")
	for pick: Button in [change, _hair]:
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(pick)
	add_child(_damage)
	_damage.pressed.connect(_next_damage)
	change.pressed.connect(_next_outfit)
	_hair.pressed.connect(_next_colour)
	visibility_changed.connect(_show_or_hide)


func _show_or_hide() -> void:
	if not is_visible_in_tree():
		if _stage:
			_picture.texture = null
			_stage.queue_free()
			_stage = null
			_model = null
		return
	if _stage:
		return
	_stage = SubViewport.new()
	_stage.name = "SubViewport"
	_stage.size = Vector2i(360, 448)
	_stage.transparent_bg = true
	_stage.own_world_3d = true
	_stage.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_stage)
	_picture.texture = _stage.get_texture()
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.17
	camera.position = Vector3(0, 1.7, 5)
	_stage.add_child(camera)
	camera.look_at(Vector3(0, 0.96, 0))
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.8, 0.6, 0)
	_stage.add_child(light)
	var room := Environment.new()
	room.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	room.ambient_light_color = Color.WHITE
	room.ambient_light_energy = 0.55
	camera.environment = room
	_refresh()


func _next_type() -> void:
	_kind = ((_kind + 1) % Zombie.TYPES.size()) as Zombie.Kind
	_refresh()


func _next_outfit() -> void:
	# Coprime with 625, so repeated presses visit every outfit.
	_look = (_look + 156) % ZombieModel.OUTFITS
	_refresh()


func _next_damage() -> void:
	_injury = (_injury + 1) % ZombieModel.INJURIES
	_refresh()


func _next_colour() -> void:
	_colour = (_colour + 1) % ZombieModel.HAIR.size()
	_refresh()


func _refresh() -> void:
	if _model:
		_model.free()
	_model = ZombieModel.new()
	_model.rotation.y = PI - 0.45
	_stage.add_child(_model)
	_model.become(_kind, 0, _look + _colour * ZombieModel.OUTFITS + _injury * ZombieModel.UNDAMAGED_LOOKS)
	var names := ["Torn clothes", "Flank", "Thigh", "Forearm", "Left arm", "Right arm"]
	if _kind == Zombie.Kind.CRAWLER:
		names = ["Torn clothes", "Flank", "Thigh", "Lower leg", "Left leg", "Right leg"]
	_damage.text = "Damage · " + names[_injury]
	_model.walk(1.0)
	_type.text = "Next type · " + Zombie.TYPES[_kind].name
	var piece: MeshInstance3D = _model.get_node(BODY)
	_hair.disabled = piece.material_override == null
	_hair.text = "Hat" if _hair.disabled else "Hair · " + ZombieModel.HAIR.keys()[_colour]
