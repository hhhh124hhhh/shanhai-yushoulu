extends RefCounted

const Art = preload("res://assets/v09/stylized_meshes.gd")
const Land = preload("res://landscape.gd")
const Form = preload("res://forms.gd")
const Topography = preload("res://valley_topography.gd")
const JADE := Color("#a9dfca")
const AMBER := Color("#f5b071")

static var stone_grain: ImageTexture

var cloth: Array[Node3D] = []
var pollen: MultiMeshInstance3D
var tarn_material: ShaderMaterial

func build(world: Node3D) -> void:
	var scene := Form.pivot(world,Vector3.ZERO)
	scene.name = "SculptedValley"
	var rng := RandomNumberGenerator.new()
	rng.seed = 2169
	tarn(scene)
	for site in [
		[Vector2(-10,10),Vector3(3.8,3.3,3.1),Color("#59616a")],
		[Vector2(6,8),Vector3(4.5,4.7,3.8),Color("#576974")],
		[Vector2(-25,-30),Vector3(3.5,4.7,4.2),Color("#765b58")],
		[Vector2(-15.6,-30),Vector3(3.1,4.0,3.6),Color("#76615e")],
		[Vector2(-22.7,-35),Vector3(1.65,2.9,2.6),Color("#775d59")],
		[Vector2(5,-28),Vector3(2.2,3.1,2.2),Color("#526b70")],
		[Vector2(15,-28.5),Vector3(3.3,3.9,3.0),Color("#53666c")],
		[Vector2(22.3,-46.5),Vector3(2.4,2.15,2.0),Color("#516b67")],
		[Vector2(34,-58.5),Vector3(3.1,3.6,2.65),Color("#586d70")],
		[Vector2(23.7,-71),Vector3(2.0,2.75,2.55),Color("#536776")],
		[Vector2(-33,-43.5),Vector3(2.4,4.2,4.8),Color("#696773")],
		[Vector2(-25.9,-44.1),Vector3(2.25,3.6,3.4),Color("#5c6776")],
	]:
		var raw: Vector2 = site[0]
		var size: Vector3 = site[1]
		var at := Land.ground(raw.x,raw.y)
		# Consume the same random stream for downstream scenery and keep each obstacle center.
		var ravine := raw.distance_to(Topography.FOX_LANE) < 6.0
		var obstacle_radius := minf(size.x,size.z)*0.60
		if ravine:
			size *= Vector3(0.69,0.58,0.74)
		var rebuilt := Land.in_art_sample(at)
		rock(scene,rng,at,size,site[2],not rebuilt)
		if rebuilt:
			var cliff := Art.place(scene,"escarpment",at-Vector3.UP*0.50,size*Vector3(1.08,0.79,0.98))
			cliff.rotation.y = 0.51 if at.x > 0.0 else -0.66
			var shoulder_at := Land.ground(at.x+signf(at.x)*size.x*0.37,at.z+size.z*0.29)
			var shoulder := Art.place(scene,"slate",shoulder_at-Vector3.UP*0.42,size*Vector3(0.56,0.46,0.50))
			shoulder.rotation.y = cliff.rotation.y+0.71
			world.register_camera_volume(Transform3D(Basis.from_scale(size*Vector3(0.93,0.59,0.87)),at+Vector3.UP*size.y*0.25))
		else:
			world.register_camera_volume(Transform3D(Basis.from_scale(size*Vector3(1.03,0.88,1.04)),at+Vector3.UP*size.y*0.41))
		world.register_obstacle(at,obstacle_radius)
	sacred_tree(scene,Land.ground(13.8,-40.8),rng)
	sacred_tree(scene,Land.ground(-31.3,-48.3),rng)
	waystones(scene,rng)
	lichen(scene,rng)
	wind_grass(scene,rng)
	for i in range(8):
		var at := Land.ground(30.5+sin(i*0.85)*2.0,-60-i*2.13)
		var post := Form.pivot(scene,at)
		Form.beam(post,Vector3.ZERO,Vector3(0,1.65,0),0.065,0.035,Color("#775848"),5)
		var flag := Form.pivot(post,Vector3.UP*1.55)
		Form.arc(flag,[Vector3.ZERO,Vector3(-0.65,0.11,0.08),Vector3(-1.18,0.04,0.22),Vector3(-1.35,-0.09,0.30)],0.14,JADE.darkened(0.08))
		cloth.append(flag)
	float_lights(scene)

func rock(parent: Node3D, rng: RandomNumberGenerator, at: Vector3, size: Vector3, tint: Color, render := true) -> void:
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 8
	var rings: Array[PackedVector3Array] = []
	var hues: Array[Color] = []
	var a := rng.randf()*TAU
	var angles := PackedFloat32Array()
	for i in range(count):
		angles.append(TAU*i/count+a+rng.randf_range(-0.16,0.16))
	for i in range(6):
		var ring := PackedVector3Array()
		var factor: float = [1.04,0.95,0.79,0.84,0.65,0.36][i]
		var height: float = [-0.21,0.10,0.31,0.48,0.76,1.0][i]
		var band := tint.lerp(Color("#334758"),0.46).lightened(0.085 if i == 3 else i*0.012)
		hues.append(band.lerp(Color("#758059"),0.68) if i == 5 else band)
		for j in range(count):
			var f := factor*rng.randf_range(0.82,1.12)
			var point := Vector3(cos(angles[j])*f,height+sin(angles[j]-a)*0.10,sin(angles[j])*f)
			var local := (point+Vector3(i*0.038,0,i*-0.021))*size
			if i == 0 and render:
				local.y = minf(local.y,Land.elevation(at.x+local.x,at.z+local.z)-at.y-0.85)
				if Vector2(at.x,at.z).distance_to(Topography.FOX_LANE) < 6.0:
					local.y = minf(local.y,-4.6)
			ring.append(local)
		rings.append(ring)
	if not render:
		return
	for row in range(rings.size()-1):
		for i in range(count):
			var j := (i+1)%count
			shell.set_color(hues[row])
			for v in [rings[row][i],rings[row+1][j],rings[row][j],rings[row][i],rings[row+1][i],rings[row+1][j]]:
				shell.add_vertex(v)
	for j in range(1,count-1):
		for v in [rings[5][0],rings[5][j],rings[5][j+1]]:
			shell.set_color(hues[5])
			shell.add_vertex(v)
	shell.generate_normals()
	var cliff := Form.shape(parent,shell.commit(),at,Vector3.ONE,Color.WHITE)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = rock_grain()
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(0.31,0.26,0.31)
	material.roughness = 0.96
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	cliff.material_override = material

func rock_grain() -> ImageTexture:
	if stone_grain != null:
		return stone_grain
	var image := Image.create_empty(128,128,true,Image.FORMAT_RGB8)
	var grain := FastNoiseLite.new()
	grain.seed = 371
	grain.frequency = 0.065
	for y in range(128):
		for x in range(128):
			var g := grain.get_noise_2d(x*1.4,y*0.86)
			var edge := 0.5+0.5*sin(TAU*y/16.0+g*1.4+sin(TAU*x/128.0)*1.2)
			var clast := maxf(0.0,grain.get_noise_2d(x*3.8,y*3.2))*0.09
			var shade := clampf(0.89+0.12*g-0.14*pow(edge,15.0)+clast,0.59,1.0)
			image.set_pixel(x,y,Color(shade,shade,shade*0.985))
	image.generate_mipmaps()
	stone_grain = ImageTexture.create_from_image(image)
	return stone_grain

func tarn(scene: Node3D) -> void:
	var water := PlaneMesh.new()
	water.size = Vector2(22,17)
	var tile := Form.shape(scene,water,Vector3(Topography.TARN.x,Topography.WATERLINE,Topography.TARN.y),Vector3.ONE,Color.WHITE)
	tarn_material = ShaderMaterial.new()
	tarn_material.shader = preload("res://valley_tarn.gdshader")
	tile.material_override = tarn_material
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_rain(raining: bool) -> void:
	tarn_material.set_shader_parameter("rain",raining)

func sacred_tree(parent: Node3D, at: Vector3, rng: RandomNumberGenerator) -> void:
	var root := Form.pivot(parent,at)
	var bark := Color("#34323a")
	var limbs: Array[Vector3] = [Vector3(-0.36,1.7,0.04),Vector3(-0.65,3.3,-0.32),Vector3(0.9,4.7,-0.72)]
	var from := Vector3.ZERO
	for i in range(limbs.size()):
		var end := limbs[i]
		Form.beam(root,from,end,0.55-i*0.12,0.46-i*0.14,bark,8)
		from = end
	for i in range(7):
		var branch := limbs[1+i%2]
		var a := TAU*i/7.0
		var span := Vector3(cos(a)*2.85,0.4+sin(a*1.7),sin(a)*2.55)
		var tip := branch+span
		Form.arc(root,[branch,branch+span*0.52+Vector3.UP*0.47,tip,tip+Vector3.UP*0.48],0.17,bark)
		for j in range(5):
			var point := tip+Vector3(rng.randf_range(-0.76,0.76),rng.randf_range(-0.27,0.64),rng.randf_range(-0.76,0.76))
			var leaf := Form.oval(root,point,Vector3(rng.randf_range(0.52,0.97),0.19,rng.randf_range(0.40,0.72)),Color("#688d76").lerp(JADE,j/7.0))
			leaf.rotation.z = rng.randf_range(-0.46,0.46)
			if j < 2:
				var flower := Form.oval(root,point+Vector3.UP*0.25,Vector3(0.13,0.18,0.13),JADE)
				var lit := Form.material(JADE).duplicate() as StandardMaterial3D
				lit.emission_enabled = true
				lit.emission = JADE
				lit.emission_energy_multiplier = 1.2
				flower.material_override = lit
	var light := OmniLight3D.new()
	light.position = Vector3(0,3.4,0)
	light.light_color = JADE
	light.light_energy = 1.2
	light.omni_range = 8.0
	root.add_child(light)

func waystones(parent: Node3D, rng: RandomNumberGenerator) -> void:
	for i in range(7):
		var at := Land.ground(6.2+i*0.73,-39.2-i*0.65)
		var angle := rng.randf_range(-0.25,0.25)
		var stone := Form.oval(parent,at+Vector3.UP*0.09,Vector3(0.66,0.16,0.42),Color("#88949b"))
		stone.rotation.y = angle
	for i in range(3):
		var at := Land.ground(-30.0+i*0.84,-46.3)
		var node := Form.pivot(parent,at)
		node.rotation.z = [-0.19,0.09,0.31][i]
		Form.beam(node,Vector3.ZERO,Vector3.UP*(1.4+i*0.27),0.36,0.24,Color("#5d5d70"),5)
		var face := Vector3(0,0.79,0.26)
		Form.arc(node,[face+Vector3(-0.13,0.10,0),face+Vector3(0.08,0.27,0),face,face+Vector3(-0.1,-0.13,0)],0.023,Color("#a2ccba"))

func lichen(scene: Node3D, rng: RandomNumberGenerator) -> void:
	var batch := MultiMesh.new()
	var leaf := SphereMesh.new()
	leaf.radial_segments = 5
	leaf.rings = 3
	batch.mesh = leaf
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.instance_count = 280
	for i in range(batch.instance_count):
		var a := rng.randf()*TAU
		var radius := rng.randf_range(0.9,1.24)
		var at := Land.ground(Topography.TARN.x+cos(a)*radius*8.3,Topography.TARN.y+sin(a)*radius*6.0)
		var size := Vector3(0.075,rng.randf_range(0.55,1.32),0.10)
		var basis := Basis.from_scale(size).rotated(Vector3.FORWARD,rng.randf_range(-0.19,0.24))
		batch.set_instance_transform(i,Transform3D(basis,at+Vector3.UP*size.y*0.45))
		batch.set_instance_color(i,Color("#557d66").lerp(JADE,rng.randf()*0.45))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = batch
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(mi)

func wind_grass(scene: Node3D, rng: RandomNumberGenerator) -> void:
	var blades := SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(285):
		var side := -1.0 if i%2 == 0 else 1.0
		var at := Land.ground(27.8+side*rng.randf_range(2.1,5.4),rng.randf_range(-75.8,-60.4))
		var height := rng.randf_range(0.22,0.83)
		var width := rng.randf_range(0.023,0.059)
		for leaf in range(3):
			var origin := at+Vector3(rng.randf_range(-0.18,0.18),0,rng.randf_range(-0.18,0.18))
			var turn := rng.randf()*TAU
			Land.grass_blade(blades,origin,turn,height,width,Color("#799d7d") if leaf == 2 else Color("#a6a67c"))
	blades.generate_normals()
	var strip := Form.shape(scene,blades.commit(),Vector3.ZERO,Vector3.ONE,Color.WHITE)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://valley_grass.gdshader")
	strip.material_override = mat
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func float_lights(scene: Node3D) -> void:
	pollen = MultiMeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.062
	mesh.height = 0.124
	mesh.radial_segments = 5
	mesh.rings = 3
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = JADE
	pollen.material_override = material
	pollen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var batch := MultiMesh.new()
	batch.mesh = mesh
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.instance_count = 48
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color.WHITE
	for i in batch.instance_count:
		batch.set_instance_color(i,JADE.lerp(AMBER,0.5+0.5*sin(i*1.75)))
	pollen.multimesh = batch
	scene.add_child(pollen)

func update(at: Vector3, time: float) -> void:
	for i in range(cloth.size()):
		cloth[i].rotation.z = 0.21*sin(time*3.1+i*0.49)+0.12*sin(time*4.6)
	var active := at.z < -32.0 and at.z > -55.0 and at.x > -3 and at.x < 25
	pollen.visible = active
	if not active:
		return
	for i in range(pollen.multimesh.instance_count):
		var phase := i*2.39996
		var spread := float(i%9)/8.0
		var center := Vector3(13.7,2.1,-40.8)
		var offset := Vector3(cos(phase+time*0.18)*(1.0+spread*5.2),sin(time*0.90+phase)*0.75+spread*2.8,sin(phase+time*0.21)*(1.0+spread*4.8))
		var size := 0.51+0.38*sin(time*(1.18+0.48*spread)+phase)
		pollen.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*size),center+offset))
