class_name CarDrive
extends RefCounted
## How a car speeds up, brakes and turns, without its place in the world, screen or
## controls. Speeds are in meters a second, and below 0 in reverse.

## For each kind of Vehicle: "top" speed, "pull", how fast it gains speed at first, and
## "heft", how little it slows down when it runs over someone. A sprinting player does 8.6.
const KINDS := {
	"Sedan": { "top": 20.0, "pull": 9.0, "heft": 1.0 },
	"SUV": { "top": 19.0, "pull": 8.5, "heft": 1.35 },
	"Pickup": { "top": 18.5, "pull": 8.5, "heft": 1.5 },
	"Minivan": { "top": 17.0, "pull": 7.0, "heft": 1.25 },
	"SportsCar": { "top": 25.0, "pull": 13.0, "heft": 0.85 },
}
const REVERSE_TOP := 6.0
const BRAKES := 24.0
## Slowing down with no pedal pressed.
const DRAG := 4.0
## Between the front and rear wheels, in meters. It sets how tightly the car turns.
const WHEELBASE := 3.9
## How far the front wheels turn at most, in radians, and how quickly.
const MOST_WHEEL := 0.65
const WHEEL_SPEED := 4.0
## The tires hold this much, in m/s², so a fast car turns less tightly.
const GRIP := 21.0
const STICK_CURVE := 1.5

var top: float
var pull: float
var heft: float
var speed := 0.0
## Where the front wheels point, in radians: above 0 is left.
var wheel := 0.0


func _init(kind: String) -> void:
	top = KINDS[kind].top
	pull = KINDS[kind].pull
	heft = KINDS[kind].heft


## `gas` goes from -1, the brake and then reverse, to 1. `steer` goes from -1, right, to
## 1, left. Returns how far the car turns meanwhile, in radians.
func step(gas: float, steer: float, delta: float) -> float:
	if gas > 0.0:
		if speed < 0.0:
			speed = minf(speed + BRAKES * gas * delta, 0.0)
		else:
			speed += pull * gas * maxf(1.0 - speed / top, 0.0) * 1.6 * delta
	elif gas < 0.0:
		if speed > 0.0:
			speed = maxf(speed + BRAKES * gas * delta, 0.0)
		else:
			speed = maxf(speed + pull * 0.7 * gas * delta, -REVERSE_TOP)
	else:
		speed = move_toward(speed, 0.0, DRAG * delta)
	wheel = move_toward(wheel, clampf(steer, -1.0, 1.0) * most_wheel(), WHEEL_SPEED * delta)
	return speed * tan(wheel) / WHEELBASE * delta


## How far the wheels can turn at this speed.
func most_wheel() -> float:
	return minf(MOST_WHEEL, atan(WHEELBASE * GRIP / maxf(speed * speed, 0.01)))


## The pedals and the wheel for the thumb of someone who sees the road ahead, as [gas,
## steer]. The stick is as on the screen, so up is ahead. The further it is pushed, the
## faster; pulling it down brakes and then goes back, and `brake` does so at once.
func by_stick(stick: Vector2, brake: bool) -> Array[float]:
	# Small pushes to the side turn little, so that a thumb can keep to a lane.
	var steer := -signf(stick.x) * pow(absf(stick.x), STICK_CURVE)
	if brake:
		return [-1.0, steer]
	if stick.y > absf(stick.x) * 0.6:
		return [-stick.length(), steer]
	if stick == Vector2.ZERO:
		return [0.0, 0.0]
	# Slower with a thumb out to the side.
	var wanted := top * stick.length() * lerpf(1.0, 0.45, absf(stick.x))
	return [clampf((wanted - speed) / 1.5, -0.5 if speed > 0.0 else 0.0, 1.0), steer]


## The same for a thumb that points where the car should go, as [gas,
## steer]. `off` is how far that is to the left of the car's nose, in radians, and `push`
## how far the stick is pushed, from 0 to 1: the further, the faster. With `back`, the car
## brakes, and then its tail goes where the thumb points.
func toward(off: float, push: float, back: bool) -> Array[float]:
	if back:
		var tail := wrapf(off - PI, -PI, PI) if push > 0.0 else 0.0
		if speed > 0.5:
			tail = -off if push > 0.0 else 0.0
		return [-1.0, clampf(-tail * 2.0, -1.0, 1.0)]
	if push <= 0.0:
		return [0.0, 0.0]
	# Slower the more it has to turn, or it would swing far out.
	var wanted := top * push * lerpf(1.0, 0.3, clampf((absf(off) - 0.35) / 1.6, 0.0, 1.0))
	return [clampf((wanted - speed) / 1.5, -1.0 if speed > 0.0 else 0.0, 1.0), clampf(off * 2.2, -1.0, 1.0)]
