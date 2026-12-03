extends SceneTree

const Traveler = preload("res://traveler.gd")
const Land = preload("res://landscape.gd")
const Forms = preload("res://forms.gd")
const FRAME_COUNT := 540

var model: Traveler
var camera: Camera3D
var wire: ImmediateMesh
var labels: Label
var ground_height := 0.0

func _initialize() -> void:
	call_deferred("record")

func record() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#242e35")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#9aaebd")
	env.environment.ambient_light_energy = 0.61
	stage.add_child(env)
	light(stage,Vector3(-49,-37,5),Color("#f8dcbc"),1.45,true)
	light(stage,Vector3(-32,142,0),Color("#b7dce7"),0.90,false)
	ground_height = Land.elevation(0,0)
	var floor := BoxMesh.new()
	floor.size = Vector3(21.0,0.11,21.0)
	Forms.shape(stage,floor,Vector3(0,ground_height-0.055,0),Vector3.ONE,Color("#435159"))
	model = Traveler.new()
	stage.add_child(model)
	model.position.y = ground_height
	model.build()
	model.build_field_kit()
	model.customize({"skin":0,"coat":0,"body":0,"face":0,"hair":0,"eyes":0},true,false,false)
	model.show_field_gear(true,false,true)
	camera = Camera3D.new()
	stage.add_child(camera)
	camera.current = true
	camera.fov = 34.0
	wire = ImmediateMesh.new()
	var skeletal_view := MeshInstance3D.new()
	skeletal_view.mesh = wire
	stage.add_child(skeletal_view)
	var layer := CanvasLayer.new()
	stage.add_child(layer)
	labels = Label.new()
	layer.add_child(labels)
	labels.position = Vector2(42,32)
	labels.add_theme_color_override("font_color",Color("#f2e5c9"))
	labels.add_theme_color_override("font_shadow_color",Color("#18232a"))
	labels.add_theme_constant_override("shadow_offset_y",2)
	labels.add_theme_font_size_override("font_size",24)
	var line := StandardMaterial3D.new()
	line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.no_depth_test = true
	line.albedo_color = Color("#f5b95b")
	for frame in FRAME_COUNT:
		var delta := 1.0/30.0
		pose(frame,delta)
		wire.clear_surfaces()
		if frame >= 170 and frame < 290:
			wire.surface_begin(Mesh.PRIMITIVE_LINES,line)
			for index in range(1,model.rig.get_bone_count()):
				var parent := model.rig.get_bone_parent(index)
				var from := model.rig.get_bone_global_pose(parent).origin
				var to := model.rig.get_bone_global_pose(index).origin
				wire.surface_add_vertex(model.rig.to_global(from))
				wire.surface_add_vertex(model.rig.to_global(to))
			wire.surface_end()
		await process_frame
	print("RIG TAKE frames=",FRAME_COUNT," bones=",model.rig.get_bone_count())
	quit()

func light(stage: Node3D, angles: Vector3, tint: Color, energy: float, shadows: bool) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = angles
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.shadow_enabled = shadows
	stage.add_child(lamp)

func pose(frame: int, delta: float) -> void:
	var phase := float(frame)
	var age := -1.0
	var speed := 0.0
	var damage := 0.0
	var arc := lerpf(0.65,TAU+0.65,smoothstep(0.0,170.0,phase))
	var distance := 4.77
	var height := 1.74
	model.guard_weight = 0.0
	model.dodge_weight = 0.0
	if frame < 170:
		labels.text = "新旅人 · 模型转台"
	elif frame < 290:
		labels.text = "骨骼与蒙皮 · 行杖挥击 / 下劈"
		arc = lerpf(TAU+0.65,TAU+2.15,smoothstep(170.0,289.0,phase))
		if frame in range(188,226) or frame in range(236,280):
			var overhead := frame >= 236
			model.staff_style = Traveler.StaffStyle.OVERHEAD if overhead else Traveler.StaffStyle.SWING
			age = lerpf(0,Traveler.STAFF_DURATION-0.001,float(frame-(236 if overhead else 188))/(44.0 if overhead else 38.0))
	elif frame < 411:
		labels.text = "起跑 · 换向 · 急停"
		arc = TAU+2.15
		var advance := smoothstep(291.0,354.0,phase)-smoothstep(363.0,398.0,phase)
		var old := model.position
		model.position = Vector3(advance*3.1,ground_height,0)
		speed = (old-model.position).length()/delta
		var facing := -PI/2.0 if frame < 358 else PI/2.0
		model.rotation.y = lerp_angle(model.rotation.y,facing,1.0-exp(-delta*13.0))
	else:
		labels.text = "护臂格挡 · 反击 · 闪避 · 受击收势"
		arc = TAU+2.58
		model.rotation.y = lerp_angle(model.rotation.y,0.0,1.0-exp(-delta*13.0))
		model.guard_weight = smoothstep(415.0,428.0,phase)*(1.0-smoothstep(449.0,459.0,phase))
		if frame in range(458,489):
			model.staff_style = Traveler.StaffStyle.COUNTER
			age = (frame-458)*Traveler.STAFF_DURATION/31.0
		var recover := smoothstep(489.0,505.0,phase)
		model.dodge_weight = sin(PI*recover)
		if frame >= 489:
			model.position.x = -0.86*recover
		damage = smoothstep(511.0,518.0,phase)*(1.0-smoothstep(518.0,537.0,phase))
	model.animate(delta,speed,0,age,damage)
	var center := model.position+Vector3.UP*1.21
	camera.position = model.position+Vector3(sin(arc)*distance,height,-cos(arc)*distance)
	camera.look_at(center)
