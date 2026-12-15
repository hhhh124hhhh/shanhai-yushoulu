extends SceneTree
## Rebuild the four game-book plates from the actual skinned actors. Use GL,
## --resolution 1152x648 --script res://scripts/render_herd_book.gd -- /absolute/output
const Beast = preload("res://beast.gd")
var stage: Node3D
func _initialize()->void:
	call_deferred("run")
func key(at:Vector3,tone:Color,energy:float)->void:
	var sun:=DirectionalLight3D.new()
	stage.add_child(sun)
	sun.light_color=tone
	sun.light_energy=energy
	sun.look_at_from_position(at,Vector3.ZERO)
func run()->void:
	var folder:=OS.get_cmdline_user_args()[0]
	if DisplayServer.get_name()=="headless" or not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		quit(2)
		return
	stage=Node3D.new()
	root.add_child(stage)
	var camera:=Camera3D.new()
	stage.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.environment=Environment.new()
	camera.environment.background_mode=Environment.BG_COLOR
	camera.environment.background_color=Color("#142c2f")
	camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color=Color("#f2f2f2")
	camera.environment.ambient_light_energy=.53
	key(Vector3(3,5,-6),Color("#fff0df"),1.0)
	key(Vector3(-4,2,-3),Color("#abddfc"),.44)
	key(Vector3(2,3,4),Color("#ffdb9b"),1.28)
	for k:int in [1,2,3,5]:
		var actor:=Beast.new()
		stage.add_child(actor)
		actor.build(k,false)
		if actor.herd==null:
			push_error("Missing imported model "+str(k))
			actor.free()
			continue
		# Frame actual projected geometry including the highest tail and all
		# antler branches, not only the shoulder/seat coordinates.
		camera.look_at_from_position(Vector3(8.1,2.15,-7.1),Vector3.ZERO)
		var camera_space := camera.global_transform.affine_inverse()
		var bounds := Rect2()
		var initial:=true
		for mesh:MeshInstance3D in actor.herd.asset.find_children("*","MeshInstance3D",true,false):
			var xf:=camera_space*mesh.global_transform
			for i in mesh.mesh.get_surface_count():
				for p:Vector3 in mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					var local:=xf*p
					var point:=Vector2(local.x,local.y)
					if initial:
						bounds=Rect2(point,Vector2.ZERO)
						initial=false
					else:
						bounds=bounds.expand(point)
		camera.size=maxf(bounds.size.y,bounds.size.x*9./16.)*1.15
		camera.translate_object_local(Vector3(bounds.get_center().x,bounds.get_center().y,0.))
		for i in 3:
			await process_frame
			RenderingServer.force_draw()
		var err:=root.get_texture().get_image().save_png(folder.path_join(str(k)+".png"))
		print("CODEX_R6 ",k," ",err)
		actor.free()
	stage.queue_free()
	await process_frame
	quit()
