extends RefCounted
## Deterministic, vertex-colored meshes shared by the world and asset exporter.

static var assets: Dictionary = {}
static var surface: StandardMaterial3D
static var foliage: StandardMaterial3D

static func material(two_sided := false) -> StandardMaterial3D:
	if surface == null:
		surface = StandardMaterial3D.new()
		surface.vertex_color_use_as_albedo = true
		surface.vertex_color_is_srgb = true
		surface.roughness = 0.9
		foliage = surface.duplicate()
		foliage.cull_mode = BaseMaterial3D.CULL_DISABLED
	return foliage if two_sided else surface

static func builder() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	return tool

static func triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, outward: Vector3) -> void:
	tool.set_color(color)
	tool.add_vertex(a)
	if (c-a).cross(b-a).dot(outward) >= 0:
		tool.add_vertex(b)
		tool.add_vertex(c)
	else:
		tool.add_vertex(c)
		tool.add_vertex(b)

static func quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, outward: Vector3) -> void:
	triangle(tool,a,b,c,color,outward)
	triangle(tool,a,c,d,color,outward)

static func finish(tool: SurfaceTool, id: String) -> ArrayMesh:
	tool.generate_normals()
	tool.index()
	var mesh := tool.commit()
	mesh.resource_name = id
	mesh.surface_set_material(0,material(id in ["tussock","wildflowers","brush","berry"]))
	return mesh

static func place(parent: Node3D, id: String, at := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = id
	instance.mesh = mesh(id)
	instance.material_override = instance.mesh.surface_get_material(0)
	parent.add_child(instance)
	instance.position = at
	instance.scale = size
	return instance

static func mesh(id: String) -> ArrayMesh:
	if assets.has(id):
		return assets[id]
	var tool := builder()
	match id:
		"wind_pine", "copper_maple", "ravine_cedar":
			tree(tool,["wind_pine","copper_maple","ravine_cedar"].find(id))
		"scree", "slate", "escarpment":
			stone(tool,[ "scree","slate","escarpment" ].find(id))
		"tussock", "wildflowers", "brush", "berry":
			plant(tool,id)
		"valley_ridge":
			ridge(tool)
		"post_roof":
			roof(tool)
		"post_frame":
			frame(tool)
		"gate_pier", "gate_span":
			gate(tool,id)
		"bench", "bed", "fire", "lantern":
			prop(tool,id)
	assets[id] = finish(tool,id)
	return assets[id]

static func limb(tool: SurfaceTool, points: Array[Vector3], radii: Array[float], color: Color, sides: int, phase: float) -> void:
	var rings: Array[PackedVector3Array] = []
	for level in points.size():
		var tangent := (points[mini(level+1,points.size()-1)]-points[maxi(level-1,0)]).normalized()
		var guide := Vector3.FORWARD if absf(tangent.z) < 0.93 else Vector3.RIGHT
		var u := tangent.cross(guide).normalized()
		var v := tangent.cross(u)
		var ring := PackedVector3Array()
		for i in sides:
			var angle := TAU*float(i)/sides+phase
			var radius := radii[level]*(1.0+0.13*sin(angle*3.0+0.4))
			ring.append(points[level]+(u*cos(angle)+v*sin(angle))*radius)
		rings.append(ring)
	for level in range(1,rings.size()):
		for i in sides:
			var n := (i+1)%sides
			var a := rings[level-1][i]
			var b := rings[level-1][n]
			var c := rings[level][n]
			var d := rings[level][i]
			quad(tool,a,b,c,d,color.lightened(0.09+0.10*cos(i*1.7+phase)),a+b-2.0*points[level-1])
	for i in sides:
		triangle(tool,rings[-1][i],rings[-1][(i+1)%sides],points[-1],color,points[-1]-points[-2])

static func closed_rings(tool: SurfaceTool, rings: Array[PackedVector3Array], center: Vector3, color: Color, phase: float) -> void:
	var count := rings[0].size()
	for level in range(1,rings.size()):
		for i in count:
			var next := (i+1)%count
			var a := rings[level-1][i]
			var b := rings[level-1][next]
			var c := rings[level][next]
			var d := rings[level][i]
			var outward := (a+b+c+d)*0.25-center
			var tint := color.lightened(0.12+0.12*cos(i*2.7+level*1.2+phase))
			tint = tint.darkened(0.23) if level == 1 else tint
			triangle(tool,a,b,c,tint,outward)
			triangle(tool,a,c,d,tint.lightened(0.04*sin(i+phase)),outward)
	for i in range(1,count-1):
		triangle(tool,rings[0][0],rings[0][i],rings[0][i+1],color.darkened(0.28),Vector3.DOWN)
		triangle(tool,rings[-1][0],rings[-1][i],rings[-1][i+1],color.lightened(0.18),Vector3.UP)

static func plate(tool: SurfaceTool, center: Vector3, size: Vector3, yaw: float, color: Color, phase: float) -> void:
	var rings: Array[PackedVector3Array] = []
	var rotation := Basis(Vector3.UP,yaw)
	for j in 3:
		var ring := PackedVector3Array()
		var width: float = [0.68,1.0,0.64][j]
		for k in 7:
			var a := TAU*k/7.0
			var edge := width*(1.0+0.21*sin(a*3.0+phase)+0.13*cos(a*2.0-j*0.43))
			var point := Vector3(edge*cos(a)+0.16*j-0.21,(-0.61+j*0.71)+0.24*sin(2.0*a+phase+j),edge*sin(a))
			ring.append(center+rotation*(point*size))
		rings.append(ring)
	closed_rings(tool,rings,center,color,phase)

static func tree(tool: SurfaceTool, style: int) -> void:
	var height: float = [4.45,4.36,5.90][style]
	var drift: float = [0.95,-0.15,0.3][style]
	var trunk: Array[Vector3] = [
		Vector3(0,-0.25,0),Vector3(-0.12,0.55,0.07),Vector3(-0.45,height*0.34,0.13),
		Vector3(drift*0.20-0.27,height*0.61,-0.16),Vector3(drift*0.62,height*0.83,-0.05),Vector3(drift,height,0.16)
	]
	var bark := Color("#574139") if style != 2 else Color("#4d4840")
	limb(tool,trunk,[0.37,0.29,0.23,0.155,0.09,0.023],bark,7,style*0.7)
	for i in 3:
		var a := i*2.37+style*0.82
		var root := Vector3(cos(a)*0.54,-0.13,sin(a)*0.52)
		limb(tool,[trunk[1]*0.79,trunk[0].lerp(root,0.52)+Vector3.UP*0.27,root],[0.15,0.115,0.03],bark,5,a)
	var colors: Array[Color] = [Color("#497362"),Color("#b76340"),Color("#42695d")]
	var tiers: Array[Array] = [
		[Vector4(-1.86,2.73,-0.33,1.13),Vector4(0.70,3.24,1.23,1.06),Vector4(1.83,3.84,0.38,1.19),Vector4(0.58,4.48,-0.39,1.26)],
		[Vector4(-1.65,3.04,0.84,1.03),Vector4(1.66,3.53,0.36,1.22),Vector4(-1.12,3.93,-0.85,1.19),Vector4(0.28,4.43,0.09,1.33),Vector4(0.92,4.18,-0.84,0.72)],
		[Vector4(-0.98,2.76,0.35,0.79),Vector4(0.93,3.26,-0.39,0.92),Vector4(-0.73,4.04,-0.44,0.92),Vector4(0.73,4.65,0.37,0.75),Vector4(0.07,5.40,-0.15,0.74),Vector4(0.30,5.92,0.16,0.46)]
	]
	var plan: Array = tiers[style]
	for i in plan.size():
		var block: Vector4 = plan[i]
		var center := Vector3(block.x,block.y,block.z)
		var fork := trunk[2].lerp(trunk[4],clampf((center.y/height-0.49)*1.55,0.0,0.9))
		var elbow := fork.lerp(center,0.57)-Vector3.UP*0.20
		var phase := i*2.37+style*0.91
		limb(tool,[fork,elbow,center],[0.112,0.062,0.024],bark,6,phase)
		if i < plan.size()-1:
			var shoot := center+Vector3(sin(phase)*0.38,0.20,cos(phase)*0.37)
			limb(tool,[elbow,elbow.lerp(shoot,0.61),shoot],[0.052,0.031,0.012],bark,5,phase)
		var thickness: float = [0.34,0.58,0.42][style]
		var length: float = [1.34,1.09,1.13][style]
		var tint := colors[style].lerp(Color("#df9254") if style == 1 else Color("#8ca177"),0.17+0.15*sin(phase))
		plate(tool,center,Vector3(length,thickness,0.84)*block.w,phase*0.71,tint,phase)

static func stone(tool: SurfaceTool, style: int) -> void:
	var rims: Array[PackedVector3Array] = []
	var outline := PackedVector2Array([Vector2(-0.96,-0.41),Vector2(-0.32,-0.76),Vector2(0.43,-0.64),Vector2(0.91,-0.27),Vector2(0.73,0.46),Vector2(0.07,0.72),Vector2(-0.77,0.55)])
	var heights: Array = [[-0.20,0.18,0.39],[-0.26,0.27,0.81],[-0.28,0.37,1.02]][style]
	var phase := style*2.41
	for level in 3:
		var ring := PackedVector3Array()
		for i in outline.size():
			var edge := outline[i]
			var taper: float = [0.81,1.0,0.51][level]
			var lift := 0.09*sin(i*2.64+phase)+edge.x*(0.11+style*0.057)
			ring.append(Vector3(edge.x*taper-level*0.13,heights[level]+lift,edge.y*taper+0.16*level))
		rims.append(ring)
	closed_rings(tool,rims,Vector3(0,0.26,0),[Color("#7c7465"),Color("#586a69"),Color("#687777")][style],phase)

static func blade(tool: SurfaceTool, base: Vector3, tip: Vector3, breadth: float, color: Color) -> void:
	var lean := tip-base
	var side := Vector3.UP.cross(lean).normalized()*breadth
	var elbow := base.lerp(tip,0.42)+Vector3.UP*lean.y*0.20
	var ridge := elbow+Vector3.UP*breadth*0.33
	triangle(tool,base-side*0.25,elbow-side,ridge,color.darkened(0.14),Vector3.UP)
	triangle(tool,base+side*0.25,ridge,elbow+side,color,Vector3.UP)
	triangle(tool,base-side*0.25,ridge,base+side*0.25,color.darkened(0.18),Vector3.UP)
	triangle(tool,elbow-side,tip,ridge,color.lightened(0.09),Vector3.UP)
	triangle(tool,ridge,tip,elbow+side,color.lightened(0.18),Vector3.UP)

static func plant(tool: SurfaceTool, id: String) -> void:
	for i in (6 if id != "wildflowers" else 3):
		var a := float(i)*2.399
		var base := Vector3(cos(a),0,sin(a))*0.10
		var lean := Vector3(cos(a)*(0.18+0.037*i),0.31+0.23*sin(i*2.1+0.64),sin(a)*(0.18+0.03*i))
		var color := Color("#6f8d58").lerp(Color("#b3ad69"),0.38+0.37*sin(a))
		if id == "tussock":
			blade(tool,base,base+lean,0.031+0.016*sin(a),color)
			continue
		var tip := base+lean
		limb(tool,[base,base.lerp(tip,0.55)+Vector3.UP*0.025,tip],[0.011,0.010,0.004],Color("#596f4b"),3,a)
		blade(tool,base.lerp(tip,0.34),base.lerp(tip,0.48)+Vector3(cos(a+1.2),0.14,sin(a+1.2))*0.19,0.032,color)
		blade(tool,base.lerp(tip,0.53),base.lerp(tip,0.64)+Vector3(cos(a-1.2),0.16,sin(a-1.2))*0.20,0.034,color)
		if id == "wildflowers":
			for petal in 5:
				var turn := petal*TAU/5.0+a
				blade(tool,tip,tip+Vector3(cos(turn)*0.070,0.037,sin(turn)*0.070),0.029,Color("#ead5a4"))
			plate(tool,tip,Vector3(0.025,0.017,0.025),a,Color("#c7994e"),a)
		elif id == "berry":
			plate(tool,tip+Vector3.DOWN*0.01,Vector3(0.061,0.054,0.055),a,Color("#b65346"),a)

static func bevel(tool: SurfaceTool, center: Vector3, size: Vector3, color: Color, edge := 0.03) -> void:
	var rings: Array[PackedVector3Array] = []
	var h := size*0.5
	for j in 4:
		var y: float = [-h.y,-h.y+edge,h.y-edge,h.y][j]
		var inset := edge*0.58 if j == 0 or j == 3 else 0.0
		var x := h.x-inset
		var z := h.z-inset
		rings.append(PackedVector3Array([
			center+Vector3(-x+edge,y,-z),center+Vector3(x-edge,y,-z),center+Vector3(x,y,-z+edge),center+Vector3(x,y,z-edge),
			center+Vector3(x-edge,y,z),center+Vector3(-x+edge,y,z),center+Vector3(-x,y,z-edge),center+Vector3(-x,y,-z+edge)
		]))
	closed_rings(tool,rings,center,color,0.0)

static func roof_point(u: float, v: float) -> Vector3:
	return Vector3(u*(2.03+0.35*pow(absf(v),2.0)),4.27-1.03*pow(absf(v),0.69)+0.27*pow(absf(u),5.0)+0.13*pow(absf(v),5.0),v*1.65)

static func roof(tool: SurfaceTool) -> void:
	for side in [-1.0,1.0]:
		var rows := [0.0,0.27,0.57,0.83,1.0]
		for i in 12:
			var u := float(i)/6.0-1.0
			var next := float(i+1)/6.0-1.0
			for j in range(1,rows.size()):
				var a := roof_point(u,rows[j-1]*side)
				var b := roof_point(next,rows[j-1]*side)
				var c := roof_point(next,rows[j]*side)
				var d := roof_point(u,rows[j]*side)
				var pigment := Color("#713d41").lerp(Color("#a45d4a"),0.38+0.24*sin(i*4.8)+0.07*j)
				quad(tool,a,b,c,d,pigment,Vector3.UP)
				quad(tool,a-Vector3.UP*0.11,b-Vector3.UP*0.11,c-Vector3.UP*0.11,d-Vector3.UP*0.11,Color("#543f38"),Vector3.DOWN)
				if j == rows.size()-1:
					quad(tool,d,c,c-Vector3.UP*0.14,d-Vector3.UP*0.14,Color("#b38258"),Vector3.BACK*side)
				if i == 0 or i == 11:
					var p := a if i == 0 else b
					var q := d if i == 0 else c
					quad(tool,p,q,q-Vector3.UP*0.13,p-Vector3.UP*0.13,Color("#9a684b"),Vector3.RIGHT*signf(p.x))
			var ridges: Array[Vector3] = []
			for row: float in rows:
				ridges.append(roof_point(u,row*side)+Vector3.UP*0.015)
			limb(tool,ridges,[0.031,0.031,0.033,0.035,0.035],Color("#714548"),4,0.45)
	var crest: Array[Vector3] = []
	for u in [-1.08,-0.94,-0.65,0.0,0.65,0.94,1.08]:
		crest.append(roof_point(u,0)+Vector3.UP*0.075)
	limb(tool,crest,[0.029,0.085,0.108,0.110,0.108,0.085,0.029],Color("#874b45"),6,0.6)

static func frame(tool: SurfaceTool) -> void:
	var wood := Color("#685045")
	var bracket := Color("#946848")
	for x in [-1.60,1.60]:
		for z in [-1.03,1.03]:
			bevel(tool,Vector3(x,0.04,z),Vector3(0.50,0.38,0.50),Color("#69726b"),0.07)
			bevel(tool,Vector3(x,1.60,z),Vector3(0.28,2.91,0.27),wood)
			bevel(tool,Vector3(x,2.75,z),Vector3(0.35,0.10,0.34),bracket,0.025)
			limb(tool,[Vector3(x,2.42,z),Vector3(x-signf(x)*0.27,2.77,z),Vector3(x-signf(x)*0.51,2.89,z)],[0.083,0.095,0.079],bracket,4,0.8)
		bevel(tool,Vector3(x,2.96,0),Vector3(0.25,0.24,2.57),wood)
		limb(tool,[Vector3(x,3.05,-1.22),Vector3(x,3.52,-0.65),Vector3(x,4.12,0),Vector3(x,3.52,0.65),Vector3(x,3.05,1.22)],[0.082,0.078,0.071,0.078,0.082],wood,4,0.69)
	for z in [-1.03,1.03]:
		bevel(tool,Vector3(0,2.94,z),Vector3(4.18,0.26,0.24),wood)
		bevel(tool,Vector3(0,3.11,z),Vector3(3.88,0.09,0.28),bracket,0.024)
	bevel(tool,Vector3(0,4.10,0),Vector3(4.16,0.17,0.19),wood)
	# Footings and a shallow apron step leave the front and center open.
	bevel(tool,Vector3(0,-0.15,0),Vector3(3.89,0.33,2.67),Color("#6c756e"),0.08)
	bevel(tool,Vector3(0,-0.08,1.45),Vector3(2.57,0.20,0.42),Color("#7d8272"),0.045)

static func prop(tool: SurfaceTool, id: String) -> void:
	var wood := Color("#6e5141")
	match id:
		"bench":
			for x in [-0.47,0.47]:
				for z in [-0.21,0.21]:
					limb(tool,[Vector3(x,-0.03,z),Vector3(x*0.93,0.36,z*0.93),Vector3(x*0.89,0.69,z*0.91)],[0.061,0.063,0.046],wood,4,0.8)
			bevel(tool,Vector3(0,0.40,0),Vector3(1.15,0.087,0.15),wood.darkened(0.10),0.018)
			for j in 3:
				bevel(tool,Vector3(0,0.72,(j-1)*0.169),Vector3(1.26,0.09,0.162),wood.lightened(0.12+j*0.033),0.021)
			bevel(tool,Vector3(-0.24,0.79,-0.06),Vector3(0.35,0.055,0.27),Color("#8b927f"),0.018)
		"bed":
			bevel(tool,Vector3(0,0.064,0),Vector3(0.97,0.15,1.59),Color("#9d8258"),0.045)
			bevel(tool,Vector3(0.02,0.164,0.18),Vector3(0.89,0.105,1.06),Color("#607e78"),0.040)
			bevel(tool,Vector3(0,0.21,-0.51),Vector3(0.67,0.17,0.34),Color("#bdaf89"),0.07)
			for z in [-0.21,0.53,0.62]:
				bevel(tool,Vector3(0.02,0.212,z),Vector3(0.85,0.024,0.035),Color("#b18c62"),0.007)
		"fire":
			for i in 7:
				var a := TAU*i/7.0
				plate(tool,Vector3(cos(a)*0.39,0.06,sin(a)*0.37),Vector3(0.18,0.15,0.14),a,Color("#777365"),i*1.9)
			for i in 3:
				var a := TAU*i/3.0
				var arm := Vector3(cos(a)*0.26,0,sin(a)*0.26)
				limb(tool,[arm+Vector3.UP*0.054,Vector3.UP*0.10,-arm+Vector3.UP*0.21],[0.056,0.065,0.041],wood.darkened(0.34),5,a)
			plate(tool,Vector3.UP*0.06,Vector3(0.23,0.035,0.24),0.3,Color("#b26035"),0.5)
		"lantern":
			limb(tool,[Vector3.UP*0.32,Vector3.UP*0.15],[0.015,0.015],wood,5,0.0)
			bevel(tool,Vector3.UP*0.09,Vector3(0.24,0.075,0.24),wood,0.03)
			bevel(tool,Vector3.DOWN*0.14,Vector3(0.18,0.065,0.18),wood,0.024)
			bevel(tool,Vector3.DOWN*0.025,Vector3(0.155,0.20,0.155),Color("#f4b46e"),0.018)
			for x in [-0.087,0.087]:
				for z in [-0.087,0.087]:
					bevel(tool,Vector3(x,-0.024,z),Vector3(0.021,0.23,0.021),wood,0.006)

static func gate(tool: SurfaceTool, id: String) -> void:
	var timber := Color("#865049")
	var stone := Color("#667277")
	var bracket := Color("#a17551")
	if id == "gate_pier":
		bevel(tool,Vector3(0,-0.03,0),Vector3(0.67,0.57,0.66),stone,0.10)
		bevel(tool,Vector3(0,0.25,0),Vector3(0.49,0.13,0.50),stone.lightened(0.09),0.035)
		bevel(tool,Vector3(0,2.18,0),Vector3(0.31,3.84,0.31),timber,0.047)
		bevel(tool,Vector3(0,4.00,0),Vector3(0.45,0.16,0.44),bracket,0.037)
		bevel(tool,Vector3(0,4.14,0),Vector3(0.63,0.16,0.49),timber.darkened(0.14),0.042)
		return
	bevel(tool,Vector3(0,4.23,0),Vector3(5.58,0.27,0.46),timber.darkened(0.15),0.063)
	bevel(tool,Vector3(0,4.41,0),Vector3(5.83,0.14,0.59),bracket,0.055)
	bevel(tool,Vector3(0,3.91,0),Vector3(4.58,0.15,0.23),timber,0.025)
	for side in [-1.0,1.0]:
		limb(tool,[Vector3(side*2.25,3.67,0),Vector3(side*1.94,4.02,0),Vector3(side*1.60,4.19,0)],[0.092,0.111,0.079],bracket,4,0.67)
	for z in [-0.17,0.17]:
		bevel(tool,Vector3(0,4.01,z),Vector3(1.21,0.35,0.075),timber.darkened(0.27),0.024)
		bevel(tool,Vector3(0,4.01,z*1.21),Vector3(0.77,0.12,0.035),bracket,0.012)

static func ridge(tool: SurfaceTool) -> void:
	var profile := [0.10,0.29,0.73,0.69,0.92,0.98,0.61,0.53,0.22,0.06]
	var ranges: Array[PackedVector3Array] = []
	for layer in 5:
		var row := PackedVector3Array()
		for i in profile.size():
			var x := float(i)/(profile.size()-1)*2.0-1.0
			var peak: float = profile[i]
			var y: float = [-0.16,peak*0.31,peak,peak*0.57,-0.12][layer]
			var z: float = [-0.85,-0.51,0.04,0.35,0.78][layer]+0.13*cos(i*1.31+layer*0.61)
			row.append(Vector3(x+0.085*sin(i*2.46+layer),y,z*(0.40+peak*0.66)))
		ranges.append(row)
	for layer in range(1,ranges.size()):
		for i in range(profile.size()-1):
			var a := ranges[layer-1][i]
			var b := ranges[layer-1][i+1]
			var c := ranges[layer][i+1]
			var d := ranges[layer][i]
			var tint := Color("#5b747a").lerp(Color("#84918d"),0.16+0.14*layer+0.11*sin(i*2.18+layer))
			var outward := Vector3(0,0.40,-1 if layer < 3 else 1)
			triangle(tool,a,b,c,tint,outward)
			triangle(tool,a,c,d,tint.lightened(0.055*sin(i*1.7+layer)),outward)
	for side in [0,profile.size()-1]:
		for layer in range(1,ranges.size()-1):
			triangle(tool,ranges[0][side],ranges[layer][side],ranges[layer+1][side],Color("#61787d"),Vector3.RIGHT*(-1 if side == 0 else 1))
