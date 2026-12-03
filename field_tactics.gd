extends RefCounted

const Form = preload("res://forms.gd")
const Land = preload("res://landscape.gd")
const Space = preload("res://combat_space.gd")
const Beast = preload("res://beast.gd")
const WATCH := 1
const TRACK := 2
const DEFEND := 4
const SHELL := 8
const HINTS := [
	"烛尾狐夜里会追得更远。投石可截断伏身蓄势，扑击落地时可结契。",
	"听岚鹿引出的风线可以横向避开。让伙伴接住格挡后的空当，可恢复你的体力。",
	"裂碑狰能挡下正面石弹。等它收招再贴近，或借异兽技突破。",
	"驳直线冲锋，夜间追得更远。可以投石截断冲锋前的蓄势。",
	"旋龟缩身时甲壳护住正面。等旋甲结束，从侧面进攻。",
	"白泽的光束可横向脱离。建木天门守兽保有原来的破绽。"
]
var host: Node3D
var weapon := "staff"
var evidence: Dictionary = {}
var shot_time := 0.0
var release_time := 0.0
var guard_age := -1.0
var guard_holding := false
var opening := 0.0
var opening_id := -1
var shots: Array[Dictionary] = []
var iron_ammo := false
var fired := 0
var hits := 0
var deflections := 0
var followups := 0

func _init(world: Node3D) -> void:
	host = world

func pack() -> Dictionary:
	return {"weapon":weapon,"evidence":evidence}

func restore(data: Dictionary) -> void:
	weapon = "sling" if host.life.gear.has("sling") and (data.get("weapon","staff") == "sling" or not host.life.gear.has("staff")) else "staff"
	var notes = data.get("evidence",{})
	if notes is Dictionary:
		for species in range(6):
			var key := str(species)
			if notes.has(key):
				evidence[key] = clampi(int(notes[key]),0,15)

func sync() -> void:
	host.player.show_field_gear(host.life.gear.has("staff") and (weapon == "staff" or host.mounted),
		host.life.gear.has("sling") and weapon == "sling" and not host.mounted, host.life.gear.has("bracer"))

func swap() -> void:
	if busy():
		host.notify("站稳并下鞍后再换武器。")
		return
	var alternate := "staff" if weapon == "sling" else "sling"
	if not host.life.gear.has(alternate):
		host.notify("在 I 旅人行囊制作另一种武器。")
		return
	weapon = alternate
	stop_guard()
	sync()
	host.notify("已换用 "+weapon_name())

func select_new(key: String) -> void:
	if key == "sling" and not host.life.gear.has("staff"):
		weapon = "sling"
	sync()

func weapon_name() -> String:
	if weapon == "sling":
		return ("藤索 · 铁弹 %d" % host.frontier.sharp) if iron_ammo else ("藤索 · 石弹 %d" % int(host.life.inventory[1]))
	if host.life.gear.has("pike"):
		return "嵌铁行杖 · U 突刺"
	if host.life.gear.has("reinforced"):
		return "嵌石行杖"
	return "行木杖" if host.life.gear.has("staff") else "空手"

func busy() -> bool:
	return host.mounted or host.boarding() or host.dodge_time > 0.0 or host.combat.staff_age >= 0.0 or host.combat.guardian.hero_stun > 0.0 or host.hero_recovery > 0.0

func shot_bracing() -> bool:
	return release_time > 0.0

func stop_guard() -> void:
	guard_holding = false
	guard_age = -1.0

func start_guard() -> void:
	if not host.life.gear.has("bracer"):
		host.notify("在行囊制作藤木护臂，再按住 H 格挡。")
		return
	if busy() or host.life.energy < 9.0 or shot_time > 0.35:
		return
	guard_holding = true
	guard_age = 0.0

func receive(amount: float, push: Vector3, attacker: int, species: int, move: String) -> float:
	if not guard_holding or busy() or "ring" in move or "quake" in move or "stomp" in move or (move == "wild_art" and species in [2,4]):
		return amount
	var facing: Vector3 = -host.player.global_basis.z
	var incoming := -push.slide(Vector3.UP).normalized()
	if facing.dot(incoming) < 0.43:
		return amount
	var evidence_count := readiness(species)
	var precise: bool = guard_age <= [0.22,0.29,0.34][mini(2,evidence_count)]
	var cost := (9.0 if precise else 19.0)*(0.83 if host.life.gear.has("cloak") and host.life.weather() >= 2 else 1.0)
	if host.life.energy < cost:
		host.life.energy = maxf(0.0,float(host.life.energy)-6.0)
		stop_guard()
		host.notify("体力耗尽 · 格挡失守",1.45)
		return amount
	host.life.energy -= cost
	if precise and attacker >= 0 and attacker not in [8,21]:
		open_for(attacker,2.5)
		for enemy in host.beasts:
			if enemy.id == attacker:
				hold_recovery(enemy,0.96)
				break
		learn(species,DEFEND,"看准来势，接住 "+Beast.NAMES[species]+" 的攻击")
		host.notify("精确格挡 · J 追击或 F 让伙伴接招",1.85)
	else:
		host.notify("护臂挡下正面攻击",1.20)
	deflections += 1
	host.effect(host.player.position+Vector3.UP*1.05,Color("#dcb983"),0.35,0.32,false)
	host.play_sound("staff_rock",host.player.position)
	host.playtest.emit("field_guard",{"precise":precise,"attacker":attacker,"energy":host.life.energy})
	return amount*(0.05 if precise else 0.35)

func hold_recovery(enemy: Beast, duration: float) -> void:
	enemy.move_age = -1.0
	enemy.windup = 0.0
	enemy.move_phase = 0.0
	enemy.landing_load = maxf(enemy.landing_load,enemy.flight*0.70)
	enemy.flight = 0.0
	enemy.recovery = maxf(enemy.recovery,duration)
	enemy.cooldown = maxf(enemy.cooldown,1.12)
	host.combat.vfx.cancel_tell(enemy)

func has_opening(id: int) -> bool:
	return opening > 0.0 and opening_id == id

func open_for(id: int, duration: float) -> void:
	opening_id = id
	opening = duration

func known(species: int) -> bool:
	return int(evidence.get(str(species),0)) != 0

func readiness(species: int) -> int:
	var bits := int(evidence.get(str(species),0))
	var count := 0
	for flag in [WATCH,TRACK,DEFEND,SHELL]:
		if bits & flag:
			count += 1
	return count

func learn(species: int, flag: int, note: String) -> void:
	if species not in range(HINTS.size()):
		return
	var key := str(species)
	var previous := int(evidence.get(key,0))
	if previous & flag:
		return
	evidence[key] = previous | flag
	host.seen[species] = true
	host.life.record(note)
	host.playtest.emit("field_note",{"species":species,"evidence":flag})

func examine() -> void:
	if busy():
		host.notify("站稳后再观察。")
		return
	var seen := aimed_beast(view_distance(),0.52)
	if seen == null:
		host.notify("Z 观察 · 将镜头转向附近异兽。雾夜可点行灯。")
		return
	learn(seen.kind,WATCH,"观察 "+Beast.NAMES[seen.kind]+" 的行动")
	host.notify(Beast.NAMES[seen.kind]+" · 已记入山行观察",2.0)

func view_distance() -> float:
	var horizon := 23.0 if host.life.weather() != 1 else 15.0
	if host.life.night() > 0.52:
		horizon = minf(horizon,19.0 if host.life.daylight_lamp else 10.0)
	return horizon

func alert_range(species: int, base: float) -> float:
	if host.life.night() > 0.52 and species in [0,3]:
		return base*1.25
	if host.life.weather() >= 2 and species in [1,5]:
		return base*0.82
	return base

func aimed_beast(distance: float, cone: float) -> Beast:
	var look := Space.flat(-host.camera.global_basis.z).normalized()
	var start: Vector3 = Land.grounded(host.player.position)
	var best: Beast
	var score := -1.0
	for enemy in host.beasts:
		if enemy.owned or enemy.hp <= 0.0:
			continue
		var toward := Space.flat(enemy.position-start)
		var length := toward.length()
		if length > distance or length <= 0.1:
			continue
		var angle := look.dot(toward/length)
		var priority := angle-length*0.015
		if angle >= cone and priority > score and Space.lane_clear(start,enemy.position,0.03,host.spatial_obstacles):
			best = enemy
			score = priority
	return best

func range_limit() -> float:
	return (15.5 if host.life.gear.has("oilcloth") else 13.0) if host.life.weather() >= 2 else 18.0

func toggle_ammo() -> void:
	if weapon != "sling":
		host.notify("持藤索时按 Y 切换弹药。")
		return
	iron_ammo = not iron_ammo
	host.notify("铁弹 · 剩余 %d" % host.frontier.sharp if iron_ammo else "换回砾石")

func shoot() -> void:
	if busy() or shot_time > 0.0 or host.cinematic:
		return
	if iron_ammo and host.frontier.sharp <= 0:
		host.notify("铁弹耗尽 · Y 换回砾石。")
		return
	if not iron_ammo and host.life.inventory[1] <= 0:
		host.notify("石弹耗尽 · C 采集砾石。")
		return
	if host.life.energy < 6.0:
		host.notify("体力太低 · 先休息再投石。")
		return
	stop_guard()
	var origin: Vector3 = host.player.position+Vector3.UP*1.34
	var range_max := range_limit()
	var look: Vector3 = (-host.camera.global_basis.z).slide(Vector3.UP).normalized()
	var enemy := aimed_beast(minf(range_max+0.25,view_distance()),0.86)
	var destination := origin+look*range_max+Vector3.DOWN*0.48
	if enemy != null:
		destination = body_center(enemy)
		look = (destination-origin).slide(Vector3.UP).normalized()
	host.player.rotation.y = host.heading(look)
	origin += look*0.47
	var flight := maxf(0.10,origin.distance_to(destination)/24.0)
	var gravity := 14.0
	var velocity := (destination-origin)/flight+Vector3.UP*(gravity*flight*0.5)
	var stone := Form.oval(host,origin,Vector3.ONE*0.085,(Color("#a8c3ca") if iron_ammo else Color("#dbcba3")))
	shots.append({"at":origin,"velocity":velocity,"gravity":gravity,"remain":range_max/24.0+0.12,"node":stone,"iron":iron_ammo})
	shot_time = 0.53 if host.life.weather() >= 2 else 0.43
	release_time = 0.15
	if iron_ammo:
		host.frontier.sharp -= 1
	else:
		host.life.inventory[1] -= 1
	host.life.energy -= 5.0
	fired += 1
	host.player.sling_weight = 1.0
	host.play_sound("grip",origin)
	host.effect(origin,Color("#ceb584"),0.24,0.24,false)
	host.playtest.emit("field_shot",{"result":"released","range":range_max,"target":enemy.id if enemy != null else -1})

func body_center(beast: Beast) -> Vector3:
	return beast.position+Vector3.UP*[0.68,1.11,0.97,0.86,0.70,1.09][beast.kind]

func tick(delta: float) -> void:
	shot_time = maxf(0.0,shot_time-delta)
	release_time = maxf(0.0,release_time-delta)
	opening = maxf(0.0,opening-delta)
	if guard_holding:
		if busy() or host.life.energy <= 1.0:
			stop_guard()
		else:
			guard_age += delta
			host.life.energy = maxf(0.0,float(host.life.energy)-delta*(1.55 if host.life.satiety >= 25 else 2.9))
	host.player.guard_weight = move_toward(host.player.guard_weight,1.0 if guard_holding else 0.0,delta*9.0)
	host.player.sling_weight = move_toward(host.player.sling_weight,0.0,delta*3.2)
	for index in range(shots.size()-1,-1,-1):
		var shot: Dictionary = shots[index]
		var start: Vector3 = shot.at
		var velocity: Vector3 = shot.velocity
		var point := start+velocity*delta
		shot.velocity = velocity+Vector3.DOWN*float(shot.gravity)*delta
		shot.remain -= delta
		if point.y < Land.elevation(point.x,point.z)+0.09 or not Space.lane_clear(start,point,0.02,host.spatial_obstacles):
			finish_shot(index,point)
			continue
		var victim := shot_contact(start,point)
		if victim != null:
			impact(victim,velocity.normalized(),point,bool(shot.get("iron",false)))
			finish_shot(index,point)
		elif shot.remain <= 0.0:
			finish_shot(index,point)
		else:
			shot.at = point
			shot.node.position = point

func shot_contact(start: Vector3, finish: Vector3) -> Beast:
	for candidate in host.beasts:
		if candidate.owned or candidate.hp <= 0.0:
			continue
		var center := body_center(candidate)
		var point := Geometry3D.get_closest_point_to_segment(center,start,finish)
		var radius: float = Space.BODY_RADIUS[candidate.kind]+0.18
		if center.distance_squared_to(point) < radius*radius:
			return candidate
	return null

func impact(enemy: Beast, direction: Vector3, at: Vector3, iron := false) -> void:
	var power := 12.0
	var interrupted := false
	hits += 1
	if enemy.id in [8,21]:
		power = 3.0
		host.notify("守兽架势坚实 · 用原有反击或伙伴技破势",1.45)
	elif enemy.kind in [2,4] and enemy.recovery <= 0.0 and (-enemy.global_basis.z).dot(-direction) > 0.34:
		power = 10.0 if iron else 3.0
		learn(enemy.kind,SHELL,"投石试出 "+Beast.NAMES[enemy.kind]+" 的正面护甲")
		host.notify("铁弹穿入护甲薄处" if iron else "正面护甲挡开石弹 · 绕侧或等收招",1.45)
	elif enemy.windup > 0.0 and known(enemy.kind) and enemy.kind not in [2,4]:
		hold_recovery(enemy,0.46)
		interrupted = true
		host.notify("循观察手记 · 石弹截断蓄势",1.55)
	elif enemy.recovery > 0.0:
		power += 4.0
	if enemy.ember_mark > 0.0 and enemy.id not in [8,21]:
		power += 8.0
		enemy.ember_mark = 0.0
		host.combat.vfx.update_mark(enemy,0.0)
		host.notify("烛尾狐余烬 · 石弹引燃",1.45)
	host.play_sound("staff_rock",at)
	host.damage(enemy,power,direction,0.24,"sling")
	if interrupted and is_instance_valid(enemy) and enemy.hp > 0.0:
		open_for(enemy.id,2.1)
	host.playtest.emit("field_shot",{"result":"hit","target":enemy.id,"damage":power,"interrupted":interrupted})

func finish_shot(index: int, at: Vector3) -> void:
	shots[index].node.queue_free()
	shots.remove_at(index)
	host.effect(at,Color("#dec8a1"),0.25,0.26,false)

func followup(enemy: Beast, amount: float, source: String) -> float:
	if opening <= 0.0 or enemy.id != opening_id or enemy.id in [8,21] or source not in ["staff","sling","pike","partner_command"]:
		return amount
	opening = 0.0
	followups += 1
	if source == "partner_command":
		host.life.energy = minf(100.0,float(host.life.energy)+16.0)
		if host.active == 0:
			enemy.ember_mark = maxf(enemy.ember_mark,3.7)
		host.notify("伙伴接住空当 · 体力恢复",1.55)
		host.life.record("与 "+Beast.NAMES[host.active]+" 完成协同追击")
	else:
		host.notify("抓住空当 · "+("石弹追击" if source == "sling" else ("嵌铁枪追击" if source == "pike" else "行杖反击")),1.40)
	host.playtest.emit("field_followup",{"source":source,"target":enemy.id})
	return amount+(10.0 if source == "staff" else 7.0)

func reset_transient() -> void:
	iron_ammo = false
	stop_guard()
	opening = 0.0
	shot_time = 0.0
	release_time = 0.0
	for shot in shots:
		shot.node.queue_free()
	shots.clear()
