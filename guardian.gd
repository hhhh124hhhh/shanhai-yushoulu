extends Node

const Land = preload("res://landscape.gd")
const Space = preload("res://combat_space.gd")
const Beast = preload("res://beast.gd")
const CUE := [0.71, 0.87, 1.32]
const END := [1.15, 1.28, 1.77]
const RECOVERY := [0.85, 1.04, 1.32]
const RANGE := [6.1, 4.45, 7.7]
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

func _init(host: Node3D, controller: RefCounted) -> void:
	world = host
	combat = controller

func tick(delta: float) -> void:
	exposed = maxf(0.0,exposed-delta)
	ward = maxf(0.0,ward-delta)
	riposte = maxf(0.0,riposte-delta)
	vault = maxf(0.0,vault-delta)
	if exposed <= 0.0:
		posture = maxf(0.0,posture-delta*4.0)

func update(enemy: Beast, floor_pos: Vector3, delta: float) -> void:
	if enemy.move_age >= 0.0:
		advance(enemy,floor_pos,delta)
		return
	if enemy.recovery > 0.0 or exposed > 0.0:
		enemy.moving = 0.0
		enemy.guard_pose = 0.4 if exposed > 0.0 else 0.0
		return
	enemy.guard_pose = 0.0
	var difference := (floor_pos-enemy.position).slide(Vector3.UP)
	var gap: float = combat.player_gap(enemy.position,floor_pos,difference.length())
	if gap > 14.0:
		enemy.moving = 0.0
		return
	combat.turn(enemy,world.heading(difference),delta)
	var pattern: Array = [0,1,2,1,0,2] if enemy.hp > Beast.HEALTH[2]*0.5 else [1,0,2,0,1,2]
	var next: int = pattern[turn_index%pattern.size()]
	var direction := difference.normalized()
	var ready := gap <= float(RANGE[next]) and enemy.cooldown <= 0.0
	var facing_player := (-enemy.global_basis.z).dot(direction) > 0.48
	if ready and facing_player:
		begin(enemy,floor_pos,next)
	elif ready and gap < 5.0:
		# If the head proxy cannot rotate beside another body, first give the turn room.
		var turn_side := signf(angle_difference(enemy.rotation.y,world.heading(difference)))
		var sideways := direction.cross(Vector3.UP)*turn_side
		var before := enemy.position
		combat.move_beast(enemy,before+(-direction+sideways*0.42)*2.2*delta,delta)
		if enemy.moving < 0.45:
			combat.move_beast(enemy,before-sideways*2.0*delta,delta)
	elif gap > (float(RANGE[next])*0.82 if enemy.cooldown <= 0.0 else 3.5):
		combat.move_beast(enemy,enemy.position+difference.normalized()*3.2*delta,delta)
	else:
		enemy.moving = 0.0

func begin(enemy: Beast, floor_pos: Vector3, next: int) -> void:
	attack = next
	turn_index += 1
	tells[attack] += 1
	facing = -enemy.global_basis.z.normalized()
	enemy.move_age = 0.0
	enemy.move_impact = false
	enemy.move_hit = false
	enemy.move_from = enemy.position
	var reach := clampf(Space.flat(floor_pos-enemy.position).length(),1.4,5.25)
	enemy.move_end = Land.grounded(enemy.position+facing*(5.1 if attack == 0 else reach))
	enemy.windup = CUE[attack]
	enemy.guard_style = attack
	combat.vfx.guardian_tell(attack,enemy.move_from,enemy.move_end,facing,enemy.windup,enemy)
	world.play_sound(["pounce_draw","sweep_draw","stone_draw"][attack],enemy.position)

func advance(enemy: Beast, floor_pos: Vector3, delta: float) -> void:
	var impact: float = CUE[attack]
	var finish: float = END[attack]
	enemy.move_age += delta
	var age := enemy.move_age
	enemy.windup = maxf(0.0,impact-age)
	enemy.move_phase = smoothstep(0.0,impact*0.81,age) if age < impact else -1.0+smoothstep(impact,finish,age)
	enemy.guard_pose = 0.0
	enemy.moving = 0.0
	if attack == 0 and age > impact-0.21 and not enemy.move_impact:
		var progress := smoothstep(impact-0.21,impact,age)
		combat.move_beast(enemy,enemy.move_from.lerp(enemy.move_end,progress),delta)
	if not enemy.move_impact and age >= impact:
		enemy.move_impact = true
		resolve(enemy,floor_pos)
	if age >= finish:
		enemy.move_age = -1.0
		enemy.move_phase = 0.0
		enemy.recovery = RECOVERY[attack]
		enemy.cooldown = enemy.recovery+0.52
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

func resolve(enemy: Beast, floor_pos: Vector3) -> void:
	combat.vfx.guardian_impact(attack,enemy.move_from,enemy.move_end,enemy.position,facing)
	world.play_sound(["pounce_hit","sweep_hit","stone_slam"][attack],enemy.position if attack < 2 else enemy.move_end)
	var touched := covers(enemy,floor_pos,Space.WALK_RADIUS)
	if world.mounted:
		touched = false
		for shape in Space.body(floor_pos,world.companion.rotation.y,world.active):
			touched = touched or covers(enemy,shape,shape.y)
	if not touched or world.invuln > 0.0:
		dodges[attack] += 1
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
	world.take_hit([23.0,19.0,29.0][attack],away if away.length_squared() > 0.01 else facing,2)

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
	if flank or punish or marked:
		if flank:
			flanks += 1
		add_posture(enemy,42.0 if marked else (30.0 if flank else 24.0))
		return Vector2(33.0 if marked else 23.0,0.93 if punish else 0.64)
	combat.vfx.weapon_hit(point,direction,false)
	world.notify("正面护势 · 绕侧或等落地",0.85)
	return Vector2(5.0,0.15)

func add_posture(enemy: Beast, amount: float) -> void:
	if exposed > 0.0:
		return
	posture += amount
	if posture < 100.0:
		return
	posture = 0.0
	exposed = 2.35
	breaks += 1
	enemy.move_age = -1.0
	enemy.move_phase = 0.0
	enemy.windup = 0.0
	enemy.recovery = exposed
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
