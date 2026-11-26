extends Node

const Land = preload("res://landscape.gd")
const Space = preload("res://combat_space.gd")
const Beast = preload("res://beast.gd")
const CUE := [0.71, 0.87, 1.32]
const END := [1.15, 1.28, 1.77]
const RECOVERY := [0.85, 1.04, 1.32]
const RANGE := [6.1, 4.45, 7.7]
const DUEL_CUE := [0.66,0.75,1.14]
const DUEL_END := [1.04,1.10,1.52]
const DUEL_RECOVERY := [0.58,0.46,0.64]
const DUEL_RANGE := [6.75,4.45,7.85]
const HALF_ARC := 1.08
const SWEEP_REACH := 3.85
const QUAKE_RADIUS := 2.33
const HINTS := ["伏身直扑 · 向两侧闪", "甩首横扫 · 退开或绕背", "蓄力碎地 · 离开落点 / 玄岩崩打断"]

var world: Node3D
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

func nearby() -> bool:
	return not controlled_drill and is_instance_valid(guardian_body) and guardian_body.hp > 0 and Space.flat(world.player.position-guardian_body.position).length() < 12.5

func reset_transient() -> void:
	opening = 0.0
	hero_stun = 0.0
	lure = 0.0
	fox_aim = null
	cornered_fox = null
	fox_disrupted = 0.0

func fox_pressure(enemy: Beast, partner: Beast) -> void:
	if controlled_drill or world.mounted or Space.flat(world.player.position-partner.position).length() < 2.4:
		return
	if enemy.move_age >= 0.0 and not enemy.move_impact:
		return
	lure = 2.65
	fox_aim = partner
	enemy.cooldown = minf(enemy.cooldown,maxf(enemy.recovery+0.07,0.26))

func openings(foe: Beast, elapsed: float, because_fox: bool) -> void:
	opening = elapsed
	opening_from_fox = because_fox
	foe.recovery = maxf(foe.recovery,0.22)

func _init(host: Node3D, controller: RefCounted) -> void:
	world = host
	combat = controller

func tick(delta: float) -> void:
	exposed = maxf(0.0,exposed-delta)
	ward = maxf(0.0,ward-delta)
	riposte = maxf(0.0,riposte-delta)
	vault = maxf(0.0,vault-delta)
	opening = maxf(0.0,opening-delta)
	hero_stun = maxf(0.0,hero_stun-delta)
	lure = maxf(0.0,lure-delta)
	fox_disrupted = maxf(0.0,fox_disrupted-delta)
	posture_grace = maxf(0.0,posture_grace-delta)
	if exposed <= 0.0 and posture_grace <= 0.0:
		posture = maxf(0.0,posture-delta*(4.0 if controlled_drill else 8.5))

func update(enemy: Beast, floor_pos: Vector3, delta: float) -> void:
	guardian_body = enemy
	if enemy.move_age >= 0.0:
		advance(enemy,floor_pos,delta)
		return
	if enemy.recovery > 0.0 or exposed > 0.0:
		enemy.moving = 0.0
		enemy.guard_pose = 0.4 if exposed > 0.0 else 0.0
		return
	enemy.guard_pose = 0.0
	var focus := floor_pos
	var tracking_fox: bool = lure > 0.0 and is_instance_valid(fox_aim) and fox_aim == world.companion
	if tracking_fox:
		focus = fox_aim.position
	var difference := (focus-enemy.position).slide(Vector3.UP)
	var gap: float = difference.length() if tracking_fox else combat.player_gap(enemy.position,floor_pos,difference.length())
	if gap > 14.0:
		enemy.moving = 0.0
		return
	combat.turn(enemy,world.heading(difference),delta)
	var pattern: Array = [0,1,2,1,0,2] if enemy.hp > Beast.HEALTH[2]*0.5 else [1,0,2,0,1,2]
	var next: int = pattern[turn_index%pattern.size()] if controlled_drill else choose_attack(gap,tracking_fox)
	var reach_range: float = RANGE[next] if controlled_drill else DUEL_RANGE[next]
	var direction := difference.normalized()
	var ready := gap <= reach_range and enemy.cooldown <= 0.0
	var facing_player := (-enemy.global_basis.z).dot(direction) > 0.48
	if ready and facing_player:
		begin(enemy,focus,next,tracking_fox)
	elif ready and gap < 5.0:
		# If the head proxy cannot rotate beside another body, first give the turn room.
		var turn_side := signf(angle_difference(enemy.rotation.y,world.heading(difference)))
		var sideways := direction.cross(Vector3.UP)*turn_side
		var before := enemy.position
		combat.move_beast(enemy,before+(-direction+sideways*0.42)*2.2*delta,delta)
		if enemy.moving < 0.45:
			combat.move_beast(enemy,before-sideways*2.0*delta,delta)
	elif gap > (reach_range*0.82 if enemy.cooldown <= 0.0 else 3.5):
		var gait := 3.2 if controlled_drill else (4.6 if enemy.hp <= 82.0 else 3.85)
		combat.move_beast(enemy,enemy.position+direction*gait*delta,delta)
	else:
		enemy.moving = 0.0

func choose_attack(gap: float, hunting_fox: bool) -> int:
	if hunting_fox:
		return 1 if gap < 4.38 else 0
	if gap < 3.90:
		return 2 if last_attack == 1 and repetition >= 1 else 1
	if gap > 6.14 or last_attack == 0:
		return 2
	return 0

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
	var reach := clampf(Space.flat(floor_pos-enemy.position).length(),1.4,5.25)
	enemy.move_end = Land.grounded(enemy.position+facing*(5.1 if attack == 0 else reach))
	enemy.windup = CUE[attack] if controlled_drill else DUEL_CUE[attack]
	enemy.guard_style = attack
	var hero_floor := Land.grounded(world.player.position)
	began_on_hero = covers(enemy,hero_floor,Space.WALK_RADIUS,true)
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
		var progress := smoothstep(impact-0.21,impact,age)
		var before := enemy.position
		combat.move_beast(enemy,enemy.move_from.lerp(enemy.move_end,progress),delta)
		lunge_travel = Space.flat(enemy.position-enemy.move_from).length()
		if not controlled_drill and lunge_travel > 0.14 and hero_in_pounce(before,enemy.position,floor_pos) and world.invuln <= 0.0:
			enemy.move_impact = true
			enemy.windup = 0.0
			enemy.move_phase = -1.0
			combat.vfx.cancel_tell(enemy)
			resolve(enemy,floor_pos,true)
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
			if opening > 0.0:
				rest = maxf(rest,opening*0.72)
			enemy.recovery = maxf(enemy.recovery,rest)
			enemy.cooldown = enemy.recovery+(0.31 if enemy.hp > 82.0 else 0.14)
		enemy.guard_style = -1

func covers(enemy: Beast, point: Vector3, radius: float, forecast := false) -> bool:
	var at := Space.flat(point-enemy.move_from)
	match attack:
		0:
			var tip := enemy.move_end if forecast else enemy.position
			return Space.lane_contact(point,enemy.move_from+facing*0.65,tip+facing*2.25,0.93,radius)
		1:
			return at.length() <= SWEEP_REACH+radius and (at.length() < 1.0 or Space.flat(facing).dot(at.normalized()) >= cos(HALF_ARC+asin(clampf(radius/at.length(),0.0,0.9))))
	return Space.flat(point-enemy.move_end).length() <= QUAKE_RADIUS+radius

func hero_in_pounce(from: Vector3, to: Vector3, floor_pos: Vector3) -> bool:
	var start := from+facing*0.72
	var tip := to+facing*2.27
	if world.mounted:
		for shape in Space.body(floor_pos,world.companion.rotation.y,world.active):
			if Space.lane_contact(shape,start,tip,0.91,shape.y):
				return true
		return false
	return Space.lane_contact(floor_pos,start,tip,0.91,Space.WALK_RADIUS)

func resolve(enemy: Beast, floor_pos: Vector3, immediate := false) -> void:
	combat.vfx.guardian_impact(attack,enemy.move_from,enemy.move_end,enemy.position,facing)
	world.play_sound(["pounce_hit","sweep_hit","stone_slam"][attack],enemy.position if attack < 2 else enemy.move_end)
	var touched := covers(enemy,floor_pos,Space.WALK_RADIUS)
	if world.mounted:
		touched = false
		for shape in Space.body(floor_pos,world.companion.rotation.y,world.active):
			touched = touched or covers(enemy,shape,shape.y)
	if attack == 0 and not controlled_drill:
		touched = immediate or hero_in_pounce(enemy.position-facing*0.32,enemy.position,floor_pos)
	if fox_committed and is_instance_valid(cornered_fox):
		var hit_fox := false
		for shape in Space.body(cornered_fox.position,cornered_fox.rotation.y,cornered_fox.kind):
			hit_fox = hit_fox or covers(enemy,shape,shape.y)
		if hit_fox:
			lost_fox += 1
			fox_disrupted = 0.9
			if cornered_fox.move_age >= 0.0:
				if not cornered_fox.autonomous_move:
					combat.ally_target = null
					combat.ally_wait = 0.0
				cornered_fox.move_age = -1.0
				cornered_fox.move_phase = 0.0
				cornered_fox.windup = 0.0
				cornered_fox.autonomous_move = false
			cornered_fox.contact_recoil = 0.91
			cornered_fox.hit = 0.9
			cornered_fox.hit_from = -1.0
		elif not touched and Space.flat(floor_pos-enemy.position).length() < 6.1:
			openings(enemy,1.65,true)
	if not touched or world.invuln > 0.0:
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
		world.take_hit([28.0,24.0,34.0][attack],direction,2)
		world.knock = direction*float([9.1,7.15,10.4][attack])
	else:
		world.take_hit([23.0,19.0,29.0][attack],direction,2)

func staff_damage(enemy: Beast, point: Vector3, direction: Vector3, marked: bool) -> Vector2:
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
	breaks += 1
	enemy.move_age = -1.0
	enemy.move_phase = 0.0
	enemy.windup = 0.0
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
