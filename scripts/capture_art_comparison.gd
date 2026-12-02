extends SceneTree

const WORLD = preload("res://world.tscn")
const Land = preload("res://landscape.gd")
var scene: Node3D
var out := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			out = arg.trim_prefix("--output=")
	if out.is_empty():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var battle := "--practice" in OS.get_cmdline_user_args()
	set_meta(&"enter_guardian_practice" if battle else &"enter_fresh",true)
	if "--tutorial-hud" in OS.get_cmdline_user_args():
		set_meta(&"enter_tutorial",true)
	scene = WORLD.instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 360:
		await process_frame
		if i > 50 and not scene.preparing_camera and scene.pages.current == &"":
			break
	if battle:
		var eye := Land.ground(5.7,-77.9)+Vector3.UP*3.3
		var target := Land.ground(-0.20,-92.8)+Vector3.UP*2.5
		scene.set_physics_process(false)
		scene.set_process(false)
		scene.camera.fov = 56
		scene.camera.look_at_from_position(eye,target)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var error := root.get_texture().get_image().save_png(out+"/practice.png")
		print("ART BATTLE SNAPSHOT ",error," eye=",eye," target=",target," practice=",scene.practice)
		quit(error)
		return
	if "--tour" in OS.get_cmdline_user_args():
		scene.set_physics_process(false)
		scene.set_process(false)
		for shot in [
			["10-post-night",Vector3(0,0,18),0.0,1300.0],
			["11-red-leaf-dusk",Vector3(-16,0,-22),0.20,1120.0],
			["12-tarn-bank",Vector3(8,0,-43),PI,720.0],
			["13-tinglan-ridge",Vector3(23,0,-51),-0.75,720.0],
			["14-return-gate",Vector3(3,0,-86),0.18,1100.0],
			["15-firewood-crossing",Vector3(19,0,-128),-0.22,1045.0],
			["16-reflection-terrace",Vector3(-16,0,-165),0.30,740.0],
			["17-jianmu-approach",Vector3(-3,0,-219),0.02,775.0],
		]:
			scene.player.position = Land.grounded(shot[1])
			scene.yaw = shot[2]
			scene.player.rotation.y = shot[2]
			scene.dusk = 1.0 if scene.player.position.z < -88.0 else 0.0
			scene.life.minute = shot[3]
			scene.life.update_world(scene)
			scene.life.precipitation.visible = scene.life.weather() >= 2
			scene.toast_time = 0.0
			scene.update_camera(0,true)
			scene.update_hud()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var err := root.get_texture().get_image().save_png(out+"/"+shot[0]+".png")
			print("ART TOWN ",shot[0]," at=",scene.player.position," climate=",scene.life.stamp()," error=",err)
		quit()
		return
	if "--snapshot" in OS.get_cmdline_user_args():
		scene.life.minute = 480.0
		scene.life.update_world(scene)
		scene.update_camera(0,true)
		scene.update_hud()
		scene.set_physics_process(false)
		scene.set_process(false)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+"/default-camera.png")
		scene.hud.hide()
		var eye := Land.ground(0,24.8)+Vector3(0,2.65,0)
		var target := Land.ground(0,15.5)+Vector3(0,1.72,0)
		scene.set_physics_process(false)
		scene.set_process(false)
		scene.camera.fov = 55
		scene.camera.look_at_from_position(eye,target)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var result := root.get_texture().get_image().save_png(out+"/station.png")
		print("ART SNAPSHOT ",result," eye=",eye," target=",target)
		if "--lighting-study" in OS.get_cmdline_user_args():
			for child in scene.get_children():
				if child is DirectionalLight3D:
					child.add_to_group("art_sun")
				if child is WorldEnvironment:
					child.add_to_group("art_environment")
			var sun: DirectionalLight3D = get_first_node_in_group("art_sun")
			var environment: Environment = get_first_node_in_group("art_environment").environment
			for setup in [
				["b1-sidelight",Vector3(-42,-101,0),"#ffe1ba",1.02,"#bed2df",0.63,0.36],
				["b2-high-key",Vector3(-58,-132,0),"#ffecd6",0.91,"#b5c9cc",0.56,0.50],
				["b3-overcast",Vector3(-48,-85,0),"#f2e9db",0.66,"#c4d7df",0.76,0.27],
			]:
				sun.rotation_degrees = setup[1]
				sun.light_color = Color(setup[2])
				sun.light_energy = setup[3]
				environment.ambient_light_color = Color(setup[4])
				environment.ambient_light_energy = setup[5]
				sun.shadow_opacity = 1.0-setup[6]
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out+"/"+setup[0]+".png")
		quit(result)
		return
	var phases: Array[Dictionary] = []
	for code in [KEY_W,KEY_S,KEY_W]:
		var samples := PackedFloat64Array()
		var start_position: Vector3 = scene.player.position
		var finish := Engine.get_physics_frames()+240
		send_key(code,true)
		var before := Time.get_ticks_usec()
		while Engine.get_physics_frames() < finish:
			await process_frame
			var now := Time.get_ticks_usec()
			samples.append(float(now-before)/1000.0)
			before = now
		send_key(code,false)
		phases.append({"input":OS.get_keycode_string(code),"from":str(start_position),"to":str(scene.player.position),"ms":Array(samples)})
		print("ART BENCH position=",scene.player.position," render_frames=",samples.size())
	var file := FileAccess.open(out+"/realtime-frames.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"resolution":str(root.get_visible_rect().size),"phases":phases}))
	quit()

func send_key(code: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code as Key
	event.physical_keycode = code as Key
	event.pressed = pressed
	Input.parse_input_event(event)
