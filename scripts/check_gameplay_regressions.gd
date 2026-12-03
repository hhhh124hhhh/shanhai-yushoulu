extends "res://scripts/check_player_interactions.gd"

const Routes = preload("res://valley_routes.gd")
const WORLD := "res://world.tscn"
var measure_camera := false
var camera_sample_count := 0
var camera_hero_blocked := 0
var camera_hero_offscreen := 0

func _run() -> void:
	if FileAccess.file_exists(SAVE):
		push_error("A fresh test profile is required.")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	if "--baseline-revive" in args:
		await revive()
	elif "--baseline-mount" in args:
		measure_camera = true
		await mount()
	elif "--baseline-routes" in args:
		measure_camera = true
		await routes()
	elif "--baseline-pressure" in args or "--baseline-reactive" in args:
		await practice("--baseline-reactive" in args)
	elif "--baseline-render" in args:
		await render_sample()
	else:
		quit(2)
		return
	if measure_camera:
		print("BASELINE_METRIC ",JSON.stringify({"exploration_camera_samples":camera_sample_count,
			"exploration_hero_blocked":camera_hero_blocked,"exploration_hero_offscreen":camera_hero_offscreen}))
	print("BASELINE INPUT CHECKS count=",checks," passed=",not failed)
	quit(1 if failed else 0)

func choose(action: StringName) -> bool:
	await ticks(4)
	var button: Button = game.pages.actions.get(action)
	if not is_instance_valid(button) or button.disabled or not button.is_visible_in_tree():
		return check(false,"visible menu action "+str(action))
	button.grab_focus()
	await key(KEY_ENTER)
	return true

func open_title() -> void:
	change_scene_to_file(WORLD)
	await scene_changed
	game = current_scene

func ticks(count: int) -> void:
	for i in count:
		await physics_frame
		if not measure_camera or not is_instance_valid(game) or game.paused or i % 6 != 0:
			continue
		var chest: Vector3 = game.player.position+Vector3.UP*1.12
		camera_sample_count += 1
		camera_hero_blocked += int(game.camera_clearance(chest,game.camera.position) < 0.99)
		camera_hero_offscreen += int(not game.camera.is_position_in_frustum(chest))

func revive() -> void:
	# Stage the documented Tinglan east-edge encounter with low HP through Continue.
	var file := FileAccess.open(SAVE,FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":1,"position":[34,-71],"party":{},"seen":[],"claimed":[],
		"seals":[0,2],"active":-1,"fruit":4,"tokens":3,"hp":1,"checkpoint":2,"victory":false}))
	file.close()
	await restart_from_title(true)
	await walk_near(Vector3(32,0,-78),1.8,85)
	for i in range(36):
		if game.pages.current == &"failure":
			break
		await ticks(30)
	if not check(game.pages.current == &"failure" and game.hp == 0.0,"wild attack really opens failure at Tinglan checkpoint"):
		return
	if not await choose(&"retry"):
		return
	var respawn: Vector3 = game.player.position
	if not check(game.hp == 100.0 and not game.paused and range_to(L.SHRINES[2]) < 5.0,"Retry restores controls and health at Tinglan"):
		return
	# Stand still past all existing grace periods. Movement is tested separately.
	await ticks(900)
	print("BASELINE_METRIC ",JSON.stringify({"respawn":point(respawn),"stationary_window_ticks":900,"hp_after":game.hp}))
	check(game.hp == 100.0 and not game.paused,"no idle spawn damage for 15 simulated seconds")
	if not game.paused:
		await steer(Vector3(1,0,1),24)
		check(range_to(respawn) > 0.4,"player can step out of the respawn spot")

func board() -> bool:
	# V0.7 folds the ride hint into "F1 状态" until F1 reveals the HUD.
	if not game.hud.ride_hints.text.contains("R 上鞍"):
		await key(KEY_F1)
	for i in range(36):
		if game.hud.ride_hints.text.contains("R 上鞍"):
			await key(KEY_R)
			await ticks(64)
			return game.mounted
		var side: Vector3 = game.companion.global_basis.x
		await steer(game.companion.position+side*(2.1 if i < 18 else -2.1)-game.player.position,8)
	return false

func mount() -> void:
	# Near the historic fox stall north of the first glade. Seek the same strip by riding.
	await load_fixture(Vector3(1.25,0,5.3),[0],0)
	if not check(await board(),"fox boards normally near first-glade stall site"):
		return
	var start: Vector3 = game.player.position
	await walk_near(Vector3(0.85,0,2.06),0.55,58)
	var arrival: Vector3 = game.player.position
	var max_step := 0.0
	var previous := arrival
	var target := Vector3(0.85,0,-3.0)
	for i in range(80):
		await steer(target-game.player.position,7)
		max_step = maxf(max_step,range_to(previous))
		previous = game.player.position
	var after: Vector3 = game.player.position
	print("BASELINE_METRIC ",JSON.stringify({"mounted_start":point(start),"obstacle_approach":point(arrival),
		"after_drive":point(after),"historic_site_gap_m":Vector2(arrival.x-0.85,arrival.z-2.06).length(),"max_drive_step_m":max_step}))
	check(game.mounted and (range_to(arrival) > 1.0 or range_to(target) <= 0.65),"fox can progress or escape after sustained glade crossing input")
	await key(KEY_R)
	await ticks(54)
	check(not game.mounted and not game.boarding(),"R can dismount after crossing the glade strip")
	# A new control isolates the idle side effect even if dismount above fails.
	await load_fixture(Vector3(3,0,13),[0],0)
	if not check(await board(),"fox boards for stationary-control case"):
		return
	var parked: Vector3 = game.player.position
	await ticks(630)
	var idle_move := range_to(parked)
	print("BASELINE_METRIC ",JSON.stringify({"parked":point(parked),"idle_end":point(game.player.position),"idle_drift_m":idle_move}))
	check(game.mounted and idle_move < 0.5,"idle mount stays within 0.5m during 10.5s without movement input")

func routes() -> void:
	await load_fixture(Journey.FOOT_GATE+Vector3(0,0,4),[], -1)
	await walk_near(Journey.FOOT_GATE+Vector3(0,0,-2),0.8,80)
	check(bool(game.journey.taken_routes & 2),"walking registers old-road route 2")
	await load_fixture(Routes.EMBER_GAP+Vector3(0,0,4),[0],0)
	if check(await board(),"fox boards north of ember gap"):
		await walk_near(Vector3(Routes.EMBER_GAP.x,0,-28.5),0.38,64)
		await walk_near(Vector3(Routes.EMBER_GAP.x,0,-33.2),0.6,64)
		print("BASELINE_METRIC ",JSON.stringify({"ember_x":Routes.EMBER_GAP.x,"ember_finish":point(game.player.position)}))
		check(bool(game.journey.taken_routes & 1),"fox riding registers ember route 1")
	await load_fixture(Vector3(29,0,-63),[1],1)
	if check(await board(),"deer boards north of crosswind slope"):
		await walk_near(Vector3(29,0,-72),0.8,64)
		check(bool(game.journey.taken_routes & 4),"deer riding registers crosswind route 4")
	await load_fixture(Vector3(10,0,-64),[],-1)
	await walk_near(Vector3(10,0,-72),0.8,64)
	check(bool(game.journey.taken_routes & 8),"walking registers lower-stone route 8")

func practice(reactive: bool) -> void:
	await open_title()
	if not await choose(&"guide") or not await choose(&"practice"):
		return
	game = current_scene
	var boss: Node3D
	for actor in game.beasts:
		if actor.id == 8:
			boss = actor
			break
	if not check(is_instance_valid(boss) and game.practice,"public menu opens guardian practice"):
		return
	var tells: Array[String] = ["伏身直扑","甩首横扫","蓄力碎地"]
	var old_tell := ""
	var offscreen := 0
	var occluded := 0
	var camera_samples := 0
	for i in range(210):
		if not is_instance_valid(boss) or game.paused:
			break
		var head := boss.position+Vector3.UP*1.97
		var chest: Vector3 = game.player.position+Vector3.UP*1.12
		offscreen += int(not game.camera.is_position_in_frustum(head))
		occluded += int(game.camera_clearance(chest,game.camera.position) < 0.99)
		camera_samples += 1
		var text_now: String = game.hud.tip.text+game.hud.ride_hints.text+game.hud.status.text+game.hud.toast.text+game.hud.target.text
		var tell := ""
		for clue in tells:
			if text_now.contains(clue):
				tell = clue
		if reactive and not tell.is_empty() and tell != old_tell:
			await key(KEY_SPACE)
		elif range_to(boss.position) > (4.3 if reactive else 3.5):
			await steer(boss.position-game.player.position,5)
		elif range_to(boss.position) < 6.0:
			await key(KEY_J)
		old_tell = tell
		await ticks(4)
	print("BASELINE_METRIC ",JSON.stringify({"strategy":"reactive" if reactive else "pressure","hp":game.hp,
		"guardian_hp":boss.hp if is_instance_valid(boss) else 0,"camera_samples":camera_samples,
		"guardian_offscreen":offscreen,"hero_occluded":occluded,"page":str(game.pages.current),"victory":game.victory}))
	check(camera_samples >= 15,"practice produces a measurable combat observation window")

func render_sample() -> void:
	await open_title()
	if not await choose(&"new"):
		return
	game = current_scene
	await ticks(90)
	var dt: Array[float] = []
	var draw: Array[int] = []
	var last := Time.get_ticks_usec()
	var deadline := last+3000000
	send(KEY_W,true)
	while Time.get_ticks_usec() < deadline and dt.size() < 10000:
		await process_frame
		var now := Time.get_ticks_usec()
		dt.append(float(now-last)/1000.0)
		draw.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		last = now
	send(KEY_W,false)
	var wall := 0.0
	for value in dt:
		wall += value
	var raw := FileAccess.open("user://baseline-frame-times.json",FileAccess.WRITE)
	raw.store_string(JSON.stringify({"frame_ms":dt,"draw_calls":draw}))
	raw.close()
	dt.sort()
	draw.sort()
	print("BASELINE_METRIC ",JSON.stringify({"frames":dt.size(),"sample_ms":wall,"frame_p50_ms":dt[dt.size()/2],
		"frame_p95_ms":dt[int((dt.size()-1)*0.95)],"draw_calls_p50":draw[draw.size()/2],
		"adapter":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"viewport":str(root.size),"os":OS.get_name()}))
	check(draw[-1] > 0,"graphics driver actually submits draw calls")
	await RenderingServer.frame_post_draw
	var normal := root.get_texture().get_image()
	normal.save_png("user://baseline-windowed.png")
	root.mode = Window.MODE_MAXIMIZED
	await ticks(90)
	await RenderingServer.frame_post_draw
	var maximized := root.get_texture().get_image()
	maximized.save_png("user://baseline-maximized.png")
	var contrast := image_contrast(maximized)
	print("BASELINE_METRIC ",JSON.stringify({"windowed_size":str(normal.get_size()),"maximized_size":str(maximized.get_size()),
		"windowed_contrast":image_contrast(normal),"maximized_contrast":contrast}))
	check(maximized.get_size() != normal.get_size(),"maximize produces a different viewport size")
	check(contrast > 0.12,"maximized viewport retains scene contrast")

func image_contrast(image: Image) -> float:
	var low := 1.0
	var high := 0.0
	for y in range(1,12):
		for x in range(1,20):
			var color := image.get_pixel(int(image.get_width()*x/20.0),int(image.get_height()*y/13.0))
			var light := color.get_luminance()
			low = minf(low,light)
			high = maxf(high,light)
	return high-low

func point(at: Vector3) -> Array:
	return [at.x,at.y,at.z]
