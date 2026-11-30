extends "res://world_depth_showcase.gd"

const Expansion = preload("res://expansion_showcase.gd")
const Frontier = preload("res://frontier.gd")
const PRODUCTION_ROUTE := [
	["return",0],["dawn",0],["gather","0-0"],["gather","0-1"],["walk",Land.START],
	["page",&"life"],["click",&"life_workshop"],["wait",0.65],["click",&"life_work_pick"],
	["wait",0.7],["click",&"life_work_build"],["wait",1.0],["click",&"life"],
	["click",&"resume"],["dawn",0],
	["gather","0-0"],["gather","0-1"],["ore",0],["wait",1.0],["walk",Land.START],
	["page",&"life"],["click",&"life_workshop"],["click",&"life_work_char"],["wait",1.1],
	["click",&"life"],["click",&"life_sleep"],["click",&"life_workshop"],["click",&"life_work_collect"],
	["wait",0.9],["click",&"life_work_iron"],["wait",1.2],["click",&"life"],["click",&"life_sleep"],
	["click",&"life_workshop"],["click",&"life_work_collect"],["wait",0.8],
	["click",&"life_work_pike"],["wait",2.2],["click",&"life"],["click",&"resume"],["key",KEY_F5],
	["gather","0-3"],["key",KEY_X],["trace",0],["counter",0],["chapter",0]
]

var expansion: Expansion
var counter_state := 0
var strategy_hp := 0.0
var shot_count := 0
var complete_time := 0.0
var sleep_day := -1
var sleep_action_at := 0.0
var guardian_engaged := false
var boss_report := 0.0
var retry_wait := 0.0
var retries := 0
var south_detour := 0
var chapter_report := 0.0
var queued_resume := "--frontier-resume" in OS.get_cmdline_user_args()
var resume_clock := 0.0

func route_steps() -> Array:
	var steps := DEPTH_ROUTE.slice(0,DEPTH_ROUTE.find(["team",0]))
	steps.append_array(PRODUCTION_ROUTE)
	return steps

func update(game: Node3D, delta: float) -> Vector3:
	if expansion == null and queued_resume:
		resume_clock += delta
		if resume_clock < 2.5 or game.preparing_camera:
			return Vector3.ZERO
		if not game.has_saved or not game.seals.has(5):
			fail(game,"续拍需要原实机在鉴湖泽台保存的存档")
			return Vector3.ZERO
		click(game,&"continue")
		expansion = Expansion.new()
		expansion.start(game)
		expansion.go(51)
		marker(game,"resume_recorded_checkpoint")
		return Vector3.ZERO
	if expansion == null:
		return super.update(game,delta)
	if game.pages.current == &"failure":
		retry_wait += delta
		if retry_wait > 1.65:
			if retries >= 2:
				fail(game,"章节推进失败 · 阶段 %d，位置 %s" % [expansion.stage,game.player.position])
				return Vector3.ZERO
			retries += 1
			retry_wait = 0.0
			south_detour = 0
			click(game,&"retry")
			marker(game,"retry_at_last_fire")
		return Vector3.ZERO
	if complete_time > 0.0:
		complete_time -= delta
		if complete_time <= 0.0:
			print("FRONTIER PASS traveler=%s retained_gear=%s seals=%s party=%s" % [game.life.profile.name,game.life.gear.keys(),game.seals.keys(),game.party.keys()])
			game.get_tree().quit()
		return Vector3(0,0,0.42) if complete_time > 3.2 else Vector3.ZERO
	if game.seals.has(6) and game.finale_time <= 0.0:
		if game.paused:
			game.resume_play()
		game.save_game(false,"frontier_postgame")
		marker(game,"jianmu_free_roam")
		complete_time = 5.0
		return Vector3(0,0,0.42)
	if game.pages.current == &"complete":
		game.resume_play()
		return Vector3.ZERO
	expansion.testing = false
	if expansion.stage == 16 and not game.victory:
		return guardian(game,delta)
	if expansion.stage == 55 and not game.party.has(5) and not game.claimed.has(21):
		return final_trial(game,delta)
	if expansion.stage == 43 and south_detour < 2:
		expansion.elapsed += delta
		if expansion.elapsed > 120.0:
			fail(game,"无法接近丹穴兽迹")
			return Vector3.ZERO
		var destination: Vector3 = [Vector3(25,0,-127),Vector3(15,0,-122)][south_detour]
		if expansion.flat_distance(destination) < 1.8:
			south_detour += 1
		else:
			return avoid_on_route(game,expansion.follow_path(destination,delta))
	if expansion.elapsed > chapter_report and expansion.stage >= 42:
		chapter_report = expansion.elapsed+6.0
		print("FRONTIER SOUTH t=%.2f stage=%d hp=%.1f pos=%s" % [expansion.elapsed,expansion.stage,game.hp,game.player.position])
	var direction := expansion.update(delta)
	return avoid_on_route(game,direction) if expansion.stage in [43,45,47,49,51,52,53,54] else direction

func extra_step(game: Node3D, step: Array) -> Vector3:
	if clock > 65.0:
		fail(game,"成长路线停在 %s · 位置 %s" % [step,game.player.position])
		return Vector3.ZERO
	match step[0]:
		"dawn":
			if sleep_day < 0:
				sleep_day = game.life.day()
				game.open_page(&"life")
			if clock < sleep_action_at:
				return Vector3.ZERO
			if game.life.day() > sleep_day:
				click(game,&"resume")
				next(game,"rest_to_dawn")
				sleep_day = -1
				sleep_action_at = 0.0
			else:
				click(game,&"life_sleep")
				sleep_action_at = clock+0.55
		"return":
			if game.boarding():
				return Vector3.ZERO
			if game.mounted:
				if game.boarding_plan(false).has("problem"):
					return Vector3(0,0,0.7)
				key(game,KEY_R)
				return Vector3.ZERO
			if game.player.position.distance_to(Land.grounded(Land.START)) < 2.1:
				for i in range(3):
					if game.studies.order(0) == game.Studies.Order.FOLLOW:
						break
					key(game,KEY_V)
				next(game,"retreat_to_produce")
				return Vector3.ZERO
			return walk_fox(game,Land.START,1.3)
		"ore":
			var destination: Vector3 = Frontier.ORE_SITES[step[1]]
			if game.frontier.ore_site() == step[1]:
				var before: int = game.frontier.ores
				key(game,KEY_C)
				if game.frontier.ores <= before:
					fail(game,"石镐采矿未得到铁矿")
				next(game,"iron_mine")
				return Vector3.ZERO
			return walk_fox(game,destination,1.0)
		"trace":
			var at: Vector3 = game.Journey.TRACES[0]
			if game.journey.trail_notes.has(0):
				next(game,"first_trail")
				return Vector3.ZERO
			if game.player.position.distance_to(Land.grounded(at)) < 1.8:
				key(game,KEY_E)
				return Vector3.ZERO
			return walk_fox(game,at,0.42)
		"counter":
			return counter(game)
		"chapter":
			if game.tactics.weapon == "sling":
				key(game,KEY_B)
			expansion = Expansion.new()
			expansion.start(game)
			expansion.go(2)
			marker(game,"original_chapters")
	return Vector3.ZERO

func walk(game: Node3D, destination: Vector3, radius: float) -> Vector3:
	if clock > 16.0:
		fail(game,"未能抵达或采集 %s，位置 %s，日期 %d" % [route_steps()[phase],game.player.position,game.life.day()+1])
		return Vector3.ZERO
	return super.walk(game,destination,radius)

func avoid_on_route(game: Node3D, direction: Vector3) -> Vector3:
	if not is_instance_valid(game.target) or game.dodge_cd > 0.0 or direction.length_squared() < 0.01:
		return direction
	var wild: Node3D = game.target
	if wild.windup > 0.0 and wild.windup < 0.22 and game.player.position.distance_to(wild.position) < 5.2:
		var side := direction.cross(Vector3.UP)
		if side.dot(game.player.position-wild.position) < 0.0:
			side = -side
		key(game,KEY_SPACE)
		game.dodge_dir = (direction+side*0.7).normalized()
	return direction

func guardian(game: Node3D, delta: float) -> Vector3:
	expansion.elapsed += delta
	var foe := actor(game,8)
	if foe == null or expansion.elapsed > 133.0:
		fail(game,"守兽实战卡住，位置 %s" % game.player.position)
		return Vector3.ZERO
	if not guardian_engaged:
		guardian_engaged = true
		marker(game,"guardian_pike_and_fox")
	var aimed := facing(game,foe)
	var gap := aimed.length()
	if expansion.elapsed >= boss_report:
		boss_report = expansion.elapsed+6.0
		print("FRONTIER GUARDIAN t=%.2f gap=%.2f player=%.1f beast=%.1f recovery=%.2f at=%s partner=%s" % [expansion.elapsed,gap,game.hp,foe.hp,foe.recovery,game.player.position,game.companion.position])
	if game.dodge_time > 0.0 or game.frontier.strike_time > 0.0:
		return Vector3.ZERO
	if gap < 6.4 and foe.windup > 0.0 and foe.windup < 0.19 and game.dodge_cd <= 0.0:
		key(game,KEY_SPACE)
		game.dodge_dir = aimed.normalized().cross(Vector3.UP) if game.player.position.x < 1.0 else -aimed.normalized().cross(Vector3.UP)
		return Vector3.ZERO
	if gap <= 7.0 and game.target == foe and game.skill_cd <= 0.0 and game.companion.move_age < 0.0:
		key(game,KEY_F)
	if gap > 4.25:
		return expansion.follow_path(foe.position,delta)
	if game.frontier.strike_cd <= 0.0 and game.life.energy >= 17.0 and (foe.move_age < 0.0 or foe.recovery > 0.0):
		key(game,KEY_U)
		return Vector3.ZERO
	if gap > 2.8:
		return walk_fox(game,foe.position,2.6)
	if foe.move_age < 0.0 and game.attack_cd <= 0.0:
		key(game,KEY_J)
	return Vector3.ZERO

func final_trial(game: Node3D, delta: float) -> Vector3:
	expansion.elapsed += delta
	var foe := actor(game,21)
	if foe == null or expansion.elapsed >= 205.0:
		fail(game,"建木试炼超时 · "+str(game.player.position))
		return Vector3.ZERO
	if game.boarding():
		return Vector3.ZERO
	if game.mounted:
		key(game,KEY_R)
		return Vector3(0,0,0.48) if not game.boarding() else Vector3.ZERO
	var aimed := facing(game,foe)
	var gap := aimed.length()
	if expansion.elapsed > chapter_report:
		chapter_report = expansion.elapsed+4.0
		print("FRONTIER TRIAL t=%.2f gap=%.2f player=%.1f beast=%.1f aim=%s at=%s" % [expansion.elapsed,gap,game.hp,foe.hp,game.target == foe,game.player.position])
	if game.dodge_time > 0.0 or game.frontier.strike_time > 0.0:
		return Vector3.ZERO
	var threshold: float = game.Beast.HEALTH[foe.kind]*0.43
	if foe.hp <= threshold and game.target == foe and game.Interactions.bond_problem(game).is_empty():
		key(game,KEY_E)
		return Vector3.ZERO
	if gap < 5.4 and foe.windup > 0.0 and foe.windup < 0.2 and game.dodge_cd <= 0.0:
		key(game,KEY_SPACE)
		game.dodge_dir = aimed.normalized().cross(Vector3.UP)
		return Vector3.ZERO
	if foe.hp > threshold and gap < 7.5 and game.target == foe and game.skill_cd <= 0.0:
		key(game,KEY_F)
	if gap > 4.05 or foe.hp <= threshold:
		return walk_fox(game,foe.position,2.5)
	if foe.hp > threshold and game.frontier.strike_cd <= 0.0 and game.life.energy >= 14.0:
		key(game,KEY_U)
	elif gap < 3.1 and game.attack_cd <= 0.0:
		key(game,KEY_J)
	return Vector3.ZERO

func counter(game: Node3D) -> Vector3:
	if not game.life.gear.has("pike"):
		fail(game,"土炉成长未制成枪头")
		return Vector3.ZERO
	var wild := actor(game,1)
	if wild == null:
		fail(game,"远程异兽不在世界中")
		return Vector3.ZERO
	var aimed := facing(game,wild)
	var distance := aimed.length()
	match counter_state:
		0:
			if distance < 6.3 and not game.frontier.casts.has(wild.id):
				return walk_fox(game,game.player.position-aimed.normalized()*4.2,0.4)
			if distance > 8.0:
				return walk_fox(game,wild.position,7.4)
			if game.tactics.weapon != "sling":
				key(game,KEY_B)
			if game.tactics.shot_time <= 0.0 and game.tactics.shots.is_empty():
				key(game,KEY_J)
			if game.frontier.casts.has(wild.id):
				counter_state = 1
				strategy_hp = game.hp
				shot_count = game.frontier.wild_shots
				marker(game,"enemy_telegraph")
		1:
			if game.frontier.wild_shots == shot_count or not game.frontier.missiles.is_empty():
				return aimed.normalized().cross(Vector3.UP)
			if game.hp < strategy_hp:
				fail(game,"横移没有避开投射物")
				return Vector3.ZERO
			counter_state = 2
			if game.tactics.weapon == "sling":
				key(game,KEY_B)
			marker(game,"sidestepped_volley")
		2:
			if game.frontier.thrusts > 0:
				marker(game,"pike_connects")
				next(game,"growth_route_proven")
			elif distance > 4.28:
				return walk_fox(game,wild.position,3.7)
			elif game.frontier.strike_cd <= 0.0:
				key(game,KEY_U)
	return Vector3.ZERO




