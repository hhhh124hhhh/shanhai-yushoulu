extends RefCounted

const Production = preload("res://production_assets.gd")
const Journey = preload("res://valley_journey.gd")
const Land = preload("res://landscape.gd")
const Traveler = preload("res://traveler.gd")
const Beast = preload("res://beast.gd")

var stage: Node3D
var traveler: Traveler
var fox: Beast
var rim: OmniLight3D
var actors: Array[Node3D] = []
var previous_visibility: Array[bool] = []
var elapsed := 0.0

func build(host: Node3D) -> void:
	stage = Node3D.new()
	stage.name = "TitlePortrait"
	host.add_child(stage)
	actors.append(host.player)
	if is_instance_valid(host.companion):
		actors.append(host.companion)
	for actor in host.beasts:
		actors.append(actor)
	if host.journey != null:
		frame_gate(host.journey.deck_root)
	for actor in actors:
		previous_visibility.append(actor.visible)
		actor.hide()

	traveler = Traveler.new()
	stage.add_child(traveler)
	traveler.build()
	traveler.position = Land.ground(-2.62,4.82) if host.portrait else Land.ground(-3.15,6.17)
	traveler.rotation.y = 2.9
	fox = Beast.new()
	stage.add_child(fox)
	fox.build(0)
	fox.position = Land.ground(-.95,2.32) if host.portrait else Land.ground(-.78,2.03)-Vector3.UP*.13
	fox.rotation.y = -2.70
	rim = OmniLight3D.new()
	rim.light_color = Color("#ffcca0")
	rim.light_energy = 0.95
	rim.omni_range = 6.2
	stage.add_child(rim)
	rim.position = Land.ground(-0.35,1.5)+Vector3.UP*2.55
	add_embers()
	tick(host,0.0)

func frame_gate(landmarks: Node3D) -> void:
	# The real station gate is behind the title camera. Instance only its
	# artwork for the portrait (no second collider or camera obstacle).
	var fork := Land.grounded(Journey.FORK)
	for node in landmarks.get_children():
		if not (node is Node3D and node.position.is_equal_approx(fork)):
			continue
		var portrait_gate := Production.scene(Production.GATE_PATH)
		if portrait_gate == null:
			return
		actors.append(node)
		stage.add_child(portrait_gate)
		portrait_gate.position = Land.ground(fork.x+0.85,fork.z)-Vector3.UP*0.15
		Production.calibrate(portrait_gate)
		for mesh: MeshInstance3D in portrait_gate.find_children("*","MeshInstance3D",true,false):
			for i in mesh.mesh.get_surface_count():
				var mat := mesh.get_active_material(i) as StandardMaterial3D
				if mat != null and mat.resource_name == "Mat_LanternGlow":
					var paper := mat.duplicate() as StandardMaterial3D
					paper.albedo_color = Color("#c02318")
					paper.emission = Color("#ef1e12")
					paper.emission_energy_multiplier = 1.8
					mesh.set_surface_override_material(i,paper)
		return

func add_embers() -> void:
	var sparks := CPUParticles3D.new()
	sparks.amount = 15
	sparks.lifetime = 4.8
	sparks.preprocess = 4.8
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(2.45,0.35,1.10)
	sparks.direction = Vector3(0.45,1,0)
	sparks.spread = 28.0
	sparks.initial_velocity_min = 0.18
	sparks.initial_velocity_max = 0.52
	sparks.gravity = Vector3(0.03,0.06,0)
	var tint := Gradient.new()
	tint.colors = PackedColorArray([Color(1,0.66,0.26,0),Color(1,0.75,0.42,0.88),Color(1,0.52,0.21,0)])
	tint.offsets = PackedFloat32Array([0.0,0.32,1.0])
	sparks.color_ramp = tint
	var fleck := SphereMesh.new()
	fleck.radius = 0.019
	fleck.height = 0.038
	fleck.radial_segments = 5
	fleck.rings = 3
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fleck.material = material
	sparks.mesh = fleck
	stage.add_child(sparks)
	sparks.position = Land.ground(-1.2,2.1)+Vector3.UP*0.41

func tick(host: Node3D, delta: float) -> void:
	elapsed += delta
	var drift := sin(elapsed*0.22)
	var breath := sin(elapsed*0.56)
	traveler.animate(delta,0.0,0.0,-1.0,0.0)
	traveler.upper.position.y += 0.021*sin(elapsed*1.74)
	traveler.upper.rotation.z += 0.026*sin(elapsed*0.83)
	traveler.upper.rotation.y += 0.083*sin(elapsed*0.61)
	traveler.scarf.rotation.y += 0.18*sin(elapsed*1.35)+0.07*sin(elapsed*3.1)
	traveler.scarf.rotation.x += 0.10*sin(elapsed*1.7+0.4)
	fox.rotation.y = (-2.7 if host.portrait else -3.83)+0.07*sin(elapsed*0.67)
	fox.animate(delta)
	rim.light_energy = 0.89+0.07*sin(elapsed*2.7)+0.035*sin(elapsed*6.0)
	var camera: Camera3D = host.camera
	var eye_x := (-2.05 if host.portrait else -3.77)+drift*(.25 if host.portrait else .16)
	var eye := Vector3(eye_x,Land.elevation(-3.65,10.75)+(1.55 if host.portrait else 1.97)+breath*0.04,10.54+(.18 if host.portrait else .095)*breath)
	var view := Land.ground(-1.58 if host.portrait else -3.64,4.15)+Vector3.UP*(0.55 if host.portrait else 1.08)
	# A small landscape-only dolly keeps the fox's lifted ears and tails
	# inside the menu throughout the drift. No change to the journey camera.
	if not host.portrait:
		eye += (eye-view).normalized()*.04
		view.y += .245
	camera.position = eye
	camera.look_at(view)
	camera.fov = 59.0 if host.portrait else 46.0
	# A narrower window must not crop the rightmost tails. Keep the same
	# horizontal framing as 16:9 by extending just the vertical field.
	var size := camera.get_viewport().get_visible_rect().size
	if not host.portrait and size.x > 0.0 and size.aspect() < 16.0/9.0:
		camera.fov = rad_to_deg(2.0*atan(tan(deg_to_rad(23.0))*(16.0/9.0)/size.aspect()))

func finish(host: Node3D) -> void:
	stage.hide()
	stage.queue_free()
	for i in actors.size():
		if is_instance_valid(actors[i]):
			actors[i].visible = previous_visibility[i]
	host.update_camera(0.0,true)
