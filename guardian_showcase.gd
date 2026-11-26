extends "res://showcase.gd"

const SCENES := [11.5, 13.5, 14.0, 7.50]
const LABELS := [
	"步战 · 读扑击，侧闪，抢落地",
	"烛尾狐 · 骑乘烛火旋，跃鞍杖击",
	"听岚鹿 · 借风卸力，落地杖反",
	"裂碑狰 · 玄岩崩中断碎地",
]

var scene := 0
var age := 0.0
var boss: Node3D
var beat := 0
var pass_foot := false
var pass_fox := false
var pass_deer := false
var pass_zheng := false
var rest := 0.0
var start_contacts := 0
var start_interrupts := 0
var start_dodges := 0
var orientation := 0.0

func start(host: Node3D) -> void:
	world = host
	world.camera_distance = 6.45
	world.seals = {0:true,1:true,2:true}
	world.party = {0:{"level":1,"xp":0,"bond":1},1:{"level":1,"xp":0,"bond":1},2:{"level":1,"xp":0,"bond":1}}
	setup()

func setup() -> void:
	var guard: Node = world.combat.guardian
	boss = lookup(8)
	if not is_instance_valid(boss):
		world.spawn_beast(8)
		boss = lookup(8)
	world.victory = false
	world.claimed.erase(8)
	world.set_companion([-1,0,1,2][scene])
	world.hp = 100.0
	world.velocity = Vector3.ZERO
	world.knock = Vector3.ZERO
	world.invuln = 0.0
	world.attack_cd = 0.0
	world.dodge_cd = 0.0
	world.dodge_time = 0.0
	world.skill_cd = 0.0
	world.combat.reset_input()
	guard.posture = 0.0
	guard.exposed = 0.0
	guard.vault = 0.0
	guard.ward = 0.0
	guard.riposte = 0.0
	guard.turn_index = 2 if scene == 3 else (1 if scene == 2 else 0)
	var center := Vector3(0.4,0,-91.6)
	boss.position = Land.grounded(center)
	boss.home = boss.position
	boss.rotation.y = PI
	boss.hp = 118.0 if scene == 3 else 185.0
	boss.move_age = -1.0
	boss.windup = 0.0
	boss.move_phase = 0.0
	boss.recovery = 0.0
	boss.ember_mark = 0.0
	boss.stagger = 0.0
	boss.guard_style = -1
	boss.cooldown = [0.65,3.1,2.55,1.0][scene]
	for beast in world.beasts:
		if beast != boss:
			beast.cooldown = 90.0
	var near: Vector3 = [Vector3(0,0,4.35),Vector3(1.5,0,4.85),Vector3(1.65,0,3.72),Vector3(0.0,0,3.76)][scene]
	world.player.position = Land.grounded(center+near)
	world.player.rotation.y = world.heading(boss.position-world.player.position)
	if is_instance_valid(world.companion):
		var offset: Vector3 = [Vector3.ZERO,Vector3(0.0,0,4.80),Vector3(0.05,0,3.90),Vector3(3.0,0,2.10)][scene]
		world.companion.position = Land.grounded(center+offset)
		world.companion.rotation.y = world.heading(boss.position-world.companion.position)
		world.bond_settle = 5.0
		world.presentation_yaw = world.companion.rotation.y
	world.yaw = [-0.33,0.34,0.36,-0.36][scene]
	orientation = world.yaw
	world.pitch = 0.17
	world.target = boss
	world.focus_time = 0.0
	world.update_camera(0.0,true)
	world.notify(LABELS[scene],3.0)
	beat = 0
	rest = 0.0
	start_contacts = world.combat.staff_contacts
	start_interrupts = world.combat.interrupts
	start_dodges = guard.dodges[0]
	print("GUARDIAN CHAPTER %d %.2fs" % [scene+1,elapsed])

func update(delta: float) -> Vector3:
	elapsed += delta
	age += delta
	if age >= float(SCENES[scene]):
		if scene == SCENES.size()-1:
			var guard: Node = world.combat.guardian
			var result: bool = pass_foot and pass_fox and pass_deer and pass_zheng and world.victory and guard.tells.count(0) == 0
			print("GUARDIAN RESULT foot=%s vault=%s ward_and_riposte=%s interrupt=%s victory=%s" % [pass_foot,pass_fox,pass_deer,pass_zheng,world.victory])
			print("GUARDIAN COUNTS tells=%s avoided=%s vault=%d catch=%d counter=%d breaks=%d flanks=%d" % [guard.tells,guard.dodges,guard.vault_contacts,guard.braces,guard.ripostes,guard.breaks,guard.flanks])
			world.get_tree().quit(0 if result else 1)
			return Vector3.ZERO
		scene += 1
		age = 0.0
		setup()
	if not is_instance_valid(boss) or world.victory:
		return Vector3.ZERO
	var desired: float = world.heading(boss.position-world.player.position)+(0.29 if scene in [1,2] else -0.36)
	world.yaw = lerp_angle(world.yaw,desired,1.0-exp(-delta*1.55))
	world.focus_time = 0.16
	if scene == 0:
		return footwork()
	if scene == 1:
		return fox_work()
	if scene == 2:
		return deer_work()
	return stone_work()

func footwork() -> Vector3:
	if age < 0.65:
		return Vector3.ZERO
	if not pass_foot and world.combat.guardian.dodges[0] > start_dodges and world.combat.staff_contacts > start_contacts and boss.hp < 180.0:
		pass_foot = world.hp >= 99.0
		if pass_foot:
			print("GUARDIAN FOOT dodge into contact, hp=%.1f" % world.hp)
	return fight()

func fox_work() -> Vector3:
	if beat == 0 and age > 0.65:
		world.ride()
		if world.boarding():
			beat = 1
	if beat == 1 and world.mounted and not world.boarding() and age > 1.82:
		if flat_distance(boss.position) > 3.8:
			return toward(boss.position)
		world.skill()
		if world.companion.move_age >= 0.0:
			beat = 2
	if beat == 2 and world.combat.guardian.vault > 0.0:
		world.ride()
		if world.boarding():
			beat = 3
	if beat == 2 and age > 5.9 and world.skill_cd <= 0.0:
		beat = 1
	if beat == 3 and not world.mounted and not world.boarding():
		if world.combat.guardian.vault_contacts > 0:
			pass_fox = true
			beat = 4
			print("GUARDIAN FOX mounted rush, dismount and marked hit %.2fs" % elapsed)
		return fight(true)
	if beat == 4:
		return fight()
	return Vector3.ZERO

func deer_work() -> Vector3:
	if beat == 0 and age > 0.6:
		world.ride()
		if world.boarding():
			beat = 1
	if beat == 1 and world.mounted and not world.boarding() and boss.windup > 0.0:
		world.skill()
		if world.companion.move_age >= 0.0:
			beat = 2
	if beat == 2 and world.combat.guardian.braces > 0:
		if world.companion.move_age < 0.0 and world.mounted:
			world.ride()
			if world.boarding():
				beat = 3
	if beat == 2 and age > 5.0 and world.skill_cd <= 0.0:
		beat = 1
	if beat == 3 and not world.mounted and not world.boarding():
		if world.combat.guardian.ripostes > 0 and not pass_deer:
			pass_deer = true
			print("GUARDIAN DEER caught strike and answered %.2fs" % elapsed)
		return fight(true)
	return Vector3.ZERO

func stone_work() -> Vector3:
	if beat == 0 and boss.windup > 0.95:
		world.skill()
		if world.skill_cd > 0.0:
			beat = 1
	if beat == 1 and world.combat.interrupts > start_interrupts:
		beat = 2
		pass_zheng = true
		print("GUARDIAN ZHENG interrupted quake %.2fs" % elapsed)
	if beat == 2:
		if boss.windup > 0.30 and world.skill_cd <= 0.0:
			world.skill()
		return fight()
	return Vector3.ZERO

func fight(commit := false) -> Vector3:
	var distance := flat_distance(boss.position)
	var direct := toward(boss.position)
	if world.dodge_time > 0.0 or world.boarding():
		return Vector3.ZERO
	if not commit and boss.windup > 0.0:
		if boss.windup < 0.18 and world.dodge_cd <= 0.0:
			world.dodge()
			world.dodge_dir = direct.cross(Vector3.UP)
		return direct.cross(Vector3.UP)*(0.55 if distance < 4.8 else 0.35)
	if distance > (3.5 if world.mounted else 2.22):
		return direct
	if world.attack_cd <= 0.0 and world.combat.staff_age < 0.0:
		world.player.rotation.y = world.heading(boss.position-world.player.position)
		world.strike()
	return Vector3.ZERO


