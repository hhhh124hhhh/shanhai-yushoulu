extends "res://showcase.gd"

const LAND = preload("res://landscape.gd")
const SHOTS := [7.2,7.8,8.0,8.1,9.4]

var shot := 0
var shot_time := 0.0
var performed := 0
var subject: Node3D
var advanced := false
var met_staff := false
var met_mount := false
var met_fox := false
var met_deer := false
var met_zheng := false
var contact_floor := INF
var clearance := INF
var seat_error := 0.0
var first_hp := 0.0
var second_hp := 0.0
var hp_before_heal := 0.0
var saw_mark := false

func start(scene: Node3D) -> void:
	world = scene
	advanced = world.get("combat") != null
	testing = "--verify" in OS.get_cmdline_user_args()
	world.camera_distance = 6.75
	world.party = {0:{"level":1,"xp":0,"bond":1},1:{"level":1,"xp":0,"bond":1},2:{"level":1,"xp":0,"bond":1}}
	prepare_shot()

func update(delta: float) -> Vector3:
	elapsed += delta
	shot_time += delta
	if shot_time >= float(SHOTS[shot]):
		if shot == SHOTS.size()-1:
			var tree := world.get_tree()
			print("COMBAT STUDY SUMMARY: staff=%s mount=%s fox=%s deer=%s zheng=%s, closest body origins=%.3fm" %
				[met_staff,met_mount,met_fox,met_deer,met_zheng,contact_floor])
			if advanced:
				print("STUDY pressure clearance: %.3fm, seat error: %.3fm" % [clearance,seat_error])
			var passed := not advanced or (met_staff and met_mount and met_fox and met_deer and met_zheng and clearance > -0.035 and seat_error < 0.20)
			if passed:
				print("COMBAT STUDY PASS")
			world = null
			tree.quit(0 if passed else 1)
			return Vector3.ZERO
		shot += 1
		shot_time = 0.0
		prepare_shot()
	match shot:
		0: return staff_shot()
		1: return mount_shot()
		2: return fox_shot()
		3: return deer_shot()
	return zheng_shot()

func prepare_shot() -> void:
	performed = 0
	world.set_companion([-1,0,0,1,2][shot])
	world.velocity = Vector3.ZERO
	world.hp = 100.0
	world.invuln = 0.0
	world.skill_cd = 0.0
	world.attack_cd = 0.0
	world.focus_time = 0.0
	if advanced:
		world.knock = Vector3.ZERO
		world.recoil = 0.0
		world.combat.reset_input()
	else:
		world.action = 0.0
	world.yaw = [0.59,1.12,0.76,0.82,-0.56][shot]
	world.pitch = 0.22
	subject = lookup(0 if shot <= 1 else (9 if shot == 2 else 8))
	if not is_instance_valid(subject):
		fail("Combat scene target missing")
		return
	var spot: Vector3 = Vector3(-2,0,3) if shot <= 1 else Vector3(-11,0,-102.0) if shot == 2 else Vector3(0,0,-91.7)
	for beast in world.beasts:
		beast.cooldown = 60.0
		beast.windup = 0.0
		beast.recovery = 0.0
		beast.ember_mark = 0.0
		beast.hit = 0.0
		if advanced:
			beast.move_age = -1.0
			beast.move_phase = 0.0
			beast.stagger = 0.0
	subject.hp = 70.0 if shot <= 1 else 185.0
	subject.position = LAND.grounded(spot)
	subject.home = subject.position
	subject.rotation.y = 0.0 if shot == 2 else PI
	var player_offset: Vector3 = [Vector3(0,0,3.47),Vector3(1.96,0,4.35),Vector3(0.0,0,2.23),Vector3(0.42,0,4.52),Vector3(0,0,3.21)][shot]
	world.player.position = LAND.grounded(spot+player_offset)
	world.player.rotation.y = world.heading(subject.position-world.player.position)
	if is_instance_valid(world.companion):
		var partner_offset: Vector3 = [Vector3.ZERO,Vector3(0.06,0,4.22),Vector3(1.77,0,1.94),Vector3(-3.05,0,3.39),Vector3(4.30,0,1.55)][shot]
		world.companion.position = LAND.grounded(spot+partner_offset)
		world.companion.rotation.y = 0.0 if shot == 1 else world.heading(subject.position-world.companion.position)
		world.bond_settle = 3.15
	if shot == 3:
		world.hp = 62.0
		hp_before_heal = world.hp
	world.notify(["杖击 · 空挥与接触","烛尾狐 · 侧面上下鞍","烛火旋 · 突进与杖击追击","风枝回响 · 风线与回复","玄岩崩 · 踏落与打断"][shot],2.2)
	world.update_camera(0.0,true)
	print("STUDY SHOT %d at %.2fs" % [shot+1,elapsed])

func staff_shot() -> Vector3:
	if shot_time > 0.72 and performed == 0:
		first_hp = subject.hp
		aim(subject)
		world.strike()
		performed = 1
	if shot_time > 1.51 and performed == 1:
		print("STUDY staff far swing: %.1f damage" % (first_hp-subject.hp))
		first_hp -= subject.hp
		performed = 2
	if shot_time > 1.66 and shot_time < 3.07:
		var d := flat_distance(subject.position)
		if d > 2.04:
			return toward(subject.position)
	if shot_time > 3.09 and performed == 2:
		second_hp = subject.hp
		aim(subject)
		world.strike()
		performed = 3
	if shot_time > 4.0 and performed == 3:
		var damage_done: float = second_hp-subject.hp
		met_staff = first_hp < 0.01 and damage_done > 0.0
		print("STUDY staff close swing: %.1f damage" % damage_done)
		performed = 4
	if shot_time > 4.50 and shot_time < 5.54:
		contact_floor = minf(contact_floor,flat_distance(subject.position))
		if advanced:
			clearance = minf(clearance,world.combat.foot_clearance(world.player.position))
		return toward(subject.position)
	return Vector3.ZERO

func mount_shot() -> Vector3:
	if shot_time > 0.67 and performed == 0:
		world.ride()
		performed = 1
	if shot_time > 2.51 and shot_time < 4.08:
		return Vector3(0.59,0,-0.81)
	if shot_time > 4.63 and performed == 1:
		met_mount = world.mounted and (not advanced or not world.boarding())
		if advanced and met_mount:
			var hips: Vector3 = world.player.upper.to_global(Vector3.UP*0.755)
			seat_error = hips.distance_to(world.companion.seat())
		world.ride()
		performed = 2
	if shot_time > 5.62 and performed == 2:
		met_mount = met_mount and not world.mounted and (not advanced or not world.boarding())
		performed = 3
		print("STUDY side mount and dismount: %s" % met_mount)
	return Vector3.ZERO

func fox_shot() -> Vector3:
	if shot_time > 0.7 and performed == 0:
		world.target = subject
		world.skill()
		if advanced and subject.ember_mark > 0.0:
			fail("Fox art hit before contact")
		performed = 1
	if performed == 1 and subject.ember_mark > 0.0:
		saw_mark = true
		if flat_distance(subject.position) > 2.24:
			return toward(subject.position)
		aim(subject)
		world.strike()
		performed = 2
	if performed == 2 and subject.ember_mark <= 0.0:
		met_fox = saw_mark and subject.hp <= 135.0
		performed = 3
		print("STUDY fox mark consumed: %s" % met_fox)
	return Vector3.ZERO

func deer_shot() -> Vector3:
	if shot_time > 1.27 and performed == 0:
		world.target = subject
		world.skill()
		if advanced and world.hp > hp_before_heal:
			fail("Deer healed before casting")
		performed = 1
	if performed == 1 and world.hp > hp_before_heal:
		met_deer = true
		print("STUDY deer health: %.1f to %.1f" % [hp_before_heal,world.hp])
		performed = 2
	return Vector3.ZERO

func zheng_shot() -> Vector3:
	if shot_time > 1.02 and performed == 0:
		world.target = subject
		world.skill()
		subject.cooldown = 0.32
		performed = 1
	if advanced and performed == 1 and world.combat.interrupts > 0:
		met_zheng = true
		print("STUDY zheng interrupted: %s" % met_zheng)
		performed = 2
	if shot_time > 3.05 and shot_time < 4.15:
		return Vector3(-0.91,0,0.42)
	return Vector3.ZERO

func aim(enemy: Node3D) -> void:
	world.player.rotation.y = world.heading(enemy.position-world.player.position)
