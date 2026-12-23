class_name Survivor
extends CharacterBody3D
## Someone zombies go after: the player on a phone, and on the game server a stand-in
## for each player.


func is_alive() -> bool:
	return true


## `part` is a part of the body. Left out, chance picks one.
func take_damage(_amount: float, _part := "") -> void:
	pass


## Knocks them off balance for some seconds, pushed back at first at the speed `push`.
func stagger(_seconds: float, _push: Vector3) -> void:
	pass
