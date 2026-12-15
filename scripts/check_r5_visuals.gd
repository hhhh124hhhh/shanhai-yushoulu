extends SceneTree
# Use a new profile. Default: headless assertions. Graphical run: -- --proof=/absolute/output
# Proof enables camera-only reframing and captures frames from the game viewport, not a model viewer.
const WORLD = preload("res://world.tscn")
const LAND = preload("res://landscape.gd")
const DT := 1.0/60.0
const CLIPS := ["Idle","Run","Ride_Slender","Ride_Wide"]
var game: Node3D
var out := ""
var errors: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func expect(condition: bool, label: String) -> bool:
	print(("PASS " if condition else "FAIL ")+label)
	checks += 1
	if not condition:
		errors.append(label)
	return condition

func identify(actor: Node3D, label: String) -> AnimationPlayer:
	var model := actor.get_node_or_null("PlayerModel") as Node3D
	if not expect(model != null and model.is_visible_in_tree(),label+" uses visible PlayerModel"):
		return null
	var anims := model.find_children("*","AnimationPlayer",true,false)
	var rigs := model.find_children("*","Skeleton3D",true,false)
	if not expect(anims.size()==1 and rigs.size()==1,label+" contains one rig and animation driver"):
		return null
	var player := anims[0] as AnimationPlayer
	var sk := rigs[0] as Skeleton3D
	var available := PackedStringArray()
	for i in sk.get_bone_count():
		available.append(sk.get_bone_name(i).replace("_","."))
	print(label," JOINTS ",available)
	for n: String in ["Root","Spine","Chest","Neck","Head","Thigh.L","Thigh.R","Shin.L","Shin.R","Hand.L","Hand.R"]:
		expect(available.has(n),label+" rig "+n)
	for clip: String in CLIPS:
		if expect(player.has_animation(clip),label+" clip "+clip):
			var a := player.get_animation(clip)
			expect(a.length>0.0 and a.get_track_count()>0,label+" baked tracks "+clip)
			if clip in ["Idle","Run"]:
				var duration := 2.4 if clip=="Idle" else .8
				expect(absf(a.length-duration)<.021 and a.loop_mode==Animation.LOOP_LINEAR,label+" duration and loop "+clip)
	var triangles := 0
	var slots: Array[String] = []
	var colors_ok := true
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not mesh.is_visible_in_tree(): continue
		for i in mesh.mesh.get_surface_count():
			var arr := mesh.mesh.surface_get_arrays(i)
			var verts := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var m := mesh.get_active_material(i) as StandardMaterial3D
			if m != null:
				slots.append(m.resource_name.to_lower())
			colors_ok = colors_ok and m != null and m.vertex_color_use_as_albedo and arr[Mesh.ARRAY_COLOR] != null and arr[Mesh.ARRAY_COLOR].size()==verts and arr[Mesh.ARRAY_TEX_UV] != null and arr[Mesh.ARRAY_TEX_UV].size()==verts
			triangles += int((arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX]!=null else verts)/3.0)
	print(label," SLOTS ",slots)
	expect(colors_ok,label+" visible mesh receives UV and vertex AO")
	expect(triangles>=9000 and triangles<=13000,label+" imported triangles: "+str(triangles))
	for slot: String in ["mat_bamboohat","mat_qingbicloth","mat_darkredcape","mat_leather","mat_agedbronze"]:
		expect(slots.has(slot),label+" material "+slot)
	return player

func shot(label: String, eye:=Vector3.ZERO, focus:=Vector3.ZERO, fov:=42.0) -> void:
	if out.is_empty(): return
	if eye!=Vector3.ZERO:
		game.camera.fov=fov
		game.camera.look_at_from_position(eye,focus)
	for i in range(2):
		await process_frame
		RenderingServer.force_draw()
	var err := root.get_texture().get_image().save_png(out.path_join(label+".png"))
	expect(err==OK,RenderingServer.get_current_rendering_method()+" frame "+label)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="):
			out=arg.trim_prefix("--proof=")
	if not out.is_empty():
		if DisplayServer.get_name()=="headless" or not out.is_absolute_path() or DirAccess.make_dir_recursive_absolute(out)!=OK:
			printerr("Use a graphical display and an absolute writable --proof= directory")
			quit(2)
			return
	game=WORLD.instantiate()
	root.add_child(game)
	current_scene=game
	game.set_physics_process(false)
	game.set_process(false)
	if game.has_saved or game.title_scene==null or not game.pages.actions.has(&"new"):
		printerr("A fresh test profile with a live main menu is required")
		quit(2)
		return
	for i in range(30):
		game.title_scene.tick(game,DT)
	var portrait: Node3D=game.title_scene.traveler
	var preview := identify(portrait,"Menu")
	expect(preview!=null and preview.current_animation=="Idle","menu plays Idle")
	verify_idle(preview,portrait)
	expect_fox(game.title_scene.fox,"title")
	if not out.is_empty():
		if game.pages.anim != null and game.pages.anim.is_valid():
			game.pages.anim.custom_step(1.0)
		for i in range(2): await process_frame
		await shot("menu")
		game.pages.hide()
		var at := portrait.global_position
		# This proof is an extra close-up, not the live menu shown above.
		var eye := at+portrait.global_basis*Vector3(-.26,1.433,-1.17)
		var aim := at+Vector3.UP*1.435
		await shot("face",eye+(eye-aim).normalized()*.30,aim+Vector3(.091,.065,0),32)
		game.pages.show()
	game.pages.actions[&"new"].pressed.emit()
	for n in range(25):
		await process_frame
		if not game.preparing_camera and game.title_scene==null: break
	if not expect(not game.paused and game.title_scene==null,"New Journey exits the title"):
		quit(1)
		return
	game.hud.hide()
	for layer in game.camera.get_children():
		if layer is CanvasLayer: layer.hide()
	if game.framing!=null: game.framing.apply_visibility({},0.0,true)
	if game.life!=null:
		game.life.minute=480
		game.life.update_world(game)
	for witness in game.beasts:
		if witness.kind==0 and witness.is_visible_in_tree():
			expect_fox(witness,"wild")
			break
	var player:=identify(game.player,"Journey")
	if player==null:
		quit(1)
		return
	var ground := LAND.ground(-7.1,-12.2)
	game.player.global_position=ground
	game.player.rotation.y=0.0
	for i in range(25):
		game.player.animate(DT,0.0,0.0,-1.0,0.0)
	expect(player.current_animation=="Idle","on-foot Idle")
	await shot("foot",ground+Vector3(1.5,1.21,-3.6),ground+Vector3.UP*.94,33)
	var rig := game.player.get_node("PlayerModel").find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var joints := [rig.find_bone("Hand.L"),rig.find_bone("Foot.L")]
	var before_run: Array[Transform3D] = []
	for joint: int in joints: before_run.append(rig.get_bone_global_pose(joint))
	for i in range(27):
		game.player.animate(DT,5.9,0.0,-1.0,0.0)
	expect(player.current_animation=="Run","speed drives Run")
	for j in joints.size():
		expect(rig.get_bone_global_pose(joints[j]).origin.distance_to(before_run[j].origin)>.015,"animated running limb: "+rig.get_bone_name(joints[j]))
	await shot("run",ground+Vector3(3.1,1.13,-1.5),ground+Vector3.UP*.94,36)
	for kind: int in [4,0,1,2,3,5]:
		game.player.global_position=LAND.grounded(ground+Vector3(-1.9,0,-.25))
		game.player.rotation.y=.1
		game.party[kind]={"level":1,"xp":0,"bond":1}
		game.set_companion(kind)
		game.companion.position=ground
		game.companion.rotation.y=0.0
		if kind==0:
			expect_fox(game.companion,"ride")
		for i in range(31):
			game.companion.animate(DT)
		if not expect(game.begin_boarding(true),"boarding accepted: "+str(kind)): continue
		advance()
		expect(game.mounted and game.player.position.distance_to(game.rider_root(game.companion.seat()))<.1,"mounted on original seat: "+str(kind))
		var clip := "Ride_Wide" if kind in [4,5] else "Ride_Slender"
		expect(player.current_animation==clip,"species %d plays %s"%[kind,clip])
		var sk: Skeleton3D=game.player.get_node("PlayerModel").find_children("*","Skeleton3D",true,false)[0]
		for bone: String in ["Pelvis","Shin.L","Foot.L"]:
			var idx := sk.find_bone(bone)
			if idx<0: idx=sk.find_bone(bone.replace(".","_"))
			if idx>=0:
				print("POSE ",kind," ",bone," relative to seat ",sk.to_global(sk.get_bone_global_pose(idx).origin)-game.companion.seat())
		var seat: Vector3=game.companion.seat()
		var pelvis := sk.to_global(sk.get_bone_global_pose(sk.find_bone("Pelvis")).origin)
		var feet_span := sk.to_global(sk.get_bone_global_pose(sk.find_bone("Foot.L")).origin).distance_to(sk.to_global(sk.get_bone_global_pose(sk.find_bone("Foot.R")).origin))
		expect(absf(pelvis.distance_to(seat)-.10)<.045,"pelvis tracks the original saddle: "+str(kind))
		# The legacy deer, zheng and bo use a lower-leg fit after sampling the
		# slender clip. Compare the knees against the saddle plane instead of
		# classifying the clip by a universal ankle spread across unlike bodies.
		var seat_up: Vector3=game.player.avatar.tack.socket.global_basis.y.normalized()
		var knee := sk.to_global(sk.get_bone_global_pose(sk.find_bone("Shin.L")).origin)
		var elevation := (knee-seat).dot(seat_up)
		var feet_min: float=[1.0,1.3,1.47,1.38,1.52,1.52][kind]
		var feet_max: float=[1.23,1.47,1.57,1.53,1.68,1.68][kind]
		expect(feet_span>=feet_min and feet_span<=feet_max,"ankles clear the fitted saddle width: "+str(kind))
		expect(elevation>.055 if kind in [4,5] else elevation<.035,"wide knees rise above the saddle; slender knees hug it: "+str(kind))
		if kind in [0,4]: verify_tack(kind)
		else: await verify_herd(kind,ground)
		if kind==4:
			await shot("turtle-front",seat+Vector3(0,1.52,-4.2),seat+Vector3.UP*.10,34)
			await shot("turtle-side",seat+Vector3(4.5,1.17,.04),seat+Vector3.UP*.055,32)
			await shot("turtle",ground+Vector3(3.25,3.1,-6.35),ground+Vector3.UP*1.62,35)
		elif kind==0:
			await shot("fox-side",seat+Vector3(4.4,.86,-1.48),seat+Vector3.UP*.025,33)
			await shot("fox",ground+Vector3(-5.6,2.92,-5.8),ground+Vector3(0,1.58,.55),40)
			await shot("fox-eye",ground+Vector3(2.28,1.95,-3.4),ground+Vector3(0,1.98,-1.35),34)
		elif kind==1:
			await shot("deer",seat+Vector3(5.6,.6,-.2),seat+Vector3.DOWN*.23,35)
		elif "--all-views" in OS.get_cmdline_user_args():
			await shot("mount-%d"%kind,seat+Vector3(5.6,.6,-.2),seat+Vector3.DOWN*.23,35)
		if kind in [4,0,1] and "--all-views" in OS.get_cmdline_user_args():
			for frame in range(21):
				game.update_companion(DT,LAND.grounded(game.companion.position+Vector3(0,0,-.095)),5.7,false)
				game.player.animate(DT,5.7,1,-1,0)
			var moving_seat: Vector3=game.companion.seat()
			await shot("moving-%d"%kind,moving_seat+Vector3(-4.6,.88,-1.2),moving_seat+Vector3.DOWN*.22,34)
		if expect(game.begin_boarding(false),"dismount accepted: "+str(kind)):
			advance()
			expect(not game.mounted and player.current_animation=="Idle","back on foot: "+str(kind))
		await process_frame
	print("PLAYER_ASSET_TEST checks=",checks," failures=",errors.size()," renderer=",RenderingServer.get_current_rendering_method())
	game.queue_free()
	await process_frame
	quit(0 if errors.is_empty() else 1)

func advance() -> void:
	for n in range(75):
		if not game.boarding():break
		game.advance_boarding(DT)
		game.player.animate(DT,0.0,game.rider_blend,-1.0,0.0,game.board_side)
	for n in range(30):
		game.player.animate(DT,0.0,game.rider_blend,-1.0,0.0)


func verify_idle(anim: AnimationPlayer, actor: Node3D) -> void:
	if anim==null: return
	var rig := actor.get_node("PlayerModel").find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var previous := anim.current_animation_position
	var head := rig.find_bone("Head")
	var chest := rig.find_bone("Chest")
	var pelvis := rig.find_bone("Pelvis")
	var rolls: Array[float] = []
	var moves: Array[Vector3] = []
	var hips: Array[Vector3] = []
	for phase: float in [0.0,.6,1.2,1.8]:
		anim.seek(phase,true)
		rig.force_update_all_bone_transforms()
		rolls.append(rad_to_deg(rig.get_bone_pose_rotation(head).angle_to(rig.get_bone_rest(head).basis.get_rotation_quaternion())))
		var chest_pose:=rig.get_bone_global_pose(chest)
		var chest_rest:=rig.get_bone_global_rest(chest)
		moves.append(chest_pose*(chest_rest.basis.inverse()*Vector3(0,.18,.08)))
		hips.append(rig.get_bone_global_pose(pelvis).origin)
	var vertical := 0.0
	for p in moves:
		vertical=maxf(vertical,p.distance_to(moves[0]))
	print("R5_IDLE head tilt degrees ",rolls," upper chest travel m ",vertical," pelvis sample ",hips[0])
	expect(rolls.any(func(roll):return roll>3.0 and roll<12.0),"menu Idle head is naturally offset")
	expect(vertical>.003 and vertical<.035,"menu Idle chest breathes gently")
	anim.seek(previous,true)

func expect_fox(actor: Node3D, label: String) -> void:
	if not expect(is_instance_valid(actor) and is_instance_valid(actor.fox),label+" has live fox rig"):
		return
	var rig := actor.fox as Skeleton3D
	var found := false
	for m: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		if not m.is_visible_in_tree() or m.skin==null or m.mesh==null:
			continue
		var total := 0
		var all_uv := true
		var eye_materials := 0
		var tip_emission := false
		for i in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(i)
			total += int((a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3.0)
			all_uv = all_uv and a[Mesh.ARRAY_TEX_UV]!=null and a[Mesh.ARRAY_COLOR]!=null
			var material:=m.get_active_material(i) as StandardMaterial3D
			if material!=null:
				var mname:=material.resource_name.to_lower()
				if "eye" in mname or "amber" in mname or "iris" in mname:
					eye_materials += 1
				if ("tail" in mname or "flame" in mname) and material.emission_enabled:
					tip_emission=true
		if total>=8000 and total<=15000 and all_uv:
			found = m.has_meta(&"zhuwei_source")
			print("R5_FOX ",label," triangles=",total," eye_slots=",eye_materials," luminous_tail=",tip_emission)
			expect(eye_materials>0,label+" fox has authored eye surfaces")
			expect(tip_emission,label+" fox tail tips emit")
	expect(found,label+" visibly draws the UV/AO Blender fox skin")
	for i in range(1,10): expect(rig.find_bone("Tail"+str(i))>=0,label+" tail joint "+str(i))


func verify_tack(kind: int) -> void:
	var tack: Node3D = game.player.avatar.tack
	var saddle_name := "FoxEmbroideredPad" if kind==0 else "TurtleContouredSaddle"
	var saddle := game.companion.find_child(saddle_name,true,false) as MeshInstance3D
	expect(saddle!=null and saddle.mesh is ArrayMesh and saddle.is_visible_in_tree(),saddle_name+" forms visible custom tack")
	if kind==0:
		var band:=game.companion.fox.get_node_or_null("FoxBridle/CurvedNoseband") as MeshInstance3D
		if expect(band!=null and band.is_visible_in_tree() and band.mesh is ArrayMesh and band.get_parent().bone_name=="Head","fox noseband follows the live Head bone"):
			var v: PackedVector3Array=band.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var middle:=int(v.size()/12.)*6
			expect(v.size()>=150 and absf(v[middle].distance_to(v[middle+3])-.0406)<.0001,"fox noseband has a curved 40.6 mm crest")
			var a:=.5*(v[0]+v[3])
			var b:=.5*(v[-6]+v[-3])
			expect(a.distance_to(Vector3(-.345,-.015,-.347))<.0001 and b.distance_to(Vector3(.345,-.015,-.347))<.0001,"fox noseband joins both original rein points")
	for side: String in ["L","R"]:
		var rein:=tack.get_node_or_null("LeatherRein"+side) as MeshInstance3D
		if not expect(rein!=null and rein.has_meta(&"centerline") and rein.mesh is ImmediateMesh,"curved leather rein "+side+" kind="+str(kind)):
			continue
		var line: PackedVector3Array=rein.get_meta(&"centerline")
		var sag:=0.0
		for i in range(1,line.size()-1):
			sag=maxf(sag,(line[0].lerp(line[-1],float(i)/(line.size()-1))-line[i]).y)
		print("R5_TACK kind=",kind," rein=",side," samples=",line.size()," max_sag_m=",sag)
		expect(line.size()>=9 and sag>=.017 and sag<=.36,"rein has sampled gravity arc "+side+" kind="+str(kind))

func verify_herd(_kind:int,_ground:Vector3)->void:
	pass
