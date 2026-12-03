extends RefCounted

const Land = preload("res://landscape.gd")
const Traveler = preload("res://traveler.gd")
const Beast = preload("res://beast.gd")

var stage: Node3D
var traveler: Traveler
var fox: Beast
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
	for actor in actors:
		previous_visibility.append(actor.visible)
		actor.hide()

	traveler = Traveler.new()
	stage.add_child(traveler)
	traveler.build()
	traveler.position = Land.ground(-2.62,4.82)
	traveler.rotation.y = 2.75
	fox = Beast.new()
	stage.add_child(fox)
	fox.build(0)
	fox.position = Land.ground(-0.68,2.65)
	fox.rotation.y = -2.70
	var rim := OmniLight3D.new()
	rim.light_color = Color("#ffcca0")
	rim.light_energy = 0.95
	rim.omni_range = 6.2
	stage.add_child(rim)
	rim.position = Land.ground(-0.35,1.5)+Vector3.UP*2.55
	tick(host,0.0)

func tick(host: Node3D, delta: float) -> void:
	elapsed += delta
	var drift := sin(elapsed*0.22)
	var breath := sin(elapsed*0.56)
	traveler.animate(delta,0.0,0.0,0.0,0.0)
	fox.rotation.y = -2.70+0.12*sin(elapsed*0.67)
	fox.animate(delta)
	var camera: Camera3D = host.camera
	var eye_x := (-2.05 if host.portrait else -3.65)+drift*0.25
	var eye := Vector3(eye_x,Land.elevation(-3.65,10.75)+1.45+breath*0.06,10.75)
	var view := Land.ground(-1.58 if host.portrait else -3.92,4.15)+Vector3.UP*(0.55 if host.portrait else 1.31)
	camera.position = eye
	camera.look_at(view)
	camera.fov = 59.0 if host.portrait else 46.0

func finish(host: Node3D) -> void:
	stage.hide()
	stage.queue_free()
	for i in actors.size():
		if is_instance_valid(actors[i]):
			actors[i].visible = previous_visibility[i]
	host.update_camera(0.0,true)
