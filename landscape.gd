extends RefCounted

const F = preload("res://forms.gd")
const Topography = preload("res://valley_topography.gd")

static var sculpted := false
# Capture-only sunset set. Gameplay keeps its daylight; the cover needs warm
# light and long shadows that the flat noon never produces.
static var golden_hour := false
static var layered_crown: ArrayMesh
const START = Vector3(0,0,18)
const SHRINES = [Vector3(-5.8,0,15),Vector3(-28,0,-24),Vector3(29,0,-54),Vector3(0,0,-96),Vector3(24,0,-139),Vector3(-24,0,-178),Vector3(0,0,-226)]
const SHRINE_RADIUS := 3.30
const REGIONS = ["驿火渡", "赤叶坡", "听岚台", "归墟门", "丹穴火林", "鉴湖泽台", "建木天门"]

static func elevation(x: float, z: float) -> float:
	var base := 1.23*sin(x*0.081+z*0.051)+0.84*cos(z*0.114)+0.45*sin(x*0.17-z*0.09)+2.0*exp(-pow((z+62.0)/22,2)-pow((x-27.0)/23,2))
	return base+Topography.relief(x,z) if sculpted else base

static func ground(x: float, z: float) -> Vector3:
	return Vector3(x,elevation(x,z),z)

static func grounded(p: Vector3) -> Vector3:
	return ground(p.x,p.z)

static func make(root: Node3D, journey := false) -> Array[Node3D]:
	sculpted = journey
	var rng := RandomNumberGenerator.new()
	rng.seed = 7726
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("#1d4562")
	sky.sky_horizon_color = Color("#f2c49b")
	sky.ground_horizon_color = Color("#b98a72")
	sky.ground_bottom_color = Color("#3c525c")
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b9d3ec")
	env.ambient_light_energy = 0.34
	env.fog_enabled = true
	env.fog_light_color = Color("#b9b8b9")
	env.fog_density = 0.0085
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	if journey:
		var brushed_sky := ShaderMaterial.new()
		brushed_sky.shader = preload("res://valley_sky.gdshader")
		env.sky.sky_material = brushed_sky
		env.fog_light_color = Color("#93aab6")
		env.fog_density = 0.0115
		env.ambient_light_color = Color("#abbcc1")
		env.ambient_light_energy = 0.36
	if golden_hour:
		# Warm key, cool fill. Fog tinted warm is what turned the first attempt
		# into a sepia wash; distance has to go cool or nothing separates.
		env.fog_light_color = Color("#a9b8c2")
		env.fog_density = 0.0105
		env.ambient_light_color = Color("#8fa8c2")
		env.ambient_light_energy = 0.26
		sky.sky_top_color = Color("#28425f")
		sky.sky_horizon_color = Color("#ffc492")
		sky.ground_horizon_color = Color("#cf8a63")
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	root.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffcd99") if journey else Color("#ffdab0")
	sun.light_energy = 1.22 if journey else 1.45
	sun.rotation_degrees = Vector3(-22,-127,0) if journey else Vector3(-30,-57,0)
	if golden_hour:
		sun.light_color = Color("#ff9c55")
		sun.light_energy = 1.58
		sun.rotation_degrees = Vector3(-9,-104,0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 74
	root.add_child(sun)
	var terrain := SurfaceTool.new()
	terrain.begin(Mesh.PRIMITIVE_TRIANGLES)
	terrain.set_smooth_group(0)
	var cell := 1 if journey else 2
	for x in range(-58,58,cell):
		for z in range(-244,43,cell):
			for p in [Vector2(x,z),Vector2(x+cell,z),Vector2(x,z+cell),Vector2(x+cell,z),Vector2(x+cell,z+cell),Vector2(x,z+cell)]:
				var path_center := 9.0*sin((p.y-13)*0.07)
				var path := smoothstep(5.5,0.7,absf(p.x-path_center))
				var noise := 0.5+0.34*sin(p.x*0.19+p.y*0.16)+0.15*cos(p.x*0.53-p.y*0.21)
				var grass := Color("#20403e").lerp(Color("#5f7350"),noise)
				var moss := 0.5+0.5*sin(p.x*0.41-z*0.37)
				grass = grass.lerp(Color("#4c6b52"),moss*0.32)
				terrain.set_color(grass.lerp(Color("#8e7c62"),path*0.72))
				terrain.add_vertex(ground(p.x,p.y))
	terrain.index()
	terrain.generate_normals()
	var land := F.shape(root,terrain.commit(),Vector3.ZERO,Vector3.ONE,Color.WHITE)
	var land_mat := ShaderMaterial.new()
	land_mat.shader = preload("res://valley_ground.gdshader")
	land_mat.set_shader_parameter("journey",journey)
	land.material_override = land_mat
	var water := PlaneMesh.new()
	water.size = Vector2(490,490)
	var pool := F.shape(root,water,Vector3(0,-2.4,-46),Vector3.ONE,Color.WHITE)
	var water_mat := ShaderMaterial.new()
	water_mat.shader = preload("res://water.gdshader")
	water_mat.set_shader_parameter("valley_finish",journey)
	pool.material_override = water_mat
	for i in range(49):
		var x := rng.randf_range(-164,164)
		var z := rng.randf_range(-258,-114)
		if i < 22:
			x = rng.randf_range(55,132)*(1 if i%2==0 else -1)
			z = rng.randf_range(-132,43)
		var width := rng.randf_range(5,18)
		var height := rng.randf_range(11,54)
		var tint := rng.randf()
		# Distant scenery previously overlapped the newly playable southern stretch.
		# Give the playable width and its orbit camera room before placing the spires.
		if journey and i >= 22:
			var scenery_edge := 66.0+width*1.65
			x = maxf(absf(x),scenery_edge)*(1.0 if x >= 0.0 else -1.0)
		var rock_color := Color("#355267").lerp(Color("#825b67"),tint)
		if journey:
			rock_color = Color("#263e46").lerp(Color("#627675"),0.18+0.65*tint)
			rock_color = rock_color.lerp(Color("#73848a"),smoothstep(90.0,213.0,Vector2(x,z).length())*0.39)
		pillar(root,rng,Vector3(x,-3,z),width,height,rock_color)
	for i in range(56):
		var x := rng.randf_range(-51,51)
		var z := rng.randf_range(-116,35)
		if absf(x-9*sin((z-13)*0.07)) < 7.0 or absf(x)<10 and z < -80:
			continue
		var near_shrine := false
		for site in SHRINES:
			near_shrine = near_shrine or Vector2(x-site.x,z-site.z).length() < 8
		if not near_shrine:
			tree(root,rng,ground(x,z),rng.randf_range(0.68,1.33))
	tree(root,rng,ground(-8,9),1.55)
	tree(root,rng,ground(10,-2),1.72)
	for i in range(69):
		var x := rng.randf_range(-54,54)
		var z := rng.randf_range(-119,38)
		if absf(x-9*sin((z-13)*0.07))>5.5:
			var s := rng.randf_range(0.35,1.4)
			var boulder := F.oval(root,ground(x,z),Vector3(s,s*0.52,s*0.85),Color("#415d64"))
			boulder.rotation.y = rng.randf()*TAU
			if s >= 0.75:
				boulder.set_meta(&"field_source","rock")
			if s >= 0.62:
				root.register_obstacle(ground(x,z),s*0.76)
	meadow(root,rng)
	scatter(root,rng)
	var markers: Array[Node3D] = []
	for i in range(SHRINES.size()):
		var site := grounded(SHRINES[i])
		markers.append(shrine(root,site,i))
		if journey:
			root.register_obstacle(site,SHRINE_RADIUS)
	return markers

static func pillar(root: Node3D, rng: RandomNumberGenerator, at: Vector3, radius: float, height: float, color: Color) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	var sides := 8
	var angular := rng.randf()*TAU
	for layer in range(5):
		var ring := PackedVector3Array()
		var f: float = [1.0,0.83,0.62,0.56,0.19][layer]
		for j in range(sides):
			var a := TAU*j/sides+angular
			# Per-vertex spurs and a jittered crown. With a single radius per ring
			# the spires rendered as smooth white cones; the silhouette is what
			# reads as "rock" at distance, so break it up here.
			var spur := rng.randf_range(0.66,1.34) if layer < 3 else rng.randf_range(0.04,0.62)
			var r := radius*f*spur
			var lift := rng.randf_range(-0.62,0.62)*height*(0.02 if layer < 3 else 0.13)
			ring.append(Vector3(cos(a)*r+layer*radius*0.12,height*(layer*0.25)+lift,sin(a)*r))
		rings.append(ring)
	for k in range(4):
		for j in range(sides):
			var n := (j+1)%sides
			for p in [rings[k][j],rings[k+1][n],rings[k][n],rings[k][j],rings[k+1][j],rings[k+1][n]]:
				if sculpted:
					var layer := clampf(p.y/height,0.0,1.0)
					var side := 0.5+0.5*cos(float(j)*TAU/sides+angular)
					mesh.set_color(color.lerp(Color("#a1a69a"),layer*0.24).darkened(0.24*(1.0-side)))
				mesh.add_vertex(p)
	for j in range(1,sides-1):
		for p in [rings[4][0],rings[4][j],rings[4][j+1]]:
			if sculpted:
				mesh.set_color(color.lightened(0.13))
			mesh.add_vertex(p)
	mesh.generate_normals()
	var mountain := F.shape(root,mesh.commit(),at,Vector3.ONE,color)
	var mountain_mat := F.material(color).duplicate() as StandardMaterial3D
	mountain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if sculpted:
		# Aerial perspective: the spires used to read as one pale wall whichever
		# distance they stood at. Push the near ones dark and the far ones into the
		# haze colour so the eye can count the ridges.
		var reach := clampf(Vector2(at.x,at.z).length()/205.0,0.0,1.0)
		var haze := Color("#b9c6cc").lerp(Color("#c7d2d6"),reach)
		mountain_mat.vertex_color_use_as_albedo = true
		mountain_mat.albedo_color = Color("#55646a").lerp(haze,reach*0.92)
	mountain.material_override = mountain_mat

static func tree(root: Node3D, rng: RandomNumberGenerator, at: Vector3, s: float) -> void:
	root.register_obstacle(at,0.26*s)
	var t := F.pivot(root,at)
	t.set_meta(&"field_source","tree")
	t.scale = Vector3.ONE*s
	t.rotation.y = rng.randf()*TAU
	var trunk := Transform3D(Basis.from_scale(Vector3(0.34,2.35,0.34)*s),t.to_global(Vector3(-0.18,2.12,0.04)))
	root.register_camera_volume(trunk)
	var bark := Color("#51363e")
	var end := Vector3(0.36,4.45,0)
	F.beam(t,Vector3.ZERO,Vector3(-0.44,2.25,0.12),0.34,0.22,bark)
	F.beam(t,Vector3(-0.44,2.25,0.12),end,0.24,0.11,bark)
	for i in range(5):
		var angle := TAU*i/5.0
		var v := Vector3(cos(angle)*rng.randf_range(1.4,2.5),rng.randf_range(3.3,5.4),sin(angle)*rng.randf_range(1.4,2.5))
		F.beam(t,Vector3(-0.38,2.12+i*0.26,0),v,0.105,0.04,bark)
		for n in range(3):
			var hue := Color("#943d42").lerp(Color("#ff8f58"),rng.randf())
			var point := v+Vector3(rng.randf_range(-0.8,0.8),n*0.24,rng.randf_range(-0.8,0.8))
			var span := Vector3(rng.randf_range(1.1,1.8),rng.randf_range(0.36,0.67),rng.randf_range(0.86,1.54))
			var crown: MeshInstance3D
			if sculpted:
				var copper := Color("#7b3d35").lerp(Color("#ca824d"),hue.g)
				crown = F.shape(t,crown_mesh(),point,span,copper)
				crown.rotation.y = angle+n*0.81
				crown.rotation.z = 0.08*sin(n*1.8+i)
			else:
				crown = F.oval(t,point,span,hue)
			root.register_camera_volume(crown.global_transform,sculpted)

static func crown_mesh() -> ArrayMesh:
	if layered_crown != null:
		return layered_crown
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for level in range(4):
		var ring := PackedVector3Array()
		var width: float = [0.38,0.86,0.96,0.49][level]
		var height: float = [-0.65,-0.24,0.25,0.76][level]
		for i in range(16):
			var a := TAU*i/16.0
			var margin := width*(1.0+0.14*sin(a*5.0)+0.10*cos(a*3.0+level*0.4))
			ring.append(Vector3(cos(a)*margin,height+0.18*sin(a*4.0),sin(a)*margin))
		rings.append(ring)
	for level in range(3):
		for i in range(16):
			var next := (i+1)%16
			var low := rings[level]
			var high := rings[level+1]
			for point in [low[i],low[next],high[next],low[i],high[next],high[i]]:
				st.add_vertex(point)
	for i in range(16):
		st.add_vertex(rings[3][i])
		st.add_vertex(rings[3][(i+1)%16])
		st.add_vertex(Vector3(0,0.98,0))
		st.add_vertex(rings[0][(i+1)%16])
		st.add_vertex(rings[0][i])
		st.add_vertex(Vector3(0,-0.76,0))
	st.generate_normals()
	layered_crown = st.commit()
	return layered_crown

static func meadow(root: Node3D, rng: RandomNumberGenerator) -> void:
	# Tufts, not a needle carpet. A uniform field of single spikes reads as
	# debris on the ground; two to four blades sharing one root read as grass.
	# Fewer triangles than before, and no red dry tones that look like litter.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cluster in range(1450):
		var x := rng.randf_range(-55,55)
		var z := rng.randf_range(-120,37)
		if absf(x-9*sin((z-13)*0.07)) < rng.randf_range(2.6,5.7):
			continue
		var colors := [Color("#3e6c56"),Color("#87a678"),Color("#6d8f66")]
		if sculpted:
			colors = [Color("#375a53"),Color("#5e7563"),Color("#8a8a5e")]
		var color: Color = colors[rng.randi_range(0,colors.size()-1)]
		var blades := rng.randi_range(2,4)
		for b in range(blades):
			var rise := rng.randf_range(0.2,0.62)
			var turn := rng.randf()*TAU
			var h := rng.randf_range(0.15,0.5)
			var w := rng.randf_range(0.030,0.062)
			var p := ground(x+cos(rise*9.1)*0.28,z+sin(rise*7.3)*0.28)
			var lean := Vector3(cos(turn),0,sin(turn))*w*1.5
			st.set_color(Color("#2d5449"))
			st.add_vertex(p-lean)
			st.add_vertex(p+lean)
			st.set_color(color)
			st.add_vertex(p+lean*1.7+Vector3(0,h,0))
	st.generate_normals()
	var mi := F.shape(root,st.commit(),Vector3.ZERO,Vector3.ONE,Color.WHITE)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func scatter(root: Node3D, rng: RandomNumberGenerator) -> void:
	# Ground clutter that gives the eye something to measure distance against:
	# pebbles, fallen branches and low shrubs, all instanced in three batches so
	# the cost stays flat. Decoration only, nothing here registers an obstacle.
	var open := func() -> Vector3:
		var x := rng.randf_range(-52,52)
		var z := rng.randf_range(-118,34)
		if absf(x-9*sin((z-13)*0.07)) < 5.0:
			return Vector3.ZERO
		for site in SHRINES:
			if Vector2(x-site.x,z-site.z).length() < 4.6:
				return Vector3.ZERO
		if Vector2(x,z).distance_to(Vector2(START.x,START.z)) < 2.6:
			return Vector3.ZERO
		return ground(x,z)
	var pebble_mesh := SphereMesh.new()
	pebble_mesh.radial_segments = 6
	pebble_mesh.rings = 4
	pebble_mesh.radius = 1.0
	pebble_mesh.height = 2.0
	pebbles(root,rng,pebble_mesh,220,open)
	var branch_mesh := CylinderMesh.new()
	branch_mesh.bottom_radius = 0.055
	branch_mesh.top_radius = 0.018
	branch_mesh.height = 1.0
	branch_mesh.radial_segments = 5
	branch_mesh.rings = 0
	branches(root,rng,branch_mesh,130,open)
	var shrub_mesh := tussock_mesh()
	var flower_mesh := SphereMesh.new()
	flower_mesh.radial_segments = 5
	flower_mesh.rings = 3
	flower_mesh.radius = 1.0
	flower_mesh.height = 2.0
	flowers(root,rng,flower_mesh,300,open)
	shrubs(root,rng,shrub_mesh,320,open)
	clumps(root,rng)

static func batch(root: Node3D, mesh: Mesh, count: int, color: Color, place: Callable) -> void:
	var mm := MultiMesh.new()
	mm.mesh = mesh
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = count
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	# Instance colours are authored in sRGB like every other colour here. Without
	# this flag they are read as linear and every batch washes out to white, which
	# is exactly how the first clutter pass rendered: pale eggs and white sticks.
	material.vertex_color_is_srgb = true
	material.roughness = 0.93
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	# Pebbles get contact shadows; thin branches and grass blades do not,
	# their shadow pass costs more than it adds.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if mesh is SphereMesh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	place.call(mm, count, color)

static func pebbles(root: Node3D, rng: RandomNumberGenerator, mesh: Mesh, count: int, open: Callable) -> void:
	batch(root,mesh,count,Color("#5c666a"),func(mm: MultiMesh, n: int, tint: Color) -> void:
		var placed := 0
		var tries := 0
		while placed < n and tries < n*8:
			tries += 1
			var at: Vector3 = open.call()
			if at == Vector3.ZERO:
				continue
			var s := rng.randf_range(0.05,0.17)
			var basis := Basis.from_scale(Vector3(s,s*0.58,s*0.84)).rotated(Vector3.UP,rng.randf()*TAU)
			mm.set_instance_transform(placed,Transform3D(basis,at+Vector3.UP*s*0.16))
			mm.set_instance_color(placed,tint.lerp(Color("#8f9189"),rng.randf()*0.5))
			placed += 1
		mm.visible_instance_count = placed)

static func branches(root: Node3D, rng: RandomNumberGenerator, mesh: Mesh, count: int, open: Callable) -> void:
	batch(root,mesh,count,Color("#4a3a30"),func(mm: MultiMesh, n: int, tint: Color) -> void:
		var placed := 0
		var tries := 0
		while placed < n and tries < n*8:
			tries += 1
			var at: Vector3 = open.call()
			if at == Vector3.ZERO:
				continue
			var length := rng.randf_range(0.45,1.15)
			var tilt := rng.randf_range(-0.12,0.12)
			var basis := Basis.from_scale(Vector3(0.85,length,0.85)).rotated(Vector3.RIGHT,PI*0.5+tilt).rotated(Vector3.UP,rng.randf()*TAU)
			mm.set_instance_transform(placed,Transform3D(basis,at+Vector3.UP*0.07))
			mm.set_instance_color(placed,tint.lerp(Color("#6f5540"),rng.randf()*0.6))
			placed += 1
		mm.visible_instance_count = placed)

static func tussock_mesh() -> ArrayMesh:
	# A fan of blades rather than a squashed sphere: a flattened ball on the
	# ground reads as a green potato, a fan reads as a clump of grass.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(7):
		var a := TAU*float(i)/7.0
		var base := Vector3(cos(a)*0.07,0,sin(a)*0.07)
		var side := Vector3(-sin(a),0,cos(a))*0.05
		var tip := base+Vector3(cos(a)*0.20,0.40+0.05*float(i%3),sin(a)*0.20)
		st.add_vertex(base-side)
		st.add_vertex(base+side)
		st.add_vertex(tip)
	st.generate_normals()
	var mesh := st.commit()
	return mesh

static func shrubs(root: Node3D, rng: RandomNumberGenerator, mesh: Mesh, count: int, open: Callable) -> void:
	batch(root,mesh,count,Color("#3c5a44"),func(mm: MultiMesh, n: int, tint: Color) -> void:
		var placed := 0
		var tries := 0
		while placed < n and tries < n*8:
			tries += 1
			var at: Vector3 = open.call()
			if at == Vector3.ZERO:
				continue
			var width := rng.randf_range(0.65,1.45)
			var basis := Basis.from_scale(Vector3(width,width*rng.randf_range(0.7,1.25),width)).rotated(Vector3.UP,rng.randf()*TAU)
			mm.set_instance_transform(placed,Transform3D(basis,at+Vector3.UP*0.02))
			mm.set_instance_color(placed,tint.lerp(Color("#6d8a5f"),rng.randf()*0.7))
			placed += 1
		mm.visible_instance_count = placed)

static func flowers(root: Node3D, rng: RandomNumberGenerator, mesh: Mesh, count: int, open: Callable) -> void:
	# Small pale blossoms in loose threes. The reference key art gets a lot of its
	# near-ground life from flowers; one instanced batch is cheap enough to keep.
	batch(root,mesh,count,Color("#efe6cf"),func(mm: MultiMesh, n: int, tint: Color) -> void:
		var placed := 0
		var tries := 0
		while placed < n and tries < n*8:
			tries += 1
			var at: Vector3 = open.call()
			if at == Vector3.ZERO:
				continue
			var s := rng.randf_range(0.028,0.055)
			var lurched := rng.randf_range(0.12,0.3)
			var basis := Basis.from_scale(Vector3(s,s*0.7,s)).rotated(Vector3.UP,rng.randf()*TAU)
			mm.set_instance_transform(placed,Transform3D(basis,at+Vector3.UP*lurched))
			mm.set_instance_color(placed,tint.lerp(Color("#ffd9a0"),rng.randf()*0.55))
			placed += 1
		mm.visible_instance_count = placed)

static func clumps(root: Node3D, rng: RandomNumberGenerator) -> void:
	# A handful of hand-grouped piles along the trail: landmark clutter, so the
	# road has things at human scale instead of only distant mountains.
	for i in range(16):
		var z := 26.0-float(i)*9.4+rng.randf_range(-1.6,1.6)
		var side := -1.0 if i%2 == 0 else 1.0
		var x := 9.0*sin((z-13)*0.07)+side*rng.randf_range(7.4,11.5)
		var at := ground(x,z)
		var node := F.pivot(root,at)
		node.rotation.y = rng.randf()*TAU
		for r in range(rng.randi_range(2,4)):
			var s := rng.randf_range(0.22,0.58)
			var stone := F.oval(node,Vector3(rng.randf_range(-0.7,0.7),s*0.28,rng.randf_range(-0.7,0.7)),Vector3(s,s*0.58,s*0.82),Color("#5d6a70").lerp(Color("#8d8e82"),rng.randf()*0.5))
			stone.rotation.y = rng.randf()*TAU
		for b in range(rng.randi_range(1,2)):
			var length := rng.randf_range(0.8,1.8)
			var start := Vector3(rng.randf_range(-0.9,0.9),0.10,rng.randf_range(-0.9,0.9))
			var yaw := rng.randf()*TAU
			var tip := start+Vector3(cos(yaw)*length,0.06,sin(yaw)*length)
			F.beam(node,start,tip,0.045,0.016,Color("#604637"),5)
		for g in range(4):
			var a := rng.randf()*TAU
			F.arc(node,[Vector3(cos(a)*0.55,0.02,sin(a)*0.55),Vector3(cos(a)*0.78,0.30,sin(a)*0.78),Vector3(cos(a)*0.84,0.55,sin(a)*0.84)],0.05,Color("#4f7259"))

static func shrine(root: Node3D, at: Vector3, i: int) -> Node3D:
	var p := F.pivot(root,at)
	var stone := Color("#405965")
	var trim := Color("#bb9467")
	F.beam(p,Vector3(0,-0.24,0),Vector3(0,0.12,0),SHRINE_RADIUS,SHRINE_RADIUS-0.2,stone,12)
	F.beam(p,Vector3(0,0.12,0),Vector3(0,0.28,0),2.75,2.63,trim,12)
	for s in [-1.0,1.0]:
		var a := Vector3(s*2.05,0.21,0)
		var b := Vector3(s*1.72,4.2+(1 if i==3 else 0),0)
		F.beam(p,a,b,0.42,0.34,stone,5)
		var up := (b-a).normalized()
		var right := up.cross(Vector3.BACK)
		var camera_shape := Basis(right*0.63,up*(a.distance_to(b)*0.65),Vector3.BACK*0.63)
		root.register_camera_volume(Transform3D(camera_shape,at+(a+b)*0.5))
		F.beam(p,b,b+Vector3(s*0.1,0.67,0),0.38,0.10,trim,5)
	var top := 3.75+(1 if i==3 else 0)
	F.beam(p,Vector3(-2.56,top,0),Vector3(2.56,top,0),0.20,0.20,stone,6)
	root.register_camera_volume(Transform3D(Basis.from_scale(Vector3(2.62,0.37,0.32)),at+Vector3.UP*top))
	F.beam(p,Vector3(-2.86,top+0.44,0),Vector3(2.86,top+0.44,0),0.12,0.12,trim,6)
	var orb := F.pivot(p,Vector3(0,1.83,0))
	F.oval(orb,Vector3.ZERO,Vector3(0.31,0.53,0.31),Color("#8dffe0"))
	var light := OmniLight3D.new()
	light.light_color = Color("#7fffe0")
	light.omni_range = 7
	light.light_energy = 0.56
	orb.add_child(light)
	var label := Label3D.new()
	label.text = REGIONS[i]
	label.font_size = 96
	label.pixel_size = 0.0066
	label.modulate = Color("#fff0c7")
	label.outline_size = 20
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_begin = 11.0
	label.visibility_range_begin_margin = 1.6
	label.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	p.add_child(label)
	label.position.y = top+1.1
	for side in [-1.0,1.0]:
		F.arc(p,[Vector3(0,top+0.65,0),Vector3(side*1.25,top+0.56,0),Vector3(side*2.48,top+0.61,0),Vector3(side*3.14,top+0.96,0)],0.21,Color("#823d45"))
		F.beam(p,Vector3(side*2.36,top+0.40,0),Vector3(side*2.36,top-0.01,0),0.033,0.033,trim)
		F.oval(p,Vector3(side*2.36,top-0.19,0),Vector3(0.16,0.22,0.16),Color("#ff9d69"))
	return orb
