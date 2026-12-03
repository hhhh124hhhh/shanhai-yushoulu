extends SceneTree

const World = preload("res://world.tscn")
const Land = preload("res://landscape.gd")

func _initialize() -> void:
	call_deferred("record")

func record() -> void:
	var game := World.instantiate()
	root.add_child(game)
	game.resume_play()
	var center := Land.ground(-4.0,-3.0)
	game.player.position = center
	game.yaw = 0.0
	var anchors := {0:Vector3(-3.8,0,-2.8),2:Vector3(4.4,0,-2.4),4:Vector3(0,0,4.7)}
	for actor in game.beasts:
		if not anchors.has(actor.kind):
			continue
		actor.position = Land.grounded(center+anchors[actor.kind])
		actor.home = actor.position
		anchors.erase(actor.kind)
	if not anchors.is_empty():
		push_error("The encounter is missing authored beasts.")
		quit(1)
		return
	game.update_camera(0.0,true)
	await create_timer(1.25).timeout
	await hold(KEY_RIGHT,1.25)
	await hold(KEY_LEFT,2.50)
	await hold(KEY_RIGHT,1.25)
	await hold(KEY_S,0.70)
	await hold(KEY_SPACE,0.82)
	await create_timer(1.0).timeout
	game.framing.report()
	print("MULTI ENCOUNTER hp=",game.hp," eye_inside=",game.framing.solid_eye_frames,
		" below_ground=",game.framing.below_ground_frames)
	quit(0 if game.framing.solid_eye_frames == 0 and game.framing.below_ground_frames == 0 else 1)

func hold(code: Key, seconds: float) -> void:
	var input := InputEventKey.new()
	input.physical_keycode = code
	input.pressed = true
	Input.parse_input_event(input)
	await create_timer(seconds).timeout
	var released := InputEventKey.new()
	released.physical_keycode = code
	Input.parse_input_event(released)
