extends Node3D

const L = preload("res://landscape.gd")
const AMBER := Color("#ffab51")
const WIND := Color("#a0f2d6")
const STONE := Color("#d0a0ef")
const WARNING := Color("#ef7358")
const STAFF := Color("#fff2c9")

var live: Array[Dictionary] = []
var particle_live: Array[Dictionary] = []
var marks: Dictionary = {}
var spark_texture: ImageTexture
var spark_quad: QuadMesh
var flash_sphere: SphereMesh
var ramps: Dictionary = {}
var trail_nodes: Array[Dictionary] = []
var trail_free: Array[int] = []

func _ready() -> void:
	ensure_spark_texture()
	ensure_shared_assets()
	if DisplayServer.get_name() != "headless" and "--no-vfx-warmup" not in OS.get_cmdline_user_args():
		warmup.call_deferred()

func ensure_shared_assets() -> void:
	if spark_quad == null:
		var quad := QuadMesh.new()
		quad.size = Vector2(1.0,1.0)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.vertex_color_use_as_albedo = true
		material.albedo_texture = ensure_spark_texture()
		quad.material = material
		spark_quad = quad
	if flash_sphere == null:
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 10
		sphere.rings = 6
		flash_sphere = sphere

func ramp_for(color: Color) -> Gradient:
	var key := color.to_html(false)
	if ramps.has(key):
		return ramps[key]
	var ramp := Gradient.new()
	ramp.set_color(0,Color(1.0,0.98,0.92,1.0))
	ramp.add_point(0.25,Color(color,0.95))
	ramp.set_color(ramp.get_point_count()-1,Color(color,0.0))
	ramps[key] = ramp
	return ramp

# Attack VFX build their shader variants lazily, so the first swing of a run pays
# the compile in the middle of the hit. Draw one sample of every effect material
# in an off-screen viewport while the world is still settling instead.
func warmup() -> void:
	if DisplayServer.get_name() == "headless":
		return
	ensure_shared_assets()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(32,32)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var camera := Camera3D.new()
	camera.position = Vector3(0,0,1.4)
	camera.current = true
	viewport.add_child(camera)
	var holder := Node3D.new()
	viewport.add_child(holder)
	var samples: Array[StandardMaterial3D] = [
		pigment(Color("#fff2c9")),
		pigment(Color("#fff2c9"),true),
		pigment(AMBER),
		pigment(WARNING),
	]
	var mark_sample := pigment(AMBER)
	mark_sample.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	samples.append(mark_sample)
	var offset := -0.32
	for sample in samples:
		var quad := QuadMesh.new()
		quad.size = Vector2(0.12,0.12)
		var instance := MeshInstance3D.new()
		instance.mesh = quad
		instance.material_override = sample
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.position = Vector3(offset,0,0)
		offset += 0.16
		holder.add_child(instance)
	var particles := CPUParticles3D.new()
	particles.amount = 8
	particles.lifetime = 0.3
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.mesh = spark_quad
	particles.position = Vector3(0,-0.05,0)
	holder.add_child(particles)
	get_tree().root.add_child(viewport)
	await get_tree().process_frame
	particles.emitting = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	viewport.queue_free()

func advance(delta: float) -> void:
	for index in range(particle_live.size()-1,-1,-1):
		var entry := particle_live[index]
		entry.age += delta
		if entry.age >= entry.life:
			if is_instance_valid(entry.node):
				entry.node.queue_free()
			particle_live.remove_at(index)
	for index in range(live.size()-1,-1,-1):
		var entry := live[index]
		entry.age += delta
		var f: float = clampf(entry.age/entry.life,0.0,1.0)
		if f >= 1.0 or (entry.stamp != null and not is_instance_valid(entry.stamp.get_ref())):
			if bool(entry.get("pooled",false)):
				var pooled: MeshInstance3D = entry.node
				pooled.visible = false
				trail_free.append(int(entry.pool_index))
			else:
				entry.node.queue_free()
			live.remove_at(index)
			continue
		if entry.warning:
			entry.material.albedo_color.a = 0.40+0.35*f
		else:
			entry.material.albedo_color.a = float(entry.opacity)*pow(1.0-f,0.85)
			entry.node.position += entry.velocity*delta
			entry.velocity.y -= entry.gravity*delta
			entry.node.rotation += entry.spin*delta
			var s_from: float = entry.get("scale_from",1.0)
			var s_to: float = entry.get("scale_to",1.0)
			if s_from != s_to:
				var s := lerpf(s_from,s_to,1.0-pow(1.0-f,2.2))
				entry.node.scale = Vector3.ONE*s

func update_mark(beast: Node3D, remaining: float) -> void:
	var key := beast.get_instance_id()
	if remaining <= 0.0:
		if marks.has(key):
			marks[key].queue_free()
			marks.erase(key)
		return
	if marks.has(key):
		return
	var at := Vector3(0,2.40,0)
	var shape := geometry([
		Vector3(-0.16,0,0),Vector3(0,-0.21,0),Vector3(0.16,0,0),
		Vector3(-0.16,0,0),Vector3(0.16,0,0),Vector3(0,0.24,0),
	])
	var material := pigment(AMBER)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	shape.position = at
	shape.material_override = material
	beast.add_child(shape)
	marks[key] = shape

func cancel_tell(source: Node3D) -> void:
	for entry in live:
		if entry.warning and entry.stamp != null and entry.stamp.get_ref() == source:
			entry.age = entry.life

func pigment(color: Color, additive := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.albedo_color = Color(color.r*1.55,color.g*1.55,color.b*1.55,color.a)
	else:
		material.albedo_color = color
	return material

func geometry(vertices: Array[Vector3]) -> MeshInstance3D:
	var surfaces := SurfaceTool.new()
	surfaces.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in vertices:
		surfaces.add_vertex(vertex)
	var instance := MeshInstance3D.new()
	instance.mesh = surfaces.commit()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance

func ribbon(left: Array[Vector3], right: Array[Vector3], color: Color, life: float, warning := false, source: Node3D = null, additive := false) -> void:
	var vertices: Array[Vector3] = []
	for i in range(left.size()-1):
		vertices.append_array([left[i],right[i],left[i+1],right[i],right[i+1],left[i+1]])
	stamp(geometry(vertices),color,life,warning,source,Vector3.ZERO,Vector3.ZERO,0.0,1.0,1.0,additive)

func stamp(node: MeshInstance3D, color: Color, life: float, warning := false, source: Node3D = null, velocity := Vector3.ZERO, spin := Vector3.ZERO, gravity := 0.0, scale_from := 1.0, scale_to := 1.0, additive := false) -> void:
	var material := pigment(color,additive)
	node.material_override = material
	if scale_from != 1.0:
		node.scale = Vector3.ONE*scale_from
	add_child(node)
	live.append({
		"node":node, "age":0.0, "life":life, "material":material, "opacity":color.a,
		"warning":warning, "stamp":weakref(source) if source != null else null,
		"velocity":velocity, "spin":spin, "gravity":gravity,
		"scale_from":scale_from, "scale_to":scale_to,
	})

func line(from: Vector3, to: Vector3, width: float, color: Color, life: float, warning := false, source: Node3D = null) -> void:
	var axis := (to-from).slide(Vector3.UP).normalized()
	var side := axis.cross(Vector3.UP)*width*0.5
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for i in range(13):
		var point := from.lerp(to,float(i)/12)
		left.append(L.grounded(point-side)+Vector3.UP*0.055)
		right.append(L.grounded(point+side)+Vector3.UP*0.055)
	ribbon(left,right,color,life,warning,source)

func tell(kind: int, from: Vector3, to: Vector3, width: float, life: float, source: Node3D) -> void:
	if kind == 2:
		ground_rim(to,width,Color("#e8755e"),life,true,source)
		return
	var side := (to-from).slide(Vector3.UP).normalized().cross(Vector3.UP)*width
	line(from+side,to+side,0.09,WARNING,life,true,source)
	line(from-side,to-side,0.09,WARNING,life,true,source)
	if kind == 0:
		line(to-side,to+side,0.095,WARNING,life,true,source)

func ground_rim(at: Vector3, radius: float, color: Color, life: float, warning := false, source: Node3D = null) -> void:
	var inside: Array[Vector3] = []
	var outside: Array[Vector3] = []
	for i in range(37):
		var angle := TAU*float(i)/36
		var ray := Vector3(cos(angle),0,sin(angle))
		inside.append(L.grounded(at+ray*(radius-0.095))+Vector3.UP*0.055)
		outside.append(L.grounded(at+ray*radius)+Vector3.UP*0.055)
	ribbon(inside,outside,color,life,warning,source)

func acquire_trail() -> Dictionary:
	var index := -1
	if not trail_free.is_empty():
		index = trail_free.pop_back()
	else:
		index = trail_nodes.size()
		var mesh := ArrayMesh.new()
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		add_child(node)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		node.material_override = material
		trail_nodes.append({"index":index,"node":node,"mesh":mesh,"material":material})
	return trail_nodes[index]

func weapon_trail(last_base: Vector3, last_tip: Vector3, base: Vector3, tip: Vector3) -> void:
	if tip.distance_squared_to(last_tip) < 0.005:
		return
	var near := last_base.lerp(last_tip,0.42)
	var current := base.lerp(tip,0.38)
	var entry := acquire_trail()
	var mesh: ArrayMesh = entry["mesh"]
	var surfaces := SurfaceTool.new()
	surfaces.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in [near,last_tip,current,last_tip,tip,current]:
		surfaces.add_vertex(vertex)
	mesh.clear_surfaces()
	surfaces.commit(mesh)
	var material: StandardMaterial3D = entry["material"]
	material.albedo_color = Color(1.0,0.88,0.56,0.92)
	var node: MeshInstance3D = entry["node"]
	node.visible = true
	live.append({
		"node":node, "age":0.0, "life":0.24, "material":material, "opacity":0.92,
		"warning":false, "stamp":null, "velocity":Vector3.ZERO, "spin":Vector3.ZERO,
		"gravity":0.0, "scale_from":1.0, "scale_to":1.0, "pooled":true,
		"pool_index":int(entry["index"]),
	})

func weapon_hit(at: Vector3, facing: Vector3, marked: bool) -> void:
	var side := facing.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	for i in range(8 if marked else 5):
		var direction := (side*(float(i)*0.40-0.80)+Vector3.UP*(0.28+0.19*i)+facing*0.55).normalized()
		var end := at+direction*(0.88+0.16*i)
		var vertices: Array[Vector3] = [at-side*0.065,at+side*0.065,end]
		stamp(geometry(vertices),AMBER if marked else STAFF,0.25,false,null,direction*2.8,Vector3.ZERO,0.0,1.0,1.0,true)
	hit_brush(at,side*0.82+Vector3.UP*0.52,Color("#fff6d4") if not marked else Color("#ffbe5c"),0.18,true)
	hit_brush(at,side*-0.76+Vector3.UP*0.48,Color("#ffe6a3") if not marked else Color("#ff7e38"),0.18,true)
	shock_ring(at,facing,0.22,1.15 if marked else 0.78,Color("#ffcf70") if marked else Color("#fff2c9"),0.24)
	flash_pop(at,Color("#fff8dc") if not marked else Color("#ffd27a"),0.95 if marked else 0.62,0.16)
	spark_burst(at,Color("#ffb85c") if marked else Color("#ffe9a6"),38 if marked else 24,6.4 if marked else 4.8,0.45,0.52,2.8,8.0)
	if marked:
		shock_ring(at,Vector3.UP,0.30,1.55,Color("#ff7b3b"),0.30)
		spark_burst(at,Color("#ff7b3b"),16,3.2,0.55,0.68,3.0,2.5)

func fox_rush(from: Vector3, to: Vector3) -> void:
	var direction := (to-from).slide(Vector3.UP).normalized()
	var side := direction.cross(Vector3.UP)
	for sign_value in [-1.0,1.0]:
		var edge: Array[Vector3] = []
		var inner: Array[Vector3] = []
		for i in range(13):
			var u := float(i)/12.0
			var point := L.grounded(from.lerp(to,u)+side*sign_value*(0.14+sin(PI*u)*0.82))
			point.y += 0.18+0.52*sin(PI*u)
			edge.append(point)
			inner.append(point+Vector3.UP*(0.045+0.28*sin(PI*u))+side*sign_value*(0.21*sin(PI*u)))
		ribbon(edge,inner,Color("#ff9b42",0.88),0.42)
	var mid := L.grounded(from.lerp(to,0.55))+Vector3.UP*0.55
	spark_burst(mid,Color("#ff9438"),24,4.2,0.50,0.48,2.6,5.5)
	spark_burst(L.grounded(to)+Vector3.UP*0.45,Color("#ffd875"),14,2.8,0.65,0.62,3.0,2.2)

func deer_wave(from: Vector3, to: Vector3, heal_at := Vector3.INF) -> void:
	var axis := (to-from).slide(Vector3.UP).normalized()
	var side := axis.cross(Vector3.UP)
	for offset in [-0.5,0.0,0.5]:
		var top: Array[Vector3] = []
		var bottom: Array[Vector3] = []
		for i in range(26):
			var u := float(i)/25.0
			var at := L.grounded(from.lerp(to,u)+side*(offset+0.24*sin(TAU*u)))
			at.y += 0.86+0.48*sin(PI*u)+offset*0.23
			top.append(at+Vector3.UP*(0.02+0.10*sin(PI*u)))
			bottom.append(at)
		ribbon(bottom,top,Color(WIND,0.70),0.47)
	if heal_at != Vector3.INF:
		for i in range(3):
			var at := heal_at+Vector3.UP*(0.35+0.44*i)
			var low: Array[Vector3] = []
			var high: Array[Vector3] = []
			for point in range(22):
				var angle := float(point)/21*TAU*0.76+i*2.0
				var direction := Vector3(cos(angle),0,sin(angle))
				low.append(at+direction*(0.55+i*0.13))
				high.append(at+direction*(0.67+i*0.13)+Vector3.UP*0.08)
			ribbon(low,high,Color(WIND,0.78),0.67)

func stone_slam(at: Vector3, width: float) -> void:
	for i in range(7):
		var a := TAU*(float(i)/7+0.023)
		var direction := Vector3(cos(a),0,sin(a))
		var side := direction.cross(Vector3.UP)
		var reach := width*(0.65+0.30*absf(sin(a*2.43)))
		var outer := at+direction*reach
		var fork := at+direction*(reach*0.49)+side*0.21
		line(at,fork,0.16,Color("#775475"),0.65)
		line(fork,outer,0.14,STONE,0.56)
		var origin := L.grounded(fork)+Vector3.UP*0.12
		var chunk := BoxMesh.new()
		chunk.size = Vector3(0.28,0.36+0.14*sin(a),0.34)
		var shard := MeshInstance3D.new()
		shard.mesh = chunk
		shard.position = origin
		stamp(shard,Color("#a385ba"),0.65,false,null,direction*2.4+Vector3.UP*(3.0+0.65*cos(a)),Vector3(4,3,2),8.5)
	var center := L.grounded(at)+Vector3.UP*0.25
	flash_pop(center,Color("#f3dcff"),0.95,0.13)
	ground_rim(at,width*0.92,Color("#d0a0ef",0.85),0.34)
	spark_burst(center,Color("#d0a0ef"),28,5.4,0.55,0.48,3.2,8.5)
	spark_burst(center,Color("#ffbe6b"),16,3.8,0.65,0.58,2.6,4.0)

func guardian_arc(center: Vector3, facing: Vector3, radius: float, color: Color, life: float, source: Node3D = null, lifted := false) -> void:
	var inner: Array[Vector3] = []
	var outer: Array[Vector3] = []
	for i in range(25):
		var fraction := float(i)/24.0
		var direction := facing.rotated(Vector3.UP,lerpf(-1.08,1.08,fraction))
		var point := center+direction*radius
		if lifted:
			var height := 0.45+sin(PI*fraction)*0.92
			inner.append(L.grounded(point-direction*0.48)+Vector3.UP*height)
			outer.append(L.grounded(point)+Vector3.UP*(height+0.28))
		else:
			inner.append(L.grounded(point-direction*0.15)+Vector3.UP*0.064)
			outer.append(L.grounded(point)+Vector3.UP*0.064)
	ribbon(inner,outer,color,life,source != null,source)

func guardian_tell(style: int, at: Vector3, to: Vector3, facing: Vector3, life: float, source: Node3D) -> void:
	match style:
		0:
			tell(0,at+facing*0.65,to+facing*2.25,0.93,life,source)
		1:
			guardian_arc(at,facing,3.85,WARNING,life,source)
			for side in [-1.0,1.0]:
				line(at,at+facing.rotated(Vector3.UP,1.08*side)*3.85,0.075,WARNING,life,true,source)
		2:
			tell(2,at,to,2.33,life,source)
			ground_rim(to,0.52,WARNING,life,true,source)

func guardian_impact(style: int, at: Vector3, to: Vector3, body: Vector3, facing: Vector3) -> void:
	match style:
		0:
			var side := facing.cross(Vector3.UP)*0.62
			for offset in [-1.0,0.0,1.0]:
				line(at+facing*0.72+side*offset,body+facing*2.25+side*offset,0.22,Color("#f7b493"),0.36)
			flash_pop(body+Vector3.UP*0.8,Color("#ffd8b8"),0.75,0.11)
			spark_burst(body+Vector3.UP*0.8,Color("#ff9d66"),22,4.6,0.45,0.45,2.5,7.0)
		1:
			guardian_arc(at,facing,3.8,Color("#f8bc99",0.88),0.32,null,true)
			guardian_arc(at,facing,3.35,Color("#f39a6e",0.88),0.24,null,true)
			spark_burst(at+facing*2.2+Vector3.UP*0.7,Color("#ffb677"),24,4.8,0.55,0.46,2.4,6.5)
		2:
			stone_slam(to,2.33)

func wind_guard(at: Vector3, caught: bool) -> void:
	var hue := Color("#c8ffea") if caught else Color("#78e4c3")
	ground_rim(at,1.36,hue,0.55 if caught else 0.85)
	for i in range(3):
		var facing := Vector3.FORWARD.rotated(Vector3.UP,TAU*float(i)/3.0)
		guardian_arc(at,facing,1.55 if caught else 0.95,hue,0.47,null,true)

# Effects originate at the contact sample, so a visible flash is evidence of a hit.
func contact_stamp(style: int, point: Vector3, heading: Vector3) -> void:
	var forward := heading.slide(Vector3.UP).normalized()
	if forward.length_squared() < 0.001:
		forward = Vector3.FORWARD
	var side := forward.cross(Vector3.UP)
	match style:
		0, 4:
			var reach := 0.58 if style == 0 else 0.35
			var hue := Color("#fff2cc") if style == 0 else Color("#b4ccdd")
			hit_brush(point,side*reach+Vector3.UP*0.34,hue,0.15)
			flash_pop(point,hue,0.34,0.09)
			spark_burst(point,hue,12,3.4,0.28,0.35,1.8,6.5)
		1:
			hit_brush(point,side*0.58-Vector3.UP*1.17,Color("#fff1ba"),0.24)
			hit_brush(point+forward*0.26+Vector3.UP*0.15,side*0.72-Vector3.UP*1.36,Color("#d95e2d"),0.29)
			flash_pop(point,Color("#ffe6a8"),0.52,0.10)
			spark_burst(point,Color("#ff8e47"),20,4.2,0.40,0.42,2.2,6.5)
		2:
			for scale_factor in [0.72,1.21]:
				air_ring(point+forward*(scale_factor-0.55),forward,scale_factor,Color("#b7fff4"),0.31)
			spark_burst(point,WIND,18,3.6,0.40,0.46,2.0,3.5)
		3:
			var floor_point := L.grounded(point)
			for i in range(3):
				var length := 0.86+float(i)*0.42
				var tip := floor_point+forward*length+side*(0.3-float(i)*0.3)
				line(floor_point+side*(0.45-float(i)*0.38),tip,0.17,Color("#e6cbf7"),0.30)
			air_ring(floor_point+Vector3.UP*0.24,Vector3.UP,1.21,Color("#c4a2e6"),0.27)
			spark_burst(floor_point+Vector3.UP*0.35,STONE,20,4.0,0.45,0.44,2.4,6.5)
		5:
			hit_brush(point,forward*1.06+Vector3.UP*0.14,Color("#ffeab0"),0.17)
			flash_pop(point,Color("#ffeab0"),0.48,0.10)
			spark_burst(point,Color("#ffd670"),18,4.0,0.38,0.40,2.0,4.5)

func hit_brush(at: Vector3, span: Vector3, color: Color, life: float, additive := false) -> void:
	var narrow := span.cross(Vector3.UP).normalized()*0.076
	var ends: Array[Vector3] = [at-span*0.71,at-narrow+span*0.05,at+span*0.75]
	var opposite: Array[Vector3] = [at-span*0.71,at+narrow+span*0.05,at+span*0.75]
	ribbon(ends,opposite,color,life,false,null,additive)

func shock_ring(center: Vector3, normal: Vector3, start_radius: float, end_radius: float, color: Color, life: float) -> void:
	var dir := normal.normalized()
	if dir.length_squared() < 0.001:
		dir = Vector3.UP
	var reference := Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var horizontal := dir.cross(reference).normalized()
	var vertical := dir.cross(horizontal).normalized()
	var inside: Array[Vector3] = []
	var outside: Array[Vector3] = []
	for i in range(25):
		var angle := TAU*float(i)/24.0
		var ray := horizontal*cos(angle)+vertical*sin(angle)
		inside.append(ray*0.78)
		outside.append(ray*1.0)
	var vertices: Array[Vector3] = []
	for i in range(inside.size()-1):
		vertices.append_array([inside[i],outside[i],inside[i+1],outside[i],outside[i+1],inside[i+1]])
	var node := geometry(vertices)
	node.position = center
	stamp(node,color,life,false,null,Vector3.ZERO,Vector3.ZERO,0.0,start_radius,end_radius,true)

func air_ring(center: Vector3, normal: Vector3, radius: float, color: Color, life: float) -> void:
	var reference := Vector3.RIGHT if absf(normal.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var horizontal := normal.cross(reference).normalized()
	var vertical := normal.cross(horizontal).normalized()
	var inside: Array[Vector3] = []
	var outside: Array[Vector3] = []
	for i in range(25):
		var angle := TAU*float(i)/24.0
		var ray := horizontal*cos(angle)+vertical*sin(angle)
		var taper := 0.05+0.045*absf(sin(angle))
		inside.append(center+ray*(radius-taper))
		outside.append(center+ray*radius)
	ribbon(inside,outside,color,life)

func ensure_spark_texture() -> ImageTexture:
	if spark_texture != null:
		return spark_texture
	var img := Image.create(32,32,false,Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var dx := (float(x)-15.5)/15.5
			var dy := (float(y)-15.5)/15.5
			var d := sqrt(dx*dx+dy*dy)
			if d >= 1.0:
				img.set_pixel(x,y,Color(0,0,0,0))
			elif d < 0.45:
				img.set_pixel(x,y,Color(1.0,1.0,1.0,1.0))
			elif d < 0.78:
				var k := 1.0-(d-0.45)/0.33
				img.set_pixel(x,y,Color(1.0,0.92,0.78,0.85*k+0.15))
			else:
				var edge := clampf(1.0-(d-0.78)/0.22,0.0,1.0)
				img.set_pixel(x,y,Color(0.85,0.45,0.18,edge*0.55))
	spark_texture = ImageTexture.create_from_image(img)
	return spark_texture

func flash_pop(at: Vector3, color: Color, radius: float, life: float) -> void:
	ensure_shared_assets()
	var node := MeshInstance3D.new()
	node.mesh = flash_sphere
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stamp(node,Color(color,0.92),life,false,null,Vector3.ZERO,Vector3.ZERO,0.0,0.38*radius,1.42*radius,true)

func spark_burst(at: Vector3, color: Color, count: int, speed: float, radius: float, life: float, upward := 2.4, gravity := 7.5) -> void:
	ensure_shared_assets()
	var particles := CPUParticles3D.new()
	particles.position = at
	particles.amount = count
	particles.lifetime = life
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = radius
	particles.direction = Vector3(0,upward*0.25,0)
	particles.spread = 180.0
	particles.initial_velocity_min = speed*0.55
	particles.initial_velocity_max = speed
	particles.gravity = Vector3(0,-gravity,0)
	particles.scale_amount_min = 0.45
	particles.scale_amount_max = 0.95
	particles.color_ramp = ramp_for(color)
	particles.mesh = spark_quad
	add_child(particles)
	particles.emitting = true
	particle_live.append({"node":particles,"age":0.0,"life":life+0.25})
