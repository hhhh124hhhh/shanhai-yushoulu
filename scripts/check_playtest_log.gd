extends SceneTree

const SAVE := "user://journey-valley-slice.json"
var game: Node

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if FileAccess.file_exists(SAVE):
		fail("Requires an isolated profile")
		return
	var fixture := FileAccess.open(SAVE,FileAccess.WRITE)
	if fixture == null:
		fail("Could not stage journey fixture")
		return
	fixture.store_string(JSON.stringify({"version":1,"position":[-4.1,-94.4],"party":{"0":{"level":1,"xp":0,"bond":1}},
		"seen":[0],"claimed":[],"seals":[0,1,2],"active":-1,"fruit":4,"tokens":6,"hp":45.0,"checkpoint":2,"victory":false}))
	fixture.close()
	if change_scene_to_file("res://world.tscn") != OK:
		fail("Could not enter journey scene")
		return
	await scene_changed
	game = current_scene
	if not await press_button("继续"):
		return
	await key(KEY_J)
	await key(KEY_S,8)
	await key(KEY_SPACE)
	for i in range(30):
		for n in range(45):
			await physics_frame
		if game.pages.current == &"failure":
			break
		var boss: Node = game.combat.guardian.guardian_body
		if is_instance_valid(boss) and boss.position.distance_to(game.player.position) > 5.1:
			var offset: Vector3 = boss.position-game.player.position
			var movement := (KEY_D if offset.x > 0 else KEY_A) if absf(offset.x) > absf(offset.z) else (KEY_S if offset.z > 0 else KEY_W)
			await key(movement,10)
	if game.pages.current != &"failure" or game.hp != 0.0:
		fail("The guardian must actually defeat the player (HP %.2f)" % game.hp)
		return
	print("PLAYTEST DEATH ",game.player.position," attack=",game.combat.guardian.attack," hp=",game.hp)
	if not await press_button("重试"):
		return
	if game.hp != 100.0 or game.paused:
		fail("Retry did not return control and refill the traveler")
		return
	await key(KEY_Q)
	await key(KEY_T)
	await key(KEY_E)
	await key(KEY_R)
	for n in range(420):
		await physics_frame
	await key(KEY_F5)
	# The fixture is staged in the legacy file so Continue exercises the migration fallback,
	# but V0.7 writes its own file, so the receipt has to be read from the path the game chose.
	var save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(game.save_path()))
	if save.hp != 100.0 or int(save.active) != 0 or int(save.party["0"].level) != 2:
		fail("Player-input retry, fox selection, growth and saving did not persist")
		return
	print("PLAYTEST RETRY ",save.position," hp=",save.hp," checkpoint=",save.checkpoint," fruit=",save.fruit," fox=",save.active," level=",save.party["0"].level)
	await key(KEY_ESCAPE)
	if not await press_button("返回标题"):
		return
	if current_scene == null or (is_instance_valid(game) and current_scene == game):
		await scene_changed
	game = current_scene
	if not await press_button("继续"):
		return
	if game.hp != 100.0 or game.active != 0 or int(game.party[0].level) != 2:
		fail("Continue did not load the verified save")
		return
	print("PLAYER TELEMETRY INPUT PASS")
	quit(0)

func press_button(label: String) -> bool:
	for i in range(6):
		await physics_frame
	for node in game.pages.find_children("*","Button",true,false):
		var button := node as Button
		if button.is_visible_in_tree() and not button.disabled and button.text.contains(label):
			button.grab_focus()
			await key(KEY_ENTER)
			return true
	fail("Could not find visible button: %s (%s)" % [label,game.pages.current])
	return false

func key(value: Key, ticks := 2) -> void:
	send_key(value,true)
	for i in range(ticks):
		await physics_frame
	send_key(value,false)
	await physics_frame

func send_key(value: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = value
	event.physical_keycode = value
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func fail(message: String) -> void:
	push_error(message)
	quit(1)
