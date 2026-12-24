class_name Cockpit
extends Node3D
## The inside of a car, for whoever is seen through the eyes of its driver: a dashboard,
## a steering wheel that turns, seats and the tops of the doors. The windows and the
## roof are those of the car's own model, whose glass goes clear (car.gdshader).
##
## Made here instead of by make_cars.gd, because only one is ever shown at a time.

const SHADER := preload("res://vehicles/cockpit.gdshader")
## The part of each kind with the windows, as _cabin() in make_cars.gd has it: the [height,
## half width, front z, back z] of its foot and of its roof.
const CABINS := {
	"Sedan": [[1.1, 1.06, -1.2, 2.1], [1.8, 0.84, -0.3, 1.3]],
	"Pickup": [[1.36, 1.16, -1.45, 0.78], [2.25, 0.98, -0.6, 0.62]],
	"SUV": [[1.3, 1.13, -1.45, 2.96], [2.15, 0.95, -0.6, 2.62]],
	"Minivan": [[1.24, 1.14, -2.05, 3.16], [2.12, 0.94, -0.65, 2.9]],
	"SportsCar": [[0.98, 0.98, -0.85, 1.95], [1.5, 0.74, 0.05, 0.95]],
}
## The driver's eyes: how far left of the middle, how far behind the front of the roof, and
## how far up the windows, from 0 to 1.
const EYES_LEFT := 0.42
const EYES_BEHIND := 0.42
const EYES_UP := 0.56
## The middle of the steering wheel, seen from the eyes, and how it leans.
const WHEEL_AT := Vector3(0.0, -0.33, -0.62)
const WHEEL_RADIUS := 0.2
const WHEEL_LEAN := 0.42
## How many times further the steering wheel turns than the front wheels.
const WHEEL_TURNS := 3.2
const WHEEL_SIDES := 10

const DASH := Color("545b63")
const DASH_TOP := Color("3d434a")
const DIAL := Color("e0d9bd")
const NEEDLE := Color("a32622")
const SEAT := Color("7d6a58")
const DOOR := Color("626a72")
const RIM := Color("2c3035")

var _wheel := Node3D.new()
var _arms: SeatedArms
var _tool := SurfaceTool.new()


## `driver` is the model of whoever drives, whose arms are shown.
func _init(kind: String, driver: PlayerModel) -> void:
	name = "Cockpit"
	var foot: Array = CABINS[kind][0]
	var eyes := eyes_of(kind)
	var low: float = foot[0] + 0.05 # just over the top of the bodywork below the windows
	var half: float = foot[1] - 0.05
	var front: float = foot[2] + 0.08
	var near := eyes.z + WHEEL_AT.z - 0.02 # the edge of the dashboard
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# From the windshield to its edge, and down from there.
	_block(Vector3(-half, low - 0.02, front), Vector3(half, low + 0.03, near), DASH_TOP, 0.0)
	_block(Vector3(-half, low - 0.02, near), Vector3(half, low + 0.025, near + 0.05), DASH, 0.03)
	# A hood over the dials.
	var dials := Vector3(eyes.x, low + 0.03, near - 0.02)
	_block(dials + Vector3(-0.2, 0, -0.16), dials + Vector3(0.2, 0.085, 0.0), DASH_TOP, 0.04)
	for side: float in [-1.0, 1.0]:
		_block(dials + Vector3(side * 0.09 - 0.055, 0.012, 0.0), dials + Vector3(side * 0.09 + 0.055, 0.066, 0.004), DIAL, 0.012)
		_block(dials + Vector3(side * 0.09 - 0.006, 0.016, 0.004), dials + Vector3(side * 0.09 + 0.006, 0.05, 0.007), NEEDLE, 0.0)
	# What is below the windows, all the way back.
	_block(Vector3(-half, low - 0.02, near + 0.05), Vector3(half, low, foot[3] - 0.08), RIM, 0.0)
	for side: float in [-1.0, 1.0]:
		_block(Vector3(side * half - 0.07, low, near + 0.05), Vector3(side * half + 0.03, low + 0.035, foot[3] - 0.12), DOOR, 0.02)
	# The backs of the seats, one for the passenger and one behind the eyes.
	for x: float in [-EYES_LEFT, EYES_LEFT]:
		var back := Vector3(x, low, eyes.z + 0.3)
		_block(back + Vector3(-0.25, 0, 0), back + Vector3(0.25, (eyes.y - low) * 0.55, 0.13), SEAT, 0.05)
		_block(back + Vector3(-0.12, (eyes.y - low) * 0.6, 0.02), back + Vector3(0.12, (eyes.y - low) * 1.05, 0.11), SEAT, 0.03)
	add_child(_finish())

	_wheel.position = eyes + WHEEL_AT
	_wheel.position.y = maxf(_wheel.position.y, low + 0.03) # not hidden in a low car
	_wheel.rotation.x = -WHEEL_LEAN
	add_child(_wheel)
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in WHEEL_SIDES:
		_ring_part(TAU * i / WHEEL_SIDES, TAU * (i + 1) / WHEEL_SIDES)
	_block(Vector3(-WHEEL_RADIUS, -0.022, -0.012), Vector3(WHEEL_RADIUS, 0.022, 0.008), RIM.lightened(0.06), 0.0)
	_block(Vector3(-0.02, -WHEEL_RADIUS, -0.012), Vector3(0.02, 0.0, 0.008), RIM.lightened(0.06), 0.0)
	_block(Vector3(-0.06, -0.05, -0.02), Vector3(0.06, 0.05, 0.024), DASH, 0.015)
	_wheel.add_child(_finish())
	_arms = SeatedArms.new(driver, eyes)
	add_child(_arms)
	steer(0.0)


## Where the driver's eyes are, from the middle of the car.
static func eyes_of(kind: String) -> Vector3:
	var foot: Array = CABINS[kind][0]
	var roof: Array = CABINS[kind][1]
	return Vector3(-EYES_LEFT, lerpf(foot[0], roof[0], EYES_UP), roof[2] + EYES_BEHIND)


## Turns the steering wheel with the front wheels, which point this far to the left, in
## radians.
func steer(wheels: float) -> void:
	var leans := Basis(Vector3.RIGHT, -WHEEL_LEAN)
	_wheel.basis = leans * Basis(Vector3.BACK, wheels * WHEEL_TURNS)
	_arms.hold(Transform3D(leans, _wheel.position), wheels * WHEEL_TURNS, WHEEL_RADIUS)


## A block whose top is narrower than its foot by `slant` on every side.
func _block(from: Vector3, to: Vector3, color: Color, slant: float) -> void:
	var foot := [Vector3(from.x, from.y, from.z), Vector3(to.x, from.y, from.z), Vector3(to.x, from.y, to.z), Vector3(from.x, from.y, to.z)]
	var top := []
	for corner: Vector3 in foot:
		var in_x := slant if corner.x == from.x else -slant
		var in_z := slant if corner.z == from.z else -slant
		top.append(Vector3(corner.x + in_x, to.y, corner.z + (in_z if to.z - from.z > slant * 3.0 else 0.0)))
	_quad(top[3], top[2], top[1], top[0], color)
	for i in 4:
		var next := (i + 1) % 4
		_quad(foot[next], foot[i], top[i], top[next], color)


## One straight piece of the rim of the steering wheel, four sided.
func _ring_part(from: float, to: float) -> void:
	var ends := []
	for angle: float in [from, to]:
		var out := Vector3(cos(angle), sin(angle), 0.0)
		ends.append([out * (WHEEL_RADIUS + 0.017), out * WHEEL_RADIUS + Vector3(0, 0, 0.017), out * (WHEEL_RADIUS - 0.017), out * WHEEL_RADIUS - Vector3(0, 0, 0.017)])
	for i in 4:
		var next := (i + 1) % 4
		_quad(ends[0][i], ends[1][i], ends[1][next], ends[0][next], RIM)


## Its corners go round against the clock, seen from the front.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tool.set_color(color)
	_tool.set_normal((b - a).cross(c - a).normalized())
	for corner: Vector3 in [a, c, b, a, d, c]: # Godot's faces go with the clock
		_tool.add_vertex(corner)


func _finish() -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = _tool.commit()
	var material := ShaderMaterial.new()
	material.shader = SHADER
	made.material_override = material
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made
