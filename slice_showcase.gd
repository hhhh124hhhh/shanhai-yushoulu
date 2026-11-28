extends "res://showcase.gd"

const Journey = preload("res://valley_journey.gd")

var foot_route := false
var zheng_route := false
var ride_pause := 0.0
var boss_input_started := false

func start(scene: Node3D) -> void:
	super.start(scene)
	foot_route = "--slice-foot" in OS.get_cmdline_user_args()
	zheng_route = "--slice-zheng" in OS.get_cmdline_user_args()
	world.yaw = 0.06
	world.camera_distance = 7.35
	print("SLICE START (%s)" % ("old trail and deer" if foot_route else "ember path and fox"))

func update(delta: float) -> Vector3:
	elapsed += delta
	if elapsed > 145.0:
		var target_hp: float = world.target.hp if is_instance_valid(world.target) else -1.0
		fail("Slice timed out at beat %d, pos=%s hp=%.1f target_hp=%.1f" % [stage,world.player.position,world.hp,target_hp])
		return Vector3.ZERO
	match stage:
		0:
			if elapsed < 1.5:
				world.yaw = lerpf(world.yaw,-0.20,delta*0.5)
				return Vector3.ZERO
			return inspect_trace(0,1,delta)
		1:
			var fox := lookup(0)
			if not is_instance_valid(fox):
				fail("Missing first fox")
				return Vector3.ZERO
			face(fox.position,delta,1.2)
			if fox.hp <= 28.0 and fox.recovery > 0.0 and world.target == fox and flat_distance(fox.position) < 4.8:
				world.interact()
				if world.party.has(0):
					ride_pause = elapsed+1.8
					beat(2,"first bond")
			else:
				return duel(fox,28.0,2.57)
		2:
			if elapsed < ride_pause:
				world.yaw += delta*0.39
				return Vector3.ZERO
			return climb(3)
		3:
			return travel(Journey.FORK,3.2,4,delta)
		4:
			if foot_route:
				if world.mounted:
					world.ride()
				if world.boarding():
					return Vector3.ZERO
				return travel(Journey.FOOT_GATE+Vector3(0,0,-1.5),0.75,6,delta)
			return travel(Vector3(-20,0,-25.7),0.55,5,delta)
		5:
			face(Vector3(-20,0,-41),delta,3.5)
			var exit := Vector3(-20,0,-36.7)
			if flat_distance(exit) > 0.72:
				return toward(exit)
			go(6)
		6:
			return inspect_trace(2 if foot_route else 1,7,delta)
		7:
			if foot_route and world.player.position.x < 10.5:
				face(Vector3(11,0,-33),delta,0.96)
				return follow_path(Vector3(14,0,-46),delta)
			return travel(Vector3(14,0,-46),2.25,8,delta)
		8:
			if world.nearby_shrine() != 2:
				face(Journey.CAMP,delta,1.25)
				return follow_path(Journey.CAMP,delta)
			if not foot_route:
				world.feed()
			world.interact()
			if world.seals.has(2):
				if testing and not verify_checkpoint():
					return Vector3.ZERO
				world.yaw = -0.18
				ride_pause = elapsed+3.7
				beat(9,"camp and checkpoint")
		9:
			world.yaw += delta*0.16
			if elapsed >= ride_pause:
				go(28 if foot_route else 13)
		10:
			var deer := lookup(4)
			if not is_instance_valid(deer):
				fail("Missing route deer")
				return Vector3.ZERO
			face(deer.position,delta,1.8)
			if deer.hp <= 40.0 and world.target == deer and flat_distance(deer.position) < 5.0:
				if world.nearby_shrine() >= 0:
					return toward(Vector3(24,0,-48))
				world.interact()
				if world.party.has(1):
					world.cycle()
					beat(11,"wind deer bond")
			else:
				if flat_distance(deer.position) > 3.0:
					return follow_path(deer.position,delta)
				return duel(deer,40.0,2.85)
		11:
			return climb(12)
		12:
			return inspect_trace(3,26,delta)
		13:
			if flat_distance(Journey.LOWER_PATH+Vector3(0,0,-2.5)) > 1.2:
				return travel(Journey.LOWER_PATH+Vector3(0,0,-2.5),1.2,13,delta)
			return inspect_trace(4,14,delta)
		14:
			return travel(Journey.APPROACH,1.4,15,delta)
		15:
			if world.mounted:
				world.ride()
			if world.boarding():
				return Vector3.ZERO
			beat(16,"enter guardian arena")
		16:
			var guardian := lookup(8)
			if world.victory:
				beat(27 if not zheng_route and world.player.position.x > 3.8 and world.player.position.z > -94.0 else 17,"guardian cleared")
				return Vector3.ZERO
			if not is_instance_valid(guardian):
				fail("Guardian missing before clear")
				return Vector3.ZERO
			face(guardian.position,delta,1.2)
			var distance := flat_distance(guardian.position)
			if distance > 5.6:
				return follow_path(guardian.position,delta)
			if not boss_input_started:
				boss_input_started = true
				print("SLICE GUARDIAN CONTACT %.2fs" % elapsed)
			if zheng_route and guardian.hp <= 76.0 and world.target == guardian and distance < 4.75:
				world.interact()
				return Vector3.ZERO
			if world.target == guardian and distance < 4.1 and world.skill_cd <= 0.0 and world.companion.move_age < 0.0:
				world.skill()
			if world.companion.move_age >= 0.0:
				return Vector3.ZERO
			return duel(guardian,0.0,3.26)
		17:
			var gate: Vector3 = Land.SHRINES[3]
			if world.nearby_shrine() != 3:
				face(gate,delta,1.3)
				return follow_path(gate,delta)
			world.interact()
			if not world.seals.has(3):
				fail("Gate seal missing")
				return Vector3.ZERO
			ride_pause = elapsed+3.4
			beat(18,"return of light")
		18:
			world.yaw += delta*0.2
			if elapsed >= ride_pause:
				if zheng_route:
					go(29)
				else:
					finish()
		28:
			return travel(Vector3(24,0,-48),1.05,10,delta)
		29:
			return travel(Vector3(2.25,0,-87.5),1.05,30,delta)
		30:
			for i in range(world.party.size()):
				if world.active == 2:
					break
				world.cycle()
			if world.active != 2:
				fail("Guardian contract unavailable")
				return Vector3.ZERO
			go(19)
		19:
			return climb(20)
		20:
			return travel(Journey.APPROACH,2.8,21,delta)
		21:
			return travel(Vector3(-13,0,-65),2.35,22,delta)
		22:
			return travel(Vector3(-29,0,-37.5),1.1,23,delta)
		23:
			var blocked: Vector3 = world.journey.constrain_stone(Journey.STONE_GATE+Vector3(0,0,2),Journey.STONE_GATE-Vector3(0,0,2))
			if blocked.z <= Journey.STONE_GATE.z:
				fail("Stone did not close its passage before using the correct beast")
				return Vector3.ZERO
			if not world.journey.near_stone(world.player.position):
				return toward(Journey.STONE_GATE)
			world.skill()
			if world.journey.opened_stone:
				beat(24,"zheng opens stone pocket")
		24:
			return inspect_trace(5,25,delta)
		27:
			return travel(Vector3(0.0,0,-87.4),1.8,17,delta)
		26:
			return travel(Vector3(28.3,0,-75.3),1.1,14,delta)
		25:
			if not world.save_game(false):
				fail("Stone route save failed")
				return Vector3.ZERO
			finish()
	return Vector3.ZERO

func verify_checkpoint() -> bool:
	var bits: int = world.journey.taken_routes
	world.journey.taken_routes = 0
	world.checkpoint = 0
	if not world.load_game() or world.checkpoint != 2 or world.hp != 100.0 or world.journey.taken_routes != bits or not world.party.has(0):
		fail("Camp checkpoint had missing travel state")
		return false
	print("SLICE CHECKPOINT RESTORED")
	return true

func beat(next: int, label: String) -> void:
	print("SLICE BEAT %s %.2fs" % [label,elapsed])
	go(next)

func travel(at: Vector3, radius: float, next: int, delta: float) -> Vector3:
	face(at,delta,1.8)
	if flat_distance(at) > radius:
		return follow_path(at,delta)
	go(next)
	return Vector3.ZERO

func inspect_trace(index: int, next: int, delta: float) -> Vector3:
	var trace: Vector3 = Journey.TRACES[index]
	if flat_distance(trace) > 1.85:
		face(trace,delta,1.8)
		return follow_path(trace,delta)
	if not world.journey.trail_notes.has(index):
		world.interact()
	if world.journey.trail_notes.has(index):
		go(next)
	else:
		fail("Trace interaction did not collect item %d" % index)
	return Vector3.ZERO

func face(at: Vector3, delta: float, speed: float) -> void:
	var desired: float = world.heading(at-world.player.position)
	world.yaw = lerp_angle(world.yaw,desired,1.0-exp(-delta*speed))

func finish() -> void:
	var desired_bits := 6 if foot_route else 9
	var notes: Dictionary = world.journey.trail_notes.duplicate()
	if foot_route and not notes.has(3):
		fail("Wind habitat discovery missing")
		return
	if (world.journey.taken_routes & desired_bits) != desired_bits or not notes.has(0) or not notes.has(2 if foot_route else 1) or not world.journey.rode_fox:
		fail("Route, trace or first riding proof missing: %d %s" % [world.journey.taken_routes,notes])
		return
	if zheng_route and (not world.journey.opened_stone or not notes.has(5)):
		fail("Stone passage or bell trace missing")
		return
	if testing:
		world.journey.opened_stone = false
		world.journey.trail_notes.clear()
		world.journey.taken_routes = 0
		world.journey.rode_fox = false
		if not world.load_game() or world.journey.trail_notes != notes or (world.journey.taken_routes & desired_bits) != desired_bits or not world.journey.rode_fox or not world.victory or not world.seals.has(3) or world.journey.opened_stone != zheng_route:
			fail("Slice save did not restore notes, routes, riding and victory")
			return
	if world.framing != null:
		world.framing.report()
	print("SLICE PASS %.2fs route=%d notes=%s hp=%.1f" % [elapsed,world.journey.taken_routes,notes.keys(),world.hp])
	world.get_tree().quit()
