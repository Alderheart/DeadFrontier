class_name ZombiePuppet
extends RefCounted
## Moves a zombie on a phone the way the game server says. It has the body and the
## numbers of any zombie, so that aiming, the minimap and the effects need not care, but
## it decides nothing and nothing hurts it: see Zombie.remote.
##
## When the server falls silent it lets the zombie go on by itself, as it would without a
## server, and afterwards moves it over to where the server has it.

const MARKS := ["", "!", "?"]

## How quickly it goes from where it went by itself to where the server has it: higher is quicker.
const CORRECTION := 8.0

## What time it is on the server's clock for what is shown, and whether the server is too
## silent to say what this zombie does, so that it should go on by itself. Not the GameLink
## itself, as Godot cannot load two scripts that both need the other first.
var clock: Callable
var is_left_alone: Callable
## The number the server knows it by.
var id := 0
## True while it goes on by itself.
var alone := false
## What is left of its health, as far as this phone knows. Friends hurt it too.
var health := 0.0
## When the server last said something about it, on the server's clock.
var heard_at := 0.0
var _off := Vector3.ZERO
var _track := Track.new()
var _shown := -1


func hear(time: float, state: Wire.ZombieState) -> void:
	heard_at = maxf(heard_at, time)
	_track.hear(time, state)


## Shows what the server said. False when it has said nothing for a while, and the zombie
## has to go on by itself.
func show_on(zombie: Zombie, delta: float) -> bool:
	if not _track.seek(clock.call()):
		return true
	if is_left_alone.call(zombie, _track.current().state, alone):
		if not alone:
			alone = true
			zombie.go_on(health)
		return false
	if alone:
		alone = false
		health = zombie.health
		zombie.health = zombie.max_health
		_off = zombie.global_position - _track.spot
		if _off.length() > Track.JUMP:
			_off = Vector3.ZERO
		_shown = -1
	_off *= exp(-CORRECTION * delta)
	_track.place(zombie)
	zombie.global_position += _off
	zombie.velocity = _track.velocity
	var now: Wire.ZombieState = _track.current()
	zombie.state = now.state
	if now.state == Zombie.State.CHASING:
		zombie.meet()
	zombie.show_mark(MARKS[now.mark], Zombie.HEARD_COLOR if now.mark == 2 else Zombie.SAW_COLOR)
	var doing := now.act | now.count << 4
	# One that has already got up when it comes near never shows it.
	if doing != _shown and (now.act != Zombie.Act.RISE or zombie.rises_with != ""):
		_shown = doing
		zombie.perform(now.act, now.seconds)
	return true
