class_name CarKey
extends Interaction
## Putting a key in a car's ignition and turning it. The key is dragged to the slot,
## where it slips in by itself, and is then turned to the right by moving round the
## ignition. Held at START for a moment, the engine catches; let go sooner, it springs
## back to ON, as in a real car.
##
## Touch and mouse drag. On a keyboard, WASD or the arrow keys move the key, and then
## right turns it and left turns it back.

## Made by tools/make_interactions.gd.
const IGNITION := preload("res://interactions/ignition.png")
const BARREL := preload("res://interactions/ignition_barrel.png")
const KEY := preload("res://interactions/car_key.png")
const KEY_IN := preload("res://interactions/car_key_in.png")

const SLOT := Vector2(222, 110)
const KEY_START := Vector2(70, 100)
## From the middle of the key to its point.
const POINT := Vector2(0, -34)
const KEY_AREA := Rect2(20, 60, 280, 110)
## How near the slot the point goes in by itself.
const CATCHES := 13.0
## How near the key a finger must land to take it.
const GRAB := 48.0
## Turning too near the middle would make the key jump.
const LEAST_REACH := 8.0
const ON := deg_to_rad(55)
const START := deg_to_rad(100)
## How long the starter runs before the engine catches.
const CRANK_TIME := 0.7
const PUSH_TIME := 0.18
const KEY_SPEED := 130.0
const KEY_TURN := deg_to_rad(150)
const SPRING_BACK := deg_to_rad(400)

## The middle of the key while it is loose.
var key_at := KEY_START
var is_in := false
## How far the key is turned, from 0 to START.
var turned := 0.0
## How long the starter has run.
var cranked := 0.0

var _finger := -1
var _last := Vector2.ZERO
var _pushed := 0.0
var _runs := false
var _time := 0.0


func hint() -> String:
	if _runs:
		return "It runs."
	if not is_in:
		return "Drag the key to the ignition." if by_touch else "Drag the key to the ignition, or move it with WASD."
	if is_cranking():
		return "Hold it there..."
	return "Turn the key to START, and hold it there." if by_touch else "Drag round to turn the key to START, or hold D."


func is_cranking() -> bool:
	return is_in and turned >= START - 0.03


func step(delta: float, keys: Vector2, arrows: Vector2) -> void:
	_time += delta
	queue_redraw()
	if _runs:
		turned = move_toward(turned, ON, SPRING_BACK * delta)
		return
	var way := (keys + arrows).limit_length()
	if not is_in:
		if way != Vector2.ZERO:
			_move_key(key_at + way * KEY_SPEED * delta)
		return
	_pushed = minf(_pushed + delta / PUSH_TIME, 1.0)
	if _pushed < 1.0:
		return
	if way.x != 0.0:
		_turn(way.x * KEY_TURN * delta)
	elif _finger == -1 and turned > ON:
		turned = move_toward(turned, ON, SPRING_BACK * delta)
	if is_cranking():
		cranked += delta
		if cranked >= CRANK_TIME:
			_runs = true
			Input.vibrate_handheld(150)
			solved.emit()
	else:
		cranked = 0.0


func press(finger: int, at: Vector2, _on_left: bool) -> void:
	if _finger == -1 and (is_in or at.distance_to(key_at) <= GRAB):
		_finger = finger
		_last = at


func drag(finger: int, at: Vector2) -> void:
	if finger != _finger:
		return
	if not is_in:
		_move_key(key_at + at - _last)
	elif _pushed >= 1.0:
		var from := _last - SLOT
		var to := at - SLOT
		if minf(from.length(), to.length()) >= LEAST_REACH:
			_turn(from.angle_to(to))
	_last = at


func release(finger: int) -> void:
	if finger == _finger:
		_finger = -1


func _turn(by: float) -> void:
	if not _runs:
		turned = clampf(turned + by, 0.0, START)


func _move_key(to: Vector2) -> void:
	key_at = to.clamp(KEY_AREA.position, KEY_AREA.end)
	if (key_at + POINT).distance_to(SLOT) <= CATCHES:
		is_in = true
		Input.vibrate_handheld(20)


func _draw() -> void:
	var shake := Vector2.ZERO
	if is_cranking() or _runs:
		var strength := 1.4 if not _runs else 0.6
		shake = (Vector2(sin(_time * 55.0), sin(_time * 43.0)) * strength).round()
	_draw_centered(IGNITION, SLOT + shake)
	_draw_lamps(shake)
	_draw_centered(BARREL, SLOT + shake, turned)
	if is_in and _pushed >= 1.0:
		_draw_centered(KEY_IN, SLOT + shake, turned)
		return
	# Going in, the blade disappears into the slot from the point down.
	var gone := roundf(_pushed * 26.0)
	var size_left := KEY.get_size() - Vector2(0, gone)
	var middle := (SLOT - POINT if is_in else key_at).round()
	var corner := middle - KEY.get_size() / 2.0
	if not is_in:
		draw_texture(KEY, corner + Vector2(3, 4), Color(0, 0, 0, 0.35))
	draw_texture_rect_region(KEY, Rect2(corner, size_left), Rect2(Vector2(0, gone), size_left))


## Two lamps below the ignition: one lights when it is on, the other when the engine runs.
func _draw_lamps(shake: Vector2) -> void:
	var on := is_in and turned >= ON - 0.03
	var lit: Array = [[-9, RED if on and not _runs and (not is_cranking() or fmod(_time, 0.16) < 0.08) else RED.darkened(0.7)], [9, GREEN if _runs else GREEN.darkened(0.75)]]
	for lamp: Array in lit:
		var at := SLOT + Vector2(lamp[0], 56) + shake
		draw_rect(Rect2(at - Vector2(5, 4), Vector2(10, 7)), OUTLINE)
		draw_rect(Rect2(at - Vector2(4, 3), Vector2(8, 5)), lamp[1])
		draw_rect(Rect2(at - Vector2(4, 3), Vector2(8, 1)), Color(lamp[1]).lightened(0.3))
