extends "res://scripts/check_gameplay_regressions.gd"

func _run() -> void:
	var party := {}
	for kind in range(6):
		party[str(kind)] = {"level":1,"xp":0,"bond":1}
	for region in [4,5,6]:
		var shrine: Vector3 = L.SHRINES[region]
		var file := FileAccess.open(SAVE,FileAccess.WRITE)
		if file == null:
			push_error("Could not stage the isolated southern checkpoint")
			quit(2)
			return
		file.store_string(JSON.stringify({"version":1,"position":[shrine.x,shrine.z+7.0],"party":party,
			"seen":[0,1,2,3,4,5],"claimed":[0,8,11,15,21],"seals":range(region),
			"active":0,"fruit":6,"tokens":6,"hp":92,"checkpoint":region-1,"victory":true}))
		file.close()
		await restart_from_title(true)
		if not check(game.region_at_player() == region and game.party.size() == 6,"Continue loads %s" % L.REGIONS[region]):
			quit(1)
			return
		await walk_near(shrine+Vector3(0,0,3.58),0.55,65)
		await key(KEY_E,2)
		check(game.seals.has(region) and game.seals.size() == region+1 and game.checkpoint == region,
			"E lights and saves %s" % L.REGIONS[region])
	await ticks(230)
	check(game.pages.current == &"complete","chapter finale reaches the real completion page")
	await restart_from_title(true)
	check(game.seals.size() == 7 and game.checkpoint == 6,"Continue restores the completed seven-wayfire save")
	print("ART COMPLETION checks=",checks," passed=",not failed)
	quit(1 if failed else 0)
