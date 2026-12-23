class_name Daylight
extends CanvasLayer
## Shows the time of a DayClock: turns the sun, which turns every shadow, and lays
## a soft orange over the picture around sunrise and sunset. It is under the Hud,
## so that the bars and buttons keep their colors.

## How high the sun stands at noon and at its lowest, in degrees. A lower sun than
## this would leave whole streets in the shadow of the houses.
const HIGHEST := 58.0
const LOWEST := 20.0
## Hours after sunrise, and before sunset, until the orange is gone.
const GLOW_HOURS := 2.0
## The sun fades in and out in this many hours. While it is out it goes from the
## west back to the east, so nobody sees the shadows jump.
const FADE_HOURS := 0.4
const GLOW := Color(1.0, 0.52, 0.18, 0.14)
const SUN_AT_NOON := Color(0.98, 0.95, 0.9)
const SUN_WHEN_LOW := Color(1.0, 0.8, 0.6)
## The light where the sun does not reach. A low sun hardly lights the ground, so
## there is more of this then.
const SKY_AT_NOON := 0.5
const SKY_WHEN_LOW := 0.85
const SKY_WITHOUT_SUN := 1.1
## Seconds between moves of the sun. Turning it every frame makes the edges of
## shadows crawl, and one of these steps is too small to see.
const STEP := 1.0

var clock: DayClock
var sun: DirectionalLight3D
var sky: Environment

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


## Makes it another time on this screen only.
func set_hour(to: float) -> void:
	clock.set_hour(to)
	show_hour(to)


func show_hour(hour: float) -> void:
	sun.global_basis = Basis.looking_at(-to_sun(hour))
	var low := glow(hour)
	var up := sunlight(hour)
	sun.light_color = SUN_AT_NOON.lerp(SUN_WHEN_LOW, low)
	sun.light_energy = up
	sun.visible = up > 0.0
	sky.ambient_light_energy = lerpf(SKY_WITHOUT_SUN, lerpf(SKY_AT_NOON, SKY_WHEN_LOW, low), up)
	_filter.color = Color(GLOW, GLOW.a * low)
	_filter.visible = low > 0.0


## The way to the sun: from the east, by the south, to the west.
static func to_sun(hour: float) -> Vector3:
	var turn := PI * inverse_lerp(DayClock.SUNRISE, DayClock.SUNSET, hour)
	var height := deg_to_rad(lerpf(LOWEST, HIGHEST, sin(turn)))
	return Vector3(cos(turn) * cos(height), sin(height), sin(turn) * cos(height))


## How orange it is, from 0 in the middle of the day to 1 at sunrise and sunset.
static func glow(hour: float) -> float:
	return 1.0 - smoothstep(0.0, GLOW_HOURS, _from_night(hour))


## How strongly the sun shines, from 0 to 1.
static func sunlight(hour: float) -> float:
	return smoothstep(0.0, FADE_HOURS, _from_night(hour))


static func _from_night(hour: float) -> float:
	return minf(hour - DayClock.SUNRISE, DayClock.SUNSET - hour)
