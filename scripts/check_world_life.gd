extends SceneTree

const Land = preload("res://landscape.gd")
const LEGACY := "user://journey-valley-slice.json"
const CURRENT := "user://journey-world-v08.json"
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if FileAccess.file_exists(LEGACY) or FileAccess.file_exists(CURRENT):
		push_error("Run the world-layer check with a fresh APPDATA.")
		quit(1)
		return
	var old := FileAccess.open(LEGACY,FileAccess.WRITE)
	old.store_string(JSON.stringify({"version":1,"position":[0,18],"party":{"0":{"level":2,"xp":3,"bond":2}},"active":0,"seen":[0],"claimed":[0],"seals":[0],"fruit":4,"tokens":6,"checkpoint":0,"hp":81}))
	old.close()
	var legacy_payload := FileAccess.get_file_as_string(LEGACY)
	change_scene_to_file("res://world.tscn")
	await scene_changed
	var game := current_scene
	check(game.has_saved and game.life.gear.has("staff") and game.party.has(0) and game.hp == 81.0,"legacy continue keeps equipment, HP and party")
	click(game,&"new")
	check(game.pages.current == &"confirm","restart confirmation")
	click(game,&"restart")
	check(game.pages.current == &"create","creator reached")
	game.pages.name_field.text = "青禾"
	game.pages.creator_choice(2,"face")
	game.pages.creator_choice(1,"body")
	click(game,&"create_cancel")
	check(game.pages.current == &"confirm" and not FileAccess.file_exists(CURRENT),"creator cancel preserves progress")
	click(game,&"restart")
	game.pages.name_field.text = "青禾"
	game.pages.creator_choice(2,"face")
	game.pages.creator_choice(1,"body")
	click(game,&"create_begin")
	await scene_changed
	game = current_scene
	check(not game.paused and game.life.profile.name == "青禾" and game.life.profile.face == 2 and game.life.profile.body == 1,"fresh profile persists through scene reload")
	check(game.party.is_empty() and not game.player.staff.visible and game.life.gear.is_empty(),"ordinary traveler starts unarmed")
	game.strike()
	check(game.combat.staff_age < 0.0,"unarmed strike is gated")
	for id in ["0-0","0-1","0-2","0-3"]:
		for spot in game.life.nodes:
			if spot.id == id:
				game.player.position = spot.at # Position fixture isolates the interaction from pathfinding.
				var before: int = game.life.inventory[spot.kind]
				game.life.gather(game)
				check(game.life.inventory[spot.kind] > before and not game.life.available(spot),"gather and deplete "+id)
	game.player.position = Land.grounded(Land.START)
	game.open_page(&"life")
	click(game,&"life_make_staff")
	check(game.life.gear.has("staff") and game.player.staff.visible,"recipe equips the original weapon")
	click(game,&"life_make_lantern")
	check(game.life.gear.has("lantern"),"lantern can be made from opening supplies")
	click(game,&"resume")
	game.strike()
	check(game.combat.staff_age >= 0.0,"crafted staff uses original attack state")
	game.combat.reset_input()
	game.life.minute = 20.0*60
	check(game.life.night() > 0.95,"night")
	var lamp := InputEventKey.new()
	lamp.pressed = true
	lamp.physical_keycode = KEY_L
	game._input(lamp)
	check(game.life.daylight_lamp and game.life.lamp.visible,"lamp key lights world")
	for i in range(4):
		game.life.minute = float(i*4*1440+600)
		check(game.life.season() == i and game.life.stamp().begins_with(game.life.SEASONS[i]),"season "+str(i))
	game.life.minute = 16.0*1440
	check(game.life.available(game.life.nodes[0]),"resources regrow")
	game.life.inventory = [12,8,13,6]
	game.life.make(game,"camp")
	game.life.make(game,"reinforced")
	game.life.make(game,"cloak")
	game.life.pitch(game)
	check(game.life.gear.has("camp") and game.life.gear.has("reinforced") and game.life.gear.has("cloak") and game.life.camp.size() == 2,"camp and alternative combat preparation")
	game.life.make(game,"meal")
	game.life.satiety = 28.0
	game.life.eat()
	check(game.life.satiety == 72.0 and game.life.meals == 0,"cook and eat")
	game.take_hit(20.0,Vector3.FORWARD,0)
	check(game.life.wound > 0.0 and game.hp < 100.0,"damage wounds traveler")
	var injured: float = game.life.wound
	game.life.make(game,"dressing")
	check(game.life.wound < injured and game.hp == 100.0,"dressing heals wounds and HP")
	game.life.energy = 10.0
	game.life.rest(game,false)
	check(game.life.energy == 40.0,"camp rest")
	var before: float = game.life.minute
	game.life.rest(game,true)
	check(game.life.minute > before and game.life.energy == 100.0,"sleep advances clock and restores energy")
	game.life.tick(game,0.3,true,false)
	game.open_page(&"life")
	click(game,&"life_goal")
	click(game,&"trail")
	game.pages.mark_field.text = "渡口初次扎营"
	click(game,&"life_mark")
	check(game.life.entries.back().contains("渡口初次扎营") and game.life.trail.back().size() == 4,"trail and coordinate note")
	var save_ok: bool = game.save_game(false)
	check(save_ok and FileAccess.get_file_as_string(LEGACY) == legacy_payload,"V0.2 save preserves old slot")
	change_scene_to_file("res://world.tscn")
	await scene_changed
	game = current_scene
	check(game.has_saved and game.life.gear.has("reinforced") and game.life.camp.size() == 2 and not game.journey_goal_visible,"save reloads equipment, camp and free travel")
	check(game.life.entries.back().contains("渡口初次扎营") and not game.life.discoveries.is_empty(),"save reloads atlas and travel journal")
	print("WORLD LIFE CHECK count=",checks," failed=",failures.size())
	quit(0 if failures.is_empty() else 1)

func click(game: Node, action: StringName) -> void:
	if not game.pages.actions.has(action):
		check(false,"missing action "+String(action))
		return
	game.pages.actions[action].pressed.emit()

func check(passed: bool, label: String) -> void:
	checks += 1
	print("PASS " if passed else "FAIL ",label)
	if not passed:
		failures.append(label)
