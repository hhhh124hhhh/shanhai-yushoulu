extends SceneTree

const Fox = preload("res://candle_fox.gd")
const OUTPUT := "res://build/V0.3/CandleFox-Rig.scn"
const SAMPLE_RATE := 30

func _initialize() -> void:
	call_deferred("bake")

func bake() -> void:
	var fox := Fox.new()
	fox.name = "CandleFox"
	root.add_child(fox)
	fox.build(true)
	var mesh := fox.get_node("CandleFoxSkinnedMesh") as MeshInstance3D
	var asset_mesh := mesh.mesh as ArrayMesh
	var triangle_count: int = asset_mesh.surface_get_array_index_len(0)/3
	var bone_count := fox.get_bone_count()
	if bone_count != mesh.skin.get_bind_count() or bone_count != 39 or triangle_count <= 0:
		push_error("Fox mesh or skin failed validation")
		quit(1)
		return
	var library := AnimationLibrary.new()
	library.add_animation("idle",sample_pose(fox,3.0,0.0))
	library.add_animation("trot",sample_pose(fox,0.8,0.68))
	fox.reset_bone_poses()
	fox.position = Vector3.ZERO
	fox.rotation = Vector3.ZERO
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.add_animation_library("",library)
	player.autoplay = "idle"
	fox.add_child(player)
	var embedded_shader := Shader.new()
	embedded_shader.code = (mesh.material_override as ShaderMaterial).shader.code
	var material := ShaderMaterial.new()
	material.shader = embedded_shader
	mesh.material_override = material
	set_owners(fox,fox)
	fox.set_script(null)
	var scene := PackedScene.new()
	var err := scene.pack(fox)
	if err == OK:
		err = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT.get_base_dir()))
	if err == OK:
		err = ResourceSaver.save(scene,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("Saving fox asset failed: %s" % error_string(err))
		quit(1)
		return
	var saved := ResourceLoader.load(OUTPUT,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if saved == null:
		quit(1)
		return
	var reloaded := saved.instantiate() as Skeleton3D
	root.add_child(reloaded)
	var reload_player := reloaded.get_node("AnimationPlayer") as AnimationPlayer
	var bone := reloaded.find_bone("Tail5Mid")
	reload_player.play("trot")
	reload_player.advance(0.0)
	var first := reloaded.get_bone_pose_rotation(bone)
	reload_player.advance(0.31)
	if first.is_equal_approx(reloaded.get_bone_pose_rotation(bone)):
		push_error("Baked animation did not move the tail bone")
		quit(1)
		return
	print("FOX RIG PASS: %d triangles, %d bones, %d skin binds, two sampled clips" %
		[triangle_count,bone_count,mesh.skin.get_bind_count()])
	quit()

func sample_pose(fox: Skeleton3D, duration: float, stride: float) -> Animation:
	var clip := Animation.new()
	clip.length = duration
	clip.loop_mode = Animation.LOOP_LINEAR
	for bone in range(fox.get_bone_count()):
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track,NodePath(".:"+fox.get_bone_name(bone)))
	var frames := roundi(duration*SAMPLE_RATE)
	for frame in range(frames+1):
		var time := duration*float(frame)/frames
		var sample_time := 0.0 if frame == frames else time
		fox.pose(sample_time,sample_time/duration*TAU,stride,0.0,0.0,0.0,0.0,0.0)
		for bone in range(fox.get_bone_count()):
			clip.rotation_track_insert_key(bone,time,fox.get_bone_pose_rotation(bone))
	return clip

func set_owners(parent: Node, top: Node) -> void:
	for child in parent.get_children():
		child.owner = top
		set_owners(child,top)
