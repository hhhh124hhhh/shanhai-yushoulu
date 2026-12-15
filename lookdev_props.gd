extends RefCounted
## Art-only overlays for the first station and valley stone.

static var stones: Dictionary
static var grain: ImageTexture
const ROCK := preload("res://lookdev_rock_moss.gdshader")

static func stone(tint: Color = Color.WHITE) -> ShaderMaterial:
	if stones.has(tint):
		return stones[tint]
	if grain == null:
		var texture := Image.create_empty(128,128,false,Image.FORMAT_RGB8)
		var noise := FastNoiseLite.new()
		noise.seed = 3119
		noise.frequency = 0.052
		for y in 128:
			for x in 128:
				var wide := 0.5 + noise.get_noise_2d(x,y)
				var fine := 0.5 + noise.get_noise_2d(x*4.3,y*3.7)
				var seam := pow(0.5 + 0.5*sin(float(y)*TAU/16.0 + wide*2.2),12.0)
				texture.set_pixel(x,y,Color(clampf(0.79+fine*0.29-seam*0.18,0,1),clampf(wide,0,1),clampf(fine,0,1)))
		texture.generate_mipmaps()
		grain = ImageTexture.create_from_image(texture)
	var material := ShaderMaterial.new()
	material.shader = ROCK
	material.set_shader_parameter("stone_color",tint)
	material.set_shader_parameter("grain",grain)
	stones[tint] = material
	return material

static func seal(orb: Node3D, core: MeshInstance3D) -> void:
	var body := StandardMaterial3D.new()
	body.albedo_color = Color("#3a9d86")
	body.roughness = 0.73
	body.rim_enabled = true
	body.rim = 0.42
	body.rim_tint = 0.7
	body.emission_enabled = true
	body.emission = Color("#318e76")
	body.emission_energy_multiplier = 0.21
	core.material_override = body

	var shell := MeshInstance3D.new()
	shell.name = "SpiritFresnel"
	shell.mesh = core.mesh
	shell.scale = core.scale * 1.053
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.material_override = _shader("""shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_add;
void fragment() {
	float edge = pow(1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0),3.1);
	ALBEDO = vec3(0.30,0.96,0.75);
	ALPHA = edge * (0.41 + 0.045*sin(TIME*1.75));
}
""")
	orb.add_child(shell)

	var tilted := Node3D.new()
	tilted.name = "TiltedSeal"
	tilted.rotation_degrees = Vector3(28,13,-29)
	orb.add_child(tilted)
	var imprint := SurfaceTool.new()
	imprint.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 72:
		var a := TAU * float(i)/72.0
		var b := TAU * float(i+1)/72.0
		_arc_piece(imprint,a,b,0.579,0.59,0)
		if i%6 < 4:
			_arc_piece(imprint,a,b,0.534,0.542,0)
	for i in 12:
		var a := TAU*float(i)/12.0
		_arc_piece(imprint,a-0.014,a+0.014,0.49,0.532,-0.007)
		if i%3==0:
			_arc_piece(imprint,a-0.038,a+0.038,0.614,0.64,0)
	var ring := MeshInstance3D.new()
	ring.mesh = imprint.commit()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.material_override = _shader("""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
void vertex(){
	float a = TIME * 0.34;
	VERTEX.xz = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a))) * VERTEX.xz;
}
void fragment(){ ALBEDO = vec3(0.98,0.71,0.33); ALPHA = 0.74; }
""")
	tilted.add_child(ring)

	var particles := MultiMesh.new()
	particles.transform_format = MultiMesh.TRANSFORM_3D
	particles.use_custom_data = true
	var mote := SphereMesh.new()
	mote.radius = 0.022
	mote.height = 0.044
	mote.radial_segments = 4
	mote.rings = 2
	particles.mesh = mote
	particles.instance_count = 16
	for i in 16:
		var a := float(i)*2.39996
		var radius := 0.13+0.25*float((i*7)%16)/15.0
		particles.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(cos(a)*radius,-0.80,sin(a)*radius)))
		particles.set_instance_custom_data(i,Color(float(i)/16.0,float((i*3)%16)/15.0,0,0))
	var spirits := MultiMeshInstance3D.new()
	spirits.name = "RisingSpirits"
	spirits.multimesh = particles
	spirits.custom_aabb = AABB(Vector3(-0.7,-0.9,-0.7),Vector3(1.4,1.8,1.4))
	spirits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spirits.material_override = _shader("""shader_type spatial;
render_mode unshaded, depth_draw_never, blend_add;
varying float fade;
void vertex(){
	float t = fract(INSTANCE_CUSTOM.r + TIME*(0.33+INSTANCE_CUSTOM.g*0.14));
	VERTEX.y += t*1.31;
	VERTEX.x += sin(t*6.283+INSTANCE_CUSTOM.r*19.0)*0.08;
	fade = smoothstep(0.0,0.21,t)*(1.0-smoothstep(0.65,1.0,t));
}
void fragment(){ ALBEDO = vec3(0.37,0.86,0.68); ALPHA = 0.38*fade; }
""")
	orb.add_child(spirits)

static func _shader(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var m := ShaderMaterial.new()
	m.shader = shader
	return m

static func _arc_piece(mesh: SurfaceTool, a: float, b: float, inner: float, outer: float, y: float) -> void:
	var u := Vector3(cos(a),0,sin(a))
	var v := Vector3(cos(b),0,sin(b))
	for p in [u*inner,u*outer,v*outer,u*inner,v*outer,v*inner]:
		mesh.add_vertex(p+Vector3.UP*y)
