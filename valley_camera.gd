extends RefCounted

const Land = preload("res://landscape.gd")
const Routes = preload("res://valley_routes.gd")
const Journey = preload("res://valley_journey.gd")
const Space = preload("res://combat_space.gd")
const Palette = preload("res://ui/shanhai_skin.gd")
const FOX_CUT = preload("res://fox_camera_coat.gdshader")
const CELL := 6.0
const ANGLES := [0.0,-0.36,0.36,-0.68,0.68,-1.02,1.02]
const FADE_MATERIAL_META := &"camera_fade_material"
# The normal approach and return views at the entrance arch exercise different GL draw specializations.
const ENTRY_FADE_VIEWS := [
	[Vector2(0.48,4.87),Vector3(0.42,6.65,12.36),Vector3(-0.012,0.458,0.889)],
	[Vector2(0.71,7.96),Vector3(2.42,7.27,14.19),Vector3(0.222,0.547,0.807)],
]
# Local lift keeps the path and landmark in view without taking over the orbit.
const ZONES := [
	[Vector2(2,7),6.0,1.00],
	[Vector2(Routes.EMBER_GAP.x,Routes.EMBER_GAP.z),8.5,1.15],
	[Vector2(Journey.CAMP.x,Journey.CAMP.z),8.0,0.58],
	[Vector2(0,-96),6.5,0.68],
]

var bins := {}
var fading := {}
var entry_fade_meshes: Dictionary = {}
var entry_fades_prepared := false
var entry_fade_draw_ms: Array[float] = []
var cached_ally: Node3D
var ally_meshes: Array[Node] = []
var fox_mesh: MeshInstance3D
var fox_material: ShaderMaterial
var fox_original: Material
var fox_blend := 0.0
var wild_fox_fade := {}
var wild_fox_cut_frames := 0
var last_fox_depth := 0.0
var shoulder := 0.0
var zone_lift := 0.0
var aim := Vector3.ZERO
var last_hero := Vector3.ZERO
var encounter_mix := 0.0
var camera_frames := 0
var compressed_frames := 0
var solid_eye_frames := 0
var below_ground_frames := 0
var min_distance := INF
var prop_frames := 0
var terrain_frames := 0
var ally_frames := 0
var encounter_frames := 0
var cut_frames := 0
var selected_obstruction := 0.0
var tight_ride_frames := 0

func register_scene(node: Node) -> void:
	if node.has_meta(&"moving_field_props"):
		return
	if node is MeshInstance3D and not node.has_meta(&"landscape_batch"):
		var mesh := node as MeshInstance3D
		var box := mesh.get_aabb()
		var transformed := mesh.global_transform*box
		var size := transformed.size
		if size.length_squared() > 0.22 and size.length_squared() < 460.0 and mesh.material_override is StandardMaterial3D:
			register_entry_fade_mesh(mesh)
			var entry := {"mesh":mesh,"bounds":box,"inverse":mesh.global_transform.affine_inverse()}
			for x in range(floori(transformed.position.x/CELL),floori(transformed.end.x/CELL)+1):
				for z in range(floori(transformed.position.z/CELL),floori(transformed.end.z/CELL)+1):
					var key := Vector2i(x,z)
					if not bins.has(key):
						bins[key] = []
					bins[key].append(entry)
	for child in node.get_children():
		register_scene(child)

func register_entry_fade_mesh(mesh: MeshInstance3D) -> void:
	var at := mesh.global_position
	var material := mesh.material_override as StandardMaterial3D
	var group := -1
	if Vector2(at.x,at.z).distance_squared_to(Vector2(0,12)) < 0.02 and material.albedo_texture == null and not material.emission_enabled:
		group = 0 if material.cull_mode == BaseMaterial3D.CULL_BACK else (1 if material.cull_mode == BaseMaterial3D.CULL_DISABLED else -1)
	elif Vector2(at.x,at.z).distance_squared_to(Vector2(6,8)) < 0.02 and material.albedo_texture != null and material.vertex_color_use_as_albedo:
		group = 2
	if group < 0:
		return
	var previous := entry_fade_meshes.get(group) as MeshInstance3D
	if previous == null or (group == 0 and previous.position.y < mesh.position.y):
		entry_fade_meshes[group] = mesh

func fade_material(mesh: MeshInstance3D, original: StandardMaterial3D) -> StandardMaterial3D:
	var cached: Dictionary = mesh.get_meta(FADE_MATERIAL_META,{})
	if cached.get("original") == original:
		return cached.variant
	var variant := original.duplicate() as StandardMaterial3D
	variant.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.set_meta(FADE_MATERIAL_META,{"original":original,"variant":variant})
	return variant

func prepare_entry_fades(camera: Camera3D) -> void:
	entry_fades_prepared = true
	if entry_fade_meshes.is_empty():
		return
	var layer := CanvasLayer.new()
	layer.layer = 100
	camera.add_child(layer)
	var cover := ColorRect.new()
	cover.color = Color("#15272b")
	layer.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var message := Label.new()
	message.add_theme_font_override("font",Palette.font(false))
	message.text = "正在准备镜头材质…"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cover.add_child(message)
	message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await RenderingServer.frame_post_draw

	# Compatibility creates GPU programs at first draw. Draw the original scene meshes
	# under their real lighting and viewport settings before handing over the camera.
	var saved := camera.global_transform
	for group in range(3):
		var mesh := entry_fade_meshes.get(group) as MeshInstance3D
		if not is_instance_valid(mesh):
			continue
		var focus := mesh.global_transform*mesh.get_aabb().get_center()
		camera.global_position = focus+Vector3(0.0,2.0 if group == 1 else 0.45,2.85)
		camera.look_at(focus)
		await draw_entry_fades({mesh:0.3})
	for view in ENTRY_FADE_VIEWS:
		var hero: Vector2 = view[0]
		var eye: Vector3 = view[1]
		var back: Vector3 = view[2]
		var chest := Land.grounded(Vector3(hero.x,0.0,hero.y))+Vector3.UP*1.15
		var hits := {}
		select_props(chest,eye,hits)
		select_props(chest+Vector3.UP*0.46,eye,hits)
		camera.global_position = eye
		camera.look_at(eye-back)
		await draw_entry_fades(hits)
	camera.global_transform = saved
	layer.queue_free()

func draw_entry_fades(hits: Dictionary) -> void:
	var originals := {}
	for mesh: MeshInstance3D in hits:
		var original := mesh.material_override as StandardMaterial3D
		if original == null:
			continue
		var variant := fade_material(mesh,original)
		var tint := original.albedo_color
		tint.a = minf(tint.a,hits[mesh])
		variant.albedo_color = tint
		originals[mesh] = original
		mesh.material_override = variant
	var start := Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	entry_fade_draw_ms.append((Time.get_ticks_usec()-start)/1000.0)
	for mesh in originals:
		mesh.material_override = originals[mesh]

func terrain_clearance(origin: Vector3, eye: Vector3) -> float:
	# Coarse marching plus a short bisection keeps crest fidelity (~0.2m) while
	# sampling far fewer elevation points; this loop ran every candidate eye.
	var count := maxi(4,ceili(origin.distance_to(eye)*0.62))
	var clear := 0.0
	for index in range(1,count+1):
		var fraction := float(index)/count
		var at := origin.lerp(eye,fraction)
		if at.y < Land.elevation(at.x,at.z)+0.32:
			var low := clear
			var high := fraction
			for _step in range(3):
				var middle := (low+high)*0.5
				var probe := origin.lerp(eye,middle)
				if probe.y < Land.elevation(probe.x,probe.z)+0.32:
					high = middle
				else:
					low = middle
			return maxf(0.12,low)
		clear = fraction
	return 1.0

func compose(world: Node3D, orbit: Vector3, delta: float, instant: bool) -> Vector3:
	var hero: Vector3 = world.player.position
	# A rest checkpoint can relocate the player across the valley in one tick.
	if camera_frames > 0 and hero.distance_squared_to(last_hero) > 9.0:
		instant = true
		shoulder = 0.0
	last_hero = hero
	var ride: float = smoothstep(0.0,1.0,world.rider_blend)
	var ally: Node3D = world.companion
	var riding_large := ride > 0.05 and is_instance_valid(ally)
	var chest := hero+Vector3.UP*lerpf(1.15,0.93,ride)
	var face := chest+Vector3.UP*0.46
	var boss: Vector3 = chest
	var fight: bool = world.tactical_camera() or (world.life != null and world.life.threatened(world))
	var lookout: Node3D = null
	var near_actors: Array[Node3D] = []
	var wild_fox_points := {}
	var fox_lift := 0.0
	var guardian_room := false
	var hostile_count := 0
	var active_threat: Node3D = null
	var bodies: Array[Vector4] = []
	for actor in world.beasts:
		var distance_sq: float = actor.position.distance_squared_to(hero)
		if actor.id == 8 and not world.victory and distance_sq < 400.0:
			lookout = actor
			guardian_room = distance_sq < 113.0 and actor.hp > 0.0
		if distance_sq <= 100.0:
			if actor.hp > 0.0 and (actor.id == 8 or actor.wild_engaged or actor.move_age >= 0.0):
				hostile_count += 1
				if actor.windup > 0.0 and (active_threat == null or actor.windup < active_threat.get("windup")):
					active_threat = actor
			var radius := float(Space.BODY_RADIUS[actor.kind])+0.26
			var torso: Vector3 = actor.position+Vector3.UP*(0.72+radius*0.38)
			bodies.append(Vector4(torso.x,torso.y,torso.z,radius))
			if actor.kind == 0 and distance_sq < 55.0:
				if actor.id == 0 and world.opening != null and distance_sq < 21.0:
					fox_lift = 1.0-smoothstep(2.0,4.55,sqrt(distance_sq))
				var samples := partner_samples(actor,true)
				wild_fox_points[actor] = samples
				for point in samples:
					bodies.append(Vector4(point.x,point.y,point.z,0.55))
			if distance_sq < 42.0 and actor.kind in [2,4,5]:
				var axis: Vector3 = actor.global_basis.z.slide(Vector3.UP).normalized()
				var flank := torso+axis*0.77
				bodies.append(Vector4(flank.x,flank.y,flank.z,radius*0.74))
			if actor.kind != 0 and distance_sq < 55.0:
				var points := partner_samples(actor)
				var detail := float(Space.HEAD_RADIUS[actor.kind])+0.19
				for point in points:
					bodies.append(Vector4(point.x,point.y,point.z,detail))
			if actor.id != 8:
				near_actors.append(actor)
	if lookout != null:
		boss = lookout.position-lookout.global_basis.z.normalized()*1.42+Vector3.UP*1.97
	elif fight and is_instance_valid(world.target):
		var enemy: Node3D = world.target
		boss = enemy.position+Vector3.UP*1.15
	encounter_mix = lerpf(encounter_mix,1.0 if fight else 0.0,weight(delta,4.7,instant))
	var heading := Vector3.FORWARD.rotated(Vector3.UP,world.yaw)
	var group_fight := hostile_count > 1
	var group_tell := group_fight and active_threat != null
	var threat_head := chest
	var threat_ground := chest
	var threat_weight := 0.0
	if group_tell:
		var species: int = active_threat.get("kind")
		threat_head = active_threat.position-active_threat.global_basis.z*float(Space.HEAD_REACH[species])+Vector3.UP*float(Space.HEAD_HEIGHT[species])
		threat_ground = Vector3(active_threat.get("move_end"))+Vector3.UP*0.25
		threat_weight = smoothstep(-0.32,0.66,heading.dot((threat_head-chest).normalized()))
	var separation := boss-chest
	var attack_space := chest
	if guardian_room and lookout.windup > 0.0:
		attack_space = lookout.move_end+Vector3.UP*0.32
	var attention := smoothstep(-0.02,0.65,heading.dot(separation.normalized()))
	var anticipating := (lookout != null or fight and is_instance_valid(world.target)) and attention > 0.12
	var lead: Vector3 = world.player.steps.velocity.limit_length(5.0)*lerpf(0.07,0.105,ride)
	# Ease forward only while travelling along the view direction.
	var forward_speed := maxf(0.0,lead.dot(heading))
	var travel := smoothstep(0.04,0.51,forward_speed)*(1.0-encounter_mix)
	lead += heading*travel*lerpf(0.32,0.82,ride)
	var desired_aim := chest+Vector3.UP*lerpf(0.38,0.17,encounter_mix)+lead*(1.0-encounter_mix*0.55)
	desired_aim += Vector3.UP*travel*0.18
	# Ease the wide saddle shot through boarding. Keep the full encounter
	# angle for telegraphs; the usual clearance solver gets the last word.
	var wide := ride*(1.0-encounter_mix) if is_instance_valid(ally) and int(ally.get("kind")) in [4,5] else 0.0
	desired_aim += Vector3.UP*(0.08*wide)
	desired_aim += separation.limit_length(7.3)*((0.29 if lookout != null else 0.10)*encounter_mix*attention)
	if group_tell:
		# Shift composition within the requested view. Rear threats never steal the orbit.
		desired_aim += (threat_head-boss).slide(Vector3.UP).limit_length(4.7)*0.18*threat_weight
	aim = aim.lerp(desired_aim,weight(delta,14.0,instant))
	var region_lift := 0.0
	for zone in ZONES:
		var at: Vector2 = zone[0]
		var distance := at.distance_to(Vector2(hero.x,hero.z))
		region_lift = maxf(region_lift,float(zone[2])*(1.0-smoothstep(0.0,zone[1],distance)))
	zone_lift = lerpf(zone_lift,region_lift,weight(delta,6.0,instant))

	# Test the actual posed partner, including the skinned tail fan.
	var ally_points := partner_samples(ally) if is_instance_valid(ally) and ally.position.distance_squared_to(hero) < 110.0 else PackedVector3Array()
	var desired := aim
	var best := INF
	var best_angle := shoulder
	var lift_amount := 0.75*ride+0.42*encounter_mix+zone_lift+0.78*fox_lift-0.45*wide
	var camera_orbit := orbit*lerpf(1.0,1.27-0.09*(1.0-encounter_mix),ride)
	var angles := [shoulder]
	angles.append_array(ANGLES)
	var nominal_eye := aim+camera_orbit.rotated(Vector3.UP,world.yaw)+Vector3.UP*lift_amount
	var live_focus := active_threat != null and heading.dot((active_threat.position-chest).normalized()) > -0.15
	var obstacle_focus := boss
	if live_focus:
		var kind: int = active_threat.get("kind")
		obstacle_focus = active_threat.position-active_threat.global_basis.z*float(Space.HEAD_REACH[kind])+Vector3.UP*float(Space.HEAD_HEIGHT[kind])
	var confined: bool = fight and (subject_clearance(world,chest,face,nominal_eye) < 0.88 or (live_focus and world.camera_clearance(obstacle_focus,nominal_eye) < 0.83))
	if confined:
		angles.append_array([-1.32,1.32,-1.58,1.58])
	for angle: float in angles:
		if best < 0.18:
			break
		for lift: float in [0.0,1.10,2.25]:
			if best < 0.18:
				break
			var eye := aim+camera_orbit.rotated(Vector3.UP,world.yaw+angle)+Vector3.UP*(lift_amount+lift)
			eye.y = maxf(eye.y,Land.elevation(eye.x,eye.z)+1.05)
			var terrain := minf(terrain_clearance(chest,eye),terrain_clearance(aim,eye))
			eye = chest.lerp(eye,terrain)
			var cost := (1.0-terrain)*6.0+absf(angle)*0.62+absf(angle-shoulder)*0.60+lift*0.35
			# The eye now sits at the last clear sample of the chest ray, so the
			# terrain term is known without resampling the whole segment.
			var visible := subject_clearance(world,chest,face,eye,1.0)
			cost += (1.0-visible)*9.0
			if confined:
				var framing_side := (eye-chest).cross(Vector3.UP).normalized()*0.24
				var margin := minf(world.camera_clearance(chest,eye+framing_side),world.camera_clearance(chest,eye-framing_side))
				cost += (1.0-margin)*3.6
				if live_focus:
					cost += obstacle_tell_cost(world,obstacle_focus,eye)*4.2
				elif anticipating:
					cost += (1.0-world.camera_clearance(boss,eye))*1.55*attention
			if world.camera_eye_inside(eye):
				cost += 12.0
			if anticipating:
				var guard_weight := 1.45 if fight else 2.15
				cost += (1.0-world.camera_clearance(boss,eye,false))*guard_weight*attention
			cost += actor_obstruction(chest,face,eye,bodies,ally_points)
			if guardian_room or group_fight:
				cost += close_figure_cost(aim,eye,bodies,ally_points,ride)*(2.1 if group_fight else 1.0)
			if group_tell and visible > 0.98:
				cost += guardian_frame_cost(world,threat_head,threat_ground,eye,bodies,ally_points)*threat_weight*0.34
			elif guardian_room:
				if lookout.windup > 0.0 and visible > 0.99:
					cost += guardian_frame_cost(world,boss,attack_space,eye,bodies,ally_points)*attention*0.21
			for part in ally_points:
				if fight and attention > 0.0:
					cost += obstruction(part,boss,eye,0.50)*0.69*attention
			if cost < best:
				best = cost
				best_angle = angle
				desired = eye
	shoulder = lerpf(shoulder,best_angle,weight(delta,7.0,instant))
	var settled: Vector3 = world.camera.position.lerp(desired,weight(delta,12.5 if best > 1.2 else 8.0,instant))
	var clear := subject_clearance(world,chest,face,settled)
	var desired_clear := subject_clearance(world,chest,face,desired)
	if clear < 0.99 or settled.distance_squared_to(desired) > 0.36:
		var settled_cost := (1.0-clear)*9.0+actor_obstruction(chest,face,settled,bodies,ally_points)
		var desired_cost := (1.0-desired_clear)*9.0+actor_obstruction(chest,face,desired,bodies,ally_points)
		if confined and live_focus:
			settled_cost += obstacle_tell_cost(world,obstacle_focus,settled)*4.2
			desired_cost += obstacle_tell_cost(world,obstacle_focus,desired)*4.2
		if guardian_room or group_fight:
			var figure_weight := 2.1 if group_fight else 1.0
			settled_cost += close_figure_cost(aim,settled,bodies,ally_points,ride)*figure_weight
			desired_cost += close_figure_cost(aim,desired,bodies,ally_points,ride)*figure_weight
		if settled_cost > desired_cost+0.75:
			for portion: float in [0.33,0.66,1.0]:
				var bridge := settled.lerp(desired,portion)
				var bridge_clear := subject_clearance(world,chest,face,bridge)
				var bridge_cost := (1.0-bridge_clear)*9.0+actor_obstruction(chest,face,bridge,bodies,ally_points)
				if confined and live_focus:
					bridge_cost += obstacle_tell_cost(world,obstacle_focus,bridge)*4.2
				if guardian_room or group_fight:
					bridge_cost += close_figure_cost(aim,bridge,bodies,ally_points,ride)*(2.1 if group_fight else 1.0)
				if bridge_cost <= desired_cost+0.45 and not world.camera_eye_inside(bridge):
					settled = bridge
					clear = bridge_clear
					break
	settled = chest.lerp(settled,clear)
	settled.y = maxf(settled.y,Land.elevation(settled.x,settled.z)+0.42)
	var occupied: bool = world.camera_eye_inside(settled)
	if occupied or settled.distance_squared_to(chest) < 6.25:
		# A compressed shoulder may end in the trim or inside the mount. Search
		# the open orbit before accepting a close camera, with a wider arc here
		# than in the normal composition pass.
		var orbit_xz := (desired-chest).slide(Vector3.UP).normalized()
		var candidates: Array[Vector3] = [desired]
		for angle in [0.0,-0.61,0.61,-1.22,1.22,-1.94,1.94,PI]:
			var around := orbit_xz.rotated(Vector3.UP,angle)*4.75
			candidates.append(chest+around+Vector3.UP*2.10)
			candidates.append(chest+around*0.81+Vector3.UP*3.28)
		var safest := settled
		var safest_cost := INF
		for endpoint in candidates:
			var limit := subject_clearance(world,chest,face,endpoint)
			endpoint = chest.lerp(endpoint,limit)
			if endpoint.y <= Land.elevation(endpoint.x,endpoint.z)+0.39 or world.camera_eye_inside(endpoint):
				continue
			var distance := endpoint.distance_to(chest)
			var cost := maxf(0.0,3.8-distance)*4.0+actor_obstruction(chest,face,endpoint,bodies,ally_points)
			cost += endpoint.distance_to(desired)*0.24
			if cost < safest_cost:
				safest = endpoint
				safest_cost = cost
		settled = safest
	var hits := {}
	select_props(chest,settled,hits)
	select_props(face,settled,hits)
	if anticipating:
		select_props(boss,settled,hits,false)
		if lookout != null:
			select_props(lookout.position+Vector3.UP*1.31,settled,hits,false)
	var prop_hit := not hits.is_empty()
	var ally_hit := cut_partner(ally,ally_points,chest,face,boss,settled,hits,delta,instant)
	var wild_cut := false
	for actor in wild_fox_points:
		var mesh: MeshInstance3D = actor.fox.get_node("CandleFoxSkinnedMesh")
		var depth := wild_cut_depth(wild_fox_points[actor],chest,face,settled)
		if depth > 0.0 and not wild_fox_fade.has(mesh):
			var material := ShaderMaterial.new()
			material.shader = FOX_CUT
			wild_fox_fade[mesh] = {"original":mesh.material_override,"material":material,"blend":0.82,"depth":depth}
		if wild_fox_fade.has(mesh) and depth > 0.0:
			wild_fox_fade[mesh].depth = depth
			wild_cut = true
	for mesh in wild_fox_fade.keys():
		if not is_instance_valid(mesh):
			wild_fox_fade.erase(mesh)
			continue
		var entry: Dictionary = wild_fox_fade[mesh]
		entry.blend = lerpf(entry.blend,1.0 if entry.depth > 0.0 else 0.0,weight(delta,31.0 if entry.depth > 0.0 else 8.0,instant))
		var cut_depth: float = absf(entry.depth)
		entry.depth = -cut_depth
		if entry.blend < 0.015:
			_restore_coat(mesh,entry.original)
			wild_fox_fade.erase(mesh)
		else:
			# Keep the flanks visible when one wild tail crosses the traveller.
			_cut_coat(mesh,entry.material,Vector4(chest.x,chest.y+0.18,chest.z,1.0),cut_depth,entry.blend)
	if wild_cut and delta > 0.0:
		wild_fox_cut_frames += 1
	for actor in near_actors:
		if actor.position.distance_squared_to(settled) < 30.0 or actor.position.distance_squared_to(hero) < 49.0:
			cut_actor_parts(actor.camera_parts(),chest,face,chest,settled,hits)
	apply_visibility(hits,delta,instant)
	if delta > 0.0:
		camera_frames += 1
		var distance := settled.distance_to(chest)
		min_distance = minf(min_distance,distance)
		selected_obstruction = maxf(selected_obstruction,best)
		tight_ride_frames += int(riding_large and distance < 3.9)
		compressed_frames += int(distance < 2.8)
		solid_eye_frames += int(world.camera_eye_inside(settled))
		below_ground_frames += int(settled.y <= Land.elevation(settled.x,settled.z)+0.15)
		prop_frames += int(prop_hit)
		terrain_frames += int(terrain_clearance(chest,settled) < 0.99)
		ally_frames += int(ally_hit)
		encounter_frames += int(fight)
		cut_frames += int(not fading.is_empty() or fox_blend > 0.01)
	return settled

func obstacle_tell_cost(world: Node3D, head: Vector3, eye: Vector3) -> float:
	var angle := (aim-eye).normalized().dot((head-eye).normalized())
	return (1.0-world.camera_clearance(head,eye))*0.78+(1.0-smoothstep(0.72,0.89,angle))*0.52

func subject_clearance(world: Node3D, chest: Vector3, face: Vector3, eye: Vector3, terrain_term := -1.0) -> float:
	var terrain := terrain_term if terrain_term >= 0.0 else terrain_clearance(chest,eye)
	return minf(terrain,
		minf(world.camera_clearance(chest,eye),world.camera_clearance(face,eye)))

func actor_obstruction(chest: Vector3, face: Vector3, eye: Vector3,
		bodies: Array[Vector4], ally_points: PackedVector3Array) -> float:
	var cost := 0.0
	for body in bodies:
		var at := Vector3(body.x,body.y,body.z)
		cost += obstruction(at,chest,eye,body.w)*2.4
		cost += obstruction(at,face,eye,body.w*0.81)*1.5
		cost += maxf(0.0,body.w+1.0-eye.distance_to(at))*1.3
	for part in ally_points:
		cost += obstruction(part,chest,eye,0.68)*1.15
		cost += obstruction(part,face,eye,0.55)*0.88
		cost += maxf(0.0,3.1-eye.distance_to(part))*2.8
	return cost

func close_figure_cost(subject: Vector3, eye: Vector3, bodies: Array[Vector4],
		ally_points: PackedVector3Array, ride: float) -> float:
	var viewing := (subject-eye).normalized()
	var largest := 0.0
	for body in bodies:
		var offset := Vector3(body.x,body.y,body.z)-eye
		var depth := offset.dot(viewing)
		if depth < -body.w or offset.slide(viewing).length() > depth*0.77+body.w:
			continue
		largest = maxf(largest,body.w/maxf(0.12,depth))
	for point in ally_points:
		var offset := point-eye
		var depth := offset.dot(viewing)
		if depth > -0.5 and offset.slide(viewing).length() < depth*0.80+0.5:
			largest = maxf(largest,lerpf(0.72,0.51,ride)/maxf(0.12,depth))
	return smoothstep(0.26,0.63,largest)*5.1

func guardian_frame_cost(world: Node3D, head: Vector3, strike: Vector3, eye: Vector3,
		bodies: Array[Vector4], ally_points: PackedVector3Array) -> float:
	var cost: float = (1.0-world.camera_clearance(head,eye,false))*3.4
	for body in bodies:
		var at := Vector3(body.x,body.y,body.z)
		cost += obstruction(at,head,eye,body.w*0.85)*0.85
		cost += obstruction(at,strike,eye,body.w*0.75)*0.32
		cost += maxf(0.0,body.w*2.2-eye.distance_to(at))*0.9
	for point in ally_points:
		cost += obstruction(point,head,eye,0.48)*0.6
	return cost

func wild_cut_depth(points: PackedVector3Array, chest: Vector3, face: Vector3, eye: Vector3) -> float:
	var direction := (aim-eye).normalized()
	var hero_depth := (chest-eye).dot(direction)
	var depth := 0.0
	for point in points:
		var projected := (point-eye).dot(direction)
		if projected > hero_depth-0.18:
			continue
		var near_lens := projected > -0.30 and projected < 2.3 and (point-eye-direction*projected).length() < 0.85+maxf(projected,0.0)*0.44
		if near_lens or obstruction(point,chest,eye,0.77) > 0.08 or obstruction(point,face,eye,0.68) > 0.08:
			depth = maxf(depth,minf(hero_depth-0.12,projected+0.69))
	return depth

func weight(delta: float, rate: float, instant: bool) -> float:
	return 1.0 if instant else 1.0-exp(-delta*rate)

func obstruction(point: Vector3, subject: Vector3, eye: Vector3, radius: float) -> float:
	var ray := subject-eye
	var progress := (point-eye).dot(ray)/maxf(0.01,ray.length_squared())
	if progress < -0.08 or progress > 0.94:
		return 0.0
	return maxf(0.0,radius-point.distance_to(eye+ray*maxf(0.0,progress)))

func partner_samples(ally: Node3D, full_tails := false) -> PackedVector3Array:
	var points := PackedVector3Array()
	if ally.kind == 0:
		var fox: Skeleton3D = ally.fox
		points.append(fox.to_global(fox.get_bone_global_pose(fox.skull).origin))
		points.append(fox.to_global(Vector3(0,1.32,0)))
		for column in range(0,fox.tail_joints.size(),1 if full_tails else 2):
			var tail: Vector3i = fox.tail_joints[column]
			var mid := fox.get_bone_global_pose(tail.y).origin
			var tip := fox.get_bone_global_pose(tail.z).origin
			points.append(fox.to_global(mid))
			points.append(fox.to_global(mid.lerp(tip,0.67)))
			if full_tails:
				points.append(fox.to_global(tip))
	else:
		points.append(ally.rig.to_global(Vector3(0,1.42,0)))
		points.append(ally.head.global_position)
		if ally.kind == 1:
			points.append(ally.head.to_global(Vector3(-0.60,0.91,0.25)))
			points.append(ally.head.to_global(Vector3(0.60,0.91,0.25)))
		for tail in ally.tails:
			var tip: Vector3 = tail.get_meta(&"silhouette_tip",Vector3(0,0,0.62))
			points.append(tail.to_global(tip))
			if ally.kind == 2:
				points.append(tail.to_global(tip*0.58))
	return points

func cut_partner(ally: Node3D, points: PackedVector3Array, chest: Vector3, face: Vector3, boss: Vector3, eye: Vector3,
		hits: Dictionary, delta: float, instant: bool) -> bool:
	if cached_ally != ally:
		if is_instance_valid(fox_mesh):
			_restore_coat(fox_mesh,fox_original)
		cached_ally = ally
		ally_meshes = []
		fox_mesh = null
		fox_blend = 0.0
		if is_instance_valid(ally):
			ally_meshes = ally.camera_parts()
			if ally.kind == 0:
				fox_mesh = ally.fox.get_node("CandleFoxSkinnedMesh")
				fox_original = fox_mesh.material_override
				fox_material = ShaderMaterial.new()
				fox_material.shader = FOX_CUT
	var direction := (aim-eye).normalized()
	var depth := (chest-eye).dot(direction)-0.49
	var cut := false
	if is_instance_valid(fox_mesh):
		var near_limit := minf(3.15,depth-0.35)
		for point in points:
			var point_depth := (point-eye).dot(direction)
			if obstruction(point,chest,eye,0.77) > 0.12 or obstruction(point,face,eye,0.68) > 0.10:
				cut = true
			if point_depth > -0.15 and point_depth < near_limit:
				var screen_radius := 0.83+maxf(0.0,point_depth)*0.52
				if (point-eye-direction*point_depth).length_squared() < screen_radius*screen_radius:
					cut = true
			if obstruction(point,boss,eye,0.62) > 0.11:
				cut = true
				depth = maxf(depth,minf(point_depth+0.44,(boss-eye).dot(direction)-0.32))
		if cut:
			last_fox_depth = maxf(0.60,depth)
		fox_blend = lerpf(fox_blend,1.0 if cut else 0.0,weight(delta,28.0 if cut else 6.0,instant))
		if fox_blend > 0.009:
			_cut_coat(fox_mesh,fox_material,Vector4(chest.x,chest.y+0.18,chest.z,1.0-encounter_mix),last_fox_depth,fox_blend)
		else:
			_restore_coat(fox_mesh,fox_original)
	return cut_actor_parts(ally_meshes,chest,face,boss,eye,hits) or cut

func cut_actor_parts(parts: Array[Node], chest: Vector3, face: Vector3, boss: Vector3, eye: Vector3, hits: Dictionary) -> bool:
	var cut := false
	var chest_stop := chest.move_toward(eye,0.26)
	var face_stop := face.move_toward(eye,0.26)
	var boss_stop := boss.move_toward(eye,0.26)
	for node in parts:
		var mesh := node as MeshInstance3D
		if not is_instance_valid(mesh) or mesh == fox_mesh or not mesh.material_override is StandardMaterial3D:
			continue
		var bounds := mesh.get_aabb()
		var inverse := mesh.global_transform.affine_inverse()
		var from := inverse*eye
		if bounds.has_point(from) or bounds.intersects_segment(from,inverse*chest_stop) != null or bounds.intersects_segment(from,inverse*face_stop) != null or bounds.intersects_segment(from,inverse*boss_stop) != null:
			hits[mesh] = 0.15
			cut = true
	return cut

func select_props(center: Vector3, eye: Vector3, hits: Dictionary, near_probe := true) -> void:
	var ray := (center-eye).normalized()
	var side := ray.cross(Vector3.UP).normalized()
	var seen := {}
	var first := Vector2i(floori((minf(center.x,eye.x)-0.7)/CELL),floori((minf(center.z,eye.z)-0.7)/CELL))
	var last := Vector2i(floori((maxf(center.x,eye.x)+0.7)/CELL),floori((maxf(center.z,eye.z)+0.7)/CELL))
	for x in range(first.x,last.x+1):
		for z in range(first.y,last.y+1):
			for entry in bins.get(Vector2i(x,z),[]):
				var mesh: MeshInstance3D = entry.mesh
				if seen.has(mesh) or not is_instance_valid(mesh) or not mesh.is_visible_in_tree():
					continue
				seen[mesh] = true
				var inverse: Transform3D = entry.inverse
				var bounds: AABB = entry.bounds
				var from := inverse*eye
				var stop := inverse*center
				var target_alpha := 1.0
				if bounds.has_point(from) or (near_probe and near_plane_hit(bounds,inverse,eye,ray,side)):
					target_alpha = 0.04
				elif bounds.intersects_segment(from,stop) != null and not bounds.has_point(stop):
					target_alpha = 0.13
				elif near_probe and (bounds.intersects_segment(from,stop+inverse.basis*side*0.32) != null or bounds.intersects_segment(from,stop-inverse.basis*side*0.32) != null):
					target_alpha = 0.33
				if target_alpha < 1.0:
					hits[mesh] = minf(hits.get(mesh,1.0),target_alpha)

func near_plane_hit(bounds: AABB, inverse: Transform3D, eye: Vector3, ray: Vector3, side: Vector3) -> bool:
	var reach := ray*1.10
	for offset in [Vector3.ZERO,side*0.63,-side*0.63,Vector3.UP*0.50,Vector3.DOWN*0.50]:
		var start: Vector3 = inverse*(eye+offset)
		if bounds.intersects_segment(start,start+inverse.basis*reach) != null:
			return true
	return false

func apply_visibility(hits: Dictionary, delta: float, instant: bool) -> void:
	for mesh in hits:
		if fading.has(mesh):
			continue
		var original := mesh.material_override as StandardMaterial3D
		var variant := fade_material(mesh,original)
		fading[mesh] = {"original":original,"variant":variant,"alpha":original.albedo_color.a}
		mesh.material_override = variant
	for mesh in fading.keys():
		if not is_instance_valid(mesh):
			fading.erase(mesh)
			continue
		var state: Dictionary = fading[mesh]
		var tint: Color = state.original.albedo_color
		var goal := minf(tint.a,hits.get(mesh,tint.a))
		var alpha := lerpf(state.alpha,goal,weight(delta,26.0 if goal < state.alpha else 4.6,instant))
		if hits.has(mesh):
			alpha = minf(alpha,goal+0.16)
		if absf(alpha-tint.a) < 0.012 and not hits.has(mesh):
			mesh.material_override = state.original
			fading.erase(mesh)
		else:
			tint.a = alpha
			state.variant.albedo_color = tint
			state.alpha = alpha

func report() -> void:
	print("WILD FOX CAMERA cut_frames=",wild_fox_cut_frames)
	print("CAMERA OCCUPANCY eye_inside_proxy=%d near_ground=%d tight_large_mount=%d" % [solid_eye_frames,below_ground_frames,tight_ride_frames])
	print("JOURNEY CAMERA frames=%d compressed=%d terrain=%d props=%d ally=%d fades=%d encounter=%d min=%.3fm" % [
		camera_frames,compressed_frames,terrain_frames,prop_frames,ally_frames,cut_frames,encounter_frames,min_distance])
	print("V06 CAMERA tight_ride_frames=%d peak_candidate_cost=%.3f" % [tight_ride_frames,selected_obstruction])

# The original fox stored colour and glow strength directly in COLOR.rgba.
# Blender now stores neutral AO in COLOR and uses different material slots.
# Preserve that separation when looking *through* a tail at the rider.
func _restore_coat(mesh: MeshInstance3D, legacy: Material) -> void:
	if not mesh.has_meta(&"zhuwei_source"):
		mesh.material_override = legacy
		return
	if not mesh.get_meta(&"cut_active",false): return
	var normal: Array = mesh.get_meta(&"coat_standard")
	for i in normal.size():
		mesh.set_surface_override_material(i,normal[i])
	mesh.set_meta(&"cut_active",false)

func _cut_coat(mesh: MeshInstance3D, legacy: ShaderMaterial, focus: Vector4, depth: float, amount: float) -> void:
	var group: Array = [legacy]
	if mesh.has_meta(&"zhuwei_source"):
		if not mesh.has_meta(&"coat_masks"):
			var normal: Array = []
			var masks: Array = []
			for i in mesh.mesh.get_surface_count():
				var source := mesh.get_active_material(i) as StandardMaterial3D
				var fx := ShaderMaterial.new()
				fx.shader = FOX_CUT
				fx.set_shader_parameter("use_gltf",true)
				fx.set_shader_parameter("tint",source.albedo_color)
				fx.set_shader_parameter("matte",source.roughness)
				fx.set_shader_parameter("metal",source.metallic)
				fx.set_shader_parameter("glow",source.emission)
				fx.set_shader_parameter("energy",source.emission_energy_multiplier if source.emission_enabled else 0.)
				normal.append(source)
				masks.append(fx)
			mesh.set_meta(&"coat_masks",masks)
			mesh.set_meta(&"coat_standard",normal)
		group = mesh.get_meta(&"coat_masks")
		if not mesh.get_meta(&"cut_active",false):
			for i in group.size(): mesh.set_surface_override_material(i,group[i])
			mesh.set_meta(&"cut_active",true)
	else:
		mesh.material_override = legacy
	for mat: ShaderMaterial in group:
		mat.set_shader_parameter("rider_focus",focus)
		mat.set_shader_parameter("camera_cut_depth",depth)
		mat.set_shader_parameter("camera_cut_strength",amount)
