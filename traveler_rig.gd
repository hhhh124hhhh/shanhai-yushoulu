extends Skeleton3D

const SIDES := ["L","R"]
const RADIAL_SEGMENTS := 24
const Land = preload("res://landscape.gd")

var source_nodes: Array[Node3D] = []
var source_offsets: Array[Transform3D] = []
var rest_points: Array[Vector3] = []
var driven: Array[Transform3D] = []
var feet: Array[int] = []
var chest_index := -1
var coat: StandardMaterial3D
var skin_tone: StandardMaterial3D
var bind_skin: Skin

func build(upper: Node3D, head: Node3D, arms: Array[Node3D], forearms: Array[Node3D],
		legs: Array[Node3D], knees: Array[Node3D]) -> void:
	name = "TravelerSkeleton"
	var root := bone("Root",-1,null,Vector3.ZERO)
	var hips := bone("Pelvis",root,upper,Vector3(0.0,0.79,0.0))
	var waist := bone("Spine",hips,upper,Vector3(0.0,1.02,0.0))
	var chest := bone("Chest",waist,upper,Vector3(0.0,1.27,0.0))
	chest_index = chest
	var collar := bone("Neck",chest,upper,Vector3(0.0,1.46,0.0))
	var skull := bone("Head",collar,head,Vector3(0.0,1.55,-0.025))
	var arm_bones: Array[Vector3i] = []
	var leg_bones: Array[Vector3i] = []
	for side in range(2):
		var label: String = SIDES[side]
		var shoulder := arms[side].position
		var clavicle := bone("Clavicle"+label,chest,upper,shoulder*Vector3(0.60,1,1))
		var arm := bone("UpperArm"+label,clavicle,arms[side],shoulder)
		var elbow := bone("Forearm"+label,arm,forearms[side],forearms[side].position)
		var wrist := bone("Hand"+label,elbow,forearms[side],forearms[side].position+Vector3.DOWN*0.285)
		arm_bones.append(Vector3i(arm,elbow,wrist))
		var thigh := bone("Thigh"+label,hips,legs[side],legs[side].position)
		var knee := bone("Shin"+label,thigh,knees[side],legs[side].position+knees[side].position)
		var foot := bone("Foot"+label,knee,knees[side],rest_points[knee]+Vector3(0,-0.35,-0.08))
		feet.append(foot)
		leg_bones.append(Vector3i(thigh,knee,foot))
	reset_bone_poses()
	bind_skin = create_skin_from_rest_transforms()
	coat = dyed(Color("#4c8c92"))
	skin_tone = dyed(Color("#d99a74"))
	var trousers := dyed(Color("#293742"))
	var boot := dyed(Color("#443732"))
	var hem := dyed(Color("#ae8557"))
	var undercoat := dyed(Color("#203e4c"))
	var lapel := dyed(Color("#6d5541"))
	var leather_edge := dyed(Color("#785c45"))

	tube("TailoredTunic",coat,Vector3.UP,[
		ring(Vector3(0,.73,.014),.351,.185,hips,waist,0.10),
		ring(Vector3(0,.87,.014),.325,.189,hips,waist,0.27),
		ring(Vector3(0,1.02,.006),.238,.166,hips,waist,0.86),
		ring(Vector3(0,1.15,.014),.249,.178,waist,chest,0.48),
		ring(Vector3(0,1.32,.016),.314,.184,waist,chest,0.92),
		ring(Vector3(0,1.42,.010),.289,.161,chest,collar,0.12),
		ring(Vector3(0,1.50,.008),.134,.101,chest,collar,0.83),
	])
	tube("LinedWaistWrap",lapel,Vector3.UP,[
		ring(Vector3(0,.986,.011),.271,.179,hips,waist,.72),
		ring(Vector3(0,1.007,.010),.264,.181,hips,waist,.82),
		ring(Vector3(0,1.047,.010),.260,.181,hips,waist,.92),
		ring(Vector3(0,1.061,.010),.261,.182,hips,waist,.94),
	])
	tube("WovenHem",hem,Vector3.UP,[
		ring(Vector3(0,.75,.014),.350,.191,hips,waist,0.12),
		ring(Vector3(0,.79,.014),.343,.196,hips,waist,0.17),
	])
	tube("IndigoBorder",undercoat,Vector3.UP,[
		ring(Vector3(0,.79,.014),.343,.196,hips,waist,0.17),
		ring(Vector3(0,.842,.014),.334,.198,hips,waist,0.23),
	])
	tube("UnderTunic",undercoat,Vector3.UP,[
		ring(Vector3(0,.69,.014),.216,.132,hips,waist),
		ring(Vector3(0,.80,.014),.283,.159,hips,waist,0.18),
		ring(Vector3(0,.95,.014),.280,.161,hips,waist,0.52),
	])
	tube("InnerCollar",skin_tone,Vector3.UP,[
		ring(Vector3(0,1.46,.007),.100,.098,collar,skull),
		ring(Vector3(0,1.52,-.014),.093,.088,collar,skull,0.30),
		ring(Vector3(0,1.60,-.025),.113,.090,collar,skull,0.87),
	])
	for side in range(2):
		var arm := arm_bones[side]
		var leg := leg_bones[side]
		var starting := rest_points[arm.x]
		var elbow := rest_points[arm.y]
		var wrist := rest_points[arm.z]
		tube("ClothSleeve"+SIDES[side],coat,Vector3.DOWN,[
			ring(starting+Vector3.UP*.075,.071,.071,arm.x,arm.y),
			ring(starting+Vector3.DOWN*.031,.116,.113,arm.x,arm.y),
			ring(elbow+Vector3.UP*.092,.096,.097,arm.x,arm.y,0.14),
			ring(elbow,.084,.087,arm.x,arm.y,0.50),
			ring(elbow+Vector3.DOWN*.092,.081,.077,arm.x,arm.y,0.87),
			ring(wrist+Vector3.UP*.043,.064,.067,arm.y,arm.z,0.10),
		])
		tube("ShoulderGuard"+SIDES[side],lapel,Vector3.DOWN,[
			ring(starting+Vector3.UP*.082,.048,.062,arm.x,arm.y),
			ring(starting+Vector3.UP*.044,.103,.117,arm.x,arm.y),
			ring(starting+Vector3.DOWN*.022,.127,.121,arm.x,arm.y),
			ring(starting+Vector3.DOWN*.074,.112,.105,arm.x,arm.y,.08),
		])
		tube("FoldedCuff"+SIDES[side],undercoat,Vector3.DOWN,[
			ring(wrist+Vector3.UP*.146,.084,.082,arm.x,arm.y,.95),
			ring(wrist+Vector3.UP*.099,.078,.078,arm.y,arm.z,.01),
			ring(wrist+Vector3.UP*.069,.072,.074,arm.y,arm.z,.05),
		])
		tube("SleeveBinding"+SIDES[side],hem,Vector3.DOWN,[
			ring(wrist+Vector3.UP*.070,.073,.074,arm.y,arm.z,0.05),
			ring(wrist+Vector3.UP*.042,.068,.070,arm.y,arm.z,0.13),
		])
		tube("Palm"+SIDES[side],skin_tone,Vector3.DOWN,[
			ring(wrist+Vector3.UP*.045,.043,.047,arm.y,arm.z,0.60),
			ring(wrist,.058,.054,arm.y,arm.z,0.94),
			ring(wrist+Vector3.DOWN*.056,.049,.044,arm.z,arm.z),
			ring(wrist+Vector3.DOWN*.073,.015,.020,arm.z,arm.z),
		])
		var hip := rest_points[leg.x]
		var shin := rest_points[leg.y]
		var ankle := rest_points[leg.z]
		tube("FieldTrousers"+SIDES[side],trousers,Vector3.DOWN,[
			ring(hip+Vector3.UP*.095,.083,.091,hips,leg.x,0.46),
			ring(hip+Vector3.DOWN*.056,.120,.118,hips,leg.x,0.95),
			ring(shin+Vector3.UP*.095,.100,.102,leg.x,leg.y,0.12),
			ring(shin+Vector3.FORWARD*.019,.094,.092,leg.x,leg.y,0.50),
			ring(shin+Vector3(0,-.104,-.032),.103,.090,leg.x,leg.y,0.94),
			ring(ankle+Vector3.UP*.095,.074,.080,leg.y,leg.z,0.12),
		])
		tube("AnkleWrap"+SIDES[side],leather_edge,Vector3.UP,[
			ring(ankle+Vector3.UP*.102,.080,.086,leg.y,leg.z,.16),
			ring(ankle+Vector3.UP*.124,.084,.091,leg.y,leg.z,.13),
			ring(ankle+Vector3.UP*.145,.083,.092,leg.y,leg.z,.12),
		])
		tube("Boot"+SIDES[side],boot,Vector3.UP,[
			ring(ankle+Vector3(0,-.079,-.063),.005,.005,leg.z,leg.z),
			ring(ankle+Vector3(0,-.079,-.063),.089,.148,leg.z,leg.z),
			ring(ankle+Vector3(0,-.047,-.063),.104,.159,leg.z,leg.z),
			ring(ankle+Vector3(0,.017,-.049),.092,.138,leg.z,leg.z),
			ring(ankle+Vector3(0,.075,.009),.073,.086,leg.y,leg.z,0.54),
			ring(ankle+Vector3.UP*.118,.078,.083,leg.y,leg.z,0.16),
		])

func bone(label: String, parent_index: int, source: Node3D, point: Vector3) -> int:
	var id := get_bone_count()
	add_bone(label)
	set_bone_parent(id,parent_index)
	var parent_point := rest_points[parent_index] if parent_index >= 0 else Vector3.ZERO
	set_bone_rest(id,Transform3D(Basis.IDENTITY,point-parent_point))
	source_nodes.append(source)
	rest_points.append(point)
	driven.append(Transform3D.IDENTITY)
	var rest := Transform3D(Basis.IDENTITY,point)
	source_offsets.append(relative_to_actor(source).affine_inverse()*rest if source != null else rest)
	return id

func relative_to_actor(source: Node3D) -> Transform3D:
	var actor := get_parent()
	var xform := source.transform
	var node := source.get_parent_node_3d()
	while node != actor and node != null:
		xform = node.transform*xform
		node = node.get_parent_node_3d()
	return xform

func apply_pose(chest_load: Vector3, planting: Array[bool], foot_weight: float) -> void:
	var actor := get_parent() as Node3D
	var actor_basis := actor.global_basis.orthonormalized()
	for id in range(1,get_bone_count()):
		var parent_index := get_bone_parent(id)
		var pose := relative_to_actor(source_nodes[id])*source_offsets[id]
		if id == chest_index:
			pose.basis = pose.basis*Basis.from_euler(chest_load)
		var foot := feet.find(id)
		if foot >= 0 and foot < planting.size() and planting[foot] and foot_weight > 0.0:
			var at := actor.to_global(pose.origin)
			var dx := Land.elevation(at.x+0.16,at.z)-Land.elevation(at.x-0.16,at.z)
			var dz := Land.elevation(at.x,at.z+0.16)-Land.elevation(at.x,at.z-0.16)
			var normal := Vector3(-dx,0.32,-dz).normalized()
			var right := actor_basis.x.slide(normal).normalized()
			var foot_basis := actor_basis.inverse()*Basis(right,normal,right.cross(normal))
			pose.basis = pose.basis.orthonormalized().slerp(foot_basis,foot_weight).scaled_local(pose.basis.get_scale())
		driven[id] = pose
		set_bone_pose(id,driven[parent_index].affine_inverse()*pose)

func dyed(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.91
	# These instance-local references are live targets for character customization.
	material.rim_enabled = true
	material.rim = 0.45
	material.rim_tint = 0.65
	material.set_meta(&"lookdev_matte", true)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

func ring(center: Vector3, breadth: float, depth: float, first: int, second: int,
		blend := 0.0) -> Array:
	return [center,Vector2(breadth,depth),first,second,blend]

func tube(label: String, material: StandardMaterial3D, axis: Vector3, rows: Array) -> void:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tangent := Vector3.RIGHT
	var across := axis.cross(tangent)
	for row in range(rows.size()-1):
		for point in RADIAL_SEGMENTS:
			var a := TAU*float(point)/RADIAL_SEGMENTS
			var b := TAU*float(point+1)/RADIAL_SEGMENTS
			vertex(builder,rows[row],a,tangent,across)
			vertex(builder,rows[row+1],b,tangent,across)
			vertex(builder,rows[row],b,tangent,across)
			vertex(builder,rows[row],a,tangent,across)
			vertex(builder,rows[row+1],a,tangent,across)
			vertex(builder,rows[row+1],b,tangent,across)
	builder.index()
	var panel := MeshInstance3D.new()
	panel.name = label
	panel.mesh = builder.commit()
	panel.skin = bind_skin
	panel.skeleton = NodePath("..")
	panel.material_override = material
	panel.custom_aabb = AABB(Vector3(-1.4,-0.6,-1.4),Vector3(2.8,3.5,2.8))
	add_child(panel)

func vertex(builder: SurfaceTool, row: Array, angle: float, u: Vector3, v: Vector3) -> void:
	var size: Vector2 = row[1]
	var center: Vector3 = row[0]
	var blend: float = row[4]
	var broad_fold := cos(3.0*angle+center.y*3.8)
	var fine_fold := cos(6.0*angle-center.y*7.1)
	var shade := 0.79+0.15*smoothstep(-0.6,0.9,broad_fold)+0.06*smoothstep(-0.4,0.9,fine_fold)
	builder.set_color(Color(shade,shade,shade))
	builder.set_uv(Vector2(angle/TAU,center.y*0.5))
	builder.set_normal((u*cos(angle)/size.x+v*sin(angle)/size.y).normalized())
	builder.set_bones(PackedInt32Array([row[2],row[3],0,0]))
	builder.set_weights(PackedFloat32Array([1.0-blend,blend,0.0,0.0]))
	var flute := 1.0 + 0.019*broad_fold + 0.008*fine_fold
	builder.add_vertex(center+(u*cos(angle)*size.x+v*sin(angle)*size.y)*flute)
