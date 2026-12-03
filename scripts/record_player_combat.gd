extends SceneTree

const World = preload("res://world.tscn")
const Land = preload("res://landscape.gd")
const Beast = preload("res://beast.gd")
const Center := Vector2(0.4,-91.6)
const Ranges := [2.8,5.4,3.65,4.4,3.4,5.6]

var game: Node3D
var foe: Beast
var keys: Array[int] = []
var mode := "actions"
var csv_path := ""
var kind := 0
var frame_count := 900
var next_attack := 0
var last_position := Vector3.ZERO
var end_frame := -1

func _initialize() -> void:
	call_deferred("record")

func record() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--player-take="):
			mode = arg.trim_prefix("--player-take=")
		if arg.begins_with("--player-csv="):
			csv_path = arg.trim_prefix("--player-csv=")
	if mode.is_valid_int():
		kind = int(mode)
		frame_count = 1710 if kind == 5 else 1110
	elif mode == "weapons":
		kind = 1
		frame_count = 870
	elif mode == "defense":
		frame_count = 360
	seed(9137)
	game = World.instantiate()
	root.add_child(game)
	game.resume_play()
	game.seals = {0:true,1:true,2:true}
	for actor in game.beasts:
		actor.queue_free()
	game.beasts.clear()
	game.life.gear.merge({"staff":true,"reinforced":true,"sling":true,"bracer":true},true)
	game.life.inventory[1] = 90
	game.life.energy = 100.0
	game.hp = 100.0
	var at := Land.ground(Center.x,Center.y)
	var distance: float = Ranges[kind]
	if mode == "actions":
		distance = 3.45
	elif mode in ["defense","staff-duel"]:
		distance = 2.65
	game.player.position = Land.grounded(at+Vector3.BACK*distance)
	game.player.rotation.y = 0.0
	game.yaw = -0.08
	game.pitch = 0.13
	foe = game.spawn_wild(180+kind,kind,at)
	foe.rotation.y = game.heading(game.player.position-at)
	game.target = foe
	if mode == "weapons":
		game.tactics.weapon = "sling"
	elif mode.is_valid_int() and kind in [1,3,5]:
		game.tactics.weapon = "sling"
	elif mode.is_valid_int() and kind in [2,4]:
		game.life.gear["pike"] = true
	if mode == "actions":
		foe.cooldown = 0.9
	elif mode in ["defense","staff-duel"]:
		foe.cooldown = 5.0
	if mode.is_valid_int() and kind == 4:
		game.party[0] = {"xp":0,"level":1,"bond":1}
		game.set_companion(0)
	game.tactics.sync()
	game.update_camera(0.0,true)
	var output := FileAccess.open(csv_path,FileAccess.WRITE)
	if output == null:
		push_error("Cannot write player combat evidence")
		quit(2)
		return
	output.store_csv_line(PackedStringArray(["frame","hp","foe_hp","foe_windup","staff_style","staff_age","staff_contacts","shots","shot_hits","guards","followups","dodge","weapon","occluded","travel_m","end_frame","grip_gap_m","footfalls"]))
	last_position = game.player.position
	for frame in frame_count:
		await process_frame
		if mode == "weapons" and frame in [290,580]:
			stage_weapon(frame)
		if game.hp > 0.0 and is_instance_valid(foe) and foe.hp > 0.0:
			if mode == "actions":
				drive_actions(frame)
			elif mode == "defense" or (mode == "staff-duel" and frame < 135):
				drive_defense(frame)
			else:
				drive_fight(frame)
		else:
			if end_frame < 0:
				end_frame = frame
			set_keys([])
		measure(output,frame)
	set_keys([])
	output.close()
	print("PLAYER TAKE ",mode," frames=",frame_count," end=",end_frame," hero_hp=",game.hp)
	quit()

func drive_defense(frame: int) -> void:
	var commands: Array[int] = []
	if frame in [26,165] and foe.move_age < 0.0:
		game.combat.start_move(foe,Land.grounded(game.player.position),null,false,true)
		game.yaw = game.heading(foe.position-game.player.position)
	if foe.windup > 0.0 and foe.windup < 0.17:
		commands.append(KEY_H)
	elif game.tactics.has_opening(foe.id) and game.combat.staff_age < 0.0 and game.attack_cd <= 0.0:
		if KEY_J not in keys:
			commands.append(KEY_J)
	set_keys(commands)

func stage_weapon(frame: int) -> void:
	set_keys([])
	if is_instance_valid(foe):
		game.beasts.erase(foe)
		foe.queue_free()
	var at := Land.ground(Center.x,Center.y)
	game.player.position = Land.grounded(at+Vector3.BACK*3.25)
	game.player.rotation.y = 0.0
	game.velocity = Vector3.ZERO
	game.knock = Vector3.ZERO
	game.hp = 100.0
	game.resume_play()
	game.tactics.reset_transient()
	game.combat.cancel_staff()
	game.attack_cd = 0.0
	game.tactics.weapon = "staff"
	if frame == 580:
		game.life.gear["pike"] = true
	kind = 0 if frame == 290 else 3
	foe = game.spawn_wild(200+kind,kind,at)
	foe.rotation.y = game.heading(game.player.position-at)
	game.target = foe
	game.tactics.sync()
	game.update_camera(0.0,true)

func drive_actions(frame: int) -> void:
	var commands: Array[int] = []
	if frame in range(8,20):
		commands.assign([KEY_W,KEY_SHIFT])
	elif frame in range(23,41):
		commands.assign([KEY_D])
	elif frame in range(48,65):
		commands.assign([KEY_A])
	elif frame in range(98,108):
		commands.assign([KEY_W])
	elif frame in range(111,128):
		commands.assign([KEY_D,KEY_SPACE])
	elif frame in range(178,203):
		commands.assign([KEY_H])
	elif frame in range(224,240):
		commands.assign([KEY_W])
	if frame in [73,84,109,170,197,257,271]:
		commands.append(KEY_J)
	if frame in [109,170,257]:
		commands.push_front(KEY_SHIFT)
	if frame > 290:
		drive_fight(frame)
		return
	set_keys(commands)

func drive_fight(frame: int) -> void:
	var toward: Vector3 = (foe.position-game.player.position).slide(Vector3.UP)
	var gap := toward.length()
	var facing: float = game.heading(toward)
	game.yaw = lerp_angle(game.yaw,facing-0.14,0.14)
	var commands: Array[int] = []
	var sling: bool = game.tactics.weapon == "sling"
	var side := KEY_A if (int(frame/125.0)%2 == 0) else KEY_D
	if mode == "5" and frame in [4,47]:
		commands.append(KEY_Z)
	elif mode == "5" and foe.windup > 0.29 and game.tactics.shot_time <= 0.0 and KEY_J not in keys:
		commands.append(KEY_J)
	elif foe.windup > 0.0:
		var blockable := kind in [0,1,3,5] and not sling
		if blockable and gap < 4.6 and foe.windup < 0.20 and game.combat.staff_age < 0.0:
			commands.append(KEY_H)
		else:
			commands.append(side)
			if foe.windup < 0.24 and game.dodge_cd <= 0.0:
				commands.append(KEY_SPACE)
	elif gap > (10.5 if sling else (3.55 if kind >= 2 else 2.25)):
		commands.append(KEY_W)
	elif sling and gap < 3.0:
		commands.append(KEY_S)
	elif frame >= next_attack:
		next_attack = frame+(18 if sling else (12 if frame%160 < 96 else 25))
		if not sling and game.life.gear.has("pike") and frame%100 < 63:
			commands.append(KEY_U)
		else:
			if not sling and frame%160 >= 96:
				commands.append(KEY_SHIFT)
			commands.append(KEY_J)
	elif not sling and gap < 1.8:
		commands.append(side)
	if is_instance_valid(game.companion) and frame%135 == 108:
		commands.append(KEY_F)
	set_keys(commands)

func set_keys(commands: Array[int]) -> void:
	for code in keys:
		if code not in commands:
			send_key(code,false)
	for code in commands:
		if code not in keys:
			send_key(code,true)
	keys.assign(commands)

func send_key(code: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	event.shift_pressed = code == KEY_SHIFT and pressed or KEY_SHIFT in keys
	Input.parse_input_event(event)

func measure(output: FileAccess, frame: int) -> void:
	var viewer: Camera3D = game.camera
	var torso: Vector3 = game.player.position+Vector3.UP*1.2
	var screen := viewer.get_viewport().get_visible_rect()
	var hidden: bool = viewer.is_position_behind(torso) or not screen.has_point(viewer.unproject_position(torso)) or game.camera_clearance(torso,viewer.position)<0.98
	var active := is_instance_valid(foe)
	var meters: float = (game.player.position-last_position).slide(Vector3.UP).length()
	var hand: Vector3 = game.player.forearms[1].to_global(Vector3.DOWN*0.285)
	var skeleton := game.player.get_node_or_null("TravelerSkeleton") as Skeleton3D
	if skeleton != null:
		hand = skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("HandR")).origin)
	var grip_gap: float = hand.distance_to(game.player.staff.global_position)
	last_position = game.player.position
	output.store_csv_line(PackedStringArray([
		str(frame),str(game.hp),str(foe.hp if active else 0.0),str(foe.windup if active else 0.0),
		str(game.player.staff_style),str(game.combat.staff_age),str(game.combat.staff_contacts),
		str(game.tactics.fired),str(game.tactics.hits),str(game.tactics.deflections),str(game.tactics.followups),
		str(game.dodge_time),game.tactics.weapon,str(int(hidden)),str(meters),str(end_frame),str(grip_gap),str(game.player.footfalls)
	]))
