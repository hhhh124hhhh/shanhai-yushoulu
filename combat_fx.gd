extends Node3D

const L = preload("res://landscape.gd")
const AMBER := Color("#ffab51")
const WIND := Color("#a0f2d6")
const STONE := Color("#d0a0ef")
const WARNING := Color("#ef7358")
const STAFF := Color("#fff2c9")

var live: Array[Dictionary] = []
var marks: Dictionary = {}

func advance(delta: float) -> void:
	for index in range(live.size()-1,-1,-1):
		var entry := live[index]
		entry.age += delta
		var f: float = clampf(entry.age/entry.life,0.0,1.0)
		if f >= 1.0 or (entry.stamp != null and not is_instance_valid(entry.stamp.get_ref())):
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

func pigment(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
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

func ribbon(left: Array[Vector3], right: Array[Vector3], color: Color, life: float, warning := false, source: Node3D = null) -> void:
	var vertices: Array[Vector3] = []
	for i in range(left.size()-1):
		vertices.append_array([left[i],right[i],left[i+1],right[i],right[i+1],left[i+1]])
	stamp(geometry(vertices),color,life,warning,source)

func stamp(node: MeshInstance3D, color: Color, life: float, warning := false, source: Node3D = null, velocity := Vector3.ZERO, spin := Vector3.ZERO, gravity := 0.0) -> void:
	var material := pigment(color)
	node.material_override = material
	add_child(node)
	live.append({
		"node":node, "age":0.0, "life":life, "material":material, "opacity":color.a,
		"warning":warning, "stamp":weakref(source) if source != null else null,
		"velocity":velocity, "spin":spin, "gravity":gravity,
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

func weapon_trail(last_base: Vector3, last_tip: Vector3, base: Vector3, tip: Vector3) -> void:
	if tip.distance_squared_to(last_tip) < 0.005:
		return
	var near := last_base.lerp(last_tip,0.61)
	var current := base.lerp(tip,0.57)
	stamp(geometry([near,last_tip,current,last_tip,tip,current]),Color(1.0,0.84,0.53,0.52),0.11)

func weapon_hit(at: Vector3, facing: Vector3, marked: bool) -> void:
	var side := facing.cross(Vector3.UP)
	for i in range(5 if marked else 3):
		var direction := (side*(float(i)*0.46-0.54)+Vector3.UP*(0.32+0.19*i)+facing*0.51).normalized()
		var end := at+direction*(0.54+0.11*i)
		var vertices: Array[Vector3] = [at-side*0.041,at+side*0.041,end]
		stamp(geometry(vertices),AMBER if marked else STAFF,0.20,false,null,direction*1.9)

func fox_rush(from: Vector3, to: Vector3) -> void:
	var direction := (to-from).slide(Vector3.UP).normalized()
	var side := direction.cross(Vector3.UP)
	for sign_value in [-1.0,1.0]:
		var edge: Array[Vector3] = []
		var inner: Array[Vector3] = []
		for i in range(13):
			var u := float(i)/12.0
			var point := L.grounded(from.lerp(to,u)+side*sign_value*(0.14+sin(PI*u)*0.74))
			point.y += 0.18+0.47*sin(PI*u)
			edge.append(point)
			inner.append(point+Vector3.UP*(0.035+0.23*sin(PI*u))+side*sign_value*(0.17*sin(PI*u)))
		ribbon(edge,inner,Color("#fda050"),0.37)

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
		line(at,fork,0.14,Color("#775475"),0.62)
		line(fork,outer,0.12,STONE,0.53)
		var origin := L.grounded(fork)+Vector3.UP*0.12
		var chunk := BoxMesh.new()
		chunk.size = Vector3(0.21,0.30+0.12*sin(a),0.29)
		var shard := MeshInstance3D.new()
		shard.mesh = chunk
		shard.position = origin
		stamp(shard,Color("#a385ba"),0.60,false,null,direction*1.9+Vector3.UP*(2.3+0.55*cos(a)),Vector3(4,3,2),8.0)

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
				line(at+facing*0.72+side*offset,body+facing*2.25+side*offset,0.19,Color("#f7b493"),0.32)
		1:
			guardian_arc(at,facing,3.8,Color("#f8bc99"),0.29,null,true)
			guardian_arc(at,facing,3.35,Color("#f39a6e"),0.21,null,true)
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
			hit_brush(point,side*reach+Vector3.UP*0.34,hue,0.13)
		1:
			hit_brush(point,side*0.58-Vector3.UP*1.17,Color("#fff1ba"),0.24)
			hit_brush(point+forward*0.26+Vector3.UP*0.15,side*0.72-Vector3.UP*1.36,Color("#d95e2d"),0.29)
		2:
			for scale_factor in [0.72,1.21]:
				air_ring(point+forward*(scale_factor-0.55),forward,scale_factor,Color("#b7fff4"),0.31)
		3:
			var floor_point := L.grounded(point)
			for i in range(3):
				var length := 0.86+float(i)*0.42
				var tip := floor_point+forward*length+side*(0.3-float(i)*0.3)
				line(floor_point+side*(0.45-float(i)*0.38),tip,0.17,Color("#e6cbf7"),0.30)
			air_ring(floor_point+Vector3.UP*0.24,Vector3.UP,1.21,Color("#c4a2e6"),0.27)
		5:
			hit_brush(point,forward*1.06+Vector3.UP*0.14,Color("#ffeab0"),0.17)

func hit_brush(at: Vector3, span: Vector3, color: Color, life: float) -> void:
	var narrow := span.cross(Vector3.UP).normalized()*0.076
	var ends: Array[Vector3] = [at-span*0.71,at-narrow+span*0.05,at+span*0.75]
	var opposite: Array[Vector3] = [at-span*0.71,at+narrow+span*0.05,at+span*0.75]
	ribbon(ends,opposite,color,life)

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
