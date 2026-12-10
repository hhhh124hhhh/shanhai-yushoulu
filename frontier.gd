extends RefCounted

const Land = preload("res://landscape.gd")
const Form = preload("res://forms.gd")
const Space = preload("res://combat_space.gd")
const Beast = preload("res://beast.gd")
const ORE_SITES := [Vector3(5.5,0,11.5),Vector3(-20,0,-43),Vector3(21,0,-50),Vector3(-8,0,-87),Vector3(28,0,-137),Vector3(-19,0,-175)]
const ROLES := [
	"烛尾狐 · 看炉，雨雪也能开炉，并缩短炼铁时间",
	"听岚鹿 · 识药，采得更多野草，骑乘远行更省力",
	"裂碑狰 · 裂石，徒手也能开矿并提高矿石产量",
	"丹鬃驳 · 烘料，制炭少用一份枝木，缩短制炭时间",
	"鉴渊旋龟 · 守夜，小憩和睡眠时额外恢复伤势",
	"建木白泽 · 辨脉，走近矿脉时记入手记，并降低精炼所需矿石"
]

var host: Node3D
var workshop: Array = []
var ores := 0
var charcoal := 0
var iron := 0
var sharp := 0
var cache := [0,0,0,0]
var dug: Dictionary = {}
var surveyed: Dictionary = {}
var job := ""
var ready_at := 0.0
var batch_started := 0.0
var ore_nodes: Array[Node3D] = []
var station: Node3D
var roof: Node3D
var roofed := false
var strike_time := 0.0
var strike_cd := 0.0
var strike_direction := Vector3.ZERO
var casts: Dictionary = {}
var missiles: Array[Dictionary] = []
var thrusts := 0
var wild_shots := 0
var refresh := 0.0

func _init(world: Node3D) -> void:
	host = world

func pack() -> Dictionary:
	return {"workshop":workshop,"ore":ores,"charcoal":charcoal,"iron":iron,"sharp":sharp,
		"cache":cache,"roofed":roofed,"dug":dug,"surveyed":surveyed,"job":job,"ready":ready_at,"started":batch_started}

func restore(data: Dictionary) -> void:
	workshop = data.get("workshop",[])
	ores = maxi(0,int(data.get("ore",0)))
	charcoal = maxi(0,int(data.get("charcoal",0)))
	iron = maxi(0,int(data.get("iron",0)))
	sharp = maxi(0,int(data.get("sharp",0)))
	cache = data.get("cache",[0,0,0,0])
	roofed = bool(data.get("roofed",false))
	dug = data.get("dug",{})
	surveyed = data.get("surveyed",{})
	job = str(data.get("job",""))
	ready_at = float(data.get("ready",0.0))
	batch_started = float(data.get("started",ready_at-65.0))
	reset_combat()
	update_markers()

func build() -> void:
	for at in ORE_SITES:
		var node := Node3D.new()
		host.add_child(node)
		node.position = Land.grounded(at)
		Form.oval(node,Vector3(0,0.22,0),Vector3(0.50,0.27,0.40),Color("#616368"))
		Form.oval(node,Vector3(0.27,0.29,0.04),Vector3(0.23,0.13,0.17),Color("#ac6749"))
		Form.oval(node,Vector3(-0.18,0.36,0.07),Vector3(0.24,0.15,0.14),Color("#9f755d"))
		ore_nodes.append(node)
	station = Node3D.new()
	host.add_child(station)
	Form.oval(station,Vector3(0,0.19,0),Vector3(0.51,0.26,0.49),Color("#554e45"))
	Form.oval(station,Vector3(0,0.43,0),Vector3(0.35,0.19,0.34),Color("#696056"))
	Form.oval(station,Vector3(0,0.55,0),Vector3(0.23,0.05,0.21),Color("#b66c3c"))
	Form.beam(station,Vector3(0.55,0.19,-0.27),Vector3(1.27,0.19,-0.27),0.20,0.16,Color("#806244"))
	roof = Node3D.new()
	station.add_child(roof)
	for side in [-1.0,1.0]:
		Form.beam(roof,Vector3(side*0.58,0,0.17),Vector3(side*0.58,1.32,0.17),0.044,0.044,Color("#865b39"))
		Form.beam(roof,Vector3(side*0.70,1.28,0),Vector3(side*0.12,1.58,0),0.24,0.24,Color("#664739"))
	update_markers()

func anchored() -> Vector3:
	return Land.ground(float(workshop[0]),float(workshop[1])) if workshop.size() == 2 else Vector3.INF

func at_workshop() -> bool:
	return host.player.position.distance_to(anchored()) <= 4.0

func support() -> int:
	if host.mounted or not is_instance_valid(host.companion):
		return -1
	return host.active if host.companion.position.distance_to(host.player.position) <= 7.5 else -1

func ore_site(distance := 2.8, available_only := true) -> int:
	var site := -1
	for i in range(ore_nodes.size()):
		var gap: float = host.player.position.distance_to(ore_nodes[i].position)
		if gap < distance and (not available_only or host.life.day() >= int(dug.get(str(i),0))):
			site = i
			distance = gap
	return site

func update_markers() -> void:
	for i in range(ore_nodes.size()):
		ore_nodes[i].visible = host.life.day() >= int(dug.get(str(i),0))
	if station != null:
		station.visible = workshop.size() == 2
		if station.visible:
			station.position = anchored()
		roof.visible = roofed

func mine() -> String:
	var site := ore_site()
	if site < 0:
		return ""
	if host.life.blocked(host):
		return "离开战斗并下鞍后可开矿。"
	var ally := support()
	if not host.life.gear.has("pick") and ally != 2:
		return "发现露天铁脉 · 在工坊页制石镐，或让狰随行裂石。"
	var energy_cost := 5 if ally == 2 else 12
	if host.life.energy < energy_cost:
		return "开矿需要 %d 体力。" % energy_cost
	var amount := 4 if ally == 2 or site >= 4 else 3
	ores += amount
	dug[str(site)] = host.life.day()+(3 if host.life.season() == 3 and site < 4 else 2)
	host.life.energy -= energy_cost
	host.life.minute += 18
	update_markers()
	return record("开采铁矿 ×%d%s" % [amount," · 狰裂石" if ally == 2 else ""])

func record(message: String) -> String:
	host.life.record(message)
	return message

func batch_progress() -> float:
	if job.is_empty():
		return 0.0
	return clampf((host.life.minute-batch_started)/maxf(1.0,ready_at-batch_started),0.0,1.0)

func status() -> String:
	var location := "尚未建炉"
	if workshop.size() == 2:
		location = "在炉边" if at_workshop() else "炉址 %d, %d" % [roundi(workshop[0]),roundi(workshop[1])]
	var batch := "炉闲置"
	if job != "":
		var name := "木炭" if job == "char" else "熟铁"
		batch = name+(" · 可以出炉" if ready_at <= host.life.minute else " · 约 %d 刻后出炉" % ceili((ready_at-host.life.minute)/15.0))
	return "%s · %s\n铁矿 %d　木炭 %d　熟铁 %d　铁弹 %d" % [location+(" · 有遮雨棚" if roofed else ""),batch,ores,charcoal,iron,sharp]

func action(key: String) -> String:
	var life = host.life
	if life.blocked(host):
		return "离开战斗并下鞍后再操作。"
	match key:
		"pick":
			if life.gear.has("pick"):
				return "已有石镐。"
			if not spend(2,2):
				return "石镐需要枝木 2、砾石 2。"
			life.gear.pick = true
			return record("绑制石镐 · 可以开矿")
		"build":
			if not job.is_empty() or cache != [0,0,0,0]:
				return "迁炉前先出炉并取空储箱。"
			if at_workshop():
				return "已在炉边。"
			if not life.shelter(host):
				return "先扎营，或到已点亮的驿火旁。"
			if not spend(2,2):
				return "砌炉需要枝木 2、砾石 2。"
			var at: Vector3 = host.player.position+host.player.global_basis.x*1.25
			workshop = [at.x,at.z]
			update_markers()
			return record("砌成营地土炉与储箱")
	if not at_workshop():
		return "回到土炉旁操作。"
	match key:
		"char","iron":
			return start_batch(key)
		"collect":
			if job.is_empty() or ready_at > life.minute:
				return "炉内没有完成的材料。"
			var product := job
			job = ""
			if product == "char":
				charcoal += 2
				return record("出炉 · 木炭 ×2")
			iron += 2
			return record("出炉 · 熟铁 ×2")
		"pike":
			if life.gear.has("pike"):
				return "已有嵌铁枪头。"
			if iron < 2 or not life.gear.has("staff"):
				return "需要熟铁 2 与行木杖。"
			iron -= 2
			life.gear.pike = true
			return record("嵌铁枪头 · 持杖按 U 架枪突刺")
		"roof":
			if roofed:
				return "炉棚已搭好。"
			if host.life.discoveries.size() < 4:
				return "走过四处地域后可搭炉棚。"
			if iron < 1 or not spend(3,0):
				return "炉棚需要熟铁 1、枝木 3。"
			iron -= 1
			roofed = true
			update_markers()
			return record("搭起炉棚 · 雨雪也能炼铁")
		"sharp":
			if iron < 1 or not life.gear.has("sling"):
				return "需要熟铁 1 与藤索。"
			iron -= 1
			sharp += 4
			return record("敲制铁弹 ×4 · 持藤索按 Y 切换弹药")
	var parts := key.split("_")
	if parts.size() != 2 or not parts[1].is_valid_int():
		return ""
	var index := int(parts[1])
	if index < 0 or index >= cache.size():
		return ""
	if parts[0] == "put":
		var amount := mini(4,life.inventory[index])
		life.inventory[index] -= amount
		cache[index] += amount
		return "存入 %s ×%d" % [life.MATERIALS[index],amount]
	if parts[0] == "take":
		var amount := mini(4,cache[index])
		cache[index] -= amount
		life.inventory[index] += amount
		return "取出 %s ×%d" % [life.MATERIALS[index],amount]
	return ""

func spend(wood: int, stone: int) -> bool:
	var inventory: Array = host.life.inventory
	if inventory[0] < wood or inventory[1] < stone:
		return false
	inventory[0] -= wood
	inventory[1] -= stone
	return true

func start_batch(type: String) -> String:
	if not job.is_empty():
		return "先等这一炉完成并取出产物。"
	var ally := support()
	var wet: bool = host.life.weather() >= 2 and not roofed
	var duration := 13.2
	if type == "char":
		if not spend(1 if ally == 3 else 2,0):
			return "制炭需要枝木 2（丹鬃驳随行时 1）。"
		duration = 7.7 if ally == 3 else 13.2
	else:
		if wet and ally != 0:
			return "雨雪浸炉 · 等天晴，或让烛尾狐帮忙看炉。"
		var cost := 2 if ally == 5 else 3
		if ores < cost or charcoal < 1:
			return "炼铁需要铁矿 3 和木炭 1（白泽随行时铁矿 2）。"
		ores -= cost
		charcoal -= 1
		duration = 9.9 if ally == 0 else 19.8
	job = type
	batch_started = host.life.minute
	ready_at = batch_started+duration+(4.4 if wet and type == "char" else 0.0)
	host.play_sound("hit_stone",anchored())
	return record("封炉制炭" if type == "char" else ("烛尾狐看炉 · 开始炼铁" if ally == 0 else "起炉炼铁"))

func begin_thrust() -> void:
	if not host.life.gear.has("pike") or host.tactics.weapon != "staff":
		host.notify("工坊制成嵌铁枪头后，持行杖按 U 架枪。")
		return
	if strike_cd > 0.0 or host.tactics.busy() or host.dodge_time > 0.0 or host.combat.staff_age >= 0.0:
		return
	var riposte: bool = host.life.gear.has("pike_collar") and is_instance_valid(host.target) and host.tactics.has_opening(host.target.id)
	var cost := 9.0 if riposte else 14.0
	if host.life.energy < cost:
		host.notify("架枪需要 %d 体力。" % int(cost))
		return
	host.life.energy -= cost
	host.tactics.stop_guard()
	strike_direction = (-host.camera.global_basis.z).slide(Vector3.UP).normalized()
	host.player.rotation.y = host.heading(strike_direction)
	strike_time = 0.23 if riposte else 0.38
	strike_cd = 0.84 if riposte else 1.12
	if riposte:
		host.playtest.emit("pike_riposte",{"target":host.target.id,"energy_cost":cost})
	host.effect(host.player.position+strike_direction*0.7+Vector3.UP,Color("#dbc198"),0.28,0.28,false)

func resolve_thrust() -> void:
	var from: Vector3 = host.player.position
	var best: Beast
	var reach := 4.8
	for enemy in host.beasts:
		var offset: Vector3 = (enemy.position-from).slide(Vector3.UP)
		var distance := offset.length()
		if not enemy.owned and enemy.hp > 0 and distance < reach and strike_direction.dot(offset.normalized()) >= 0.93 and Space.lane_clear(from,enemy.position,0.06,host.spatial_obstacles):
			best = enemy
			reach = distance
	host.projectile(from+Vector3.UP*1.13,from+Vector3.UP*1.13+strike_direction*(reach+0.3),Color("#dfbb8b"),0.10)
	if best == null:
		return
	thrusts += 1
	var open: bool = best.recovery > 0.0 or host.tactics.has_opening(best.id)
	var strength := Vector2(23.0 if open else 14.0,0.54)
	if best.id == 8:
		strength = host.combat.guardian.staff_damage(best,best.position,strike_direction,best.ember_mark > 0.0)
		best.ember_mark = 0.0
		host.combat.vfx.update_mark(best,0.0)
		host.contact_feedback(4 if strength.y < 0.2 else 0,best.position,strike_direction)
	elif best.id == 21 and not open:
		strength = Vector2(6.0,0.24)
	host.damage(best,strength.x,strike_direction,strength.y,"pike")
	host.play_sound("hit_stone",best.position)

func tick(delta: float) -> void:
	strike_cd = maxf(0.0,strike_cd-delta)
	if strike_time > 0.0:
		strike_time -= delta
		if host.mounted or host.boarding() or host.dodge_time > 0.0 or host.tactics.guard_holding or host.tactics.weapon != "staff":
			strike_time = 0.0
		elif strike_time <= 0.0:
			resolve_thrust()
	for index in range(missiles.size()-1,-1,-1):
		var shot := missiles[index]
		var elapsed: float = shot.elapsed+delta
		var ratio: float = minf(1.0,elapsed/shot.duration)
		var from: Vector3 = shot.node.position
		var at: Vector3 = shot.from.lerp(shot.to,ratio)+Vector3.UP*(sin(ratio*PI)*0.65)
		shot.elapsed = elapsed
		shot.node.position = at
		var body: Vector3 = host.player.position+Vector3.UP
		var contact: bool = Geometry3D.get_closest_point_to_segment(body,from,at).distance_to(body) < 0.72
		var blocked: bool = at.y < Land.elevation(at.x,at.z)+0.09 or not Space.lane_clear(from,at,0.03,host.spatial_obstacles)
		if contact and not blocked and host.invuln <= 0.0 and host.dodge_time <= 0.0 and not host.shrine_guard(host.player.position):
			host.take_hit(15.0,(shot.to-shot.from).slide(Vector3.UP).normalized(),shot.kind,shot.id,"wild_volley")
		if contact or blocked or ratio >= 1.0:
			host.effect(at,Color("#edaf72"),0.34,0.18)
			shot.node.queue_free()
			missiles.remove_at(index)
	refresh -= delta
	if refresh > 0:
		return
	refresh = 0.50
	update_markers()
	if (host.active == 5 and host.mounted) or support() == 5:
		var site := ore_site(12.0,false)
		if site >= 0 and not surveyed.has(str(site)):
			surveyed[str(site)] = true
			host.notify(record("白泽辨脉 · 铁矿坐标 %d, %d" % [roundi(ORE_SITES[site].x),roundi(ORE_SITES[site].z)]))

func wild_volley(wild: Beast, gap: float, delta: float, posed := false) -> bool:
	if wild.kind not in [0,3] or wild.id < 1 or wild.id in [8,21]:
		return false
	if casts.has(wild.id):
		var cue: Dictionary = casts[wild.id]
		cue.time -= delta
		if wild.stagger > 0.0 or wild.recovery > 0.1 or host.shrine_guard(host.player.position):
			casts.erase(wild.id)
			if posed:
				wild.windup = 0.0
				wild.move_phase = 0.0
			return false
		wild.moving = 0.0
		if posed:
			wild.windup = maxf(0.0,cue.time)
			wild.move_phase = smoothstep(0.0,0.56,0.56-wild.windup)
		if cue.time <= 0.0:
			casts.erase(wild.id)
			var from := wild.position+Vector3.UP*1.15
			var ball := Form.oval(host,from,Vector3.ONE*0.17,Color("#ed995e"))
			missiles.append({"node":ball,"from":from,"to":cue.to,"elapsed":0.0,"duration":maxf(0.22,from.distance_to(cue.to)/22.0),"id":wild.id,"kind":wild.kind})
			wild.cooldown = 2.8 if wild.kind == 0 else 3.4
			wild.recovery = 0.42
			wild.move_phase = 0.0
			wild.windup = 0.0
			wild_shots += 1
		return true
	if wild.move_age >= 0.0 or wild.stagger > 0.0 or wild.recovery > 0.0 or wild.cooldown > 0.0:
		return false
	var opening_fox: bool = wild.id == 0 and host.opening != null and not host.opening.departed
	var max_range := 9.0 if host.life.weather() >= 2 else 12.5
	if opening_fox or gap < 4.4 or gap > max_range or not wild.wild_engaged or host.shrine_guard(host.player.position):
		return false
	if not Space.lane_clear(wild.position,host.player.position,0.05,host.spatial_obstacles):
		return false
	var lead: Vector3 = host.velocity.slide(Vector3.UP)*0.24
	var to: Vector3 = host.player.position+lead.limit_length(1.25)+Vector3.UP
	var windup_time := 0.56 if wild.kind == 0 else 0.72
	casts[wild.id] = {"time":windup_time,"to":to}
	if not posed:
		wild.rotation.y = host.heading((to-wild.position).slide(Vector3.UP))
	else:
		wild.windup = windup_time
		host.playtest.emit("beast_attack",{"actor":wild.id,"species":wild.kind,"phase":"commit","style":"ember_volley","windup":wild.windup})
	host.effect(wild.position+Vector3.UP,Color("#ed995e"),0.53,windup_time,false)
	host.effect(to*Vector3(1,0,1)+Vector3.UP*(Land.elevation(to.x,to.z)+0.09),Color("#c88552"),0.58,windup_time,false)
	host.notify("异兽锁定落点 · 横移或闪避",1.2)
	return true

func reset_combat() -> void:
	strike_time = 0.0
	strike_cd = 0.0
	casts.clear()
	for shot in missiles:
		shot.node.queue_free()
	missiles.clear()


