extends Node

const PlaytestLog = preload("res://playtest_log.gd")

const Land = preload("res://landscape.gd")
const Space = preload("res://combat_space.gd")
const Beast = preload("res://beast.gd")
const CUE := [0.71, 0.87, 1.32]
const END := [1.15, 1.28, 1.77]
const RECOVERY := [0.85, 1.04, 1.32]
const RANGE := [6.1, 4.45, 7.7]
const DUEL_CUE := [0.58,0.66,1.02]
const DUEL_END := [0.94,1.02,1.40]
const DUEL_RECOVERY := [0.46,0.40,0.52]
const HALF_ARC := 1.08
const SWEEP_REACH := 3.85
const QUAKE_RADIUS := 2.33
const HINTS := ["伏身直扑 · 向两侧闪", "甩首横扫 · 退开或绕背", "蓄力碎地 · 离开落点 / 玄岩崩打断"]

var world: Node3D
var playtest: PlaytestLog
var combat: RefCounted
var attack := 0
var turn_index := 0
var facing := Vector3.FORWARD
var posture := 0.0
var exposed := 0.0
var ward := 0.0
var autonomous_ward := false
var riposte := 0.0
var vault := 0.0
var landed_vault := false
var tells := [0,0,0]
var dodges := [0,0,0]
var braces := 0
var vault_contacts := 0
var ripostes := 0
var breaks := 0
var flanks := 0
var guardian_body: Beast
var controlled_drill := false
var last_attack := -1
var repetition := 0
var began_on_hero := false
var opening := 0.0
var opening_from_fox := false
var posture_grace := 0.0
var hero_stun := 0.0
var cornered_fox: Beast
var lure := 0.0
var fox_aim: Beast
var fox_committed := false
var lure_started := 0
var lure_punishes := 0
var clean_punishes := 0
var true_evades := 0
var whiffs := 0
var blocks := 0
var hits_on_hero := 0
var lost_fox := 0
var fox_disrupted := 0.0
var denied_cancel := 0
var lunge_travel := 0.0
var plan_side := 1.0
var maneuver_hold := 0.0
var escape_time := 0.0
var escape_direction := Vector3.ZERO
var maneuver_time := 0.0
var first_commit := -1.0
var planned_tells := [0,0,0]
var out_of_coverage := 0
var threat_fox: Beast
var hero_pressure := 0.0
var target_held := 0.0
var fox_position := Vector3.ZERO
var fox_velocity := Vector3.ZERO
var target_switches := 0
var fox_openings := 0
var observed_maneuver := ""
var combo_chain := 0

func nearby() -> bool:
	return not controlled_drill and is_instance_valid(guardian_body) and not guardian_body.owned and guardian_body.hp > 0 and Space.flat(world.player.position-guardian_body.position).length() < 12.5

func reset_transient() -> void:
	opening = 0.0
	hero_stun = 0.0
	lure = 0.0
	fox_aim = null
	threat_fox = null
	hero_pressure = 0.0
	target_held = 0.0
	fox_velocity = Vector3.ZERO
	cornered_fox = null
	fox_disrupted = 0.0
	maneuver_time = 0.0
	maneuver_hold = 0.0
	escape_time = 0.0
	combo_chain = 0

func fox_pressure(enemy: Beast, partner: Beast) -> void:
	if controlled_drill or world.mounted or Space.flat(world.player.position-partner.position).length() < 2.4:
		return
	threat_fox = partner
	lure = 3.05
	if "--trace-duel" in OS.get_cmdline_user_args():
		print("FOX contact t=%.2f boss=%0.1fm hero=%0.1fm" % [world.t,Space.flat(enemy.position-partner.position).length(),Space.flat(world.player.position-partner.position).length()])
	if enemy.move_age < 0.0 or enemy.move_impact:
		enemy.cooldown = minf(enemy.cooldown,maxf(enemy.recovery+0.07,0.26))

func openings(foe: Beast, elapsed: float, because_fox: bool) -> void:
	playtest.emit("guardian_opening",{"attack_id":turn_index,"duration":elapsed,"from_fox":because_fox})
	opening = elapsed
	opening_from_fox = because_fox
	foe.recovery = maxf(foe.recovery,0.22)

func _init(host: Node3D, controller: RefCounted) -> void:
	world = host
	playtest = host.playtest
	combat = controller

func tick(delta: float) -> void:
	exposed = maxf(0.0,exposed-delta)
	ward = maxf(0.0,ward-delta)
	riposte = maxf(0.0,riposte-delta)
	vault = maxf(0.0,vault-delta)
	opening = maxf(0.0,opening-delta)
	hero_stun = maxf(0.0,hero_stun-delta)
	lure = maxf(0.0,lure-delta)
	hero_pressure = move_toward(hero_pressure,0.0,delta*1.15)
	target_held = maxf(0.0,target_held-delta)
	maneuver_hold = maxf(0.0,maneuver_hold-delta)
	escape_time = maxf(0.0,escape_time-delta)
	fox_disrupted = maxf(0.0,fox_disrupted-delta)
	posture_grace = maxf(0.0,posture_grace-delta)
	if exposed <= 0.0 and posture_grace <= 0.0:
		posture = maxf(0.0,posture-delta*(4.0 if controlled_drill else 8.5))

func update(enemy: Beast, floor_pos: Vector3, delta: float) -> void:
	guardian_body = enemy
	var fox: Beast = world.companion
	if not controlled_drill and not world.mounted and is_instance_valid(fox) and fox.kind == 0:
		var sample := (fox.position-fox_position).slide(Vector3.UP)/delta
		fox_velocity = fox_velocity.lerp(sample.limit_length(9.0),1.0-exp(-delta*12.0))
		fox_position = fox.position
	if enemy.move_age >= 0.0:
		observe_maneuver(enemy,"committed")
		advance(enemy,floor_pos,delta)
		return
	if enemy.recovery > 0.0 or exposed > 0.0:
		observe_maneuver(enemy,"exposed" if exposed > 0.0 else "recovery")
		enemy.moving = 0.0
		enemy.guard_pose = 0.4 if exposed > 0.0 else 0.0
		return
	enemy.guard_pose = 0.0
	if controlled_drill:
		update_drill(enemy,floor_pos,delta)
		return
	select_target(enemy,floor_pos,fox)
	var tracking_fox := is_instance_valid(fox_aim)
	var focus := fox_aim.position if tracking_fox else floor_pos
	var velocity: Vector3 = fox_velocity if tracking_fox else world.velocity
	var committed: bool = not tracking_fox and combat.staff_age >= 0.0
	var difference := (focus-enemy.position).slide(Vector3.UP)
	var gap := difference.length()
	if gap > 14.0:
		observe_maneuver(enemy,"idle")
		enemy.moving = 0.0
		return
	var direction := difference.normalized()
	var retreat := velocity.dot(direction)
	# Lead movement naturally; keep lead mild during a roll so a well-timed dodge still beats a lunge.
	var lead := (velocity*0.06).limit_length(0.25) if not tracking_fox and world.dodge_time > 0.0 else (velocity*0.22).limit_length(0.82)
	var aim := focus+lead
	var desired: float = world.heading(aim-enemy.position)
	combat.turn(enemy,desired,delta*(1.75 if enemy.hp <= 105.0 else 1.55))
	var next := duel_attack(enemy,focus,aim,retreat,committed,tracking_fox)
	var close_after_quake := next == 2 and last_attack == 2 and gap > 4.28 and gap < 5.65
	if close_after_quake:
		var probe: Vector3 = combat.body_move(enemy.position,enemy.position+direction*0.42,enemy.rotation.y,enemy.kind,combat.blockers(enemy.position,enemy))
		if Space.flat(probe-enemy.position).dot(Space.flat(direction)) > 0.20:
			next = -1
	if next >= 0 and enemy.cooldown <= 0.0 and (world.habitat == null or combat.wild.slot_open(enemy,floor_pos,combat.wild.rivals(enemy,floor_pos))):
		planned_tells[next] += 1
		if first_commit < 0.0:
			first_commit = world.t
		begin(enemy,aim,next,tracking_fox)
		combat.wild.note_commit(enemy)
		var radius := float(Space.BODY_RADIUS[0]) if tracking_fox else Space.WALK_RADIUS
		if not covers(enemy,focus,radius,true):
			out_of_coverage += 1
		return
	var facing_error := angle_difference(enemy.rotation.y,desired)
	var course := direction
	var gait := 5.25 if enemy.hp <= 105.0 else 4.45
	var mount_room: float = combat.mount_approach_room(enemy.position)*0.30 if not tracking_fox else 0.0
	if gap < 3.05+mount_room or (gap < 5.2 and absf(facing_error) > 0.52):
		observe_maneuver(enemy,"orbit")
		# The head proxy needs space to turn. Keep an arc instead of pushing into the nearest body.
		if absf(facing_error) > 0.22 and maneuver_hold <= 0.0:
			plan_side = signf(facing_error)
			maneuver_hold = 0.28
		course = (-direction*0.68+direction.rotated(Vector3.UP,plan_side*PI*0.5)).normalized()
		gait = 3.65
		maneuver_time += delta
	elif next >= 0 or (gap < 4.15+mount_room and absf(facing_error) < 0.35):
		observe_maneuver(enemy,"hold")
		enemy.moving = 0.0
		return
	else:
		observe_maneuver(enemy,"approach")
	move_tactically(enemy,course,gait,delta)

func observe_maneuver(enemy: Beast, maneuver: String) -> void:
	if playtest.enabled and observed_maneuver != maneuver:
		observed_maneuver = maneuver
		playtest.emit("guardian_maneuver",{"maneuver":maneuver,"target":"fox" if is_instance_valid(fox_aim) else "player",
			"position":PlaytestLog.point(enemy.position),"player_position":PlaytestLog.point(world.player.position)})

func select_target(enemy: Beast, hero: Vector3, fox: Beast) -> void:
	var selected: Beast
	if not world.mounted and is_instance_valid(fox) and fox == threat_fox and lure > 0.0 and fox_disrupted <= 0.0:
		var front := -enemy.global_basis.z.normalized()
		var from_enemy := (hero-enemy.position).slide(Vector3.UP)
		var to_fox := (fox.position-enemy.position).slide(Vector3.UP)
		var separate := from_enemy.normalized().dot(to_fox.normalized()) < 0.58 and Space.flat(fox.position-hero).length() >= 2.65
		if separate and to_fox.length() <= 7.2:
			var hero_score := 3.5-maxf(0.0,from_enemy.length()-3.1)*0.52+hero_pressure
			hero_score += front.dot(from_enemy.normalized())*0.65
			var hero_facing: Vector3 = -world.player.global_basis.z
			if combat.staff_age >= 0.0 and from_enemy.length() < 4.25 and hero_facing.dot(-from_enemy.normalized()) > 0.55:
				hero_score += 2.35
			var fox_score := 4.0+lure*0.83-maxf(0.0,to_fox.length()-3.2)*0.53
			fox_score += front.dot(to_fox.normalized())*0.65
			if fox.move_age >= 0.0 and not fox.move_impact:
				fox_score += 0.75
			if target_held > 0.0:
				fox_score += 0.94 if fox_aim == fox else -0.56
			if fox_score > hero_score:
				selected = fox
	if fox_aim != selected:
		if "--trace-duel" in OS.get_cmdline_user_args():
			print("FOCUS t=%.2f fox=%s pressure=%.2f hero=%.2f" % [world.t,selected != null,lure,hero_pressure])
		target_held = 0.70
		target_switches += 1
		fox_aim = selected
		if playtest.enabled:
			playtest.emit("guardian_target",{"target":"fox" if is_instance_valid(selected) else "player",
				"lure":lure,"hero_pressure":hero_pressure,"hero_position":PlaytestLog.point(hero),"enemy_position":PlaytestLog.point(enemy.position)})

func update_drill(enemy: Beast, focus: Vector3, delta: float) -> void:
	var difference := (focus-enemy.position).slide(Vector3.UP)
	var gap: float = combat.player_gap(enemy.position,focus,difference.length())
	if gap > 14.0:
		enemy.moving = 0.0
		return
	combat.turn(enemy,world.heading(difference),delta)
	var pattern: Array = [0,1,2,1,0,2] if enemy.hp > Beast.HEALTH[2]*0.5 else [1,0,2,0,1,2]
	var next: int = pattern[turn_index%pattern.size()]
	var reach_range: float = RANGE[next]
	var direction := difference.normalized()
	var ready := gap <= reach_range and enemy.cooldown <= 0.0
	var facing_player := (-enemy.global_basis.z).dot(direction) > 0.48
	if ready and facing_player:
		begin(enemy,focus,next)
	elif ready and gap < 5.0:
		# If the head proxy cannot rotate beside another body, first give the turn room.
		var turn_side := signf(angle_difference(enemy.rotation.y,world.heading(difference)))
		var sideways := direction.cross(Vector3.UP)*turn_side
		var before := enemy.position
		combat.move_beast(enemy,before+(-direction+sideways*0.42)*2.2*delta,delta)
		if enemy.moving < 0.45:
			combat.move_beast(enemy,before-sideways*2.0*delta,delta)
	elif gap > (reach_range*0.82 if enemy.cooldown <= 0.0 else 3.5):
		combat.move_beast(enemy,enemy.position+direction*3.2*delta,delta)
	else:
		enemy.moving = 0.0

func move_tactically(enemy: Beast, course: Vector3, gait: float, delta: float) -> void:
	if escape_time > 0.0:
		combat.move_beast(enemy,enemy.position+escape_direction*gait*delta,delta)
		return
	var origin := enemy.position
	var step := gait*delta
	var blockers: Array[Vector3] = combat.blockers(origin,enemy)
	var route := course
	var desired: Vector3 = combat.body_move(origin,origin+course*step,enemy.rotation.y,enemy.kind,blockers)
	var travel := Space.flat(desired-origin).length()
	if travel < step*0.55:
		for side: float in [plan_side,-plan_side]:
			var slip := course.rotated(Vector3.UP,side*1.05)
			var end: Vector3 = combat.body_move(origin,origin+slip*step*0.82,enemy.rotation.y,enemy.kind,blockers)
			var distance := Space.flat(end-origin).length()
			if distance > travel+step*0.10:
				travel = distance
				route = slip*0.82
				plan_side = side
	if travel >= step*0.25:
		combat.move_beast(enemy,origin+route*step,delta)
		return
	# Opposing slides can cancel each other at a column or another body.
	# Commit briefly to the clearest retreat so turning can resume.
	var candidates := [enemy.global_basis.z.normalized(),-course,course.rotated(Vector3.UP,2.05),course.rotated(Vector3.UP,-2.05)]
	var best_distance := gait*delta*0.25
	for direction: Vector3 in candidates:
		var end: Vector3 = combat.body_move(origin,origin+direction*gait*delta,enemy.rotation.y,enemy.kind,blockers)
		var distance := Space.flat(end-origin).length()
		if distance > best_distance:
			best_distance = distance
			escape_direction = direction
			escape_time = 0.38
	if escape_time > 0.0:
		combat.move_beast(enemy,origin+escape_direction*gait*delta,delta)

func duel_attack(enemy: Beast, focus: Vector3, aim: Vector3, radial_speed: float, committed: bool, tracking_fox: bool) -> int:
	var front := -enemy.global_basis.z.normalized()
	var offset := (focus-enemy.position).slide(Vector3.UP)
	var gap := offset.length()
	var alignment := front.dot(offset.normalized())
	var radius := float(Space.BODY_RADIUS[0]) if tracking_fox else Space.WALK_RADIUS
	var catch_point := attack_end(enemy.position,front,aim,2)
	var best := -1
	var best_score := -INF
	for style in 3:
		if not in_attack(style,focus,radius,enemy.position,front,attack_end(enemy.position,front,aim,style)):
			continue
		var score := 0.0
		match style:
			0:
				if gap < 3.75 or alignment < 0.93:
					continue
				var stride := enemy.position+front*minf(2.75,gap-2.45)
				var moved: Vector3 = combat.body_move(enemy.position,stride,enemy.rotation.y,enemy.kind,combat.blockers(enemy.position,enemy))
				if Space.flat(moved-enemy.position).dot(Space.flat(front)) < minf(1.7,gap-2.82):
					continue
				score = 3.4-absf(gap-5.55)*0.53+clampf(radial_speed,-2.0,2.0)*0.32
			1:
				if alignment < (0.18 if gap <= 4.1 else 0.57):
					continue
				score = 3.65-absf(gap-3.25)*0.32+clampf(-radial_speed,0.0,2.0)*0.35
			2:
				if alignment < 0.78 or gap > 7.35 or not in_attack(style,aim,radius,enemy.position,front,catch_point):
					continue
				score = 2.15+maxf(0.0,gap-5.4)*0.95+(0.75 if committed else 0.0)
		score += 0.75 if committed and style == 1 else 0.0
		score -= (0.88+repetition*0.85) if style == last_attack else 0.0
		if score > best_score:
			best_score = score
			best = style
	return best

func attack_end(origin: Vector3, forward: Vector3, at: Vector3, style: int) -> Vector3:
	var reach := clampf(Space.flat(at-origin).dot(Space.flat(forward)),1.4,5.25)
	return Land.grounded(origin+forward*(5.1 if style == 0 else reach))

func begin(enemy: Beast, floor_pos: Vector3, next: int, hunting_fox := false) -> void:
	attack = next
	repetition = repetition+1 if last_attack == next else 0
	last_attack = next
	fox_committed = hunting_fox
	cornered_fox = fox_aim if hunting_fox else null
	if hunting_fox:
		lure_started += 1
		lure = 0.0
	opening = 0.0
	lunge_travel = 0.0
	turn_index += 1
	tells[attack] += 1
	facing = -enemy.global_basis.z.normalized()
	enemy.move_age = 0.0
	enemy.move_impact = false
	enemy.move_hit = false
	enemy.move_from = enemy.position
	if controlled_drill:
		var reach := clampf(Space.flat(floor_pos-enemy.position).length(),1.4,5.25)
		enemy.move_end = Land.grounded(enemy.position+facing*(5.1 if attack == 0 else reach))
	else:
		enemy.move_end = attack_end(enemy.position,facing,floor_pos,attack)
		if attack == 0:
			var approach: Vector3 = combat.body_move(enemy.position,enemy.move_end,enemy.rotation.y,enemy.kind,combat.scenery(enemy.position))
			var reach := clampf((approach-enemy.position).dot(facing),0.0,(enemy.move_end-enemy.position).dot(facing))
			enemy.move_end = Land.grounded(enemy.position+facing*reach)
	enemy.windup = CUE[attack] if controlled_drill else DUEL_CUE[attack]
	enemy.guard_style = attack
	var hero_floor := Land.grounded(world.player.position)
	began_on_hero = covers(enemy,hero_floor,Space.WALK_RADIUS,true)
	if playtest.enabled:
		playtest.emit("guardian_attack",{"phase":"commit","attack_id":turn_index,"move":attack,
			"target":"fox" if hunting_fox else "player","aim":PlaytestLog.point(floor_pos),
			"origin":PlaytestLog.point(enemy.move_from),"end":PlaytestLog.point(enemy.move_end),
			"windup":enemy.windup,"hero_covered_at_commit":began_on_hero})
	combat.vfx.guardian_tell(attack,enemy.move_from,enemy.move_end,facing,enemy.windup,enemy)
	world.play_sound(["pounce_draw","sweep_draw","stone_draw"][attack],enemy.position)

func advance(enemy: Beast, floor_pos: Vector3, delta: float) -> void:
	var impact: float = CUE[attack] if controlled_drill else DUEL_CUE[attack]
	var finish: float = END[attack] if controlled_drill else DUEL_END[attack]
	enemy.move_age += delta
	var age := enemy.move_age
	enemy.windup = 0.0 if enemy.move_impact else maxf(0.0,impact-age)
	enemy.move_phase = smoothstep(0.0,impact*0.81,age) if age < impact and not enemy.move_impact else -1.0+smoothstep(impact,finish,age)
	enemy.guard_pose = 0.0
	enemy.moving = 0.0
	if attack == 0 and age > impact-0.21 and not enemy.move_impact:
		var launch := clampf((age-impact+0.21)/0.21,0.0,1.0)
		enemy.flight = sin(PI*launch)
		var progress := smoothstep(impact-0.21,impact,age)
		var before := enemy.position
		combat.move_beast(enemy,enemy.move_from.lerp(enemy.move_end,progress),delta)
		lunge_travel = Space.flat(enemy.position-enemy.move_from).length()
		var catches_hero: bool = hero_in_pounce(before,enemy.position,floor_pos) and world.invuln <= 0.0
		var catches_fox := fox_committed and fox_in_pounce(before,enemy.position,cornered_fox)
		if not controlled_drill and lunge_travel > 0.14 and (catches_hero or catches_fox):
			enemy.move_impact = true
			enemy.windup = 0.0
			enemy.move_phase = -1.0
			combat.vfx.cancel_tell(enemy)
			resolve(enemy,floor_pos,catches_hero,catches_fox)
	if not enemy.move_impact and age >= impact:
		enemy.move_impact = true
		resolve(enemy,floor_pos)
	if age >= finish:
		enemy.move_age = -1.0
		enemy.move_phase = 0.0
		if controlled_drill:
			enemy.recovery = RECOVERY[attack]
			enemy.cooldown = enemy.recovery+0.52
		else:
			var rest: float = DUEL_RECOVERY[attack]
			var can_combo := opening <= 0.0 and combo_chain < (2 if enemy.hp <= 105.0 else 1) and Space.flat(floor_pos-enemy.position).length() < 6.4
			if opening > 0.0:
				combo_chain = 0
				rest = maxf(rest,opening*0.72)
				enemy.recovery = maxf(enemy.recovery,rest)
				enemy.cooldown = enemy.recovery+(0.14 if enemy.hp > 105.0 else 0.05)
			elif can_combo:
				combo_chain += 1
				enemy.recovery = 0.06
				enemy.cooldown = 0.08
			else:
				combo_chain = 0
				enemy.recovery = maxf(enemy.recovery,rest)
				enemy.cooldown = enemy.recovery+(0.14 if enemy.hp > 105.0 else 0.05)
		enemy.guard_style = -1

func covers(enemy: Beast, point: Vector3, radius: float, forecast := false) -> bool:
	var tip := enemy.position if attack == 0 and not forecast else enemy.move_end
	return in_attack(attack,point,radius,enemy.move_from,facing,tip)

func in_attack(style: int, point: Vector3, radius: float, origin: Vector3, forward: Vector3, tip: Vector3) -> bool:
	var at := Space.flat(point-origin)
	match style:
		0:
			return Space.lane_contact(point,origin+forward*0.65,tip+forward*2.25,0.93,radius)
		1:
			return at.length() <= SWEEP_REACH+radius and (at.length() < 1.0 or Space.flat(forward).dot(at.normalized()) >= cos(HALF_ARC+asin(clampf(radius/at.length(),0.0,0.9))))
	return Space.flat(point-tip).length() <= QUAKE_RADIUS+radius

func hero_in_pounce(from: Vector3, to: Vector3, floor_pos: Vector3) -> bool:
	var start := from+facing*0.72
	var tip := to+facing*2.27
	if world.mounted:
		for shape in Space.body(floor_pos,world.companion.rotation.y,world.active):
			if Space.lane_contact(shape,start,tip,0.91,shape.y):
				return true
		return false
	return Space.lane_contact(floor_pos,start,tip,0.91,Space.WALK_RADIUS)

func fox_in_pounce(from: Vector3, to: Vector3, fox: Beast) -> bool:
	if not is_instance_valid(fox) or fox != world.companion:
		return false
	for shape in Space.body(fox.position,fox.rotation.y,fox.kind):
		if Space.lane_contact(shape,from+facing*0.72,to+facing*2.27,0.91,shape.y):
			return true
	return false

func resolve(enemy: Beast, floor_pos: Vector3, immediate := false, fox_contact := false) -> void:
	enemy.flight = 0.0
	enemy.landing_load = [0.92,0.49,1.0][attack]
	combat.vfx.guardian_impact(attack,enemy.move_from,enemy.move_end,enemy.position,facing)
	world.play_sound(["pounce_hit","sweep_hit","stone_slam"][attack],enemy.position if attack < 2 else enemy.move_end)
	var touched := covers(enemy,floor_pos,Space.WALK_RADIUS)
	if world.mounted:
		touched = false
		for shape in Space.body(floor_pos,world.companion.rotation.y,world.active):
			touched = touched or covers(enemy,shape,shape.y)
	if attack == 0 and not controlled_drill:
		touched = immediate or hero_in_pounce(enemy.position-facing*0.32,enemy.position,floor_pos)
	if fox_committed and is_instance_valid(cornered_fox) and cornered_fox == world.companion:
		var hit_fox := fox_contact
		if attack == 0:
			hit_fox = hit_fox or fox_in_pounce(enemy.position-facing*0.32,enemy.position,cornered_fox)
		else:
			for shape in Space.body(cornered_fox.position,cornered_fox.rotation.y,cornered_fox.kind):
				hit_fox = hit_fox or covers(enemy,shape,shape.y)
		if hit_fox:
			playtest.emit("guardian_attack",{"phase":"result","attack_id":turn_index,"move":attack,"target":"fox","result":"disrupted"})
			lost_fox += 1
			fox_disrupted = 0.9
			lure = 0.0
			if cornered_fox.move_age >= 0.0:
				if not cornered_fox.autonomous_move:
					combat.ally_target = null
					combat.ally_wait = 0.0
				cornered_fox.move_age = -1.0
				cornered_fox.move_phase = 0.0
				cornered_fox.windup = 0.0
				cornered_fox.autonomous_move = false
			cornered_fox.flight = 0.0
			cornered_fox.landing_load = 1.0
			cornered_fox.contact_recoil = 0.91
			cornered_fox.hit = 0.9
			cornered_fox.hit_from = -1.0
		elif not touched and not began_on_hero and Space.flat(floor_pos-enemy.position).length() < 6.1:
			fox_openings += 1
			openings(enemy,1.65,true)
	if not touched or world.invuln > 0.0:
		playtest.emit("guardian_attack",{"phase":"result","attack_id":turn_index,"move":attack,"target":"player",
			"result":"out_of_coverage" if not touched else ("evade" if world.dodge_time > 0.0 else "invulnerable")})
		dodges[attack] += 1
		if not controlled_drill and not fox_committed and began_on_hero:
			if world.dodge_time > 0.0 and world.invuln > 0.0:
				true_evades += 1
			else:
				whiffs += 1
			if Space.flat(floor_pos-enemy.position).length() < 5.9:
				openings(enemy,[1.38,1.14,1.46][attack],false)
		return
	var close_guard: bool = is_instance_valid(world.companion) and Space.flat(world.companion.position-floor_pos).length() < 5.1
	if ward > 0.0 and world.active == 1 and (not autonomous_ward or close_guard):
		playtest.emit("guardian_attack",{"phase":"result","attack_id":turn_index,"move":attack,"target":"player","result":"warded","autonomous_ward":autonomous_ward})
		ward = 0.0
		if autonomous_ward:
			combat.brain.protects += 1
		autonomous_ward = false
		riposte = 3.25
		braces += 1
		enemy.recovery = maxf(enemy.recovery,0.85)
		world.player.impact_weight = 1.0
		world.player.impact_direction = clampf(world.player.global_basis.x.dot(facing),-0.8,0.8)
		if is_instance_valid(world.companion):
			world.companion.brace_pose = 1.0
		combat.vfx.wind_guard(floor_pos,true)
		world.contact_feedback(2,floor_pos+Vector3.UP*1.30,-facing)
		world.notify("踏风化劲 · 接一记杖反",2.35)
		return
	enemy.move_hit = true
	playtest.emit("guardian_attack",{"phase":"result","attack_id":turn_index,"move":attack,"target":"player","result":"hit"})
	var source := enemy.move_end if attack == 2 else enemy.move_from
	var away := (floor_pos-source).slide(Vector3.UP).normalized()
	var direction := away if away.length_squared() > 0.01 else facing
	if not controlled_drill:
		hits_on_hero += 1
		opening = 0.0
		hero_stun = [0.44,0.37,0.55][attack]
		world.player.impact_weight = 1.0
		world.player.impact_direction = clampf(world.player.global_basis.x.dot(direction),-0.85,0.85)
		combat.cancel_staff()
		world.take_hit([28.0,24.0,34.0][attack],direction,2,enemy.id,["pounce","sweep","quake"][attack],turn_index)
		world.knock = direction*float([9.1,7.15,10.4][attack])
	else:
		world.take_hit([23.0,19.0,29.0][attack],direction,2,enemy.id,["pounce","sweep","quake"][attack],turn_index)

func staff_damage(enemy: Beast, point: Vector3, direction: Vector3, marked: bool) -> Vector2:
	hero_pressure = minf(2.4,hero_pressure+1.15)
	var from_guardian: Vector3 = (world.player.position-enemy.position).slide(Vector3.UP).normalized()
	var flank: bool = (-enemy.global_basis.z).dot(from_guardian) < 0.18
	var punish := enemy.recovery > 0.0 or exposed > 0.0
	if marked and landed_vault and vault > 0.0 and world.active == 0:
		vault_contacts += 1
		vault = 0.0
		world.notify("跃鞍截击 · 余烬破势",2.15)
		add_posture(enemy,61.0)
		return Vector2(43.0,1.35)
	if riposte > 0.0 and world.active == 1:
		riposte = 0.0
		ripostes += 1
		world.notify("回风杖反 · 震开护势",2.15)
		add_posture(enemy,63.0)
		return Vector2(38.0,1.22)
	if not controlled_drill and opening > 0.0 and (enemy.move_age < 0.0 or enemy.move_impact):
		if opening_from_fox:
			lure_punishes += 1
		else:
			clean_punishes += 1
		opening = 0.0
		enemy.recovery = maxf(enemy.recovery,0.54)
		add_posture(enemy,57.0 if not opening_from_fox else 61.0)
		return Vector2(33.0,1.15)
	if flank or punish or marked:
		if flank:
			flanks += 1
		add_posture(enemy,42.0 if marked else (30.0 if flank else 24.0))
		var chip := 23.0 if controlled_drill or exposed > 0.0 else (17.0 if flank else 12.0)
		return Vector2(33.0 if marked else chip,0.93 if punish else 0.64)
	blocks += 1
	if not controlled_drill and not world.mounted:
		hero_stun = maxf(hero_stun,0.23)
		world.knock = -direction*2.85
	combat.vfx.weapon_hit(point,direction,false)
	world.notify("正面护势 · 绕侧或等落地",0.85)
	return Vector2(5.0,0.15)

func add_posture(enemy: Beast, amount: float) -> void:
	if exposed > 0.0:
		return
	posture += amount
	posture_grace = 0.0 if controlled_drill else 5.65
	if posture < 100.0:
		return
	posture = 0.0
	exposed = 2.35
	combo_chain = 0
	breaks += 1
	playtest.emit("guardian_break",{"attack_id":turn_index,"target":enemy.id,"exposed":exposed})
	enemy.move_age = -1.0
	enemy.move_phase = 0.0
	enemy.windup = 0.0
	enemy.flight = 0.0
	enemy.landing_load = 1.0
	enemy.recovery = exposed
	if not controlled_drill:
		var away: Vector3 = (enemy.position-world.player.position).slide(Vector3.UP).normalized()
		combat.move_beast(enemy,enemy.position+away*0.42,0.08)
	enemy.cooldown = exposed+0.35
	enemy.guard_style = -1
	combat.vfx.cancel_tell(enemy)
	combat.vfx.weapon_hit(enemy.position+Vector3.UP*1.45,Vector3.UP,true)
	world.play_sound("break_stone",enemy.position)
	world.notify("裂碑狰失衡 · 抢攻",1.8)

func arm_ward(at: Vector3, automatic := false) -> void:
	ward = 1.35 if automatic else 3.1
	autonomous_ward = automatic
	playtest.emit("ward",{"autonomous":automatic,"duration":ward})
	combat.vfx.wind_guard(at,false)
	world.notify("踏风护势 · 可化解一次守兽重击",2.1)

func hint(enemy: Beast) -> String:
	if riposte > 0.0:
		return "回风杖反 · 接近后按 J"
	if vault > 0.0:
		return "跃鞍截击 · R 下鞍后按 J"
	if exposed > 0.0:
		return "护势崩解 · 贴身追击"
	if enemy.windup > 0.0:
		return HINTS[attack]
	if enemy.recovery > 0.0:
		return "落地空当 · 贴身杖击"
	return "护势 %d%%   ·   绕侧进攻" % roundi(posture)
