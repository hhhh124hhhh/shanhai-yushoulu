extends RefCounted

const F = preload("res://forms.gd")
const L = preload("res://landscape.gd")
const Space = preload("res://combat_space.gd")

var root: Node3D
var entered := {}
var motes: Array[Node3D] = []
var trees: Array[Node3D] = []
var reveal_clock := 0.0
var thorn: Node3D
var opened_thorn := false
var lake_attuned := false
var lake_charge := 0.0
var trial_phase := 0
var trial_clock := 0.0
var trial_mark := Vector3.INF
var trial_delay := 0.0
var route_water := false

func build(world: Node3D) -> void:
	root = F.pivot(world,Vector3.ZERO)
	root.name = "SouthernExpedition"
	var rng := RandomNumberGenerator.new()
	rng.seed = 91327
	for raw in [Vector3(7,0,-113),Vector3(24,0,-139),Vector3(-7,0,-158),Vector3(-24,0,-178),Vector3(0,0,-204),Vector3(0,0,-226)]:
		gate(L.grounded(raw),Color("#b4684d") if raw.z > -158 else Color("#5f9584"),raw.z < -204)
	for i in range(44):
		var z := rng.randf_range(-232,-116)
		var side := -1.0 if i%2 == 0 else 1.0
		var x := side*rng.randf_range(15,47)+sin(z*0.08)*5.0
		var at := L.grounded(Vector3(x,0,z))
		var hue := Color("#9b563e") if z > -158 else (Color("#477d70") if z > -204 else Color("#b49a64"))
		if z < -204:
			F.beam(root,at,at+Vector3(0,rng.randf_range(5,10),0),0.48,0.20,Color("#4b5144"),7)
			for n in range(3):
				F.oval(root,at+Vector3(sin(n*2.1)*1.6,5.5+n*1.25,cos(n*2.1)*1.2),Vector3(2.1,0.48,1.7),hue.lightened(n*0.05))
		else:
			F.beam(root,at,at+Vector3(0,rng.randf_range(2.4,4.8),0),0.24,0.08,Color("#3b4140"),6)
			for n in range(3):
				F.oval(root,at+Vector3(sin(n*2.1)*0.9,2.8+n*0.42,cos(n*2.1)*0.9),Vector3(1.15,0.38,1.0),hue)
		if i%3 == 0:
			world.register_obstacle(at,0.34)
	for i in range(36):
		var z := rng.randf_range(-230,-120)
		var x := rng.randf_range(-38,38)
		if absf(x-sin(z*0.065)*12.0) < 5.0:
			continue
		var at := L.grounded(Vector3(x,0,z))
		var stone := F.oval(root,at,Vector3(0.65,0.34,0.8),Color("#536769"))
		stone.rotation.y = rng.randf()*TAU
	for center in [Vector3(24,0,-139),Vector3(-24,0,-178),Vector3(0,0,-226)]:
		for i in range(8):
			var angle := TAU*i/8.0
			var at := L.grounded(center+Vector3(cos(angle)*5.0,0,sin(angle)*5.0))
			F.beam(root,at,at+Vector3.UP*0.5,0.30,0.12,Color("#7d7967"),6)
			var mote := F.oval(root,at+Vector3.UP*0.83,Vector3(0.08,0.20,0.08),Color("#efc784"))
			motes.append(mote)
	var lake := CylinderMesh.new()
	lake.top_radius = 15.0
	lake.bottom_radius = 15.0
	lake.height = 0.05
	lake.radial_segments = 48
	var water := F.shape(root,lake,L.grounded(Vector3(-25,0,-180))+Vector3.UP*0.06,Vector3.ONE,Color("#396f76"))
	var mat := F.material(Color("#396f76")).duplicate() as StandardMaterial3D
	mat.metallic = 0.35
	mat.roughness = 0.20
	water.material_override = mat
	for i in range(3):
		var at := L.grounded(Vector3(-9+i*9,0,-206-i*5))
		F.arc(root,[at,at+Vector3(-2,4,-1),at+Vector3(0,8,0),at+Vector3(3,11,1)],0.32,Color("#6d8062"))
	thorn = F.pivot(root,L.grounded(Vector3(11,0,-152)))
	for i in range(7):
		var x := (i-3)*1.3
		F.arc(thorn,[Vector3(x,0,0),Vector3(x-0.3,1.2,0.2),Vector3(x+0.35,2.4,-0.15)],0.16,Color("#843f37"))
		F.oval(thorn,Vector3(x,1.1,0),Vector3(0.42,0.18,0.34),Color("#b36d4d"))
	for i in range(28):
		var z := -118.0-i*4.0
		var x := sin(z*0.065)*12.0
		var at := L.grounded(Vector3(x,0,z))
		F.oval(root,at+Vector3.UP*0.03,Vector3(0.55,0.055,0.78),Color("#b3a47d") if z > -158 else Color("#6e9485")).rotation.y = sin(i)*0.5

func gate(at: Vector3, color: Color, crown := false) -> void:
	var p := F.pivot(root,at)
	for side in [-1.0,1.0]:
		F.beam(p,Vector3(side*3.0,0,0),Vector3(side*2.7,4.8,0),0.38,0.21,color.darkened(0.35),7)
		F.arc(p,[Vector3(side*2.7,4.7,0),Vector3(side*2.0,5.4,0),Vector3(side*0.8,5.7,0),Vector3(0,5.5,0)],0.20,color)
	F.beam(p,Vector3(-3.0,4.65,0),Vector3(3.0,4.65,0),0.15,0.15,Color("#b7a477"),6)
	if crown:
		for i in range(5):
			F.arc(p,[Vector3(0,5.3,0),Vector3((i-2)*0.7,6.1,0),Vector3((i-2)*1.1,7.3,0.3)],0.16,Color("#d6bb7d"))

func update(world: Node3D, delta: float) -> void:
	root.visible = world.player.position.z < -101.0
	if not root.visible:
		return
	for i in range(motes.size()):
		motes[i].position.y += sin(world.t*2.0+i)*delta*0.05
	var z: float = world.player.position.z
	for pair in [[4,-119.0,"丹穴火林 · 丹鬃驳守着赤果栖地"],[5,-158.0,"鉴湖泽台 · 旋龟息于浅滩"],[6,-204.0,"建木天门 · 白泽等待驭兽师"]]:
		if z < float(pair[1]) and not entered.has(pair[0]):
			entered[pair[0]] = true
			world.journey.show(pair[2],5.0)
			world.playtest.emit("chapter_milestone",{"id":"region_%d" % pair[0]})
	var lake := (Vector2(z,world.player.position.x)-Vector2(-180,-25))/Vector2(15,15)
	if not lake_attuned and world.active == 4 and lake.length_squared() < 0.36:
		lake_charge += delta
		if lake_charge >= 3.0:
			lake_attuned = true
			world.hp = 100.0
			world.fruit += 2
			world.playtest.emit("exploration_event",{"id":"turtle_lake_attunement","result":"complete"})
			world.notify("鉴湖共鸣 · 玄甲回春   灵果 +2",3.2)
	else:
		lake_charge = 0.0
	reveal_clock = maxf(0.0,reveal_clock-delta)
	update_trial(world,delta)
	if world.active == 5 and is_instance_valid(world.companion):
		for i in range(world.journey.trace_nodes.size()):
			if not world.journey.trail_notes.has(i):
				world.journey.trace_nodes[i].scale = Vector3.ONE*(1.8+0.25*sin(world.t*4.0+i))
	if world.active == 5 and is_instance_valid(world.companion) and reveal_clock <= 0.0:
		reveal_clock = 18.0
		world.playtest.emit("partner_passive",{"species":5,"effect":"trace_reveal"})
		world.notify("万物瞳 · 附近兽迹已映入手札",1.4)

func objective(world: Node3D) -> Array:
	if not world.seals.has(4):
		return ["前往丹穴火林，点亮赤果驿火",L.SHRINES[4]]
	if not world.party.has(3):
		return ["观察丹鬃驳：削弱后结契，强化杖击",world.SPAWNS[11]]
	if not world.seals.has(5):
		return ["穿过泽台，寻访鉴渊旋龟",L.SHRINES[5]]
	if not world.party.has(4):
		return ["结契旋龟，以玄甲抵御天门兽潮",world.SPAWNS[15]]
	if not world.seals.has(6):
		return ["登上建木天门，通过白泽试炼",L.SHRINES[6]]
	return ["山海行记已完成 · 可回访各栖地",L.SHRINES[6]]

func use_ability(world: Node3D) -> bool:
	if opened_thorn or world.player.position.distance_to(thorn.global_position) > 7.0:
		return false
	if world.active != 3 or world.boarding() or world.skill_cd > 0.0:
		world.notify("丹鬃驳的破煞角可分开荆障 · 西侧林缘也可绕行")
		return true
	opened_thorn = true
	thorn.hide()
	world.skill_cd = 3.6
	world.fruit += 2
	world.tokens += 1
	world.effect(thorn.global_position,Color("#f2ddbd"),4.2,0.75)
	world.play_sound("break_stone",thorn.global_position)
	world.playtest.emit("exploration_event",{"id":"bo_thorn_gate","result":"opened"})
	world.notify("破煞角 · 丹穴短径开启   灵果 +2  契印 +1",3.4)
	return true

func constrain(world: Node3D, from: Vector3, next: Vector3) -> Vector3:
	if opened_thorn or (from.z+152.0)*(next.z+152.0) >= 0.0:
		return next
	if absf(next.x-11.0) > 5.4:
		return next
	next.z = -151.35 if from.z > -152.0 else -152.65
	return next

func travel_modifier(world: Node3D, direction: Vector3) -> float:
	var lake := (Vector2(world.player.position.x,world.player.position.z)-Vector2(-25,-180))/Vector2(15,15)
	if lake.length_squared() >= 1.0:
		return 1.0
	if world.mounted and world.active == 4:
		if not route_water:
			route_water = true
			world.playtest.emit("route_taken",{"id":16,"name":"玄甲泅渡 · 旋龟穿过鉴湖"})
			world.journey.show("玄甲泅渡 · 旋龟带你穿过镜水",3.0)
		return 1.08
	world.velocity *= 0.985
	return 0.52

func update_trial(world: Node3D, delta: float) -> void:
	if not is_instance_valid(world.target) or world.target.id != 21:
		return
	var boss = world.target
	var phase := 1 if boss.hp < 165.0 else 0
	phase = 2 if boss.hp < 82.0 else phase
	if phase != trial_phase:
		trial_phase = phase
		trial_clock = 2.0
		world.journey.show("白泽映出你的来路 · 观察金环再回应" if phase == 1 else "建木回响 · 金环收束前离开原地",4.0)
		world.playtest.emit("boss_phase",{"id":21,"phase":phase})
	trial_clock -= delta
	if trial_delay > 0.0:
		trial_delay -= delta
		if trial_delay <= 0.0:
			world.effect(trial_mark,Color("#f1d58a"),3.2,0.45)
			if Space.flat(world.player.position-trial_mark).length() < 2.4 and world.invuln <= 0.0:
				world.take_hit(16.0,Vector3.UP,5,21,"baize_memory_ring")
			trial_mark = Vector3.INF
	if trial_clock <= 0.0:
		trial_clock = 5.2-1.25*trial_phase
		var lead: Vector3 = world.velocity.slide(Vector3.UP)*(0.28 if trial_phase >= 1 else 0.0)
		trial_mark = L.grounded(world.player.position+lead.limit_length(1.4))
		trial_delay = 1.15 if trial_phase >= 2 else 1.25
		if trial_phase >= 1:
			boss.cooldown = minf(boss.cooldown,0.35)
		world.effect(trial_mark,Color("#f1d58a"),2.4,trial_delay,false)
		world.playtest.emit("boss_telegraph",{"id":21,"attack":"memory_ring","delay":trial_delay})

func pack() -> Dictionary:
	return {"entered":entered.keys(),"opened_thorn":opened_thorn,"lake_attuned":lake_attuned}

func restore(data: Variant) -> void:
	entered.clear()
	if data is Dictionary:
		for key in data.get("entered",[]):
			entered[int(key)] = true
		opened_thorn = data.get("opened_thorn",false) == true
		lake_attuned = data.get("lake_attuned",false) == true
