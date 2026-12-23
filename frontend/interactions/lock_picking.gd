class_name LockPicking
extends Interaction
## Picking a lock with two tools. On the left is the front of the lock with the wrench
## that turns it, and on the right a cut through it with the pins and the pick. What
## the lock does is up to LockPuzzle.
##
## Touch: the left thumb pushes the wrench up, and the right one moves the pick in and
## out and lifts it. Both work anywhere on their half of the screen, so that thumbs do
## not cover the lock. Mouse: it moves the pick, and W and S or the wheel turn the
## wrench, which can be dragged too. The arrow keys move the pick as well.

## Made by tools/make_interactions.gd.
const FACE := preload("res://interactions/lock_face.png")
const PLUG := preload("res://interactions/lock_plug.png")
const WRENCH := preload("res://interactions/lock_wrench.png")
const BODY := preload("res://interactions/lock_body.png")

const FACE_AT := Vector2(66, 108)
const BODY_AT := Vector2(124, 30)
## Left of this the mouse is for the wrench.
const DIVIDE := 122.0
## Where a gap has to be for its pin to set.
const LINE_Y := 96.0
## The lower end of a pin at rest.
const REST_Y := 140.0
const SPRING_Y := 37.0
const PIN_WIDTH := 12
const DRIVER := 16.0
const FIRST_PIN := 146.0
const PIN_ROOM := 144.0
const MOST_BETWEEN := 36.0
## Where the point of the pick can go.
const PICK_AREA := Rect2(132, 100, 168, 54)
## How near the middle of a pin the point must be to lift it.
const TOUCHES := 8.0
## How far the wrench turns at full pressure, and once the lock is free.
const FULL_TURN := deg_to_rad(60)
const OPEN_TURN := 1.5
## Pixels of dragging for full pressure.
const WRENCH_WAY := 65.0
## The pick moves less than the thumb, for a steadier hand.
const THUMB := 0.65
## Each second, for keys, and for the wrench let go by a thumb.
const KEY_TURN := 0.55
const KEY_PICK := 45.0
const SPRING_BACK := 2.5
const WHEEL_TURN := 0.05

var puzzle: LockPuzzle
## From 0 to 1, and to OPEN_TURN once the lock is free.
var pressure := 0.0
## The point of the pick.
var tip := Vector2(PICK_AREA.position.x, PICK_AREA.end.y)

var _wrench_finger := -1
var _pick_finger := -1
var _last := {}
## A thumb has to stay on the wrench, but keys and the mouse leave it where it is.
var _springs_back := false
var _is_open := false
## Fades after a pin sets, and after the pick slips.
var _flash := 0.0
var _slip := 0.0
var _time := 0.0


func _init(level: int, lock_seed: int) -> void:
	puzzle = LockPuzzle.new(level, lock_seed)
	puzzle.pin_set.connect(func() -> void:
		_flash = 1.0
		Input.vibrate_handheld(25))
	puzzle.slipped.connect(func() -> void:
		_slip = 1.0
		Input.vibrate_handheld(120))


func hint() -> String:
	if _is_open:
		return "It's open."
	if puzzle.is_free():
		return "Every pin is set. Turn the wrench all the way."
	if _slip > 0.0:
		return "The pick slipped, and the pins dropped."
	if puzzle.is_too_tight(pressure):
		return "Too hard! Ease off the wrench."
	if not puzzle.is_holding(pressure):
		return ("Push up with your left thumb" if by_touch else "Hold W, or drag up,") + " to turn the wrench into the yellow."
	if puzzle.strain > 0.1:
		return "Too high! Lower the pick."
	var how := "Right thumb" if by_touch else "Mouse"
	return how + (": lift the yellow pin until its gap is at the line." if puzzle.shows else ": find the pin that sticks, and lift its gap to the line.")


func step(delta: float, keys: Vector2, arrows: Vector2) -> void:
	_time += delta
	_flash = maxf(_flash - delta * 3.0, 0.0)
	_slip = maxf(_slip - delta * 0.8, 0.0)
	queue_redraw()
	if _is_open:
		return
	if keys.y != 0.0:
		_springs_back = false
		_turn(-keys.y * KEY_TURN * delta)
	elif _springs_back and _wrench_finger == -1:
		_turn(-SPRING_BACK * delta)
	if arrows != Vector2.ZERO:
		_move_pick(tip + arrows * KEY_PICK * delta)
	puzzle.step(pressure, touched_pin(), lift(), delta)
	if puzzle.is_free():
		if pressure >= OPEN_TURN:
			_is_open = true
			Input.vibrate_handheld(60)
			solved.emit()
	else:
		pressure = minf(pressure, 1.0)


func press(finger: int, at: Vector2, on_left: bool) -> void:
	var on_wrench := at.x < DIVIDE if finger == MOUSE else on_left
	if on_wrench and _wrench_finger == -1:
		_wrench_finger = finger
		_springs_back = finger != MOUSE
	elif not on_wrench and _pick_finger == -1:
		_pick_finger = finger
	_last[finger] = at


func drag(finger: int, at: Vector2) -> void:
	if not _last.has(finger):
		return
	var way: Vector2 = at - _last[finger]
	_last[finger] = at
	if finger == _wrench_finger:
		_turn(-way.y / WRENCH_WAY)
	elif finger == MOUSE:
		_move_pick(at)
	elif finger == _pick_finger:
		_move_pick(tip + way * THUMB)


func release(finger: int) -> void:
	_last.erase(finger)
	if finger == _wrench_finger:
		_wrench_finger = -1
	elif finger == _pick_finger:
		_pick_finger = -1
		if finger != MOUSE:
			tip.y = PICK_AREA.end.y # it sinks, but stays under the same pin


func hover(at: Vector2) -> void:
	if at.x >= DIVIDE:
		_move_pick(at)


func wheel(steps: int) -> void:
	_springs_back = false
	_turn(steps * WHEEL_TURN)


func _turn(by: float) -> void:
	if not _is_open:
		pressure = clampf(pressure + by, 0.0, OPEN_TURN if puzzle.is_free() else 1.0)


func _move_pick(to: Vector2) -> void:
	tip = to.clamp(PICK_AREA.position, PICK_AREA.end)


## The middle of a pin, from the left.
func pin_x(pin: int) -> float:
	var count := puzzle.needs.size()
	var between := minf(PIN_ROOM / (count - 1), MOST_BETWEEN)
	return roundf(FIRST_PIN + PIN_ROOM / 2.0 + (pin - (count - 1) / 2.0) * between)


## The pin above the point of the pick, or -1.
func touched_pin() -> int:
	for pin in puzzle.needs.size():
		if absf(tip.x - pin_x(pin)) <= TOUCHES:
			return pin
	return -1


## How far the pick lifts the pin above it.
func lift() -> float:
	var pin := touched_pin()
	return clampf(REST_Y - tip.y, 0.0, puzzle.needs[pin] + LockPuzzle.PAST_LINE) if pin >= 0 else 0.0


func _draw() -> void:
	var shake := Vector2(roundf(sin(_time * 70.0) * maxf(_slip * 3.0 - 1.0, puzzle.strain * 1.5)), 0)
	_draw_front(shake)
	draw_texture(BODY, BODY_AT + shake)
	for pin in puzzle.needs.size():
		_draw_pin(pin, shake)
	var line := Color.WHITE.lerp(YELLOW, 1.0 - _flash) if not puzzle.is_free() else GREEN
	for x in range(int(BODY_AT.x) + 4, int(BODY_AT.x) + BODY.get_width() - 4, 4):
		draw_rect(Rect2(Vector2(x, LINE_Y) + shake, Vector2(2, 1)), Color(line, 0.9))
	_draw_pick(shake)


func _draw_front(shake: Vector2) -> void:
	var middle := FACE_AT + shake
	_draw_centered(FACE, middle)
	# The gauge that the wrench moves along, left of the lock.
	const OUT := 53.0
	draw_arc(middle, OUT, PI - 0.05, PI + FULL_TURN + 0.05, 40, OUTLINE, 7.0)
	if puzzle.is_free():
		draw_arc(middle, OUT, PI, PI + FULL_TURN * OPEN_TURN, 40, GREEN, 4.0)
	else:
		draw_arc(middle, OUT, PI, PI + FULL_TURN, 40, Color("4b5157"), 4.0)
		draw_arc(middle, OUT, PI + FULL_TURN * puzzle.zone_to, PI + FULL_TURN, 30, RED.darkened(0.3), 4.0)
		draw_arc(middle, OUT, PI + FULL_TURN * puzzle.zone_from, PI + FULL_TURN * puzzle.zone_to, 30, YELLOW, 4.0)
	var turned := pressure * FULL_TURN
	# While pins hold the lock, the wrench mostly bends.
	_draw_centered(PLUG, middle, turned if puzzle.is_free() else turned * 0.08)
	draw_set_transform(middle, turned)
	draw_texture(WRENCH, Vector2(-WRENCH.get_width() + 4.0, -WRENCH.get_height() / 2.0))
	draw_set_transform(Vector2.ZERO)


func _draw_pin(pin: int, shake: Vector2) -> void:
	var left := pin_x(pin) - PIN_WIDTH / 2.0 + shake.x
	draw_rect(Rect2(left - 2, SPRING_Y - 3, PIN_WIDTH + 4, REST_Y - SPRING_Y + 4), OUTLINE)
	var touched := pin == touched_pin()
	var raised := roundf(lift()) if touched else 0.0
	var binds := pin == puzzle.binding() and puzzle.is_holding(pressure)
	if binds and touched and raised > 0.0:
		left += roundf(sin(_time * 60.0) * 0.8) # it grates
	var is_set := puzzle.is_set(pin)
	var length := roundf(REST_Y - LINE_Y - puzzle.needs[pin])
	var bottom := REST_Y - raised
	_draw_metal(Rect2(left, bottom - length, PIN_WIDTH, length), Color("c9913f"))
	# Pointed at the bottom, where the pick slides under.
	draw_rect(Rect2(left, bottom - 2, 2, 2), OUTLINE)
	draw_rect(Rect2(left + PIN_WIDTH - 2, bottom - 2, 2, 2), OUTLINE)
	var gap := LINE_Y if is_set else bottom - length
	if is_set and touched:
		gap = minf(gap, bottom - length)
	var steel := Color("7c8388")
	if is_set:
		steel = GREEN.darkened(0.25)
	elif binds and (puzzle.shows or (touched and raised > 0.0)):
		steel = YELLOW
	_draw_metal(Rect2(left, gap - DRIVER, PIN_WIDTH, DRIVER - 1), steel)
	var top := gap - DRIVER - 1
	const COILS := 6
	for i in COILS:
		var y := SPRING_Y + (top - SPRING_Y) * i / COILS
		draw_line(Vector2(left + 1, y + 1), Vector2(left + PIN_WIDTH - 1, y + (top - SPRING_Y) / COILS), Color("a4aaab"), 1.0)



## A round bar, lit from the left.
func _draw_metal(area: Rect2, color: Color) -> void:
	draw_rect(area, color)
	draw_rect(Rect2(area.position, Vector2(3, area.size.y)), color.lightened(0.3))
	draw_rect(Rect2(area.position + Vector2(area.size.x - 3, 0), Vector2(3, area.size.y)), color.darkened(0.35))
	draw_rect(Rect2(area.position, Vector2(area.size.x, 1)), color.lightened(0.45))


func _draw_pick(shake: Vector2) -> void:
	var pin := touched_pin()
	# It cannot go further up than the pin above it.
	var point := Vector2(tip.x, maxf(tip.y, REST_Y - lift() if pin >= 0 else REST_Y - LockPuzzle.LIFT.y)).round() + shake
	var bend := Vector2(point.x - 7, minf(point.y + 12, 160))
	var steel := Color("a4aaab").lerp(RED, puzzle.strain)
	var shape := PackedVector2Array([Vector2(BODY_AT.x - 14, 164), bend, point + Vector2(0, 2)])
	draw_polyline(shape, OUTLINE, 6.0)
	draw_polyline(shape, steel, 3.0)
	draw_rect(Rect2(point - Vector2(2, 0), Vector2(4, 3)), PALE)
