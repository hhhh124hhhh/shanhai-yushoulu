extends "res://scripts/check_jianhu_pilot.gd"

# Run alongside check_jianhu_pilot (turtle) and check_explore_foundation (input arbitration).
# XDG_DATA_HOME="$(mktemp -d)/shanhai-six-beasts" godot --headless --fixed-fps 60 --path . --script res://scripts/check_six_beasts.gd
# GL: remove --headless, append -- --proof=/absolute/existing/directory --proof-fast.
# Continue from small pre-expansion v1 slots. No teleports, clearing enemies, direct
# actions or editing state after Continue. Use the pilot's input and screenshot helpers.
func run() -> void:
	var profile := OS.get_environment("XDG_DATA_HOME").simplify_path()
	if not profile.ends_with("/shanhai-six-beasts") or not OS.get_user_data_dir().begins_with(profile+"/") or FileAccess.file_exists(SAVE):
		push_error("Run with a fresh XDG_DATA_HOME=$(mktemp -d)/shanhai-six-beasts")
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
	await stone()
	await thorn()
	await baize()
	await fox()
	var direct := await ascend(false)
	var detour := await ascend(true)
	print("TIME deer direct / sheltered: %d / %d physics ticks, %.2f / %.2f simulated s" %
		[direct,detour,direct/60.0,detour/60.0])
	check(direct > 0 and detour > direct*1.5,"same mounted deer: headwind shortcut saves at least a third")
	print("SIX BEASTS (five extensions) ",passed," passed / ",failed," failed")
	quit(0 if failed == 0 else 1)

func seed_slot(x: float,z: float,kind: int,notes := []) -> void:
	var data := {"version":1,"life":{"gear":{"staff":true}},"position":[x,z],"party":{},
		"seen":[0,1,2,3,4,5],"claimed":[8],"seals":[0,1,2,3,4,5],"active":kind,
		"fruit":9,"tokens":12,"hp":100.0,"checkpoint":5,"victory":false,
		"expedition":{"entered":[4,5],"opened_thorn":false,"lake_attuned":false},
		"valley":{"opened_stone":false,"notes":notes}}
	for i in 6:
		data.party[str(i)] = {"level":5,"xp":10,"bond":14}
	var file := FileAccess.open(SAVE,FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	print("FIXTURE ",x," ",z," kind=",kind)
	await resume_world()
	check(game.active == kind and not game.mounted and game.party.size() == 6 and game.explore_cd == 0.0,"legacy v1 starts on foot, active "+str(kind))
	check(not game.trails.fox_claimed and not game.trails.deer_claimed,"legacy slot defaults to both rewards available")

func board(kind: int) -> bool:
	await key(KEY_R)
	await ticks(72)
	return check(game.mounted and game.active == kind,"R mounts "+game.Beast.NAMES[kind])

func persist() -> void:
	await key(KEY_F5)
	var saved := disk()
	check(saved.version == 1 and not saved.has("skill_cd") and not saved.has("explore_cd"),"F5 saves v1 without transient cooldowns")
	await resume_world()
	check(game.explore_cd == 0.0 and not game.mounted,"Continue clears temporary state")

func ready_action(id: StringName, caption := "") -> bool:
	var action: Dictionary = game.evaluate_f_action()
	return check(action.state == &"READY" and action.action_id == id and (caption.is_empty() or caption in action.hint)
		and action.hint in hint_text() and game.hud.target_panel.is_visible_in_tree(),"live F prompt matches "+str(id)+": "+action.hint)

func cast_explore() -> void:
	var remaining: float = game.skill_cd
	await key(KEY_F)
	check(game.explore_cd > 0.0 and game.skill_cd <= remaining,"F uses only exploration cooldown")

func stone() -> void:
	await seed_slot(-29,-39,2)
	check(game.evaluate_f_action().state == &"NEED_MOUNT","stone requires riding Zheng")
	if not await board(2):
		return
	await approach(Vector3(-29,0,-40),1.1,48)
	if not ready_action(&"break_stone","破障"):
		return
	await shot("07-stone")
	await cast_explore()
	check(game.journey.opened_stone and not game.journey.stone.visible,"gate opens and mesh disappears")
	await approach(Vector3(-29,0,-47),1.3,22)
	await key(KEY_E)
	check(game.journey.trail_notes.has(5) and game.fruit == 11 and game.tokens == 14,"E gets hidden camp tablet and provisions")
	await move_until(KEY_S,func() -> bool: return game.player.position.z > -40.5,110)
	check(game.player.position.z > -41.0 and "受困" not in hint_text(),"ride back through gate before 2.5s recovery")
	await persist()
	check(game.journey.opened_stone and not game.journey.stone.visible and game.journey.trail_notes.has(5),"gate and collected tablet persist")
	await approach(Vector3(-29,0,-47),1.4,32)
	await key(KEY_E)
	check(game.player.position.z < -45 and game.fruit == 11 and game.tokens == 14,"walk through restored gate without duplicate loot")

func thorn() -> void:
	await seed_slot(11,-147,3)
	if not ready_action(&"break_thorn","开障"):
		return
	await shot("08-thorn")
	await cast_explore()
	check(not game.mounted and game.expedition.opened_thorn and not game.expedition.thorn.visible,"on-foot Bo opens grove")
	var expected := {"level":6,"xp":1,"bond":16}
	check(game.party[3] == expected and game.fruit == 11 and game.tokens == 13,"Bo +2 bond +6 XP across level boundary; provisions retained")
	await approach(Vector3(8.7,0,-156.5),1.3,38)
	await key(KEY_C)
	await ticks(40)
	var berries: int = game.life.inventory[3]
	check(game.player.position.z < -155 and berries > 0,"walk through to harvest grove with C")
	await persist()
	check(game.expedition.opened_thorn and not game.expedition.thorn.visible and game.life.inventory[3] == berries,"grove open and harvest saved")
	await approach(Vector3(11,0,-149),1.1,40)
	await key(KEY_F)
	check(game.player.position.z > -151 and game.party[3] == expected and game.fruit == 11 and game.tokens == 13,"return and repeat F cannot duplicate growth or provisions")

func baize() -> void:
	await seed_slot(15,-193,5,[9])
	check(is_instance_valid(game.target) and game.evaluate_f_action().state == &"NONE","nearby enemy takes priority over ambient guide")
	await key(KEY_F)
	check(game.skill_cd > 0 and game.explore_cd == 0 and guide_is_off(),"combat F near a trace leaves the guide off")
	await seed_slot(5,-200,5,[9])
	if not ready_action(&"trace_reveal","瑞眼巡踪"):
		return
	await cast_explore()
	var guide = game.journey.guide
	check(guide.seconds > 0 and guide.root.is_visible_in_tree() and guide.target == Vector3(15,0,-201),"guide selects nearest remaining trace #10")
	check(game.journey.trace_nodes[10].visible and not game.journey.trace_nodes[9].visible and not game.journey.trail_notes.has(10),"highlight excludes #9 and does not auto-collect #10")
	if not proof_dir.is_empty():
		await key(KEY_RIGHT,38) # turn the camera towards the bearing
	await ticks(8)
	await shot("09-guide")
	check(game.evaluate_f_action().state == &"COOLDOWN","guide reports active exploration cooldown")
	await approach(Vector3(15,0,-201),1.2,31)
	await key(KEY_E)
	check(game.journey.trail_notes.has(10) and guide.target == Vector3(-5,0,-217),"E takes #10; stream retargets #11, never collected #9")
	await ticks(365)
	check(guide.seconds <= 0 and not guide.root.is_visible_in_tree(),"short-lived stream expires")
	await persist()
	check(game.journey.trail_notes.has(10) and not game.journey.trail_notes.has(11) and guide_is_off(),"notes persist, not the stream")

func guide_is_off() -> bool:
	var guide = game.journey.guide
	return guide.seconds <= 0 and (not is_instance_valid(guide.root) or not guide.root.is_visible_in_tree())

func fox() -> void:
	await seed_slot(26,-117,0)
	await key(KEY_W,125)
	check(game.player.position.z > -123 and not game.trails.fox_claimed and "乘烛尾狐可踏余烬窄径" in hint_text(),"on-foot ember entry blocked with sign")
	await seed_slot(23.55,-117,0)
	if not await board(0):
		return
	await approach(Vector3(26,0,-132),1.25,28)
	if not ready_action(&"ember_path"):
		return
	await shot("10-ember")
	await cast_explore()
	check(game.trails.fox_claimed and game.habitat.quartz == 2 and game.frontier.charcoal == 2,"fire materials claimed with F")
	check((int(game.tactics.evidence.get("3",0)) & game.Field.TRACK) != 0 and not game.trails.unclaimed_trace(game).is_finite(),"high-tier Bo clue and no unclaimed ember trace")
	await persist()
	await key(KEY_F)
	check(game.trails.fox_claimed and game.habitat.quartz == 2 and game.frontier.charcoal == 2 and game.evaluate_f_action().action_id != &"ember_path","ember claim persists without duplicate loot")

func ascend(bypass: bool) -> int:
	# Same seed, rider, start and destination. The two detour waypoints follow
	# the marked sheltered trail. Count driving, not boarding or screenshots.
	await seed_slot(27,-81.5,1)
	if not await board(1):
		return -1
	var start := Engine.get_physics_frames()
	if bypass:
		await approach(Vector3(10,0,-69),1.3,35)
		check(gap(Vector3(10,0,-69)) < 2.0,"ride marked lower trail")
		await approach(Vector3(20,0,-60),1.3,29)
		check(gap(Vector3(20,0,-60)) < 2.0,"turn onto sheltered approach")
	else:
		await approach(Vector3(29.8,0,-70),1.3,19)
		check(gap(Vector3(29.8,0,-70)) < 2.0,"deer holds line uphill in crosswind")
	await approach(Vector3(29.8,0,-61.3),1.3,25)
	var elapsed := Engine.get_physics_frames()-start
	if not check(gap(Vector3(29.8,0,-61.3)) < 2.0 and game.player.position.y > 8,"reach summit") or not ready_action(&"ride_wind"):
		return -1
	if not bypass:
		if not proof_dir.is_empty():
			await key(KEY_RIGHT,85)
		await shot("11-wind")
		await cast_explore()
		check(game.trails.deer_claimed and game.fruit == 13,"summit fruit +4")
		await persist()
		await key(KEY_F)
		check(game.trails.deer_claimed and game.fruit == 13 and game.evaluate_f_action().action_id != &"ride_wind","summit saved; no second claim")
	return elapsed
