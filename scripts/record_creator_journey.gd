extends "res://scripts/check_opening.gd"

const Studio = preload("res://ui/traveler_creator.gd")
var expected: Dictionary

func pick(key: StringName) -> bool:
	if key == &"create_begin":
		var creator: Studio = game.pages.creator
		creator.apply_preset(2)
		creator.name_field.text = "逐火"
		creator.profile.stature = .38
		creator.profile.breadth = -.24
		creator.refresh()
		expected = game.pages.creator_profile()
		if DisplayServer.get_name() != "headless":
			creator.set_view(false)
			await ticks(54)
	var used := await super.pick(key)
	if used and key in [&"create_begin",&"continue"]:
		for frame in 120:
			if is_instance_valid(current_scene) and current_scene.get("opening") != null and not current_scene.paused:
				game = current_scene
				break
			await process_frame
		verify_look("enter" if key == &"create_begin" else "continue")
		if DisplayServer.get_name() != "headless" and is_instance_valid(game.player):
			await portrait_take()
	return used

func forge() -> void:
	await super.forge()
	verify_look("craft")

func fight_first_fox() -> void:
	await super.fight_first_fox()
	verify_look("combat")

func await_bond() -> bool:
	var bonded := await super.await_bond()
	verify_look("bond")
	return bonded

func board() -> bool:
	var boarded := await super.board()
	verify_look("mount")
	return boarded

func verify_look(phase: String) -> void:
	if not check(is_instance_valid(game) and game.get("life") != null and game.life.profile == expected,"profile survives "+phase):
		return
	var player = game.player
	var skin: StandardMaterial3D = player.face_mesh.material_override
	var hair: StandardMaterial3D = player.hair_mesh.material_override
	check(player.face_mesh.scale.is_equal_approx(player.Appearance.face_scale(expected.face))
		and player.hair_mesh.scale.is_equal_approx(player.Appearance.hair_scale(expected.hair))
		and player.hat.visible == (expected.hair==0)
		and hair.albedo_color.is_equal_approx(player.Appearance.HAIR[expected.hair_color])
		and skin.albedo_color.is_equal_approx(player.Appearance.SKIN[expected.skin])
		and player.rig.coat.albedo_color.is_equal_approx(player.Appearance.COAT[expected.coat].lightened(.09))
		and is_equal_approx(player.upper.scale.y,.945+.38*.075),"rendered geometry and palette survive "+phase)

func portrait_take() -> void:
	var camera := Camera3D.new()
	game.add_child(camera)
	camera.fov = 32
	camera.make_current()
	for frame in 90:
		var focus: Vector3 = game.player.to_global(Vector3.UP*1.22)
		var facing: Vector3 = -game.player.global_basis.z.normalized()
		camera.position = focus+facing.rotated(Vector3.UP,-.32+frame*.009)*2.7+Vector3.UP*.24
		camera.look_at(focus)
		await process_frame
	camera.queue_free()
	game.camera.make_current()
