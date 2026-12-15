extends "res://scripts/check_r5_visuals.gd"
## Title -> New Journey -> world -> summon -> mount -> dismount each beast.
## Optional graphical proof: -- --proof=/absolute/output
const Herd = preload("res://herd_model.gd")

func verify_herd(kind:int,ground:Vector3)->void:
	var actor: Node3D=game.companion
	var tag:String=Herd.STEM[kind]
	if not expect(actor.herd!=null,tag+" imported mount"): return
	var view:=actor.herd as Herd
	expect(view.asset.is_visible_in_tree() and view.asset.scene_file_path.ends_with(tag+".glb"),tag+" uses exported scene")
	expect(actor.saddle.position.is_equal_approx(Herd.MOUNT[kind]) and view.anchor.position.is_equal_approx(actor.saddle.position),tag+" MountAnchor matches RideAnchor")
	var meshes:=view.asset.find_children("*","MeshInstance3D",true,false)
	var complete:=not meshes.is_empty()
	var triangles:=0
	var eyes:=false
	for mesh:MeshInstance3D in meshes:
		complete=complete and mesh.is_visible_in_tree() and mesh.skin!=null
		for i in mesh.mesh.get_surface_count():
			var data:=mesh.mesh.surface_get_arrays(i)
			var m:=mesh.get_active_material(i) as StandardMaterial3D
			complete=complete and m!=null and m.vertex_color_use_as_albedo and data[Mesh.ARRAY_TEX_UV]!=null and data[Mesh.ARRAY_COLOR]!=null
			triangles+=int((data[Mesh.ARRAY_INDEX].size() if data[Mesh.ARRAY_INDEX]!=null else data[Mesh.ARRAY_VERTEX].size())/3.0)
			eyes=eyes or "eye" in m.resource_name.to_lower() or "iris" in m.resource_name.to_lower()
	expect(complete and eyes,tag+" visible UV/AO skin and eye surfaces")
	expect(triangles>=9000 and triangles<=14000,tag+" tris="+str(triangles))
	var player:=view.asset.find_child("AnimationPlayer",true,false) as AnimationPlayer
	for name:String in ["Idle_Breathe","Run"]:
		var length:=2.5 if name=="Idle_Breathe" else .75
		expect(player!=null and player.has_animation(name) and absf(player.get_animation(name).length-length)<.011 and player.get_animation(name).loop_mode==Animation.LOOP_LINEAR,tag+" "+name+" duration and loop")
	var wild:Node3D
	for individual in game.beasts:
		if individual.kind==kind:
			wild=individual
			break
	expect(wild!=null and wild.herd!=null and wild.herd.asset!=view.asset and wild.herd.asset.scene_file_path==view.asset.scene_file_path,tag+" wild and owned share source, not pose")
	var pad:=actor.saddle.get_node_or_null("HerdEmbroideredPad") as MeshInstance3D
	expect(pad!=null and pad.mesh is ArrayMesh and pad.is_visible_in_tree(),tag+" embroidered fitted pad")
	var tack:Node3D=game.player.avatar.tack
	for side:int in [-1,1]:
		var suffix:="L" if side<0 else "R"
		var rein:=tack.get_node_or_null("LeatherRein"+suffix) as MeshInstance3D
		if not expect(rein!=null and rein.has_meta(&"centerline") and rein.mesh is ImmediateMesh,tag+" leather "+suffix):continue
		var line:PackedVector3Array=rein.get_meta(&"centerline")
		var sag:=0.
		for i in range(1,line.size()-1):
			sag=maxf(sag,(line[0].lerp(line[-1],float(i)/(line.size()-1))-line[i]).y)
		var end:Vector3=actor.head.get_node("CheekRing"+suffix).global_position
		expect(line.size()>=9 and sag>=.017 and sag<=.36 and tack.to_global(line[-1]).distance_to(end)<.002,tag+" curved at bit "+suffix+" sag="+str(sag))
	var framing:Vector3=ground+[Vector3.ZERO,Vector3(0,2.36,-.1),Vector3(0,2.36,.39),Vector3(0,2.04,.14),Vector3.ZERO,Vector3(0,2.58,.18)][kind]
	var offset:Vector3=[Vector3.ZERO,Vector3(-8.18,1.07,-5.31),Vector3(-8.35,1.28,-5.08),Vector3(-7.4,1.21,-4.7),Vector3.ZERO,Vector3(-9.42,1.4,-5.69)][kind]
	await shot(tag,framing+offset,framing,34.)
	if "--close" in OS.get_cmdline_user_args():
		var at:Vector3=actor.seat()
		await shot(tag+"-side",at+Vector3(-5.75,.46,-1.56),at+Vector3(0,-.12,-.56),32.)
		var face:Vector3=actor.head.global_position
		await shot(tag+"-eye",face+Vector3(-2.8,.79,-3.76),face+Vector3(0,.27,-.34),35.)


func shot(label:String,eye:=Vector3.ZERO,focus:=Vector3.ZERO,fov:=42.)->void:
	if out.is_empty():return
	if eye!=Vector3.ZERO:
		game.camera.fov=fov
		game.camera.look_at_from_position(eye,focus)
	# Wait for the viewport itself, not a timer or an arbitrary draw count.
	await RenderingServer.frame_post_draw
	var err:=root.get_texture().get_image().save_png(out.path_join(label+".png"))
	expect(err==OK,RenderingServer.get_current_rendering_method()+" frame "+label)
