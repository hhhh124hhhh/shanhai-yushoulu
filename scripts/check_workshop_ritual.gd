extends SceneTree

const Game = preload("res://world.tscn")
const Land = preload("res://landscape.gd")
const Beast = preload("res://beast.gd")

var game: Node3D
var failures := 0
var checks := 0
var evidence := ""
var presentation := false

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--evidence="):
			evidence = arg.trim_prefix("--evidence=")
	presentation = not evidence.is_empty() and DisplayServer.get_name() != "headless"
	game = Game.instantiate()
	root.add_child(game)
	await frames(8)
	game.resume_play()
	game.player.position = Land.grounded(Vector3(0,0,19))
	game.life.inventory = [10,7,8,7]
	await frames(24)
	var before: int = game.tokens
	game.open_page(&"craft")
	game.page_action(&"recipe_seal")
	var quantity: Node = game.pages.view.find_child("QuantityStepper",true,false)
	expect(is_instance_valid(quantity),"wood seals expose an actual quantity input")
	if is_instance_valid(quantity):
		quantity.value = 2
	expect(game.pages.actions.has(&"station_make_seal") and not game.pages.actions[&"station_make_seal"].disabled,"valid field recipe is available")
	await capture("01-field-recipe",95)
	game.page_action(&"station_make_seal")
	expect(game.tokens == before and game.life.inventory[0] == 10,"starting a task does not spend materials")
	await frames(18)
	key(KEY_ESCAPE)
	await frames(3)
	expect(game.habitat.task.is_empty() and game.tokens == before and game.life.inventory[0] == 10,"cancel releases pose and preserves materials")
	if not presentation:
		game.open_page(&"craft")
		game.page_action(&"station_make_seal")
		game.take_hit(3.0,Vector3.ZERO,0)
		await frames(3)
		expect(game.habitat.task.is_empty() and game.tokens == before and game.life.inventory[0] == 10,"damage interrupts production before spending inventory")
		game.hp += 3
	game.open_page(&"craft")
	game.page_action(&"recipe_seal")
	game.pages.workshop_quantity = 2
	game.page_action(&"station_make_seal")
	await capture("02-field-production",40)
	await frames(80)
	expect(game.tokens == before+4 and game.life.inventory[0] == 8 and game.life.inventory[2] == 6,"two seal batches commit once")
	await frames(44)
	var bench: Vector3 = Vector3.INF
	var fire: Vector3 = Vector3.INF
	for station in game.habitat.stations:
		if station.region == 0:
			if station.kind == "bench":
				bench = station.node.global_position
			elif station.kind == "fire":
				fire = station.node.global_position
	expect(bench.is_finite() and fire.is_finite(),"opening bench and fire are present")
	game.player.position = Land.grounded(bench+Vector3.BACK*0.97)
	await frames(20)
	game.open_page(&"site_bench")
	game.page_action(&"recipe_axe")
	await capture("03-bench-recipe",105)
	game.page_action(&"station_make_axe")
	await frames(75)
	expect(game.life.gear.has("axe"),"bench equips the stone axe")
	game.player.position = Land.grounded(fire+Vector3.BACK*0.91)
	await frames(22)
	game.open_page(&"site_fire")
	await capture("04-cooking-recipe",70)
	game.page_action(&"station_make_meal")
	await frames(75)
	expect(game.life.meals == 1,"hearth yields a meal")
	game.frontier.workshop = [game.player.position.x+0.24,game.player.position.z-0.95]
	game.frontier.update_markers()
	await frames(20)
	game.open_page(&"site_kiln")
	game.page_action(&"station_char")
	await frames(66)
	expect(game.frontier.job == "char" and game.frontier.batch_progress() < 1.0,"kiln has a live pending batch")
	var live_batch: Dictionary = game.frontier.pack()
	game.frontier.restore(live_batch)
	expect(game.frontier.job == "char" and game.frontier.batch_progress() < 1.0,"persisting a live batch preserves its progress")
	if not presentation:
		game.life.minute = game.frontier.ready_at+0.1
	await frames(365 if presentation else 2)
	game.open_page(&"site_kiln")
	game.page_action(&"recipe_collect")
	await capture("05-kiln-progress",85)
	game.page_action(&"station_collect")
	await frames(80)
	expect(game.frontier.charcoal == 2 and game.frontier.job.is_empty(),"batch collection pays exactly once")
	game.frontier.action("collect")
	expect(game.frontier.charcoal == 2,"repeated collection cannot duplicate output")
	game.frontier.workshop.clear()
	game.frontier.update_markers()
	await try_ritual()
	print("WORKSHOP RITUAL %d/%d" % [checks-failures,checks])
	quit(1 if failures else 0)

func try_ritual() -> void:
	var fox: Beast
	for beast in game.beasts:
		if beast.id == 0:
			fox = beast
			break
	expect(is_instance_valid(fox),"first fox exists")
	if not is_instance_valid(fox):
		return
	if presentation:
		fox.position = Land.grounded(Vector3(0,0,12.3))
		fox.rotation.y = PI
	game.player.position = Land.grounded(fox.position+Vector3(0,0,2.75))
	game.yaw = 0
	await frames(18)
	fox.hp = Beast.HEALTH[0]*0.32
	fox.recovery = 2.8
	fox.windup = 0
	fox.move_age = -1
	game.target = fox
	var before: int = game.tokens
	game.attempt_bond()
	expect(game.contract != null and game.contract.active() and game.tokens == before,"starting a ritual holds the seal")
	if game.contract == null or not game.contract.active():
		return
	await frames(19)
	key(KEY_ESCAPE)
	await frames(2)
	expect(not game.contract.active() and game.tokens == before and not game.party.has(0),"cancel keeps target wild and preserves the seal")
	game.target = fox
	game.attempt_bond()
	await frames(44)
	key(KEY_E)
	await capture("06-ritual",9)
	expect(game.contract.answered,"E timing answers the sigil")
	await frames(63)
	expect(game.tokens == before-1 and game.party.has(0) and game.claimed.has(fox.id) and game.seen.has(0) and game.active == 0,"one seal converts the fox and registers it")
	if not game.party.has(0):
		return
	await capture("07-fox-partner",65)
	game.open_page(&"roster")
	await capture("08-journal-registration",66)
	game.resume_play()
	game.player.position = Land.grounded(Vector3(0,0,19))
	await frames(8)
	var bench: Vector3 = Vector3.INF
	for station in game.habitat.stations:
		if station.region == 0 and station.kind == "bench":
			bench = station.node.global_position
			break
	game.player.position = Land.grounded(bench+Vector3.BACK)
	game.habitat.reeds = 2
	game.habitat.resin = 1
	await frames(12)
	game.open_page(&"site_bench")
	game.page_action(&"recipe_jade_seal")
	await capture("09-jade-recipe",65)
	var jade_result: String = game.habitat.production_problem("jade_seal",1)
	expect(jade_result.is_empty(),"jade recipe is eligible at the bench: "+jade_result)
	game.page_action(&"station_make_jade_seal")
	await frames(76)
	expect(game.jade_seals == 2 and game.habitat.reeds == 0 and game.habitat.resin == 0,"jade seals use gathered reed fibre and resin once")
	key(KEY_N)
	expect(game.use_jade_seal,"N selects the crafted seal")
	var deer: Beast
	for beast in game.beasts:
		if beast.kind == 1:
			deer = beast
			break
	if is_instance_valid(deer):
		var deer_id := deer.id
		game.resolve_contract(deer,true,0.0,false)
		expect(not game.party.has(1) and not game.claimed.has(deer_id) and game.jade_seals == 1 and game.slips[deer_id] == 1,"a resolved failure spends one seal and leaves the beast wild")
	expect(game.save_game(false,"specialty_test"),"post-ritual save succeeds")
	var saved = JSON.parse_string(FileAccess.get_file_as_string(game.save_path()))
	expect(saved is Dictionary and int(saved.get("jade_seals",0)) == 1 and saved.party.has("0"),"save stores the variant seals and roster together")
	if is_instance_valid(deer):
		var deer_id := deer.id
		game.slips.clear()
		game.jade_seals = 0
		expect(game.load_game() and game.slips.get(deer_id,0) == 1 and game.jade_seals == 1 and game.use_jade_seal,"Continue restores failed-attempt memory and selected seal")

func frames(amount: int) -> void:
	for index in amount:
		await physics_frame

func key(value: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = value
	event.pressed = true
	game._input(event)

func capture(label: String, linger: int) -> void:
	if not presentation:
		return
	await frames(6)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(evidence+"/"+label+".png")
	await frames(linger)

func expect(value: bool, label: String) -> void:
	checks += 1
	failures += int(not value)
	print(("PASS " if value else "FAIL ")+label)
