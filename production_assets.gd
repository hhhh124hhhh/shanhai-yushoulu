extends RefCounted
## Stage visuals and world colliders without changing simulation.
const Land = preload("res://landscape.gd")
const GATE_PATH := "res://assets/models/qingqiu_gate.glb"
const TURTLE_PATH := "res://assets/models/xuan_gui.glb"
const PIER_X := [-4.02,-2.54,2.54,4.02]
# Baked shaft dimensions and collision profile, in Godot Y up.
const PIER_CAP := [3.36,4.12,4.12,3.36]
const STONE_HEIGHT := 0.48
const LIMBS := ["FL","BL","FR","BR"]
const PAWS := [Vector3(-.82,.015,-.752),Vector3(-.82,.015,.678),Vector3(.82,.015,-.752),Vector3(.82,.015,.678)]
static var calibrated: Dictionary = {}

static func scene(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var resource := load(path) as PackedScene
	if resource == null:
		return null
	return resource.instantiate() as Node3D

static func calibrate(root: Node3D) -> void:
	for node: Node in root.find_children("*","MeshInstance3D",true,false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		for i in range(mesh.mesh.get_surface_count()):
			var source := mesh.get_active_material(i) as StandardMaterial3D
			if source == null:
				continue
			var key := source.get_instance_id()
			if not calibrated.has(key):
				var mat := source.duplicate() as StandardMaterial3D
				var id := source.resource_name.to_lower()
				mat.vertex_color_use_as_albedo = true
				mat.set_meta(&"lookdev_matte",true)
				if "lanternglow" in id or "runeglow" in id:
					mat.emission_enabled = true
					mat.emission_energy_multiplier = 1.8
				elif "bronze" in id:
					mat.metallic = 0.68 if "agedbronze" in id else 0.50
					mat.roughness = maxf(0.5,source.roughness)
				elif "eye" not in id:
					mat.roughness = maxf(.80,source.roughness)
					if "skin" in id:
						mat.rim_enabled = true
						mat.rim = .30
						mat.rim_tint = .62
				calibrated[key] = mat
			mesh.set_surface_override_material(i,calibrated[key] as Material)

static func gate(parent: Node3D, at: Vector3, host: Node3D) -> bool:
	var asset := scene(GATE_PATH)
	if asset == null:
		return false
	var bases: Array[Node3D] = []
	var shafts: Array[Node3D] = []
	for i in range(PIER_X.size()):
		var base := _group(asset,"Pier%dBase" % i)
		var shaft := _group(asset,"Pier%dShaft" % i)
		if base == null or shaft == null:
			asset.free()
			push_warning("Qingqiu Gate: incompatible pier group " + str(i))
			return false
		bases.append(base)
		shafts.append(shaft)
	asset.name = "QingqiuGate"
	parent.add_child(asset)
	asset.position = at
	calibrate(asset)
	for i in range(PIER_X.size()):
		var x: float = PIER_X[i]
		var top: float = PIER_CAP[i]
		var station_at := asset.to_global(Vector3(x,0,0))
		var terrain := Land.grounded(station_at)
		# Seat the octagon at the lowest sampled point under its footprint so
		# the downhill edge cannot float above the ground on a steep crossfall.
		var bottom := terrain.y
		for side in range(8):
			var angle := PI/8.0+TAU*side/8.0
			var rim := asset.to_global(Vector3(x+.35*cos(angle),0,.35*sin(angle)))
			bottom = minf(bottom,Land.elevation(rim.x,rim.z))
		var offset := bottom - station_at.y - .04
		var stretch := (top - STONE_HEIGHT - offset) / (top - STONE_HEIGHT)
		var up := Transform3D(Basis.IDENTITY,Vector3.UP * offset)
		var stand := Transform3D(Basis.from_scale(Vector3(1,stretch,1)),Vector3.UP * (top*(1.0-stretch)))
		_world_aligned_local_change(asset,bases[i],up)
		_world_aligned_local_change(asset,shafts[i],stand)
		var body := StaticBody3D.new()
		body.name = "GatePier%dCollision" % i
		body.collision_layer = 1
		body.collision_mask = 0
		asset.add_child(body)
		body.position.x = x
		_mesh_hull(body,bases[i])
		_mesh_hull(body,shafts[i])
		host.register_obstacle(terrain,.36)
		var world_top := asset.to_global(Vector3(x,top,0))
		var half_height := (world_top.y-terrain.y)*.5
		host.register_camera_volume(Transform3D(Basis.from_scale(Vector3(.29,half_height,.29)),terrain+Vector3.UP*half_height),false,true)
	# Only the solid lintel and roof affect the virtual camera, not the open center.
	host.register_camera_volume(Transform3D(Basis.from_scale(Vector3(2.93,.38,.44)),asset.to_global(Vector3(0,4.14,0))),false,true)
	host.register_camera_volume(Transform3D(Basis.from_scale(Vector3(4.50,.40,1.03)),asset.to_global(Vector3(0,4.80,0))),false,true)
	return true

static func _group(root: Node, label: String) -> Node3D:
	if String(root.name) == label:
		return root as Node3D
	var exact := root.find_child(label,true,false)
	if exact != null:
		return exact as Node3D
	return null

static func _world_aligned_local_change(root: Node3D, target: Node3D, delta: Transform3D) -> void:
	var in_root := root.global_transform.affine_inverse()*target.global_transform
	target.global_transform = root.global_transform*delta*in_root

static func _mesh_hull(root: StaticBody3D, source: Node3D) -> void:
	var nodes: Array = [source] if source is MeshInstance3D else source.find_children("*","MeshInstance3D",true,false)
	var vertices := PackedVector3Array()
	for node: Node in nodes:
		var visual := node as MeshInstance3D
		if visual.mesh == null:
			continue
		var xf := root.global_transform.affine_inverse()*visual.global_transform
		for i in range(visual.mesh.get_surface_count()):
			var data := visual.mesh.surface_get_arrays(i)
			var surface_points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			for vertex: Vector3 in surface_points:
				vertices.append(xf*vertex)
	if vertices.is_empty():
		return
	var shape := ConvexPolygonShape3D.new()
	shape.points = vertices
	var collision := CollisionShape3D.new()
	collision.shape = shape
	root.add_child(collision)

static func drivers(rig: Node3D) -> Dictionary:
	var asset := scene(TURTLE_PATH)
	if asset == null:
		return {}
	var bones := asset.find_children("*","Skeleton3D",true,false)
	if bones.size() != 1:
		asset.free()
		return {}
	var skeleton := bones[0] as Skeleton3D
	var needed := ["Root","Spine","Head","Tail"]
	for limb: String in LIMBS:
		needed.append("Leg"+limb)
		needed.append("Knee"+limb)
	var ids := {}
	for id: String in needed:
		var idx := skeleton.find_bone(id)
		if idx < 0:
			push_warning("Xuan Gui: missing joint " + id)
			asset.free()
			return {}
		ids[id] = idx
	var players := asset.find_children("*","AnimationPlayer",true,false)
	var player: AnimationPlayer = players[0] as AnimationPlayer if not players.is_empty() else null
	if player == null or not player.has_animation("Idle_Breathe"):
		push_warning("Xuan Gui is missing Idle_Breathe")
		asset.free()
		return {}
	# Only the old body meshes are hidden. The authored saddle, leg solver, UI,
	# camera anchors and combat references remain as before.
	for old: Node in rig.find_children("*","MeshInstance3D",true,false):
		(old as MeshInstance3D).hide()
	rig.add_child(asset)
	asset.name = "XuanGuiModel"
	calibrate(asset)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.get_animation("Idle_Breathe").loop_mode = Animation.LOOP_LINEAR
	var frame := rig.global_transform.affine_inverse()*skeleton.global_transform
	var parent_basis: Dictionary = {}
	for label: String in ids:
		var idx: int = ids[label]
		var parent_idx := skeleton.get_bone_parent(idx)
		var rest := skeleton.get_bone_global_rest(parent_idx) if parent_idx >= 0 else Transform3D.IDENTITY
		parent_basis[label] = (frame*rest).basis.orthonormalized().get_rotation_quaternion()
	var pose := {"skeleton":skeleton,"player":player,"ids":ids,"frame":frame,"parent_basis":parent_basis,"active":false}
	player.play("Idle_Breathe")
	player.advance(0.0)
	return pose

static func animate(pose: Dictionary, host: Node3D, delta: float, idle: bool) -> void:
	var frame: Transform3D = pose.frame
	var skeleton := pose.skeleton as Skeleton3D
	var player := pose.player as AnimationPlayer
	if idle:
		if not player.is_playing():
			player.play("Idle_Breathe",.20)
		player.advance(delta)
	else:
		if player.is_playing():
			player.stop()
		if not pose.active:
			skeleton.reset_bone_poses()
		_set_rot(pose,"Head",host.head.quaternion)
		_set_rot(pose,"Tail",host.tails[0].quaternion)
	for i in range(host.legs.size()):
		var label: String = LIMBS[i]
		var leg := "Leg"+label
		var knee := "Knee"+label
		var a: Quaternion = Quaternion.IDENTITY if idle else host.legs[i].quaternion
		var b: Quaternion = Quaternion.IDENTITY if idle else host.knees[i].quaternion
		# New skin is wider than the proxy: use equivalent stage contact goals
		# for each new paw; the actual controller's procedural stride is unchanged.
		if i < host.stepper.targets.size():
			var hip := frame*skeleton.get_bone_global_rest(pose.ids[leg]).origin
			var hinge := frame*skeleton.get_bone_global_rest(pose.ids[knee]).origin
			var paw: Vector3 = PAWS[i]
			var relative: Vector3 = paw-host.foot_neutral[i]
			relative.y = 0.0
			var target: Vector3 = host.stepper.targets[i]+host.global_basis*relative
			var sampled: Vector3 = host.stepper.targets[i]
			var lift := maxf(0.0,sampled.y-Land.elevation(sampled.x,sampled.z)-.105*host.scale.y)
			target.y = Land.elevation(target.x,target.z)+lift+.02
			var steps = preload("res://ground_steps.gd")
			# This rig's elbows are splayed, unlike the narrower legacy beast.
			# Solve along the modeled bend plane to avoid bending claws backwards.
			var bend := (hinge-hip).slide((paw-hip).normalized()).normalized()
			var solved := steps.solve(hinge-hip,paw-hinge,host.rig.to_local(target)-hip,bend)
			var support := (1.0-smoothstep(.08,.55,host.flight))*.94
			a = a.slerp(solved[0],support)
			b = b.slerp(solved[1],support)
		a = _cap_rotation(a,.77)
		b = _cap_rotation(b,1.02)
		_set_rot(pose,leg,a)
		_set_rot(pose,knee,b)
	pose.active = not idle

static func _set_rot(pose: Dictionary, label: String, rotation: Quaternion) -> void:
	var skeleton := pose.skeleton as Skeleton3D
	var idx: int = pose.ids[label]
	var parent_world: Quaternion = pose.parent_basis[label]
	var rest := skeleton.get_bone_rest(idx).basis.orthonormalized().get_rotation_quaternion()
	# Pose is stored in parent rest coordinates. Convert from the original
	# driver axes before composing, so local Blender bone roll is irrelevant.
	skeleton.set_bone_pose_rotation(idx,(parent_world.inverse()*rotation*parent_world*rest).normalized())

static func _cap_rotation(rotation: Quaternion, max_angle: float) -> Quaternion:
	var q := rotation.normalized()
	if q.w < 0.0:
		q = -q
	var angle := q.get_angle()
	return Quaternion.IDENTITY.slerp(q,max_angle/angle) if angle > max_angle else q
