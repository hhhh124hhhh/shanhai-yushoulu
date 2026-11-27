extends RefCounted

const Land = preload("res://landscape.gd")
const CELL := 6.0
const HOME_ANGLE := [0.0,-0.46,0.46,-0.86,0.86,-1.18,1.18]

var bins := {}
var fading := {}
var shoulder := 0.0
var camera_frames := 0
var compressed_frames := 0
var min_distance := INF
var prop_frames := 0
var terrain_frames := 0

func register_scene(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		var box := mesh.get_aabb()
		var transformed := mesh.global_transform*box
		var size := transformed.size
		if size.length_squared() > 0.72 and size.length_squared() < 328.0 and mesh.material_override is StandardMaterial3D:
			var entry := {"mesh":mesh,"bounds":box,"inverse":mesh.global_transform.affine_inverse()}
			for x in range(floori(transformed.position.x/CELL),floori(transformed.end.x/CELL)+1):
				for z in range(floori(transformed.position.z/CELL),floori(transformed.end.z/CELL)+1):
					var key := Vector2i(x,z)
					if not bins.has(key):
						bins[key] = []
					bins[key].append(entry)
	for child in node.get_children():
		register_scene(child)

func terrain_clearance(origin: Vector3, eye: Vector3) -> float:
	var steps := maxi(6,ceili(origin.distance_to(eye)*1.8))
	for index in range(1,steps+1):
		var fraction := float(index)/steps
		var at := origin.lerp(eye,fraction)
		if at.y < Land.elevation(at.x,at.z)+0.26:
			return maxf(0.10,fraction-1.0/steps)
	return 1.0

func hard_clearance(world: Node3D, origin: Vector3, anchor: Vector3, eye: Vector3) -> float:
	var clear := minf(terrain_clearance(origin,eye),world.camera_clearance(origin,eye,false))
	if anchor.distance_squared_to(origin) > 0.018:
		clear = minf(clear,terrain_clearance(anchor,eye))
	return clear

func subject(world: Node3D) -> Vector3:
	return world.player.position+Vector3.UP*(0.70 if world.mounted or world.boarding() else 1.08)

func align(world: Node3D, origin: Vector3, orbit: Vector3, delta: float, instant: bool) -> Vector3:
	var straight := origin+orbit.rotated(Vector3.UP,world.yaw)
	straight.y = maxf(straight.y,Land.elevation(straight.x,straight.z)+0.95)
	var anchor := subject(world)
	var ally: Node3D = world.companion
	var near_beast := is_instance_valid(ally) and anchor.distance_squared_to(ally.position) < 32.0
	var straight_clear := hard_clearance(world,origin,anchor,straight)
	var desired := origin.lerp(straight,straight_clear)
	var best_angle := 0.0
	var best_cost := pose_cost(world,origin,anchor,straight,straight_clear,0.0,0.0,ally if near_beast else null)
	if straight_clear < 0.98 or best_cost > 0.20 or absf(shoulder) > 0.06:
		for angle: float in HOME_ANGLE:
			for lift: float in [0.0,1.25]:
				if angle == 0.0 and lift == 0.0:
					continue
				var point := origin+orbit.rotated(Vector3.UP,world.yaw+angle)+Vector3.UP*lift
				point.y = maxf(point.y,Land.elevation(point.x,point.z)+0.95)
				var clearance := hard_clearance(world,origin,anchor,point)
				var cost := pose_cost(world,origin,anchor,point,clearance,angle,lift,ally if near_beast else null)
				if cost < best_cost:
					best_cost = cost
					best_angle = angle
					desired = origin.lerp(point,clearance)
	shoulder = lerpf(shoulder,best_angle,1.0 if instant else 1.0-exp(-delta*7.0))
	if instant:
		return desired
	var eye: Vector3 = world.camera.position
	var damp := 1.0-exp(-delta*8.8)
	var smoothed := eye.lerp(desired,damp)
	var clear := hard_clearance(world,origin,anchor,smoothed)
	var settled := origin.lerp(smoothed,clear)
	# Leave a steep bank or column promptly when the smoothed arc crosses it.
	if clear < 0.76 and settled.distance_to(origin)+1.0 < desired.distance_to(origin):
		for weight: float in [0.45,0.74,1.0]:
			var bridge := smoothed.lerp(desired,weight)
			var fraction := hard_clearance(world,origin,anchor,bridge)
			if fraction > 0.93:
				return origin.lerp(bridge,fraction)
	return settled

func pose_cost(world: Node3D, origin: Vector3, anchor: Vector3, eye: Vector3, clear: float, angle: float, lift: float, ally: Node3D) -> float:
	var visible_eye := origin.lerp(eye,clear)
	var foliage: float = world.camera_clearance(origin,visible_eye)
	var cost := (1.0-clear)*3.9+absf(angle)*0.15+absf(angle-shoulder)*0.17+lift*0.09
	cost += (1.0-foliage)*0.29
	if ally == null:
		return cost
	var body := ally.position+Vector3.UP*(0.85 if ally.kind == 0 else 1.38)
	var rear := ally.global_basis.z.normalized()
	var tail := body+rear*(1.82 if ally.kind == 0 else 1.49)+Vector3.UP*0.51
	var start := anchor+(visible_eye-anchor).normalized()*(1.10 if world.mounted else 0.55)
	cost += world.screen_obstruction(tail,start,visible_eye,1.28 if ally.kind == 0 else 0.87)*0.70
	if not world.mounted:
		cost += world.screen_obstruction(body,start,visible_eye,0.92)*0.51
	return cost

func update(world: Node3D, eye: Vector3, delta: float, apply_fade: bool) -> void:
	var center := subject(world)
	var hits := {}
	select_props(center,eye,hits)
	if world.tactical_camera():
		select_props(world.guardian_camera_head(),eye,hits)
		if is_instance_valid(world.companion) and not world.mounted:
			consider_ally(world,world.companion,center,world.guardian_camera_head(),eye,hits)
	if apply_fade:
		apply_visibility(hits,delta)
	if delta > 0.0:
		camera_frames += 1
		var distance := eye.distance_to(center)
		min_distance = minf(min_distance,distance)
		compressed_frames += int(distance < 2.8)
		prop_frames += int(not hits.is_empty())
		terrain_frames += int(terrain_clearance(center,eye) < 0.99)

func apply_visibility(hits: Dictionary, delta: float) -> void:
	for item in hits:
		if not fading.has(item):
			var original := item.material_override as StandardMaterial3D
			if original == null and item.mesh.get_surface_count() == 1:
				original = item.mesh.surface_get_material(0) as StandardMaterial3D
			if original == null:
				continue
			var variant := original.duplicate() as StandardMaterial3D
			variant.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
			fading[item] = {"original":item.material_override,"variant":variant,"alpha":1.0,"tint":original.albedo_color}
			item.material_override = variant
	for item in fading.keys():
		if not is_instance_valid(item):
			fading.erase(item)
			continue
		var state: Dictionary = fading[item]
		var alpha: float = state.alpha
		var target: float = hits.get(item,1.0)
		var easing := 22.0 if target < alpha else 6.3
		alpha = lerpf(alpha,target,1.0-exp(-delta*easing))
		if target < 0.07 and delta > 0.0:
			alpha = minf(alpha,0.18)
		if alpha > 0.988 and target > 0.99:
			item.material_override = state.original
			fading.erase(item)
		else:
			var tint: Color = state.tint
			tint.a = alpha
			state.variant.albedo_color = tint
			state.alpha = alpha

func select_props(center: Vector3, eye: Vector3, hits: Dictionary) -> void:
	var seen := {}
	var horizontal := (eye-center).cross(Vector3.UP).normalized()*0.39
	var first := Vector2i(floori(minf(center.x,eye.x)/CELL),floori(minf(center.z,eye.z)/CELL))
	var last := Vector2i(floori(maxf(center.x,eye.x)/CELL),floori(maxf(center.z,eye.z)/CELL))
	for x in range(first.x,last.x+1):
		for z in range(first.y,last.y+1):
			for data in bins.get(Vector2i(x,z),[]):
				var mesh: MeshInstance3D = data.mesh
				if seen.has(mesh):
					continue
				seen[mesh] = true
				var inverse: Transform3D = data.inverse
				var bounds: AABB = data.bounds
				var a := inverse*eye
				var b := inverse*center
				var opacity := 1.0
				if bounds.has_point(a):
					opacity = 0.03
				elif bounds.intersects_segment(a,b) != null:
					opacity = 0.16
				else:
					var side := inverse.basis*horizontal
					var above := inverse.basis*Vector3.UP*0.49
					if bounds.intersects_segment(a,b+side) != null or bounds.intersects_segment(a,b-side) != null or bounds.intersects_segment(a,b+above) != null:
						opacity = 0.37
				if opacity < 1.0:
					hits[mesh] = minf(hits.get(mesh,1.0),opacity)

func consider_ally(world: Node3D, ally: Node3D, hero: Vector3, enemy: Vector3, eye: Vector3, hits: Dictionary) -> void:
	var rear := ally.global_basis.z.normalized()
	var tail := ally.position+Vector3.UP*1.42+rear*1.65
	if tail.distance_squared_to(eye) > 18.0:
		return
	if maxf(world.screen_obstruction(tail,hero,eye,1.18),world.screen_obstruction(tail,enemy,eye,1.18)) < 0.6:
		return
	for item in ally.find_children("*","MeshInstance3D",true,false):
		hits[item] = 0.24

func report() -> void:
	print("VIEW AUDIT frames=%d compressed=%d terrain=%d prop=%d min=%.3fm" % [camera_frames,compressed_frames,terrain_frames,prop_frames,min_distance])
