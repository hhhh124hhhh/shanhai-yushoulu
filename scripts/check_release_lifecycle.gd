extends SceneTree

const World = preload("res://world.tscn")
const Life = preload("res://world_life.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(passed: bool, label: String) -> void:
	checks += 1
	failures += int(not passed)
	print("PASS " if passed else "FAIL ",label)

func run() -> void:
	var game = World.instantiate()
	root.add_child(game)
	if FileAccess.file_exists(game.save_path()):
		push_error("Use a fresh test profile.")
		quit(2)
		return
	game.resume_play()
	var life: Life = game.life
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_RIGHT
	mouse.pressed = true
	var was_captured: bool = game.capture_on
	game._input(mouse)
	check(game.capture_on != was_captured,"right button toggles camera capture")
	if not game.capture_on:
		game._input(mouse)
	var yaw: float = game.yaw
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(72,0)
	game._input(motion)
	check(is_equal_approx(game.yaw,yaw-0.288),"captured mouse delta alters the actual camera yaw")
	life.satiety = 0.1
	life.energy = 60.0
	game.hp = 75.0
	life.tick(game,2.0,false,false)
	check(life.hungry() and not life.can_sprint() and game.hp < 74.0,"starvation stops sprint and drains actual HP")
	game.hp = 5.0
	life.tick(game,10.0,false,false)
	check(game.hp == 0.0,"starvation drains HP to zero without a survival floor")
	game.collapse()
	check(game.pages.current == &"failure","starvation collapse enters the failure page")
	game.page_action(&"retry")
	check(game.hp == 100.0 and not game.paused and life.satiety == Life.RETRY_SATIETY,"retry after starvation restores two-thirds satiety")
	life.satiety = 20.0
	life.inventory[3] = 2
	life.eat()
	check(life.can_sprint() and life.inventory[3] == 1 and life.satiety == 34.0,"one berry immediately restores sprint eligibility")
	var day := life.day()
	var minute := life.minute
	for step in 240:
		life.tick(game,10.0,false,false)
	check(life.day() >= day+3 and is_equal_approx(life.minute,minute+5280.0),"continuous simulation crosses three day boundaries")
	check(life.satiety == 0.0,"extended starvation clamps satiety to zero")
	life.energy = 0.0
	life.wound = 60.0
	minute = life.minute
	life.rest(game,true)
	check(life.minute >= minute+360.0 and life.energy > 0.0 and life.energy < 30.0,"hungry sleep advances time and permits limited stamina recovery")
	check(game.hp == 0.0 and life.wound == 60.0,"unfed sleep cannot restore health or erase wounds")
	life.satiety = 12.0
	life.rest(game,true)
	check(game.hp == 21.0 and life.wound == 44.0 and life.satiety == 0.0,"half the sleep cost grants half the HP and wound recovery")
	life.profile.name = "审计旅人"
	life.gear.staff = true
	life.inventory = [5,4,3,2]
	game.fruit = 8
	game.tokens = 1
	for retry in 3:
		life.satiety = 0.0 if retry == 0 else 62.0
		life.energy = 2.0 if retry == 0 else 81.0
		life.wound = 90.0 if retry == 0 else 0.0
		var expected_satiety := maxf(life.satiety,Life.RETRY_SATIETY)
		var expected_energy := maxf(life.energy,Life.RETRY_ENERGY)
		minute = life.minute
		game.hp = 1.0
		game.take_hit(9.0,Vector3.ZERO,0)
		var expected_wound := minf(life.wound,Life.RETRY_WOUND)
		check(game.pages.current == &"failure", "lethal hit enters failure %d" % retry)
		game.page_action(&"retry")
		check(game.hp == 100.0 and not game.mounted and not game.boarding() and not game.paused,"retry restores a controllable traveler %d" % retry)
		check(life.minute == minute+Life.RETRY_MINUTES and life.satiety == expected_satiety and life.energy == expected_energy and life.wound == expected_wound,"retry applies bounded recovery once %d" % retry)
		check(game.tokens == 3 and game.fruit == 8 and life.inventory == [5,4,3,2],"retry preserves stock with a fixed seal floor %d" % retry)
		var snapshot = JSON.parse_string(FileAccess.get_file_as_string(game.save_path()))
		check(snapshot is Dictionary and snapshot.get("life",{}).get("minute",0) == life.minute,"retry commits post-recovery state %d" % retry)
	var expected := life.pack().duplicate(true)
	game.queue_free()
	await process_frame
	game = World.instantiate()
	root.add_child(game)
	check(game.has_saved and game.life.profile.name == "审计旅人" and game.life.minute == expected.minute,"Continue loads the same traveler and world time")
	check(game.life.satiety == expected.satiety and game.life.energy == expected.energy and game.life.wound == expected.wound and game.hp == 100.0,"reload preserves retry results without replaying recovery")
	print("RELEASE LIFECYCLE checks=",checks," failures=",failures)
	quit(int(failures > 0))
