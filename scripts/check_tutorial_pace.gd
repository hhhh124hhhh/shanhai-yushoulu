extends "res://scripts/check_gameplay_regressions.gd"

# Drives the two-minute ladder with real input, the way a judge at the booth
# would: walk, gather, craft, fight the fox down, bond, ride. The number that
# matters is the ladder's own clock, so this script fails if the loop is honest
# but slow.

const LIMIT := 120.0

var capture := ""
var dumping := false
var frames := 0

func _run() -> void:
	capture = capture_dir()
	if not capture.is_empty():
		DirAccess.make_dir_recursive_absolute(capture)
		physics_frame.connect(dump_frame)
	if FileAccess.file_exists(SAVE):
		push_error("A fresh test profile is required.")
		quit(2)
		return
	await open_title()
	dumping = not capture.is_empty()
	if not check(not game.pages.actions.has(&"tutorial"),"the legacy ladder stays off the formal title"):
		await report()
		return
	await enter_ladder()
	var opened := await wait_line("教学 1/6")
	if not check(opened and is_instance_valid(game.tutorial),"ladder opens on the walking rung"):
		await report()
		return
	await glide(L.START+Vector3(0,0,16),1.5,60)
	if not await rung(1,"walking away opens the ladder"):
		await report()
		return
	await harvest()
	if not await rung(2,"gathering enough stock for a staff"):
		await report()
		return
	await forge()
	if not await rung(3,"the bag crafts the first walking staff"):
		await report()
		return
	await brawl()
	if not await rung(4,"the lesson fox is worn down to a bondable state"):
		await report()
		return
	if not await await_bond():
		await report()
		return
	if not await rung(5,"E sets the seal on the lesson fox"):
		await report()
		return
	if not check(await board(),"the bonded fox accepts a saddle"):
		await report()
		return
	await ride_out()
	if not await rung(6,"riding out closes the ladder"):
		await report()
		return
	var clock: float = game.tutorial.clock
	print("TUTORIAL METRIC ",JSON.stringify({"rung_clock_s":clock,"done":game.tutorial.done,
		"hp":game.hp,"staff":game.life.gear.has("staff"),"fox":game.party.has(0),"mounted":game.mounted}))
	check(game.tutorial.done and clock <= LIMIT,"the whole ladder fits inside two minutes")
	await report()

# A rendered window needs a few seconds of intro before the objective line is
# written, so the harness waits for the ladder text instead of counting frames.
# The windowed run is the only way to see the real pixels, and a desktop capture
# gets buried under whatever else is open, so the harness writes the rendered
# viewport out itself and ffmpeg stitches it afterwards.
func capture_dir() -> String:
	for value in OS.get_cmdline_user_args():
		if value.begins_with("--capture="):
			return value.trim_prefix("--capture=")
	return ""

func dump_frame() -> void:
	if not dumping:
		return
	frames += 1
	if frames % 2 != 0 or not is_instance_valid(game):
		return
	var image: Image = game.get_viewport().get_texture().get_image()
	image.save_jpg(capture+"/f%06d.jpg" % int(frames/2))

func wait_line(needle: String) -> bool:
	for i in range(300):
		if is_instance_valid(game) and is_instance_valid(game.tutorial) and game.hud.objective.text.contains(needle):
			return true
		await ticks(1)
	print("LINE WAIT stuck toast=",game.hud.toast.text," objective=",game.hud.objective.text)
	return false

func enter_ladder() -> void:
	await ticks(4)
	set_meta(&"legacy_ladder_probe",true)
	game.page_action(&"tutorial")
	remove_meta(&"legacy_ladder_probe")
	# reload_current_scene fires scene_changed inside key()'s own tick window, so
	# waiting on that signal afterwards deadlocks the harness on a signal that has
	# already been emitted. Poll for the reloaded world instead.
	for i in range(180):
		await process_frame
		if is_instance_valid(current_scene) and current_scene.get("tutorial") != null:
			break
	await ticks(8)
	game = current_scene

func rung(to: int, label: String) -> bool:
	for i in range(1400):
		if game.tutorial.index >= to:
			print("LADDER rung ",to," at ",game.tutorial.clock,"s")
			return check(true,label)
		await physics_frame
	print("LADDER STATE ",JSON.stringify({"clock":game.tutorial.clock,"wood":int(game.life.inventory[0]),
		"stone":int(game.life.inventory[1]),"staff":game.life.gear.has("staff"),"hp":game.hp,
		"fox_at":[game.tutorial.lesson_spot().x,game.tutorial.lesson_spot().z],
		"blocked":game.life.blocked(game),
		"weak":game.tutorial.weak(),"ridden":game.tutorial.ridden}))
	return check(false,label+" · stuck on rung "+str(game.tutorial.index+1))

func glide(at: Vector3, reach: float, tries: int) -> void:
	for i in tries:
		if range_to(at) <= reach:
			return
		await steer(at-game.player.position,16)

# The second rung is a bare-hand pick-up, not a harvest: the red-leaf tree and the
# vein want a stone axe and a pick the traveler does not own yet, so the harness
# aims at the branch and the pebble lying around the camp.
func harvest() -> void:
	for attempt in range(10):
		if int(game.life.inventory[0]) >= 2 and int(game.life.inventory[1]) >= 1:
			return
		var spot: Dictionary = nearest_stock()
		if spot.is_empty():
			await glide(L.START,1.0,20)
			continue
		await glide(spot.at,2.0,30)
		await key(KEY_C,4)
		await ticks(12)

func nearest_stock() -> Dictionary:
	var best := 999.0
	var result: Dictionary = {}
	for spot in game.life.nodes:
		if int(spot.kind) > 1 or not game.life.available(spot):
			continue
		var gap: float = game.player.position.distance_to(spot.at)
		if gap < best:
			best = gap
			result = spot
	return result

# In the world build the pack page is a tab set: I opens 行囊, the 野外手作 tab
# carries the recipes, and the staff rides under station_make_staff, which resumes
# play and starts field crafting. That is the same two clicks a judge makes.
func forge() -> void:
	await key(KEY_I,3)
	await ticks(10)
	if not await pick(&"craft"):
		return
	if not await pick(&"station_make_staff"):
		return
	await ticks(80)

func pick(key: StringName) -> bool:
	for i in range(20):
		var button: Button = game.pages.actions.get(key)
		if is_instance_valid(button):
			button.grab_focus()
			await ticks(4)
			await key(KEY_ENTER)
			await ticks(6)
			return true
		await ticks(4)
	return check(false,"the craft panel offers "+String(key))

# The tutorial fox can retreat uphill. Close the distance between swings
# instead of repeatedly attacking just inside the broad aim-assist radius.
func brawl() -> void:
	var fox := lesson_fox()
	if not is_instance_valid(fox):
		return
	await glide(Vector3(-3.05,0,9.85),0.8,20)
	var flank := 1.0
	var stalled := 0
	for i in 110:
		if game.tutorial.weak() or game.hp <= 0.0:
			return
		var offset: Vector3 = fox.position-game.player.position
		if range_to(fox.position) > 1.52:
			var before: Vector3 = game.player.position
			var approach := offset.rotated(Vector3.UP,flank*0.84) if stalled > 1 else offset
			await steer(approach,7)
			stalled = 0 if game.player.position.distance_squared_to(before) > 0.016 else stalled+1
			if stalled > 4:
				flank = -flank
				stalled = 2
		elif fox.windup > 0.06 and fox.windup < 0.21 and game.dodge_cd <= 0.0:
			await key(KEY_SPACE)
		elif game.attack_cd <= 0.0:
			var contacts: int = game.combat.staff_contacts
			await key(KEY_J)
			await ticks(28)
			if game.combat.staff_contacts == contacts:
				await steer(offset.rotated(Vector3.UP,flank*0.62),4)
				flank = -flank
		else:
			await ticks(5)

func await_bond() -> bool:
	var fox := lesson_fox()
	for i in range(240):
		if game.party.has(0):
			return true
		if not is_instance_valid(fox):
			break
		var gap := range_to(fox.position)
		if game.contract != null and game.contract.active():
			if game.contract.age >= 0.65 and not game.contract.answered:
				await key(KEY_E)
			else:
				await ticks(3)
		elif game.hud.tip.text.begins_with("E") and game.hud.tip.text.contains("结契"):
			await key(KEY_E)
		elif gap > 3.2:
			await steer(fox.position-game.player.position,6)
		elif fox.windup > 0.10 and game.dodge_cd <= 0.0:
			await key(KEY_SPACE)
		else:
			await ticks(3)
	return check(false,"E sets the seal on the lesson fox")

func lesson_fox() -> Node3D:
	for actor in game.beasts:
		if actor.id == 0:
			return actor
	return null

func ride_out() -> void:
	var start: Vector3 = game.player.position
	var road := Vector3(-3.5,0.0,start.z+0.7)
	var exit := Vector3(-4.5,0.0,start.z-12.0)
	for i in range(100):
		if game.tutorial.done:
			return
		var next := road if i < 13 and range_to(road) > 0.9 else exit
		await steer(next-game.player.position,7)

func report() -> void:
	print("TUTORIAL CHECKS count=",checks," passed=",not failed)
	quit(1 if failed else 0)
