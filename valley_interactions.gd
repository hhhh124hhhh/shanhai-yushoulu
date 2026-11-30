extends RefCounted

const Land = preload("res://landscape.gd")
const Space = preload("res://combat_space.gd")
const Beast = preload("res://beast.gd")

static func shrine_at(world: Node3D) -> int:
	var ground := Land.grounded(world.player.position)
	var extra := Space.WALK_RADIUS+1.1
	if world.mounted:
		extra = Space.HEAD_REACH[world.active]+Space.HEAD_RADIUS[world.active]+0.66
	var distance := pow(Land.SHRINE_RADIUS+extra,2)
	var nearest := -1
	for index in Land.SHRINES.size():
		var at := Land.grounded(Land.SHRINES[index])
		var gap := Space.flat(ground-at).length_squared()
		if gap <= distance and absf(ground.y-at.y) < 2.1:
			var rim := at+(ground-at).slide(Vector3.UP).normalized()*(Land.SHRINE_RADIUS+0.25)
			if not Space.lane_clear(ground,rim,0.14,world.spatial_obstacles):
				continue
			distance = gap
			nearest = index
	return nearest

static func shrine_free_position(at: Vector3, obstacles: Array[Vector3]) -> Vector3:
	for point: Vector3 in Land.SHRINES:
		var floor := Land.grounded(point)
		var displacement := (at-floor).slide(Vector3.UP)
		var radius := Land.SHRINE_RADIUS+Space.WALK_RADIUS+0.14
		if displacement.length_squared() >= radius*radius:
			continue
		var direction := displacement.normalized() if displacement.length_squared() > 0.01 else Vector3.BACK
		for turn: float in [0.0,0.52,-0.52,1.05,-1.05,1.57,-1.57,2.10,-2.10,PI]:
			var candidate := Land.grounded(floor+direction.rotated(Vector3.UP,turn)*radius)
			if Space.clear(candidate,Space.WALK_RADIUS,obstacles):
				return candidate
		return Land.grounded(floor+direction*radius)
	return at

static func bond_problem(world: Node3D) -> String:
	var target: Node3D = world.target
	if not is_instance_valid(target) or Land.grounded(world.player.position).distance_to(target.position) > 7.0:
		return "靠近异兽才能结契。"
	if target.hp/Beast.HEALTH[target.kind] > 0.43:
		return "先将异兽的体力降至四成。"
	if target.kind == 0 and target.recovery <= 0.0:
		return "等烛尾狐扑击落地，再用契印。"
	if world.tokens <= 0:
		return "契印耗尽 · 前往驿火补给"
	return ""

static func choose(world: Node3D) -> Dictionary:
	if world.practice or world.boarding():
		return {}
	var problem := bond_problem(world)
	var shrine: int = shrine_at(world) if world.journey != null else world.nearby_shrine()
	var guardian: bool = is_instance_valid(world.target) and (world.target.id == 8 or (world.target.id == 21 and not world.seals.has(6)))
	if guardian and problem.is_empty():
		return {"verb":&"bond","problem":""}
	if shrine >= 0:
		return {"verb":&"shrine","index":shrine,"problem":"击退或结契守兽后，方可点燃归墟门。" if shrine == 3 and not world.victory else ""}
	var trace: int = world.journey.nearest_trace(world.player.position) if world.journey != null else -1
	if trace >= 0 and (not problem.is_empty() or not is_instance_valid(world.target)):
		return {"verb":&"trace","index":trace,"problem":""}
	if is_instance_valid(world.target):
		return {"verb":&"bond","problem":problem}
	return {}
