extends "res://frontier_showcase.gd"

const Space = preload("res://combat_space.gd")

const Habitat = preload("res://habitat.gd")
const OPENING := [
	["wait",1.2],["gather","0-0"],["gather","0-1"],["gather","0-2"],["gather","0-3"],
	["recipe","staff"],["station",["bench","station_make_axe"]],["tree",0],
	["source","reed/0"],["station",["bench","station_make_oilcloth"]],["recipe","sling"],["recipe","bracer"],
	["page",&"equipment"],["wait",1.3],["click",&"resume"],["staff",0],
	["station",["bed","station_sleep"]],["station",["bed","station_sleep"]],["trace",0],["fox",0],
	["return",0],["station",["bed","station_sleep"]],["station",["bed","station_sleep"]],
	["gather","0-0"],["gather","0-1"],["station",["bench","station_make_pick"]],["source","patch/0/1"],
	["walk",Land.START],["build","station_kiln"],["station",["bench","station_commission"]],
	["ore",0],["station",["bed","station_sleep"]],["station",["box","station_claim"]],
	["station",["kiln","station_char"]],["station",["bed","station_sleep"]],["station",["kiln","station_collect"]],
	["station",["kiln","station_iron"]],["station",["bed","station_sleep"]],["station",["kiln","station_collect"]],
	["station",["kiln","station_pike"]],["wait",1.5],["key",KEY_F5]
]
var short := "--valley-showcase" in OS.get_cmdline_user_args()
var work_step := -1
var saved_amount := 0
var selected_tree := ""
var field_trip := {}
var field_site := ""
var field_skips := {}
var field_resting := false
var field_return := Vector3.INF
var field_dismounted := false
var opening_report := 0.0
var field_leg_key := ""
var field_clock := 0.0

func fox(game: Node3D) -> Vector3:
	if clock > opening_report and not game.party.has(0):
		opening_report = clock+4.0
		var animal := actor(game,0)
		if is_instance_valid(animal):
			var gap: float = animal.position.distance_to(game.player.position)
			print("V07 FIRST FOX at=%s animal=%s gap=%.2f hp=%.1f stall=%.2f intent=%s recovery=%.2f age=%.2f" % [
				game.player.position,animal.position,gap,animal.hp,animal.wild_blocked,animal.wild_intent,animal.recovery,animal.move_age])
	return super.fox(game)

func update(game: Node3D, delta: float) -> Vector3:
	if expansion == null or game.pages.current in [&"failure",&"complete"]:
		return super.update(game,delta)
	if game.seals.has(6) and game.finale_time <= 0.0 and complete_time <= 0.0:
		game.framing.report()
	var region := int({43:4,49:5}.get(expansion.stage,0))
	var leg := int(field_trip.get(region,0))
	if region == 4 and leg == 3:
		expansion.elapsed += delta
		var index := 6
		var destination: Vector3 = game.Journey.TRACES[index]
		var gap := Space.flat(destination-game.player.position).length()
		expansion.face(destination,delta,1.8)
		if expansion.elapsed >= chapter_report:
			chapter_report = expansion.elapsed+5.0
			print("V06 FIELD TRACE %d gap=%.2f at=%s mounted=%s" % [index,gap,game.player.position,game.mounted])
		if gap > 1.8:
			return avoid_on_route(game,walk_fox(game,destination,1.5))
		return expansion.inspect_trace(index,44,delta)
	if region == 0 or leg == 3:
		return super.update(game,delta)
	if not field_return.is_finite():
		field_return = game.player.position
		field_dismounted = game.mounted
	var leg_key := "%d-%d" % [region,leg]
	if leg_key != field_leg_key:
		field_leg_key = leg_key
		field_clock = 0.0
	clock += delta
	field_clock += delta
	if field_clock > 52.0:
		fail(game,"Regional work route timed out: %d, leg=%d at %s" % [region,leg,game.player.position])
		return Vector3.ZERO
	if game.boarding():
		return Vector3.ZERO
	if leg == 2:
		if not game.mounted and Space.flat(field_return-game.player.position).length() > 1.30:
			return walk_fox(game,field_return,1.15)
		if field_dismounted and not game.mounted:
			if game.boarding_plan(true).has("problem"):
				return walk_fox(game,game.companion.position,1.68)
			key(game,KEY_R)
			return Vector3.ZERO
		field_trip[region] = 3
		field_skips.clear()
		field_return = Vector3.INF
		clock = 0.0
		return super.update(game,delta)
	if game.mounted:
		if game.boarding_plan(false).has("problem"):
			return Vector3(0,0,0.7)
		key(game,KEY_R)
		return Vector3.ZERO
	if leg == 0 and (field_resting or game.life.energy < 18.0):
		field_resting = true
		var rest_phase := phase
		var rest_step := station_work(game,"bed",&"station_rest",region)
		if phase != rest_phase:
			field_resting = false
			print("V07 FIELD REST region=%d energy=%.2f" % [region,game.life.energy])
			if game.life.energy < 7.0:
				fail(game,"Rest at the regional bed was interrupted")
		return rest_step
	var old_phase := phase
	var result := Vector3.ZERO
	if field_trip.get(region,0) == 0:
		if work_step == phase and game.habitat.counts.harvested == saved_amount and game.habitat.task.is_empty() and clock > 1.9:
			print("V07 FIELD CHANGE SITE %s · %s" % [field_site,game.toast_message])
			field_skips[field_site] = true
			field_site = ""
			work_step = -1
		if field_site.is_empty():
			var best := INF
			for spot in game.habitat.sites:
				if spot.kind != "rock" or field_skips.has(spot.id) or not game.habitat.ready(spot):
					continue
				if spot.at.z > (-162.0 if region == 5 else -115.0) or (region == 4 and spot.at.z <= -162.0) or (region == 5 and spot.at.z < -197.0):
					continue
				var distance: float = game.player.position.distance_to(spot.at)
				for wild in game.beasts:
					if wild.wild_engaged or wild.kind in [2,3,4]:
						distance += maxf(0.0,8.8-spot.at.distance_to(wild.position))*2.6
				if distance < best:
					best = distance
					field_site = spot.id
		result = collect_source(game,field_site)
	else:
		var gear := "carry_frame" if region == 4 else "pike_collar"
		result = station_work(game,"bench",StringName("station_make_"+gear),region)
		if phase != old_phase and not game.life.gear.has(gear):
			fail(game,"区域装备未制成 "+gear+" · "+game.toast_message)
	if phase != old_phase:
		field_trip[region] = int(field_trip.get(region,0))+1
		field_site = ""
	return result

func route_steps() -> Array:
	var steps := OPENING.duplicate()
	if short:
		steps.append_array([["page",&"life"],["wait",1.1],["click",&"trail"],["wait",2.0],["short_done",0]])
	else:
		steps.append_array([["gather","0-3"],["key",KEY_X],["counter",0],["chapter",0]])
	return steps

func extra_step(game: Node3D, step: Array) -> Vector3:
	if clock > 55.0:
		fail(game,"山野步骤超时 %s · %s" % [step,game.player.position])
		return Vector3.ZERO
	match step[0]:
		"counter":
			if clock > 18.0 and counter_state == 0:
				next(game,"left_the_optional_redleaf_encounter")
				return Vector3.ZERO
			return super.extra_step(game,step)
		"recipe":
			return page_work(game,&"craft",StringName("station_make_"+step[1]))
		"build":
			return page_work(game,&"construction",StringName(step[1]))
		"station":
			return station_work(game,step[1][0],StringName(step[1][1]))
		"source":
			return collect_source(game,step[1])
		"tree":
			if selected_tree == "":
				var best := INF
				for spot in game.habitat.sites:
					if spot.kind != "tree" or not game.habitat.ready(spot) or spot.at.z < 5.0:
						continue
					var distance: float = game.player.position.distance_to(spot.at)
					if distance < best:
						selected_tree = spot.id
						best = distance
			return collect_source(game,selected_tree)
		"staff":
			if game.tactics.weapon != "staff":
				key(game,KEY_B)
			field_phase = 4
			next(game,"walk_with_staff")
		"short_done":
			if not game.life.gear.has("pike") or game.habitat.counts.harvested < 3 or not game.party.has(0):
				fail(game,"山野环路缺少枪头、真实采收或结契")
			else:
				print("VALLEY CAPTURE PASS sites=%d residents=%d work=%s" % [game.habitat.sites.size(),game.habitat.residents.size(),game.habitat.counts])
				game.get_tree().quit()
		_:
			return super.extra_step(game,step)
	return Vector3.ZERO

func page_work(game: Node3D, page: StringName, action: StringName) -> Vector3:
	if work_step == phase:
		return end_work(game,action)
	if game.pages.current != page:
		game.open_page(page)
		return Vector3.ZERO
	if clock >= 0.40:
		click(game,action)
		work_step = phase
		clock = 0.0
	return Vector3.ZERO

func station_work(game: Node3D, kind: String, action: StringName, region := 0) -> Vector3:
	if work_step == phase:
		return end_work(game,action)
	var page := StringName("site_"+kind)
	if game.pages.current == page:
		if clock > 0.68:
			click(game,action)
			work_step = phase
			clock = 0.0
		return Vector3.ZERO
	var at := Vector3.INF
	if kind in ["box","kiln"]:
		at = game.frontier.anchored()+Vector3(0.94,0,-0.27) if kind == "box" else game.frontier.anchored()
	else:
		for station in game.habitat.stations:
			if station.kind == kind and station.region == region:
				at = station.node.global_position
				break
	if not at.is_finite():
		fail(game,"3D 工位缺失 "+kind)
		return Vector3.ZERO
	var closest: Dictionary = game.habitat.nearest_station(game.player.position)
	if closest.get("kind","") == kind and game.player.position.distance_to(at) < 1.23:
		key(game,KEY_E)
		clock = 0.0
		return Vector3.ZERO
	return walk_fox(game,at,0.34)

func end_work(game: Node3D, action: StringName) -> Vector3:
	if not game.habitat.task.is_empty() or clock < 0.75:
		return Vector3.ZERO
	if action == &"station_kiln" and not game.frontier.at_workshop():
		fail(game,"土炉搭建失败")
		return Vector3.ZERO
	if action == &"station_pike" and not game.life.gear.has("pike"):
		fail(game,"生产路线缺少枪头")
		return Vector3.ZERO
	if game.paused:
		click(game,&"resume")
	next(game,String(action))
	return Vector3.ZERO

func collect_source(game: Node3D, id: String) -> Vector3:
	if work_step == phase:
		if game.habitat.counts.harvested > saved_amount:
			next(game,"habitat_"+id.replace("/","_"))
		elif game.habitat.task.is_empty() and clock > 2.2:
			fail(game,"资源未入袋 "+id)
		return Vector3.ZERO
	for spot in game.habitat.sites:
		if spot.id != id:
			continue
		var active: Dictionary = game.habitat.nearest_site(game.player.position)
		if active.get("id","") == id and game.player.position.distance_to(spot.at) < 2.05:
			saved_amount = game.habitat.counts.harvested
			key(game,KEY_C)
			work_step = phase
			clock = 0.0
			return Vector3.ZERO
		return walk_fox(game,spot.at,0.55)
	fail(game,"资源点缺失 "+id)
	return Vector3.ZERO

