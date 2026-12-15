extends RefCounted
## R7 visual resources only. All instances share the same meshes and materials.
const PINE := preload("res://assets/models/qingqiu_pine.glb")
const MAPLE := preload("res://assets/models/qingqiu_maple.glb")
const WIND := preload("res://qingqiu_wind.gdshader")
static var _trees: Dictionary[bool, ArrayMesh] = {}
static var _pebble: ArrayMesh
static var _cliff: ArrayMesh
static var _fungus: Dictionary[bool, ArrayMesh] = {}

static func tree_mesh(maple: bool) -> ArrayMesh:
	if not _trees.has(maple):
		var imported := (MAPLE if maple else PINE).instantiate()
		var source := imported.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		var result := source.mesh.duplicate() as ArrayMesh
		result.resource_name = "QingqiuMaple" if maple else "QingqiuPine"
		for i in result.get_surface_count():
			var slot := result.surface_get_material(i).resource_name
			if "Foliage" in slot:
				var leaves := ShaderMaterial.new()
				leaves.resource_name = slot
				leaves.shader = WIND
				result.surface_set_material(i,leaves)
			else:
				var bark := StandardMaterial3D.new()
				bark.resource_name = slot
				bark.vertex_color_use_as_albedo = true
				bark.roughness = 0.94
				result.surface_set_material(i,bark)
		imported.free()
		_trees[maple] = result
	return _trees[maple]

static func plant(parent: Node3D, maple: bool) -> void:
	var tree := MeshInstance3D.new()
	tree.mesh = tree_mesh(maple)
	tree.name = tree.mesh.resource_name
	tree.extra_cull_margin = 0.15
	tree.set_meta(&"landscape_batch",true)
	parent.add_child(tree)

static func _surface() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	return st

# Rings run from +X toward +Z. Godot uses clockwise front faces.
static func _join(st: SurfaceTool, a: PackedVector3Array, b: PackedVector3Array, hue: Color, gills := false) -> void:
	for i in a.size():
		var j := (i+1)%a.size()
		st.set_color(hue.darkened(0.32) if gills and i%2 == 0 else hue)
		for p in [a[i],a[j],b[j],a[i],b[j],b[i]]:
			st.add_vertex(p)

static func _lid(st: SurfaceTool, ring: PackedVector3Array, center: Vector3, hue: Color, bottom := false) -> void:
	st.set_color(hue)
	for i in ring.size():
		var j := (i+1)%ring.size()
		st.add_vertex(center)
		st.add_vertex(ring[j] if bottom else ring[i])
		st.add_vertex(ring[i] if bottom else ring[j])

static func pebble() -> ArrayMesh:
	if _pebble != null:
		return _pebble
	var st := _surface()
	var previous := PackedVector3Array()
	for layer in 4:
		var ring := PackedVector3Array()
		var h: float = [-0.69,-0.21,0.31,0.59][layer]
		var radius: float = [0.52,1.0,0.87,0.48][layer]
		for i in 8:
			var a := TAU*i/8.0 + 0.08*sin(3.5*i) + 0.055*layer
			var r := radius*(0.94 + 0.09*sin(i*5.1) + 0.07*cos(3.0*a))
			ring.append(Vector3(cos(a)*r-0.14*h,h+0.09*sin(a+layer)+0.045*cos(3*a),sin(a)*r+0.09*h))
		if layer:
			_join(st,previous,ring,Color.WHITE)
		else:
			_lid(st,ring,Vector3(0,-0.74,0),Color.WHITE,true)
		previous = ring
	_lid(st,previous,Vector3(-0.13,0.68,0.04),Color.WHITE)
	st.generate_normals()
	_pebble = st.commit()
	_pebble.resource_name = "QingqiuPebble"
	return _pebble

# Offset, tilted strata form undercut ledges. Broad facets pick up world-space
# moss, while the narrow recessed courses read as dark fault lines.
static func escarpment() -> ArrayMesh:
	if _cliff != null:
		return _cliff
	var st := _surface()
	var outline := PackedVector2Array([Vector2(-0.99,-0.29),Vector2(-0.60,-0.66),
		Vector2(0.11,-0.78),Vector2(0.76,-0.60),Vector2(0.98,-0.10),Vector2(0.87,0.45),
		Vector2(0.41,0.62),Vector2(0.21,0.55),Vector2(0.12,0.78),Vector2(-0.54,0.72),Vector2(-0.88,0.34)])
	var previous := PackedVector3Array()
	# The hillside falls almost five metres on the road-facing side.
	# Extend the lowest foot into the terrain and break up the exposed
	# face with two additional dark steps below the nominal ground level.
	for layer in 19:
		var ring := PackedVector3Array()
		var level: float = [-1.55,-0.83,-0.61,-0.56,-0.52,-0.31,-0.25,-0.17,0.13,0.25,0.28,0.31,0.51,0.54,0.58,0.73,0.79,0.95,1.0][layer]
		var radius: float = [0.83,0.92,0.98,0.88,0.93,0.81,0.74,0.86,0.93,0.89,0.79,0.88,0.77,0.68,0.77,0.69,0.59,0.53,0.43][layer]
		var shade: float = [0.36,0.64,0.72,0.87,0.48,0.69,0.67,0.50,0.70,0.87,0.68,0.51,1.0,0.64,0.54,0.91,0.83,1.0,1.13][layer]
		for i in outline.size():
			var edge := outline[i]
			var bias := 0.12*edge.x - 0.075*edge.y + 0.033*sin(3.25*i) + 0.051*cos(i*2.16+level*5.0)
			var v := edge*radius*(1.0+0.047*sin(i*2.4+level*6.0))
			ring.append(Vector3(v.x-0.21*maxf(level,-0.18),level+bias,v.y+0.12*level))
		if layer:
			_join(st,previous,ring,Color("#685446")*Color(shade,shade,shade))
		previous = ring
	_lid(st,previous,Vector3(-0.21,1.056,0.11),Color("#706048"))
	st.generate_normals()
	_cliff = st.commit()
	_cliff.resource_name = "QingqiuEscarpment"
	return _cliff

static func fungus(compact := false) -> ArrayMesh:
	if _fungus.has(compact):
		return _fungus[compact]
	var segments := 12 if compact else 28
	var body := _surface()
	var silk := _surface()
	var palette := ["#604338","#995032","#dc9352","#f4c267","#f5da8a","#d36b27","#a72e1e","#d65823","#812517"]
	for k in (1 if compact else 3):
		var foot: Vector3 = [Vector3(-0.045,0,0.016),Vector3(0.15,0,0.096),Vector3(-0.18,0,-0.095)][k]
		var s: float = [1.0,0.69,0.56][k]
		var previous := PackedVector3Array()
		for layer in 10:
			var ring := PackedVector3Array()
			var h: float = [-0.10,0.07,0.17,0.19,0.209,0.226,0.243,0.258,0.28,0.292][layer]
			var r: float = [0.04,0.029,0.034,0.102,0.159,0.167,0.144,0.119,0.087,0.045][layer]
			for i in segments:
				var a := TAU*i/segments
				var w := r*(1.0+0.14*cos(3.0*a+k*0.78)+0.078*sin(5.0*a))
				var ridge := 0.010*float(i%2) if layer == 3 else 0.0
				var lift := h + w*(0.19*sin(a+k)+0.085*cos(4.0*a)) + ridge
				var turn := -0.035*sin(h*15.0+k)+0.16*h
				ring.append(foot+Vector3(cos(a)*w+turn,lift,sin(a)*w*0.83)*s)
			if layer:
				_join(silk if layer == 5 else body,previous,ring,Color(palette[layer-1]),layer in [3,4])
			previous = ring
		_lid(body,previous,foot+Vector3(-0.035*sin(4.38+k)+0.047,0.295,0)*s,Color("#782117"))
		# Forked gold threads run up each stem, no extra lights or per-frame work.
		for i in 5:
			var a := TAU*i/5.0
			var root := foot+Vector3(cos(a)*0.074,-0.014,sin(a)*0.074)*s
			var tip := foot+Vector3(cos(a)*0.031-0.035*sin(1.65+k)+0.0176,0.11,sin(a)*0.028)*s
			var width := Vector3(-sin(a),0,cos(a))*0.005*s
			silk.set_color(Color("#ffc977"))
			for p in [root-width,root+width,tip]:
				silk.add_vertex(p)
	var result := ArrayMesh.new()
	result.resource_name = "QingqiuFungus"
	for surface: SurfaceTool in [body,silk]:
		var mat := StandardMaterial3D.new()
		mat.roughness = 0.90
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		if surface == silk:
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.emission_enabled = true
			mat.emission = Color("#ffa555")
			mat.emission_energy_multiplier = 0.42
		surface.set_material(mat)
		surface.generate_normals()
		surface.commit(result)
	_fungus[compact] = result
	return result

static func lingzhi(parent: Node3D, placement: Transform3D) -> void:
	var cluster := MeshInstance3D.new()
	cluster.mesh = fungus()
	cluster.name = "QingqiuFungus"
	cluster.transform = placement
	parent.add_child(cluster)
