extends SceneTree
## Draws every type of zombie walking on the spot, for its card on the admin site.
## Run it again when their models or their walk change. It needs a screen, so not
## through godot.sh; without one, from frontend/:
##   xvfb-run -a godot --rendering-method gl_compatibility --script res://tools/draw_zombies.gd
##
## Each picture is one row of frames, which admin.css plays. It has the count and
## the shape of a frame too.

const FRAMES := 16
const FRAME := Vector2i(128, 208)
const OUTPUT := "res://../backend/admin/zombies/"


func _init() -> void:
	_draw_all.call_deferred()


func _draw_all() -> void:
	var stage := SubViewport.new()
	stage.size = FRAME
	stage.transparent_bg = true
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var surroundings := WorldEnvironment.new()
	surroundings.environment = Environment.new()
	surroundings.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	surroundings.environment.ambient_light_color = Color.WHITE
	surroundings.environment.ambient_light_energy = 0.55
	stage.add_child(surroundings)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.8, 0.6, 0)
	stage.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.0
	camera.position = Vector3(0, 1.7, 5)
	stage.add_child(camera)
	camera.look_at(Vector3(0, 0.93, 0))

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	for kind: Zombie.Kind in Zombie.TYPES:
		for look in ZombieModel.CHOICES:
			var model := ZombieModel.new()
			# They face -Z. This turns the face to the camera and a little to the side.
			model.rotation.y = PI - 0.5
			stage.add_child(model)
			# Cycle through all four wardrobe slots and the hair palette.
			var outfit := look * (1 + ZombieModel.CHOICES + ZombieModel.CHOICES ** 2 + ZombieModel.CLOTHES)
			var colour := (look + int(kind)) % ZombieModel.CHOICES
			var injury := (look + int(kind)) % ZombieModel.INJURIES
			model.become(kind, 0, outfit + ZombieModel.OUTFITS * colour + ZombieModel.UNDAMAGED_LOOKS * injury)
			model.walk(1.0)
			var clips: AnimationPlayer = model.get_node("Model/AnimationPlayer")
			clips.play(clips.assigned_animation, 0.0)
			clips.speed_scale = 0.0
			var strip := Image.create_empty(FRAME.x * FRAMES, FRAME.y, false, Image.FORMAT_RGBA8)
			for i in FRAMES:
				clips.seek(clips.current_animation_length * i / FRAMES, true)
				for wait in 3:
					await process_frame
				var picture := stage.get_texture().get_image()
				picture.convert(Image.FORMAT_RGBA8)
				strip.blit_rect(picture, Rect2i(Vector2i.ZERO, FRAME), Vector2i(FRAME.x * i, 0))
			var id: String = Zombie.TYPES[kind].id
			if look > 0:
				id += "_%d" % look
			var error := strip.save_png(ProjectSettings.globalize_path(OUTPUT + id + ".png"))
			print("%s: %s" % [id, error_string(error)])
			model.free()
	quit()
