extends RefCounted
## The visual rig is separate from the gameplay rig. Never use this skeleton
## to drive collision, attack traces, movement, footfalls or the mount anchor.
const Production = preload("res://production_assets.gd")
const Tack = preload("res://traveler_tack.gd")
const Look = preload("res://traveler_appearance.gd")
const PATH := "res://assets/models/player.glb"
const CLIPS := [&"Idle",&"Run",&"Ride_Slender",&"Ride_Wide"]
const TURN := Basis(Vector3.UP, PI)
const SEAT := Vector3(0,.79,0)
const RIDER_OFFSET := Vector3(0,.755,0) # inverse of World.rider_root()
const FACE_Y := 1.46
var model: Node3D
var skeleton: Skeleton3D
var mixer: AnimationPlayer
var tack: Tack
var staff_visual: Node3D
var links: Array[Vector3i] = []
var originals: Dictionary = {}
var preview_time := 0.0
var last_shape := Vector3i(-1,-1,-1)

func attach(host: Node3D) -> bool:
	model = Production.scene(PATH)
	if model == null:
		return false
	var mixers := model.find_children("*","AnimationPlayer",true,false)
	var skeletons := model.find_children("*","Skeleton3D",true,false)
	if mixers.size()!=1 or skeletons.size()!=1:
		return _fallback()
	mixer = mixers[0]
	skeleton = skeletons[0]
	for clip in CLIPS:
		if not mixer.has_animation(clip):
			return _fallback()
		mixer.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for side in [".L",".R"]:
		var chain := Vector3i(skeleton.find_bone("Arm"+side),skeleton.find_bone("Forearm"+side),skeleton.find_bone("Hand"+side))
		if chain.x < 0 or chain.y < 0 or chain.z < 0:
			return _fallback()
		links.append(chain)
	model.name = "PlayerModel"
	model.basis = TURN
	host.add_child(model)
	Production.calibrate(model)
	for inst: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		originals[inst] = inst.mesh
		# Imported bind bounds do not include the full splayed leg span.
		inst.extra_cull_margin = .65
	mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	mixer.play(&"Idle")
	mixer.advance(0.0)
	# Keep every legacy control and the existing real held item. Only hide
	# geometry that was replaced, not pivots later used for equipping tools.
	host.rig.hide()
	host.head_control.hide()
	host.scarf.hide()
	for child in host.upper.get_children():
		if child is MeshInstance3D:
			child.hide()
	staff_visual = Node3D.new()
	staff_visual.name = "CarriedStaff"
	var shaft: Node3D = host.staff
	shaft.add_child(staff_visual)
	for piece in shaft.get_children():
		if piece != staff_visual:
			piece.reparent(staff_visual,false)
	tack = Tack.new()
	host.add_child(tack)
	_dress({})
	return true

func _fallback() -> bool:
	push_warning("Invalid player.glb skeleton or animation set; using legacy traveler.")
	model.free()
	return false

func customize(host: Node3D, profile: Dictionary) -> void:
	host.cloak.hide() # The imported layered cape replaces the old oval.
	model.basis = TURN.scaled(host.upper.scale)
	_dress(profile)

func _dress(profile: Dictionary) -> void:
	var shape := Vector3i(profile.get("hair",0),profile.get("face",0),profile.get("eyes",0))
	for inst: MeshInstance3D in originals:
		if shape != last_shape:
			var source: Mesh = originals[inst]
			inst.mesh = source if shape == Vector3i.ZERO else _variant(source,shape)
			for i in inst.mesh.get_surface_count():
				inst.set_surface_override_material(i,null)
	if shape != last_shape:
		Production.calibrate(model)
		last_shape = shape
	for inst: MeshInstance3D in originals:
		for i in inst.mesh.get_surface_count():
			var base := inst.mesh.surface_get_material(i) as StandardMaterial3D
			var active := inst.get_active_material(i) as StandardMaterial3D
			if base == null or active == null:
				continue
			var id := base.resource_name
			var tint := base.albedo_color
			match id:
				"Mat_Skin":
					if profile.get("skin",0) != 0: tint = Look.SKIN[profile.skin]
				"Mat_QingBiCloth":
					if profile.get("coat",0) != 0: tint = Look.COAT[profile.coat]
				"Mat_InkHair":
					if profile.get("hair_color",0) != 0: tint = Look.HAIR[profile.hair_color]
				"Mat_Amber":
					if profile.get("iris",0) != 0: tint = Look.IRIS[profile.iris]
			var mat := active.duplicate() as StandardMaterial3D
			mat.albedo_color = tint
			if id=="Mat_Skin":
				mat.roughness = maxf(.92,base.roughness)
				mat.metallic_specular = .26
				# The baked subtle warmth is portable. Only Forward+ supports
				# the small additional diffusion lobe.
				if RenderingServer.get_current_rendering_method()=="forward_plus":
					mat.subsurf_scatter_enabled = true
					mat.subsurf_scatter_strength = .055
					mat.subsurf_scatter_skin_mode = true
			elif id in ["Mat_Amber","Mat_Pearl","Mat_Eye"]:
				mat.roughness = base.roughness
			elif mat.metallic < .24:
				mat.rim_enabled = true
				mat.rim = .45
				mat.rim_tint = .65
			inst.set_surface_override_material(i,mat)

# Creation presets deform the original skinned vertices only when the player
# changes silhouette. Never rewrite the shared imported mesh or skin.
func _variant(source: Mesh, shape: Vector3i) -> ArrayMesh:
	var variant := ArrayMesh.new()
	for i in source.get_surface_count():
		var material := source.surface_get_material(i)
		var id := material.resource_name
		if shape.x != 0 and "Hat" in id:
			continue
		var data := source.surface_get_arrays(i)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		for j in vertices.size():
			var v := vertices[j]
			if v.y < 1.325 or "Hat" in id:
				continue
			var offset := v - Vector3(0,FACE_Y,0)
			var weight := smoothstep(1.325,1.38,v.y)
			if shape.z != 0 and v.z > .065:
				# Move eye sockets with lids, lenses and brows.
				var eye := (1.0-smoothstep(.027,.050,absf(offset.y)))*(1.0-smoothstep(.030,.047,absf(absf(v.x)-.043)))
				offset.y += eye*(offset.y*[0,.18,-.085,-.16][shape.z]+(.17*(absf(v.x)-.043) if shape.z==2 else 0.0))
			if id == "Mat_InkHair":
				var rear := 1.0-smoothstep(-.045,.025,v.z)
				match shape.x:
					1:
						offset.y += .085*rear*smoothstep(1.50,1.62,v.y)
						offset.z -= .04*rear
					2: offset.y += .046*rear*(1.0-smoothstep(1.35,1.45,v.y))
					3:
						var fall := rear*(1.0-smoothstep(1.36,1.51,v.y))
						offset.y -= .23*fall
						offset.z -= .12*fall
			vertices[j] = v.lerp(Vector3(0,FACE_Y,0)+offset*Look.FACE_SHAPES[shape.y],weight)
		data[Mesh.ARRAY_VERTEX] = vertices
		variant.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		variant.surface_set_material(variant.get_surface_count()-1,material)
	return variant

func preview(clock: float) -> void:
	mixer.advance(maxf(0,clock-preview_time))
	preview_time = clock

func tick(host: Node3D, delta: float, speed: float, seated: float, action: float, hit_remaining := 0.0) -> void:
	var kind: int = host.saddle_kind
	var ride := seated > .27
	var clip := &"Idle"
	if ride:
		clip = &"Ride_Wide" if kind in [4,5] else &"Ride_Slender"
	elif speed > .34:
		clip = &"Run"
	if mixer.current_animation != clip:
		mixer.play(clip,.125 if delta > 0 else 0.0)
	var rate := clampf(speed/4.2,.58,1.55) if clip == &"Run" else 1.0
	skeleton.reset_bone_poses()
	mixer.advance(delta*rate)
	var blend := smoothstep(.0,1.0,seated)
	var lean := Vector3(0,0,host.brake_pose.z*.45)
	var support := Basis.IDENTITY
	if seated > .0 and is_instance_valid(tack.socket):
		support = host.global_basis.inverse()*tack.socket.global_basis.orthonormalized()
	var orientation := Basis.from_euler(lean).slerp(support,blend)
	var size: Vector3 = host.upper.scale
	# A very tall, narrow character would otherwise scale their soles into
	# the animal. Let the saddle set the leg span, never the shoulder slider.
	var seated_size := size.lerp(Vector3.ONE,blend)
	model.basis = orientation*TURN.scaled(seated_size)
	if blend > 0 and not size.is_equal_approx(Vector3.ONE):
		var spine := skeleton.find_bone("Spine")
		var torso := skeleton.get_bone_global_pose(spine)
		torso.basis = torso.basis.scaled(size/seated_size)
		skeleton.set_bone_global_pose(spine,torso)
	# Rotate about the contact point, not about the unmounted soles. Changes
	# to character height must not raise the rider off the animal's back.
	model.position = (RIDER_OFFSET-model.basis*SEAT)*blend
	if action > 0:
		var upper: Node3D = host.upper
		var weight := action*(1.0-blend)
		model.position += Vector3(upper.position.x,0,upper.position.z)*weight
		var joint := skeleton.find_bone("Spine")
		var dir := upper.basis.orthonormalized()
		if joint>=0:
			_rotate_joint(joint,Basis().slerp(TURN*dir*TURN.inverse(),action))
		for i in links.size():
			var arm: Node3D = host.forearms[i]
			var palm := arm.to_global(Vector3.DOWN*.285)
			_aim_arm(links[i],skeleton.to_local(palm),action)
	# The action rig already includes recoil. Fill just the unblended
	# on-foot portion after sampling Idle/Run, including knockback movement.
	if hit_remaining > 0.0 and seated <= 0.0 and action < 1.0:
		var phase := 1.0-hit_remaining
		var bend := smoothstep(0.0,.20,phase)*(1.0-smoothstep(.20,.76,phase))
		bend -= .12*smoothstep(.60,.80,phase)*(1.0-smoothstep(.80,1.0,phase))
		# Imported +Z faces forward, so tilt toward local -Z around -X.
		var weight := bend*(1.0-action)
		_rotate_joint(skeleton.find_bone("Spine"),Basis(Vector3.LEFT,deg_to_rad(5.5)*weight))
		_rotate_joint(skeleton.find_bone("Chest"),Basis(Vector3.LEFT,deg_to_rad(4.5)*weight))
	if kind in [1,2,3] and blend > 0:
		# R3 deer, zheng and bo were scaled as entire animals, so their flanks
		# run wider than the fox. Open the lower leg, keeping the sole level.
		var angle: float = [.0,.46,.84,.63][kind]
		for side in [-1,1]:
			var tag := ".L" if side==1 else ".R"
			var knee := skeleton.find_bone("Shin"+tag)
			var ankle := skeleton.find_bone("Foot"+tag)
			var turn := Basis(Vector3.BACK,side*angle*blend)
			_rotate_joint(knee,turn)
			_rotate_joint(ankle,turn.inverse())
	tack.fit(blend,skeleton)
	if host.staff.visible:
		# Keep the actual attack trace untouched. Off duty, rest the staff
		# against the cape so both hands can reach forward in the saddle.
		var shoulder := Vector3(-.28,.62,.25)
		var diagonal := Quaternion(Vector3.UP,Vector3(.68,.72,.15).normalized())
		var stow := model.global_transform*Transform3D(TURN*Basis(diagonal).scaled(Vector3.ONE*.84),TURN*shoulder)
		staff_visual.global_transform = stow.interpolate_with(host.staff.global_transform,action)

func _rotate_joint(joint: int, shift: Basis) -> void:
	var pose := skeleton.get_bone_global_pose(joint)
	pose.basis = shift*pose.basis
	skeleton.set_bone_global_pose(joint,pose)

func _aim_arm(chain: Vector3i, target: Vector3, weight: float) -> void:
	var a := skeleton.get_bone_global_pose(chain.x).origin
	var b := skeleton.get_bone_global_pose(chain.y).origin
	var c := skeleton.get_bone_global_pose(chain.z).origin
	var reach := target-a
	var dir := reach.normalized()
	var upper := a.distance_to(b)
	var lower := b.distance_to(c)+.063
	var span := clampf(reach.length(),absf(upper-lower)+.001,upper+lower-.001)
	var along := (upper*upper-lower*lower+span*span)/(2.*span)
	var pole := Vector3(signf(a.x)*.68,-1,-.27).slide(dir).normalized()
	var elbow := a+dir*along+pole*sqrt(maxf(0,upper*upper-along*along))
	var first := Quaternion((b-a).normalized(),(elbow-a).normalized())
	_rotate_joint(chain.x,Basis(Quaternion.IDENTITY.slerp(first,weight)))
	b = skeleton.get_bone_global_pose(chain.y).origin
	c = skeleton.get_bone_global_pose(chain.z).origin
	var second := Quaternion((c-b).normalized(),(target-b).normalized())
	_rotate_joint(chain.y,Basis(Quaternion.IDENTITY.slerp(second,weight)))
