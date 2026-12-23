class_name ZombiePuppet
extends RefCounted
## Moves a zombie on a phone the way the game server says. It has the body and the
## numbers of any zombie, so that aiming, the minimap and the effects need not care, but
## it decides nothing and nothing hurts it: see Zombie.remote.

const MARKS := ["", "!", "?"]

## What time it is on the server's clock for what is shown.
var clock: Callable
## The number the server knows it by.
var id := 0
var _track := Track.new()
var _shown := -1


func hear(time: float, state: Wire.ZombieState) -> void:
	_track.hear(time, state)


func show_on(zombie: Zombie) -> void:
	if not _track.seek(clock.call()):
		return
	_track.place(zombie)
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
