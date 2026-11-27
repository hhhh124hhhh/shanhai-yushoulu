extends "res://showcase.gd"

const Beast = preload("res://beast.gd")
const Space = preload("res://combat_space.gd")

var boss: Beast
var with_fox := false
var took_risk := false
var life_end := -1.0
var attempted_roll := -1
var strafe_sign := 1.0
var rolls := 0
var peak_lunge := 0.0
var next_log := 0.0
var baseline_hp := 100.0

func start(scene: Node3D) -> void:
	world = scene
	with_fox = "--fox-duel-showcase" in OS.get_cmdline_user_args()
	world.seals = {0:true,1:true,2:true}
	world.hp = 100.0
	world.yaw = -0.18
	world.pitch = 0.19
	world.camera_distance = 6.45
	boss = lookup(8)
	boss.rotation.y = PI
	boss.cooldown = 0.6 if with_fox else 0.34
	var start_point := boss.position+Vector3(0.10,0,4.65 if with_fox else 6.20)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--duel-offset="):
			start_point.x += arg.get_slice("=",1).to_float()
	world.player.position = Land.grounded(start_point)
	world.player.rotation.y = world.heading(boss.position-world.player.position)
	if with_fox:
		world.party = {0:{"level":1,"xp":0,"bond":1}}
		world.set_companion(0)
	world.bond_settle = 0.0
	world.target = boss
	world.update_camera(0.0,true)
	print("DUEL TAKE fox=%s; one guardian beginning at %.0f HP" % [with_fox,boss.hp])

func update(delta: float) -> Vector3:
	elapsed += delta
	var guard: Node = world.combat.guardian
	if world.hp > baseline_hp+0.01:
		finish()
		return Vector3.ZERO
	baseline_hp = world.hp
	peak_lunge = maxf(peak_lunge,guard.lunge_travel)
	if world.victory:
		if life_end < 0.0:
			life_end = elapsed
			print("DUEL VICTORY %.2fs hero=%.1f" % [elapsed,world.hp])
		if elapsed >= life_end+1.7:
			finish()
		return Vector3.ZERO
	if elapsed > 64.0 or not is_instance_valid(boss) or world.hp <= 0.0:
		finish()
		return Vector3.ZERO
	var direct := toward(boss.position)
	var gap := flat_distance(boss.position)
	var bearing: float = world.heading(boss.position-world.player.position)+strafe_sign*0.31
	world.yaw = lerp_angle(world.yaw,bearing,1.0-exp(-delta*1.25))
	if "--trace-duel" in OS.get_cmdline_user_args() and elapsed >= next_log:
		next_log = elapsed+0.8
		print("duel %.1f gap %.2f boss %.0f hero %.0f wind %.2f atk=%s open %.2f target=%s stagger %.2f cds %.2f/%s punished %d/%d" %[elapsed,gap,boss.hp,world.hp,boss.windup,guard.attack,guard.opening,guard.fox_committed,guard.hero_stun,world.dodge_cd,world.combat.staff_contacts,guard.clean_punishes,guard.lure_punishes])
	if guard.hero_stun > 0.0 or world.dodge_time > 0.0:
		return Vector3.ZERO
	if not with_fox and not took_risk:
		if boss.windup > 0.29 and gap < 6.5:
			aim_and_strike()
			if world.combat.staff_age >= 0.0:
				took_risk = true
				attempted_roll = guard.turn_index
				world.dodge()
			return Vector3.ZERO
		if boss.windup <= 0.0:
			return Vector3.ZERO
	if boss.windup > 0.0:
		return defend(direct,gap,guard)
	if with_fox and guard.lure_punishes == 0 and guard.clean_punishes >= 1 and not (guard.opening > 0.0 and guard.opening_from_fox):
		if gap < 3.75:
			return -direct
		if gap > 4.65:
			return direct
		return Vector3.ZERO
	if guard.opening > 0.0 or guard.exposed > 0.15:
		return press(direct,gap,true)
	if boss.recovery > 0.25 and gap < 3.7 and boss.hp < 30.0:
		return press(direct,gap,false)
	var face := (-boss.global_basis.z).dot(-direct)
	if face < 0.52 and boss.cooldown < 0.18:
		return (direct.cross(Vector3.UP)*strafe_sign-direct*0.55).normalized()
	if gap > 4.80:
		return direct
	if gap < (4.02 if not with_fox else 3.7):
		return -direct
	return Vector3.ZERO

func defend(direct: Vector3, gap: float, guard: Node) -> Vector3:
	var hero_floor := Land.grounded(world.player.position)
	var threatened: bool = guard.covers(boss,hero_floor,Space.WALK_RADIUS,true)
	var dodge_way := direct.cross(Vector3.UP)*strafe_sign
	if guard.attack == 2:
		var away := (hero_floor-boss.move_end).slide(Vector3.UP)
		dodge_way = (direct.cross(Vector3.UP)*strafe_sign+away.normalized()*0.25).normalized()
	elif guard.attack == 1:
		dodge_way = (dodge_way+direct*0.12).normalized()
	if guard.fox_committed and not threatened:
		return direct if gap > 2.9 else Vector3.ZERO
	var cutoff := 0.25 if guard.attack == 0 else 0.16
	if threatened and boss.windup <= cutoff and attempted_roll != guard.turn_index:
		var before: float = world.dodge_cd
		world.dodge()
		if world.dodge_cd > before:
			attempted_roll = guard.turn_index
			world.dodge_dir = dodge_way
			rolls += 1
			return dodge_way
	if not threatened and boss.windup < 0.37:
		return direct*0.14 if gap < 5.5 else Vector3.ZERO
	return Vector3.ZERO

func press(direct: Vector3, gap: float, opening: bool) -> Vector3:
	var front := (-boss.global_basis.z).dot(-direct)
	var reach := 3.30 if front > 0.57 else 2.66
	if gap > reach:
		var offset := 0.27 if gap < 3.55 and front < 0.44 else 0.0
		return direct.rotated(Vector3.UP,offset*strafe_sign)
	if world.attack_cd <= 0.0 and world.combat.staff_age < 0.0:
		aim_and_strike()
	if opening:
		return direct*0.44 if gap > 2.35 else Vector3.ZERO
	return Vector3.ZERO

func aim_and_strike() -> void:
	world.player.rotation.y = world.heading(boss.position-world.player.position)
	world.strike()

func finish() -> void:
	var guard: Node = world.combat.guardian
	var success: bool = world.victory and rolls > 0 and guard.breaks > 0
	if with_fox:
		success = success and guard.lure_started > 0 and guard.lure_punishes > 0
	else:
		success = success and guard.hits_on_hero > 0 and guard.denied_cancel > 0 and guard.clean_punishes >= 2 and guard.true_evades > 0 and peak_lunge > 0.6
	print("DUEL RESULT fox=%s victory=%s hero=%.1f damage-events=%d committed-cancel=%d evades=%d misses=%d counters=%d breaks=%d lure=%d lure-punish=%d fox-caught=%d rolls=%d lunge=%.2fm" %[with_fox,world.victory,world.hp,guard.hits_on_hero,guard.denied_cancel,guard.true_evades,guard.whiffs,guard.clean_punishes,guard.breaks,guard.lure_started,guard.lure_punishes,guard.lost_fox,rolls,peak_lunge])
	print("TACTICAL tells=%s first=%.2fs outside=%d maneuver=%.2fs switches=%d fox-support=%d fox-openings=%d" % [guard.planned_tells,guard.first_commit,guard.out_of_coverage,guard.maneuver_time,guard.target_switches,world.combat.brain.fox_support,guard.fox_openings])
	world.get_tree().quit(0 if success and guard.out_of_coverage == 0 else 1)
