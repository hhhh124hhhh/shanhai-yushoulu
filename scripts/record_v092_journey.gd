extends "res://scripts/check_art_journey.gd"

func report() -> void:
	if failed or "--short" not in OS.get_cmdline_user_args():
		await super.report()
		return
	for at in [Vector3(-3.1,0,-4.5),Vector3(-5.5,0,-12.5),Vector3(-7,0,-16.4),Vector3(-13,0,-22.1)]:
		await visit(at,1.8)
		await scan(true)
	await take("05-valley")
	while recorded_ticks < 2920:
		await scan(recorded_ticks % 2 == 0)
	print("VERTICAL PLAY ticks=",recorded_ticks," mounted=",game.mounted)
	quit(0)

func after_route() -> void:
	var party := {}
	for kind in range(6):
		party[str(kind)] = {"level":1,"xp":0,"bond":1}
	for region in range(1,L.SHRINES.size()):
		var shrine: Vector3 = L.SHRINES[region]
		var slot := FileAccess.open(SAVE,FileAccess.WRITE)
		if slot == null:
			check(false,"chapter fixture can be opened")
			return
		slot.store_string(JSON.stringify({"version":1,"position":[shrine.x,shrine.z+7.0],"party":party,
			"seen":[0,1,2,3,4,5],"claimed":[0,8,11,15,21],"seals":range(region),
			"active":0,"fruit":6,"tokens":6,"hp":92,"checkpoint":region-1,"victory":region >= 3}))
		slot.close()
		await restart_from_title(true)
		await ticks(36)
		game.notify("章节存档 · "+L.REGIONS[region],2.5)
		await walk_near(shrine+Vector3(0,0,3.58),0.55,75)
		await key(KEY_E,2)
		check(game.seals.has(region) and game.checkpoint == region,"lights checkpoint from chapter save "+L.REGIONS[region])
		await ticks(155)
		await take("chapter-%d" % region)
	await ticks(190)
	check(game.pages.current == &"complete","real final chapter complete page is shown")
	await take("chapter-complete")
