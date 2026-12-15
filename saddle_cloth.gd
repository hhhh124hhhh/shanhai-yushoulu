extends RefCounted
## All points are authored relative to the original seat (not the animal's
## world position). Keep this thin enough to read the back under the cloth.
const THREAD := Color("#f0bb62")
const BRASS := Color("#c78838")
const PIPING := Color("#593029")
const FELT := Color("#9f3028")
const HEM := Color("#6b2226")
const SHELL_HIDE := Color("#3e3832")
const JADE := Color("#245451")
const U := [-1.,-.977,-.941,-.90,-.85,-.81,-.77,-.74,-.7,-.6,-.5,-.4,-.32,-.24,-.16,-.08,0.,.08,.16,.24,.32,.4,.5,.6,.7,.74,.77,.81,.85,.90,.941,.977,1.]
const V := [-1.,-.97,-.92,-.86,-.8,-.68,-.54,-.4,-.26,-.13,0.,.13,.26,.4,.54,.68,.8,.86,.92,.97,1.]
static var fox_mesh: ArrayMesh
static var turtle_mesh: ArrayMesh

static func mount(parent: Node3D, fox: bool) -> void:
	var pad := MeshInstance3D.new()
	pad.name = "FoxEmbroideredPad" if fox else "TurtleContouredSaddle"
	if fox:
		if fox_mesh == null:
			fox_mesh = _build(true)
		pad.mesh = fox_mesh
		pad.position = Vector3(0,1.92,-.05)
	else:
		if turtle_mesh == null:
			turtle_mesh = _build(false)
		pad.mesh = turtle_mesh
		pad.position = Vector3(0,.063,0)
	parent.add_child(pad)

static func _surface(fox: bool, u: float, v: float, bottom := false, kind:=0) -> Vector3:
	var w := absf(u)
	var end := absf(v)
	# Turn the front corners out above the shoulders, curve the side panels
	# down over the flanks. The hidden padded core fills the original socket.
	var width := 1.0-.15*pow(end,5)+.04*sin(v*PI)
	if kind>0:
		var radius:float=[0.,.356,.348,.333,0.,.509][kind]
		var reach:float=[0.,.418,.36,.39,0.,.416][kind]
		var depth:float=[0.,.39,.393,.376,0.,.39][kind]
		var arch:=.011-depth*(1.-cos(u*1.39))
		var hem:=.012*sin(3.*PI*v)*pow(w,3)
		var y:=arch+hem+.025*end*end-.017*v
		var hollow:=(.011+.044*(1.-smoothstep(.115,.41,absf(v+.53))))*(1.-smoothstep(.3,.61,w))*(1.-smoothstep(.68,.94,end))
		var bottom_fill:=.04+.13*(1.-w*w)
		return Vector3(radius*sin(u*1.39)*width,y-(bottom_fill if bottom else hollow),reach*v*(1.-.1*pow(w,4)))
	if fox:
		var x := sin(u*1.29)*.404*width
		var z := .428*v*(1.0-.1*pow(w,4))
		var arch := .015-.40*(1.-cos(u*1.29))
		var edge := .012*sin(3.*PI*v)*pow(w,3)
		var y := arch+.014*end*end-.027*v+edge
		# Shallow seat hollow tapering into a deeper channel for the front
		# robe placket. Only reshape the top, not the underside or binding.
		var placket := 1.-smoothstep(.115,.41,absf(v+.53))
		var hollow := (.012+.046*placket)*(1.-smoothstep(.29,.60,w))*(1.-smoothstep(.71,.91,end))
		return Vector3(x,y-(.043+.092*(1.-w*w) if bottom else hollow),z)
	var x := .54*u*width
	var z := v*.427*(1.-.175*pow(w,3))
	var y := .010-.24*pow(w,2.05)-.113*end*end+.011*v
	var hollow := .008*(1.-smoothstep(.3,.63,w))*(1.-smoothstep(.36,.7,end))
	return Vector3(x,y-(.044+.101*(1.-w*w) if bottom else hollow),z)

static func _tint(fox: bool, u: float, v: float) -> Color:
	if u > .978 or v > .971: return PIPING
	if u > .944 or v > .925: return THREAD if fox else BRASS
	if u > .90 or v > .863: return HEM if fox else JADE
	if u > .855 or v > .803: return BRASS
	if u > .78: return HEM if fox else JADE
	return FELT if fox else SHELL_HIDE

static func _quad(st: SurfaceTool, a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color) -> void:
	st.set_color(col)
	for q in [a,b,c,a,c,d]:
		st.add_vertex(q)

static func _build(fox: bool, kind:=0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(U.size()-1):
		var u: float = U[i]
		var un: float = U[i+1]
		for j in range(V.size()-1):
			var v: float = V[j]
			var vn: float = V[j+1]
			var a := _surface(fox,u,v,false,kind)
			var b := _surface(fox,un,v,false,kind)
			var c := _surface(fox,un,vn,false,kind)
			var d := _surface(fox,u,vn,false,kind)
			var aa := _surface(fox,u,v,true,kind)
			var bb := _surface(fox,un,v,true,kind)
			var cc := _surface(fox,un,vn,true,kind)
			var dd := _surface(fox,u,vn,true,kind)
			_quad(st,a,b,c,d,_tint(fox,absf(u+un)*.5,absf(v+vn)*.5))
			_quad(st,aa,dd,cc,bb,PIPING)
			if i==0: _quad(st,a,d,dd,aa,HEM if fox else PIPING)
			if j==0: _quad(st,a,aa,bb,b,HEM if fox else PIPING)
			if i==U.size()-2: _quad(st,b,bb,cc,c,HEM if fox else PIPING)
			if j==V.size()-2: _quad(st,c,cc,dd,d,HEM if fox else PIPING)
	for side in [-1.,1.]:
		for i in 5:
			var center := float(i-2)*.292
			for k in 4:
				var a := k*PI*.5
				var b := (k+1)*PI*.5
				var corners := PackedVector3Array()
				for point in [Vector2(a,1.),Vector2(b,1.),Vector2(b,.64),Vector2(a,.64)]:
					var u: float = side*(.69+.10*cos(point.x)*point.y)
					var v: float = center+.131*sin(point.x)*point.y
					var q := _surface(fox,u,v,false,kind)
					var lift := Vector3(side*.007,.008,0)
					corners.append(q+lift)
				_quad(st,corners[0],corners[1],corners[2],corners[3],THREAD if fox else BRASS)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.resource_name = "Mat_EmbroideredFelt" if fox else "Mat_CarapaceSaddle"
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = .90 if fox else .84
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.set_meta(&"lookdev_matte",true)
	mesh.surface_set_material(0,m)
	return mesh

# R6: embroidered felt shares the R5 UV pattern but uses each animal's own
# cross-section. The centre stays at the original seat height, never the feet.
static var herd_meshes := {}
static func mount_herd(parent: Node3D,kind:int) -> void:
	var pad:=MeshInstance3D.new()
	pad.name="HerdEmbroideredPad"
	if not herd_meshes.has(kind):
		herd_meshes[kind]=_build(kind!=5,kind)
	pad.mesh=herd_meshes[kind]
	pad.position=Vector3.UP*.063
	parent.add_child(pad)
