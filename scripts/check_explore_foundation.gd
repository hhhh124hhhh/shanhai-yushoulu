extends SceneTree

# Linux: XDG_DATA_HOME="$(mktemp -d)/shanhai-foundation" godot --headless --path . --script res://scripts/check_explore_foundation.gd
# Use the actual world slot, not page_test, which disables Habitat/Life/Frontier.
# Synthetic fixture: cc810e6e064ed7fff354b1ddd4fb8521da47a1b9, save_game(false),
# six distinct level/xp/bond triples, checkpoint 5, one claim and a trail note.
const V1 := '{"active":4,"checkpoint":5,"claimed":[8],"contract_slips":{},"expedition":{"entered":[],"lake_attuned":false,"opened_thorn":false},"field":{"evidence":{},"weapon":"staff"},"frontier":{"cache":[0,0,0,0],"charcoal":0,"dug":{},"iron":0,"job":"","ore":0,"ready":0.0,"roofed":false,"sharp":0,"started":0.0,"surveyed":{},"workshop":[]},"fruit":9,"habitat":{"assigned":{},"depleted":{},"known":{},"quartz":0,"reeds":0,"resin":0,"shale":0,"wildlife":{}},"hp":71.0,"jade_seals":0,"life":{"camp":[],"discoveries":{},"energy":100.0,"entries":[],"gear":{},"inventory":[0,0,0,0],"lamp":false,"meals":0,"minute":480.0,"picked":{},"profile":{"body":0,"breadth":0.0,"coat":0,"eyes":0,"face":0,"hair":0,"hair_color":0,"iris":0,"name":"旅人","skin":0,"stature":0.0},"satiety":100.0,"trail":[],"wound":0.0},"party":{"0":{"bond":2,"level":2,"xp":1},"1":{"bond":6,"level":3,"xp":4},"2":{"bond":10,"level":4,"xp":7},"3":{"bond":14,"level":5,"xp":10},"4":{"bond":18,"level":6,"xp":13},"5":{"bond":22,"level":7,"xp":16}},"position":[-22.0,-162.0],"seals":[0,1,2,3,4,5],"seen":[0,1,2,3,4,5],"show_goal":true,"studies":{"observed":[],"orders":{},"tracked":-1,"trained":[]},"tokens":17,"use_jade_seal":false,"valley":{"notes":[1],"opened_stone":false,"rode_fox":false,"routes":0},"version":1,"victory":false}'
const SLOT := "user://journey-world-v08.json"
const Abilities = preload("res://beast_capabilities.gd")
const Terrain = preload("res://valley_topography.gd")
const Land = preload("res://landscape.gd")
const Routes = preload("res://valley_routes.gd")
var game
var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, detail: String) -> void:
	print(("PASS " if ok else "FAIL ") + detail)
	if ok:
		passed += 1
	else:
		failed += 1

func run() -> void:
	var profile := OS.get_environment("XDG_DATA_HOME").simplify_path()
	if not profile.ends_with("/shanhai-foundation") or not OS.get_user_data_dir().begins_with(profile+"/") or FileAccess.file_exists(SLOT):
		push_error("Run with a fresh XDG_DATA_HOME=$(mktemp -d)/shanhai-foundation")
		quit(2)
		return
	var file := FileAccess.open(SLOT,FileAccess.WRITE)
	file.store_string(V1)
	file.close()
	print("V1 fixture SHA256 ",FileAccess.get_sha256(SLOT))
	change_scene_to_file("res://world.tscn")
	await scene_changed
	game = current_scene
	if not game.pages.actions.has(&"continue"):
		push_error("R7 save did not reach Continue")
		quit(1)
		return
	game.pages.actions[&"continue"].pressed.emit()
	while game.preparing_camera:
		await process_frame
	check(not game.paused and game.has_saved and game.life != null and game.habitat != null,"Continue from R7 world slot with full gameplay enabled")
	check(game.party.size() == 6 and game.active == 4 and game.companion.kind == 4 and not game.mounted,"six partners and active turtle restored on foot")
	var names := ["烛尾狐","听岚鹿","裂碑狰","丹鬃驳","鉴渊旋龟","建木白泽"]
	for kind in 6:
		var row: Dictionary = game.party.get(kind,{})
		check(game.Beast.NAMES[kind] == names[kind] and row == {"level":kind+2,"xp":3*kind+1,"bond":4*kind+2},"v1 species %d: %s + progression" % [kind,names[kind]])
	check(game.claimed.has(8) and game.checkpoint == 5 and game.seals.size() == 6 and game.journey.trail_notes.has(1),"checkpoint, seals, encounter and trace retained")
	check(game.fruit == 9 and game.tokens == 17 and game.hp == 71 and game.explore_cd == 0,"old inventory restored and transient exploration timer reset")
	check(game.player.position.distance_to(Land.ground(-22,-162)) < 0.01,"safe old position preserved")
	game.set_physics_process(false)
	await process_frame
	await test_dispatch()
	await test_terrain()
	test_roundtrip()
	await process_frame
	await process_frame
	print("EXPLORE FOUNDATION ",passed," passed / ",failed," failed")
	quit(0 if failed == 0 else 1)

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)

# Only setup is staged. Every tested F/R/Q goes through the viewport and actual input handler.
func stage(kind: int, at: Vector3, mounted: bool) -> void:
	game.target = null
	game.imminent_threat = null
	game.player.position = Land.grounded(at)
	game.set_companion(kind)
	if mounted:
		game.companion.position = game.player.position
		game.companion.rotation.y = 0
		game.mounted = true
		game.rider_blend = 1.0
	game.skill_cd = 0.0
	game.explore_cd = 0.0
	# Give deferred contact-shadow registration a frame before swapping again.
	await process_frame

func expect_action(state: StringName, action: StringName, kind: int) -> void:
	var result: Dictionary = game.evaluate_f_action()
	game.update_hud()
	check(result.state == state and result.action_id == action and result.required_kind == kind,"%s / %s; got %s" % [action,state,result])
	if state != &"NONE":
		check(not result.hint.is_empty() and game.hud.target_panel.visible and (game.hud.tip.text == result.hint or (game.hud.explore_hint.visible and game.hud.explore_hint.text == result.hint)),"HUD matches query: "+result.hint)
	if state == &"WRONG_BEAST":
		check(result.required_name == game.Beast.NAMES[kind] and result.required_name in result.hint,"wrong partner hint names required species")
	if state == &"COOLDOWN":
		check(is_equal_approx(result.remaining,game.explore_cd),"explore cooldown reports remaining seconds")

func combat_fallback(state: String) -> void:
	var before: float = game.explore_cd
	game.target = game.beasts[0]
	var origin: Vector3 = game.target.position
	game.target.position = Land.grounded(game.player.position+Vector3.RIGHT*6.5)
	key(KEY_F)
	check(game.skill_cd > 0 and game.combat.ally_target == game.target and is_equal_approx(before,game.explore_cd),state+": F accepted by combat only")
	game.target.position = origin
	game.target = null

func test_dispatch() -> void:
	var stone: Vector3 = game.journey.STONE_GATE + Vector3.BACK*2.5
	var thorn: Vector3 = game.expedition.thorn.global_position + Vector3.BACK*3
	await stage(0,Land.START,false)
	expect_action(&"NONE",&"",-1)
	combat_fallback("no target for exploration")
	await stage(0,stone,false)
	expect_action(&"WRONG_BEAST",&"break_stone",2)
	combat_fallback("wrong stone species")
	await stage(2,stone,false)
	expect_action(&"NEED_MOUNT",&"break_stone",2)
	combat_fallback("on-foot zheng")
	await stage(2,stone,true)
	game.explore_cd = 1.25
	expect_action(&"COOLDOWN",&"break_stone",2)
	combat_fallback("stone cooling")
	check(not game.journey.opened_stone,"blocked F never changes the stone")
	await stage(2,stone,true)
	game.skill_cd = 1.5
	expect_action(&"READY",&"break_stone",2)
	key(KEY_F)
	check(game.journey.opened_stone and game.explore_cd == 2 and game.skill_cd == 1.5,"stone opens while combat cools; 2s independent exploration cooldown")
	game.skill_cd = 0
	combat_fallback("immediately after stone")
	await stage(2,thorn,true)
	expect_action(&"WRONG_BEAST",&"break_thorn",3)
	combat_fallback("wrong thorn species")
	await stage(3,thorn,false)
	var fruit: int = game.fruit
	var tokens: int = game.tokens
	expect_action(&"READY",&"break_thorn",3)
	game.target = game.beasts[0]
	var origin: Vector3 = game.target.position
	game.target.position = Land.grounded(thorn+Vector3.RIGHT*6.5)
	key(KEY_F)
	check(game.expedition.opened_thorn and not game.expedition.thorn.visible and is_equal_approx(game.explore_cd,3.6) and game.skill_cd == 0,"ready on-foot thorn action wins over available combat")
	key(KEY_F)
	check(game.skill_cd > 0 and game.fruit == fruit+2 and game.tokens == tokens+1,"thorn rewards exactly once, next F casts combat art")
	game.target.position = origin
	game.target = null

func test_roundtrip() -> void:
	check(game.save_game(false,"foundation_check"),"write v1 after exploration")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SLOT))
	# Only the first thorn opening changes progression: (L5, 10/15, 14) + 6 XP / 2 bond.
	var expected: Dictionary = JSON.parse_string(V1).party
	expected["3"] = {"level":6.0,"xp":1.0,"bond":16.0}
	check(data.version == 1 and not data.has("explore_cd") and not data.has("skill_cd") and data.party == expected,"v1: only Bo earns the thorn bonus, no serialized cooldowns")
	game.journey.opened_stone = false
	game.expedition.opened_thorn = false
	game.explore_cd = 2.5
	check(game.load_game() and game.journey.opened_stone and game.expedition.opened_thorn and game.explore_cd == 0,"reload restores both openings without cooldown leakage")

func test_terrain() -> void:
	var gap := Routes.EMBER_GAP
	var deep := Terrain.RESONANCE
	var north := Vector3(10,0,-33)
	check(Terrain.depth(north,Land) > 0.42 and Terrain.jianhu_depth(deep,Land) > 0.42,"distinct deep probes: roadside pond %.3f, southern seal %.3f" % [Terrain.depth(north,Land),Terrain.jianhu_depth(deep,Land)])
	for kind in range(-1,6):
		var fox := Abilities.can_traverse(kind,&"ember_path",true)
		var deer := Abilities.can_traverse(kind,&"headwind_slope",true)
		var turtle := Abilities.can_traverse(kind,&"jianhu_water",true)
		check((fox == (kind == 0)) and (deer == (kind == 1)) and (turtle == (kind == 4)) and not Abilities.can_traverse(kind,&"jianhu_water",false),"terrain whitelist %d" % kind)
		check((Routes.constrain(gap+Vector3.BACK,gap+Vector3.FORWARD,fox) == gap+Vector3.FORWARD) == fox,"ember path gate %d" % kind)
		var shore := Vector3(10,0,-22)
		check(Terrain.keep_to_bank(shore,north,Land,kind) != north and Terrain.keep_to_bank(north,shore,Land,kind) == shore,"old tarn denies entry, permits retreat %d" % kind)
		shore = Vector3(-30,0,-163)
		check((Terrain.keep_to_bank(shore,deep,Land,kind) == deep) == turtle and Terrain.keep_to_bank(deep,shore,Land,kind) == shore,"only mounted turtle crosses southern deep water; retreat allowed %d" % kind)
	await stage(1,Vector3(-24,0,-163),false)
	for step in 160:
		var at: Vector3 = game.player.position
		var next: Vector3 = game.combat.player_move(at,at+Vector3.FORWARD*0.1,false)
		game.player.position = Land.grounded(Terrain.keep_to_bank(at,next,Land))
		if game.Interactions.shrine_at(game) == 5:
			break
	check(game.Interactions.shrine_at(game) == 5 and Terrain.can_stand(game.player.position,Land),"main-route shrine 5 remains accessible on foot from north: "+str(game.player.position))
	await stage(4,deep,true)
	check(game.expedition.travel_modifier(game,Vector3.FORWARD) > 1,"ridden turtle has lake traversal bonus")
	key(KEY_R)
	check(game.mounted and not game.boarding() and "无法下鞍" in game.toast_message and "岸边" in game.toast_message,"R blocked in deep water with explicit feedback")
	key(KEY_Q)
	check(game.mounted and not game.boarding() and game.active == 4 and game.queued_partner == -1,"Q cannot bypass deep-water dismount")
	check(game.save_game(false,"deep_water_load_test") and game.load_game() and Terrain.can_stand(game.player.position,Land),"underwater save restores at standable shore: "+str(game.player.position))
	await stage(4,Vector3(-28,0,-196.5),true)
	key(KEY_R)
	check(game.boarding() and not game.board_up,"R begins dismount on south bank: "+game.toast_message)
	if game.boarding():
		for tick in 45:
			if game.boarding():
				game.advance_boarding(1.0/60.0)
	check(not game.boarding() and not game.mounted and Terrain.can_stand(game.player.position,Land),"safe landing complete at "+str(game.player.position))
