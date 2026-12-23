class_name Interaction
extends Control
## One thing to do by hand on the InteractionMenu, such as picking a lock. Extend it
## for a new one: draw it in _draw(), move it on in step(), and emit `solved` once.
##
## It is drawn small, SIZE pixels in all, and the menu blows it up, so that what turns
## stays on the same pixels as the rest. Points and distances are in those pixels.
##
## Anything random must come from a seed given to it, so that a server can hand it out.

signal solved

const SIZE := Vector2(320, 190)
## The mouse, among the numbers of fingers.
const MOUSE := -2
const OUTLINE := Color("14161a")
const PALE := Color("ece7d8")
const RED := Color("e0483f")
const YELLOW := Color("f0b93c")
const GREEN := Color("8cd973")

## Whether fingers or a mouse and keyboard are used. The menu keeps it up to date.
var by_touch := false


## What to do next, in a few words.
func hint() -> String:
	return ""


## Moves everything on. `keys` is the way pushed on WASD, and `arrows` on the arrow keys.
func step(_delta: float, _keys: Vector2, _arrows: Vector2) -> void:
	pass


## A finger or the mouse button goes down. `on_left` is the half of the screen it is on.
func press(_finger: int, _at: Vector2, _on_left: bool) -> void:
	pass


## It moves while down.
func drag(_finger: int, _at: Vector2) -> void:
	pass


## It goes up, or the screen loses it.
func release(_finger: int) -> void:
	pass


## The mouse moves with no button down.
func hover(_at: Vector2) -> void:
	pass


## The mouse wheel turns, up when positive.
func wheel(_steps: int) -> void:
	pass


func _draw_centered(art: Texture2D, at: Vector2, turned := 0.0) -> void:
	draw_set_transform(at.round(), turned)
	draw_texture(art, -art.get_size() / 2.0)
	draw_set_transform(Vector2.ZERO)
