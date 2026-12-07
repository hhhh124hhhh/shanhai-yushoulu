extends SceneTree

const Land = preload("res://landscape.gd")
const Field = preload("res://habitat.gd")
const BEFORE := "user://journey-world-v06.json"
const CURRENT := "user://journey-world-v08.json"
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if FileAccess.file_exists(BEFORE) or FileAccess.file_exists(CURRENT):
		push_error("Run in a fresh profile.")
		quit(1)
		return
	var fixture := {"version":1,"position":[0,18],"party":{},"seen":[],"claimed":[],"seals":[0],"active":-1,
		"life":{"profile":{"name":"芦昔"},"inventory":[16,16,12,9],"gear":{"staff":true}}}
	var legacy := JSON.stringify(fixture)
	var legacy_file := FileAccess.open(BEFORE,FileAccess.WRITE)
	legacy_file.store_string(legacy)
	legacy_file.close()
	change_scene_to_file("res://world.tscn")
	await scene_changed
	var game := current_scene
	var field: Field = game.habitat
	check(game.has_saved and game.life.profile.name == "芦昔" and field.reeds == 0,"V0.4 profile migrates with starting materials")
	check(field.sites.any(func(site: Dictionary) -> bool: return site.kind == "tree") and Field.TERRITORIES.size() == 19,"harvestable trees and wildlife territories registered in the map")
	game.resume_play()
	press(game,KEY_I)
	check(game.pages.current == &"life" and game.pages.actions.has(&"craft") and not game.pages.actions.has(&"life_sleep"),"inventory is separate from work and sleep")
	click(game,&"resume")
	press(game,KEY_O)
	check(game.pages.current == &"equipment" and game.pages.actions.has(&"station_equip_staff"),"O opens an interactive gear panel")
	click(game,&"resume")
	var bench := station(field,"bench")
	game.player.position = bench
	press(game,KEY_E)
	check(game.pages.current == &"site_bench","real workbench opens by proximity")
	click(game,&"recipe_axe")
	click(game,&"station_make_axe")
	check(field.task.get("action","") == "production" and not game.life.gear.has("axe") and not game.paused,"craft takes place after the panel closes")
	field.tick(1.1)
	check(game.life.gear.has("axe"),"craft debits materials and yields stone axe")
	var tree: Dictionary
	for spot in field.sites:
		if spot.kind == "tree" and spot.at.z > 5.0:
			tree = spot
			break
	game.player.position = tree.at+Vector3(0.16,0,0.1)
	game.target = null
	var wood: int = game.life.inventory[0]
	press(game,KEY_C)
	check(field.task.get("pose","") == "tree" and game.life.inventory[0] == wood,"C starts a real work action on a scenery tree")
	field.tick(0.81)
	check(game.life.inventory[0] == wood+4 and field.resin == 1 and not field.ready(tree),"wood and resin acquired, depleted site stays depleted")
	game.player.position = station(field,"bed")
	game.target = null
	game.life.energy = 42
	press(game,KEY_E)
	check(game.pages.current == &"site_bed","bed opens by E in 3D")
	click(game,&"station_rest")
	field.tick(0.8)
	check(game.life.energy == 72,"3D rest restores stamina")
	game.player.position = Land.grounded(Land.START)
	press(game,KEY_K)
	click(game,&"station_kiln")
	field.tick(0.9)
	check(game.frontier.at_workshop(),"construction at feet creates a physical workshop")
	game.party[0] = {"level":1,"xp":0,"bond":1}
	game.set_companion(0)
	game.player.position = bench
	game.companion.position = bench+Vector3.UP*0.1
	game.target = null
	game.life.minute = 1360.0
	press(game,KEY_E)
	click(game,&"station_commission")
	check(field.assigned.has("site") and field.partner_work_point().is_finite(),"partner commission reserves a real nearby source")
	click(game,&"resume")
	game.player.position = station(field,"bed")
	press(game,KEY_E)
	click(game,&"station_sleep")
	field.tick(1.1)
	check(game.life.day() == 1 and not field.assigned.is_empty() and game.life.minute >= field.assigned.ready,"sleep crosses midnight and matures the pending commission")
	check(game.save_game(false) and game.load_game() and not field.assigned.is_empty(),"ready unclaimed commission round-trips through the journey save")
	wood = game.life.inventory[0]
	field.claim_work()
	check(not field.assigned.is_empty() and game.life.inventory[0] == wood,"ready commission can only be claimed beside the chest")
	game.player.position = game.frontier.anchored()+Vector3(0.94,0,-0.27)
	press(game,KEY_E)
	check(game.pages.current == &"site_box","storage and completed work open on the chest")
	wood = game.life.inventory[0]
	click(game,&"station_claim")
	check(field.assigned.is_empty() and game.life.inventory[0] == wood+3,"earned work transfer clears its single batch")
	click(game,&"station_claim")
	check(game.life.inventory[0] == wood+3,"claiming twice cannot duplicate the batch")
	click(game,&"resume")
	game.player.position = Land.grounded(Vector3(20,0,-135))
	field.update_wildlife()
	var max_resident := field.residents.size()
	game.player.position = Land.grounded(Vector3(0,0,24))
	field.update_wildlife()
	check(max_resident < Field.TERRITORIES.size() and field.residents.size() > 0,"wildlife loads around the player and unloads by distance")
	check(game.save_game(false) and FileAccess.get_file_as_string(BEFORE) == legacy,"V0.6 saves separately")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CURRENT))
	check(data.habitat.known.tree == 1 and data.habitat.depleted.has(tree.id),"resource state persists in the new slot")
	print("VALLEY CHECKS count=",checks," failed=",failures)
	quit(0 if failures == 0 else 1)

func station(field: Field, kind: String) -> Vector3:
	for prop in field.stations:
		if prop.region == 0 and prop.kind == kind:
			return prop.node.global_position
	return Vector3.INF

func press(game: Node3D, code: int) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.physical_keycode = code
	game._input(event)

func click(game: Node3D, key: StringName) -> void:
	if game.pages.actions.has(key):
		game.pages.actions[key].pressed.emit()
	else:
		check(false,"button exists "+String(key))

func check(condition: bool, label: String) -> void:
	checks += 1
	print("PASS " if condition else "FAIL ",label)
	if not condition:
		failures += 1

