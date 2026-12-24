class_name Daylight
extends CanvasLayer
## Shows the time of a DayClock: moves the sun, and by night the moon, which turns every
## shadow, colors the sky and the haze, and lays a soft orange over the picture around
## sunrise and sunset. It is under the Hud, so that the bars and buttons keep their colors.
##
## Sun and moon are one and the same light, because a second one with shadows would cost
## a phone too much. It is out for a moment at sunset and sunrise, and changes over then.

## How high they stand in the middle of their way and at the lowest, in degrees. If they
## went lower, whole streets would lie in the shadow of the houses.
const HIGHEST := 58.0
const LOWEST := 20.0
## Hours after sunrise, and before sunset, until the orange is gone, and how many it
## lasts into the night.
const GLOW_HOURS := 2.0
const AFTERGLOW_HOURS := 1.0
## Sun and moon fade in and out in this many hours.
const FADE_HOURS := 0.4
## It is getting dark from this many hours before sunset until this many after it.
const DUSK_FROM := 0.5
const DUSK_TO := 1.2
const GLOW := Color(1.0, 0.52, 0.18, 0.14)
const SUN_AT_NOON := Color(0.98, 0.95, 0.9)
const SUN_WHEN_LOW := Color(1.0, 0.8, 0.6)
const MOON := Color(0.62, 0.74, 1.0)
const MOON_STRENGTH := 0.3
## The light where the sun does not reach. A low sun hardly lights the ground, so
## there is more of this then.
const SKY_AT_NOON := 0.5
const SKY_WHEN_LOW := 0.85
const SKY_WITHOUT_SUN := 1.5
const SKY_COLOR := Color(0.55, 0.62, 0.8)
## Bright enough to find the way, also in a house, as nothing in there gives light.
const SKY_AT_NIGHT := 0.38
const NIGHT_SKY_COLOR := Color(0.5, 0.62, 0.9)
const NIGHT_HAZE := Color(0.055, 0.075, 0.12)
## What is left at night of the light that some shaders add of their own.
const OWN_LIGHT_AT_NIGHT := 0.15
## Seconds between moves of the sun. Turning it every frame makes the edges of
## shadows crawl, and one of these steps is too small to see.
const STEP := 1.0

var clock: DayClock
var sun: DirectionalLight3D
var sky: Environment
## Draws the sky (sky.gdshader).
var sky_material: ShaderMaterial

var _filter := ColorRect.new()
var _wait := 0.0


func _init() -> void:
	layer = 0
	# Time goes on while a menu is open, and the admin menu can change it.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_filter.set_anchors_preset(Control.PRESET_FULL_RECT)
	_filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_filter)


func _ready() -> void:
	show_hour(clock.hour())


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = STEP
		show_hour(clock.hour())


## Makes it another time, on this screen only.
func set_hour(to: float) -> void:
	clock.set_hour(to)
	show_hour(to)


func show_hour(hour: float) -> void:
	var way := to_light(hour)
	sun.global_basis = Basis.looking_at(-way)
	var low := glow(hour)
	var up := strength(hour)
	var dark := darkness(hour)
	var day := DayClock.is_day(hour)
	sun.light_color = SUN_AT_NOON.lerp(SUN_WHEN_LOW, low) if day else MOON
	sun.light_energy = up if day else up * MOON_STRENGTH
	sun.visible = up > 0.0
	var by_day := lerpf(SKY_WITHOUT_SUN, lerpf(SKY_AT_NOON, SKY_WHEN_LOW, low), up if day else 0.0)
	sky.ambient_light_energy = lerpf(by_day, SKY_AT_NIGHT, dark)
	sky.ambient_light_color = SKY_COLOR.lerp(NIGHT_SKY_COLOR, dark)
	var haze := FirstPerson.HAZE.lerp(NIGHT_HAZE, dark)
	sky.fog_light_color = haze
	RenderingServer.global_shader_parameter_set("own_light", lerpf(1.0, OWN_LIGHT_AT_NIGHT, dark))
	if sky_material:
		sky_material.set_shader_parameter("haze", haze)
		sky_material.set_shader_parameter("night", dark)
		sky_material.set_shader_parameter("light_way", way)
		sky_material.set_shader_parameter("light_shown", up)
		sky_material.set_shader_parameter("moon", not day)
	_filter.color = Color(GLOW, GLOW.a * low)
	_filter.visible = low > 0.0


## The way to the sun, or by night to the moon: from the east, by the south, to the west.
static func to_light(hour: float) -> Vector3:
	var turn := PI * inverse_lerp(DayClock.SUNRISE, DayClock.SUNSET, hour)
	if not DayClock.is_day(hour):
		turn = PI * fposmod(hour - DayClock.SUNSET, 24.0) / (24.0 - DayClock.SUNSET + DayClock.SUNRISE)
	var height := deg_to_rad(lerpf(LOWEST, HIGHEST, sin(turn)))
	return Vector3(cos(turn) * cos(height), sin(height), sin(turn) * cos(height))


## How orange it is, from 0 to 1 at sunrise and sunset.
static func glow(hour: float) -> float:
	var hours := _into_day(hour)
	return 1.0 - (smoothstep(0.0, GLOW_HOURS, hours) if hours >= 0.0 else smoothstep(0.0, AFTERGLOW_HOURS, -hours))


## How strongly the sun shines, or by night the moon, from 0 to 1.
static func strength(hour: float) -> float:
	return smoothstep(0.0, FADE_HOURS, absf(_into_day(hour)))


## How dark it is, from 0 by day to 1 at night.
static func darkness(hour: float) -> float:
	return smoothstep(-DUSK_FROM, DUSK_TO, -_into_day(hour))


## Hours from the nearest sunrise or sunset, less than 0 at night.
static func _into_day(hour: float) -> float:
	var noon := (DayClock.SUNRISE + DayClock.SUNSET) / 2.0
	var from_noon := absf(wrapf(hour - noon, -12.0, 12.0))
	return (DayClock.SUNSET - DayClock.SUNRISE) / 2.0 - from_noon
