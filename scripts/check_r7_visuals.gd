extends "res://scripts/check_r6_visuals.gd"
## Fresh user profile only. Godot --script res://scripts/check_r7_visuals.gd
## Optional user args: --proof=/absolute/path (graphical), --portrait,
## --direct (skip guide/settings/creator roundtrips for a faster retake),
## --baseline (run this script externally against an unmodified R6 checkout).
## Menu, entry and ride pictures use the real cameras. Only the valley
## comparison pictures use a fixed observation position without the HUD.

var baseline := "--baseline" in OS.get_cmdline_user_args()
var vertical := "--portrait" in OS.get_cmdline_user_args()

func settle_menu() -> void:
	if game.pages.anim != null and game.pages.anim.is_valid():
		game.pages.anim.custom_step(1.0)
	await process_frame
	await process_frame

func menu_margins() -> void:
	var rig := game.title_scene.fox.fox as Skeleton3D
	var mesh := rig.get_node("CandleFoxSkinnedMesh") as MeshInstance3D
	var points: Array = []
	for i in mesh.mesh.get_surface_count():
		var arrays := mesh.mesh.surface_get_arrays(i)
		for j in arrays[Mesh.ARRAY_VERTEX].size():
			var p: Vector3 = arrays[Mesh.ARRAY_VERTEX][j]
			if p.y < 2.425 or arrays[Mesh.ARRAY_WEIGHTS][j*4] < .999: continue
			var bind: int = arrays[Mesh.ARRAY_BONES][j*4]
			var bone := mesh.skin.get_bind_bone(bind)
			if bone >= 0: points.append([bone,mesh.skin.get_bind_pose(bind)*p,p.z < 0])
	var camera: Camera3D = game.camera
	var size := root.get_visible_rect().size
	var ear := size.y
	var tail := size.y
	var right := size.x
	# One entire period of the live title camera's slow x drift.
	for frame in 181:
		game.title_scene.tick(game,1.0/6.0)
		rig.force_update_all_bone_transforms()
		var poses: Array[Transform3D] = []
		for i in rig.get_bone_count():
			poses.append(rig.global_transform*rig.get_bone_global_pose(i))
		for p in points:
			var pixel := camera.unproject_position(poses[p[0]]*p[1])
			if p[2]: ear = minf(ear,pixel.y)
			else: tail = minf(tail,pixel.y)
			right = minf(right,size.x-pixel.x)
	print("MENU_SAFE_AREA logical=",size," samples=",points.size()," ear_top=",ear," tail_top=",tail," right=",right)
	expect(points.size()>0 and ear>0 and tail>0 and right>0 and ear<size.y and tail<size.y,"Fox upper silhouette remains inside the title for 30 seconds")

func title_style() -> void:
	var titles := {}
	for label: Label in game.pages.menu_body.find_children("*","Label",true,false):
		if label.is_visible_in_tree(): titles[label.text] = label.get_theme_font_size("font_size")
	expect(titles.get("山海驭兽录")==56 and titles.get("踏入青丘暮谷，与山海异兽同行")==17,"live gold title and subtitle sizes")
	var texture := game.pages.shade.texture as GradientTexture2D
	if vertical:
		expect(texture!=null and texture.fill_to==Vector2.DOWN and texture.gradient.sample(0.0).a<.10 and texture.gradient.sample(1.0).a>.95,"portrait shade preserves the upper scene")
	else:
		expect(texture!=null and texture.fill_to==Vector2.RIGHT and texture.gradient.sample(0.0).a>.8 and texture.gradient.sample(.38).a>.10 and texture.gradient.sample(.45).a<.001 and texture.gradient.sample(.8).a<.001,"shade protects the subtitle and fades by 45%")
	var panel := game.pages.view.theme.get_stylebox("panel","PanelContainer") as StyleBoxFlat
	expect(panel!=null and panel.bg_color.is_equal_approx(Color(16./255.,26./255.,28./255.,.68)) and panel.corner_radius_top_left==6 and panel.border_width_left==1,"live ink and gold panel theme")

func menu_pages() -> void:
	for pair in [[&"guide",&"guide",&"back"],[&"settings",&"settings",&"back"],[&"customize",&"create",&"create_cancel"]]:
		if not expect(game.pages.actions.has(pair[0]),"title action "+String(pair[0])): return
		game.pages.actions[pair[0]].pressed.emit()
		await settle_menu()
		if not expect(game.pages.current==pair[1] and game.pages.actions.has(pair[2]),"live page "+String(pair[1])): return
		if not vertical: await shot(String(pair[1]))
		game.pages.actions[pair[2]].pressed.emit()
		await settle_menu()
		if not expect(game.pages.current==&"title","return to title from "+String(pair[1])): return

func fog_check(late: bool) -> void:
	var env: Environment = game.life.environment
	var label := "dusk" if late else "day"
	print("VALLEY ",label," color=",env.fog_light_color," depth=",Vector3(env.fog_depth_begin,env.fog_depth_end,env.fog_depth_curve)," height=",Vector2(env.fog_height,env.fog_height_density)," scatter/sky/aerial=",Vector3(env.fog_sun_scatter,env.fog_sky_affect,env.fog_aerial_perspective)," density=",env.fog_density)
	expect(env.fog_enabled and env.fog_mode==Environment.FOG_MODE_DEPTH and not env.volumetric_fog_enabled,label+" non-volumetric depth fog")
	if baseline: return
	expect(Vector3(env.fog_depth_begin,env.fog_depth_end,env.fog_depth_curve).is_equal_approx(Vector3(42,195,1.35)),label+" depth 42/195/1.35")
	expect(Vector2(env.fog_height,env.fog_height_density).is_equal_approx(Vector2(2.5,.032)),label+" height 2.5/.032")
	expect(Vector3(env.fog_sun_scatter,env.fog_sky_affect,env.fog_aerial_perspective).is_equal_approx(Vector3(.38,.78,.45)),label+" scatter/sky/aerial")
	var tint := env.fog_light_color
	expect((tint.r>tint.g and tint.g>tint.b and tint.b<.66) if late else tint.is_equal_approx(Color(.84,.77,.66)),label+" warm mist")

func scene_detail() -> void:
	expect(game.find_child("QingqiuGate",true,false)!=null,"retained QingqiuGate")
	var counts := {}
	var verges := {}
	var foliage := {}
	var glow := false
	for child in game.find_children("*","GeometryInstance3D",true,false):
		var mesh: Mesh
		var count := 1
		if child is MeshInstance3D: mesh = child.mesh
		elif child is MultiMeshInstance3D and child.multimesh!=null:
			mesh = child.multimesh.mesh
			count = child.multimesh.instance_count
			if String(child.name).begins_with("Verge"): verges[String(child.name)] = count
		if mesh!=null and mesh.resource_name.begins_with("Qingqiu"):
			var key := mesh.resource_name
			counts[key] = counts.get(key,0)+count
			if key in ["QingqiuPine","QingqiuMaple"] and not foliage.has(key):
				for i in mesh.get_surface_count():
					var leaves := mesh.surface_get_material(i) as ShaderMaterial
					if leaves!=null and leaves.shader.resource_path=="res://qingqiu_wind.gdshader":
						foliage[key] = mesh.surface_get_arrays(i)[Mesh.ARRAY_COLOR]!=null
			if key=="QingqiuFungus" and mesh.get_surface_count()>=2:
				var gills := mesh.surface_get_material(1) as StandardMaterial3D
				glow = gills!=null and gills.emission_enabled and gills.emission_energy_multiplier>0
	print("SCENE_INSTANCES ",counts," verge=",verges)
	if baseline: return
	expect(foliage.get("QingqiuPine",false) and foliage.get("QingqiuMaple",false),"pine and maple foliage receives vertex colors and wind")
	expect(glow,"emissive fungus gills")
	for key in ["QingqiuPine","QingqiuMaple","QingqiuEscarpment","QingqiuPebble","QingqiuFungus"]:
		expect(counts.get(key,0)>0,key+" present in live map")
	expect(verges.get("VergeClover",0)+verges.get("VergeShrubs",0)==350 and verges.get("VergeShrubs",0)>0,"350 verge plants (+40%) including shrubs")
	expect(verges.get("VergePebbles",0)==350,"350 verge stones")

func check_ride() -> void:
	var ground := LAND.ground(-7.1,-12.2)
	var heights := {}
	for kind: int in [4,5,2]:
		game.player.global_position = LAND.grounded(ground+Vector3(-1.9,0,-.25))
		game.player.rotation.y = .1
		game.party[kind] = {"level":1,"xp":0,"bond":1}
		game.set_companion(kind)
		game.companion.position = ground
		game.companion.rotation.y = 0
		for i in 31: game.companion.animate(DT)
		if not expect(game.begin_boarding(true),"boarding "+str(kind)): continue
		advance()
		game.update_camera(DT,true)
		await process_frame
		await process_frame
		var seat: Vector3 = game.companion.seat()
		heights[kind] = game.camera.global_position.y-seat.y
		print("RIDE kind=",kind," camera relative to seat=",game.camera.global_position-seat," fov=",game.camera.fov)
		expect(game.mounted and game.player.position.distance_to(game.rider_root(seat))<.1,"original ride anchor "+str(kind))
		expect(game.camera.current and game.camera.is_position_in_frustum(seat),"in-frame seat "+str(kind))
		if not baseline:
			var contacts := game.get_node("LookDevContactShadows")
			var feet := {}
			for item in contacts.decals:
				if item.source.get_ref()==game.companion and item.blob.is_visible_in_tree(): feet[item.foot] = true
			expect(feet.has_all([-1,0,1,2,3]),"body + 4 contacts "+str(kind)+" "+str(feet.keys()))
		if kind!=2: await shot("ride-"+str(kind))
		if expect(game.begin_boarding(false),"dismount "+str(kind)): advance()
		await process_frame

	if not baseline:
		expect(heights.has_all([4,5,2]) and heights[4] < heights[2]-.2 and heights[5] < heights[2]-.2,"wide mount camera lower than slender on same terrain")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="): out = arg.trim_prefix("--proof=")
	if not out.is_empty() and (DisplayServer.get_name()=="headless" or not out.is_absolute_path() or DirAccess.make_dir_recursive_absolute(out)!=OK):
		printerr("Use a graphical display and an absolute writable --proof= directory")
		quit(2)
		return
	if DisplayServer.get_name()=="headless":
		root.size = Vector2i(540,960) if vertical else Vector2i(1280,720)
	game = WORLD.instantiate()
	root.add_child(game)
	current_scene = game
	game.set_physics_process(false)
	game.set_process(false)
	if game.has_saved or game.title_scene==null or not game.pages.actions.has(&"new"):
		printerr("A fresh test profile with a live main menu is required")
		quit(2)
		return
	for i in 30: game.title_scene.tick(game,DT)
	await settle_menu()
	print("TITLE screen=",root.size," fov=",game.camera.fov," portrait=",game.portrait)
	expect(game.camera.current and game.portrait==vertical and is_equal_approx(game.camera.fov,59.0 if vertical else 46.0),"real title camera")
	expect(game.title_scene.traveler.get_node_or_null("PlayerModel")!=null,"imported traveler on cover")
	if not baseline:
		expect(ResourceLoader.exists("res://assets/ui/shanhai_theme.tres"),"theme asset")
		title_style()
		if not vertical: expect(game.pages.menu_body.get_theme_constant("separation")==14,"menu spacing")
	await shot("menu")
	menu_margins()
	if "--direct" not in OS.get_cmdline_user_args(): await menu_pages()
	if not game.pages.actions.has(&"new"):
		quit(1)
		return
	game.pages.actions[&"new"].pressed.emit()
	for n in 25:
		await process_frame
		if not game.preparing_camera and game.title_scene==null: break
	if not expect(not game.paused and game.title_scene==null and not game.preparing_camera,"New Journey enters the map"):
		quit(1)
		return
	game.life.minute = 480
	game.dusk = 0.0
	game.life.update_world(game)
	game.update_camera(DT,true)
	game.update_hud(DT)
	await process_frame
	await shot("entry")
	scene_detail()
	fog_check(false)
	if not vertical:
		await check_ride()
		game.hud.hide()
		for layer in game.camera.get_children():
			if layer is CanvasLayer: layer.hide()
		if game.framing!=null: game.framing.apply_visibility({},0.0,true)
		await shot("valley-day",Vector3(-5,14,10),Vector3(-5,5,-65),49)
	game.dusk = 1.0
	game.life.update_world(game)
	fog_check(true)
	if not vertical: await shot("valley-dusk",Vector3(-5,14,10),Vector3(-5,5,-65),49)
	print("R7_WITNESS checks=",checks," failures=",errors.size()," renderer=",RenderingServer.get_current_rendering_method()," portrait=",vertical," baseline=",baseline)
	game.queue_free()
	await process_frame
	quit(0 if errors.is_empty() else 1)
