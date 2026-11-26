extends RefCounted

var world: Node3D
var elapsed := 0.0
var stage := 0
var steps := 0
var next_move := 0.0
var testing := false
var start_position := Vector3.ZERO
var saved_position := Vector3.ZERO

func start(scene: Node3D) -> void:
	world = scene
	testing = "--verify" in OS.get_cmdline_user_args()
	world.camera_distance = 6.4
	world.yaw = -0.42
	start_position = world.player.position
	world.notify("青丘雾谷 · 驭兽之旅",2.0)

func update(delta: float) -> Vector3:
	elapsed += delta
	if elapsed > 62:
		fail("Timed out at stage %d" % stage)
		return Vector3.ZERO
	match stage:
		0:
			var fox: Node3D = world.beasts[0]
			world.yaw = lerpf(world.yaw,0.62,delta*0.7)
			if elapsed < 0.9:
				return Vector3.ZERO
			if flat_distance(fox.position) > 3.1:
				return toward(fox.position)
			world.focus_time = 2.0
			world.strike()
			next_move = elapsed+0.67
			stage = 1
		1:
			world.yaw = lerpf(world.yaw,0.94,delta*1.0)
			if elapsed >= next_move:
				world.strike()
				next_move = elapsed+0.65
				stage = 2
		2:
			if elapsed >= next_move:
				world.attempt_bond()
				if world.active != 0:
					fail("Fox bond failed")
					return Vector3.ZERO
				next_move = elapsed+1.45
				stage = 3
		3:
			world.yaw += delta*0.28
			if elapsed >= next_move:
				world.feed()
				if world.party[0].level != 2:
					fail("Feeding did not level the companion")
					return Vector3.ZERO
				world.ride()
				next_move = elapsed+0.45
				stage = 4
		4:
			world.yaw = lerpf(world.yaw,-0.32,delta*0.65)
			if elapsed >= next_move:
				var site := Vector3(29,0,-54)
				if flat_distance(site) > 3.0:
					return toward(site)
				world.interact()
				if not world.seals.has(2):
					fail("Wind shrine did not activate")
					return Vector3.ZERO
				saved_position = world.player.position
				next_move = elapsed+0.9
				stage = 5
		5:
			world.yaw = lerpf(world.yaw,0.39,delta*1.2)
			if elapsed >= next_move:
				var boss := lookup(8)
				if not is_instance_valid(boss):
					fail("Gate guardian missing")
					return Vector3.ZERO
				if flat_distance(boss.position) > 3.30:
					return toward(boss.position)
				if world.target != boss:
					return toward(boss.position)
				world.focus_time = 12.0
				world.skill()
				world.strike()
				next_move = elapsed+0.61
				stage = 6
		6:
			world.yaw = lerpf(world.yaw,0.61,delta*1.2)
			if world.victory:
				stage = 7
				return Vector3.ZERO
			if elapsed >= next_move:
				var boss := lookup(8)
				if world.target == boss:
					world.skill()
					world.strike()
				next_move = elapsed+0.61
		7:
			var gate := Vector3(0,0,-96)
			if flat_distance(gate) > 3.05:
				return toward(gate)
			world.interact()
			if not world.seals.has(3) or not world.save_game(false):
				fail("Gate completion or save failed")
				return Vector3.ZERO
			if testing:
				var original: Vector3 = world.player.position
				world.party.clear()
				world.seals.clear()
				world.victory = false
				world.player.position = start_position
				if not world.load_game() or not world.victory or not world.seals.has(3) or world.party[0].level < 2 or flat_distance(original) > 0.01:
					fail("Save restore did not preserve the journey")
					return Vector3.ZERO
			world.notify("归墟灯明 · 山海驭兽师",4.0)
			stage = 8
			next_move = elapsed+(0.1 if testing else 3.0)
		8:
			world.yaw += delta*0.28
			if elapsed >= next_move:
				print("SHOWCASE PASS: movement, discovery, bond, training, mount, combat, shrines, save", " and restore" if testing else "")
				var tree: SceneTree = world.get_tree()
				world = null
				tree.quit()
	return Vector3.ZERO

func lookup(id: int) -> Node3D:
	for beast in world.beasts:
		if beast.id == id:
			return beast
	return null

func flat_distance(p: Vector3) -> float:
	var d: Vector3 = p-world.player.position
	d.y = 0
	return d.length()

func toward(p: Vector3) -> Vector3:
	var d: Vector3 = p-world.player.position
	d.y = 0
	return d.normalized()

func fail(reason: String) -> void:
	push_error(reason)
	world.get_tree().quit(1)
