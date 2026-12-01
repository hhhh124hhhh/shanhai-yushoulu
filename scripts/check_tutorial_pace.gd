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
	if not check(game.pages.actions.has(&"tutorial"),"title offers the two-minute ladder"):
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
	var button: Button = game.pages.actions.get(&"tutorial")
	button.grab_focus()
	await key(KEY_ENTER)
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
# play and starts a 0.68 s field craft. That is the same two clicks a judge makes.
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

func brawl() -> void:
	for i in range(600):
		if game.tutorial.weak() or game.hp <= 0.0:
			return
		var fox: Vector3 = game.tutorial.lesson_spot()
		if range_to(fox) > 3.1:
			await steer(fox-game.player.position,12)
		else:
			await key(KEY_J)
		await ticks(3)

func await_bond() -> bool:
	for i in range(40):
		if game.party.has(0):
			return true
		var fox: Vector3 = game.tutorial.lesson_spot()
		if range_to(fox) > 4.0:
			await steer(fox-game.player.position,10)
		else:
			await key(KEY_E)
			await ticks(20)
	return check(false,"E sets the seal on the lesson fox")

func ride_out() -> void:
	var away := Vector3(0,0,-1)
	for i in range(140):
		if game.tutorial.done:
			return
		await steer(away*9.0-game.player.position,7)

func report() -> void:
	print("TUTORIAL CHECKS count=",checks," passed=",not failed)
	quit(1 if failed else 0)
