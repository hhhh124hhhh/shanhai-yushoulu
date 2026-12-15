extends Node3D
## Temporary display layer. Read the R3 socket, never move it. Original
## straps, mane and stirrups are restored on the last dismount frame.
const F = preload("res://forms.gd")
var animal: Node3D
var socket: Node3D
var reins: Array[MeshInstance3D] = []
var leather: StandardMaterial3D
var irons: Array[Node3D] = []
var straps: Array[Node3D] = []
var saved: Dictionary = {}
var active := false
# Extra transverse knots in metres, from grip through shoulder, mane and
# cheek to bit. The cubic centreline retains its gravity-driven vertical sag.
# The white lion needs more room than the deer; one scalar for all species
# would pass through the bronze plates and the layered snow mane.
const CLEARANCE = {
	1:[0.,.030,.08,.134,.143,.121,.096,.0],
	2:[0.,.14,.335,.572,.634,.547,.402,.0],
	3:[0.,.095,.302,.528,.409,.394,.555,.0],
	5:[0.,.19,.476,.91,.978,.79,.756,.0],
}

func _ready() -> void:
	name = "RiderTack"
	leather = StandardMaterial3D.new()
	leather.resource_name = "Mat_CurvedLeather"
	leather.vertex_color_use_as_albedo = true
	leather.vertex_color_is_srgb = true
	leather.roughness = .83
	leather.cull_mode = BaseMaterial3D.CULL_DISABLED
	leather.set_meta(&"lookdev_matte",true)
	for i in range(2):
		var strap := MeshInstance3D.new()
		strap.name = "LeatherReinL" if i==0 else "LeatherReinR"
		strap.mesh = ImmediateMesh.new()
		add_child(strap)
		reins.append(strap)
		straps.append(F.beam(self,Vector3.ZERO,Vector3.UP,.014,.014,Color("#a16f32"),6))
		irons.append(F.oval(self,Vector3.ZERO,Vector3(.087,.026,.111),Color("#473629")))
	hide()

func bind(mount: Node3D) -> void:
	if animal == mount:
		return
	reset()
	animal = mount
	socket = animal.fox.socket if animal.kind == 0 else animal.saddle
	saved.clear()
	for item: Node3D in socket.get_children():
		saved[item] = item.transform
	for item in animal.dorsal_folds:
		saved[item] = item.transform

func reset() -> void:
	hide()
	if not active:
		return
	active = false
	if not is_instance_valid(animal):
		return
	for item: Node3D in saved:
		item.transform = saved[item]
		if item.has_meta(&"rider_replaced"):
			item.show()

func fit(blend: float, sk: Skeleton3D) -> void:
	if not is_instance_valid(animal) or blend < .01:
		reset()
		return
	active = true
	var kind: int = animal.kind
	var fold := smoothstep(.02,.63,blend)
	for item: Node3D in saved:
		var rest: Transform3D = saved[item]
		if item.has_meta(&"rider_replaced"):
			item.visible = blend < .64
		elif item.get_parent() == animal.head:
			var fold_back := Basis.from_scale(Vector3(1,1,lerpf(1,.55,fold)))
			item.transform = Transform3D(fold_back*rest.basis,fold_back*rest.origin)
		elif item in animal.dorsal_folds:
			# Press just the crests under the occupied saddle flat against
			# the back; their meshes and unmounted profiles are unchanged.
			var adjustment := Basis.from_scale(Vector3(1,lerpf(1,.16,fold),1))
			var ground := Vector3(0,socket.position.y-.183,0)
			item.transform = Transform3D(adjustment*rest.basis,ground+adjustment*(rest.origin-ground))
		elif animal.herd==null and kind in [1,2,3,5] and item is MeshInstance3D:
			var width := (.65 if kind==5 else .38)/(animal.scale.x*.56)
			item.transform = Transform3D(Basis.from_scale(Vector3(lerpf(1,width,fold),1,1))*rest.basis,rest.origin)
	visible = blend >= .64
	if not visible:
		return
	for i in range(2):
		var side := float(i*2-1)
		var suffix := ".L" if i==0 else ".R"
		var grip := _point(sk,"Hand"+suffix,Vector3(0,-.055,.011))
		var bridle: Vector3
		if kind==0:
			var fox := animal.fox as Skeleton3D
			bridle = to_local(fox.to_global(fox.get_bone_global_pose(fox.find_bone("Head"))*Vector3(.345*side,-.015,-.347)))
		elif kind==4:
			bridle = to_local(socket.to_global(Vector3(.226*side,-.23,-1.31)))
		elif animal.herd!=null:
			bridle = to_local(animal.head.to_global(animal.herd.contact(side)))
		else:
			bridle = to_local(animal.head.to_global(Vector3(.39*side,-.164,.084)))
		_drape(reins[i],grip,bridle,side)
		irons[i].visible = kind==0
		straps[i].visible = kind==0
		if kind==0:
			var sole := _point(sk,"Foot"+suffix,Vector3(0,-.123,.051))
			irons[i].position = sole
			_align(straps[i],to_local(socket.to_global(Vector3(.433*side,1.72,.086))),sole+Vector3(0,0,.061))

func _point(sk: Skeleton3D, label: String, delta: Vector3) -> Vector3:
	var id := sk.find_bone(label)
	var pose := sk.get_bone_global_pose(id)
	return to_local(sk.to_global(pose*(sk.get_bone_global_rest(id).basis.inverse()*delta)))

func _align(segment: Node3D, a: Vector3, b: Vector3) -> void:
	var span := b-a
	segment.position = (a+b)*.5
	segment.basis = Basis(Quaternion(Vector3.UP,span.normalized()))*Basis.from_scale(Vector3(1,span.length()+.003,1))

# A short turn around the glove, then one loaded cubic. The midpoint drops
# in world gravity; each control point moves with the corresponding end.
func _drape(strap: MeshInstance3D, grip: Vector3, bit: Vector3, side: float) -> void:
	var line := PackedVector3Array()
	var delta := bit-grip
	var axis := delta.normalized()
	var down := global_basis.inverse()*Vector3.DOWN
	var outside := Vector3.RIGHT*side
	var sag := clampf(delta.slide(down.normalized()).length()*.235,.055,.255)
	if animal.kind==0: sag *= .62
	var start := grip-axis*.074+down*.045+outside*.018
	var a := grip+axis*.057+down*.018+outside*.009
	for j in 5:
		line.append(start.bezier_interpolate(grip-axis*.022-down*.05,grip+axis*.016-down*.02,a,j*.25))
	var first := a+delta*.235+down*(sag*1.48)+outside*.024
	var second := bit-delta*.33+down*(sag*1.26)+outside*.052
	var profile:Array=CLEARANCE[animal.kind] if animal.herd!=null else []
	for j in range(1,19):
		var t:=float(j)/18.
		var point:=a.bezier_interpolate(first,second,bit,t)
		if not profile.is_empty():
			var u:=t*(profile.size()-1)
			var k:=mini(floori(u),profile.size()-2)
			var spread:=cubic_interpolate(profile[k],profile[k+1],profile[maxi(0,k-1)],profile[mini(k+2,profile.size()-1)],u-k)
			point+=outside*spread
		line.append(point)
	strap.set_meta(&"centerline",line)
	var surface := strap.mesh as ImmediateMesh
	surface.clear_surfaces()
	# Six-sided oval leather with a narrow honey-coloured rolled edge.
	# Emit a connected strip per facet instead of allocating nodes per segment.
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for j in line.size():
		var tangent := (line[mini(j+1,line.size()-1)]-line[maxi(0,j-1)]).normalized()
		var across := tangent.cross(down).normalized()
		if across.length_squared()<.1: across=outside
		var broad := across.cross(tangent).normalized()
		for k in 6:
			var angle := TAU*float(k)/6.
			points.append(line[j]+broad*(.013*cos(angle))+across*(.0075*sin(angle)))
			normals.append((broad*cos(angle)+across*(1.7*sin(angle))).normalized())
	surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES,leather)
	for j in range(line.size()-1):
		for k in 6:
			var idx := 6*j+k
			var next := 6*j+(k+1)%6
			var tint := Color("#572f1d") if k==1 or k==4 else Color("#81502f")
			for v in [idx,next,idx+6,next,next+6,idx+6]:
				surface.surface_set_color(tint)
				surface.surface_set_normal(normals[v])
				surface.surface_add_vertex(points[v])
	surface.surface_end()
