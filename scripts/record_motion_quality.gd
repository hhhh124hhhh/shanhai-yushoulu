extends SceneTree

const World = preload("res://world.tscn")
const Land = preload("res://landscape.gd")
const Beast = preload("res://beast.gd")
const Space = preload("res://combat_space.gd")
const Forms = preload("res://forms.gd")
const SCREEN := Rect2(0,0,1280,720)
const RANGES := [3.12,5.6,4.20,4.05,2.40,4.85]
const SPACES := ["stone_pass","woodland","gateway"]
const SPACE_CENTERS := [Vector2(-20.3,-35.3),Vector2(13.6,-45.9),Vector2(0.4,-95.2)]

var game: Node3D
var foe: Beast
var fixture: Node3D
var previous: Array[int] = []
var mode := "motion"
var path := ""

func _initialize() -> void:
	call_deferred("record")

func record() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			mode = arg.get_slice("=",1)
		if arg.begins_with("--metrics="):
			path = arg.trim_prefix("--metrics=")
	seed(9137)
	game = World.instantiate()
	root.add_child(game)
	game.resume_play()
	game.seals = {0:true,1:true,2:true}
	game.life.gear["staff"] = true
	for actor in game.beasts:
		actor.queue_free()
	game.beasts.clear()
	var output := FileAccess.open(path,FileAccess.WRITE)
	if output == null:
		push_error("Cannot write motion comparison metrics")
		quit(2)
		return
	output.store_csv_line(PackedStringArray(["case","frame","hero_occluded","eye_solid","camera_m","foe_tell","tell_visible","weapon_visible","overlap_m","dodge_lanes","threat_panel","prompt_over_tell","foe_travel_m","phase","hero_hp","foe_hp"]))
	var frames := 240 if mode == "motion" else 300
	var cases := 6 if mode == "motion" else SPACES.size()
	for index in cases:
		var coordinates := Vector2(0.4,-91.6) if mode == "motion" else Vector2(SPACE_CENTERS[index])
		var center := Land.ground(coordinates.x,coordinates.y)
		var kind := index if mode == "motion" else int([2,5,3][index])
		setup(center,kind,index)
		var last := foe.position
		for frame in frames:
			await process_frame
			var label: String = Beast.NAMES[kind] if mode == "motion" else SPACES[index]
			if is_instance_valid(foe):
				drive(frame,kind,index)
				measure(output,label,frame,last)
				last = foe.position
			else:
				set_keys([])
				measure(output,label,frame,last)
		set_keys([])
	output.close()
	print("QUALITY TAKE ",mode," frames=",frames*cases)
	quit()

func setup(center: Vector3, kind: int, index: int) -> void:
	for actor in game.beasts:
		actor.queue_free()
	game.beasts.clear()
	if is_instance_valid(fixture):
		fixture.queue_free()
	game.hp = 100.0
	game.invuln = 0.0
	game.attack_cd = 0.0
	game.dodge_time = 0.0
	game.dodge_cd = 0.0
	game.combat.cancel_staff()
	game.combat.guardian.reset_transient()
	var start := center+Vector3(0.0,0.0,float(RANGES[kind]))
	if mode == "space" and index == 1:
		start.x -= 2.0
	game.player.position = Land.grounded(start)
	game.player.rotation.y = 0.0
	game.yaw = -0.25
	game.pitch = 0.13
	foe = game.spawn_wild(8 if kind == 2 else 140+kind,kind,center)
	foe.rotation.y = game.heading(game.player.position-center)
	foe.cooldown = 3.0 if mode == "motion" else 0.55
	foe.hp -= 5.0
	if mode == "space":
		fixture = Node3D.new()
		game.add_child(fixture)
		if index == 0:
			for side: float in [-1.0,1.0]:
				add_stone(center+Vector3(side*3.28,0,2.4),Vector3(1.40,2.0,1.36),Color("#675b59"))
				add_stone(center+Vector3(side*3.80,0,5.1),Vector3(1.60,2.28,1.40),Color("#595456"))
		elif index == 1:
			for offset: Vector3 in [Vector3(-2.5,0,3.8),Vector3(1.7,0,6.25),Vector3(3.0,0,0.75)]:
				var at := Land.grounded(center+offset)
				add_stone(at,Vector3(0.56,2.44,0.60),Color("#664735"))
				Forms.oval(fixture,at+Vector3.UP*4.12,Vector3(2.25,0.82,2.06),Color("#a85f49"))
				game.register_camera_volume(Transform3D(Basis.from_scale(Vector3(2.25,0.82,2.06)),at+Vector3.UP*4.12),true)
		else:
			for side: float in [-1.0,1.0]:
				add_stone(center+Vector3(side*2.85,0,4.68),Vector3(0.56,2.25,0.49),Color("#80644c"))
			var beam := Land.grounded(center+Vector3(0,0,4.68))+Vector3.UP*4.34
			Forms.beam(fixture,beam+Vector3.LEFT*3.18,beam+Vector3.RIGHT*3.18,0.38,0.38,Color("#655047"))
			game.register_camera_volume(Transform3D(Basis.from_scale(Vector3(3.20,0.38,0.38)),beam),false,true)
	game.target = foe
	game.update_camera(0.0,true)

func add_stone(at: Vector3, size: Vector3, color: Color) -> void:
	var floor := Land.grounded(at)
	var middle := floor+Vector3.UP*size.y*0.72
	Forms.oval(fixture,middle,size,color)
	game.register_obstacle(floor,minf(size.x,size.z)*0.88)
	game.register_camera_volume(Transform3D(Basis.from_scale(size),middle))

func drive(frame: int, kind: int, index: int) -> void:
	var axis: Vector3 = (foe.position-game.player.position).slide(Vector3.UP)
	var gap := axis.length()
	var yaw: float = game.heading(axis)
	game.yaw = lerp_angle(game.yaw,yaw+(-0.26 if index%2 == 0 else 0.32),0.07)
	var commands: Array[int] = []
	var windup := foe.windup
	if mode == "motion" and frame in [24,136] and foe.move_age < 0.0:
		if kind == 2:
			game.combat.guardian.begin(foe,Land.grounded(game.player.position),0 if frame == 24 else 1)
		else:
			game.combat.start_move(foe,Land.grounded(game.player.position),null,false,true)
	if windup > 0.0:
		commands.append(KEY_D if (index+int(frame >= 120))%2 == 0 else KEY_A)
		if windup < 0.20 and game.dodge_cd <= 0.0:
			commands.append(KEY_SPACE)
	elif frame > 42:
		if gap > 3.30:
			commands.append(KEY_W)
		elif frame in [82,174,229]:
			game.player.rotation.y = yaw
			commands.append(KEY_J)
		else:
			commands.append(KEY_A if index%2 == 0 else KEY_D)
	set_keys(commands)

func set_keys(commands: Array[int]) -> void:
	for code in previous:
		if code not in commands:
			send_key(code,false)
	for code in commands:
		if code not in previous:
			send_key(code,true)
	previous.assign(commands)

func send_key(code: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func measure(output: FileAccess, label: String, frame: int, last: Vector3) -> void:
	var camera: Camera3D = game.camera
	var chest: Vector3 = game.player.position+Vector3.UP*1.2
	var occluded: bool = camera.is_position_behind(chest) or not SCREEN.has_point(camera.unproject_position(chest)) or game.camera_clearance(chest,camera.position) < 0.98
	var lane_count := 0
	var floor := Land.grounded(game.player.position)
	var obstacles: Array[Vector3] = game.combat.blockers(floor,null,false)
	for sign_value: float in [-1.0,1.0]:
		var side := Vector3.RIGHT.rotated(Vector3.UP,game.player.rotation.y)*2.2*sign_value
		lane_count += int(Space.lane_clear(floor,floor+side,Space.WALK_RADIUS,obstacles))
	if not is_instance_valid(foe):
		output.store_csv_line(PackedStringArray([label,frame,int(occluded),int(game.camera_eye_inside(camera.position)),camera.position.distance_to(chest),0,0,int(game.player.staff.visible),0,lane_count,0,0,0,0,game.hp,0]))
		return
	var head := foe.position-foe.global_basis.z.normalized()*float(Space.HEAD_REACH[foe.kind])+Vector3.UP*float(Space.HEAD_HEIGHT[foe.kind])
	var on_camera := not camera.is_position_behind(head) and SCREEN.has_point(camera.unproject_position(head))
	var head_visible: bool = on_camera and game.camera_clearance(head,camera.position) >= 0.98
	var tell := foe.windup > 0.0
	var overlap := 0.0
	for part in Space.body(foe.position,foe.rotation.y,foe.kind):
		overlap = maxf(overlap,part.y+Space.WALK_RADIUS-Space.flat(part-floor).length())
	var has_target: bool = game.hud.target.text.begins_with(Beast.NAMES[foe.kind])
	output.store_csv_line(PackedStringArray([label,frame,int(occluded),int(game.camera_eye_inside(camera.position)),camera.position.distance_to(chest),int(tell),int(head_visible),int(game.player.staff.visible),overlap,lane_count,int(has_target),int(tell and game.hud.world_prompt.visible),Space.flat(foe.position-last).length(),foe.move_phase,game.hp,foe.hp]))
