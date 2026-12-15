extends SceneTree

const SCENE := "res://world.tscn"
const Land = preload("res://landscape.gd")
const SAVE := "user://page-check-journey.json"
const SETTINGS := "user://page-check-settings.cfg"

func _initialize() -> void:
	call_deferred("run_check")

func run_check() -> void:
	if FileAccess.file_exists(SAVE) or FileAccess.file_exists(SETTINGS):
		stop("Page check requires a fresh test profile")
		return
	set_meta(&"page_test",true)
	set_meta(&"test_title_flow",true)
	change_scene_to_file(SCENE)
	await scene_changed
	var game := current_scene
	if not expect(game.pages.current == &"title" and not game.pages.actions.has(&"continue"),"fresh title"):
		return
	click(&"guide")
	if not expect(game.pages.current == &"guide","guide from title"):
		return
	click(&"back")
	click(&"settings")
	game.pages.volume_changed.emit(42.0)
	var config := ConfigFile.new()
	if not expect(config.load(SETTINGS) == OK and config.get_value("audio","volume") == 42.0,"saved sound setting"):
		return
	click(&"back")
	click(&"new")
	await scene_changed
	game = current_scene
	if not expect(not game.paused and game.player.position.distance_to(Land.grounded(Land.START)) < 0.01,"first journey resumes"):
		return
	game.fruit = 1
	game.toggle_pause()
	click(&"save")
	var previous := FileAccess.get_file_as_string(SAVE)
	click(&"journal")
	if not expect(game.pages.current == &"journal","journal from pause"):
		return
	click(&"back")
	click(&"new")
	if not expect(game.pages.current == &"confirm","restart asks confirmation"):
		return
	click(&"back")
	if not expect(game.pages.current == &"pause" and game.fruit == 1 and previous == FileAccess.get_file_as_string(SAVE),"cancel keeps state and save"):
		return
	click(&"title")
	await scene_changed
	game = current_scene
	if not expect(game.pages.current == &"title" and game.pages.actions.has(&"continue"),"return to title with save"):
		return
	click(&"guide")
	click(&"practice")
	await scene_changed
	game = current_scene
	if not expect(game.practice and not game.paused and game.party.size() == 3 and game.beasts.size() == 1 and game.beasts[0].id == 8,"practice starts at guardian with three partners"):
		return
	game.take_hit(130.0,Vector3.FORWARD,2)
	if not expect(game.pages.current == &"failure","practice defeat offers rematch"):
		return
	click(&"practice")
	await scene_changed
	game = current_scene
	if not expect(game.practice and game.hp == 100.0 and game.beasts[0].hp == 185.0,"practice rematch resets the fight"):
		return
	game.damage(game.beasts[0],200.0,Vector3.FORWARD,1.25)
	await create_timer(2.30).timeout
	if not expect(game.pages.current == &"complete" and game.pages.actions.has(&"practice"),"practice victory offers another fight"):
		return
	click(&"title")
	await scene_changed
	game = current_scene
	if not expect(not game.practice and previous == FileAccess.get_file_as_string(SAVE),"practice preserves campaign save"):
		return
	click(&"continue")
	if not expect(not game.paused and game.fruit == 1,"continue restores progress"):
		return
	game.toggle_pause()
	click(&"new")
	click(&"restart")
	await scene_changed
	game = current_scene
	var fresh = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not expect(not game.paused and game.fruit == 4 and game.party.is_empty() and fresh.fruit == 4 and not fresh.victory,"confirmed restart replaces progress"):
		return
	game.take_hit(130.0,Vector3.FORWARD,0)
	if not expect(game.pages.current == &"failure" and game.paused,"defeat opens retry page"):
		return
	click(&"retry")
	if not expect(not game.paused and game.hp == 100.0,"checkpoint retry restores health"):
		return
	game.victory = true
	game.attune(3)
	if not expect(game.pages.current == &"complete" and game.seals.has(3),"completion page"):
		return
	click(&"resume")
	if not expect(not game.paused and game.victory,"continue exploring after completion"):
		return
	print("PAGES PASS: fresh title, guide, settings persistence, journal, save, continue, cancel, confirmed restart, defeat retry, completion and isolated guardian practice")
	quit()

func click(action: StringName) -> void:
	var button: Button = current_scene.pages.actions[action]
	button.pressed.emit()

func expect(condition: bool, context: String) -> bool:
	if not condition:
		stop(context)
	return condition

func stop(reason: String) -> void:
	push_error(reason)
	quit(1)
