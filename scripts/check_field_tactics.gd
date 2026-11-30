extends SceneTree

const Land = preload("res://landscape.gd")
const Field = preload("res://field_tactics.gd")
const Beast = preload("res://beast.gd")
const OLD := "user://journey-world-v03.json"
const NEW := "user://journey-world-v07.json"
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if FileAccess.file_exists(OLD) or FileAccess.file_exists(NEW):
		push_error("Use a fresh profile.")
		quit(1)
		return
	var old := FileAccess.open(OLD,FileAccess.WRITE)
	old.store_string(JSON.stringify({"version":1,"position":[0,18],"party":{},"active":-1,"seen":[],"claimed":[],
		"seals":[0],"fruit":4,"tokens":6,"hp":93,"life":{"gear":{"staff":true},"inventory":[5,10,7,3],
		"satiety":77,"profile":{"name":"青禾","hair":1},"entries":["旧旅程"]}}))
	old.close()
	var legacy := FileAccess.get_file_as_string(OLD)
	change_scene_to_file("res://world.tscn")
	await scene_changed
	var game := current_scene
	check(game.has_saved and game.hp == 93.0 and game.life.satiety == 77.0 and game.life.profile.name == "青禾" and game.life.entries.has("旧旅程"),"V0.3 continues into V0.4 with survival and profile")
	game.pages.actions[&"continue"].pressed.emit()
	game.open_page(&"life")
	game.pages.actions[&"life_make_sling"].pressed.emit()
	game.pages.actions[&"life_make_bracer"].pressed.emit()
	check(game.life.gear.has("sling") and game.life.gear.has("bracer") and game.player.bracer.visible,"existing crafting page makes and equips two field tools")
	game.pages.actions[&"resume"].pressed.emit()
	send(game,KEY_B,true)
	check(game.tactics.weapon == "sling" and game.player.sling.visible and not game.player.staff.visible,"B switches a held weapon")
	var hero: Vector3 = Land.grounded(Land.START)
	var fox: Beast = game.beasts[0]
	var armor: Beast = game.beasts[7]
	game.player.position = hero
	game.player.rotation.y = 0.0
	fox.position = Land.grounded(hero+Vector3.FORWARD*7.0)
	game.camera.position = hero+Vector3(0,3,4)
	game.camera.look_at(fox.position+Vector3.UP*0.8)
	send(game,KEY_Z,true)
	check(game.tactics.known(0) and game.tactics.readiness(0) == 1 and game.life.entries.back().contains(Beast.NAMES[0]),"seen animal produces an actionable note before fighting")
	var ammo: int = game.life.inventory[1]
	send(game,KEY_J,true)
	dry_tick(game)
	check(game.tactics.hits == 1 and game.life.inventory[1] == ammo-1 and fox.hp < Beast.HEALTH[0],"actual airborne sling shot consumes a stone and hits")
	game.tactics.reset_transient()
	fox.move_age = 0.13
	fox.windup = 0.31
	game.tactics.impact(fox,Vector3.FORWARD,fox.position)
	check(fox.windup == 0.0 and game.tactics.opening_id == fox.id and game.tactics.opening > 0.0,"known tell enables a timed interrupt")
	game.tactics.reset_transient()
	armor.rotation.y = 0.0
	var armor_hp := armor.hp
	game.tactics.impact(armor,Vector3.BACK,armor.position)
	check(is_equal_approx(armor_hp-armor.hp,3.0) and game.tactics.known(armor.kind),"front armor repels sling and teaches armor")
	send(game,KEY_B,true)
	check(game.tactics.weapon == "staff" and game.player.staff.visible,"staff remains a reversible loadout")
	game.life.energy = 100.0
	game.player.rotation.y = 0.0
	send(game,KEY_H,true)
	var previous_hp: float = game.hp
	game.take_hit(20.0,Vector3.BACK,0,fox.id,"wild_art")
	check(is_equal_approx(previous_hp-game.hp,1.0) and game.tactics.deflections == 1 and game.tactics.readiness(0) == 2 and game.life.energy == 91.0,"precise front guard changes HP, energy and knowledge")
	send(game,KEY_H,false)
	check(game.tactics.followup(fox,21.0,"staff") == 31.0 and game.tactics.followup(fox,21.0,"staff") == 21.0,"staff counter consumes its opening once")
	send(game,KEY_H,true)
	previous_hp = game.hp
	game.take_hit(12.0,Vector3.FORWARD,0,fox.id,"wild_art")
	check(is_equal_approx(previous_hp-game.hp,12.0),"rear attack bypasses guard")
	send(game,KEY_H,false)
	send(game,KEY_H,true)
	previous_hp = game.hp
	game.take_hit(14.0,Vector3.BACK,2,8,"quake")
	check(is_equal_approx(previous_hp-game.hp,14.0),"ground quake requires a dodge")
	send(game,KEY_H,false)
	game.party[0] = {"xp":0,"level":1,"bond":1}
	game.set_companion(0)
	game.life.energy = 40.0
	game.tactics.open_for(fox.id,2.5)
	var power: float = game.tactics.followup(fox,29.0,"partner_command")
	check(power == 36.0 and game.life.energy == 56.0 and fox.ember_mark > 3.0,"companion spends the same opening and restores stamina")
	game.play_sound("bond")
	fox.hp = Beast.HEALTH[0]
	var dry: float = game.tactics.range_limit()
	game.life.minute = 1240.0
	check(game.life.weather() == 2 and game.tactics.range_limit() < dry,"rain limits sling range")
	var dark_range: float = game.tactics.view_distance()
	game.life.daylight_lamp = true
	check(game.tactics.view_distance() > dark_range and game.tactics.alert_range(0,10.0) > 10.0,"lamp extends sight while nocturnal predators search farther")
	for spot in game.life.nodes:
		if spot.id == "0-2":
			game.target = null
			game.player.position = spot.at
			var herbs: int = game.life.inventory[2]
			game.life.gather(game)
			check(game.life.inventory[2] == herbs+4,"rain makes wild herbs more productive")
	check(game.save_game(false) and FileAccess.get_file_as_string(OLD) == legacy,"V0.4 writes a separate save")
	change_scene_to_file("res://world.tscn")
	await scene_changed
	game = current_scene
	check(game.has_saved and game.tactics.readiness(0) == 2 and game.life.gear.has("sling") and game.party.has(0),"reload preserves methods, observations and companion")
	print("FIELD CHECKS count=",checks," failed=",failures)
	quit(0 if failures == 0 else 1)

func dry_tick(game: Node) -> void:
	for _i in range(65):
		game.tactics.tick(1.0/60.0)

func send(game: Node, code: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	game._input(event)

func check(condition: bool, label: String) -> void:
	checks += 1
	print("PASS " if condition else "FAIL ",label)
	if not condition:
		failures += 1
