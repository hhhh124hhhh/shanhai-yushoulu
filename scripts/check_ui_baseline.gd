extends SceneTree

const Land = preload("res://landscape.gd")
const GAME = preload("res://world.tscn")

var game
var output := ""
var failures := 0
var checks := 0
var compare_only := false

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--evidence="):
			output = arg.trim_prefix("--evidence=")
	compare_only = "--before" in OS.get_cmdline_user_args()
	var test_save := "user://page-check-journey.json"
	if FileAccess.file_exists(test_save):
		push_error("UI baseline requires an unused page-check save slot.")
		quit(1)
		return
	game = GAME.instantiate()
	root.add_child(game)
	set_meta(&"page_test",true)
	await capture("01-title")
	game.open_page(&"settings")
	await capture("02-settings")
	if not compare_only:
		var slider := game.pages.view.find_children("*","HSlider",true,false)[0] as HSlider
		expect(slider.has_focus(),"settings initially focuses the volume slider")
		expect(slider.get_theme_icon("grabber").get_size() == Vector2(15,15),"volume uses the themed grabber")
		var readout: Label = game.pages.menu_body.get_child(3).get_child(1)
		expect(readout.size.x > 20.0 and readout.size.y < 40.0,"volume percentage has room on one line")
	game.open_page(&"create")
	await capture("03-creator")
	var options: Array[Node] = game.pages.view.find_children("*","OptionButton",true,false)
	if not options.is_empty():
		var choice := options[0] as OptionButton
		if not compare_only:
			expect(choice.get_theme_icon("arrow").get_size() == Vector2(12,8),"creator dropdown uses the themed arrow")
		if DisplayServer.get_name() != "headless":
			choice.show_popup()
			await capture("03-creator-options")
			choice.get_popup().hide()
	if not compare_only:
		expect(game.pages.name_field.has_focus(),"character creator initially focuses the name")
		expect(game.pages.name_field.get_theme_color("caret_color") == Color("#ebc584"),"creator name field uses the shared theme")
	game.open_page(&"confirm")
	await capture("04-restart-confirm")
	game.resume_play()
	for i in 8:
		await process_frame
	game.life.satiety = 78
	game.life.inventory = [10,7,8,7]
	game.life.gear.staff = true
	game.life.gear.sling = true
	game.party[0] = {"level":1,"xp":0,"bond":1}
	game.seen[0] = true
	for page in [&"pause",&"life",&"equipment",&"craft",&"construction",&"roster",&"journal",&"trail"]:
		game.open_page(page)
		await capture(String(page))
	game.open_page(&"guide")
	await capture("guide")
	game.open_page(&"roster")
	game.page_action(&"roster_0")
	await capture("roster-owned")
	game.open_page(&"craft")
	game.page_action(&"recipe_seal")
	await capture("craft-seal")
	for station in game.habitat.stations:
		if station.region == 0 and station.kind in ["bench","fire"]:
			game.player.position = Land.grounded(station.node.global_position+Vector3.BACK*0.9)
			game.open_page(StringName("site_"+station.kind))
			await capture("site_"+station.kind)
			if station.kind == "fire":
				if not compare_only:
					await test_quantity()
				game.life.inventory[0] = 0
				game.life.inventory[3] = 0
				game.open_page(&"site_fire")
				await capture("site_fire-insufficient")
				if not compare_only:
					expect(game.pages.actions[&"station_make_meal"].disabled,"missing materials disable cooking")
				game.life.inventory = [10,7,8,7]
	game.frontier.workshop = [game.player.position.x,game.player.position.z-0.9]
	game.frontier.update_markers()
	game.frontier.job = "char"
	game.frontier.batch_started = game.life.minute-7.0
	game.frontier.ready_at = game.life.minute+8.0
	for page in [&"workshop",&"site_kiln",&"site_box",&"site_bed"]:
		game.open_page(page)
		await capture(String(page))
	game.open_page(&"pause")
	game.page_action(&"save")
	expect(game.has_saved,"pause menu saves the active journey")
	await capture("pause-saved")
	game.open_page(&"title")
	expect(game.pages.actions.has(&"continue"),"saved title offers Continue")
	await capture("title-saved")
	game.page_action(&"continue")
	expect(not game.paused,"Continue resumes the journey")
	if FileAccess.file_exists(test_save):
		expect(DirAccess.remove_absolute(test_save) == OK,"temporary save is removed")
	print("UI BASELINE %d/%d" % [checks-failures,checks])
	quit(int(failures > 0))

func test_quantity() -> void:
	var stepper = game.pages.view.find_child("QuantityStepper",true,false)
	expect(is_instance_valid(stepper),"hearth uses the shared quantity stepper")
	if not is_instance_valid(stepper):
		return
	expect(stepper.decrease.disabled and not stepper.increase.disabled,"lower bound disables decrease")
	stepper.increase.pressed.emit()
	expect(game.pages.workshop_quantity == 2,"increase updates the submitted quantity")
	stepper.entry.text = "99"
	stepper.entry.text_submitted.emit("99")
	expect(stepper.value == 5 and stepper.increase.disabled,"typed quantity clamps and disables increase")
	stepper.entry.text = "abc"
	stepper.entry.text_submitted.emit("abc")
	expect(stepper.entry.text == "5","invalid input preserves the current quantity")
	stepper.entry.text = "2"
	stepper.entry.text_submitted.emit("2")
	stepper.entry.grab_focus()
	await capture("site_fire-quantity-focus")
	stepper.value = 1

func capture(name: String) -> void:
	for i in 6:
		await process_frame
	await create_timer(0.19).timeout
	if not compare_only:
		var viewport_size := root.get_visible_rect().size
		var panel: PanelContainer = game.pages.panel
		var rect := panel.get_global_rect()
		expect(rect.position.x >= 0 and rect.end.x <= viewport_size.x+1,name+" panel fits horizontally")
		expect(rect.position.y >= 0 and rect.end.y <= viewport_size.y+1,name+" panel fits vertically")
		var body: VBoxContainer = game.pages.menu_body
		var scroll: ScrollContainer = game.pages.scroll
		expect(body.get_global_rect().end.x <= scroll.get_global_rect().end.x+1,name+" body fits the scroll viewport")
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var path := output.path_join(name+".png")
	expect(root.get_texture().get_image().save_png(path) == OK,"saved "+path)

func expect(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)
