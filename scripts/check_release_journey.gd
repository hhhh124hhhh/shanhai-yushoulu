extends "res://scripts/record_creator_journey.gd"

const RedleafRoad := [Vector2(-13,-22),Vector2(-23,-24),Vector2(-28,-20.4)]
const TinglanRoad := [Vector2(-21,-24),Vector2(-20,-28.5),Vector2(-20,-33.2),Vector2(-18,-37),Vector2(-14,-40),Vector2(-7,-43),Vector2(1,-43),Vector2(11,-44.5),Vector2(14,-49),Vector2(9,-62),Vector2(12,-65),Vector2(23,-64),Vector2(30,-60),Vector2(32.8,-54)]
const GuixuRoad := [Vector2(31,-62),Vector2(32,-73),Vector2(23,-80),Vector2(15,-82)]
const DanxueRoad := [Vector2(12,-109),Vector2(19,-120),Vector2(24,-135.4)]
const JianhuRoad := [Vector2(24,-149),Vector2(19,-158),Vector2(0,-164),Vector2(-18,-169),Vector2(-24,-174.4)]
const JianmuRoad := [Vector2(-13,-185),Vector2(-3,-197),Vector2(2,-206),Vector2(1,-216)]
const Terrain = preload("res://valley_topography.gd")
const CollisionSpace = preload("res://combat_space.gd")
var evidence := ""

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--evidence="):
			evidence = arg.trim_prefix("--evidence=")
	if not evidence.is_empty():
		DirAccess.make_dir_recursive_absolute(evidence)
	if "--continue-release-journey" not in OS.get_cmdline_user_args():
		await super._run()
		return
	await open_title()
	if not await choose(&"continue"):
		quit(2)
		return
	game = current_scene
	if not check(game.life.profile.name == "逐火" and game.opening != null and game.opening.departed,"Continue loads the traveler created by this route"):
		quit(2)
		return
	await report()

func report() -> void:
	if failed:
		await super.report()
		return
	for stage in [[1,RedleafRoad],[2,TinglanRoad],[3,GuixuRoad],[4,DanxueRoad],[5,JianhuRoad],[6,JianmuRoad]]:
		var region: int = stage[0]
		if game.seals.has(region):
			continue
		if not await travel(stage[1]):
			break
		if region == 3:
			for feed_index in 3:
				await key(KEY_T)
		if region in [3,6] and not await fight_gate(8 if region == 3 else 21):
			break
		var fire: Vector3 = L.SHRINES[region]
		if game.nearby_shrine() != region and not await travel([Vector2(fire.x,fire.z+3.85)]):
			break
		await key(KEY_E)
		if not check(game.seals.has(region),"lights "+L.REGIONS[region]+" in the same new journey"):
			break
		if region != 6:
			await witness(region)
		if region == 3:
			if not await choose(&"resume"):
				break
		elif region == 6:
			await ticks(235)
			check(game.pages.current == &"complete" and game.seals.size() == 7,"new journey reaches the final chapter with seven lit fires")
			await witness(region)
	if not failed:
		var data = JSON.parse_string(FileAccess.get_file_as_string(game.save_path()))
		check(data is Dictionary and data.get("life",{}).get("profile",{}).get("name","") == "逐火" and data.get("seals",[]).size() == 7,"one saved traveler owns the completed chapter")
	print("RELEASE JOURNEY checks=",checks," passed=",not failed)
	quit(int(failed))

func witness(region: int) -> void:
	if evidence.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var path := evidence.path_join("wayfire-%d.png" % region)
	check(root.get_texture().get_image().save_png(path) == OK,"captures rendered wayfire %d" % region)

func travel(points: Array) -> bool:
	for point: Vector2 in points:
		var goal := L.ground(point.x,point.y)
		var stalls := 0
		var best := INF
		var side := 1.0
		for attempt in 220:
			var gap := range_to(goal)
			if gap < 0.81:
				break
			if game.paused:
				return check(false,"journey interrupted at %s (%s)" % [game.player.position,game.pages.current])
			if gap < best-0.12:
				stalls = 0
				best = gap
			else:
				stalls += 1
			if stalls == 6:
				await detour(goal)
				if range_to(goal) < gap-0.2:
					stalls = 0
					continue
			var offset: Vector3 = goal-game.player.position
			if stalls > 5:
				offset = offset.rotated(Vector3.UP,side*minf(1.75,0.65+0.08*stalls))
			if stalls > 28:
				side *= -1.0
				stalls = 6
			await steer(offset,8 if gap > 2.0 else 4)
		if not check(range_to(goal) < 0.81,"ordinary movement reaches %s from %s" % [point,game.player.position]):
			return false
	return true

func detour(goal: Vector3) -> void:
	var at: Vector3 = game.player.position
	var start := Vector2i(roundi(at.x),roundi(at.z))
	var finish := Vector2i(roundi(goal.x),roundi(goal.z))
	var corner := start.min(finish)-Vector2i(11,11)
	var limit := start.max(finish)+Vector2i(12,12)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(corner,limit-corner)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x in range(corner.x,limit.x):
		for z in range(corner.y,limit.y):
			var position := L.ground(x,z)
			if Terrain.depth(position,L) > 0.38 or not CollisionSpace.clear(position,CollisionSpace.WALK_RADIUS+0.15,game.spatial_obstacles):
				grid.set_point_solid(Vector2i(x,z))
	grid.set_point_solid(start,false)
	var path := grid.get_id_path(start,finish,true)
	for i in range(1,mini(path.size(),15)):
		var step := L.ground(path[i].x,path[i].y)
		for attempt in 8:
			if range_to(step) < 0.56 or game.paused:
				break
			await steer(step-game.player.position,6)
		if range_to(step) >= 0.72 or game.paused:
			break

func fight_gate(id: int) -> bool:
	for attempt in 700:
		if game.claimed.has(id):
			return check(true,"defeats or bonds gate beast %d using input" % id)
		if game.paused:
			return check(false,"gate encounter %d ended on %s" % [id,game.pages.current])
		var boss: Node3D
		for actor in game.beasts:
			if actor.id == id:
				boss = actor
				break
		if not is_instance_valid(boss):
			break
		var direct: Vector3 = boss.position-game.player.position
		var gap := range_to(boss.position)
		if game.hp < 48.0 and game.fruit > 0:
			await key(KEY_T)
		elif (boss.windup > 0.06 and boss.windup < 0.26 or (id == 21 and game.expedition.trial_delay > 0.0 and game.expedition.trial_delay < 0.28)) and game.dodge_cd <= 0.0:
			await steer(direct.cross(Vector3.UP),4)
			await key(KEY_SPACE)
		elif gap > 5.0 and gap < 10.0 and game.skill_cd <= 0.0 and game.active >= 0:
			await key(KEY_F)
		elif gap > 2.8:
			await steer(direct,6)
		elif game.skill_cd <= 0.0 and game.active >= 0:
			await key(KEY_F)
		elif game.attack_cd <= 0.0 and game.combat.staff_age < 0.0:
			await key(KEY_J)
		else:
			await ticks(5)
	return check(false,"gate encounter %d did not finish" % id)
