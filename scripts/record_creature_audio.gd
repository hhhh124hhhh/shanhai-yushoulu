extends SceneTree

const World = preload("res://world.tscn")

func _initialize() -> void:
	call_deferred("record")

func record() -> void:
	var game := World.instantiate()
	root.add_child(game)
	game.resume_play()
	game.yaw = 0.0
	var mixer := root.get_node("GameAudio")
	for player in mixer.beds.values():
		player.stop()
	mixer.call_timer = 60.0
	await create_timer(0.75).timeout
	var listener: Vector3 = game.field_listener.global_position
	for offset: float in [-4.0,4.0,-14.0,-31.0]:
		mixer.rng.seed = 4701
		print("CREATURE VOICE offset=",offset," time=",float(Engine.get_process_frames())/30.0)
		mixer.play_call("beast",listener+Vector3.RIGHT*offset)
		await create_timer(2.25).timeout
	quit(0)
