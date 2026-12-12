extends "res://scripts/check_tutorial_pace.gd"

var frame_start := 0
var filming := false

func _run() -> void:
	filming = "--opening-film" in OS.get_cmdline_user_args()
	if FileAccess.file_exists(SAVE):
		push_error("A fresh test profile is required.")
		quit(2)
		return
	await open_title()
	frame_start = Engine.get_physics_frames()
	if not check(game.title_scene != null and not game.pages.actions.has(&"tutorial") and not game.pages.actions.has(&"practice"),"formal title has a live preview and journey entries"):
		await report()
		return
	if filming:
		await ticks(168)
	await pick(&"new")
	# New Journey enters directly. Customize uses create_begin.
	for i in range(650):
		if is_instance_valid(current_scene) and current_scene.get("opening") != null and not current_scene.paused:
			break
		await process_frame
	game = current_scene
	if not check(is_instance_valid(game) and game.opening != null and not game.paused,"New Journey enters the formal journey"):
		await report()
		return
	if not filming:
		await key(KEY_F2)
		check(game.opening.hidden,"F2 hides guidance without pausing the world")
		await key(KEY_F5)
		game.take_hit(130.0,Vector3.FORWARD,0)
		check(game.pages.current == &"failure","lethal damage opens the regular retry page")
		await pick(&"retry")
		check(game.opening.hidden and game.hp == 100.0,"retry restores health and keeps the opening preference")
		await key(KEY_F2)
		check(not game.opening.hidden,"F2 restores guidance")
		await key(KEY_F5)
	else:
		await ticks(16)
		if DisplayServer.get_name() != "headless":
			var lesson: Control = game.hud.lesson_controls
			if not check(lesson.size.x >= 120.0 and lesson.size.y <= 105.0,"opening prompt fits its horizontal controls row"):
				await report()
				return
	await glide(Vector3(0,0,11.1),1.25,40)
	check(game.opening.moved,"player passes the camp gate on foot")
	await harvest()
	check(game.opening.gathered,"ordinary gathering feeds the opening state")
	await forge()
	if not check(game.life.gear.has("staff"),"field crafting produces the first staff"):
		await report()
		return
	await fight_first_fox()
	if not game.opening.weakened:
		var fox := lesson_fox()
		if is_instance_valid(fox):
			print("OPENING FOX ",JSON.stringify({"hp":fox.hp,"at":str(fox.position),
				"home":str(fox.home),"seen":game.opening.met,"contacts":game.combat.staff_contacts,
				"player_hp":game.hp,"weapon":game.tactics.weapon,"near":range_to(fox.position)}))
	if not check(game.opening.met and game.opening.weakened,"exploration and combat use the live fox"):
		await report()
		return
	if not await await_bond():
		await report()
		return
	await ticks(75)
	await key(KEY_T)
	check(game.opening.greeted,"feeding registers the first companion interaction")
	if not check(await board(),"the bonded fox accepts a saddle"):
		await report()
		return
	if filming:
		await key(KEY_F1)
	await ticks(42)
	await glide(Vector3(-6,0,-14.5),1.15,48)
	await glide(Vector3(-6,0,-22.5),1.1,55)
	check(game.mounted and game.opening.rode and game.opening.departed and game.region_at_player() == 1,"ride crosses the arch into Redleaf Slope")
	await key(KEY_F5)
	if filming:
		await ticks(155)
	else:
		var saved = JSON.parse_string(FileAccess.get_file_as_string(game.save_path()))
		var progress: Dictionary = saved.get("opening",{}) if saved is Dictionary else {}
		check(progress.get("departed",false) and progress.get("greeted",false) and progress.get("rode",false),"save records the completed opening")
		await key(KEY_TAB)
		await pick(&"title")
		game = current_scene
		var reloaded := await pick(&"continue")
		check(reloaded and game.opening.departed and not game.opening.hidden and game.party.has(0),
			"Continue restores the completed opening and bonded companion")
	game.framing.report()
	print("OPENING METRIC ",JSON.stringify({"seconds":(Engine.get_physics_frames()-frame_start)/60.0,
		"hp":game.hp,"fox":game.party.has(0),"mounted_at_end":game.mounted,"departed":game.opening.departed}))
	await report()

func nearest_stock() -> Dictionary:
	var best := INF
	var found: Dictionary = {}
	for spot in game.life.nodes:
		var kind := int(spot.kind)
		if kind > 1 or int(game.life.inventory[kind]) >= (2 if kind == 0 else 1) or not game.life.available(spot):
			continue
		var distance: float = game.player.position.distance_squared_to(spot.at)
		if distance < best:
			best = distance
			found = spot
	return found

func fight_first_fox() -> void:
	var fox := lesson_fox()
	await glide(Vector3(-2.5,0,0.1),1.2,45)
	var flank := 1.0
	var stalled := 0
	for attempt in 235:
		if not is_instance_valid(fox) or game.opening.weakened or game.hp <= 0.0:
			return
		var offset: Vector3 = fox.position-game.player.position
		var gap := range_to(fox.position)
		if fox.windup > 0.06 and fox.windup < 0.22 and game.dodge_cd <= 0.0:
			await key(KEY_SPACE)
		elif gap > 1.52 and (gap > 2.7 or stalled < 3):
			var before: Vector3 = game.player.position
			var approach := offset.rotated(Vector3.UP,flank*0.84) if stalled > 1 else offset
			await steer(approach,7)
			stalled = 0 if game.player.position.distance_squared_to(before) > 0.016 else stalled+1
			if stalled > 4:
				flank = -flank
				stalled = 2
		elif game.attack_cd <= 0.0:
			var contacts: int = game.combat.staff_contacts
			await key(KEY_J)
			await ticks(28)
			if game.combat.staff_contacts == contacts:
				await steer(offset.rotated(Vector3.UP,flank*(1.38 if gap > 1.52 else 0.62)),8 if gap > 1.52 else 4)
				flank = -flank
		else:
			await ticks(5)

func report() -> void:
	print("OPENING CHECKS count=",checks," passed=",not failed)
	quit(1 if failed else 0)
