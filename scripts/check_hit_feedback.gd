extends SceneTree
# Focused fixtures for the shipped interaction entry points, not a route speedrun.
const Game = preload("res://world.tscn")
const Land = preload("res://landscape.gd")
const Contract = preload("res://contract_ritual.gd")
const CAPTION := "初遇灵犀 · 必成（按 E 应印）"

var game: Node3D
var checks := 0
var failures := 0
var render_samples_only := false

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame

func expect(ok: bool, text: String) -> void:
	checks += 1
	failures += int(not ok)
	print(("PASS " if ok else "FAIL ")+text)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	game._input(event)

func click(action: StringName) -> bool:
	var button: Button = game.pages.actions.get(action)
	if not is_instance_valid(button) or button.disabled:
		return false
	button.pressed.emit()
	return true

func set_vitals(wound: float, food: float) -> void:
	game.hp = 72.0
	game.life.wound = wound
	game.life.satiety = food
	game.life.energy = 20.0

func run() -> void:
	# Optionally skip heavy world drawing between the two real GL readbacks.
	render_samples_only = "--gl-samples-only" in OS.get_cmdline_user_args()
	if render_samples_only:
		root.disable_3d = true
	if FileAccess.file_exists("user://journey-valley-slice.json") or FileAccess.file_exists("user://journey-world-v08.json"):
		push_error("Run with an isolated user directory.")
		quit(2)
		return
	var profile := FileAccess.open("user://journey-valley-slice.json",FileAccess.WRITE)
	profile.store_string(JSON.stringify({"version":1,"position":[0,19],"party":{},"active":-1,
		"seen":[],"claimed":[],"seals":[0],"tokens":6,"checkpoint":0,"hp":72}))
	profile.close()
	game = Game.instantiate()
	root.add_child(game)
	await frames(8)
	expect(click(&"continue"),"enter from title Continue")
	await frames(12)
	expect(not game.paused,"production world resumes")
	for wild in game.beasts:
		wild.position = Land.ground(43,-44-wild.id)
		wild.home = wild.position
	set_vitals(74.99,100.0)
	var reset_id: int = game.combat_hit_serial
	await frames(3)
	expect(is_equal_approx(game.hp,72.0) and not game.hud.wound_edge.visible,"wound 74.99 has no drain or vignette")
	set_vitals(75.0,100.0)
	await frames(4)
	expect(game.hp < 72.0 and game.hp > 71.95 and game.hud.wound_edge.visible,"wound 75 drains at original rate and pulses the edge")
	expect(game.combat_hit_serial == reset_id and game.knock == Vector3.ZERO and game.invuln == 0.0 and game.combat_hit_pose_left == 0.0,
		"status drain produces no hit token, kick, immunity or hurt pose")
	expect(game.hud.wound_edge.mouse_filter == Control.MOUSE_FILTER_IGNORE,"vignette never intercepts input")
	if DisplayServer.get_name() != "headless":
		root.disable_3d = false
		await RenderingServer.frame_post_draw
		var pixels := game.get_viewport().get_texture().get_image()
		expect(not pixels.is_empty(),"GL renders wound overlay with real viewport pixels")
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--evidence="):
				pixels.save_png(arg.trim_prefix("--evidence=")+"/wound-edge.png")
		root.disable_3d = render_samples_only
	game.life.inventory[2] = 3
	game.open_page(&"craft")
	click(&"recipe_dressing")
	expect(click(&"station_make_dressing"),"start actual field dressing button while wounded")
	await frames(6)
	expect(not game.habitat.task.is_empty() and game.hp < 72.0,"field dressing remains active during status ticks")
	await frames(63)
	expect(game.habitat.task.is_empty() and is_equal_approx(game.life.wound,30.0) and game.life.inventory[2] < 3,
		"dressing consumes herbs once and reduces wounds to 30")
	for station in game.habitat.stations:
		if station.kind == "bed" and station.region == 0:
			var bed: Vector3 = station.node.global_position
			game.player.position = Land.grounded(bed+Vector3.BACK*1.10)
			break
	set_vitals(75.0,100.0)
	await frames(22)
	key(KEY_E)
	expect(game.pages.current == &"site_bed","E opens actual camp bedding")
	expect(click(&"station_sleep"),"start actual camp sleep button while wounded")
	await frames(72)
	expect(game.habitat.task.is_empty() and is_equal_approx(game.life.wound,43.0) and game.life.energy > 90.0,
		"camp sleep completes despite status drain and reduces wounds to 43")
	game.player.position = Land.ground(-11.0,-9.5)
	var fox: Node3D
	for wild in game.beasts:
		if wild.id == 0:
			fox = wild
			break
	expect(is_instance_valid(fox),"fixture picks the ordinary first fox")
	if not is_instance_valid(fox):
		quit(1)
		return
	fox.position = Land.grounded(game.player.position+Vector3.FORWARD*2.8)
	fox.home = fox.position
	fox.hp = 28.0
	fox.recovery = 2.2
	game.target = fox
	game.update_camera(0.0,true)
	var seals: int = game.tokens
	set_vitals(75.0,100.0)
	key(KEY_E)
	expect(game.contract != null and game.contract.active(),"E opens bond ritual while already severely wounded")
	if game.contract == null or not game.contract.active():
		quit(1)
		return
	expect(is_equal_approx(Contract.ANSWER_TO-Contract.ANSWER_FROM,0.8),"original 0.80s answer interval unchanged")
	await frames(18)
	key(KEY_E)
	expect(game.contract.active() and not game.contract.answered,"early E still rejected")
	await frames(26)
	expect(game.contract.active() and game.contract.hint_caption == CAPTION,"guaranteed first fox shows exact in-window copy")
	if DisplayServer.get_name() != "headless":
		expect(game.hud.prompt_caption.text == CAPTION and game.hud.prompt_key.text == "","GL uses the in-world copy without duplicate E keycap")
		root.disable_3d = false
		await RenderingServer.frame_post_draw
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--evidence="):
				game.get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--evidence=")+"/first-fox.png")
		root.disable_3d = render_samples_only
	game.hp = 70.0
	game.take_hit(7.0,Vector3.FORWARD,0,950,"regression")
	expect(game.combat_hit_serial == reset_id+1 and game.knock.length() > 0.0 and game.combat_hit_pose_left > 0.0,
		"real hit gives token, knock and official-rig pose")
	game.hp = 72.0 # Even immediate recovery must not conceal an actual hit.
	await frames(3)
	expect(not game.contract.active() and game.tokens == seals,"real hit interrupts ritual without spending a seal, even after healing")
	game.knock = Vector3.ZERO
	game.velocity = Vector3.ZERO
	fox.position = Land.grounded(game.player.position+Vector3.FORWARD*2.8)
	fox.home = fox.position
	fox.wild_engaged = false
	fox.move_age = -1.0
	fox.windup = 0.0
	fox.hp = 28.0
	fox.recovery = 2.2
	game.target = fox
	set_vitals(75.0,0.0)
	key(KEY_E)
	await frames(44)
	expect(game.contract.active() and game.hp < 72.0 and game.combat_hit_serial == reset_id+1,"hunger and wound damage do not break another ritual")
	key(KEY_E)
	expect(game.contract.answered,"in-window E still accepted")
	await frames(59)
	expect(not game.contract.active() and game.party.has(0) and game.tokens == seals-1,"first fox resolves once despite status damage")
	game.player.position = Land.ground(0,19)
	game.life.inventory[2] = 3
	game.life.satiety = 100.0
	await frames(10)
	game.open_page(&"craft")
	click(&"recipe_dressing")
	expect(click(&"station_make_dressing"),"start second field dressing for hit control")
	game.take_hit(3.0,Vector3.ZERO,0,950,"regression")
	await frames(3)
	expect(game.habitat.task.is_empty() and game.life.inventory[2] == 3,"combat hit still cancels dressing without consuming herbs")
	game.hp = 0.005
	game.life.wound = 75.0
	await frames(4)
	expect(game.pages.current == &"failure","lethal status drain still opens standard failure page")
	print("HIT FEEDBACK count=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)
