extends SceneTree

const Land = preload("res://landscape.gd")
const Form = preload("res://forms.gd")
const Journey = preload("res://valley_journey.gd")
const Valley = preload("res://valley_environment.gd")
const Habitat = preload("res://habitat.gd")
const IDS := ["wind_pine","copper_maple","ravine_cedar","scree","slate","escarpment",
	"tussock","wildflowers","brush","berry","valley_ridge","post_roof","post_frame",
	"gate_pier","gate_span","bench","bed","fire","lantern"]

class Fixture extends Node3D:
	func register_obstacle(_at: Vector3, _radius: float) -> void:
		pass

	func register_camera_volume(_shape: Transform3D, _canopy := false, _box := false) -> void:
		pass

var art: GDScript
var out := ""
var stage: Fixture
var camera: Camera3D
var counts := {}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			out = arg.trim_prefix("--output=")
	if out.is_empty():
		quit(2)
		return
	var source := "res://assets/v09/stylized_meshes.gd"
	if ResourceLoader.exists(source):
		art = load(source)
	DirAccess.make_dir_recursive_absolute(out)
	if "--export-assets" in OS.get_cmdline_user_args():
		quit(export_assets())
		return
	Land.sculpted = true
	studio()
	await shot("trees",Vector3(0,2.9,0),18.4,trees)
	await shot("rocks",Vector3(0,0.6,0),10.2,rocks)
	await shot("buildings",Vector3(0,2.4,0),16.3,architecture)
	await shot("camp-props",Vector3(0,0.4,0),5.25,furniture)
	var file := FileAccess.open(out+"/triangle-counts.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(counts,"  "))
	quit()

func studio() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#869493")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#d1e4e4")
	env.environment.ambient_light_energy = 0.34
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40,-38,0)
	sun.light_color = Color("#ffe6c8")
	sun.light_energy = 0.64
	sun.shadow_enabled = true
	world.add_child(sun)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(44,44)
	var ground := Form.shape(world,floor_mesh,Vector3(0,-0.055,0),Vector3.ONE,Color("#475955"))
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.add_child(camera)
	camera.make_current()

func shot(label: String, target: Vector3, size: float, populate: Callable) -> void:
	stage = Fixture.new()
	camera.get_parent().add_child(stage)
	populate.call()
	camera.size = size * 9.0/16.0
	camera.look_at_from_position(target+Vector3(1.8,size*0.26,13),target)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(out+"/"+label+".png")
	print("ASSET ",label," result=",result," counts=",counts[label])
	stage.free()

func part(x: float) -> Node3D:
	var node := Fixture.new()
	stage.add_child(node)
	node.position.x = x
	return node

func count_triangles(node: Node) -> int:
	var total := 0
	if node is MeshInstance3D:
		var mesh: Mesh = node.mesh
		for surface in mesh.get_surface_count():
			var data := mesh.surface_get_arrays(surface)
			var indices: Variant = data[Mesh.ARRAY_INDEX]
			total += (data[Mesh.ARRAY_VERTEX].size() if indices == null or indices.is_empty() else indices.size())/3
	for child in node.get_children():
		total += count_triangles(child)
	return total

func trees() -> void:
	var result := {}
	for i in 3:
		var at := part((i-1)*4.7)
		var name: String = ["wind_pine","copper_maple","ravine_cedar"][i]
		if art:
			art.place(at,name)
		else:
			Land.tree(at,Land.seeded(311+i*77),Vector3.ZERO,1.0)
		result[name if art else "legacy_tree_%d" % i] = count_triangles(at)
	counts["trees"] = result

func rocks() -> void:
	var result := {}
	for i in 3:
		var at := part((i-1)*2.65)
		var name: String = ["scree","slate","escarpment"][i]
		var scale_target := [Vector3.ONE*0.53,Vector3(1.12,1.08,1.02),Vector3(1.45,1.75,1.30)][i] as Vector3
		if art:
			art.place(at,name,Vector3.ZERO,scale_target)
		elif i == 2:
			Valley.new().rock(at,Land.seeded(2169),Vector3.ZERO,scale_target,Color("#576974"))
		elif i == 1:
			Form.shape(at,Land.cut_stone_mesh(),Vector3.ZERO,scale_target,Color("#4a625f"))
		else:
			Form.oval(at,Vector3.UP*0.11,scale_target*Vector3(1,0.45,0.81),Color("#687978"))
		result[name] = count_triangles(at)
	counts["rocks"] = result

func architecture() -> void:
	var gate := part(-3.05)
	var roof := part(3.06)
	if art:
		for side in [-1.0,1.0]:
			art.place(gate,"gate_pier",Vector3(side*2.25,0,0))
			art.place(gate,"lantern",Vector3(side*1.87,3.49,0))
		art.place(gate,"gate_span")
		art.place(gate,"post_roof",Vector3.UP*2.47,Vector3(1.3,0.63,0.61))
		art.place(roof,"post_frame")
		art.place(roof,"post_roof")
		art.place(roof,"lantern",Vector3(-0.86,2.69,1.03))
		art.place(roof,"lantern",Vector3(0.96,2.69,1.03))
	else:
		var props := Journey.new()
		props.deck_root = Form.pivot(gate,Vector3.ZERO)
		props.arch(Vector3(0,0,12),4.5,4.4,Color("#945554"),Color("#f5b071"))
		props.deck_root.position -= Land.ground(0,12)
		Land.shelter(roof,Land.seeded(2207),Vector3.ZERO,Color("#4b3f38"),Color("#8a7c5c"),0.0)
	counts["buildings"] = {"gate":count_triangles(gate),"shelter":count_triangles(roof)}

func furniture() -> void:
	var result := {}
	for i in 3:
		var at := part((i-1)*1.62)
		var id: String = ["bed","bench","fire"][i]
		if art:
			art.place(at,id)
		else:
			var habitat := Habitat.new(at)
			habitat.make_station(id,Vector3.ZERO,-1,at)
		result[id] = count_triangles(at)
	counts["camp-props"] = result

func export_assets() -> int:
	if not art:
		return 2
	var errors := 0
	for id in IDS:
		var item := Node3D.new()
		item.name = id
		var model: MeshInstance3D = art.place(item,id)
		# glTF uses the mesh surface material.
		model.material_override = null
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var status := document.append_from_scene(item,state)
		if status == OK:
			status = document.write_to_filesystem(state,out+"/"+id+".glb")
		print("ASSET EXPORT ",id," triangles=",count_triangles(item)," result=",status)
		errors += int(status != OK)
		item.free()
	return 0 if errors == 0 else 1
