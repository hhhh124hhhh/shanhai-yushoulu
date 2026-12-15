extends RefCounted
## Tailored surfaces are attached to the already animated pivots, never new bones.
const F = preload("res://forms.gd")

static func ribbon(parent: Node3D, label: String, points: Array, widths: Array, tone: Color, front: Vector3) -> void:
	var build := SurfaceTool.new()
	build.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rails: Array[PackedVector3Array] = []
	for i in range(points.size()):
		var p: Vector3 = points[i]
		var axis: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := front.cross(axis).normalized()
		var half_width: float = widths[i] * 0.5
		rails.append(PackedVector3Array([p - side * half_width, p + front * .007, p + side * half_width]))
	for i in range(rails.size() - 1):
		for j in range(2):
			var a := rails[i][j]
			var b := rails[i + 1][j]
			var c := rails[i + 1][j + 1]
			var d := rails[i][j + 1]
			face(build, a, b, c, front, .87 if j == 0 else 1.0)
			face(build, a, c, d, front, .87 if j == 0 else 1.0)
	finish(parent, label, tone, build)

static func travel_hat(parent: Node3D, ink: Color, silk: Color, red: Color) -> void:
	var build := SurfaceTool.new()
	build.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Outer brim has a low front lip, cambered cross-section and a short conical crown.
	var rows := [Vector2(.391,.265),Vector2(.374,.282),Vector2(.332,.301),Vector2(.272,.337),
		Vector2(.218,.374),Vector2(.157,.422),Vector2(.113,.455),Vector2(.045,.472),Vector2(.004,.474)]
	for i in range(rows.size()-1):
		for j in range(48):
			var a := TAU * j / 48.0
			var b := TAU * (j + 1) / 48.0
			var grade := (.81 if i == 0 else .94) + .065 * cos(j * 1.6 + i * .45)
			var p := hat_point(rows[i], a)
			var q := hat_point(rows[i + 1], a)
			var r := hat_point(rows[i + 1], b)
			var t := hat_point(rows[i], b)
			face(build, p, q, r, Vector3.UP, grade)
			face(build, p, r, t, Vector3.UP, grade)
	finish(parent, "WovenTravelerHat", Color("#bd9056"), build)
	for row in [0, 2, 4, 6]:
		var line: Array[Vector3] = []
		for i in range(49):
			line.append(hat_point(rows[row], TAU * i / 48.0) + Vector3.UP * .003)
		F.arc(parent, line, .006 if row == 0 else .003, silk.darkened(.27) if row == 0 else ink.lightened(.28))
	F.oval(parent,Vector3(0,.476,0),Vector3(.039,.017,.04),red)
	for sign in [-1.0,1.0]:
		ribbon(parent, "HatTieLeft" if sign < 0.0 else "HatTieRight",
			[Vector3(sign*.241,.218,.061),Vector3(sign*.237,.129,.087),Vector3(sign*.258,.049,.12),Vector3(sign*.270,-.042,.15)],
			[.042,.04,.042,.029], red.darkened(.22), Vector3.BACK)


static func hat_point(row: Vector2, angle: float) -> Vector3:
	var bend := (cos(angle) * .073 + cos(angle * 2.0) * .023) * pow(row.x / .39, 1.8)
	return Vector3(sin(angle) * row.x, row.y + bend, cos(angle)*row.x*.90)

static func face(build: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, front: Vector3, shade: float) -> void:
	var outward := (c-a).cross(b-a)
	var sequence := [a,b,c] if outward.dot(front) >= 0.0 else [a,c,b]
	build.set_color(Color(shade,shade,shade))
	for position in sequence:
		build.add_vertex(position)

static func finish(parent: Node3D, label: String, tone: Color, build: SurfaceTool) -> void:
	build.generate_normals()
	build.index()
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = build.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tone
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .91
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = mat
	if label.begins_with("HatTie") or label.ends_with("ScarfTail") or label == "TunicOverlap":
		var cloth := ShaderMaterial.new()
		cloth.shader = preload("res://traveler_wind.gdshader")
		cloth.set_shader_parameter("cloth_tint",tone)
		cloth.set_shader_parameter("wind_axis",0 if label.begins_with("HatTie") else (1 if label.ends_with("ScarfTail") else 2))
		node.material_override = cloth
	parent.add_child(node)
