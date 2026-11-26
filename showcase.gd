extends RefCounted

const Land = preload("res://landscape.gd")
const Route = preload("res://valley_routes.gd")

var world: Node3D
var elapsed := 0.0
var stage := 0
var next_move := 0.0
var testing := false
var start_position := Vector3.ZERO
var healed := false
var crossed_gap := false
var crossed_wind := false
var sidestep := Vector3.ZERO
var progress_time := 0.0
var last_distance := INF

func start(scene: Node3D) -> void:
	world = scene
	testing = "--verify" in OS.get_cmdline_user_args()
	world.camera_distance = 6.75
	world.yaw = 0.43
	start_position = world.player.position
	world.notify("青丘雾谷 · 驭兽之旅",2.0)

func update(delta: float) -> Vector3:
	elapsed += delta
	if elapsed > 100.0:
		fail("Journey timed out at stage %d, position=%s hp=%.1f" % [stage,world.player.position,world.hp])
		return Vector3.ZERO
	match stage:
		0:
			var fox := lookup(0)
			if not is_instance_valid(fox):
				fail("First fox missing")
				return Vector3.ZERO
			if fox.hp <= 28.0 and fox.recovery > 0.0 and world.target == fox and flat_distance(fox.position) < 4.8:
				world.attempt_bond()
				world.feed()
				go(1)
				print("JOURNEY FOX BOND %.2fs" % elapsed)
			else:
				return duel(fox,28.0,2.57)
		1:
			return climb(2)
		2:
			world.yaw = lerpf(world.yaw,0.22,delta*1.3)
			var entry := Vector3(-19.98,0,-25.6)
			if flat_distance(entry) > 0.83:
				return follow_path(entry,delta)
			go(3)
		3:
			var exit := Vector3(-20,0,-36)
			if flat_distance(exit) > 0.97:
				return toward(exit)
			crossed_gap = world.mounted and world.active == 0
			print("JOURNEY EMBER PATH %.2fs" % elapsed)
			go(4)
		4:
			var deer := lookup(4)
			if not is_instance_valid(deer):
				fail("Wind deer missing")
				return Vector3.ZERO
			if flat_distance(deer.position) > 4.1:
				return follow_path(deer.position,delta)
			if world.mounted or world.boarding():
				if not world.boarding():
					world.ride()
				return Vector3.ZERO
			if deer.hp <= 40.0 and world.target == deer:
				world.attempt_bond()
				if world.party.has(1):
					world.cycle()
					print("JOURNEY DEER BOND %.2fs" % elapsed)
					go(5)
			else:
				return duel(deer,40.0,2.85)
		5:
			return climb(6)
		6:
			world.yaw = lerpf(world.yaw,-0.24,delta*1.2)
			var site: Vector3 = Land.SHRINES[2]
			if flat_distance(site) > 3.0:
				return follow_path(site,delta)
			world.interact()
			if world.seals.has(2):
				go(7)
		7:
			var exit := Vector3(27.5,0,-76)
			if flat_distance(exit) > 1.15:
				return follow_path(exit,delta)
			crossed_wind = world.mounted and world.active == 1
			print("JOURNEY WIND PATH %.2fs" % elapsed)
			go(8)
		8:
			var sentry := lookup(7)
			if not is_instance_valid(sentry):
				fail("Crosswind sentry missing")
				return Vector3.ZERO
			if not healed:
				if flat_distance(sentry.position) > 5.45:
					return toward(sentry.position)
				if world.hp < 99.0 and world.target == sentry and world.skill_cd <= 0.0:
					world.skill()
				if world.combat.arts_cast[1] == 0:
					return Vector3.ZERO
				healed = true
			if world.companion.move_age < 0.0:
				world.cycle()
				go(9)
		9:
			if world.active == 0:
				go(10)
		10:
			world.yaw = lerpf(world.yaw,0.56,delta)
			if world.victory:
				print("JOURNEY GUARDIAN CLEARED %.2fs" % elapsed)
				go(11)
				return Vector3.ZERO
			var guardian := lookup(8)
			if not is_instance_valid(guardian):
				fail("Guardian missing before victory")
				return Vector3.ZERO
			var d := flat_distance(guardian.position)
			if d > 5.6:
				return follow_path(guardian.position,delta)
			if world.target == guardian and d < 4.1 and world.skill_cd <= 0.0 and world.companion.move_age < 0.0:
				world.skill()
			if world.companion.move_age >= 0.0:
				return Vector3.ZERO
			return duel(guardian,0.0,3.26)
		11:
			var gate: Vector3 = Land.SHRINES[3]
			if flat_distance(gate) > 3.05:
				return follow_path(gate,delta)
			world.interact()
			if not world.seals.has(3) or not world.save_game(false):
				fail("Gate completion or save failed")
				return Vector3.ZERO
			if testing and not verify_saved_journey():
				return Vector3.ZERO
			world.notify("归墟灯明 · 山海驭兽师",4.0)
			next_move = elapsed+(0.20 if testing else 4.0)
			go(12)
		12:
			world.yaw += delta*0.21
			if elapsed >= next_move:
				print("JOURNEY PASS: bonds, mounts, routes, arts, guardian, shrines, save", " and restore" if testing else "")
				var tree := world.get_tree()
				world = null
				tree.quit()
	return Vector3.ZERO

func duel(enemy: Node3D, threshold: float, distance: float) -> Vector3:
	var toward_enemy := toward(enemy.position)
	if world.dodge_time > 0.0:
		return sidestep
	if enemy.windup > 0.0 and enemy.windup < 0.18 and world.dodge_cd <= 0.0:
		sidestep = toward_enemy.cross(Vector3.UP).normalized()
		world.dodge()
		world.dodge_dir = sidestep
		return sidestep
	if flat_distance(enemy.position) > distance:
		return toward_enemy
	if enemy.hp > threshold and world.attack_cd <= 0.0 and world.combat.staff_age < 0.0:
		world.player.rotation.y = world.heading(enemy.position-world.player.position)
		world.strike()
	return Vector3.ZERO

func climb(next: int) -> Vector3:
	if world.mounted:
		print("JOURNEY SADDLE %d %.2fs" % [world.active,elapsed])
		go(next)
		return Vector3.ZERO
	if world.boarding():
		return Vector3.ZERO
	var ally: Node3D = world.companion
	if flat_distance(ally.position) > 4.25:
		return toward(ally.position)
	world.ride()
	if not world.boarding():
		return toward(ally.position+ally.global_basis.x.normalized()*1.85)
	return Vector3.ZERO

func verify_saved_journey() -> bool:
	var a := Vector3(-20,0,-29)
	var b := Vector3(-20,0,-33)
	if not crossed_gap or not crossed_wind or not healed or Route.constrain(a,b,false) == b or Route.constrain(a,b,true) != b:
		fail("Route or healing validation failed")
		return false
	var original: Vector3 = world.player.position
	world.party.clear()
	world.seals.clear()
	world.victory = false
	world.player.position = start_position
	if not world.load_game() or not world.victory or not world.seals.has(3) or world.party[0].level < 2 or flat_distance(original) > 0.01:
		fail("Save restore did not preserve the journey")
		return false
	return true

func go(next: int) -> void:
	stage = next
	progress_time = 0.0
	last_distance = INF

func follow_path(destination: Vector3, delta: float) -> Vector3:
	var direction := toward(destination)
	var distance := flat_distance(destination)
	progress_time += delta
	if progress_time > 0.42:
		if distance < last_distance-0.15:
			sidestep = Vector3.ZERO
		elif sidestep == Vector3.ZERO:
			sidestep = direction.cross(Vector3.UP)
		last_distance = distance
		progress_time = 0.0
	return (direction+sidestep*0.85).normalized()

func lookup(id: int) -> Node3D:
	for beast in world.beasts:
		if beast.id == id:
			return beast
	return null

func flat_distance(p: Vector3) -> float:
	var d: Vector3 = p-world.player.position
	d.y = 0.0
	return d.length()

func toward(p: Vector3) -> Vector3:
	var d: Vector3 = p-world.player.position
	d.y = 0.0
	return d.normalized()

func fail(reason: String) -> void:
	push_error(reason)
	world.get_tree().quit(1)
