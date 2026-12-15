extends SceneTree
const W = preload("res://world.tscn")
const Land = preload("res://landscape.gd")
const Production = preload("res://production_assets.gd")
var verdict : Array[String] = []
var game: Node3D
func _initialize() -> void:
	call_deferred("run")
func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		verdict.append(label)
func run() -> void:
	set_meta(&"enter_fresh",true)
	game = W.instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	game.set_physics_process(false)
	for i in range(6):
		await physics_frame
	var gate := game.find_child("QingqiuGate",true,false) as Node3D
	expect(gate != null,"main world replaced the procedural station gate")
	if gate != null:
		expect(gate.find_children("GatePier*Collision","StaticBody3D",true,false).size()==4,"four pillar bodies")
		expect(gate.find_children("*","CollisionShape3D",true,false).size()==8,"eight geometry-derived compound collision pieces")
		for n in range(4):
			var x: float = Production.PIER_X[n]
			var pos := Land.ground(x,12)+Vector3.UP*.65
			var query := PhysicsRayQueryParameters3D.create(pos+Vector3(0,0,1.0),pos-Vector3(0,0,1.0))
			var hit := gate.get_world_3d().direct_space_state.intersect_ray(query)
			expect(not hit.is_empty() and hit.collider.name == "GatePier%dCollision"%n,"registered physical ray hit on post %d" % n)
		var pos := Land.ground(0,12)+Vector3.UP*.65
		var query := PhysicsRayQueryParameters3D.create(pos+Vector3(0,0,1.0),pos-Vector3(0,0,1.0))
		expect(gate.get_world_3d().direct_space_state.intersect_ray(query).is_empty(),"original central walking lane remains open")
		inspect_materials(gate, ["mat_mossstone","mat_cinnabarwood","mat_rooftile","mat_agedbronze","mat_lanternglow"])
	game.party[4]={"level":1,"xp":0,"bond":1}
	game.set_companion(4)
	var beast := game.companion as Node3D
	expect(beast != null and not beast.production_pose.is_empty(),"species 4 uses the imported rig when summoned normally")
	if beast != null and not beast.production_pose.is_empty():
		var at := Land.ground(0,15)
		beast.position = at
		beast.rotation.y = 0.0
		game.player.position = Land.ground(-1.8,15.1)
		var model := beast.find_child("XuanGuiModel",true,false)
		inspect_materials(model,["mat_shellbronze","mat_runeglow","mat_beastskin","mat_eye"])
		var skeleton := beast.production_pose.skeleton as Skeleton3D
		var player := beast.production_pose.player as AnimationPlayer
		var idle := player.get_animation("Idle_Breathe")
		expect(skeleton.get_bone_count() == 12,"12 exported joints imported")
		expect(absf(idle.length-2.5)<.02 and idle.loop_mode == Animation.LOOP_LINEAR,"Idle_Breathe replays as a 2.5-second loop")
		expect(is_instance_valid(beast.find_child("RideAnchor",true,false)) and beast.saddle.position.is_equal_approx(Vector3(0,1.64,.03)),"original rider attachment position preserved")
		var head := skeleton.find_bone("Head")
		var head0 := skeleton.get_bone_pose_rotation(head)
		for n in range(28):
			beast.animate(1.0/60.0)
		expect(absf(head0.dot(skeleton.get_bone_pose_rotation(head)))<.999997,"idle head animates in world")
		expect(game.begin_boarding(true),"ordinary mounting starts")
		for n in range(75):
			if not game.boarding(): break
			game.advance_boarding(1.0/60.0)
		expect(game.mounted,"ordinary 玄龟 mounting completes")
		expect(game.player.position.distance_to(game.rider_root(beast.seat()))<.10,"rider follows old saddle socket")
		var limb := skeleton.find_bone("LegFL")
		var leg0 := skeleton.get_bone_pose_rotation(limb)
		for n in range(15):
			beast.position = Land.grounded(beast.position+Vector3.FORWARD*.052)
			beast.animate(1.0/60.0)
		expect(absf(leg0.dot(skeleton.get_bone_pose_rotation(limb)))<.99999 and not player.is_playing(),"walking drives skin from the game stepper rather than looping the idle")
		expect(game.begin_boarding(false),"ordinary dismount starts")
		for n in range(45):
			if not game.boarding(): break
			game.advance_boarding(1.0/60.0)
		expect(not game.mounted,"ordinary dismount completes")
	print("PRODUCTION_ASSETS_TEST failures=",verdict.size())
	game.queue_free()
	await process_frame
	quit(0 if verdict.is_empty() else 1)

func inspect_materials(model: Node, required: Array) -> void:
	var found := {}
	var valid := true
	for n: Node in model.find_children("*","MeshInstance3D",true,false):
		var mi := n as MeshInstance3D
		for i in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(i) as StandardMaterial3D
			if mat == null: continue
			var id := mat.resource_name.to_lower()
			valid = valid and mat.vertex_color_use_as_albedo
			if "glow" in id:
				valid = valid and mat.emission_enabled and is_equal_approx(mat.emission_energy_multiplier,1.8)
			elif "bronze" in id:
				valid = valid and mat.metallic >= .50
			elif "eye" not in id:
				valid = valid and mat.roughness >= .80
			found[id]=true
	expect(valid,"Godot vertex AO / roughness / bronze / emission parameters verified")
	for id: String in required:
		expect(found.has(id),"Godot material slot "+id)
