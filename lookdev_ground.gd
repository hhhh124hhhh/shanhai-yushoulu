extends RefCounted
## Read-only placement queries; no collision, gameplay state or shared RNG consumption.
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
	for i in 1600:
		if placements.size() >= 500:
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
		if placements.size() >= 450:
			var rocks := root.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and n.has_meta(&"field_source") and n.get_meta(&"field_source") == "rock")
			if not rocks.is_empty():
				var rock: MeshInstance3D = rocks[i % rocks.size()]
				var angle := rng.randf_range(0.0,TAU)
				p = Vector2(rock.position.x,rock.position.z) + Vector2.from_angle(angle)*maxf(0.42,rock.scale.x*0.65)
		if not bool(clear_site.call(p.x,p.y,0.7)):
			continue
		var at: Vector3 = ground_at.call(p.x,p.y)
		if at.y < -0.20 or absf(at.x) > 54.0:
			continue
		placements.append(at + Vector3.UP*0.015)
	var holder := Node3D.new()
	holder.name = "LookDevVerge"
	root.add_child(holder)
	var grass := _grass_mesh()
	var stone := SphereMesh.new()
	stone.radial_segments = 5
	stone.rings = 2
	stone.radius = 0.16
	stone.height = 0.13
	var stone_mat := StandardMaterial3D.new()
	stone_mat.vertex_color_use_as_albedo = true
	stone_mat.roughness = 0.91
	stone.material = stone_mat
	for kind in 2:
		var count := (placements.size()+1-kind) >> 1
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = grass if kind == 0 else stone
		batch.instance_count = count
		for i in count:
			var p := placements[i*2+kind]
			var size := rng.randf_range(0.66,1.45)
			batch.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf_range(0.0,TAU)).scaled(Vector3.ONE*size),p))
			var color := Color("#4d6436").lerp(Color("#83844b"),rng.randf()) if kind == 0 else Color("#5c5d53").lerp(Color("#a39881"),rng.randf())
			batch.set_instance_color(i,color)
		var instance := MultiMeshInstance3D.new()
		instance.name = "VergeClover" if kind == 0 else "VergePebbles"
		instance.multimesh = batch
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(instance)

static func _grass_mesh() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in 3:
		var out := Vector3.FORWARD.rotated(Vector3.UP,TAU * float(blade)/3.0)
		var side := out.cross(Vector3.UP)
		var heel := out*0.025
		var mid := out*0.12 + Vector3.UP*0.105
		var tip := out*0.24 + Vector3.UP*0.17
		for p in [heel,mid+side*0.056,tip,heel,tip,mid-side*0.056]:
			mesh.add_vertex(p)
	mesh.generate_normals()
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_disabled;
void vertex(){
	vec3 root = MODEL_MATRIX[3].xyz;
	VERTEX.x += sin(TIME*1.72 + root.x*0.53 + root.z*0.91)*VERTEX.y*0.16;
}
void fragment(){
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.89;
	SPECULAR = 0.18;
}"""
	material.shader = shader
	mesh.set_material(material)
	return mesh.commit()
