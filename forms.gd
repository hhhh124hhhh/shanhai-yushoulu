extends RefCounted

static var sphere: SphereMesh
static var materials := {}

static func material(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.87
		if color.a < 1.0:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		materials[color] = mat
	return materials[color]

static func pivot(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = at
	return node

static func shape(parent: Node3D, mesh: Mesh, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material(color)
	parent.add_child(node)
	node.position = at
	node.scale = size
	return node

static func oval(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	if sphere == null:
		sphere = SphereMesh.new()
		sphere.radius = 1
		sphere.height = 2
		sphere.radial_segments = 16
		sphere.rings = 9
	return shape(parent, sphere, at, size, color)

static func beam(parent: Node3D, a: Vector3, b: Vector3, bottom: float, top: float, color: Color, sides := 8) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = a.distance_to(b)
	mesh.radial_segments = sides
	mesh.rings = 0
	var node := shape(parent, mesh, (a+b)*0.5, Vector3.ONE, color)
	node.quaternion = Quaternion(Vector3.UP, (b-a).normalized())
	return node

static func arc(parent: Node3D, points: Array[Vector3], width: float, color: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(points.size()-1):
		var a := points[i]
		var b := points[i+1]
		var side := (b-a).normalized().cross(Vector3.DOWN).normalized()
		if side.length_squared() < 0.01:
			side = Vector3.RIGHT
		var up := side.cross((b-a).normalized())
		var w0 := width * pow(1.0-float(i)/points.size(), 0.65)
		var w1 := width * pow(1.0-float(i+1)/points.size(), 0.65)
		for j in range(8):
			var p := TAU*j/8.0
			var q := TAU*(j+1)/8.0
			var x := side*cos(p)+up*sin(p)
			var y := side*cos(q)+up*sin(q)
			for v in [a+x*w0,b+y*w1,b+x*w1,a+x*w0,a+y*w0,b+y*w1]:
				st.add_vertex(v)
	st.generate_normals()
	var node := shape(parent, st.commit(), Vector3.ZERO, Vector3.ONE, color)
	var mat := material(color).duplicate() as StandardMaterial3D
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = mat
	return node
