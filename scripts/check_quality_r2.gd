extends SceneTree

var failed := false

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	print(("PASS " if value else "FAIL ")+message)
	failed = failed or not value

func run() -> void:
	set_meta(&"page_test",true)
	root.add_child(load("res://world.tscn").instantiate())
	await process_frame
	var game := root.get_child(root.get_child_count()-1)
	game.paused = false
	game.player.position = game.L.grounded(game.L.START)
	game.expedition.update(game,0.016)
	check(not game.expedition.root.visible,"southern landmarks are not submitted in the old valley")
	game.party[3] = {"level":1,"xp":0,"bond":1}
	game.set_companion(3)
	game.player.position = game.L.grounded(Vector3(11,0,-149))
	game.skill()
	check(game.expedition.opened_thorn,"Bo ability opens the real thorn shortcut")
	check(game.expedition.constrain(game,Vector3(11,0,-149),Vector3(11,0,-155)).z == -155.0,"opened thorn no longer blocks traversal")
	game.party[4] = {"level":1,"xp":0,"bond":1}
	game.set_companion(4)
	game.mounted = true
	game.player.position = game.L.grounded(game.Topography.RESONANCE)
	check(game.expedition.travel_modifier(game,Vector3.FORWARD) > 1.0,"Xuangui crosses the lake at full riding speed")
	for i in range(200):
		game.expedition.update(game,1.0/60.0)
	check(not game.expedition.lake_attuned,"waiting over three seconds no longer auto-attunes")
	game.explore_cd = 0.0
	game.skill()
	check(game.expedition.lake_attuned and game.expedition.route_water,"lake resonance and route telemetry both occur")
	game.claimed[21] = true
	game.seals.erase(6)
	game.player.position = game.L.grounded(game.L.SHRINES[6]+Vector3(0,0,3.8))
	game.attune(6)
	check(game.finale_time > 3.0 and game.seals.has(6),"Jianmu shrine starts its ending after the trial")
	for i in range(210):
		game._physics_process(1.0/60.0)
	check(game.pages.current == &"complete" and not game.cinematic,"normal gameplay reaches the dedicated completion page")
	check(game.save_game(false,"r2_final"),"completed journey can still save")
	game.expedition.opened_thorn = false
	check(game.load_game() and game.expedition.opened_thorn and game.expedition.lake_attuned,"new exploration event states restore from disk")
	print("QUALITY R2 CHECK ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
