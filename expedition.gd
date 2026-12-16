extends RefCounted

const F = preload("res://forms.gd")
const L = preload("res://landscape.gd")
const Space = preload("res://combat_space.gd")
const Topography = preload("res://valley_topography.gd")
const Capabilities = preload("res://beast_capabilities.gd")

const JianhuVisuals = preload("res://jianhu_visuals.gd")
const BANK_REWARD := Vector3(-28,0,-198)
const RESONANCE_RADIUS := 3.8
const BANK_RADIUS := 4.0
const TRACE_CLUE := "高阶兽迹 · 白泽蹄印指向建木天门前的无字碑"

var root: Node3D
var entered := {}
var motes: Array[Node3D] = []
var trees: Array[Node3D] = []
const THORN := Vector3(11,0,-152)
var thorn: Node3D
var opened_thorn := false
var lake_attuned := false
var lake_claimed := false
var lake_visuals := JianhuVisuals.new()
var trial_phase := 0
var trial_clock := 0.0
var trial_mark := Vector3.INF
var trial_delay := 0.0
var route_water := false
const WATER_WARNING := "水深湍急，需骑乘【鉴渊旋龟】渡湖"
var water_warning_until := -1.0
var water_warning_at := Vector3.ZERO
var water_warning_kind := -1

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
		# Keep the seeded ornamental tree (and RNG stream), but move its
		# blocker with it out of the narrow channel beside the wild turtle.
		if i%3 == 0 and Topography.jianhu_depth(Vector3(x,0,z),L) > Topography.WADE_LIMIT:
			x = Topography.JIANHU.x-Topography.JIANHU_RADIUS-1.5
		var at := L.grounded(Vector3(x,0,z))
		# One seeded draw per tree, just as before: keep every blocker
		# and nearby stone in the same place. Share R7 foliage and wind.
		# Keep the north-bank sign visible beneath the first bough, and
		# shift one non-blocking ornamental trunk off the relay platform.
		if i == 22:
			at = L.ground(-17.2,-175.1)
		var pine := F.pivot(root,at)
		var size := rng.randf_range(1.15,1.51) if z < -204 else rng.randf_range(0.72,0.96)
		pine.basis = Basis(Vector3.UP,i*2.39996).scaled_local(Vector3.ONE*size)
		if i == 18:
			pine.basis = Basis(Vector3.UP,0.86).scaled_local(Vector3(0.69,1.44,0.79))
		preload("res://qingqiu_nature.gd").plant(pine,false)
		L.new_tree_canopy(world,"wind_pine",at,pine.basis)
		world.register_camera_volume(Transform3D(pine.basis.scaled_local(Vector3(0.46,1.45,0.44)),pine.to_global(Vector3(-0.22,1.35,0))))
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
	lake.top_radius = Topography.JIANHU_RADIUS
	lake.bottom_radius = Topography.JIANHU_RADIUS
	lake.height = Topography.JIANHU_THICKNESS
	lake.radial_segments = 48
	var lake_center := Topography.JIANHU
	lake_center.y = Topography.jianhu_surface(L)-lake.height*0.5
	var water := F.shape(root,lake,lake_center,Vector3.ONE,Color("#396f76"))
	var mat := F.material(Color("#396f76")).duplicate() as StandardMaterial3D
	mat.metallic = 0.35
	mat.roughness = 0.20
	water.material_override = mat
	lake_visuals.build(root,world,BANK_REWARD)
	for i in range(3):
		var at := L.grounded(Vector3(-9+i*9,0,-206-i*5))
		F.arc(root,[at,at+Vector3(-2,4,-1),at+Vector3(0,8,0),at+Vector3(3,11,1)],0.32,Color("#6d8062"))
	thorn = F.pivot(root,L.grounded(THORN))
	for i in range(7):
		var x := (i-3)*1.3
		F.arc(thorn,[Vector3(x,0,0),Vector3(x-0.3,1.2,0.2),Vector3(x+0.35,2.4,-0.15)],0.16,Color("#843f37"))
		F.oval(thorn,Vector3(x,1.1,0),Vector3(0.42,0.18,0.34),Color("#b36d4d"))
	for i in range(28):
		var z := -118.0-i*4.0
		var x := sin(z*0.065)*12.0
		var at := L.grounded(Vector3(x,0,z))
		F.oval(root,at+Vector3.UP*0.03,Vector3(0.55,0.055,0.78),Color("#b3a47d") if z > -158 else Color("#6e9485")).rotation.y = sin(i)*0.5

# The ordinary C gathering, depletion and next-day regrowth pipeline owns
# these berries. Opening the gate removes the detour, not the return route.
func build_grove(world: Node3D) -> void:
	var grove := F.pivot(world,Vector3.ZERO)
	grove.name = "ThornGrove"
	for at in [L.ground(6.1,-155.4),L.ground(16.1,-155.7),L.ground(6.4,-161.2)]:
		var pine := F.pivot(grove,at)
		pine.basis = Basis(Vector3.UP,at.x).scaled_local(Vector3.ONE*0.85)
		preload("res://qingqiu_nature.gd").plant(pine,false)
		L.new_tree_canopy(world,"wind_pine",at,pine.basis)
		world.register_obstacle(at,0.35)
	for i in 2:
		var bush := F.pivot(grove,L.ground(8.7,-156.5) if i == 0 else L.ground(13.3,-156))
		for n in 6:
			var tip := Vector3(0.37,0.3+n%3*0.135,0).rotated(Vector3.UP,n*TAU/6.0)
			F.oval(bush,tip*0.64,Vector3(0.31,0.30,0.26),Color("#71934f").darkened(n%3*0.10))
			F.oval(bush,tip+Vector3.UP*0.13,Vector3(0.105,0.135,0.105),Color("#fc7d36"))
		world.habitat.add_site("danxia_berry_%d" % i,"berry",bush,true)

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
	lake_visuals.update(world,lake_attuned,lake_claimed,delta)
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
	update_trial(world,delta)

func objective(world: Node3D) -> Array:
	if not world.seals.has(4):
		return ["前往丹穴火林，点亮赤果驿火",L.SHRINES[4]]
	if not world.party.has(3):
		return ["观察丹鬃驳：削弱后结契，强化杖击",world.SPAWNS[11]]
	if not world.seals.has(5):
		return ["穿过泽台，寻访鉴渊旋龟",L.SHRINES[5]]
	if not world.party.has(4):
		return ["结契旋龟，以玄甲抵御天门兽潮",world.SPAWNS[15]]
	# Local detour, never another requirement for the main ending.
	if not lake_claimed and Space.flat(world.player.position-Topography.JIANHU).length_squared() <= 23.0*23.0:
		if lake_attuned:
			return ["循光登岸，下鞍取南岸秘宝",BANK_REWARD]
		return ["骑旋龟入湖，在青金印处按 F",Topography.RESONANCE]
	if not world.seals.has(6):
		return ["登上建木天门，通过白泽试炼",L.SHRINES[6]]
	return ["山海行记已完成 · 可回访各栖地",L.SHRINES[6]]

func near_exploration(at: Vector3) -> StringName:
	if not opened_thorn and is_instance_valid(thorn) and at.distance_squared_to(thorn.global_position) <= 49.0:
		return &"break_thorn"
	if not lake_attuned and Space.flat(at-Topography.RESONANCE).length_squared() <= RESONANCE_RADIUS*RESONANCE_RADIUS:
		return &"lake_resonance"
	return &""

func near_bank(world: Node3D) -> bool:
	return lake_attuned and not lake_claimed and not world.boarding() and world.habitat != null \
		and Space.flat(world.player.position-BANK_REWARD).length_squared() <= BANK_RADIUS*BANK_RADIUS \
		and Topography.can_stand(world.player.position,L)

func claim_bank(world: Node3D) -> void:
	if not near_bank(world) or world.mounted:
		return
	lake_claimed = true
	world.habitat.quartz += 2
	if world.tactics != null:
		world.tactics.learn(5,world.Field.TRACK,"鉴湖南岸 · 辨认出白泽的蹄印")
	world.life.record("南岸秘宝 · 石英 +2　"+TRACE_CLUE)
	world.playtest.emit("exploration_event",{"id":"jianhu_south_cache","result":"claimed","quartz":2,"track":5})
	world.play_sound("bond",L.grounded(BANK_REWARD))
	world.effect(L.grounded(BANK_REWARD),Color("#f6dc9a"),2.3,0.85)
	world.notify("南岸秘宝 · 石英 +2\n"+TRACE_CLUE,5.6)

func use_ability(world: Node3D, action_id: StringName) -> bool:
	if action_id == &"lake_resonance":
		if lake_attuned or world.active != 4 or not world.party.has(4) or near_exploration(world.player.position) != action_id:
			return false
		lake_attuned = true
		world.hp = 100.0
		world.fruit += 2
		world.party[4].bond += 3
		world.gain_xp(4,12)
		lake_visuals.pulse(world)
		world.play_sound("bond",world.player.position)
		world.playtest.emit("exploration_event",{"id":"turtle_lake_attunement","result":"complete","bond":3,"xp":12})
		if world.life != null:
			world.life.record("湖心共鸣 · 旋龟羁绊 +3、经验 +12，循光前往南岸秘宝台")
		world.notify("湖心共鸣 · 旋龟羁绊 +3　经验 +12\n回春 · 灵果 +2　循光往南岸",4.5)
		return true
	if action_id != &"break_thorn" or opened_thorn or world.active != 3 or not world.party.has(3) or near_exploration(world.player.position) != action_id:
		return false
	opened_thorn = true
	thorn.hide()
	world.party[3].bond += 2
	world.gain_xp(3,6)
	if world.life != null:
		world.life.record("丹穴荆障已开 · 丹鬃驳羁绊 +2、经验 +6，林中可采赤果")
	world.fruit += 2
	world.tokens += 1
	world.effect(thorn.global_position,Color("#f2ddbd"),4.2,0.75)
	world.play_sound("break_stone",thorn.global_position)
	world.playtest.emit("exploration_event",{"id":"bo_thorn_gate","result":"opened","bond":2,"xp":6})
	world.notify("丹鬃驳 · 羁绊 +2　经验 +6　灵果 +2　契印 +1\n赤果林捷径已开 · 下鞍后按 C 采集",4.8)
	return true

func constrain(world: Node3D, from: Vector3, next: Vector3) -> Vector3:
	if opened_thorn or is_equal_approx(from.z,next.z):
		return next
	var side := 1.0 if from.z >= THORN.z else -1.0
	var edge := THORN.z+side*minf(0.65,absf(from.z-THORN.z))
	if (next.z-edge)*side < 0.0:
		var crossing := lerpf(from.x,next.x,(edge-from.z)/(next.z-from.z))
		if absf(crossing-THORN.x) <= 5.4:
			next.z = edge
	return next

func warn_water(world: Node3D) -> void:
	if world.t >= water_warning_until:
		world.playtest.emit("feedback",{"message":WATER_WARNING,"seconds":1.5})
	water_warning_until = world.t+1.5
	water_warning_at = world.player.position
	water_warning_kind = world.active

func show_water_warning(world: Node3D) -> bool:
	return world.t < water_warning_until and not world.boarding() and world.active == water_warning_kind \
		and not Capabilities.can_traverse(world.active,&"jianhu_water",world.mounted) \
		and Space.flat(world.player.position-water_warning_at).length_squared() < 1.0

func travel_modifier(world: Node3D, direction: Vector3) -> float:
	var at: Vector3 = world.player.position
	var depth := Topography.jianhu_depth(at,L)
	if depth <= 0.0:
		return 1.0
	if Capabilities.can_traverse(world.active,&"jianhu_water",world.mounted):
		if not route_water:
			route_water = true
			world.playtest.emit("route_taken",{"id":16,"name":"玄甲泅渡 · 旋龟穿过鉴湖"})
			world.journey.show("玄甲泅渡 · 旋龟带你穿过镜水",3.0)
		return 1.08
	if Topography.jianhu_depth(at+direction,L) > Topography.WADE_LIMIT:
		warn_water(world)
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
	var state := {"entered":entered.keys(),"opened_thorn":opened_thorn,"lake_attuned":lake_attuned}
	if lake_claimed:
		state["lake_claimed"] = true
	return state

func restore(data: Variant) -> void:
	entered.clear()
	opened_thorn = false
	lake_attuned = false
	lake_claimed = false
	if data is Dictionary:
		for key in data.get("entered",[]):
			entered[int(key)] = true
		opened_thorn = data.get("opened_thorn",false) == true
		lake_attuned = data.get("lake_attuned",false) == true
		# R7 attunement already gave fruit and healing; only the bank cache is new.
		lake_claimed = lake_attuned and data.get("lake_claimed",false) == true
	if is_instance_valid(thorn):
		thorn.visible = not opened_thorn
