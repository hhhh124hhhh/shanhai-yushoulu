extends SceneTree

const Studies = preload("res://companion_studies.gd")
var failed := false

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	print(("PASS " if value else "FAIL ")+message)
	failed = failed or not value

func press(game: Node, code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	game._input(event)

func run() -> void:
	set_meta(&"page_test",true)
	var game = load("res://world.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.pages.dismiss()
	game.paused = false
	for species in range(6):
		game.party[species] = {"level":1,"xp":0,"bond":1}
	game.set_companion(0)
	press(game,KEY_G)
	check(game.pages.current == &"roster" and game.pages.actions.has(&"roster_5"),"G opens the six-slot roster")
	game.page_action(&"roster_4")
	game.page_action(&"roster_deploy")
	check(game.active == 4 and game.pages.current == &"","direct selection deploys roster slot and closes the page")
	press(game,KEY_G)
	press(game,KEY_2)
	check(game.active == 1 and game.pages.current == &"","number shortcut deploys any owned partner")
	press(game,KEY_G)
	press(game,KEY_5)
	press(game,KEY_V)
	check(game.studies.order(4) == Studies.Order.FOLLOW,"V sets the deployed companion to follow")
	press(game,KEY_G)
	game.page_action(&"roster_track")
	check(game.studies.tracked == 4,"a player may pin an unfinished study")
	var available: int = game.fruit
	game.page_action(&"roster_train")
	check(game.fruit == available and not game.studies.trained.has(4),"unobserved study cannot spend fruit")
	press(game,KEY_G)
	game.expedition.lake_attuned = true
	game.studies.update(game)
	check(game.studies.observed.has(4) and game.studies.tracked == -1,"actual lake event records the study and clears the pin")
	game.player.position = game.L.grounded(Vector3(24,0,-130))
	press(game,KEY_G)
	game.page_action(&"roster_train")
	check(game.fruit == available,"training away from a lit fire refuses payment")
	game.player.position = game.L.grounded(game.L.SHRINES[0]+Vector3(0,0,4.15))
	game.page_action(&"roster_train")
	game.page_action(&"roster_train")
	check(game.fruit == available-1 and game.studies.order(4) == Studies.Order.GUARD,"training spends one fruit once and equips guard")
	press(game,KEY_G)
	game.journey.taken_routes |= 5
	game.journey.opened_stone = true
	game.expedition.opened_thorn = true
	game.player.position = game.L.grounded(game.studies.location(game,5))
	for species in [0,1,2,3,5]:
		game.set_companion(species)
		game.studies.update(game)
	check(game.studies.observed.size() == 6,"six studies can each be completed by their own field condition")
	game.set_companion(4)
	game.roster_species = 1
	game.studies.tracked = -1
	check(game.save_game(false,"studies_test"),"new study save writes")
	game.studies.restore({},game.party)
	check(game.studies.order(4) == Studies.Order.ASSIST and game.studies.observed.is_empty(),"legacy data defaults to ordinary assistance")
	check(game.load_game() and game.studies.observed.size() == 6 and game.studies.order(4) == Studies.Order.GUARD,"existing save entry point restores the learned command")
	var at: Vector3 = game.L.grounded(Vector3(4,0,7))
	var enemy = game.beasts[0]
	enemy.position = game.L.grounded(at+Vector3(0,0,-3))
	enemy.hp = enemy.HEALTH[enemy.kind]*0.85
	enemy.move_from = enemy.position
	enemy.move_end = at
	game.target = enemy
	game.player.position = at
	game.companion.position = game.L.grounded(at+Vector3(2,0,-1))
	game.companion.rotation.y = game.heading(enemy.position-game.companion.position)
	enemy.windup = 0.65
	game.studies.orders[4] = Studies.Order.FOLLOW
	game.combat.brain.step(game.companion,at,1.0/60.0)
	check(game.companion.move_age < 0.0,"follow does not autonomously attack a hostile target")
	game.studies.orders[4] = Studies.Order.GUARD
	enemy.windup = 0.0
	check(not game.combat.brain.try_act(game.companion,enemy,at,false,Studies.Order.GUARD),"guard waits without a threat")
	enemy.windup = 0.65
	check(game.combat.brain.try_act(game.companion,enemy,at,false,Studies.Order.GUARD),"guard responds to a live windup aimed at the player")

	# Deer (kind 1) is a guard-type partner: it now answers deep windups from
	# ordinary beasts too, but only while close and only on a committed strike.
	game.set_companion(1)
	var deer = game.companion
	deer.position = game.L.grounded(at+Vector3(2,0,-1))
	deer.rotation.y = game.heading(enemy.position-deer.position)
	game.studies.orders[1] = Studies.Order.ASSIST
	game.combat.brain.next_action[1] = 0.0
	enemy.id = 0
	enemy.windup = 0.30
	check(not game.combat.brain.try_act(deer,enemy,at,false,Studies.Order.ASSIST),
		"deer ignores a shallow windup from a wild beast")
	game.combat.brain.next_action[1] = 0.0
	enemy.windup = 0.85
	check(game.combat.brain.try_act(deer,enemy,at,false,Studies.Order.ASSIST),
		"deer guards the player against a deep windup from a wild beast")
	game.combat.brain.next_action[1] = 0.0
	deer.position = game.L.grounded(at+Vector3(9,0,-1))
	check(not game.combat.brain.try_act(deer,enemy,at,false,Studies.Order.ASSIST),
		"deer does not chase a far windup away from the player")
	print("COMPANION STUDIES CHECK ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
