extends RefCounted
## R6: leave all locomotion, contact and combat poses in Beast. Only replace
## the render layer. The imported skinned mesh and .glb rest axes are retained.
const Production = preload("res://production_assets.gd")
const F = preload("res://forms.gd")
const FELT = preload("res://saddle_cloth.gd")
const STEM := ["","tingfeng_deer","liejin_zheng","danxun_jiao","","jianmu_baize"]
const HEIGHT := [0.,1.53,1.36,1.42,0.,1.58]
const SIZE := [1.,1.26,1.53,1.34,1.,1.48]
const MOUNT := [Vector3.ZERO,Vector3(0,2.16,.17),Vector3(0,1.89,.05),Vector3(0,1.96,.07),Vector3.ZERO,Vector3(0,2.13,.11)]
const BIT := [Vector3.ZERO,Vector3(.178,-.125,-.67),Vector3(.267,-.21,-.715),Vector3(.245,-.1,-.715),Vector3.ZERO,Vector3(.427,-.11,-.595)]
const LIMBS := ["ForeL","HindL","ForeR","HindR"]
const TAILS := [0,1,5,1,0,3]
static var variants := {}
var asset: Node3D
var anchor: Node3D
var skin: Skeleton3D
var ids := {}
var axes := {}
var rest := {}
var kind: int

func attach(host: Node3D) -> bool:
	kind = host.kind
	asset = Production.scene("res://assets/models/"+STEM[kind]+".glb")
	if asset==null: return false
	anchor = asset.find_child("MountAnchor",true,false)
	var skeletons := asset.find_children("*","Skeleton3D",true,false)
	if skeletons.size()!=1 or anchor==null:
		asset.free()
		return false
	skin = skeletons.front() as Skeleton3D
	var anim := asset.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if anim!=null:
		anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		anim.stop()
		for clip: String in ["Idle_Breathe","Run"]:
			if anim.has_animation(clip): anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	skin.reset_bone_poses()
	for i in skin.get_bone_count():
		var label := String(skin.get_bone_name(i))
		ids[label]=i
		var parent := skin.get_bone_parent(i)
		var previous := skin.get_bone_global_rest(parent).basis if parent>=0 else Basis.IDENTITY
		axes[label]=previous.orthonormalized().get_rotation_quaternion()
		rest[label]=skin.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
	for label in ["Head","Neck","Tail","Spine","ForeL","HindL","ForeR","HindR","ForeLHock","HindLHock","ForeRHock","HindRHock"]:
		if not ids.has(label):
			push_warning(STEM[kind]+": missing joint "+label)
			asset.free()
			return false
	asset.name = "HerdModel"
	host.rig.add_child(asset)
	_calibrate()
	# Invisible movement targets, identical to the procedural actors. Avoid
	# allocating hundreds of unused meshes when the production skin is loaded.
	var tall: float=HEIGHT[kind]
	host.scale = Vector3.ONE * SIZE[kind]
	host.head = F.pivot(host.rig,Vector3(0,tall+(.94 if kind==1 else .61),-.88))
	for side in [-1.,1.]:
		for rear in [-1.,1.]:
			var leg := F.pivot(host.rig,Vector3(.37*side,tall-.10,rear*.60))
			host.legs.append(leg)
			host.knees.append(F.pivot(leg,Vector3(0,-(tall-.18)*.42,.10)))
			host.foot_neutral.append(leg.position+Vector3(0,-leg.position.y+.105,-.055))
	for i in range(TAILS[kind]):
		var spread: float = i-(TAILS[kind]-1)*.5
		var tail := F.pivot(host.rig,Vector3(spread*.065,tall+.07,.77))
		tail.rotation.y = -spread*(.115 if kind==2 else .13 if kind==5 and not host.owned else .18)
		if kind==2 or (kind==5 and not host.owned):
			var tip := Vector3(0,.26+.27*(1.-absf(spread)*.32)+.37,1.94-absf(spread)*.13) if kind==2 else Vector3(0,.42+.15*(1.-absf(spread))+.37,1.62-absf(spread)*.17)
			tail.set_meta(&"silhouette_tip",tip)
		host.tails.append(tail)
	# Original gameplay seat is authoritative if a future export goes astray.
	var at: Vector3 = MOUNT[kind]
	if anchor.position.is_equal_approx(at): at=anchor.position
	host.saddle = F.pivot(host.rig,at)
	host.saddle.name = "RideAnchor"
	return true

func _calibrate() -> void:
	var ldr := RenderingServer.get_current_rendering_method()=="gl_compatibility"
	for mesh: MeshInstance3D in asset.find_children("*","MeshInstance3D",true,false):
		mesh.extra_cull_margin=.75
		for i in mesh.mesh.get_surface_count():
			var src:=mesh.get_active_material(i) as StandardMaterial3D
			if src==null: continue
			var key:=src.get_instance_id()
			if not variants.has(key):
				var mat := src.duplicate() as StandardMaterial3D
				mat.vertex_color_use_as_albedo=true
				mat.set_meta(&"lookdev_matte",true)
				var id:=mat.resource_name.to_lower()
				if "eye" not in id and "iris" not in id and "pupil" not in id:
					if "bronze" not in id and "gold" not in id and "gilt" not in id and "antler" not in id:
						mat.roughness=maxf(.8,mat.roughness)
						mat.metallic_specular=.23
					if "fur" in id or "mane" in id or "tuft" in id:
						mat.rim_enabled=true
						mat.rim=.32
						mat.rim_tint=.84
					if "glow" not in id and "antler" not in id and "gilt" not in id:
						mat.albedo_color=mat.albedo_color.darkened(.24 if ldr else .10)
				variants[key]=mat
			mesh.set_surface_override_material(i,variants[key])

func _pose(label: String, q: Quaternion) -> void:
	if not ids.has(label):return
	var basis_q: Quaternion = axes[label]
	skin.set_bone_pose_rotation(ids[label],(basis_q.inverse()*q*basis_q*rest[label]).normalized())

func animate(host: Node3D, stride: float) -> void:
	_pose("Head",host.head.quaternion)
	for i in 4:
		var limb: String=LIMBS[i]
		_pose(limb,Production._cap_rotation(host.legs[i].quaternion,.96))
		_pose(limb+"Hock",Production._cap_rotation(host.knees[i].quaternion,1.25))
	for i in host.tails.size():
		var tail:Node3D=host.tails[i]
		var label := "Tail"+str(i+1)
		if not ids.has(label): label="Tail"
		# Rest geometry already contains the fan, so never double its yaw.
		_pose(label,Quaternion.from_euler(Vector3(tail.rotation.x,0,tail.rotation.z)))
		if label=="Tail" and ids.has("Tail1Mid"): label="Tail1"
		var wave:float=host.phase*2.8+i*.64+host.gait*.25
		_pose(label+"Mid",Quaternion(Vector3.UP,sin(wave)*(.09+stride*.08)))
		_pose(label+"Tip",Quaternion(Vector3.RIGHT,cos(wave-.7)*(.12+stride*.12)))
	for side in [-1.,1.]:
		_pose("EarL" if side<0 else "EarR",Quaternion(Vector3.FORWARD,side*.067*sin(host.phase*3.3+side)))

func contact(side: float) -> Vector3:
	var point:Vector3=BIT[kind]
	point.x*=side
	return point

func tack(host: Node3D) -> void:
	if host.saddle.has_node("HerdEmbroideredPad"): return
	FELT.mount_herd(host.saddle,kind)
	for side in [-1.,1.]:
		var bit:=contact(side)
		var loop := MeshInstance3D.new()
		loop.name="CheekRingL" if side<0 else "CheekRingR"
		var ring:=TorusMesh.new()
		ring.outer_radius=.043
		ring.inner_radius=.031
		ring.rings=14
		ring.ring_segments=6
		loop.mesh=ring
		loop.material_override=F.material(Color("#b07b36"))
		loop.rotation.z=PI*.5
		loop.position=bit
		host.head.add_child(loop)
		# Slim cheek strap sloping up from the brass cheekpiece, never through
		# the eye or over a brow. Extra control points soften the leather bend.
		var path: Array[Vector3]=[]
		var upper := Vector3(side*[0.,.34,.37,.35,0.,.50][kind],.18,.035)
		var outer := Vector3(side*.075,0,0)
		for i in 11:
			path.append(bit.bezier_interpolate(bit+outer+Vector3(0,-.085,.13),upper+outer+Vector3(0,-.33,-.11),upper,i*.1))
		F.arc(host.head,path,.015,Color("#633d24"))
