extends "res://world_life_showcase.gd"

const DEPTH_ROUTE := [
	["wait",1.2],["gather","0-0"],["wait",0.7],["gather","0-1"],["wait",0.8],
	["gather","0-2"],["wait",0.8],["gather","0-3"],["walk",Land.START],
	["page",&"life"],["wait",0.8],["click",&"life_make_staff"],["wait",0.8],
	["click",&"life_make_sling"],["wait",0.8],["click",&"life_make_bracer"],["wait",1.6],
	["click",&"life_sleep"],["wait",0.7],["click",&"life_sleep"],["wait",0.7],["click",&"resume"],
	["wait",1.8],["key",KEY_X],["page",&"life"],["click",&"life_sleep"],["wait",0.9],["click",&"resume"],
	["gather","0-1"],["wait",0.75],["fox",0],["wait",1.6],["team",0],
	["wait",1.4],["page",&"life"],["click",&"trail"],["wait",1.7],
	["note","先辨伏势，再用护臂接招。烛尾狐会接住这一下。"],
	["wait",3.0],["click",&"life"],["click",&"resume"],["key",KEY_F5],["wait",2.0],["finish",0]
]

var field_phase := 0
var stage_start := 0.0
var field_hits := 0
var first_guard := 0
var team_state := 0
var team_start := 0.0
var team_guard := 0
var team_follow := 0
var team_cast_at := -10.0
var team_attempts := 0
var guard_started := -5.0
var team_wild_id := 1
var debug_at := 0.0

func route_steps() -> Array:
	return DEPTH_ROUTE

func extra_step(game: Node3D, step: Array) -> Vector3:
	if step[0] == "team":
		return team(game)
	return Vector3.ZERO

func actor(game: Node3D, id: int) -> Node3D:
	for wild in game.beasts:
		if wild.id == id:
			return wild
	return null

func walk_fox(game: Node3D, destination: Vector3, radius: float) -> Vector3:
	var at: Vector3 = Land.grounded(game.player.position)
	var toward := (destination-at).slide(Vector3.UP)
	if toward.length() <= radius:
		return Vector3.ZERO
	var forward := toward.normalized()
	var best := Vector3.ZERO
	var best_score := -INF
	for angle in [0.0,0.52,-0.52,1.03,-1.03,1.53,-1.53]:
		var direction := forward.rotated(Vector3.UP,angle)
		var allowed: Vector3 = game.combat.player_move(at,at+direction*1.35,false)
		var displacement := (allowed-at).slide(Vector3.UP)
		var score := 0.60*forward.dot(displacement)+0.40*displacement.length()-absf(angle)*0.06
		if score > best_score:
			best_score = score
			best = direction
	return best*0.68

func facing(game: Node3D, wild: Node3D) -> Vector3:
	var direction: Vector3 = (wild.position-game.player.position).slide(Vector3.UP)
	if direction.length_squared() > 0.01:
		if game.combat.staff_age < 0.0:
			game.player.rotation.y = game.heading(direction)
		game.yaw = game.heading(direction)
		game.update_camera(0.0,true)
	return direction

func switch_phase(game: Node3D, trigger: String) -> void:
	field_phase += 1
	stage_start = clock
	marker(game,trigger)

func marker(game: Node3D, trigger: String) -> void:
	print("WORLD DEPTH STEP frame=%d %.2fs %s" % [Engine.get_process_frames(),elapsed,trigger])
	snapshot(game,trigger)

func fox(game: Node3D) -> Vector3:
	if field_phase >= 4:
		return super.fox(game)
	var wild := actor(game,0)
	if wild == null or game.paused or clock > 43.0:
		fail(game,"野外测试停在阶段 %d" % field_phase)
		return Vector3.ZERO
	var direction := facing(game,wild)
	var gap := direction.length()
	match field_phase:
		0:
			if gap > 9.2:
				return walk_fox(game,wild.position,8.5)
			key(game,KEY_Z)
			if game.tactics.known(0):
				key(game,KEY_B)
				switch_phase(game,"observe_fox")
		1:
			if game.tactics.hits > field_hits:
				switch_phase(game,"first_ranged_hit")
			elif game.tactics.shot_time <= 0.0 and game.tactics.shots.is_empty() and gap < 11.5:
				key(game,KEY_J)
				marker(game,"throw_stone")
		2:
			if game.tactics.deflections > first_guard:
				release_guard(game)
				switch_phase(game,"first_guard")
			else:
				return approach_guard(game,wild,gap)
		3:
			if clock-stage_start > 0.43:
				key(game,KEY_B)
				switch_phase(game,"switch_staff")
	return Vector3.ZERO

func approach_guard(game: Node3D, wild: Node3D, gap: float) -> Vector3:
	if elapsed >= debug_at:
		debug_at = elapsed+4.0
		print("DEPTH GUARD gap=%.2f age=%.2f hp=%.1f beast=%.1f energy=%.1f at=%s" % [gap,wild.move_age,game.hp,wild.hp,game.life.energy,game.player.position])
	if gap > 1.53 and (wild.move_age < 0.0 or wild.move_age < 0.22):
		return walk_fox(game,wild.position,1.35)
	if wild.move_age >= 0.0 and wild.move_age <= 0.49:
		var incoming: Vector3 = (wild.move_from-wild.move_end).slide(Vector3.UP)
		if incoming.length_squared() > 0.01:
			game.player.rotation.y = game.heading(incoming)
		brace_for(game,wild)
		return Vector3.ZERO
	if game.tactics.guard_holding:
		release_guard(game)
	return Vector3.ZERO

func brace_for(game: Node3D, wild: Node3D) -> void:
	if game.tactics.guard_holding and elapsed-guard_started > 0.45:
		release_guard(game)
	if not game.tactics.guard_holding and wild.move_age >= 0.31 and wild.move_age <= 0.48 and elapsed-guard_started > 0.7:
		key(game,KEY_H)
		guard_started = elapsed

func release_guard(game: Node3D) -> void:
	var event := InputEventKey.new()
	event.pressed = false
	event.physical_keycode = KEY_H
	game._input(event)

func team(game: Node3D) -> Vector3:
	var wild := actor(game,team_wild_id)
	if clock > 60.0 or game.pages.current == &"failure":
		fail(game,"伙伴实测卡在 %d，位置 %s" % [team_state,game.player.position])
		return Vector3.ZERO
	if wild == null and team_state < 4:
		fail(game,"第二只烛尾狐已离开")
		return Vector3.ZERO
	match team_state:
		0:
			if game.boarding():
				return Vector3.ZERO
			if game.mounted:
				if game.boarding_plan(false).has("problem"):
					return Vector3(0.4,0,0.7)
				key(game,KEY_R)
				return Vector3.ZERO
			for _i in range(3):
				if game.studies.order(0) == game.Studies.Order.FOLLOW:
					break
				key(game,KEY_V)
			team_follow = game.tactics.followups
			team_guard = game.tactics.deflections
			team_state += 1
			marker(game,"return_with_partner")
		1:
			var gap := facing(game,wild).length()
			if gap > 8.5:
				return walk_fox(game,wild.position,7.7)
			if game.tactics.weapon != "sling":
				key(game,KEY_B)
			if game.tactics.shot_time <= 0.0:
				team_start = wild.hp
				key(game,KEY_J)
				team_state += 1
		2:
			var gap := facing(game,wild).length()
			if wild.hp >= team_start and game.tactics.shot_time <= 0.0 and game.tactics.shots.is_empty():
				if gap > 8.5:
					return walk_fox(game,wild.position,7.7)
				key(game,KEY_J)
			if wild.hp < team_start:
				team_state += 1
		3:
			var gap := facing(game,wild).length()
			if game.tactics.followups > team_follow:
				team_state += 1
				team_start = clock
				marker(game,"partner_followup")
				return Vector3.ZERO
			if game.tactics.opening > 0.0 and game.tactics.deflections > team_guard and game.skill_cd <= 0.0:
				release_guard(game)
				var buddy_gap: float = game.companion.position.distance_to(wild.position)
				print("DEPTH TEAM CAST %d with companion %.2fm away" % [team_attempts,buddy_gap])
				key(game,KEY_F)
				team_cast_at = elapsed
				team_attempts += 1
				team_guard = game.tactics.deflections
				return Vector3.ZERO
			var since_cast := elapsed-team_cast_at
			if since_cast < 0.75:
				return Vector3.ZERO
			if since_cast < 2.45:
				var away: Vector3 = (game.player.position-wild.position).slide(Vector3.UP).normalized()
				var open_side := Vector3.RIGHT if team_attempts%2 == 1 else Vector3.BACK
				return (away*0.50+open_side*0.75).normalized()*0.74
			if game.skill_cd > 0.0:
				return Vector3.ZERO
			return approach_guard(game,wild,gap)
		4:
			if clock-team_start > 2.2:
				next(game,"field_loop_complete")
	return Vector3.ZERO
