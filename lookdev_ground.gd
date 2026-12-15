extends RefCounted
## Read-only placement queries; no collision, gameplay state or shared RNG consumption.
const Nature := preload("res://qingqiu_nature.gd")
const VERGE_BUDGET := 700 # 1.4 × the R6 batch, including 350 plants.
const ROUTE := [Vector2(0,18),Vector2(-3,4),Vector2(-6,-18),Vector2(-2,-34),Vector2(13,-45),Vector2(29,-54),Vector2(10,-68),Vector2(6,-81)]
const RED := [Vector2(-6,-18),Vector2(-20,-27),Vector2(-19.8,-35.5),Vector2(-8,-42),Vector2(13,-45)]
const WIND := [Vector2(29,-54),Vector2(28,-76),Vector2(6,-81)]

static func apply(root: Node3D, mat: ShaderMaterial, journey: bool, x_at: Callable, ground_at: Callable, clear_site: Callable) -> void:
	var source := FastNoiseLite.new()
	source.seed = 421
	source.frequency = 0.085
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.as_normal_map = true
	texture.bump_strength = 3.5
	texture.noise = source
	mat.set_shader_parameter("micro_normal", texture)
	_scatter.call_deferred(root, journey, x_at, ground_at, clear_site)

static func _scatter(root: Node3D, journey: bool, x_at: Callable, ground_at: Callable, clear_site: Callable) -> void:
	if not is_instance_valid(root) or root.is_queued_for_deletion():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 774928
	var placements: Array[Vector3] = []
	# Compute this only once; scanning the full scene per stone causes a title hitch.
	var rocks := root.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and n.get_meta(&"field_source","") == "rock")
	for i in 3000:
		if placements.size() >= VERGE_BUDGET:
			break
		var z := rng.randf_range(-226.0 if journey else -106.0, 19.0)
		var p := Vector2(float(x_at.call(z)),z)
		var tangent := Vector2(float(x_at.call(z+1.0))-p.x,1.0).normalized()
		var width := 3.15
		if journey and i % 10 < 6:
			var route: Array = RED if i % 10 == 0 else (WIND if i % 10 == 1 else ROUTE)
			var segment := rng.randi_range(0,route.size()-2)
			var a: Vector2 = route[segment]
			var b: Vector2 = route[segment+1]
			p = a.lerp(b,rng.randf())
			tangent = (b-a).normalized()
			width = 1.05 if route == RED and segment == 1 else (2.6 if route == RED or route == WIND else 3.25)
		p += tangent.orthogonal() * (width + rng.randf_range(-0.12,0.82)) * (-1.0 if i % 2 == 0 else 1.0)
		# Preserve the original 500 anchors, then continue along the banks.
		if (placements.size() >= 450 and placements.size() < 500) or placements.size() >= 680:
			if not rocks.is_empty():
				var rock: MeshInstance3D = rocks[i % rocks.size()]
				var angle := rng.randf_range(0.0,TAU)
				p = Vector2(rock.position.x,rock.position.z) + Vector2.from_angle(angle)*maxf(0.42,rock.scale.x*0.65)
		if not bool(clear_site.call(p.x,p.y,0.7)):
			continue
		var at: Vector3 = ground_at.call(p.x,p.y)
		if at.y < -0.20 or absf(at.x) > 54.0:
			continue
		placements.append(at)
	var holder := Node3D.new()
	holder.name = "LookDevVerge"
	root.add_child(holder)
	var clover: Array[Vector3] = []
	var pebbles: Array[Vector3] = []
	var shrubs: Array[Vector3] = []
	for i in placements.size():
		if i % 2 == 1:
			pebbles.append(placements[i])
		elif i % 14 == 0:
			shrubs.append(placements[i])
		else:
			clover.append(placements[i])
	_batch(holder,"VergeClover",_grass_mesh(),clover,ground_at,rng,Color("#4D6436"),Color("#83844B"))
	_batch(holder,"VergePebbles",Nature.pebble(),pebbles,ground_at,rng,Color("#575B52"),Color("#9E947E"))
	_batch(holder,"VergeShrubs",_grass_mesh(true),shrubs,ground_at,rng,Color("#3D603B"),Color("#92944B"))

static func _batch(holder: Node3D, label: String, mesh: ArrayMesh, points: Array[Vector3], ground_at: Callable, rng: RandomNumberGenerator, dark: Color, light: Color) -> void:
	var stone := label == "VergePebbles"
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = points.size()
	for i in points.size():
		var p := points[i]
		var size := rng.randf_range(0.66,1.45)
		var right: Vector3 = ground_at.call(p.x+0.16,p.z)
		var back: Vector3 = ground_at.call(p.x,p.z+0.16)
		var normal := (back-p).cross(right-p).normalized()
		var frame := Basis(Quaternion(Vector3.UP,normal)) * Basis(Vector3.UP,rng.randf_range(0.0,TAU))
		var tint := dark.lerp(light,rng.randf())
		if stone:
			frame = frame * Basis.from_scale(Vector3(0.16,0.065,0.16))
			tint = tint.lerp(Color("#67744C"),rng.randf_range(0.0,0.50))
		batch.set_instance_transform(i,Transform3D(frame.scaled(Vector3.ONE*size),p+normal*(0.012 if stone else -0.012)))
		batch.set_instance_color(i,tint)
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = batch
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if stone:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.91
		instance.material_override = mat
	holder.add_child(instance)

static func _grass_mesh(shrub := false) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in (15 if shrub else 3):
		var angle := blade*2.39996 if shrub else TAU*float(blade)/3.0
		var out := Vector3.FORWARD.rotated(Vector3.UP,angle)
		var side := out.cross(Vector3.UP)
		var rank := float(blade%5)/4.0
		var reach := lerpf(0.34,0.11,rank) if shrub else 0.24
		var height := lerpf(0.23,0.49,rank) if shrub else 0.17
		var width := 0.076 if shrub else 0.056
		var heel := out*0.025
		var mid := out*(reach*0.56) + Vector3.UP*(height*0.62)
		var tip := out*reach + Vector3.UP*height
		var vein := mid + Vector3.UP*0.025
		var left := mid+side*width
		var right := mid-side*width
		for p in [heel,left,vein,heel,vein,right,vein,left,tip,vein,tip,right]:
			mesh.add_vertex(p)
	mesh.generate_normals()
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_disabled;
varying float leaf_lift;
void vertex(){
	vec3 root = MODEL_MATRIX[3].xyz;
	leaf_lift = smoothstep(0.01,0.24,VERTEX.y);
	VERTEX.x += sin(TIME*1.72 + root.x*0.53 + root.z*0.91)*VERTEX.y*0.16;
}
void fragment(){
	ALBEDO = COLOR.rgb * mix(vec3(0.65,0.72,0.61),vec3(1.20,1.14,0.97),leaf_lift);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = 0.89;
	SPECULAR = 0.18;
}"""
	material.shader = shader
	mesh.set_material(material)
	return mesh.commit()
