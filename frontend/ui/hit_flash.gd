class_name HitFlash
extends ColorRect
## Shows that something hit the player: the edges of the screen turn red for a moment,
## most on the side it came from.

const SHADER := preload("res://ui/hit_flash.gdshader")
const FADE_TIME := 0.6
## How strong the weakest and the hardest hits show, and how fast those push the player.
const FAINTEST := 0.65
const STRONGEST := 1.0
const HARDEST_PUSH := 7.0

var _strength := 0.0
var _left := 0.0
var _paint := ShaderMaterial.new()


func _init() -> void:
	name = "HitFlash"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_paint.shader = SHADER
	_paint.set_shader_parameter("pixel", TouchControls.PIXEL * 2.0)
	material = _paint
	hide()


## `push` is the way the hit threw the player, in the world.
func show_hit(push: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	var from := (-push).rotated(Vector3.UP, -camera.global_rotation.y if camera else 0.0)
	_paint.set_shader_parameter("from", Vector2(from.x, from.z).normalized())
	_paint.set_shader_parameter("size", size)
	_strength = lerpf(FAINTEST, STRONGEST, clampf(push.length() / HARDEST_PUSH, 0.0, 1.0))
	_left = FADE_TIME
	_paint.set_shader_parameter("strength", _strength)
	show()


func _process(delta: float) -> void:
	if not visible:
		return
	_left -= delta
	_paint.set_shader_parameter("strength", _strength * clampf(_left / FADE_TIME, 0.0, 1.0))
	if _left <= 0.0:
		hide()
