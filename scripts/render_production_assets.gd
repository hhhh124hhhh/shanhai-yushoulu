extends SceneTree
const W = preload("res://world.tscn")
const Land = preload("res://landscape.gd")
var game: Node3D
var out: String
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	set_meta(&"enter_fresh",true)
	game=W.instantiate()
	root.add_child(game)
	current_scene=game
	game.set_process(false)
	game.set_physics_process(false)
	game.hud.hide()
	root.msaa_3d=Viewport.MSAA_DISABLED
	if game.life!=null:
		game.life.minute=480
		game.life.update_world(game)
	for i in range(14):
		RenderingServer.force_draw()
		await process_frame
		if i>4 and not game.preparing_camera: break
	for layer in game.camera.get_children():
		if layer is CanvasLayer: layer.hide()
	if game.framing!=null: game.framing.apply_visibility({},0.0,true)
	game.camera.fov=55
	var station := Land.ground(0,12)
	if "--turtle-only" not in OS.get_cmdline_user_args():
		await shot("gate", Land.ground(0,24.8)+Vector3(0,2.65,0), Land.ground(0,15.5)+Vector3(0,1.72,0))
		await shot("gate-detail", station+Vector3(-4.6,3.3,9.2),station+Vector3(0,2.8,0))
	var ground := Land.ground(-7.1,-12.2)
	game.player.global_position=Land.grounded(ground+Vector3(-1.9,0,-.25))
	game.player.rotation.y=.1
	game.party[4]={"level":1,"xp":0,"bond":1}
	game.set_companion(4)
	game.companion.position=ground
	game.companion.rotation.y=.33
	for i in range(31):
		game.companion.animate(1.0/60.0)
	game.camera.fov=45
	await shot("turtle",ground+Vector3(2.75,2.05,-6.7),ground+Vector3(-.35,1.0,0))
	if game.begin_boarding(true):
		for n in range(70):
			if not game.boarding():break
			game.advance_boarding(1.0/60.0)
		for n in range(24):
			game.player.animate(1.0/60.0,0.0,game.rider_blend,-1.0,0.0)
		await shot("mounted",ground+Vector3(2.85,2.5,-6.35),ground+Vector3(0,1.6,0))
	print("IN_GAME_RENDER_OK ",RenderingServer.get_current_rendering_method())
	quit()
func shot(label: String, eye: Vector3, focus: Vector3) -> void:
	game.camera.look_at_from_position(eye,focus)
	for i in range(4):
		RenderingServer.force_draw()
		await process_frame
	var err := root.get_texture().get_image().save_png(out.path_join(label+".png"))
	print("ASSET_SHOT ",label," ",err)
