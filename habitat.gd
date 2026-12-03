extends RefCounted

const WorkshopItems = preload("res://workshop_items.gd")
const Art = preload("res://assets/v09/stylized_meshes.gd")
const Life = preload("res://world_life.gd")
const Land = preload("res://landscape.gd")
const Form = preload("res://forms.gd")
const Frontier = preload("res://frontier.gd")
const Beast = preload("res://beast.gd")
const LABELS := {
	"tree":"赤叶树","rock":"岩脉","brush":"伏地药丛","berry":"野果灌木","reed":"岸边芦苇",
	"bed":"铺盖","bench":"手作台","fire":"灶火","kiln":"土炉","box":"储箱"
}
const BED_REACH := 1.35
const RESOURCE_ANCHORS := [
	[Vector3(5,0,20),Vector3(7.3,0,23.5),Vector3(6,0,5),Vector3(-2,0,25)],
	[Vector3(-13,0,-18),Vector3(-32,0,-15),Vector3(-15,0,-29),Vector3(-29,0,-34)],
	[Vector3(23,0,-43),Vector3(36,0,-51),Vector3(13,0,-55),Vector3(29,0,-64)],
	[Vector3(-10,0,-73),Vector3(10,0,-83),Vector3(-15,0,-98),Vector3(11,0,-98)],
	[Vector3(19,0,-119),Vector3(-10,0,-132),Vector3(34,0,-138),Vector3(26,0,-148)],
	[Vector3(-31,0,-163),Vector3(-14,0,-173),Vector3(-27,0,-191),Vector3(10,0,-181)],
	[Vector3(-13,0,-199),Vector3(13,0,-207),Vector3(-15,0,-224),Vector3(11,0,-228)]
]
const GROVES := [Vector3(11,0,-121),Vector3(-12,0,-133),Vector3(32,0,-151),Vector3(-18,0,-162),Vector3(15,0,-198),Vector3(-17,0,-220)]
const TERRITORIES := [
	[0,Vector3(16,0,13)], [0,Vector3(-21,0,8)], [1,Vector3(23,0,-13)],
	[0,Vector3(-37,0,-13)], [1,Vector3(-15,0,-34)], [1,Vector3(41,0,-47)],
	[2,Vector3(-35,0,-60)], [1,Vector3(37,0,-74)], [2,Vector3(-18,0,-84)],
	[0,Vector3(15,0,-108)], [3,Vector3(-14,0,-123)], [3,Vector3(36,0,-144)],
	[4,Vector3(12,0,-162)], [3,Vector3(-36,0,-174)], [4,Vector3(14,0,-188)],
	[4,Vector3(-38,0,-191)], [5,Vector3(27,0,-208)], [3,Vector3(-24,0,-216)],
	[5,Vector3(-16,0,-229)]
]
const REEDS := [Vector3(-5,0,24),Vector3(-14,0,-22),Vector3(17,0,-41),Vector3(34,0,-65),Vector3(-14,0,-113),Vector3(-15,0,-166),Vector3(10,0,-188),Vector3(-8,0,-200)]
const COLORS := [Color("#bb9663"),Color("#a5b9bb"),Color("#87aa68"),Color("#dc8a64")]

var host: Node3D
var sites: Array[Dictionary] = []
var stations: Array[Dictionary] = []
var mobile: Node3D
var depleted: Dictionary = {}
var wildlife_rest: Dictionary = {}
var known: Dictionary = {}
var assigned: Dictionary = {}
var reeds := 0
var resin := 0
var shale := 0
var quartz := 0
var task: Dictionary = {}
var production_marker: Label3D
var kiln_marker: Label3D
var residents: Dictionary = {}
var site_focus: Dictionary = {}
var station_focus: Dictionary = {}
var focus_clock := 0.0
var stay := Vector3.INF
var counts := {"harvested":0,"stations":0,"commissioned":0}
var visible_camp := Vector3.INF
var hearth_light: OmniLight3D
var work_departure := 0.0
var plant_material: StandardMaterial3D

func _init(game: Node3D) -> void:
	host = game

func pack() -> Dictionary:
	return {"depleted":depleted,"wildlife":wildlife_rest,"known":known,"assigned":assigned,"reeds":reeds,"resin":resin,"shale":shale,"quartz":quartz}

func restore(data: Dictionary) -> void:
	depleted = data.get("depleted",{})
	wildlife_rest = data.get("wildlife",{})
	known = data.get("known",{})
	assigned = data.get("assigned",{})
	reeds = maxi(0,int(data.get("reeds",0)))
	resin = maxi(0,int(data.get("resin",0)))
	shale = maxi(0,int(data.get("shale",0)))
	quartz = maxi(0,int(data.get("quartz",0)))
	task.clear()
	refresh()

func build() -> void:
	var forest := RandomNumberGenerator.new()
	forest.seed = 5075
	for point in GROVES:
		Land.tree(host,forest,Land.grounded(point),0.78)
	# Stable coordinates derive IDs from the existing scenery and never depend on save state.
	var seen := {}
	for node in host.get_children():
		if node is Node3D and node.has_meta(&"field_source"):
			var kind: String = node.get_meta(&"field_source")
			var point: Vector3 = node.position
			if not suited(point) or (int(round(point.x))+int(round(point.z)))%3 == 0:
				continue
			var key := "%s/%d/%d" % [kind,roundi(point.x*10),roundi(point.z*10)]
			if seen.has(key):
				continue
			seen[key] = true
			add_site(key,kind,node)
	for region in range(RESOURCE_ANCHORS.size()):
		for index in range(RESOURCE_ANCHORS[region].size()):
			var point: Vector3 = RESOURCE_ANCHORS[region][index]
			var kind: String = ["brush","rock","berry","brush"][index]
			var prop := Node3D.new()
			host.add_child(prop)
			prop.position = Land.grounded(point)
			if region == 0:
				Art.place(prop,"scree" if kind == "rock" else kind,Vector3.ZERO,Vector3.ONE*0.78)
			elif kind == "rock":
				Form.oval(prop,Vector3.UP*0.15,Vector3(0.47,0.25,0.40),Color("#61727a"))
				Form.oval(prop,Vector3(0.16,0.24,0.04),Vector3(0.22,0.13,0.19),Color("#ae866a"))
			else:
				for branch in range(5):
					var angle := branch*TAU/5.0
					var leaf := Vector3(cos(angle)*0.26,0.28,sin(angle)*0.25)
					Form.oval(prop,leaf,Vector3(0.17,0.21,0.16),Color("#6f8f61").lightened(branch*0.033))
					if kind == "berry":
						Form.oval(prop,leaf+Vector3.UP*0.12,Vector3.ONE*0.071,Color("#db805e"))
			add_site("patch/%d/%d" % [region,index],kind,prop,true)
	for index in range(REEDS.size()):
		var prop := Node3D.new()
		host.add_child(prop)
		prop.position = Land.grounded(REEDS[index])
		for stem in range(6):
			var base := Vector3(cos(stem)*0.26,0,sin(stem)*0.26)
			var tip := base*1.5+Vector3.UP*(0.51+stem*0.05)
			Form.beam(prop,base,tip,0.027,0.013,Color("#b2a36c"))
			Form.oval(prop,tip,Vector3(0.045,0.095,0.043),Color("#967554"))
		add_site("reed/%d" % index,"reed",prop,true)
	for region in range(Land.SHRINES.size()):
		if region == 0:
			make_station("bench",Vector3(5.8,0,16.5),0)
			make_station("bed",Vector3(-4.4,0,20.8),0)
			make_station("fire",Vector3(3.8,0,21.0),0)
			continue
		var base: Vector3 = Land.SHRINES[region]
		const spread := 2.08
		var bench_offset := Vector3(-2.4,0,1.55) if region == 5 else Vector3(1.75,0,0.85)
		make_station("bench",base+bench_offset*spread,region)
		make_station("bed",base+Vector3(-1.65,0,0.72)*spread,region)
		make_station("fire",base+Vector3(0.1,0,2.25)*spread,region)
	mobile = Node3D.new()
	mobile.set_meta(&"moving_field_props",true)
	host.add_child(mobile)
	make_station("bench",Vector3(1.65,0,-0.1),-1,mobile)
	make_station("bed",Vector3(-1.45,0,-0.6),-1,mobile)
	make_station("fire",Vector3(0,0,1.54),-1,mobile)
	hearth_light = OmniLight3D.new()
	hearth_light.light_color = Color("#ffb478")
	hearth_light.omni_range = 7.5
	hearth_light.light_energy = 1.15
	host.add_child(hearth_light)
	hearth_light.hide()
	print("VALLEY ECOLOGY sites=%d habitats=%d station_props=%d" % [sites.size(),TERRITORIES.size(),stations.size()])

func suited(at: Vector3) -> bool:
	if at.y < -2.0 or absf(at.x) > 46.0:
		return false
	for shrine in Land.SHRINES:
		if at.distance_to(Land.grounded(shrine)) < 5.8:
			return false
	return true

func add_site(key: String, kind: String, prop: Node3D, consuming := false) -> void:
	if consuming:
		batch_spheres(prop)
		limit_draw_range(prop,36.0)
	sites.append({"id":key,"kind":kind,"at":prop.position,"node":prop,"consuming":consuming})

func make_station(kind: String, position: Vector3, region: int, parent: Node3D = null) -> void:
	var prop := Node3D.new()
	(host if parent == null else parent).add_child(prop)
	prop.position = Land.grounded(position) if parent == null else position
	if region == 0:
		Art.place(prop,kind)
		limit_draw_range(prop,54.0)
		stations.append({"kind":kind,"node":prop,"region":region})
		return
	var wood := Color("#705343")
	var plank := BoxMesh.new()
	match kind:
		"bed":
			Form.shape(prop,plank,Vector3.UP*0.085,Vector3(0.96,0.11,1.58),Color("#88744d"))
			Form.oval(prop,Vector3(0,0.20,-0.45),Vector3(0.36,0.11,0.19),Color("#bbab86"))
			Form.shape(prop,plank,Vector3(0,0.16,0.18),Vector3(0.89,0.06,1.06),Color("#6b827f"))
			for end in [-0.29,0.64]:
				Form.shape(prop,plank,Vector3(0,0.196,end),Vector3(0.90,0.013,0.065),Color("#b79d73"))
		"bench":
			for side in [-1.0,1.0]:
				for depth in [-1.0,1.0]:
					Form.beam(prop,Vector3(side*0.47,0,depth*0.22),Vector3(side*0.42,0.70,depth*0.17),0.068,0.058,wood,4)
			Form.shape(prop,plank,Vector3(0,0.53,0),Vector3(0.96,0.09,0.13),wood.darkened(0.13))
			for depth in [-0.16,0.0,0.16]:
				Form.shape(prop,plank,Vector3(0,0.72,depth),Vector3(1.27,0.11,0.15),wood.lightened(0.14+depth*0.2))
			Form.oval(prop,Vector3(-0.24,0.81,-0.04),Vector3(0.16,0.042,0.12),Color("#899a94"))
		"fire":
			for index in range(6):
				var angle := index*TAU/6.0
				var rock := Form.shape(prop,Land.cut_stone_mesh(),Vector3(cos(angle)*0.38,0.025,sin(angle)*0.36),Vector3(0.18,0.18,0.16),Color("#7a7670"))
				rock.rotation.y = angle*1.4
			for dir in [Vector3(0.25,0.06,0.12),Vector3(-0.11,0.055,0.25)]:
				var a := Vector3(-dir.x,0.065,-dir.z)
				Form.beam(prop,a,dir+Vector3.UP*0.12,0.063,0.052,Color("#4c3b33"),5)
			Form.oval(prop,Vector3.UP*0.13,Vector3(0.15,0.049,0.16),Color("#c56e3d"))
	limit_draw_range(prop,54.0)
	stations.append({"kind":kind,"node":prop,"region":region})

func batch_spheres(prop: Node3D) -> void:
	var parts: Array[MeshInstance3D] = []
	for child in prop.get_children():
		if child is MeshInstance3D and child.mesh == Form.sphere:
			parts.append(child)
	if parts.size() < 2:
		return
	if plant_material == null:
		plant_material = Form.material(Color.WHITE).duplicate()
		plant_material.vertex_color_use_as_albedo = true
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = Form.sphere
	mesh.instance_count = parts.size()
	for i in range(parts.size()):
		var part := parts[i]
		mesh.set_instance_transform(i,part.transform)
		mesh.set_instance_color(i,(part.material_override as StandardMaterial3D).albedo_color)
		prop.remove_child(part)
		part.free()
	var cluster := MultiMeshInstance3D.new()
	cluster.multimesh = mesh
	cluster.material_override = plant_material
	cluster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prop.add_child(cluster)

func limit_draw_range(prop: Node3D, distance: float) -> void:
	for child in prop.get_children():
		if child is GeometryInstance3D:
			child.visibility_range_end = distance
			child.visibility_range_end_margin = 3.0

func refresh() -> void:
	if host.life == null or mobile == null:
		return
	for spot in sites:
		if spot.consuming:
			spot.node.visible = ready(spot)
	var camp: Vector3 = host.life.camp_position()
	if camp != visible_camp:
		visible_camp = camp
		if camp.is_finite():
			mobile.position = camp
			for station in stations:
				if station.region == -1:
					var at: Vector3 = mobile.position+station.node.position
					station.node.position.y = Land.elevation(at.x,at.z)-camp.y
	mobile.visible = camp.is_finite()
	for station in stations:
		station.node.visible = host.seals.has(station.region) if station.region >= 0 else mobile.visible
	update_wildlife()

func ready(spot: Dictionary) -> bool:
	return host.life.day() >= int(depleted.get(spot.id,0))

func nearest_site(at: Vector3, radius := 3.35) -> Dictionary:
	var result := {}
	var best := radius
	for spot in sites:
		var gap: float = at.distance_to(spot.at)
		if gap < best and ready(spot):
			best = gap
			result = spot
	return result

func nearest_station(at: Vector3, radius := 1.95) -> Dictionary:
	var result := {}
	var best := radius
	for station in stations:
		if not station.node.visible:
			continue
		var gap: float = at.distance_to(station.node.global_position)
		if gap < best:
			best = gap
			result = station
	if host.frontier != null and host.frontier.workshop.size() == 2:
		var kiln: Vector3 = host.frontier.anchored()
		for point in [{"kind":"kiln","at":kiln},{"kind":"box","at":kiln+Vector3(0.94,0,-0.27)}]:
			var gap: float = at.distance_to(point.at)
			if gap < best:
				best = gap
				result = point
	return result

func is_sheltered(at: Vector3) -> bool:
	for station in stations:
		if station.kind in ["bed","fire"] and station.node.is_visible_in_tree() and at.distance_to(station.node.global_position) < 3.1:
			return true
	return false

func station_obstacles(at: Vector3) -> Array[Vector3]:
	var discs: Array[Vector3] = []
	for station in stations:
		if station.kind != "bench" or not station.node.visible or not station.node.is_visible_in_tree():
			continue
		var center: Vector3 = station.node.global_position
		if absf(center.y-at.y) < 1.8 and center.distance_squared_to(at) < 36.0:
			discs.append(Vector3(center.x-0.31,0.25,center.z))
			discs.append(Vector3(center.x+0.31,0.25,center.z))
	if host.frontier != null and host.frontier.workshop.size() == 2:
		var kiln: Vector3 = host.frontier.anchored()
		if absf(kiln.y-at.y) < 1.8 and kiln.distance_squared_to(at) < 36.0:
			discs.append(Vector3(kiln.x,0.59,kiln.z))
			discs.append(Vector3(kiln.x+0.94,0.32,kiln.z-0.27))
	return discs

func allows_station(focus: Dictionary) -> bool:
	if focus.get("verb") == &"shrine":
		# Every regional camp is built inside its wayfire ring, so the torch cannot
		# simply own the E: the bench would become unusable and a resting traveler
		# could never lie down. An unlit or blocked torch still takes the press, and
		# once the fire is burning only the work you are actually at outranks it.
		if not focus.get("problem","").is_empty():
			return true
		if not host.seals.has(int(focus.get("index",-1))):
			return false
		return station_over_torch(Land.SHRINES[int(focus.get("index",-1))])
	return focus.get("verb") not in [&"bond",&"trace"] or not focus.get("problem","").is_empty()

func station_over_torch(shrine: Vector3) -> bool:
	var station := nearest_station(host.player.position)
	if station.is_empty():
		return false
	# The hearth cooks for the whole camp, but a traveler standing in its ring is
	# standing at the wayfire first; meals stay craftable at the 听澜 camp and the
	# wagon, and the bed only answers someone already lying on it.
	if station.kind == "fire":
		return false
	var at: Vector3 = station.node.global_position if station.has("node") else station.at
	var ground: Vector3 = Land.grounded(host.player.position)
	var gap := ground.distance_squared_to(Land.grounded(at))
	if station.kind == "bed" and gap > BED_REACH * BED_REACH:
		return false
	return gap < ground.distance_squared_to(Land.grounded(shrine))

func update_focus() -> void:
	var at: Vector3 = host.player.position
	site_focus = nearest_site(at)
	station_focus = nearest_station(at) if allows_station(host.Interactions.choose(host)) else {}
	var gap := 9.5
	hearth_light.hide()
	if host.life.night() > 0.30:
		for station in stations:
			if station.kind != "fire" or not station.node.is_visible_in_tree():
				continue
			var distance: float = at.distance_to(station.node.global_position)
			if distance < gap:
				gap = distance
				hearth_light.position = station.node.global_position+Vector3.UP*0.48
				hearth_light.show()

func update_prompt(focus: Dictionary) -> void:
	var can_show: bool = not host.mounted and not host.cinematic and not host.paused and not host.hud.promo
	if not can_show:
		host.hud.world_prompt.hide()
	elif not station_focus.is_empty():
		var position: Vector3 = station_focus.node.global_position if station_focus.has("node") else station_focus.at
		host.hud.position_prompt(host.camera,position+Vector3.UP*0.90,"E",LABELS[station_focus.kind])
	elif focus.get("verb",&"") == &"trace":
		var trace: Vector3 = host.Journey.TRACES[focus.index]
		host.hud.position_prompt(host.camera,Land.grounded(trace)+Vector3.UP*1.0,"E","察看兽迹")
	elif focus.get("verb",&"") == &"shrine" and focus.problem.is_empty():
		var wayfire: Vector3 = Land.SHRINES[focus.index]
		host.hud.position_prompt(host.camera,Land.grounded(wayfire)+Vector3.UP*1.1,"E","驿火")
	elif not host.life.nearby_resource(host.player.position).is_empty():
		var stock: Dictionary = host.life.nearby_resource(host.player.position)
		host.hud.position_prompt(host.camera,stock.at+Vector3.UP*0.55,"C",Life.MATERIALS[stock.kind])
	elif not site_focus.is_empty():
		var title: String = LABELS[site_focus.kind]
		if site_focus.kind == "rock" and site_focus.at.z <= -115.0:
			title += " · "+("含石英" if site_focus.at.z <= -162.0 else "含风页岩")
		host.hud.position_prompt(host.camera,site_focus.at+Vector3.UP*(1.12 if site_focus.kind == "tree" else 0.71),"C",title)
	else:
		host.hud.world_prompt.hide()

func tick(delta: float) -> void:
	work_departure = maxf(0.0,work_departure-delta)
	update_kiln_marker()
	if not task.is_empty():
		task.time -= delta
		if host.life.blocked(host) or host.hp < float(task.get("hp",host.hp)) or host.player.position.distance_to(stay) > 1.6:
			cancel_task("动作中断")
		elif task.time <= 0.0:
			finish_task()
		elif task.action == "production":
			production_beat()
	if host.contract == null or not host.contract.active():
		host.player.show_labor(String(task.get("pose","")),float(task.get("time",0.0)))
	focus_clock -= delta
	if focus_clock <= 0:
		focus_clock = 0.33
		refresh()
		update_focus()

func update_kiln_marker() -> void:
	var work: Frontier = host.frontier
	var visible_here: bool = work.workshop.size() == 2 and not work.job.is_empty() and work.at_workshop() and not host.cinematic
	if not visible_here:
		if is_instance_valid(kiln_marker):
			kiln_marker.hide()
		return
	if not is_instance_valid(kiln_marker):
		kiln_marker = Label3D.new()
		kiln_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		kiln_marker.pixel_size = 0.0032
		kiln_marker.font_size = 32
		kiln_marker.modulate = WorkshopItems.BRASS
		host.add_child(kiln_marker)
	kiln_marker.position = work.anchored()+Vector3.UP*1.37
	var progress := work.batch_progress()
	kiln_marker.text = "E  出炉" if progress >= 1.0 else "%s  %d%%" % ["制炭" if work.job == "char" else "炼铁",floori(progress*100)]
	kiln_marker.show()

func interact() -> bool:
	if host.mounted or host.boarding():
		return false
	var station := nearest_station(host.player.position)
	if station.is_empty():
		return false
	if host.life.blocked(host):
		host.notify("附近不安全，先离开战斗。")
		return true
	counts.stations += 1
	host.playtest.emit("valley_station",{"station":station.kind})
	host.open_page(StringName("site_"+station.kind))
	return true

func try_gather() -> bool:
	var spot := nearest_site(host.player.position)
	if spot.is_empty():
		return false
	var original: Dictionary = host.life.nearby_resource(host.player.position)
	if not original.is_empty() and host.player.position.distance_to(original.at) < host.player.position.distance_to(spot.at):
		return false
	var kind: String = spot.kind
	if host.life.blocked(host):
		host.notify("离开战斗并下鞍后再采集。")
		return true
	if kind == "tree" and not host.life.gear.has("axe"):
		host.notify("到手作台制作石斧，或先拾取地上的枝木。")
		return true
	if kind == "rock" and not host.life.gear.has("pick") and host.frontier.support() != 2:
		host.notify("岩脉需要石镐或裂碑狰。")
		return true
	if host.life.energy < 7.0:
		host.notify("先到铺盖休整，再采集。")
		return true
	start_task("gather",spot,0.70 if kind in ["tree","rock"] else 0.45,kind)
	return true

func production_problem(key: String, quantity: int) -> String:
	var life: Life = host.life
	var work: Frontier = host.frontier
	var station := nearest_station(host.player.position)
	if life.blocked(host):
		return "离开战斗并下鞍后再操作。"
	if life.gear.has(key) and key not in ["meal","dressing","seal"]:
		return "已拥有"
	if key in WorkshopItems.BENCH and station.get("kind","") != "bench":
		return "在手作台加工"
	if key in WorkshopItems.KILN and not work.at_workshop():
		return "靠近已建的土炉"
	if key == "reinforced" and not life.gear.has("staff"):
		return "先制作行木杖"
	if key == "meal" and not life.shelter(host):
		return "需要营火"
	if key == "carry_frame" and int(station.get("region",-1)) < 4:
		return "需丹穴或后续地区手作台"
	if key == "pike_collar" and (int(station.get("region",-1)) < 5 or not life.gear.has("pike")):
		return "需嵌铁枪头与鉴湖泽手作台"
	if key == "jade_seal" and host.party.is_empty():
		return "先结识一位伙伴"
	if key in ["char","iron"] and not work.job.is_empty():
		return "先取出本批产物"
	if key == "iron" and life.weather() >= 2 and not work.roofed and work.support() != 0:
		return "雨雪中需炉棚或烛尾狐"
	if key == "collect" and (work.job.is_empty() or work.batch_progress() < 1.0):
		return "等待当前批次完成" if not work.job.is_empty() else "炉内暂无产物"
	if key == "pike" and not life.gear.has("staff"):
		return "先制作行木杖"
	if key == "sharp" and not life.gear.has("sling"):
		return "先制作藤索"
	if key == "roof" and (work.roofed or life.discoveries.size() < 4):
		return "炉棚已搭好" if work.roofed else "探索四处地域后解锁"
	var stock := WorkshopItems.stock(self)
	var costs: Dictionary = WorkshopItems.detail(key,self)[3]
	for item in costs:
		if int(stock[item]) < int(costs[item])*quantity:
			return "缺少"+item
	return ""

func start_production(key: String, quantity := 1) -> bool:
	if not task.is_empty():
		return false
	quantity = clampi(quantity,1,5) if key in ["meal","seal"] else 1
	var problem := production_problem(key,quantity)
	if not problem.is_empty():
		host.pages.feedback(problem)
		return false
	var pose: String = "cook" if key == "meal" else ("hammer" if key in ["reinforced","pike","sharp","axe","pick"] else ("kiln" if key in WorkshopItems.KILN else "craft"))
	start_task("production",key,0.95+0.23*(quantity-1),pose)
	if task.is_empty():
		return false
	var station := nearest_station(host.player.position)
	var at: Vector3 = stay-host.player.global_basis.z*0.7
	if host.pages.current != &"craft" and not station.is_empty():
		at = station.node.global_position if station.has("node") else station.at
		var facing := (at-stay).slide(Vector3.UP)
		if facing.length_squared() > 0.04:
			host.player.rotation.y = host.heading(facing)
	task.merge({"duration":task.time,"amount":quantity,"name":WorkshopItems.detail(key,self)[0],"at":at+Vector3.UP*0.9,"struck":false})
	production_marker = Label3D.new()
	production_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	production_marker.pixel_size = 0.0034
	production_marker.font_size = 36
	production_marker.modulate = WorkshopItems.BRASS
	production_marker.no_depth_test = true
	host.add_child(production_marker)
	production_marker.global_position = task.at+Vector3.UP*0.45
	host.play_sound("grip",at)
	return true

func cancel_task(message := "") -> void:
	task.clear()
	if is_instance_valid(production_marker):
		production_marker.queue_free()
		production_marker = null
	host.player.show_labor("",0)
	if not message.is_empty():
		host.notify(message)

	if action in ["production", "craft", "forge"]:
		host.audio_workshop_time = 12.0
func production_beat() -> void:
	var progress := clampf(1.0-float(task.time)/float(task.duration),0,1)
	if is_instance_valid(production_marker):
		production_marker.text = "%s   %d%%  ·  Esc 取消" % [task.name,roundi(progress*100)]
	if progress >= 0.51 and not task.struck:
		task.struck = true
		var hot: bool = task.pose in ["cook","kiln","hammer"]
		host.play_sound("forge_strike" if task.pose == "hammer" else ("fire" if hot else "ward_catch"),task.at)
		host.effect(task.at-Vector3.UP*0.45,WorkshopItems.BRASS if hot else WorkshopItems.MINT,1.0,0.45)
		for i in 5:
			var drift := Vector3(cos(i*TAU/5),0.75+0.2*(i%2),sin(i*TAU/5))*0.52
			host.projectile(task.at,task.at+drift,WorkshopItems.BRASS if hot else WorkshopItems.MINT,0.31)

func show_product(key: String, at: Vector3) -> void:
	var display := Form.pivot(host,at)
	var item := WorkshopItems.model(display,key)
	item.scale *= 0.30
	var tween: Tween = display.create_tween()
	tween.set_parallel().tween_property(display,"position:y",at.y+0.4,0.95)
	tween.tween_property(display,"rotation:y",TAU*0.4,0.95)
	tween.chain().tween_callback(display.queue_free)

func start_task(action: String, payload: Variant, seconds: float, pose: String) -> void:
	if not task.is_empty() or host.life.blocked(host):
		return
	stay = host.player.position
	task = {"action":action,"payload":payload,"time":seconds,"pose":pose,"hp":host.hp}
	if host.tactics != null:
		host.tactics.stop_guard()
	if action == "gather":
		var direction: Vector3 = payload.at-host.player.position
		if direction.slide(Vector3.UP).length_squared() > 0.03:
			host.player.rotation.y = host.heading(direction)
		host.play_sound("staff_air" if pose in ["tree","rock"] else "foot",stay)
	elif action in ["craft","build"]:
		host.play_sound("grip",stay)

func finish_task() -> void:
	var action: String = task.action
	var payload: Variant = task.payload
	var amount := int(task.get("amount",1))
	var at: Vector3 = task.get("at",stay)
	cancel_task()
	var result := ""
	match action:
		"gather": result = harvest(payload)
		"rest": result = host.life.rest(host,bool(payload))
		"craft": result = make(String(payload))
		"forge": result = host.frontier.action(String(payload))
		"production":
			var key := String(payload)
			result = production_problem(key,amount)
			if result.is_empty():
				var product: String = ("iron" if host.frontier.job == "iron" else "char") if key == "collect" else key
				result = host.frontier.action(key) if key in WorkshopItems.KILN else make(key,amount)
				if key not in ["char","iron"]:
					show_product(product,at)
					if not host.game_audio.play_accent("crafted"):
						host.play_sound("ward_catch",at)
				host.playtest.emit("production_commit",{"recipe":key,"quantity":amount})
		"build":
			result = host.frontier.action("build") if payload == "kiln" else host.life.pitch(host)
			refresh()
	host.notify(result,3.0)

func harvest(spot: Dictionary) -> String:
	if not ready(spot):
		return "这处资源还未恢复。"
	var kind: String = spot.kind
	var helper: int = host.frontier.support()
	var amount := 0
	var item := ""
	match kind:
		"tree":
			amount = (6 if helper == 3 else 4)+int(helper == 3 and host.life.gear.has("carry_frame"))
			item = "枝木"
			host.life.inventory[0] += amount
			resin += 1
		"rock":
			amount = (5 if helper == 2 else 3)+int(helper == 2 and host.life.gear.has("carry_frame"))
			item = "砾石"
			host.life.inventory[1] += amount
			if spot.at.z < -90:
				host.frontier.ores += 1
				item += "（另得铁矿 1）"
			if spot.at.z <= -162.0:
				quartz += 1
				item += "、石英 1"
			elif spot.at.z <= -115.0:
				shale += 1
				item += "、风页岩 1"
		"brush":
			amount = 3+(2 if helper == 1 else 0)+(1 if host.life.weather() == 2 else 0)
			item = "野草"
			host.life.inventory[2] += amount
		"berry":
			amount = [3,4,5,2][host.life.season()]
			item = "浆果"
			host.life.inventory[3] += amount
		"reed":
			amount = 2 if host.life.season() == 3 else 4
			item = "芦纤"
			reeds += amount
	depleted[spot.id] = host.life.day()+(2 if kind in ["tree","rock"] else 1)
	host.life.energy = maxf(0,host.life.energy-(4.0 if kind in ["tree","rock"] else 1.0))
	known[kind] = int(known.get(kind,0))+1
	counts.harvested += 1
	host.play_sound("mine_rock" if kind == "rock" else ("chop_tree" if kind == "tree" else "foot"),spot.at)
	host.effect(spot.at+Vector3.UP*0.48,Color("#ddc58f"),0.68,0.45)
	host.playtest.emit("valley_harvest",{"site":spot.id,"material":item,"amount":amount,"partner":helper})
	var receipt := "%s ×%d%s" % [item,amount," · 松脂 ×1" if kind == "tree" else ""]
	host.life.record("采集 "+receipt)
	refresh()
	return receipt

func make(key: String, quantity := 1) -> String:
	if key == "jade_seal":
		var problem := production_problem(key,1)
		if not problem.is_empty():
			return problem
		reeds -= 2
		resin -= 1
		host.jade_seals += 2
		host.life.record("刻制青玉契印 ×2")
		return "青玉契印 ×2 · 结契时按 N 切换"
	if key in ["carry_frame","pike_collar"]:
		return make_field_upgrade(key)
	if key == "axe":
		if host.life.gear.has("axe"):
			return "石斧已装入工具套。"
		if not host.frontier.spend(2,1):
			return "石斧需要枝木 2 和砾石 1。"
		host.life.gear.axe = true
		host.life.record("在手作台绑制石斧")
		return "石斧已装入工具套，可砍取赤叶树的枝材。"
	if key == "oilcloth":
		if host.life.gear.has("oilcloth"):
			return "已经装好防雨扎带。"
		if reeds < 4 or resin < 1:
			return "防雨扎带需要芦纤 4 与松脂 1。"
		reeds -= 4
		resin -= 1
		host.life.gear.oilcloth = true
		host.life.record("用松脂与芦纤绑成防雨扎带")
		return "防雨扎带完成 · 雨雪中藤索的射程恢复一部分。"
	if key == "pick":
		return host.frontier.action("pick")
	var result: String = host.life.make(host,key,quantity)
	if host.tactics != null and host.life.gear.has(key):
		host.tactics.select_new(key)
	return result

func make_field_upgrade(key: String) -> String:
	var bench := nearest_station(host.player.position)
	if bench.get("kind","") != "bench":
		return "靠近驿火的手作台再加工。"
	if host.life.gear.has(key):
		return "这件装备已经制成。"
	var pike := key == "pike_collar"
	var region := int(bench.get("region",-1))
	if region < (5 if pike else 4):
		return "到鉴湖泽或建木的手作台精磨石英。" if pike else "到丹穴的手作台组装驮材架。"
	if pike:
		if quartz < 1 or host.frontier.ores < 1 or not host.life.gear.has("pike"):
			return "需要长枪、石英 1 和铁矿 1。可在鉴湖泽岩脉采到后两种材料。"
		quartz -= 1
		host.frontier.ores -= 1
	else:
		if shale < 1 or not host.frontier.spend(2,2):
			return "需要风页岩 1、枝木 2、砾石 2。可在丹穴山坡采掘。"
		shale -= 1
	host.life.gear[key] = true
	var receipt := "稳枪箍制成 · 成功格挡后用 U 反刺，收枪更快。" if pike else "驮材架制成 · 骑乘消耗降低，伙伴协采重料时额外运回一份。"
	host.life.record(receipt)
	host.playtest.emit("field_upgrade",{"upgrade":key,"region":region,"day":host.life.day()})
	return receipt

func commission() -> String:
	if not assigned.is_empty():
		return "现有委托需先在储箱旁结算。"
	var ally: int = host.frontier.support()
	if ally not in [0,1,2,3,4,5]:
		return "让同行异兽来到手作台附近。"
	if host.life.inventory[3] < 1:
		return "同行作业需准备浆果 1。"
	if not host.frontier.at_workshop() and host.frontier.workshop.is_empty():
		return "先在营火旁砌炉，给作业产物留一个储箱。"
	var material: String = ["枝木","野草","砾石","枝木","芦纤","铁矿"][ally]
	var source: String = ["tree","brush","rock","tree","reed","rock"][ally]
	var found: Dictionary = {}
	var gap := 26.0
	for spot in sites:
		var distance: float = host.player.position.distance_to(spot.at)
		if spot.kind == source and (ally != 5 or spot.at.z < -90) and distance < gap and ready(spot):
			found = spot
			gap = distance
	if found.is_empty():
		return "附近没有已恢复的"+LABELS[source]+"。"
	host.life.inventory[3] -= 1
	depleted[found.id] = host.life.day()+(2 if source in ["tree","rock"] else 1)
	var point: Vector3 = found.at
	assigned = {"kind":material,"amount":3 if ally != 5 else 2,"owner":ally,"ready":host.life.minute+105.0,"at":[point.x,point.z],"site":found.id}
	work_departure = 2.8
	counts.commissioned += 1
	host.playtest.emit("valley_work",{"phase":"assigned","species":ally,"material":material,"ready":assigned.ready,"site":assigned.site})
	return "已安排%s协作 · 稍后到储箱领取%s" % [Beast.NAMES[ally],material]

func partner_work_point() -> Vector3:
	if work_departure <= 0.0 or assigned.is_empty() or host.active != int(assigned.owner):
		return Vector3.INF
	return Land.ground(float(assigned.at[0]),float(assigned.at[1]))

func claim_work() -> String:
	if assigned.is_empty() or host.life.minute < float(assigned.ready):
		return "目前没有可领取的协作产物。"
	var kind: String = assigned.kind
	var amount: int = int(assigned.amount)
	var index: int = host.life.MATERIALS.find(kind)
	if index >= 0:
		host.life.inventory[index] += amount
	elif kind == "芦纤":
		reeds += amount
	else:
		host.frontier.ores += amount
	assigned.clear()
	host.life.record("从储箱领取伙伴采集的 "+kind)
	return "%s ×%d 已放入行囊" % [kind,amount]

func update_wildlife() -> void:
	var at: Vector3 = host.player.position
	for index in range(TERRITORIES.size()):
		var id: int = host.SPAWNS.size()+index
		var home: Vector3 = TERRITORIES[index][1]
		var gap := at.distance_to(Land.grounded(home))
		var current = residents.get(id)
		if is_instance_valid(current):
			if gap > 49.0 and current != host.target and current.move_age < 0.0:
				host.beasts.erase(current)
				current.queue_free()
				residents.erase(id)
			continue
		if gap > 32.0 or host.life.day() < int(wildlife_rest.get(str(id),0)):
			continue
		if not suited(Land.grounded(home)):
			continue
		host.claimed.erase(id)
		residents[id] = host.spawn_wild(id,int(TERRITORIES[index][0]),home)

func retire(id: int) -> void:
	if id < host.SPAWNS.size():
		return
	residents.erase(id)
	wildlife_rest[str(id)] = host.life.day()+3


