extends SceneTree

const L = preload("res://landscape.gd")
const Journey = preload("res://valley_journey.gd")
const SAVE := "user://journey-world-v08.json"

var game: Node
var checks := 0
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if FileAccess.file_exists(SAVE) or DirAccess.dir_exists_absolute(SAVE+".tmp"):
		push_error("A fresh test profile is required.")
		quit(2)
		return
	await test_shrines()
	if not failed:
		await test_stone_and_riding()
	if not failed:
		await test_wild_bond()
	print("PLAYER INPUT CHECKS count=",checks," passed=",not failed)
	quit(1 if failed else 0)

func test_shrines() -> void:
	await load_fixture(L.START, [], -1)
	await walk_near(L.SHRINES[0],4.54,100)
	if not check(game.hud.tip.text.contains("已燃") and game.hud.tip.text.contains("E 补给"),"start torch is lit and offers a real resupply"):
		return
	var initial := disk()
	if not check(initial.hp == 43 and initial.tokens == 2,"depleted supplies loaded through Continue"):
		return
	var blocked := DirAccess.make_dir_absolute(SAVE+".tmp") == OK
	if not check(blocked,"create isolated write-failure condition"):
		return
	await key(KEY_E)
	if not check(game.hud.toast_panel.is_visible_in_tree() and game.hud.toast.text.contains("存档失败") and disk() == initial and game.hp == 100 and game.tokens == 6,
			"E reports failed persistence, preserves old file, and still applies resupply"):
		DirAccess.remove_absolute(SAVE+".tmp")
		return
	DirAccess.remove_absolute(SAVE+".tmp")
	await key(KEY_E)
	var data := disk()
	if not check(data.hp == 100 and data.tokens == 6 and data.checkpoint == 0 and data.position != initial.position and game.hud.toast_panel.is_visible_in_tree() and game.hud.toast.text.contains("续程已保存"),"E retries and persists resupply and new position with a visible receipt"):
		return
	await walk_near(L.SHRINES[0],0.25,60)
	if not check(range_to(L.SHRINES[0]) >= 3.69,"WASD cannot enter first torch base"):
		return
	await restart_from_title(false)
	if not check(game.hp == 100 and game.tokens == 6 and range_to(L.SHRINES[0]) >= 3.69,"Continue restores confirmed supplies at an outside position"):
		return
	for i in [1,2,3]:
		var center: Vector3 = L.SHRINES[i]
		if i == 3:
			await load_fixture(center+Vector3(4.2,0,1.35), [], -1)
			await walk_near(center,4.56,50)
			var locked := disk()
			if not check(game.hud.tip.text.contains("守兽") and not game.hud.tip.text.begins_with("E"),"Ruins gate displays seal condition"):
				return
			await key(KEY_E)
			if not check(disk() == locked and not game.seals.has(3) and game.hud.toast.text.contains("守兽"),"E explains locked gate with no false save"):
				return
		await load_fixture(center+Vector3(0,0,5.5), [], -1, i == 3)
		await walk_near(center,4.58,80)
		if not check(game.hud.tip.text.contains("E 点亮"),"unlit torch prompt at "+L.REGIONS[i]):
			return
		if i == 3:
			await walk_near(center,0.25,55)
			if not check(range_to(center) >= 3.69,"WASD blocked by the Ruins gate base"):
				return
		await key(KEY_E)
		data = disk()
		if not check(data.checkpoint == i and data.hp == 100 and data.tokens == 6 and int(data.fruit) == 7 and data.seals.map(func(value: Variant) -> int: return int(value)).has(i),
				"E lights torch, grants fruit once and saves "+L.REGIONS[i]):
			return
		if i < 3:
			await key(KEY_E)
			if not check(disk().fruit == 7 and game.hud.toast.text.contains("续程已保存"),"repeat E saves without duplicate reward "+L.REGIONS[i]):
				return
			await walk_near(center,0.25,55)
			if not check(range_to(center) >= 3.69,"WASD blocked by base "+L.REGIONS[i]):
				return
		else:
			if not check(game.pages.current == &"complete","completion opens after successful gate save"):
				return
	await load_fixture(L.SHRINES[0], [], -1)
	check(range_to(L.SHRINES[0]) >= 3.84,"legacy position inside pedestal migrates outside on Continue")

func test_stone_and_riding() -> void:
	var center := Journey.STONE_GATE
	await load_fixture(center+Vector3(0,0,3.7), [0,2], 2)
	if not check(game.hud.target.text == "封铃石隙" and not game.hud.tip.text.begins_with("F"),"stone has contextual requirement while walking"):
		return
	await key(KEY_F)
	if not check(not game.journey.opened_stone and game.hud.toast.text.contains("乘裂碑狰"),"F provides wrong-state feedback"):
		return
	await walk_near(center,0.15,45)
	if not check(game.player.position.z-center.z >= 1.18,"stone blocks physical movement from front"):
		return
	await key(KEY_S,66)
	await key(KEY_Q)
	if not check(game.active == 0 and game.hud.toast.text.contains("出战"),"Q swaps the active partner"):
		return
	await key(KEY_Q)
	# The V0.7 context HUD folds the ride hint into "F1 状态" until revealed.
	await key(KEY_F1)
	if not game.hud.ride_hints.text.contains("R 上鞍"):
		await key(KEY_R)
		if not check(not game.boarding() and game.hud.toast.text.length() > 0,"R explains why the initial landing spot is unavailable"):
			return
		for i in range(40):
			if game.hud.ride_hints.text.contains("R 上鞍"):
				break
			var side: Vector3 = game.companion.global_basis.x
			var spot: Vector3 = game.companion.position+side*2.1
			if i >= 20:
				spot = game.companion.position-side*2.1
			await steer(spot-game.player.position,8)
	if not check(game.active == 2 and game.hud.ride_hints.text.contains("R 上鞍"),"clear side position advertises R"):
		print("RIDE DIAGNOSTIC companion=",game.companion.position," reason=",game.boarding_plan(true))
		return
	await key(KEY_R)
	await ticks(65)
	if not check(game.mounted and game.active == 2 and game.hud.toast.text.contains("骑乘"),"R mounts through normal animation"):
		return
	await walk_near(center,4.4,55)
	await key(KEY_F)
	if not check(game.journey.opened_stone and game.hud.toast_panel.is_visible_in_tree() and game.hud.toast.text.contains("已开启"),"mounted F opens stone barrier with a visible receipt"):
		return
	await key(KEY_R)
	await ticks(44)
	if not check(not game.mounted and not game.boarding() and game.hud.toast.text.contains("同行"),"R dismounts at a clear side position"):
		return
	await key(KEY_F5)
	if not check(disk().valley.opened_stone and game.hud.toast.text.contains("已保存"),"F5 persists opened stone state"):
		return
	await restart_from_title(false)
	check(game.journey.opened_stone,"Continue restores opened stone state")

func test_wild_bond() -> void:
	await load_fixture(Vector3(-3.05,0,9.85), [], -1)
	await ticks(10)
	if not check(game.hud.tip.text.contains("察看兽迹"),"trace is the current E target"):
		return
	await key(KEY_E)
	if not check(game.journey.trail_notes.has(0) and game.hud.toast.text.length() > 0,"E collects trace and shows result"):
		return
	var fox: Node3D
	for actor in game.beasts:
		if actor.id == 0:
			fox = actor
			break
	if not check(is_instance_valid(fox),"first wild fox present"):
		return
	var hit := false
	for i in range(480):
		if not is_instance_valid(fox) or game.party.has(0) or game.paused:
			break
		var gap := range_to(fox.position)
		if gap < 6.85 and game.hud.tip.text.contains("结契") and game.hud.tip.text.begins_with("E"):
			await key(KEY_E)
			await ticks(45)
			await key(KEY_E)
			await ticks(60)
			break
		var offset: Vector3 = fox.position-game.player.position
		var desired_yaw := atan2(-offset.x,-offset.z)
		var miss := absf(angle_difference(game.player.rotation.y,desired_yaw))
		if fox.windup > 0.10 and game.dodge_cd <= 0 and gap < 4.0:
			await key(KEY_SPACE)
		elif gap > 2.8 or miss > 0.48:
			await steer(offset,6 if gap > 2.8 else 3)
		elif game.attack_cd <= 0 and fox.hp > 24:
			await key(KEY_J)
			hit = true
		else:
			await ticks(5)
	if not check(hit and game.party.has(0) and game.hud.toast.text.contains("结契成功"),"WASD, J, Space and E produce an actual first fox bond"):
		print("BOND DIAGNOSTIC hp=",game.hp," fox_hp=",fox.hp if is_instance_valid(fox) else -1," gap=",range_to(fox.position) if is_instance_valid(fox) else -1," prompt=",game.hud.tip.text," toast=",game.hud.toast.text)

func load_fixture(at: Vector3, species: Array, active: int, victory := false) -> void:
	var party := {}
	for kind in species:
		party[str(kind)] = {"level":1,"xp":0,"bond":1}
	var f := FileAccess.open(SAVE,FileAccess.WRITE)
	f.store_string(JSON.stringify({"version":1,"life":{"gear":{"staff":true}},"position":[at.x,at.z],"party":party,"seen":[],"claimed":[8] if victory else [],"seals":[0],
		"active":active,"fruit":4,"tokens":2,"hp":43 if species.is_empty() else 100,"checkpoint":0,"victory":victory}))
	f.close()
	await restart_from_title(current_scene == null)

func restart_from_title(first: bool) -> void:
	if first:
		change_scene_to_file("res://world.tscn")
	else:
		reload_current_scene()
	await scene_changed
	await ticks(6)
	game = current_scene
	var button: Button = game.pages.actions[&"continue"]
	button.grab_focus()
	await key(KEY_ENTER)
	await ticks(6)

func walk_near(at: Vector3, reach: float, attempts: int) -> void:
	for i in attempts:
		if range_to(at) <= reach:
			return
		await steer(at-game.player.position,6)

func range_to(at: Vector3) -> float:
	var offset: Vector3 = at-game.player.position
	return Vector2(offset.x,offset.z).length()

func steer(offset: Vector3, count: int) -> void:
	var local := offset.rotated(Vector3.UP,-game.yaw)
	var x := KEY_D if local.x > 0 else KEY_A
	var z := KEY_S if local.z > 0 else KEY_W
	var keys := [x] if absf(local.x) > absf(local.z) else [z]
	if minf(absf(local.x),absf(local.z))*2.0 > maxf(absf(local.x),absf(local.z)):
		keys = [x,z]
	for k: Key in keys:
		send(k,true)
	await ticks(count)
	for k: Key in keys:
		send(k,false)
	await ticks(2)

func key(value: Key, count := 2) -> void:
	send(value,true)
	await ticks(count)
	send(value,false)
	await ticks(2)

func send(value: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = value
	e.physical_keycode = value
	e.pressed = down
	Input.parse_input_event(e)

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func disk() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(SAVE))

func check(condition: bool, label: String) -> bool:
	checks += 1
	print("INPUT ", "PASS " if condition else "FAIL ",label)
	if not condition:
		failed = true
		if is_instance_valid(game):
			print("INPUT DEBUG at=",game.player.position," prompt=",game.hud.tip.text," toast=",game.hud.toast.text," mounted=",game.mounted)
	return condition
