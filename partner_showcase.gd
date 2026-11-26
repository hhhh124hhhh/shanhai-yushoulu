extends "res://showcase.gd"

const Beast = preload("res://beast.gd")
const Space = preload("res://combat_space.gd")

var boss: Beast
var chapter := 0
var complete_at := -1.0
var earned_at := -1.0
var current_dodges := 0
var last_dodge_window := -1
var smallest_clearance := INF

func start(host: Node3D) -> void:
	world = host
	world.party = {0:{"level":1,"xp":0,"bond":1},1:{"level":1,"xp":0,"bond":1},2:{"level":1,"xp":0,"bond":1}}
	world.seals = {0:true,1:true,2:true}
	world.hp = 100.0
	world.yaw = 0.17
	world.pitch = 0.19
	world.camera_distance = 7.35
	boss = lookup(8)
	boss.rotation.y = PI
	boss.cooldown = 0.90
	for beast in world.beasts:
		if beast != boss:
			beast.cooldown = 75.0
	world.player.position = Land.grounded(boss.position+Vector3(0.3,0,5.0))
	world.player.rotation.y = world.heading(boss.position-world.player.position)
	world.set_companion(0)
	world.bond_settle = 0.0
	world.target = boss
	world.update_camera(0.0,true)
	print("COMPANION TAKE: one guardian, manual F disabled in rehearsal")

func update(delta: float) -> Vector3:
	elapsed += delta
	var brain: Node = world.combat.brain
	if world.victory:
		if complete_at < 0.0:
			complete_at = elapsed
		elif elapsed > complete_at+2.0:
			finish()
		return Vector3.ZERO
	if elapsed > 66.0 or not is_instance_valid(boss):
		finish()
		return Vector3.ZERO
	var to_enemy := toward(boss.position)
	var gap := flat_distance(boss.position)
	var side_dir := to_enemy.cross(Vector3.UP)
	var camera_goal: float = world.heading(boss.position-world.player.position)+[-0.32,0.29,-0.23][chapter]
	world.yaw = lerp_angle(world.yaw,camera_goal,1.0-exp(-delta*0.90))
	if is_instance_valid(world.companion):
		var companion: Beast = world.companion
		for shape in Space.body(companion.position,companion.rotation.y,companion.kind):
			smallest_clearance = minf(smallest_clearance,Space.flat(world.player.position-shape).length()-shape.y-Space.WALK_RADIUS)
	if chapter == 0 and brain.hits[0] > 0:
		if earned_at < 0.0:
			earned_at = elapsed
			print("FOX chase contact %.2fs, guardian hp %.1f" % [elapsed,boss.hp])
		if elapsed >= earned_at+1.9 and world.companion.move_age < 0.0:
			next_partner()
	elif chapter == 1 and brain.protects > 0 and world.combat.guardian.ripostes > 0:
		if earned_at < 0.0:
			earned_at = elapsed
			print("DEER automatic protection followed by staff counter %.2fs, player hp %.1f" % [elapsed,world.hp])
		if elapsed >= earned_at+1.6 and world.companion.move_age < 0.0:
			next_partner()
	elif chapter == 2 and brain.interrupts > 0 and earned_at < 0.0:
		earned_at = elapsed
		print("ZHENG automatic interruption %.2fs, guardian hp %.1f" % [elapsed,boss.hp])
	if world.hp < 45.0 and world.fruit > 0 and boss.windup <= 0.0:
		world.feed()
	if world.dodge_time > 0.0:
		return Vector3.ZERO
	if boss.windup > 0.0:
		if chapter == 1 and brain.protects == 0:
			return to_enemy if gap > 3.65 else Vector3.ZERO
		if boss.windup < 0.17 and world.dodge_cd <= 0.0 and world.combat.guardian.turn_index != last_dodge_window:
			world.dodge()
			world.dodge_dir = side_dir
			last_dodge_window = world.combat.guardian.turn_index
			current_dodges += 1
		return side_dir*0.58 if world.combat.guardian.attack == 0 else -to_enemy*0.31
	if chapter == 1 and brain.protects > 0 and world.combat.guardian.ripostes == 0:
		return press(to_enemy,gap)
	if chapter == 1 and brain.protects == 0 and (-boss.global_basis.z).dot(-to_enemy) < 0.57:
		return (side_dir-to_enemy*0.58).normalized()
	if chapter == 2 and brain.interrupts > 0:
		return press(to_enemy,gap)
	if chapter == 0 and brain.hits[0] > 0 and boss.hp > 130.0:
		return press(to_enemy,gap)
	var distance := 3.35 if chapter == 1 else (4.40 if chapter == 2 else 3.85)
	if gap > distance+0.29:
		return to_enemy
	if gap < distance-0.52:
		return -to_enemy
	return Vector3.ZERO

func press(direction: Vector3, gap: float) -> Vector3:
	if gap > 2.40:
		if gap < 3.6 and world.velocity.length() < 1.12 and world.dodge_cd <= 0.0:
			return direction.rotated(Vector3.UP,0.43)
		return direction
	if world.attack_cd <= 0.0 and world.combat.staff_age < 0.0:
		world.player.rotation.y = world.heading(boss.position-world.player.position)
		world.strike()
	return Vector3.ZERO

func next_partner() -> void:
	world.player.rotation.y = world.heading(boss.position-world.player.position)
	world.cycle()
	chapter = world.active
	world.bond_settle = 0.0
	earned_at = -1.0
	print("PARTNER SWITCH %d %.2fs" % [chapter,elapsed])

func finish() -> void:
	var brain: Node = world.combat.brain
	var ripostes: int = world.combat.guardian.ripostes
	var manual := false
	for count in world.combat.arts_cast:
		manual = manual or count > 0
	var passed: bool = brain.hits[0] > 0 and brain.protects > 0 and ripostes > 0 and brain.interrupts > 0 and world.victory and not manual and smallest_clearance >= -0.025
	print("PARTNER TAKE RESULT fox=%d deer=%d riposte=%d zheng=%d victory=%s manual=%s" % [brain.hits[0],brain.protects,ripostes,brain.interrupts,world.victory,manual])
	print("PARTNER TAKE movement(m)=%s observed(s)=%s danger-exits=%s hero-dodges=%d clearance=%.3fm" % [brain.repositioned,brain.observed,brain.avoided_space,current_dodges,smallest_clearance])
	world.get_tree().quit(0 if passed else 1)
