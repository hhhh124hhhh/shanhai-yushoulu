extends RefCounted

var world: Node3D
var elapsed := 0.0
var stage := 0
var steps := 0
var next_move := 0.0
var testing := false
var start_position := Vector3.ZERO
var saved_position := Vector3.ZERO
var capture_dodged := false
var deer_step := 0
var verified_ember := false
var verified_wind := false
var verified_combo := false
var verified_heal := false

func start(scene: Node3D) -> void:
	world = scene
	testing = "--verify" in OS.get_cmdline_user_args()
	world.camera_distance = 6.4
	world.yaw = -0.42
	start_position = world.player.position
	world.notify("青丘雾谷 · 驭兽之旅",2.0)

func update(delta: float) -> Vector3:
	elapsed += delta
	if elapsed > 72:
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
				var fox := lookup(0)
				if is_instance_valid(fox) and fox.recovery <= 0.0:
					if not capture_dodged and fox.windup > 0.0 and fox.windup < 0.19:
						world.dodge()
						capture_dodged = true
					return toward(fox.position) if flat_distance(fox.position) > 3.0 else Vector3.ZERO
				world.attempt_bond()
				if world.active != 0:
					fail("Fox bond failed")
					return Vector3.ZERO
				next_move = elapsed+3.65
				print("SHOWCASE BOND at %.2fs" % elapsed)
				stage = 3
		3:
			world.yaw += delta*0.28
			if elapsed >= next_move:
				world.feed()
				if world.party[0].level != 2:
					fail("Feeding did not level the companion")
					return Vector3.ZERO
				world.ride()
				print("SHOWCASE MOUNT at %.2fs" % elapsed)
				next_move = elapsed+3.10
				stage = 4
		4:
			world.yaw = lerpf(world.yaw,0.37,delta*0.75)
			if elapsed >= next_move:
				var entry := Vector3(-20,0,-26)
				if flat_distance(entry) > 0.65:
					return toward(entry)
				world.notify("赤叶坡 · 余烬窄径",3.0)
				print("SHOWCASE EMBER PATH at %.2fs" % elapsed)
				stage = 9
		9:
			world.yaw = lerpf(world.yaw,0.13,delta*1.7)
			var exit := Vector3(-20,0,-36)
			if flat_distance(exit) > 0.68:
				return toward(exit)
			verified_ember = world.player.position.z < -34.5
			stage = 10
		10:
			world.yaw = lerpf(world.yaw,-0.81,delta*1.25)
			if not tame_deer():
				var deer := lookup(4)
				if is_instance_valid(deer) and flat_distance(deer.position) > 3.0:
					return toward(deer.position)
				return Vector3.ZERO
			world.cycle()
			world.ride()
			next_move = elapsed+1.70
			stage = 11
		11:
			world.yaw = lerpf(world.yaw,-0.24,delta*1.25)
			if elapsed < next_move:
				return Vector3.ZERO
			var site := Vector3(29,0,-54)
			if flat_distance(site) > 3.0:
				return toward(site)
			world.interact()
			if not world.seals.has(2):
				fail("Wind shrine did not activate")
				return Vector3.ZERO
			saved_position = world.player.position
			next_move = elapsed+1.8
			stage = 12
		12:
			world.yaw = lerpf(world.yaw,0.18,delta*1.25)
			if elapsed < next_move:
				return Vector3.ZERO
			var wind_exit := Vector3(28,0,-78)
			if flat_distance(wind_exit) > 1.4:
				return toward(wind_exit)
			verified_wind = world.active == 1 and world.mounted and world.velocity.length() > 12.0
			print("SHOWCASE WIND EXIT at %.2fs" % elapsed)
			stage = 13
		13:
			var sentry := lookup(7)
			if not is_instance_valid(sentry):
				fail("Crosswind sentry missing")
				return Vector3.ZERO
			if flat_distance(sentry.position) > 2.9:
				return toward(sentry.position)
			if world.target != sentry or world.hp >= 99.0:
				return Vector3.ZERO
			var before: float = world.hp
			world.skill()
			verified_heal = world.hp > before
			print("SHOWCASE WIND HEAL at %.2fs" % elapsed)
			world.cycle()
			world.ride()
			next_move = elapsed+2.4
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
				if world.skill_cd > 0.0:
					return Vector3.ZERO
				world.focus_time = 12.0
				world.skill()
				var marked: bool = boss.ember_mark > 0.0
				world.strike()
				verified_combo = marked and boss.ember_mark <= 0.0
				print("SHOWCASE COMBO at %.2fs" % elapsed)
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
				var route = preload("res://valley_routes.gd")
				var a := Vector3(-20,0,-29)
				var b := Vector3(-20,0,-33)
				if not verified_ember or not verified_wind or not verified_combo or not verified_heal or route.constrain(a,b,false) == b or route.constrain(a,b,true) != b:
					fail("Companion route or combat distinction failed")
					return Vector3.ZERO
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
			next_move = elapsed+(0.1 if testing else 6.5)
		8:
			world.yaw += delta*0.28
			if elapsed >= next_move:
				print("SHOWCASE PASS: two bonds, fox gate, deer crosswind and heal, ember combo, guardian, shrines, save", " and restore" if testing else "")
				var tree: SceneTree = world.get_tree()
				world = null
				tree.quit()
	return Vector3.ZERO

func tame_deer() -> bool:
	var deer := lookup(4)
	if not is_instance_valid(deer):
		return world.party.has(1)
	if world.target != deer or flat_distance(deer.position) > 3.75 or world.attack_cd > 0.0:
		return false
	if deer_step == 0 and world.mounted:
		world.ride()
	if deer_step < 3:
		world.strike()
		deer_step += 1
	else:
		world.attempt_bond()
	return world.party.has(1)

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
