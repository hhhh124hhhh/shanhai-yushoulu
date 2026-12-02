extends SceneTree

const WORLD := "res://world.tscn"
const Land = preload("res://landscape.gd")
var game: Node3D
var out := ""
var clip := false
var verify_layout := false
var failed := false
var preview_mode := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			out = arg.trim_prefix("--output=")
		if arg.begins_with("--presentation="):
			preview_mode = arg.trim_prefix("--presentation=")
	if out.is_empty():
		quit(2)
		return
	clip = "--clip" in OS.get_cmdline_user_args()
	verify_layout = "--check-layout" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file(WORLD)
	await scene_changed
	game = current_scene
	if preview_mode == "fullscreen":
		game.change_fullscreen(true)
	await settle(30)
	await shot("01-title")
	await activate(&"tutorial",true)
	await settle(48)
	game.life.minute = 480.0
	game.life.update_world(game)
	game.habitat.update_focus()
	await shot("02-tutorial")
	if clip:
		await press(KEY_W,27)
		await settle(23)
	await press(KEY_I)
	await shot("03-inventory")
	await activate(&"equipment")
	await shot("04-equipment")
	await activate(&"craft")
	await shot("05-crafting")
	await activate(&"construction")
	await shot("06-construction")
	await activate(&"roster")
	await shot("07-companions")
	game.open_page(&"trail")
	await shot("08-journal")
	if not clip:
		game.open_page(&"workshop")
		await shot("09-workshop")
		game.open_page(&"site_bench")
		await shot("10-workbench")
		game.open_page(&"site_bed")
		await shot("11-rest")
		game.open_page(&"site_fire")
		await shot("12-fire")
	game.open_page(&"pause")
	await shot("13-pause")
	if not clip:
		game.open_page(&"settings")
		await shot("14-settings")
		game.seals = {0:true,1:true,2:true,3:true,4:true,5:true,6:true}
		game.open_page(&"complete")
		await shot("15-complete-preview")
	game.open_page(&"title")
	await activate(&"practice",true)
	await settle(35)
	await shot("16-battle")
	if clip:
		await press(KEY_W,40)
		await press(KEY_J,4)
		await settle(55)
	if preview_mode == "fullscreen" and root.mode != Window.MODE_FULLSCREEN:
		failed = true
	print("UI WITNESS viewport=",root.get_visible_rect().size," mode=",root.mode," layout_passed=",not failed)
	quit(1 if failed else 0)

func settle(count: int) -> void:
	for i in count:
		await process_frame

func press(code: Key, count := 2) -> void:
	send_key(code,true)
	await settle(count)
	send_key(code,false)
	await settle(10)

func send_key(code: Key, down: bool) -> void:
	var input := InputEventKey.new()
	input.keycode = code
	input.physical_keycode = code
	input.pressed = down
	Input.parse_input_event(input)

func activate(id: StringName, reload_scene := false) -> void:
	for i in 420:
		if not game.preparing_camera:
			break
		await process_frame
	var action: Button = game.pages.actions.get(id)
	if not is_instance_valid(action):
		push_error("Missing interaction "+str(id))
		failed = true
		return
	action.grab_focus()
	await settle(3)
	var previous := game.get_instance_id()
	await press(KEY_ENTER)
	if reload_scene:
		for i in 420:
			if is_instance_valid(current_scene) and current_scene.get_instance_id() != previous:
				game = current_scene
				return
			await process_frame
		push_error("Interaction did not load a scene: "+str(id))
		quit(2)
		return
	await settle(6)

func shot(name: String) -> void:
	await settle(52 if clip else 16)
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(out+"/"+name+".png")
	if result != OK:
		failed = true
	if verify_layout and game.paused:
		var bounds := root.get_visible_rect()
		var outer: Rect2 = game.pages.panel.get_global_rect()
		if not bounds.grow(1.0).encloses(outer):
			failed = true
			push_error("%s menu extends beyond %s: %s" % [name,str(bounds),str(outer)])
		for button in game.pages.buttons:
			if button.get_global_rect().end.x > outer.end.x+1.0:
				failed = true
				push_error("%s clipped action %s" % [name,button.text])
	print("UI SHOT ",name," state=",game.pages.current," result=",result)
