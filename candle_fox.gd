extends Skeleton3D

const COAT = Color("#b1482a")
const MANE = Color("#ec9554")
const CREAM = Color("#f5d3a1")
const SOOT = Color("#30202d")
const BRASS = Color("#efa757")
const LEATHER = Color("#252c37")
const FOX_ASSET := "res://assets/models/zhuwei_fox.glb"
const PALETTE = preload("res://fox_coat.gdshader")
const Steps = preload("res://ground_steps.gd")
const TROT: Array[float] = [0.0,0.54,0.50,0.04]
const CANTER: Array[float] = [0.0,0.39,0.10,0.52]

static var fox_geometry: Mesh
static var fox_bind: Skin
static var fox_mats: Array[StandardMaterial3D] = []
static var shared_mesh: ArrayMesh
static var shared_skin: Skin
static var shared_material: ShaderMaterial

var origins: Array[Vector3] = []
var geometry: SurfaceTool
var neck: int
var skull: int
var ears: Array[int] = []
var tail_focus := 0.0
var attention := 0.0
var vigilance := 0.0
var tail_joints: Array[Vector3i] = []
var leg_joints: Array[Vector2i] = []
var socket: BoneAttachment3D
var foot_neutral: Array[Vector3] = []
var foot_timing: Array[float] = [0.0,0.54,0.50,0.04]
var fast_gait := false
var gait_mix := 0.0

func build(has_tack: bool) -> void:
	var body := joint("Body", -1, Vector3.ZERO)
	var hips := joint("Rump", body, Vector3(0, 1.28, 0.60))
	neck = joint("Neck", body, Vector3(0, 1.32, -0.58))
	skull = joint("Head", neck, Vector3(0, 1.85, -1.08))
	for side in [-1.0, 1.0]:
		for rear in [false, true]:
			var tag := ("Hind" if rear else "Fore") + ("L" if side < 0 else "R")
			var z := 0.64 if rear else -0.73
			var hip := joint(tag, hips if rear else body, Vector3(side*0.34, 1.24, z))
			var knee := joint(tag+"Hock", hip, Vector3(side*0.39, 0.59, z+(-0.24 if rear else 0.13)))
			leg_joints.append(Vector2i(hip, knee))
			foot_neutral.append(Vector3(side*0.39,0.12,z-0.06))
	for row in range(3):
		for column in range(3):
			var n := str(row*3+column+1)
			var root := Vector3((column-1)*0.18, 1.36+row*0.06, 0.92)
			var span := Vector3((column-1)*(0.88+row*0.51), 0.20+row*0.51, 1.34+row*0.12)
			var mid := root+span
			var tip := mid+Vector3((column-1)*0.44, 0.69+row*0.12, 1.03-row*0.19)
			var a := joint("Tail"+n, hips, root)
			var b := joint("Tail"+n+"Mid", a, mid)
			var c := joint("Tail"+n+"Tip", b, tip)
			tail_joints.append(Vector3i(a,b,c))
	# Append after all legacy joints to keep the controller IDs stable.
	for side in [-1.,1.]:
		ears.append(joint("EarL" if side<0 else "EarR",skull,Vector3(.253*side,2.112,-1.113)))
	reset_bone_poses()
	if fox_geometry == null and ResourceLoader.exists(FOX_ASSET):
		_prepare_skin()
	if fox_geometry == null and shared_mesh == null:
		geometry = SurfaceTool.new()
		geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
		sculpt(body, hips)
		geometry.index()
		geometry.generate_normals()
		shared_mesh = geometry.commit()
		shared_skin = create_skin_from_rest_transforms()
		shared_material = ShaderMaterial.new()
		shared_material.shader = PALETTE
		geometry = null
	var model := MeshInstance3D.new()
	model.name = "CandleFoxSkinnedMesh"
	add_child(model)
	model.skeleton = NodePath("..")
	if fox_geometry != null:
		model.mesh = fox_geometry
		model.skin = fox_bind
		model.extra_cull_margin = .89
		model.set_meta(&"zhuwei_source",FOX_ASSET)
		for i in fox_mats.size():
			model.set_surface_override_material(i,fox_mats[i])
	else:
		model.mesh = shared_mesh
		model.skin = shared_skin
		model.material_override = shared_material
	socket = BoneAttachment3D.new()
	socket.bone_name = "Body"
	add_child(socket)
	if has_tack:
		add_tack(socket)

# Keep the existing procedural gait, foot planting, attack anticipation, camera
# probes and saddle frame. Use the exported skin's joint order, not a guessed
# index order. The mesh shares this exact rest space; the Blender root and
# non-deforming group parents fold into the existing Body / Rump controls.
func _prepare_skin() -> void:
	var source := load(FOX_ASSET) as PackedScene
	if source == null: return
	var asset := source.instantiate()
	var meshes := asset.find_children("*","MeshInstance3D",true,false)
	if meshes.size()==1 and _map_skin(meshes[0] as MeshInstance3D):
		asset.free()
		return
	push_warning("Unmatched Zhuwei skin, using procedural fox.")
	asset.free()

func _map_skin(model: MeshInstance3D) -> bool:
	var imported := model.get_node_or_null(model.skeleton) as Skeleton3D
	if imported == null or model.skin == null: return false
	var mapped := Skin.new()
	var seen := {}
	for i in model.skin.get_bind_count():
		var label := String(model.skin.get_bind_name(i))
		if label.is_empty():
			var bone := model.skin.get_bind_bone(i)
			if bone < 0: return false
			label = imported.get_bone_name(bone)
		if label in ["Root","Spine"]: label="Body"
		if label=="Tail": label="Rump"
		var joint_id := find_bone(label)
		if joint_id<0: return false
		seen[label] = true
		mapped.add_bind(joint_id,get_bone_global_rest(joint_id).affine_inverse())
	for i in get_bone_count():
		if not seen.has(String(get_bone_name(i))): return false
	var mats: Array[StandardMaterial3D] = []
	for i in model.mesh.get_surface_count():
		var source := model.get_active_material(i) as StandardMaterial3D
		if source==null: return false
		var m := source.duplicate() as StandardMaterial3D
		m.vertex_color_use_as_albedo = true
		m.set_meta(&"lookdev_matte",true)
		var id := m.resource_name.to_lower()
		if "eye" not in id and m.metallic < .3:
			m.roughness = maxf(.82,m.roughness)
			m.metallic_specular = .25
		# Preserve the fox's baked copper-gold vertex gradients. The LDR
		# Compatibility pass needs more headroom under the warm valley sun.
		var ldr := RenderingServer.get_current_rendering_method()=="gl_compatibility"
		if "eye" not in id and "stocking" not in id and "sable" not in id:
			var dye := .64 if ldr else .88
			if "whitefur" in id or "suncream" in id:
				dye = .59 if ldr else .84
			m.albedo_color *= Color(dye,dye,dye,1.)
		if "tailflame" in id:
			m.emission_enabled = true
			m.emission = Color("#ff9738")
			m.emission_energy_multiplier = .095 if ldr else .13
		elif "suncream" in id:
			m.emission_energy_multiplier = .13
		if "fur" in id:
			m.rim_enabled = true
			m.rim = .085 if ldr else .2
			m.rim_tint = .86
		mats.append(m)
	fox_geometry = model.mesh
	fox_bind = mapped
	fox_mats = mats
	return true

func joint(label: String, parent: int, at: Vector3) -> int:
	var id := get_bone_count()
	add_bone(label)
	set_bone_parent(id, parent)
	set_bone_rest(id, Transform3D(Basis.IDENTITY, at-origins[parent] if parent >= 0 else at))
	origins.append(at)
	return id

func sculpt(body: int, hips: int) -> void:
	loft([
		[Vector3(0,1.35,-1.05), Vector2(0.08,0.15), body],
		[Vector3(0,1.29,-0.81), Vector2(0.46,0.52), body],
		[Vector3(0,1.26,-0.43), Vector2(0.53,0.53), body],
		[Vector3(0,1.37,-0.01), Vector2(0.374,0.337), body, hips, 0.23],
		[Vector3(0,1.39,0.24), Vector2(0.338,0.302), body, hips, 0.48],
		[Vector3(0,1.35,0.53), Vector2(0.462,0.407), hips],
		[Vector3(0,1.34,0.83), Vector2(0.40,0.36), hips],
		[Vector3(0,1.4,1.07), Vector2(0.015,0.015), hips],
	], [COAT, CREAM], 24)
	loft([
		[Vector3(0,1.09,-0.76), Vector2(0.08,0.11), body],
		[Vector3(0,1.34,-0.86), Vector2(0.47,0.40), body, neck, 0.42],
		[Vector3(0,1.61,-0.96), Vector2(0.46,0.36), neck],
		[Vector3(0,1.80,-1.13), Vector2(0.34,0.27), neck, skull, 0.32],
		[Vector3(0,1.93,-1.17), Vector2(0.11,0.17), skull],
	], [MANE, CREAM], 24, Vector3.FORWARD)
	loft([
		[Vector3(0,1.94,-0.86), Vector2(0.08,0.085), skull],
		[Vector3(0,1.95,-1.06), Vector2(0.42,0.32), skull],
		[Vector3(0,1.93,-1.34), Vector2(0.36,0.28), skull],
		[Vector3(0,1.90,-1.43), Vector2(0.31,0.24), skull],
		[Vector3(0,1.88,-1.49), Vector2(0.272,0.206), skull],
		[Vector3(0,1.83,-1.57), Vector2(0.22,0.16), skull],
		[Vector3(0,1.78,-1.84), Vector2(0.12,0.09), skull],
		[Vector3(0,1.79,-1.91), Vector2(0.065,0.05), skull],
	], [MANE, CREAM], 40, Vector3.UP, true)
	oval(Vector3(0,1.805,-1.889), Vector3(0.107,0.066,0.081), skull, SOOT)
	for side in [-1.0, 1.0]:
		loft([
			[Vector3(side*0.25,2.08,-1.09), Vector2(0.22,0.15), skull],
			[Vector3(side*0.35,2.28,-1.06), Vector2(0.15,0.10), skull],
			[Vector3(side*0.52,2.62,-1.00), Vector2(0.012,0.013), skull],
		], [SOOT, MANE], 12, Vector3.FORWARD)
		loft([
			[Vector3(side*0.275,2.12,-1.222), Vector2(0.133,0.025), skull],
			[Vector3(side*0.36,2.29,-1.146), Vector2(0.096,0.023), skull],
			[Vector3(side*0.49,2.53,-1.055), Vector2(0.006,0.007), skull],
		], [Color("#f5b390")], 10, Vector3.FORWARD)
		oval(Vector3(side*0.252,1.997,-1.469), Vector3(0.054,0.061,0.102), skull, SOOT)
		oval(Vector3(side*0.286,1.999,-1.489), Vector3(0.024,0.034,0.053), skull, BRASS)
		oval(Vector3(side*0.304,2.002,-1.499), Vector3(0.008,0.032,0.016), skull, SOOT)
		oval(Vector3(side*0.309,2.015,-1.515), Vector3(0.004,0.008,0.009), skull, Color("#dccda9"))
		# Brow streak and cheek ruff share the head bone and the existing skin.
		loft([
			[Vector3(side*0.155,2.074,-1.445),Vector2(0.012,0.012),skull],
			[Vector3(side*0.248,2.116,-1.357),Vector2(0.048,0.03),skull],
			[Vector3(side*0.32,2.117,-1.274),Vector2(0.004,0.006),skull],
		],[CREAM],10)
		for i in 2:
			loft([
				[Vector3(side*0.22,1.9-i*0.078,-1.46),Vector2(0.042,0.039),skull],
				[Vector3(side*0.335,1.882-i*0.08,-1.28),Vector2(0.102,0.087),skull],
				[Vector3(side*(0.55-i*0.042),1.99-i*0.165,-1.05),Vector2(0.005,0.005),skull],
			],[CREAM],12)
		# A tapered flame strip along the cheek, in the skinned surface.
		loft([
			[Vector3(side*.267,1.93,-1.452),Vector2(.006,.006),skull],
			[Vector3(side*.395,1.922,-1.294),Vector2(.038,.028),skull],
			[Vector3(side*.498,1.982,-1.107),Vector2(.003,.003),skull],
		],[COAT],10)
		for tuft in range(3):
			var root := Vector3(side*(0.29+tuft*0.038),1.64+tuft*0.11,-1.03-tuft*0.035)
			loft([
				[root, Vector2(0.10,0.12), neck],
				[root+Vector3(side*0.16,-0.06,0.14), Vector2(0.12,0.10), neck],
				[root+Vector3(side*(0.30+0.04*tuft),-0.18,0.35), Vector2(0.007,0.007), neck],
			], [CREAM, MANE], 10)
	for pair in leg_joints:
		var hip := origins[pair.x]
		var knee := origins[pair.y]
		var paw := Vector3(knee.x,0.12,hip.z-0.06)
		loft([
			[hip+Vector3.UP*0.27, Vector2(0.12,0.17), pair.x],
			[hip, Vector2(0.23,0.30), pair.x],
			[hip.lerp(knee,0.58), Vector2(0.15,0.18), pair.x, pair.y, 0.20],
			[knee, Vector2(0.10,0.12), pair.x, pair.y, 0.75],
			[knee.lerp(paw,0.62), Vector2(0.08,0.105), pair.y],
			[paw, Vector2(0.105,0.125), pair.y],
		], [COAT, SOOT, SOOT], 14, Vector3.FORWARD)
		oval(paw+Vector3(0,-0.027,-0.067), Vector3(0.13,0.101,0.19), pair.y, SOOT)
	for pair in tail_joints:
		var a := origins[pair.x]
		var b := origins[pair.y]
		var c := origins[pair.z]
		loft([
			[a, Vector2(0.12,0.12), pair.x],
			[a.lerp(b,0.26)-Vector3.UP*0.09, Vector2(0.17,0.15), pair.x],
			[a.lerp(b,0.52)-Vector3.UP*0.12, Vector2(0.23,0.20), pair.x, pair.y, 0.16],
			[a.lerp(b,0.78)-Vector3.UP*0.09, Vector2(0.27,0.23), pair.x, pair.y, 0.45],
			[b, Vector2(0.28,0.23), pair.x, pair.y, 0.75],
			[b.lerp(c,0.32)+Vector3.UP*0.035, Vector2(0.28,0.235), pair.y],
			[b.lerp(c,0.60)+Vector3.UP*0.049, Vector2(0.23,0.19), pair.y, pair.z, 0.42],
			[b.lerp(c,0.83)+Vector3.UP*0.035, Vector2(0.16,0.13), pair.y, pair.z, 0.74],
			[c, Vector2(0.09,0.075), pair.z],
			[c+(c-b)*0.17, Vector2(0.037,0.034), pair.z],
			[c+(c-b)*0.29, Vector2(0.006,0.006), pair.z],
		], [COAT, MANE, BRASS], 20)

func oval(at: Vector3, size: Vector3, bone: int, color: Color) -> void:
	var rings := []
	for i in range(9):
		var angle := PI*i/8
		var width := maxf(0.002,sin(angle))
		rings.append([at+Vector3(0,0,cos(angle)*size.z), Vector2(size.x,size.y)*width, bone])
	loft(rings, [color], 12)

func loft(rings: Array, colors: Array, sides: int, up := Vector3.UP, eye_sockets := false) -> void:
	var points := PackedVector3Array()
	var shades := PackedColorArray()
	for i in range(rings.size()):
		var ring: Array = rings[i]
		var direction: Vector3 = rings[mini(i+1,rings.size()-1)][0]-rings[maxi(i-1,0)][0]
		direction = direction.normalized()
		var across := direction.cross(up).normalized()
		var vertical := across.cross(direction).normalized()
		var along := float(i)/(rings.size()-1)
		for k in range(sides):
			var angle := TAU*k/sides
			var tint: Color = colors[0]
			if colors.size() == 2:
				tint = tint.lerp(colors[1],smoothstep(0.15,0.76,-sin(angle)+0.06*cos(angle*5.0)))
			elif colors.size() == 3:
				tint = tint.lerp(colors[1],smoothstep(0.22,0.72,along))
				tint = tint.lerp(colors[2],smoothstep(0.61,0.84,along+cos(angle*3.0)*0.041))
			if colors.size() == 3 and colors[2] == BRASS:
				var edge := along+cos(angle*3.0)*0.041
				tint = tint.lerp(CREAM,smoothstep(0.78,0.96,edge))
				tint = tint.darkened(0.26*(1.0-smoothstep(0.0,0.082,absf(edge-0.59))))
			tint.a = smoothstep(0.70,1.0,along) if colors.size() == 3 and colors[2] == BRASS else 0.0
			shades.append(tint)
			var point: Vector3 = ring[0]+across*cos(angle)*ring[1].x+vertical*sin(angle)*ring[1].y
			if eye_sockets and absf(point.x) > 0.09:
				var recess := 1.0-smoothstep(0.0,1.0,Vector2((point.y-2.0)/0.105,(point.z+1.473)/0.126).length())
				point.x *= 1.0-0.20*recess
			points.append(point)
	for i in range(rings.size()-1):
		for k in range(sides):
			var next := (k+1)%sides
			var a := i*sides+k
			var b := i*sides+next
			var c := a+sides
			var d := b+sides
			for vertex in [a,b,c,b,d,c]:
				var ring: Array = rings[vertex/sides]
				var weight: float = ring[4] if ring.size() > 4 else 0.0
				geometry.set_bones(PackedInt32Array([ring[2],ring[3] if ring.size() > 3 else ring[2],0,0]))
				geometry.set_weights(PackedFloat32Array([1.0-weight,weight,0.0,0.0]))
				geometry.set_color(shades[vertex])
				geometry.add_vertex(points[vertex])

func add_tack(saddle: Node3D) -> void:
	var forms = preload("res://forms.gd")
	preload("res://saddle_cloth.gd").mount(saddle,true)
	for side in [-1.0,1.0]:
		forms.arc(saddle,[Vector3(side*0.41,1.71,0.11),Vector3(side*0.48,1.56,0.07),Vector3(side*0.56,1.36,-0.02)],0.026,BRASS).set_meta(&"rider_replaced",true)
		forms.oval(saddle,Vector3(side*0.56,1.36,-0.02),Vector3(0.082,0.044,0.13),LEATHER).set_meta(&"rider_replaced",true)

	# Only a partnered fox wears the noseband. It belongs to Head, never
	# Body: keep both cheek ends at the existing live rein attachment points.
	if fox_geometry != null:
		var cheek := BoneAttachment3D.new()
		cheek.name = "FoxBridle"
		cheek.bone_name = "Head"
		add_child(cheek)
		var band := MeshInstance3D.new()
		band.name = "CurvedNoseband"
		cheek.add_child(band)
		band.mesh = _noseband()
		# An inset stud on the leather return, before it enters the ruff.
		for side in [-1.,1.]:
			forms.oval(cheek,Vector3(.341*side,-.014,-.395),Vector3(.014,.017,.017),Color("#b88a4d"))

# R5's apparent strap was a background post behind the nose. The width here
# is 70% of its approx. 58 mm visual reference, not a scaled part of the GLB.
const BAND_WIDTH := .058 * .70
static var band_mesh: ArrayMesh

static func _noseband() -> ArrayMesh:
	if band_mesh != null:
		return band_mesh
	# Rest-space samples of the sculpt, muzzle crest to the bit. Curve both
	# edges together around the bridge, then taper below the orbital cup.
	var half := PackedVector3Array([
		Vector3(0,1.981,-1.682), Vector3(.055,1.975,-1.682),
		Vector3(.105,1.951,-1.681), Vector3(.145,1.910,-1.677),
		Vector3(.171,1.861,-1.663), Vector3(.201,1.835,-1.626),
		Vector3(.234,1.829,-1.554), Vector3(.289,1.833,-1.498),
		Vector3(.346,1.836,-1.470), Vector3(.345,1.835,-1.427)])
	var controls := PackedVector3Array()
	for i in range(half.size()-1,0,-1):
		controls.append(half[i]*Vector3(-1,1,1))
	controls.append_array(half)
	var path := PackedVector3Array()
	var last := controls.size()-1
	for i in last:
		for s in 3:
			path.append(controls[i].cubic_interpolate(controls[i+1],controls[maxi(0,i-1)],controls[mini(last,i+2)],s/3.))
	path.append(controls[last])
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cross_section := PackedVector2Array([
		Vector2(-1,0),Vector2(-.8,1),Vector2(.8,1),Vector2(1,0),
		Vector2(.8,-1),Vector2(-.8,-1)])
	for i in path.size():
		var p := path[i]
		var tangent := (path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		var nose := Vector3(p.x, maxf(.006,p.y-1.828),-.079)
		var outward := nose.slide(tangent).normalized()
		var across := tangent.cross(outward)
		var width := BAND_WIDTH * .5 * (1.-.32*smoothstep(.14,.24,absf(p.x)))
		for j in cross_section.size():
			var uv := cross_section[j]
			shape.set_color(Color("#995e37") if j==0 or j==3 else Color("#542e20"))
			shape.set_normal((outward*uv.y+across*pow(uv.x,3.)).normalized())
			shape.add_vertex(p-Vector3(0,1.85,-1.08)+width*across*uv.x+.004*outward*uv.y)
			if i>0:
				var n := cross_section.size()
				var a := n*i+j
				var b := n*i+(j+1)%n
				for idx in [a-n,b,b-n,a-n,a,b]: shape.add_index(idx)
	band_mesh = shape.commit()
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Mat_FoxRussetLeather"
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .87
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.set_meta(&"lookdev_matte",true)
	band_mesh.surface_set_material(0,mat)
	return band_mesh

func pose(phase: float, gait: float, stride: float, windup: float, lunge: float, hit: float, slope: float, bank: float, drive: float, flight: float, landing: float) -> void:
	var crouch := smoothstep(0.0,0.65,windup)
	var streaming := maxf(tail_focus,lunge)
	var compression := sin(PI*clampf(landing,0.0,1.0)*0.75)
	position.y = sin(phase*3.0)*0.019+sin(gait*2.0)*stride*0.046-crouch*0.27+flight*0.40-compression*0.24-0.075-stride*0.065
	position.z = 0.17*crouch+drive*0.19-0.095*flight
	rotation = Vector3(slope+crouch*0.19-lunge*0.13+drive*0.42+compression*0.17,0,bank+hit*0.16)
	set_bone_pose_rotation(neck, Quaternion(Vector3.RIGHT,0.09*sin(phase*2.8)-crouch*0.27+lunge*0.20-vigilance*0.095-compression*0.13))
	set_bone_pose_rotation(skull, Quaternion(Vector3.UP,0.08*sin(phase*1.7)+attention*(1.0-crouch*0.76)) * Quaternion(Vector3.RIGHT,0.06*sin(phase*3.2)+crouch*0.14))
	for i in ears.size():
		var twitch := pow(maxf(0.,sin(phase*2.04+i*1.71)),10.)
		set_bone_pose_rotation(ears[i],Quaternion(Vector3.RIGHT,.06*sin(phase*3.1+.4*i)+.16*twitch-.2*stride))
	for i in range(leg_joints.size()):
		var pair := leg_joints[i]
		var hind := i%2 == 1
		var step := gait+(PI if i in [1,2] else 0.0)+(0.36 if hind else 0.0)
		set_bone_pose_rotation(pair.x, Quaternion(Vector3.RIGHT,sin(step)*stride*0.58+(crouch*0.31-flight*0.61 if hind else -crouch*0.18+flight*0.55)))
		set_bone_pose_rotation(pair.y, Quaternion(Vector3.RIGHT,maxf(0,sin(step+1.1))*stride*(0.75 if hind else -0.67)))
	for i in range(tail_joints.size()):
		var pair := tail_joints[i]
		var wave := phase*3.1+i*0.56
		var trailing := gait*0.82-i*0.37
		var motion := smoothstep(0.06,0.82,stride)*clampf(1.0-maxf(crouch,lunge),0.0,1.0)*0.11
		set_bone_pose_rotation(pair.x, Quaternion.from_euler(Vector3(sin(wave)*0.09+stride*0.15+streaming*0.35,cos(wave*0.8)*0.12-bank*0.9+streaming*(i-4)*0.09,sin(wave)*0.075+sin(trailing)*motion*0.40)))
		set_bone_pose_rotation(pair.y, Quaternion.from_euler(Vector3(sin(wave-0.85)*0.18+streaming*0.24-compression*0.18,cos(wave-0.7)*0.12,sin(trailing-0.76)*motion*0.80)))
		set_bone_pose_rotation(pair.z, Quaternion(Vector3.RIGHT,sin(wave-1.5)*0.23-compression*0.12+sin(trailing-1.50)*motion))

func plant_on_ground(stepper: Steps, root: Node3D, delta: float, flight: float, attack: float) -> void:
	var speed := stepper.velocity.length()
	fast_gait = speed > (4.65 if fast_gait else 5.9)
	gait_mix = move_toward(gait_mix,1.0 if fast_gait else 0.0,delta*3.6)
	for i in foot_timing.size():
		foot_timing[i] = lerpf(TROT[i],CANTER[i],gait_mix)
	stepper.place(root,foot_neutral,foot_timing,delta,lerpf(1.81,2.45,gait_mix),lerpf(0.26,0.36,gait_mix),lerpf(0.64,0.51,gait_mix),flight < 0.64)
	var influence := (1.0-smoothstep(0.10,0.64,flight))*lerpf(0.98,0.73,attack)
	for i in stepper.targets.size():
		var pair := leg_joints[i]
		var hip := origins[pair.x]
		var knee := origins[pair.y]
		var angles := Steps.solve(knee-hip,foot_neutral[i]-knee,to_local(stepper.targets[i])-hip,Vector3.FORWARD if i%2 == 1 else Vector3.BACK)
		set_bone_pose_rotation(pair.x,get_bone_pose_rotation(pair.x).slerp(angles[0],influence))
		set_bone_pose_rotation(pair.y,get_bone_pose_rotation(pair.y).slerp(angles[1],influence))
