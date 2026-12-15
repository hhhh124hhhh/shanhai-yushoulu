extends RefCounted

const Props = preload("res://lookdev_props.gd")
const Art = preload("res://assets/v09/stylized_meshes.gd")
const F = preload("res://forms.gd")
const Topography = preload("res://valley_topography.gd")

static var sculpted := false
static var practice_art := false
# Capture-only sunset set. Gameplay keeps its daylight; the cover needs warm
# light and long shadows that the flat noon never produces.
static var golden_hour := false
static var layered_crown: ArrayMesh
static var cut_stone: ArrayMesh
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

static var terrain_meshes: Dictionary[bool, ArrayMesh] = {}

static func make(root: Node3D, journey := false, practice := false) -> Array[Node3D]:
	sculpted = journey
	practice_art = practice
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
		env.fog_light_color = Color("#87aab7")
		# Was 0.0115. That density swallowed anything past 120 m, which is why
		# every distant mass read as a flat pale slab: the ridges were there and
		# invisible. Air still has to bite, just not all the way to the horizon.
		env.fog_density = 0.0046
		env.ambient_light_color = Color("#bed2df")
		env.ambient_light_energy = 0.56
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
	sun.light_color = Color("#ffe1ba") if journey else Color("#ffdab0")
	sun.light_energy = 0.95 if journey else 1.45
	sun.rotation_degrees = Vector3(-42,-101,0) if journey else Vector3(-30,-57,0)
	if golden_hour:
		sun.light_color = Color("#ff9c55")
		sun.light_energy = 1.58
		sun.rotation_degrees = Vector3(-9,-104,0)
	sun.shadow_enabled = not OS.has_feature("web")
	sun.directional_shadow_max_distance = 58.0 if journey else 74.0
	if journey:
		sun.shadow_opacity = 0.74
	if journey and not golden_hour:
		dusk_baseline.clear()
		preload("res://lookdev_environment.gd").configure(env, sun)
	root.add_child(sun)
	var land := F.shape(root,terrain_mesh(journey),Vector3.ZERO,Vector3.ONE,Color.WHITE)
	var land_mat := ShaderMaterial.new()
	land_mat.shader = preload("res://valley_ground.gdshader")
	land_mat.set_shader_parameter("journey",journey)
	land.material_override = land_mat
	preload("res://lookdev_ground.gd").apply(root, land_mat, journey, path_x, ground, clear_of_shrines)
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
			# These used to start at 55 m and the corridor runs to +-58, so the
			# near spires ended up standing on the trail with the camera inside
			# them. Keep the wall outside the walkable box.
			x = rng.randf_range(88,150)*(1 if i%2==0 else -1)
			z = rng.randf_range(-150,44)
		var width := rng.randf_range(5,18)
		var height := rng.randf_range(11,54)
		if journey:
			# These stood 55 m out and up to 54 m tall, which cropped them past the
			# top of frame: no sky, no ridge behind, everything read as one wall.
			height = rng.randf_range(12,32) if i < 22 else rng.randf_range(16,42)
		var tint := rng.randf()
		# Distant scenery previously overlapped the newly playable southern stretch.
		# Give the playable width and its orbit camera room before placing the spires.
		if journey and i >= 22:
			var scenery_edge := 86.0+width*1.75
			x = maxf(absf(x),scenery_edge)*(1.0 if x >= 0.0 else -1.0)
		var rock_color := Color("#355267").lerp(Color("#825b67"),tint)
		if journey:
			rock_color = Color("#263e46").lerp(Color("#627675"),0.18+0.65*tint)
			rock_color = rock_color.lerp(Color("#73848a"),smoothstep(90.0,213.0,Vector2(x,z).length())*0.39)
		var rebuilt := (journey or practice) and i in [0,4,7,11]
		pillar(root,rng,Vector3(x,-3,z),width,height,rock_color,not rebuilt)
		if rebuilt:
			var ridge := Art.place(root,"valley_ridge",Vector3(x,-3,z),Vector3(width*2.7,height*0.88,width*1.42))
			ridge.material_override = Props.stone()
			ridge.rotation.y = 0.23*sin(i*1.71)+0.36
			ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Every dressing pass draws from its own stream. Sharing one made the whole
	# valley reshuffle whenever an unrelated count changed, which is why the
	# layout could never be iterated on: fixing the spires replanted the forest.
	stands(root,seeded(9182))
	tree(root,seeded(311),ground(-8,9),1.55)
	tree(root,seeded(313),ground(10,-2),1.72)
	for i in range(69):
		var x := rng.randf_range(-54,54)
		var z := rng.randf_range(-119,38)
		if absf(x-path_x(z))>5.5:
			var s := rng.randf_range(0.35,1.4)
			var boulder := F.shape(root,cut_stone_mesh(),ground(x,z),Vector3(s,s*0.58,s*0.87),Color("#4a625f"))
			if in_art_sample(ground(x,z)):
				boulder.mesh = Art.mesh("slate" if s > 0.7 else "scree")
				boulder.material_override = Props.stone()
			else:
				boulder.material_override = Props.stone(Color("#4a625f"))
			boulder.rotation.y = rng.randf()*TAU
			if s >= 0.75:
				boulder.set_meta(&"field_source","rock")
			if s >= 0.62:
				root.register_obstacle(ground(x,z),s*0.76)
	wayside(root,seeded(2207))
	if journey:
		station_verge(root)
	ridge_lines(root,seeded(5510))
	meadow(root,seeded(3319))
	scatter(root,seeded(6613))
	var markers: Array[Node3D] = []
	for i in range(SHRINES.size()):
		var site := grounded(SHRINES[i])
		var edge_max := site.y
		for a in range(8):
			var ang := float(a)*TAU/8.0
			edge_max = maxf(edge_max,ground(site.x+cos(ang)*2.9,site.z+sin(ang)*2.9).y)
		site.y = maxf(site.y,edge_max+0.02)
		markers.append(shrine(root,site,i))
		if journey:
			root.register_obstacle(site,SHRINE_RADIUS)
	return markers

# Landscape height and vertex colors are deterministic and shared by title and journey.
static func terrain_mesh(journey: bool) -> ArrayMesh:
	if terrain_meshes.has(journey):
		return terrain_meshes[journey]
	var terrain := SurfaceTool.new()
	terrain.begin(Mesh.PRIMITIVE_TRIANGLES)
	terrain.set_smooth_group(0)
	var cell := 1 if journey else 2
	var width := 116 if journey else 58
	var depth := 287 if journey else 144
	var stride := depth+1
	for column in range(width+1):
		var x := -58+column*cell
		for row in range(stride):
			var z := -244+row*cell
			var path_center := 9.0*sin((z-13)*0.07)
			var path := smoothstep(5.5,0.7,absf(x-path_center))
			var noise := 0.5+0.34*sin(x*0.19+z*0.16)+0.15*cos(x*0.53-z*0.21)
			var grass := Color("#20403e").lerp(Color("#5f7350"),noise)
			var moss := 0.5+0.5*sin(x*0.41-z*0.37)
			grass = grass.lerp(Color("#4c6b52"),moss*0.32)
			terrain.set_color(grass.lerp(Color("#8e7c62"),path*0.72))
			terrain.add_vertex(ground(x,z))
	for column in range(width):
		for row in range(depth):
			var i := column*stride+row
			terrain.add_index(i)
			terrain.add_index(i+stride)
			terrain.add_index(i+1)
			terrain.add_index(i+stride)
			terrain.add_index(i+stride+1)
			terrain.add_index(i+1)
	terrain.generate_normals()
	var mesh := terrain.commit()
	terrain_meshes[journey] = mesh
	return mesh

static var dusk_baseline := {}

static func set_dusk(root: Node3D, amount: float) -> void:
	# Runtime dusk, not a capture switch. Guixu Gate is the chapter's threshold,
	# and the light going long and warm as the player crosses it is the only
	# signal in the scene that says the valley is closing behind them.
	if golden_hour:
		return
	var env: Environment = null
	var sun: DirectionalLight3D = null
	for child in root.get_children():
		if child is WorldEnvironment:
			env = child.environment
		elif child is DirectionalLight3D:
			sun = child
	if env == null or sun == null:
		return
	if dusk_baseline.is_empty():
		dusk_baseline = {
			"fog": env.fog_light_color, "density": env.fog_density,
			"ambient": env.ambient_light_color, "ambient_energy": env.ambient_light_energy,
			"sun": sun.light_color, "sun_energy": sun.light_energy, "sun_rotation": sun.rotation_degrees,
		}
		if env.sky != null and env.sky.sky_material is ShaderMaterial:
			var sky_material: ShaderMaterial = env.sky.sky_material
			dusk_baseline["night"] = sky_material.get_shader_parameter("night_amount")
	var weight := clampf(amount,0.0,1.0)
	env.fog_light_color = (dusk_baseline["fog"] as Color).lerp(Color("#a4b2be"),weight)
	env.fog_density = lerpf(dusk_baseline["density"], 0.65 if env.fog_mode == Environment.FOG_MODE_DEPTH else 0.0078, weight)
	env.ambient_light_color = (dusk_baseline["ambient"] as Color).lerp(Color("#a7bcd4"),weight)
	env.ambient_light_energy = lerpf(dusk_baseline["ambient_energy"],0.44,weight)
	sun.light_color = (dusk_baseline["sun"] as Color).lerp(Color("#ffc08f"),weight)
	sun.light_energy = lerpf(dusk_baseline["sun_energy"],1.06,weight)
	sun.rotation_degrees = (dusk_baseline["sun_rotation"] as Vector3).lerp(Vector3(-19.0,-106.0,0.0),weight)
	if dusk_baseline.has("night"):
		var sky_material: ShaderMaterial = env.sky.sky_material
		sky_material.set_shader_parameter("dusk_amount",weight)

static func seeded(value: int) -> RandomNumberGenerator:
	var local := RandomNumberGenerator.new()
	local.seed = value
	return local

static func path_x(z: float) -> float:
	return 9.0*sin((z-13.0)*0.07)

static func clear_of_path(x: float, z: float, margin: float) -> bool:
	return absf(x-path_x(z)) >= margin

static func clear_of_shrines(x: float, z: float, margin: float) -> bool:
	for site in SHRINES:
		if Vector2(x-site.x,z-site.z).length() < margin:
			return false
	return true

static var tree_sites: Array[Vector2] = []

static func in_art_sample(at: Vector3) -> bool:
	if practice_art:
		return at.z > -114.0 and at.z < -62.0
	return sculpted and at.z > -27.0 and at.z < 37.0

static func tree_asset(at: Vector3) -> String:
	if at.x < -5.0 and at.z > 0.0:
		return "copper_maple"
	if at.x > 5.0 and at.z > -6.0:
		return "wind_pine"
	return ["wind_pine","copper_maple","ravine_cedar"][posmod(roundi(at.x*1.77+at.z*0.73),3)]

static func new_tree_canopy(root: Node3D, id: String, at: Vector3, basis: Basis) -> void:
	var centers: Array[Array] = [
		[Vector3(-1.86,2.78,-0.33),Vector3(0.70,3.30,1.23),Vector3(1.83,3.9,0.38),Vector3(0.58,4.54,-0.39)],
		[Vector3(-1.65,3.10,0.84),Vector3(1.66,3.62,0.36),Vector3(-1.12,4.00,-0.85),Vector3(0.28,4.51,0.09)],
		[Vector3(-0.98,2.82,0.35),Vector3(0.93,3.32,-0.39),Vector3(-0.73,4.10,-0.44),Vector3(0.73,4.71,0.37),Vector3(0.13,5.63,-0.05)]
	]
	var variant := ["wind_pine","copper_maple","ravine_cedar"].find(id)
	var extents: Vector3 = [Vector3(1.48,0.56,1.19),Vector3(1.48,0.78,1.23),Vector3(1.04,0.55,0.85)][variant]
	for center: Vector3 in centers[variant]:
		root.register_camera_volume(Transform3D(basis.scaled_local(extents),at+basis*center),true)

static func append_mesh(tool: SurfaceTool, mesh: ArrayMesh, at: Vector3, basis: Basis) -> void:
	var data := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	for index: int in data[Mesh.ARRAY_INDEX]:
		var leaf: Color = colors[index]
		var sunlit := smoothstep(2.1,5.2,points[index].y)
		tool.set_color(leaf.lerp(Color("#ffd99c"),sunlit*.15).darkened(.13*(1.-sunlit)))
		tool.add_vertex(at+basis*points[index])

static func station_verge(root: Node3D) -> void:
	# Three grounded slabs lead the eye from the open road to the maple and shrine.
	for i in 3:
		var foot := ground(-10.15+i*0.77,13.1-i*0.77)
		var slab := Art.place(root,"escarpment" if i == 0 else "slate",foot-Vector3.UP*0.13,Vector3(1.12,0.64,0.83)*(1.40-i*0.27))
		slab.rotation.y = -0.47+i*0.78
		root.register_obstacle(foot,0.91-i*0.18)
	for i in 12:
		var foot := ground(-5.2+sin(i*2.37)*1.28,19.5+cos(i*2.37)*2.3)
		var plant := Art.place(root,"wildflowers" if i%3 == 0 else "tussock",foot,Vector3.ONE*(0.67+0.24*sin(i*1.47)))
		plant.rotation.y = i*2.37
		plant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func stands(root: Node3D, rng: RandomNumberGenerator) -> void:
	# Woodland in stands rather than single trees sprinkled on a grid. An evenly
	# scattered field of lone trees reads as garden ornaments and leaves the
	# middle distance empty; a stand with a shared edge gives the eye one mass to
	# measure the ridge behind it against.
	#
	# Merge each stand by spatial cell so offscreen trees can be culled together.
	tree_sites.clear()
	var spots: Array[Vector3] = []
	var z := 31.0
	while z > -188.0:
		z -= rng.randf_range(4.2,6.4)
		var sides: Array[float] = [-1.0,1.0]
		for side in sides:
			if rng.randf() > 0.68:
				continue
			var cx := path_x(z)+side*rng.randf_range(10.5,26.0)
			if absf(cx) > 53.0 or not clear_of_shrines(cx,z,9.5) or not clear_of_clearings(cx,z,2.0):
				continue
			if not room_for(cx,z,4.4):
				continue
			tree_sites.append(Vector2(cx,z))
			var spread := rng.randf_range(2.4,4.9)
			for n in range(rng.randi_range(2,4)):
				var angle := rng.randf()*TAU
				var reach := sqrt(rng.randf())*spread
				var x := cx+cos(angle)*reach
				var zz := z+sin(angle)*reach*0.72
				if absf(x) > 54.0 or not clear_of_path(x,zz,7.4) or not clear_of_shrines(x,zz,7.2) or not clear_of_clearings(x,zz,2.0):
					continue
				spots.append(Vector3(x,zz,rng.randf_range(0.58,1.38)))
	var chunks: Dictionary[Vector2i, SurfaceTool] = {}
	for spot in spots:
		var at := ground(spot.x,spot.y)
		var tree_scale := spot.z
		var key := Vector2i(floori(at.x/34.0),floori(at.z/34.0))
		if not chunks.has(key):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surface.set_smooth_group(-1)
			chunks[key] = surface
		var variation := seeded(int(spot.x*37.0+spot.y*91.0+7127.0))
		if in_art_sample(at):
			var id := tree_asset(at)
			var basis := Basis(Vector3.UP,variation.randf()*TAU).scaled_local(Vector3(variation.randf_range(0.83,1.10),variation.randf_range(0.83,1.12),variation.randf_range(0.86,1.12))*tree_scale)
			append_mesh(chunks[key],Art.mesh(id),at,basis)
			new_tree_canopy(root,id,at,basis)
		else:
			tree_into(chunks[key],variation,at,tree_scale)
			root.register_camera_volume(Transform3D(Basis.from_scale(Vector3(3.48,1.72,3.48)*tree_scale),at+Vector3(0,4.38*tree_scale,0)),true)
		root.register_obstacle(at,0.26*tree_scale)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.88
	for surface in chunks.values():
		surface.generate_normals()
		var node := F.shape(root,surface.commit(),Vector3.ZERO,Vector3.ONE,Color.WHITE)
		node.material_override = mat
		node.set_meta(&"landscape_batch",true)
	print("LANDSCAPE stands trees=%d meshes=%d" % [spots.size(),chunks.size()])

# Ground the design keeps bare on purpose: the crosswind slope the deer rides
# across and the ember-gap crossing. Both are checked by the route fixtures, and
# dressing them with stands or walls breaks traversal outright.
const CLEARINGS := [
	[Vector2(19.0,-83.0),Vector2(40.0,-55.0)],
	[Vector2(-31.0,-39.0),Vector2(-9.0,-23.0)],
	[Vector2(-17.0,-110.0),Vector2(17.0,-74.0)],
]

static func clear_of_clearings(x: float, z: float, margin: float) -> bool:
	for box in CLEARINGS:
		var low: Vector2 = box[0]
		var high: Vector2 = box[1]
		if x > low.x-margin and x < high.x+margin and z > low.y-margin and z < high.y+margin:
			return false
	return true

static func room_for(x: float, z: float, radius: float) -> bool:
	# Keeps a new stand from landing on one already planted. Without this the
	# stands merged into a hedge and the stones formed a bead chain.
	for site in tree_sites:
		if Vector2(x,z).distance_to(site) < radius:
			return false
	return true

static var stone_mesh: ArrayMesh
static func weathered_stone() -> ArrayMesh:
	if stone_mesh != null:
		return stone_mesh

	var points := PackedVector3Array()
	for i in 9:
		var a := TAU*i/9.
		var radial := Vector3(cos(a),0,sin(a))
		points.append(radial*(.94+.09*sin(3*a))-Vector3.UP*.39)
		points.append(radial*(.82+.11*cos(4*a))+Vector3.UP*(.38+.17*sin(2*a)))
		points.append(radial*(.51+.09*sin(4*a))+Vector3(.14,.84+.12*cos(a),-.11))

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for k in 9:
		var a := k*3
		var b := ((k+1)%9)*3
		for j in 2:
			for idx in [a+j,b+j,b+j+1,a+j,b+j+1,a+j+1]:
				surface.add_vertex(points[idx])
		for v in [points[a+2],points[b+2],Vector3(.14,.985,-.11),points[b],points[a],Vector3(0,-.55,0)]:
			surface.add_vertex(v)
	surface.generate_normals()
	stone_mesh = surface.commit()
	return stone_mesh

static func boulders(root: Node3D, rng: RandomNumberGenerator) -> void:
	# Stones break up the same way: a few chunks fallen together under a slope,
	# with open meadow between the groups.
	var sites: Array[Vector2] = []
	for g in range(30):
		var z := rng.randf_range(-186,34)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var cx := path_x(z)+side*rng.randf_range(6.4,30.0)
		if absf(cx) > 55.0 or not room_for(cx,z,6.5) or not clear_of_clearings(cx,z,0.5):
			continue
		var clash := false
		for site in sites:
			if Vector2(cx,z).distance_to(site) < 9.0:
				clash = true
		if clash:
			continue
		sites.append(Vector2(cx,z))
		for n in range(rng.randi_range(2,4)):
			var angle := rng.randf()*TAU
			var reach := sqrt(rng.randf())*rng.randf_range(0.7,2.1)
			var x := cx+cos(angle)*reach
			var zz := z+sin(angle)*reach*0.8
			if absf(x) > 56.0 or not clear_of_path(x,zz,5.2) or not clear_of_clearings(x,zz,0.5):
				continue
			# One shoulder-sized stone per group, the rest keep it company.
			var s := rng.randf_range(0.62,1.08) if n == 0 else rng.randf_range(0.24,0.62)
			var boulder := F.shape(root,weathered_stone(),ground(x,zz),Vector3(s,s*.60,s*.86),Color("#49626a"))
			boulder.material_override = Props.stone(Color("#49626a"))
			boulder.rotation.z = .14*sin(x*3.1+zz)
			boulder.rotation.y = rng.randf()*TAU
			if s >= 0.75:
				boulder.set_meta(&"field_source","rock")
			if s >= 0.55:
				root.register_obstacle(ground(x,zz),s*0.72)

static func wayside(root: Node3D, rng: RandomNumberGenerator) -> void:
	# Human-scale furniture along the trail: stacked walls, standing tablets and
	# two lean-to shelters. At 15-40 m these are the only things that tell the eye
	# how far the middle distance actually is.
	var stone := Color("#4a5b60")
	var moss := Color("#5d7563")
	for i in range(9):
		var z := 24.0-float(i)*17.5+rng.randf_range(-3.0,3.0)
		var side := -1.0 if i%2 == 0 else 1.0
		var x := path_x(z)+side*rng.randf_range(8.6,12.6)
		if not clear_of_shrines(x,z,7.0) or not clear_of_clearings(x,z,1.0):
			continue
		wall(root,rng,Vector3(x,0,z),side*-1.0,rng.randf_range(3.0,6.4),stone)
	for i in range(6):
		var z := 16.0-float(i)*27.0+rng.randf_range(-4.0,4.0)
		var side := -1.0 if i%2 == 1 else 1.0
		var x := path_x(z)+side*rng.randf_range(7.6,10.4)
		if not clear_of_shrines(x,z,6.5) or not clear_of_clearings(x,z,1.0):
			continue
		stele(root,rng,ground(x,z),stone,moss,rng.randf_range(0.9,1.6))
	for i in range(3):
		var z := 6.0-float(i)*62.0+rng.randf_range(-6.0,6.0)
		var side := -1.0 if i%2 == 0 else 1.0
		var x := path_x(z)+side*rng.randf_range(11.0,15.0)
		if not clear_of_shrines(x,z,8.0) or not clear_of_clearings(x,z,1.0):
			continue
		shelter(root,rng,ground(x,z),Color("#4b3f38"),Color("#8a7c5c"),rng.randf()*TAU)

static func wall(root: Node3D, rng: RandomNumberGenerator, at: Vector3, facing: float, length: float, color: Color) -> void:
	# A dry-stacked run of stones, waist high, running along the trail. Broken in
	# the middle so it reads as ruin rather than a fence.
	var node := F.pivot(root,at)
	node.rotation.y = facing+PI*0.5+rng.randf_range(-0.12,0.12)
	var chunks := int(length/0.72)
	var gap := rng.randi_range(2,chunks-2) if chunks > 4 else -1
	for c in range(chunks):
		if c == gap or c == gap+1:
			continue
		var h := rng.randf_range(0.30,0.62)
		var w := rng.randf_range(0.34,0.52)
		var offset := -length*0.5+0.72*float(c)+rng.randf_range(-0.06,0.06)
		for layer in range(1 if h < 0.46 else 2):
			var y := 0.16+h*0.5*float(layer) if layer == 0 else 0.16+h*0.86
			var piece := F.oval(node,Vector3(offset+rng.randf_range(-0.06,0.06),y,0.0),
				Vector3(w*0.62,h*0.62,w*0.5),color.lerp(Color("#71807f"),rng.randf()*0.6))
			piece.rotation.y = rng.randf()*TAU
			piece.rotation.z = rng.randf_range(-0.09,0.09)
	if length > 4.2:
		root.register_obstacle(at,length*0.34)

static func stele(root: Node3D, rng: RandomNumberGenerator, at: Vector3, stone: Color, moss: Color, height: float) -> void:
	var node := F.pivot(root,at)
	node.rotation.y = rng.randf()*TAU
	node.rotation.z = rng.randf_range(-0.10,0.10)
	F.oval(node,Vector3(0,0.09,0),Vector3(0.72,0.15,0.52),stone.darkened(0.20))
	# A slab, not a post: wide and thin with a tapered crown. As a four-sided
	# cylinder it read as a tree stump standing in the grass.
	var width := height*rng.randf_range(0.46,0.60)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(stone)
	var foot := height*0.06
	var shoulder := height*0.86
	for side in [0,1]:
		var z := -0.11 if side == 0 else 0.11
		var quad := [Vector3(-width*0.5,foot,z),Vector3(width*0.5,foot,z),Vector3(width*0.42,shoulder,z),Vector3(-width*0.42,shoulder,z)]
		var order := [0,1,2,0,2,3] if side == 0 else [0,2,1,0,3,2]
		for i in order:
			st.add_vertex(quad[i])
	for edge in [0,1]:
		var x0 := -width*0.5 if edge == 0 else width*0.5
		var x1 := -width*0.42 if edge == 0 else width*0.42
		var order := [0,1,2,0,2,3] if edge == 0 else [0,2,1,0,3,2]
		var quad := [Vector3(x0,foot,-0.11),Vector3(x0,foot,0.11),Vector3(x1,shoulder,0.11),Vector3(x1,shoulder,-0.11)]
		for i in order:
			st.add_vertex(quad[i])
	st.set_color(stone.lightened(0.06))
	for point in [Vector3(-width*0.42,shoulder,-0.11),Vector3(width*0.42,shoulder,-0.11),Vector3(width*0.42,shoulder,0.11),
			Vector3(-width*0.42,shoulder,-0.11),Vector3(width*0.42,shoulder,0.11),Vector3(-width*0.42,shoulder,0.11)]:
		st.add_vertex(point)
	st.generate_normals()
	var slab := F.shape(node,st.commit(),Vector3.ZERO,Vector3.ONE,Color.WHITE)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.95
	slab.material_override = mat
	F.oval(node,Vector3(0,shoulder+0.02,0),Vector3(width*0.34,0.07,0.16),moss.lerp(stone,0.35))
	root.register_obstacle(at,0.55)

static func shelter(root: Node3D, rng: RandomNumberGenerator, at: Vector3, post: Color, thatch: Color, yaw: float) -> void:
	var node := F.pivot(root,at)
	node.rotation.y = yaw
	var w := rng.randf_range(1.9,2.7)
	var d := rng.randf_range(1.7,2.3)
	var h := rng.randf_range(1.9,2.5)
	for sx in [-1.0,1.0]:
		for sz in [-1.0,1.0]:
			var base := Vector3(sx*w*0.5,0,sz*d*0.5)
			var top := Vector3(sx*w*0.44,h*0.72,sz*d*0.42)
			F.beam(node,base,top,0.085,0.065,post,4)
			root.register_obstacle(at+node.basis*base,0.28)
	# Carry the rafters on a continuous beam above each pair of posts.
	var roof := SurfaceTool.new()
	roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ridge_height := h*0.98
	var edge_height := h*0.72
	var extent := w*0.59
	for side in [-1.0,1.0]:
		var sway := rng.randf_range(-0.05,0.05)
		var eave: float = side*d*0.62
		var a := Vector3(-extent,ridge_height,sway)
		var b := Vector3(extent,ridge_height,sway)
		var c := Vector3(extent*1.10,edge_height,eave)
		var e := Vector3(-extent*1.10,edge_height,eave)
		for point in ([a,b,c,a,c,e] if side > 0 else [a,c,b,a,e,c]):
			roof.add_vertex(point)
		F.beam(node,Vector3(-extent,edge_height,side*d*0.42),Vector3(extent,edge_height,side*d*0.42),0.071,0.063,post,4)
		F.beam(node,e,c,0.048,0.048,thatch.darkened(0.23),4)
	roof.generate_normals()
	var canopy := F.shape(node,roof.commit(),Vector3.ZERO,Vector3.ONE,thatch)
	var surface := F.material(thatch).duplicate() as StandardMaterial3D
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	canopy.material_override = surface
	F.beam(node,Vector3(-extent,ridge_height,0),Vector3(extent,ridge_height,0),0.078,0.078,post,5)
	# One crate and a bundle of cut reeds under the eave: someone shelters here.
	F.oval(node,Vector3(w*0.22,0.20,d*0.10),Vector3(0.34,0.22,0.30),Color("#6d5a44"))
	F.beam(node,Vector3(-w*0.26,0.0,-d*0.08),Vector3(-w*0.24,0.62,-d*0.10),0.16,0.09,thatch.darkened(0.2),5)
	root.register_obstacle(at,w*0.5)

static func ridge_lines(root: Node3D, rng: RandomNumberGenerator) -> void:
	# The far side of the valley. The isolated spires gave the horizon a few
	# pale slabs but no continuous crest, so the cool colour had nothing to sit
	# on and the eye stopped at the meadow's edge. These run beside and beyond
	# the playable corridor, never across it.
	var far := Color("#33454f")
	var mid := Color("#3c525c")
	var near := Color("#48606b")
	# Placed outside the playable corridor (+-58 x, 18..-226 z) with real margin.
	# The first pass sat at 96 m and cut straight through the walkable box.
	ridge_line(root,rng,Vector2(-124,60),Vector2(-142,-268),58.0,near,0.0)
	ridge_line(root,rng,Vector2(124,60),Vector2(142,-268),64.0,near,2.4)
	ridge_line(root,rng,Vector2(-150,-268),Vector2(150,-268),72.0,mid,1.1)
	ridge_line(root,rng,Vector2(-184,86),Vector2(-206,-308),92.0,far,3.6)
	ridge_line(root,rng,Vector2(184,86),Vector2(206,-308),98.0,far,0.7)
	ridge_line(root,rng,Vector2(-214,-318),Vector2(214,-318),116.0,far.lightened(0.10),2.0)

static func ridge_line(root: Node3D, rng: RandomNumberGenerator, from: Vector2, to: Vector2, peak: float, color: Color, phase: float) -> void:
	# One crest as a ribbon: inner foot, ridge, outer foot. Sloping inward keeps
	# it a surface rather than a billboard, so walking along the trail changes
	# its silhouette instead of sliding a cut-out around.
	var dir := (to-from).normalized()
	var inward := Vector2(-dir.y,dir.x)
	if inward.x*from.x+inward.y*from.y < 0.0:
		inward = -inward
	var count := 44
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner_foot: Array[Vector3] = []
	var crest: Array[Vector3] = []
	var crest_far: Array[Vector3] = []
	for i in range(count+1):
		var t := float(i)/float(count)
		var p := from.lerp(to,t)
		var swell := 0.40+0.34*sin(t*8.6+phase)+0.20*sin(t*21.0+phase*1.9)
		swell += 0.12*sin(t*44.0+phase*3.3)+rng.randf_range(-0.05,0.05)
		var h := peak*clampf(0.46+0.54*swell,0.16,1.12)
		inner_foot.append(Vector3(p.x+inward.x*30.0,-14.0,p.y+inward.y*30.0))
		crest.append(Vector3(p.x,h,p.y))
		crest_far.append(Vector3(p.x-inward.x*26.0,h*0.42,p.y-inward.y*26.0))
	for i in range(count):
		var low := color.darkened(0.22)
		# Inner face, lit from the valley.
		st.set_color(low)
		st.add_vertex(inner_foot[i])
		st.set_color(color.lightened(0.10))
		st.add_vertex(crest[i])
		st.add_vertex(crest[i+1])
		st.set_color(low)
		st.add_vertex(inner_foot[i])
		st.add_vertex(inner_foot[i+1])
		st.set_color(color.lightened(0.10))
		st.add_vertex(crest[i+1])
		# Outer face, kept for the silhouette where two ridges overlap.
		st.set_color(color.darkened(0.34))
		st.add_vertex(crest[i])
		st.add_vertex(crest_far[i])
		st.add_vertex(crest_far[i+1])
		st.set_color(color.lightened(0.10))
		st.add_vertex(crest[i])
		st.add_vertex(crest_far[i+1])
		st.add_vertex(crest[i+1])
	st.generate_normals()
	var mesh := F.shape(root,st.commit(),Vector3.ZERO,Vector3.ONE,Color.WHITE)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	# Unshaded on purpose. The warm key turns lit rock into the pale pink slabs
	# that were already on the horizon; a ridge behind the valley has to stay
	# cool, and its volume comes from the vertex gradient, not from the sun.
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	# The ribbon's winding points outward on the far slope and inward on the near
	# one, so half of it was being culled and the whole crest never appeared.
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func pillar(root: Node3D, rng: RandomNumberGenerator, at: Vector3, radius: float, height: float, color: Color, render := true) -> void:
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
	if not render:
		return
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
	if in_art_sample(at):
		var id := tree_asset(at)
		Art.place(t,id).set_meta(&"landscape_batch",true)
		new_tree_canopy(root,id,at,t.basis)
		root.register_camera_volume(Transform3D(Basis.from_scale(Vector3(0.56,1.54,0.48)*s),t.to_global(Vector3(-0.22,1.35,0))))
		return
	var trunk := Transform3D(Basis.from_scale(Vector3(0.34,2.35,0.34)*s),t.to_global(Vector3(-0.18,2.12,0.04)))
	root.register_camera_volume(trunk)
	var bark := Color("#53443e")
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
				var copper := Color("#823435").lerp(Color("#d67a42"),clampf((hue.g-.22)*2.6+.08*n,0.,1.))
				crown = F.shape(t,crown_mesh(),point,span,copper)
				crown.rotation.y = angle+n*0.81
				crown.rotation.z = 0.08*sin(n*1.8+i)
			else:
				crown = F.oval(t,point,span,hue)
			root.register_camera_volume(crown.global_transform,sculpted)

static var crown_vertices: PackedVector3Array

static func crown_points() -> PackedVector3Array:
	if crown_vertices.is_empty():
		var arrays := crown_mesh().surface_get_arrays(0)
		var raw: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		crown_vertices = raw
	return crown_vertices

static func push_cylinder(st: SurfaceTool, a: Vector3, b: Vector3, bottom: float, top: float, color: Color) -> void:
	var axis := b-a
	if axis.length_squared() < 0.0001:
		return
	axis = axis.normalized()
	var guide := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var right := axis.cross(guide).normalized()
	var forward := right.cross(axis).normalized()
	var sides := 8
	st.set_color(color)
	for i in range(sides):
		var t0 := TAU*float(i)/float(sides)
		var t1 := TAU*float(i+1)/float(sides)
		var d0 := right*cos(t0)+forward*sin(t0)
		var d1 := right*cos(t1)+forward*sin(t1)
		for point in [a+d0*bottom, a+d1*bottom, b+d1*top, a+d0*bottom, b+d1*top, b+d0*top]:
			st.add_vertex(point)

static func push_crown(st: SurfaceTool, at: Vector3, basis: Basis, color: Color) -> void:
	# Reuse the forest batch. Amber tips and shaded undersides follow local height.
	var shade := color.lerp(Color("#532f39"),.46)
	var highlight := color.lerp(Color("#ffbe68"),.47)
	for point in crown_points():
		st.set_color(shade.lerp(highlight,smoothstep(-.57,.94,point.y+.13*point.x)))
		st.add_vertex(at+basis*point)

static func tree_into(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, s: float) -> void:
	# Same silhouette as tree(), written straight into a shared surface. The yaw
	# is baked per tree so a merged forest does not share one facing.
	var yaw := Basis(Vector3.UP,rng.randf()*TAU)
	var bark := Color("#51363e")
	var place := func(p: Vector3) -> Vector3:
		return at+yaw*(p*s)
	for root_index in 3:
		var axis := Vector3.RIGHT.rotated(Vector3.UP,root_index*TAU/3.0)
		push_cylinder(st,place.call(Vector3(-.06,.49,0)),place.call(axis*.76-Vector3.UP*.14),.185*s,.052*s,bark)
	push_cylinder(st,place.call(Vector3.ZERO),place.call(Vector3(-0.44,2.25,0.12)),0.34*s,0.22*s,bark)
	push_cylinder(st,place.call(Vector3(-0.44,2.25,0.12)),place.call(Vector3(0.36,4.45,0)),0.24*s,0.11*s,bark)
	for i in range(5):
		var angle := TAU*float(i)/5.0
		var v := Vector3(cos(angle)*rng.randf_range(1.4,2.5),rng.randf_range(3.3,5.4),sin(angle)*rng.randf_range(1.4,2.5))
		push_cylinder(st,place.call(Vector3(-0.38,2.12+float(i)*0.26,0)),place.call(v),0.105*s,0.04*s,bark)
		for n in range(3):
			var hue := Color("#943d42").lerp(Color("#ff8f58"),rng.randf())
			var point := v+Vector3(rng.randf_range(-0.8,0.8),float(n)*0.24,rng.randf_range(-0.8,0.8))
			var span := Vector3(rng.randf_range(1.1,1.8),rng.randf_range(0.36,0.67),rng.randf_range(0.86,1.54))
			var copper := Color("#7b3d35").lerp(Color("#ca824d"),hue.g)
			var basis := yaw*Basis.from_euler(Vector3(0,angle+float(n)*0.81,0.08*sin(float(n)*1.8+float(i))))*Basis.from_scale(span*s)
			push_crown(st,at+yaw*(point*s),basis,copper)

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
			var margin := width*(1.0+0.18*sin(a*5.0+level*0.45)+0.13*cos(a*3.0+level*0.9))
			ring.append(Vector3(cos(a)*margin+height*0.15,height+0.13*sin(a*4.0+level),sin(a)*margin))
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

static func cut_stone_mesh() -> ArrayMesh:
	if cut_stone != null:
		return cut_stone
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for ledge in range(3):
		var ring := PackedVector3Array()
		for side in range(8):
			var a := TAU*side/8.0
			var width: float = [0.72,1.0,0.61][ledge]*(1.0+0.13*sin(a*3.0))
			var height: float = [-0.32,0.31,0.81][ledge]+sin(a*2.0+ledge*0.66)*0.14
			ring.append(Vector3(cos(a)*width-height*0.15,height,sin(a)*width+height*0.14))
		rings.append(ring)
	for side in range(8):
		var next := (side+1)%8
		for ledge in range(2):
			var lower := rings[ledge]
			var upper := rings[ledge+1]
			for vertex in [lower[side],lower[next],upper[next],lower[side],upper[next],upper[side]]:
				st.add_vertex(vertex)
		for vertex in [rings[2][side],rings[2][next],Vector3(-0.13,0.84,0.10)]:
			st.add_vertex(vertex)
	st.generate_normals()
	cut_stone = st.commit()
	return cut_stone

static func grass_blade(st: SurfaceTool, at: Vector3, turn: float, height: float, width: float, tip: Color) -> void:
	var side := Vector3(cos(turn),0,sin(turn))*width
	var bend := Vector3(-side.z,0,side.x)*1.85
	var middle := at+Vector3.UP*height*0.57+bend*0.43
	var points := [at-side*0.42,at+side*0.42,middle-side,middle+side,at+Vector3.UP*height+bend]
	var heights := [0.0,0.0,0.57,0.57,1.0]
	for i in [0,1,2,1,3,2,2,3,4]:
		var part: float = heights[i]
		st.set_uv(Vector2(0,part))
		st.set_color(Color("#34544b").lerp(tip,part))
		st.add_vertex(points[i])

static func meadow(root: Node3D, rng: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colors := [Color("#496b5c"),Color("#748564"),Color("#8d906e")]
	for group in range(1440):
		var z := rng.randf_range(-190,37)
		var x := rng.randf_range(-55,55)
		var beside_path := group >= 970
		if beside_path:
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			x = path_x(z)+side*rng.randf_range(5.4,11.0)
		var meadow_edge := sin(x*0.18+z*0.19)*cos(z*0.16-x*0.08)
		if meadow_edge < -0.34 or not clear_of_path(x,z,4.0) or not clear_of_shrines(x,z,4.0):
			continue
		var tint: Color = colors[rng.randi_range(0,colors.size()-1)]
		var size := rng.randf_range(0.62,1.18)
		for blade in range(rng.randi_range(3,6)):
			var point := ground(x+rng.randf_range(-0.38,0.38),z+rng.randf_range(-0.38,0.38))
			grass_blade(st,point,rng.randf()*TAU,rng.randf_range(0.17,0.43)*size,rng.randf_range(0.029,0.058)*size,tint)
	st.generate_normals()
	var mi := F.shape(root,st.commit(),Vector3.ZERO,Vector3.ONE,Color.WHITE)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://valley_grass.gdshader")
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func scatter(root: Node3D, rng: RandomNumberGenerator) -> void:
	# Ground clutter that gives the eye something to measure distance against:
	# pebbles, fallen branches and low shrubs, all instanced in three batches so
	# the cost stays flat. Decoration only, nothing here registers an obstacle.
	var open := func() -> Vector3:
		var x := rng.randf_range(-52,52)
		var z := rng.randf_range(-188,34)
		if absf(x-path_x(z)) < 5.0:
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
	# Ground scatter is small enough to read from its shading without a shadow pass.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
			var position := Vector3(rng.randf_range(-0.7,0.7),s*0.28,rng.randf_range(-0.7,0.7))
			var tint := Color("#5d6a70").lerp(Color("#8d8e82"),rng.randf()*0.5)
			var stone: MeshInstance3D
			if in_art_sample(at):
				var point := node.to_global(position)
				position.y = elevation(point.x,point.z)-at.y-0.025
				stone = Art.place(node,"scree",position,Vector3(s,s*0.66,s*0.82))
			else:
				stone = F.oval(node,position,Vector3(s,s*0.58,s*0.82),tint)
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
	var stone := Color("#475c5e")
	var trim := Color("#bb9467")
	F.beam(p,Vector3(0,-1.65 if sculpted else -0.85,0),Vector3(0,0.12,0),SHRINE_RADIUS,SHRINE_RADIUS-0.2,stone,12)
	F.beam(p,Vector3(0,0.12,0),Vector3(0,0.28,0),2.75,2.63,trim,12)
	if sculpted:
		# Recessed jade band below the brass rim.
		F.beam(p,Vector3(0,-0.25,0),Vector3(0,-0.12,0),SHRINE_RADIUS+0.02,SHRINE_RADIUS,Color("#234346"),12)
		F.beam(p,Vector3(0,-0.12,0),Vector3(0,-0.085,0),SHRINE_RADIUS,SHRINE_RADIUS,trim,12)
	for s in [-1.0,1.0]:
		var a := Vector3(s*2.05,0.21,0)
		var b := Vector3(s*1.72,4.2+(1 if i==3 else 0),0)
		F.beam(p,a,b,0.37,0.30,stone,6)
		if sculpted:
			F.beam(p,a-Vector3.UP*0.02,a.lerp(b,0.14),0.51,0.41,stone.darkened(0.22),6)
			F.beam(p,a.lerp(b,0.79),a.lerp(b,0.94),0.34,0.42,Color("#735940"),6)
		var up := (b-a).normalized()
		var right := up.cross(Vector3.BACK)
		var camera_shape := Basis(right*0.63,up*(a.distance_to(b)*0.65),Vector3.BACK*0.63)
		root.register_camera_volume(Transform3D(camera_shape,at+(a+b)*0.5))
		F.beam(p,b,b+Vector3(s*0.1,0.67,0),0.38,0.10,trim,5)
	var top := 3.75+(1 if i==3 else 0)
	var battle_roof := practice_art and i == 3
	F.beam(p,Vector3(-2.56,top,0),Vector3(2.56,top,0),0.20,0.20,stone,6)
	root.register_camera_volume(Transform3D(Basis.from_scale(Vector3(2.62,0.37,0.32)),at+Vector3.UP*top))
	F.beam(p,Vector3(-2.86,top+0.44,0),Vector3(2.86,top+0.44,0),0.12,0.12,trim,6)
	if sculpted:
		var eave := BoxMesh.new()
		for s in [-1.0,1.0]:
			var ledge := F.shape(p,eave,Vector3(0,top+0.37,s*0.26),Vector3(5.7,0.13,0.21),Color("#6f4c43"))
			ledge.rotation.x = s*0.14
			F.beam(p,Vector3(s*1.51,top-0.57,0),Vector3(s*2.17,top-0.05,0),0.10,0.13,Color("#88684d"),4)
	# Paired cinnabar lanterns keep the central sightline clear.
	for side in [-1.0,1.0]:
		var hook := Vector3(side*2.43,top-.09,0)
		F.beam(p,hook,hook+Vector3.DOWN*.34,.023,.023,trim)
		F.oval(p,hook+Vector3.DOWN*.51,Vector3(.18,.244,.18),Color("#cd4e31"))
		for depth in [.32,.70]:
			var cap: Vector3 = hook+Vector3.DOWN*depth
			F.beam(p,cap,cap+Vector3.UP*.045,.134,.133,trim,10)
		F.beam(p,hook+Vector3.DOWN*.72,hook+Vector3.DOWN*.95,.022,.049,Color("#d99145"))
	var orb := F.pivot(p,Vector3(0,1.83,0))
	var orb_core := F.oval(orb,Vector3.ZERO,Vector3(0.31,0.53,0.31),Color("#8dffe0"))
	if i == 0:
		Props.seal(orb,orb_core)
	var light := OmniLight3D.new()
	light.light_color = Color("#7fffe0")
	light.omni_range = 7
	light.light_energy = 0.56
	orb.add_child(light)
	var label := Marker3D.new()
	label.set_meta(&"caption",REGIONS[i])
	label.set_meta(&"route_sign",true)
	p.add_child(label)
	label.position.y = top+0.89
	root.landmark_signs.append(label)
	if battle_roof:
		Art.place(p,"post_roof",Vector3.UP*(top-1.08),Vector3(1.34,0.52,0.62))
		root.register_camera_volume(Transform3D(Basis.from_scale(Vector3(3.17,0.50,1.08)),at+Vector3.UP*(top+0.85)),false,true)
	for side in [-1.0,1.0]:
		if battle_roof:
			Art.place(p,"lantern",Vector3(side*2.36,top-0.07,0.39))
		else:
			F.arc(p,[Vector3(0,top+0.65,0),Vector3(side*1.25,top+0.56,0),Vector3(side*2.48,top+0.61,0),Vector3(side*3.14,top+0.96,0)],0.21,Color("#823d45"))
			F.beam(p,Vector3(side*2.36,top+0.40,0),Vector3(side*2.36,top-0.01,0),0.033,0.033,trim)
			F.oval(p,Vector3(side*2.36,top-0.19,0),Vector3(0.16,0.22,0.16),Color("#ff9d69"))
	return orb
