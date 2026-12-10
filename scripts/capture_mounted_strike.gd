extends SceneTree

const World = preload("res://world.tscn")
const Land = preload("res://landscape.gd")
const Space = preload("res://combat_space.gd")
const STEP := 1.0/60.0
var out := "D:/huanshoupalu/build/mounted-strike"

func _initialize() -> void:
	call_deferred("run")

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(out+"/"+name+".png")
	print("MOUNT SHOT ",name," ",error)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node3D = World.instantiate()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	scene.set_physics_process(false)
	var boss = scene.showcase.boss if scene.showcase != null else null
	scene.showcase = null
	if boss != null:
		boss.position = Land.grounded(boss.position+Vector3(0,0,-70))
	scene.party = {1:{"level":1,"xp":0,"bond":1}}
	scene.set_companion(1)
	scene._physics_process(STEP)
	var mount = scene.companion
	for attempt in range(8):
		scene.player.position = Land.grounded(mount.position+Vector3(2.4,0,0).rotated(Vector3.UP,attempt*0.55))
		scene.update_camera(0.0,true)
		if scene.begin_boarding(true):
			break
	for i in range(70):
		scene._physics_process(STEP)
	if not scene.mounted:
		print("MOUNT SHOT fail boarding")
		quit(2)
		return
	var yaw: float = mount.rotation.y
	var forward := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var at := Land.grounded(mount.position+forward*3.2)
	var wild = scene.spawn_wild(100,1,at)
	wild.position = at
	wild.home = at
	wild.rotation.y = yaw+PI
	for i in range(30):
		scene._physics_process(STEP)
	scene.yaw = yaw+1.15
	scene.pitch = 0.10
	scene.camera_distance = 4.8
	scene.update_camera(0.0,true)
	await shot("before")
	scene.player.rotation.y = scene.heading(wild.position-scene.player.position)
	scene.strike()
	var ticks := 0
	while ticks < 60 and scene.combat.staff_age < 0.25:
		scene._physics_process(STEP)
		scene.update_camera(0.0,true)
		ticks += 1
	await shot("contact")
	print("MOUNT SHOT contacts=",scene.combat.staff_contacts," wild_hp=",wild.hp," age=",scene.combat.staff_age)
	quit(0)
