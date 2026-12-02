extends "res://scripts/check_gameplay_regressions.gd"

func _run() -> void:
	measure_camera = true
	await load_fixture(Vector3(0,0,16.7),[],-1)
	await walk_near(Vector3(0,0,9.6),0.66,80)
	check(range_to(Vector3(0,0,9.6)) <= 0.66,"on foot through the entrance gate")
	await walk_near(Vector3(0,0,17.2),0.68,80)
	check(range_to(Vector3(0,0,17.2)) <= 0.68,"on foot between gate and shelter")
	for kind in [0,1]:
		await load_fixture(Vector3(0,0,16),[kind],kind)
		if not check(await board(),"mount %d boards in the station" % kind):
			continue
		for stop in [Vector3(0,0,13.6),Vector3(0,0,9.6),Vector3(0,0,13.8),Vector3(0,0,17.7)]:
			await walk_near(stop,0.71,84)
			check(game.mounted and range_to(stop) <= 0.71,"mount %d reaches %s" % [kind,str(stop)])
		await key(KEY_RIGHT,30)
		await key(KEY_LEFT,60)
		await key(KEY_RIGHT,30)
		await key(KEY_R)
		await ticks(54)
		check(not game.mounted and not game.boarding(),"mount %d dismounts by the shelter" % kind)
		if game.framing.has_method("report"):
			game.framing.report()
	print("STATION CAMERA samples=",camera_sample_count," hero_offscreen=",camera_hero_offscreen," probe_ray_occluded=",camera_hero_blocked)
	print("STATION PASSAGE checks=",checks," passed=",not failed)
	quit(1 if failed else 0)
