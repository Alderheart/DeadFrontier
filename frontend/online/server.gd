extends Node
## The main scene of the server build. Runs the game the backend asked for.

var server := GameServer.new()


func _ready() -> void:
	Engine.physics_ticks_per_second = GameServer.STEPS_PER_SECOND
	# Without a screen nothing else holds it back, and it would use a whole processor.
	Engine.max_fps = GameServer.STEPS_PER_SECOND
	add_child(server)
	if not server.listen():
		push_error("No free port")
		get_tree().quit(1)
		return
	print("%s %d" % [GameServer.READY_LINE, server.port])
	if not await server.load_game(OS.get_environment(GameServer.GAME_VARIABLE)):
		push_error("There is no such game")
		get_tree().quit(1)


func _process(_delta: float) -> void:
	if server.is_abandoned():
		get_tree().quit()
