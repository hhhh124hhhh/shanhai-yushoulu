extends SceneTree

# Cloud/Linux: XDG_DATA_HOME="$(mktemp -d)/shanhai-jianhu-pilot" godot --headless --fixed-fps 60 --path . --script res://scripts/check_jianhu_pilot.gd
# Desktop GL: omit --headless and append -- --proof=/absolute/existing/output/directory
# Fixture starts just north of the south lake, with Fox and Turtle already bonded.
# Both routes use the shipped terrain, collisions, live wild beasts and input handlers.
const L = preload("res://landscape.gd")
const T = preload("res://valley_topography.gd")
const SAVE := "user://journey-world-v08.json"
var game: Node
var capture_only_frames := false
var passed := 0
var failed := 0
var proof_dir := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var profile := OS.get_environment("XDG_DATA_HOME").simplify_path()
	if not profile.ends_with("/shanhai-jianhu-pilot") or not OS.get_user_data_dir().begins_with(profile+"/") or FileAccess.file_exists(SAVE):
		push_error("Run with a fresh XDG_DATA_HOME=$(mktemp -d)/shanhai-jianhu-pilot")
		quit(2)
		return
	capture_only_frames = OS.get_cmdline_user_args().has("--proof-fast")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="):
			proof_dir = arg.trim_prefix("--proof=")
	if not proof_dir.is_empty() and (DisplayServer.get_name() == "headless" or not DirAccess.dir_exists_absolute(proof_dir)):
		push_error("--proof requires a non-headless renderer and existing directory")
		quit(2)
		return
	await fixture(Vector2(-31.4,-173.65),0,false)
	await run_lake()
	if not OS.get_cmdline_user_args().has("--movement-only"):
		await check_legacy_and_north()
	print("JIANHU PILOT ",passed," passed / ",failed," failed")
	quit(0 if failed == 0 else 1)

func fixture(xz: Vector2, active: int, old_attuned: bool) -> void:
	var d := {"version":1,"life":{"gear":{"staff":true}},"position":[xz.x,xz.y],
		"party":{"0":{"level":1,"xp":0,"bond":1},"4":{"level":6,"xp":1,"bond":9}},
		"seen":[0,4],"claimed":[8],"seals":[0,1,2,3,4,5],"active":active,"fruit":9,
		"tokens":12,"hp":73.0,"checkpoint":5,"victory":false,
		"expedition":{"entered":[4,5],"opened_thorn":false,"lake_attuned":old_attuned}}
	var file := FileAccess.open(SAVE,FileAccess.WRITE)
	file.store_string(JSON.stringify(d))
	file.close()
	print("FIXTURE ",xz,"; active=",active,"; pre-pilot v1 lake_attuned=",old_attuned,"; no pilot fields")
	await resume_world()

func resume_world() -> void:
	if capture_only_frames and not proof_dir.is_empty():
		RenderingServer.set_render_loop_enabled(true)
	if current_scene == null:
		change_scene_to_file("res://world.tscn")
	else:
		reload_current_scene()
	await scene_changed
	await ticks(4)
	game = current_scene
	var button: Button = game.pages.actions[&"continue"]
	button.grab_focus()
	await key(KEY_ENTER)
	while game.preparing_camera:
		await process_frame
	await ticks(5)
	check(not game.paused and game.has_saved and game.habitat != null,"title Continue opens full journey")
	if capture_only_frames and not proof_dir.is_empty():
		RenderingServer.set_render_loop_enabled(false)

func run_lake() -> void:
	check(not game.mounted and game.active == 0 and not game.expedition.lake_attuned,"north shore starts on foot with wrong beast")
	await shot("01-north-shore")
	await move_until(KEY_W,func() -> bool: return "渡湖" in game.hud.terrain_hint.text,210)
	await ticks(9)
	check(T.can_stand(game.player.position,L) and lake_depth() < T.WADE_LIMIT+0.001 and "鉴渊旋龟" in hint_text(),"walking meets safe water edge and HUD names turtle")
	check(game.hud.terrain_hint.is_visible_in_tree() and "渡湖" not in game.hud.toast.text,"deep-water hint is on the lower card, not the receipt")
	check(game.hud.toast_panel.is_visible_in_tree() and "图鉴发现" in game.hud.toast.text
		and game.hud.target_panel.is_visible_in_tree()
		and game.hud.toast_panel.get_global_rect().end.y < game.hud.target_panel.get_global_rect().position.y,
		"simultaneous discovery and water restriction occupy separate upper and lower cards")
	await shot("02-water-block")
	var before: Vector3 = game.player.position
	await key(KEY_F)
	check(not game.expedition.lake_attuned and game.player.position.distance_to(before) < 0.55,"wrong partner F at shore does not attune or bypass blocked edge")
	# A second seed separates the footwear control from the ridden control;
	# no positioning shortcuts are used after this second Continue.
	await fixture(Vector2(-31.4,-173.65),0,false)
	await key(KEY_R)
	await ticks(70)
	if not check(game.mounted and game.active == 0,"R boards Fox on dry shore using normal input"):
		return
	await approach(Vector3(-31.8,0,-174.5),0.85,65)
	await move_until(KEY_W,func() -> bool: return "渡湖" in hint_text(),145)
	await ticks(8)
	check(game.mounted and T.can_stand(game.companion.position,L) and not game.expedition.lake_attuned and "渡湖" in hint_text(),"Fox mount reaches the same deep-water restriction")
	await move_until(KEY_S,func() -> bool: return game.player.position.z > -173.6,150)
	await key(KEY_Q)
	await ticks(45)
	check(not game.boarding() and not game.mounted and game.active == 4,"Q dismounts/switches to Turtle on standable shore")
	await key(KEY_R)
	await ticks(72)
	if not check(game.mounted and game.active == 4,"R boards Turtle on shore"):
		return
	var deep: Vector3 = T.RESONANCE
	await approach(Vector3(-31.25,0,deep.z+0.65),1.15,110)
	if not check(lake_depth() > T.WADE_LIMIT and gap(deep) < 3.8,"actual W ride reaches the deep central interaction ring"):
		return
	await key(KEY_R)
	check(game.mounted and not game.boarding() and "无法下鞍" in game.hud.toast.text,"mid-lake R is rejected and explains safe shore")
	await key(KEY_Q)
	check(game.mounted and game.active == 4 and not game.boarding(),"mid-lake Q cannot bypass R safety")
	if OS.get_cmdline_user_args().has("--movement-only"):
		await approach(Vector3(-31.4,0,-195.7),1.35,145)
		check(T.can_stand(game.player.position,L),"keyboard baseline reaches the south bank")
		return
	var progress_before: Dictionary = game.party[4].duplicate()
	var fruit_before: int = game.fruit
	await ticks(220)
	check(not game.expedition.lake_attuned and game.fruit == fruit_before and game.party[4] == progress_before,"standing at ring >3s never triggers legacy auto-reward")
	if gap(deep) >= 3.65:
		await approach(Vector3(-31.25,0,deep.z+0.65),1.15,74)
	var action: Dictionary = game.evaluate_f_action()
	check(action.state == &"READY" and action.action_id == &"lake_resonance" and action.hint in hint_text(),"F readiness and lake resonance HUD agree")
	await shot("03-lake-ready")
	var combat_before: float = game.skill_cd
	await key(KEY_F,1)
	check(game.expedition.lake_attuned and game.explore_cd > 0.0 and game.skill_cd <= combat_before,"F, not idle, resonates and starts only exploration cooldown")
	check(game.party[4].bond == progress_before.bond+3 and xp_total(game.party[4])-xp_total(progress_before) == 12 and game.fruit == fruit_before+2,"initial resonance grants +3 bond, +12 XP and +2 fruit once")
	if not proof_dir.is_empty():
		await ticks(12)
	await shot("04-resonance")
	var earned: Dictionary = game.party[4].duplicate()
	await key(KEY_F)
	check(game.skill_cd > 0.0 and game.explore_cd > 0.0,"second F while exploration cools can trigger combat")
	check(game.party[4] == earned and game.fruit == fruit_before+2,"spamming F does not repeat the resonance reward")
	await approach(Vector3(-31.4,0,-195.8),0.8,110)
	if not check(T.can_stand(game.player.position,L) and game.player.position.z < -194.0,"Turtle exits lake to south bank"):
		return
	var reward: Vector3 = game.expedition.BANK_REWARD
	await approach(reward,3.5,40)
	var quartz_before: int = game.habitat.quartz
	await key(KEY_E)
	check(game.mounted and not game.expedition.lake_claimed and game.habitat.quartz == quartz_before,"bank cache requires dismount; E from saddle is denied")
	await key(KEY_R)
	await ticks(49)
	if not check(not game.mounted and not game.boarding() and T.can_stand(game.player.position,L),"south landing permits real R dismount"):
		return
	await approach(reward,3.45,70)
	await ticks(9)
	check("E" in hint_text() and not game.expedition.lake_claimed,"south-bank reward prompt requests E")
	await shot("05-reward-ready")
	await key(KEY_E)
	check(game.expedition.lake_claimed and game.habitat.quartz == quartz_before+2,"E grants +2 rare quartz")
	check(has_baize_clue() and game.seen.has(5),"cache teaches Bai Ze TRACK clue and records a field-note receipt")
	await shot("06-reward-receipt")
	await key(KEY_E)
	check(game.habitat.quartz == quartz_before+2,"repeated E cannot duplicate quartz")
	await key(KEY_F5)
	var saved: Dictionary = disk()
	check(saved.version == 1 and saved.expedition.lake_attuned and saved.expedition.lake_claimed and saved.habitat.quartz == quartz_before+2,"F5 retains both exploration flags and inventory inside schema v1")
	await resume_world()
	check(game.expedition.lake_attuned and game.expedition.lake_claimed and game.habitat.quartz == quartz_before+2,"Continue restores both exploration flags and exact quartz")
	var restored: Dictionary = game.party[4]
	var stored: Dictionary = saved.party["4"]
	check(int(stored.level) == restored.level and int(stored.xp) == restored.xp and int(stored.bond) == restored.bond,"Continue restores exact Turtle growth (%s → %s)" % [stored,restored])
	check(has_baize_clue(),"Continue preserves high-tier Bai Ze evidence and journal receipt")
	var saved_before := disk()
	await key(KEY_E)
	check(game.habitat.quartz == quartz_before+2 and disk().party == saved_before.party,"E after reload cannot duplicate reward")

func check_legacy_and_north() -> void:
	await fixture(Vector2(-28.0,-196.8),4,true)
	check(game.expedition.lake_attuned and not game.expedition.lake_claimed,"legacy lake_attuned=true keeps old completion and still permits new cache")
	var before: Dictionary = game.party[4].duplicate()
	await approach(game.expedition.BANK_REWARD,2.9,70)
	await key(KEY_E)
	check(game.habitat.quartz == 2 and game.expedition.lake_claimed and game.party[4] == before and has_baize_clue(),"legacy player can claim new quartz but no renewed attunement XP")
	await fixture(Vector2(10,-22.2),4,false)
	await key(KEY_R)
	await ticks(65)
	if not check(game.mounted and game.active == 4,"north pond control successfully mounts turtle"):
		return
	var mount_start: Vector3 = game.companion.position
	await key(KEY_W,155)
	var rim: Vector3 = game.companion.position
	await key(KEY_W,65)
	var turtle: Vector3 = game.companion.position
	check(T.depth(turtle,L) <= T.WADE_LIMIT+0.001 and turtle.z > -32 and mount_start.z-rim.z > 3 and turtle.distance_to(rim) < 1.4 and T.depth(Vector3(10,0,-33),L) > T.WADE_LIMIT,"old roadside pond still blocks held W at the turtle's ground body (depth %.3fm; drift %.3fm)" % [T.depth(turtle,L),turtle.distance_to(rim)])

func has_baize_clue() -> bool:
	return (int(game.tactics.evidence.get("5",0)) & game.Field.TRACK) != 0 \
		and game.life.entries.any(func(line: String) -> bool: return "南岸" in line and "白泽" in line)

func xp_total(row: Dictionary) -> int:
	return row.xp + 3 * (row.level-1) * row.level / 2

func hint_text() -> String:
	return game.hud.tip.text + "\n" + game.hud.explore_hint.text + "\n" + game.hud.terrain_hint.text + "\n" + game.hud.toast.text

func lake_depth() -> float:
	return T.jianhu_depth(game.player.position,L)

func gap(at: Vector3) -> float:
	var d: Vector3 = at-game.player.position
	return Vector2(d.x,d.z).length()

func approach(at: Vector3, radius: float, steps: int) -> void:
	for try_i in steps:
		if gap(at) <= radius:
			break
		var local: Vector3 = (at-game.player.position).rotated(Vector3.UP,-game.yaw)
		var x := KEY_D if local.x > 0 else KEY_A
		var z := KEY_S if local.z > 0 else KEY_W
		var keys := [x] if absf(local.x) > absf(local.z) else [z]
		if minf(absf(local.x),absf(local.z))*2.0 > maxf(absf(local.x),absf(local.z)):
			keys = [x,z]
		for k: Key in keys:
			send(k,true)
		await ticks(6)
		for k: Key in keys:
			send(k,false)
		await ticks(2)

func move_until(value: Key, stop: Callable, limit: int) -> void:
	send(value,true)
	for i in limit:
		if stop.call():
			break
		await physics_frame
	send(value,false)
	await ticks(3)

func key(value: Key, count := 2) -> void:
	send(value,true)
	await ticks(count)
	send(value,false)
	await ticks(4)

func send(value: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = value
	e.physical_keycode = value
	e.pressed = down
	Input.parse_input_event(e)

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func shot(label: String) -> void:
	if proof_dir.is_empty():
		return
	RenderingServer.set_render_loop_enabled(true)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := proof_dir.path_join(label+".png")
	check(image != null and not image.is_empty() and image.save_png(path) == OK,"proof "+path)
	if capture_only_frames:
		RenderingServer.set_render_loop_enabled(false)

func disk() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(SAVE))

func check(ok: bool, detail: String) -> bool:
	print(("PASS " if ok else "FAIL ") + detail)
	if ok:
		passed += 1
	else:
		failed += 1
	if is_instance_valid(game):
		print("  AT ",game.player.position," kind=",game.active," mounted=",game.mounted," depth=",lake_depth()," tip=",hint_text().replace("\n"," | "))
	return ok
