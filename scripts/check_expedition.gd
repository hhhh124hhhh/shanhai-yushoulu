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
	check(game.beasts.size() == 22,"22 persistent habitat inhabitants spawn")
	check(game.SPECIES.size() == 22 and game.SPECIES.max() == 5,"six species data present")
	for kind in range(6):
		game.party[kind] = {"level":1,"xp":0,"bond":1}
		game.set_companion(kind)
		await process_frame
		check(game.active == kind and is_instance_valid(game.companion),"partner switch and rig "+str(kind))
	game.set_companion(4)
	game.hp = 100.0
	game.invuln = 0.0
	game.take_hit(20.0,Vector3.ZERO,3,11)
	print("PASSIVE HP ",game.hp," active=",game.active)
	check(is_equal_approx(game.hp,86.4),"Xuangui passive reduces real incoming damage by 32 percent")
	game.set_companion(3)
	check(game.SKILLS[3] == "破煞角" and game.Beast.NAMES[5] == "建木白泽","new skills and bestiary names")
	game.player.position = game.L.grounded(game.L.SHRINES[6]+Vector3(0,0,4))
	game.checkpoint = 6
	check(game.region_at_player() == 6,"Jianmu region classification")
	check(game.save_game(false,"expedition_test"),"seven-region save writes")
	game.party.clear()
	check(game.load_game() and game.party.size() == 6 and game.checkpoint == 6,"six-party and chapter checkpoint restore")
	print("EXPEDITION CHECK ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
