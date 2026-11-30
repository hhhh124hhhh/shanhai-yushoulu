extends SceneTree

const Land = preload("res://landscape.gd")
const Frontier = preload("res://frontier.gd")
const Beast = preload("res://beast.gd")
var count := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	change_scene_to_file("res://world.tscn")
	await scene_changed
	var game := current_scene
	var works: Frontier = game.frontier
	game.life.inventory = [24,20,12,10]
	game.resume_play()
	game.open_page(&"life")
	game.pages.actions[&"life_workshop"].pressed.emit()
	game.pages.actions[&"life_work_pick"].pressed.emit()
	game.pages.actions[&"life_work_build"].pressed.emit()
	check(game.life.gear.has("pick") and works.at_workshop() and game.life.inventory[0] == 20,"workshop accessible through normal inventory, both receipts charged")
	game.pages.actions[&"life_work_put_0"].pressed.emit()
	check(works.cache[0] == 4 and game.life.inventory[0] == 16,"cache custody")
	game.pages.actions[&"life_work_take_0"].pressed.emit()
	check(works.cache[0] == 0 and game.life.inventory[0] == 20,"cache withdrawal")
	game.resume_play()
	game.player.position = Land.grounded(Frontier.ORE_SITES[0])
	var before_energy: float = game.life.energy
	send(game,KEY_C)
	check(works.ores == 3 and works.ore_site() == -1 and is_equal_approx(before_energy-game.life.energy,12.0),"stone tool cost and ore exhaustion")
	send(game,KEY_C)
	check(works.ores == 3,"same deposit cannot be harvested twice")
	game.player.position = works.anchored()
	works.action("char")
	check(works.job == "char" and works.charcoal == 0,"processing cannot collect immediately")
	var expected := works.ready_at
	works.action("collect")
	check(works.job == "char" and works.ready_at == expected,"premature retrieval leaves batch intact")
	game.life.minute = expected
	works.action("collect")
	check(works.charcoal == 2 and works.job.is_empty(),"completed charcoal collected once")
	game.life.minute = 1240.0
	check(game.life.weather() == 2,"test uses real rain phase")
	works.action("iron")
	check(works.job.is_empty() and works.ores == 3 and works.charcoal == 2,"rain refusal is atomic")
	game.party[0] = {"level":1,"bond":1,"xp":0}
	game.set_companion(0)
	game.companion.position = game.player.position+Vector3.LEFT*2
	works.action("iron")
	check(works.job == "iron" and works.ores == 0 and is_equal_approx(works.ready_at-game.life.minute,50.0),"fox keeps wet furnace lit and shortens batch")
	works.action("put_1")
	game.life.gear.staff = true
	game.life.gear.sling = true
	check(game.save_game(false),"save with processing and storage")
	change_scene_to_file("res://world.tscn")
	await scene_changed
	game = current_scene
	works = game.frontier
	check(game.has_saved and works.job == "iron" and works.cache[1] == 4 and game.party.has(0),"reload retains batch, cache, and companion")
	game.resume_play()
	game.life.minute = works.ready_at
	works.action("collect")
	works.action("pike")
	check(game.life.gear.has("pike") and works.iron == 0,"iron allocation to new stance")
	game.tactics.weapon = "staff"
	game.player.position = Land.grounded(Vector3(0,0,6))
	var enemy: Beast = game.beasts[1]
	enemy.position = Land.grounded(game.player.position+Vector3.FORWARD*4.0)
	game.camera.position = game.player.position+Vector3(0,2,3)
	game.camera.look_at(enemy.position+Vector3.UP)
	var prior_health := enemy.hp
	send(game,KEY_U)
	for i in range(30):
		works.tick(1.0/60.0)
	check(works.thrusts == 1 and enemy.hp < prior_health,"U is a delayed mid-range hit")
	game.tactics.weapon = "sling"
	works.sharp = 1
	send(game,KEY_Y)
	var stones: int = game.life.inventory[1]
	send(game,KEY_J)
	check(works.sharp == 0 and game.life.inventory[1] == stones,"iron ammo cost independent of stones")
	var armor: Beast = game.beasts[7]
	armor.rotation.y = 0.0
	var hp := armor.hp
	game.tactics.impact(armor,Vector3.BACK,armor.position,true)
	check(is_equal_approx(hp-armor.hp,10.0),"iron penetrates frontal armor")
	game.player.position = works.anchored()
	game.target = null
	works.iron = 1
	works.action("roof")
	check(not works.roofed and works.iron == 1,"early roof refusal spends nothing")
	for name in ["A","B","C","D"]:
		game.life.discoveries[name] = [0,0,0]
	works.action("roof")
	check(works.roofed and works.iron == 0 and works.roof.visible,"regional knowledge unlocks a real rain shelter")
	var deer_herb: Dictionary
	for spot in game.life.nodes:
		if spot.id == "0-2":
			deer_herb = spot
			break
	position_support(game,1,deer_herb.at)
	game.life.minute = 480.0
	var grass: int = game.life.inventory[2]
	game.life.gather(game)
	check(game.life.inventory[2] == grass+5,"deer sees extra forage")
	game.life.gear.erase("pick")
	position_support(game,2,Land.grounded(Frontier.ORE_SITES[1]))
	var ore := works.ores
	var energy: float = game.life.energy
	works.mine()
	check(works.ores == ore+4 and is_equal_approx(energy-game.life.energy,5.0),"zheng mines with no stone pick and reduces exertion")
	position_support(game,3,works.anchored())
	var wood: int = game.life.inventory[0]
	works.action("char")
	check(works.job == "char" and game.life.inventory[0] == wood-1 and is_equal_approx(works.ready_at-game.life.minute,40.0),"bo makes charcoal faster with less wood")
	game.life.minute = works.ready_at
	works.action("collect")
	position_support(game,4,works.anchored())
	game.life.wound = 60.0
	game.life.rest(game,false)
	check(game.life.wound == 44.0,"turtle support heals at a short rest")
	position_support(game,5,Land.grounded(Frontier.ORE_SITES[2]))
	works.tick(0.55)
	check(works.surveyed.has("2"),"baize maps a deposit while travelling")
	position_support(game,5,works.anchored())
	game.life.minute = 1240.0
	works.ores = 2
	works.action("iron")
	check(works.job == "iron" and works.ores == 0,"baize refines two ores during rain under the roof")
	var trial: Beast
	for wild in game.beasts:
		if wild.id == 21:
			trial = wild
			break
	game.player.position = Land.grounded(Land.SHRINES[6]+Vector3(0,0,2.8))
	trial.position = Land.grounded(game.player.position+Vector3.RIGHT*3.0)
	trial.hp = Beast.HEALTH[5]*0.30
	game.target = trial
	game.tokens = 3
	check(game.nearby_shrine() == 6 and game.Interactions.choose(game).verb == &"bond","eligible Baize interaction wins over the Jianmu shrine")
	print("WORKSHOP CHECKS count=",count," failed=",failures)
	quit(0 if failures == 0 else 1)

func position_support(game: Node3D, species: int, at: Vector3) -> void:
	game.target = null
	game.player.position = at
	game.party[species] = {"level":1,"bond":1,"xp":0}
	game.set_companion(species)
	game.companion.position = at+Vector3.RIGHT*2.0

func check(ok: bool, label: String) -> void:
	count += 1
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1

func send(game: Node3D, code: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	game._input(event)

