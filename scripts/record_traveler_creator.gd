extends SceneTree

const Studio = preload("res://ui/traveler_creator.gd")
const OUTPUT := "res://build/traveler-style/work/"
const STAGE_NAMES := ["行脚","望月","逐火"]

var mode := ""
var game: Node3D
var creator: Studio

func _initialize() -> void:
	call_deferred("record")

func record() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	mode = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "studio"
	change_scene_to_file("res://world.tscn")
	await scene_changed
	game = current_scene
	game.open_page(&"create")
	creator = game.pages.creator
	await frames(14)
	if mode == "still":
		await still("Preview-Body")
		creator.set_view(true)
		await frames(34)
		await still("Preview-Face")
	elif mode == "studio":
		await studio()
	elif mode == "input":
		if not await check_pointer_input():
			push_error("Creator did not respond to viewport mouse input")
			quit(1)
			return
	else:
		quit(2)
		return
	print("CREATOR CAPTURE PASS ",mode)
	quit()

func check_pointer_input() -> bool:
	var start := creator.frame.get_global_rect().get_center()
	var end := start+Vector2(112,24)
	var motion := InputEventMouseMotion.new()
	motion.position = start
	root.push_input(motion,true)
	await process_frame
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = start
	press.pressed = true
	root.push_input(press,true)
	var initial_yaw := creator.yaw
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.position = end
	drag.relative = end-start
	root.push_input(drag,true)
	var release := press.duplicate() as InputEventMouseButton
	release.position = end
	release.pressed = false
	root.push_input(release,true)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.position = end
	wheel.pressed = true
	root.push_input(wheel,true)
	await process_frame
	return absf(creator.yaw-initial_yaw)>.3 and creator.pitch>.1 and creator.zoom<1.0 and not creator.dragging

func studio() -> void:
	for index in STAGE_NAMES.size():
		creator.select_tab(0)
		creator.apply_preset(index)
		creator.name_field.text = STAGE_NAMES[index]
		creator.reset_camera()
		await frames(24)
		await still("Face-%d" % index)
		creator.set_view(false)
		await frames(25)
		await still("Full-%d" % index)
		for frame in 70:
			creator.yaw = -.58*sin(frame/69.0*TAU)
			await process_frame
	creator.select_tab(0)
	creator.choose(3,"face")
	creator.choose(4,"skin")
	creator.choose(1,"iris")
	await frames(36)
	creator.zoom = .82
	creator.yaw = -.57
	await frames(36)
	creator.select_tab(1)
	creator.choose(3,"hair")
	creator.choose(4,"hair_color")
	await frames(37)
	creator.select_tab(2)
	var sliders := creator.palette.find_children("*","HSlider",true,false)
	for frame in 45:
		(sliders[0] as HSlider).value = sin(frame/45.0*PI)*.85
		(sliders[1] as HSlider).value = frame/45.0*.75
		await process_frame
	creator.select_tab(3)
	creator.choose(2,"coat")
	await frames(38)
	creator.choose(1,"coat")
	await frames(34)

func frames(count: int) -> void:
	for frame in count:
		await process_frame

func still(filename: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUTPUT+filename+".png")
