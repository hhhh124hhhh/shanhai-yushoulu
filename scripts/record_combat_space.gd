extends SceneTree

const World = preload("res://world.tscn")
const Land = preload("res://landscape.gd")
const Space = preload("res://combat_space.gd")
const Beast = preload("res://beast.gd")
const SECONDS := 20.0
const SCREEN := Rect2(0,0,1280,720)

var game: Node3D
var boss: Beast
var actors: Array[Beast] = []
var mode := "solo"
var report_path := ""

func group_case() -> bool:
	return mode in ["multi","flank","narrow","switch"]

func _initialize() -> void:
	call_deferred("record")

func record() -> void:
	seed(4701)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fight="):
			mode = arg.trim_prefix("--fight=")
		if arg.begins_with("--metrics="):
			report_path = arg.trim_prefix("--metrics=")
	game = World.instantiate()
	root.add_child(game)
	game.resume_play()
	game.seals = {0:true,1:true,2:true}
	game.party = {0:{"level":1,"xp":0,"bond":1}}
	var center := Land.ground(0.4,-91.6)
	var extras := {}
	for actor: Beast in game.beasts:
		if actor.id == 8:
			boss = actor
		elif actor.kind in [4,5] and not extras.has(actor.kind):
			extras[actor.kind] = actor
		else:
			actor.home = actor.position
	if boss == null:
		game.spawn_beast(8)
		for actor: Beast in game.beasts:
			if actor.id == 8:
				boss = actor
	if group_case():
		for kind in [4,5]:
			if not extras.has(kind):
				game.spawn_wild(40+kind,kind,center)
				extras[kind] = game.beasts.back()
	if boss == null or group_case() and extras.size() != 2:
		push_error("Missing authored encounter actors.")
		quit(2)
		return
	boss.position = center
	boss.home = center
	boss.rotation.y = PI
	boss.cooldown = 0.65
	actors.append(boss)
	if group_case():
		for kind in [4,5]:
			var extra: Beast = extras[kind]
			var side := -1.0 if kind == 4 else 1.0
			extra.position = Land.grounded(center+Vector3(side*4.2,0,0.4))
			extra.home = extra.position
			extra.rotation.y = PI-side*0.8
			extra.cooldown = 1.5 if kind == 4 else 2.2
			extra.hp -= 5.0
			actors.append(extra)
	if mode == "narrow":
		add_pass_fixture(center)
	var entry := Vector3(-4.5,0,2.7) if mode == "flank" else Vector3(0,0,4.6)
	if mode == "switch":
		entry.z = 5.7
	game.player.position = Land.grounded(center+entry)
	game.player.rotation.y = game.heading(-entry)
	game.yaw = game.player.rotation.y-0.34
	game.pitch = 0.17
	if mode in ["ally","ride","switch"]:
		game.set_companion(0)
		var ally: Beast = game.companion
		ally.position = Land.grounded(center+Vector3(1.7,0,4.35))
		if mode == "switch":
			ally.position = Land.grounded(game.player.position+Vector3(1.48,0,0.08))
		ally.rotation.y = 0.0
		game.bond_settle = 0.0
		actors.append(ally)
	game.update_camera(0.0,true)
	var report := FileAccess.open(report_path,FileAccess.WRITE)
	if report == null:
		push_error("Could not write encounter metrics.")
		quit(2)
		return
	report.store_csv_line(PackedStringArray(["frame","hero_blocked","max_model_box","overlap_m","boss_tell","readable_tell","dodge_lanes","mounted","hp","boss_hp","staff_contacts","ally_attack","boss_style","hostile_tells","hostile_readable","active_boss","active_shell","active_light","closest_foe_m","foes_inside_3m","mount_boarding"]))
	var previous: Array[int] = []
	var frame := 0
	while frame < int(SECONDS*30.0):
		await process_frame
		drive(frame,previous)
		measure(report,frame)
		frame += 1
	set_keys([],previous)
	report.close()
	print("COMBAT TAKE ",mode," frames=",frame," hp=",game.hp," boss_hp=",boss.hp," tells=",game.combat.guardian.tells)
	quit()

func add_pass_fixture(center: Vector3) -> void:
	# The same visible test geometry and collision discs run in both builds.
	for side in [-1.0,1.0]:
		for depth in [2.4,5.4]:
			var rock := Land.grounded(center+Vector3(side*4.0,0,depth))
			game.spatial_obstacles.append(Space.disc(rock,1.35))
			var pillar := MeshInstance3D.new()
			var stone := CylinderMesh.new()
			stone.top_radius = 0.98
			stone.bottom_radius = 1.35
			stone.height = 3.1
			stone.radial_segments = 7
			var stone_color := StandardMaterial3D.new()
			stone_color.albedo_color = Color("#474555")
			stone.material = stone_color
			pillar.mesh = stone
			game.add_child(pillar)
			pillar.position = rock+Vector3.UP*1.55

func drive(frame: int, previous: Array[int]) -> void:
	var direct: Vector3 = (boss.position-game.player.position).slide(Vector3.UP)
	var gap := direct.length()
	var angle: float = game.heading(direct)
	game.yaw = lerp_angle(game.yaw,angle-0.32,0.077)
	var commands: Array[int] = []
	var windup := boss.windup
	if mode == "ride" and frame in [12,466]:
		send_key(KEY_R,true)
		send_key(KEY_R,false)
	if mode == "switch" and frame % 9 == 0 and not game.boarding():
		var want_riding := frame < 185 or (frame >= 305 and frame < 460)
		if game.mounted != want_riding:
			send_key(KEY_R,true)
			send_key(KEY_R,false)
	if game.boarding() or game.dodge_time > 0.0:
		set_keys([],previous)
		return
	if windup > 0.0:
		if boss.guard_style == 2 or boss.guard_style == 1 and gap < 4.0:
			commands.append(KEY_S)
		else:
			commands.append(KEY_D if boss.position.x < 1.3 else KEY_A)
		if windup <= 0.19 and game.dodge_cd <= 0.0:
			commands.append(KEY_SPACE)
	elif game.mounted:
		if gap > 4.0:
			commands.append(KEY_W)
		elif game.skill_cd <= 0.0:
			commands.append(KEY_F)
		else:
			commands.append(KEY_D if boss.position.x < 0.4 else KEY_A)
	elif gap > 2.65 and game.combat.staff_age < 0.0:
		commands.append(KEY_W)
	elif game.attack_cd <= 0.0 and game.combat.staff_age < 0.0:
		game.player.rotation.y = angle
		commands.append(KEY_J)
	if mode == "ally" and frame in [104,221,338,459]:
		commands.append(KEY_F)
	set_keys(commands,previous)

func set_keys(wanted: Array[int], previous: Array[int]) -> void:
	for key in previous:
		if key not in wanted:
			send_key(key,false)
	for key in wanted:
		if key not in previous:
			send_key(key,true)
	previous.assign(wanted)

func send_key(code: int, pressed: bool) -> void:
	var input := InputEventKey.new()
	input.physical_keycode = code
	input.pressed = pressed
	Input.parse_input_event(input)

func measure(report: FileAccess, frame: int) -> void:
	var camera: Camera3D = game.camera
	var hero: Vector3 = game.player.position
	var chest := hero+Vector3.UP*1.18
	var face := hero+Vector3.UP*1.60
	var blocked: bool = camera.is_position_behind(face) or not SCREEN.has_point(camera.unproject_position(face))
	blocked = blocked or game.camera_clearance(chest,camera.position) < 0.98
	var greatest_box := 0.0
	var overlap := 0.0
	var mounted: bool = game.mounted
	var tell: bool = is_instance_valid(boss) and boss.windup > 0.0
	var tell_readable := false
	var hostile_tells := 0
	var readable_tells := 0
	var active := [0,0,0]
	var closest_foe := 100.0
	var close_foes := 0
	var shapes: Array = []
	if not mounted:
		shapes.append([Space.disc(hero,Space.WALK_RADIUS)])
	for actor: Beast in actors:
		if not is_instance_valid(actor) or not actor.is_visible_in_tree():
			continue
		shapes.append(Space.body(actor.position,actor.rotation.y,actor.kind))
		var bounds := Rect2()
		var has_point := false
		var points := PackedVector3Array()
		if actor.kind == 0:
			points = game.framing.partner_samples(actor,true)
		else:
			for mesh: MeshInstance3D in actor.rig.find_children("*","MeshInstance3D",true,false):
				var geometry := mesh.get_aabb()
				for corner in 8:
					points.append(mesh.to_global(geometry.get_endpoint(corner)))
		var actor_is_mount: bool = mounted and actor == game.companion
		var radius := float(Space.BODY_RADIUS[actor.kind])
		var head := actor.position-actor.global_basis.z.normalized()*float(Space.HEAD_REACH[actor.kind])+Vector3.UP*float(Space.HEAD_HEIGHT[actor.kind])
		for point in Space.body(actor.position,actor.rotation.y,actor.kind):
			var ball := Vector3(point.x,actor.position.y+radius,point.z)
			add_box_samples(points,ball,point.y)
			if not actor_is_mount:
				blocked = blocked or ray_blocked(camera.position,chest,ball,point.y*0.87)
		add_box_samples(points,head,float(Space.HEAD_RADIUS[actor.kind]))
		if not actor_is_mount:
			blocked = blocked or ray_blocked(camera.position,face,head,float(Space.HEAD_RADIUS[actor.kind]))
		for point in points:
			if not camera.is_position_behind(point):
				var screen_point := camera.unproject_position(point)
				bounds = bounds.expand(screen_point) if has_point else Rect2(screen_point,Vector2.ZERO)
				has_point = true
		greatest_box = maxf(greatest_box,bounds.intersection(SCREEN).get_area()/SCREEN.get_area())
		if not actor.owned:
			var gap := Space.flat(actor.position-hero).length()
			closest_foe = minf(closest_foe,gap)
			close_foes += int(gap < 3.0)
			active[0 if actor == boss else (1 if actor.kind == 4 else 2)] = int(actor.move_age >= 0.0)
		if not actor.owned and actor.windup > 0.0:
			hostile_tells += 1
			var readable := SCREEN.has_point(camera.unproject_position(head)) and not camera.is_position_behind(head)
			readable = readable and game.camera_clearance(head,camera.position) >= 0.98
			for blocker: Beast in actors:
				if blocker != actor and is_instance_valid(blocker):
					var bulk := float(Space.BODY_RADIUS[blocker.kind])
					readable = readable and not ray_blocked(camera.position,head,blocker.position+Vector3.UP*bulk,bulk)
			readable_tells += int(readable)
			if actor == boss:
				tell_readable = readable
	for i in shapes.size():
		for j in range(i+1,shapes.size()):
			for a: Vector3 in shapes[i]:
				for b: Vector3 in shapes[j]:
					overlap = maxf(overlap,a.y+b.y-Space.flat(a-b).length())
	var lanes := 0
	var floor := Land.grounded(hero)
	var radius := Space.WALK_RADIUS if not mounted else float(Space.BODY_RADIUS[game.active])
	var blockers: Array[Vector3] = game.combat.blockers(floor,game.companion if mounted else null,false)
	for sign in [-1.0,1.0]:
		var step: Vector3 = Vector3.RIGHT.rotated(Vector3.UP,game.player.rotation.y)*sign*2.20
		lanes += int(Space.lane_clear(floor,floor+step,radius,blockers))
	var ally_attack: bool = is_instance_valid(game.companion) and game.companion.move_age >= 0.0
	report.store_csv_line(PackedStringArray([frame,int(blocked),greatest_box,overlap,int(tell),int(tell_readable and not blocked),lanes,int(mounted),game.hp,boss.hp,game.combat.staff_contacts,int(ally_attack),boss.guard_style,hostile_tells,readable_tells if not blocked else 0,active[0],active[1],active[2],closest_foe,close_foes,int(game.boarding())]))

func add_box_samples(points: PackedVector3Array, center: Vector3, radius: float) -> void:
	for axis in [Vector3.UP,Vector3.RIGHT,Vector3.BACK]:
		points.append(center+axis*radius)
		points.append(center-axis*radius)

func ray_blocked(eye: Vector3, subject: Vector3, center: Vector3, radius: float) -> bool:
	var closest := Geometry3D.get_closest_point_to_segment(center,eye,subject)
	return closest.distance_squared_to(subject) > 0.03 and closest.distance_squared_to(center) < radius*radius
