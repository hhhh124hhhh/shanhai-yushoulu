extends "res://scripts/check_tutorial_pace.gd"

var evidence := ""
var recorded_ticks := 0

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--evidence="):
			evidence = arg.trim_prefix("--evidence=")
	if evidence.is_empty():
		push_error("Pass --evidence=<absolute directory>")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(evidence)
	physics_frame.connect(count_recording_tick)
	await super._run()

func count_recording_tick() -> void:
	recorded_ticks += 1

func rung(to: int, description: String) -> bool:
	var passed := await super.rung(to,description)
	if not passed:
		return false
	match to:
		1: await take("01-post-road")
		4: await take("02-fox-glade")
		5: await take("03-bond")
		6: await take("04-first-ride")
	return true

# The tutorial fox can retreat uphill. Close the distance between swings
# instead of repeatedly attacking just inside the broad aim-assist radius.
func brawl() -> void:
	var fox := lesson_fox()
	if not is_instance_valid(fox):
		return
	await glide(Vector3(-3.05,0,9.85),0.8,20)
	var flank := 1.0
	var stalled := 0
	for i in 110:
		if game.tutorial.weak() or game.hp <= 0.0:
			return
		var offset: Vector3 = fox.position-game.player.position
		if range_to(fox.position) > 1.52:
			var before: Vector3 = game.player.position
			var approach := offset.rotated(Vector3.UP,flank*0.84) if stalled > 1 else offset
			await steer(approach,7)
			stalled = 0 if game.player.position.distance_squared_to(before) > 0.016 else stalled+1
			if stalled > 4:
				flank = -flank
				stalled = 2
		elif fox.windup > 0.06 and fox.windup < 0.21 and game.dodge_cd <= 0.0:
			await key(KEY_SPACE)
		elif game.attack_cd <= 0.0:
			var contacts: int = game.combat.staff_contacts
			await key(KEY_J)
			await ticks(28)
			if game.combat.staff_contacts == contacts:
				await steer(offset.rotated(Vector3.UP,flank*0.62),4)
				flank = -flank
		else:
			await ticks(5)

func take(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(evidence+"/"+label+".png")
	print("ART PLAY ",label," t=",float(recorded_ticks)/60.0," at=",game.player.position,
		" mounted=",game.mounted," turn=",game.yaw," save=",error)

func visit(at: Vector3, reach: float = 1.9) -> bool:
	for attempt in 78:
		if range_to(at) <= reach:
			return true
		await steer(at-game.player.position,5)
	return range_to(at) <= reach

func scan(right_first: bool) -> void:
	var first := KEY_RIGHT if right_first else KEY_LEFT
	var second := KEY_LEFT if right_first else KEY_RIGHT
	await key(first,19)
	await ticks(105)
	await key(second,38)
	await ticks(126)
	await key(first,19)

func report() -> void:
	if failed:
		await super.report()
		return
	var stops := [
		[Vector3(-4,0,-10),1.9,"05-south-road"],
		[Vector3(-6,0,-17),1.9,"06-red-leaf-road"],
		[Vector3(-12,0,-21),1.9,""],
		[Vector3(-20,0,-24),1.4,"07-embers"],
		[Vector3(-20,0,-28.5),0.53,""],
		[Vector3(-20,0,-33.2),0.65,"08-ember-gap"],
		[Vector3(-18,0,-37),1.6,""],
		[Vector3(-14,0,-40),1.8,"09-tarn-west"],
		[Vector3(-7,0,-43),1.8,""],
		[Vector3(1,0,-43),1.8,"10-tarn-south"],
		[Vector3(11,0,-44.5),1.8,""],
		[Vector3(20,0,-47.0),1.9,"11-tinglan-road"],
		# The direct diagonal from the overlook crosses a boulder and its turn
		# pocket. Return on the open side of the great rock.
		[Vector3(17,0,-47.4),1.5,"12-tinglan-overlook"],
		[Vector3(15,0,-46),1.9,""],
		[Vector3(13,0,-44.5),1.9,"13-tarn-overlook"],
		[Vector3(4,0,-44),1.9,""],
		[Vector3(-5,0,-44),1.9,"14-valley-return"],
		[Vector3(-13,0,-40),1.9,""],
		[Vector3(-18,0,-36),1.8,"15-stone-pass"],
		[Vector3(-20,0,-33.2),0.66,""],
		[Vector3(-20,0,-28.5),0.70,"16-crossing-return"],
		[Vector3(-20,0,-24),1.5,""],
		[Vector3(-12,0,-22),1.8,"17-red-leaf-return"],
		[Vector3(-6,0,-17),2.0,""],
		[Vector3(-4,0,-7),2.3,"18-post-approach"],
	]
	for i in stops.size():
		if game.paused or game.hp <= 0.0:
			break
		var stop: Array = stops[i]
		var reached := await visit(stop[0],stop[1])
		var label: String = stop[2]
		print("ART WAYPOINT ",i," reached=",reached," at=",game.player.position)
		if reached and not label.is_empty():
			await take(label)
			await scan(i % 2 == 0)
	if not game.paused and game.hp > 0.0:
		await visit(Vector3(-2.9,0,6.3),1.7)
		await visit(Vector3(0,0,9.7),0.85)
		await visit(Vector3(0,0,14.4),0.75)
		await visit(Vector3(0,0,17.6),0.80)
		if game.mounted:
			await key(KEY_R)
			await ticks(75)
		await take("19-return-to-post")
	while recorded_ticks < 11040 and not game.paused:
		await scan(recorded_ticks % 2 == 0)
	if recorded_ticks < 11040:
		await ticks(11040-recorded_ticks)
	print("ART PLAY completed ticks=",recorded_ticks," hp=",game.hp," at=",game.player.position)
	if game.framing != null:
		game.framing.report()
	await after_route()
	await super.report()


func after_route() -> void:
	pass
