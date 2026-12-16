extends RefCounted

const PlaytestLog = preload("res://playtest_log.gd")

const Art = preload("res://assets/v09/stylized_meshes.gd")
const Production = preload("res://production_assets.gd")
const Nature := preload("res://qingqiu_nature.gd")
const Land = preload("res://landscape.gd")
const Routes = preload("res://valley_routes.gd")
const Space = preload("res://combat_space.gd")
const F = preload("res://forms.gd")

const FORK := Vector3(-6,0,-18)
const FOOT_GATE := Vector3(-2,0,-34)
const CAMP := Vector3(29,0,-54)
const PASS := Vector3(27,0,-70)
const LOWER_PATH := Vector3(10,0,-68)
const APPROACH := Vector3(6,0,-81)
const STONE_GATE := Vector3(-29,0,-43)
const STONE_HALF_WIDTH := 3.78
const STONE_HALF_DEPTH := 0.80
const TRACE_SIZE := Vector3(0.11,0.17,0.11)
const TRACES := [Vector3(-3.1,0,9),Vector3(-17.6,0,-37),Vector3(-1,0,-37),Vector3(29,0,-70),Vector3(10,0,-73),Vector3(-29,0,-47),Vector3(13,0,-123),Vector3(30,0,-148),Vector3(-12,0,-159),Vector3(-29,0,-187),Vector3(15,0,-201),Vector3(-5,0,-217)]
const TRACE_NAMES := ["苔上的尾火","石缝余烬","渡泽铃结","鹿角引风","守岩爪痕","岩隙里的玉牒","丹穴赤果","驳的虎纹战痕","怪水鸟羽","旋龟浅滩甲片","建木金叶","白泽无字碑"]
const TRACE_TEXT := ["焦痕绕开湿苔，停在山茶根下。狐就在前面。","余烬留在背风面。狐一直走这条近路。","旧铃系在泽岸。顺着迷榖的光，就能望见听岚台。","风把祝余压向西边。鹿踏着坡脊上行，蹄印仍朝向风口。","前方的石柱有同样的白痕。守兽曾在这里巡界。","碑背青色矿脉间嵌着一枚玉牒。雾谷的巡山人把回路刻在这里。","赤果只在丹穴火林下成熟。果香引来驳，也引来觊觎者。","独角挑开了仿虎的石靶。驳并非嗜斗，它在练习守护栖地。","鸟首旋龟换下的羽毛贴着水线，指向一处安全浅滩。","甲片上的涟漪仍缓慢转动。玄甲能替同行旅人卸去冲击。","金叶指向树冠更高处。建木年轮记录着每一次结契。","碑上没有文字。白泽等待的不是答案，而是你一路作出的选择。"]
const AMBER := Color("#ffb071")
const JADE := Color("#a8e4c8")
const STONE := Color("#576479")
const TIMBER := Color("#553336")

var trail_notes := {}
var taken_routes := 0
var rode_fox := false
var opened_stone := false
var stone: Node3D
var guide := preload("res://trace_guide.gd").new()
var caption := ""
var caption_time := 0.0
var trace_nodes: Array[Node3D] = []
var lanterns: Array[Node3D] = []
var flags: Array[Node3D] = []
var deck_root: Node3D
var departure := false
var signs: Array[Node3D] = []

var playtest: PlaytestLog

func build(world: Node3D) -> void:
	playtest = world.playtest
	deck_root = F.pivot(world,Vector3.ZERO)
	deck_root.name = "ValleyLandmarks"
	station_gate()
	arch(FORK,6.2,4.4,Color("#7A261E"),AMBER)
	opening_landmarks()
	arch(Vector3(-2,0,-32),3.60,3.5,STONE,JADE)
	arch(Vector3(15,0,-51.5),3.60,4.1,STONE,JADE)
	arch(Vector3(7,0,-78.0),3.7,4.6,Color("#52546b"),Color("#ddd4b1"))
	shelter()
	arch(STONE_GATE,8.6,4.6,Color("#624d69"),Color("#ded1d7"))
	stone = F.pivot(deck_root,Land.grounded(STONE_GATE))
	guide.build(deck_root)
	hidden_camp()
	for i in range(11):
		var x := (i-5)*0.69
		var h := 0.88+0.63*(1.0-absf(x)*0.22)
		var chunk := F.beam(stone,Vector3(x,-0.24,0.09),Vector3(x-0.13,h,0),0.80,0.36,STONE.lightened(i*0.025),5)
		chunk.rotation.y = i*0.8
	F.arc(stone,[Vector3(-1.55,0.72,0.61),Vector3(-0.62,0.93,0.67),Vector3(-0.22,0.62,0.72),Vector3(0.97,0.87,0.71)],0.045,Color("#d5b4d2"))
	add_sign(Vector3(-12.7,0,-22.5),"狐径 · 余烬",AMBER)
	add_sign(Vector3(0.2,0,-24.0),"旧道 · 渡谷",JADE)
	add_sign(Vector3(30.7,0,-59.0),"迎风坡",JADE)
	add_sign(Vector3(20.5,0,-60.4),"背风石道",Color("#d1cdb2"))
	for i in range(21):
		var fraction := float(i)/20.0
		var roughness := sin(i*1.67)
		var center := Vector3(lerpf(-4.0,14.0,fraction)+roughness*0.48,0,lerpf(-28.9,-45.7,fraction))
		var at := Land.grounded(center)
		var tint := Color("#615d56").lerp(Color("#717e56"),0.5+0.5*roughness)
		var river_stone := F.shape(deck_root,Nature.pebble(),at,Vector3.ONE,tint)
		river_stone.transform = Land.surface_frame(at,0.63+roughness*0.4,1.0).scaled_local(Vector3(0.64+0.1*roughness,0.19,0.41))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3219
	for i in range(TRACES.size()):
		var at := Land.grounded(TRACES[i])
		var hue := AMBER if i < 2 else JADE
		var mark := F.pivot(deck_root,at)
		F.beam(mark,Vector3(0,0.05,0),Vector3(0,0.20,0),0.53,0.44,STONE,7)
		F.beam(mark,Vector3(0,0.14,0),Vector3(0.08,0.77,0.06),0.25,0.15,hue.darkened(0.43),5)
		var mote := glow(mark,Vector3(0,0.89,0),TRACE_SIZE,hue,1.0)
		trace_nodes.append(mote)
		for n in range(4):
			var angle := TAU*n/4.0+i
			var p := Vector3(cos(angle),0,sin(angle))
			F.oval(mark,p*0.51+Vector3.UP*0.10,Vector3(0.14,0.06,0.22),hue.darkened(0.14)).rotation.y = angle
	for positions in [[Vector3(-18,0,-26),Vector3(-20,0,-31),Vector3(-17,0,-37)], [Vector3(3,0,-26),FOOT_GATE,Vector3(12,0,-44)], [Vector3(24,0,-61),PASS,Vector3(29,0,-76)]]:
		for raw in positions:
			var at := Land.grounded(raw+Vector3(2.25,0,0))
			flag(at,AMBER if raw.x < -6.0 else JADE)
	for group in [[Vector3(-7,0,8),AMBER],[Vector3(-11,0,-17),Color("#ee786b")],[Vector3(-17,0,-25),AMBER],[Vector3(8,0,-39),JADE],[Vector3(22,0,-49),JADE],[Vector3(11,0,-68),Color("#dbc5a6")]]:
		flowers(group[0],group[1],rng)
	if DisplayServer.get_name() != "headless":
		ambient(CAMP+Vector3(-0.7,0,4.5),false)
		ambient(PASS,true)

func flowers(center: Vector3, color: Color, rng: RandomNumberGenerator) -> void:
	var batch := MultiMesh.new()
	# R6 had pairs of disconnected oval stems/caps. Keep one contiguous,
	# ridged cap and its faintly glowing threads per location instead.
	batch.mesh = Nature.fungus(true)
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.instance_count = 50
	for i in range(batch.instance_count):
		var at := center+Vector3(rng.randf_range(-3,3),0,rng.randf_range(-3,3))
		var scale := rng.randf_range(0.51,1.00)
		var yaw := rng.randf()*TAU
		# Preserve the six old site distributions, skipping the former cap
		# position (unused), applying its tint, and skipping its spin.
		for unused in 3:
			rng.randf()
		var tint := Color.WHITE.lerp(color,rng.randf()*0.46)
		rng.randf()
		batch.set_instance_transform(i,Land.surface_frame(at,yaw,scale))
		batch.set_instance_color(i,tint)
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deck_root.add_child(node)

func ambient(at: Vector3, wind: bool) -> void:
	const RATE := 16000
	const COUNT := RATE*4
	var samples := PackedByteArray()
	samples.resize(COUNT*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8611 if wind else 2277
	var low := 0.0
	var crackle := 0.0
	for i in range(COUNT):
		var time := float(i)/RATE
		var noise := rng.randf_range(-1.0,1.0)
		low = lerpf(low,noise,0.024)
		var fade := smoothstep(0.0,0.15,time)*(1.0-smoothstep(3.85,4.0,time))
		var value := low*(0.64 if wind else 0.21)
		if wind:
			value *= 0.63+0.35*sin(TAU*time/4.0)
		else:
			if rng.randf() < 0.0014:
				crackle += rng.randf_range(0.13,0.65)
			value += noise*crackle
			crackle *= 0.989
		samples.encode_s16(i*2,int(clampf(value*fade,-1,1)*22300))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = samples
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = COUNT
	var audio := AudioStreamPlayer3D.new()
	audio.stream = stream
	audio.bus = &"Environment"
	audio.position = Land.grounded(at)+Vector3.UP*0.85
	audio.unit_size = 3.6 if wind else 2.4
	audio.max_distance = 17.0 if wind else 9.0
	audio.volume_db = -15.0 if wind else -12.0
	audio.max_db = audio.volume_db
	deck_root.add_child(audio)
	audio.play()

func glow(parent: Node3D, at: Vector3, size: Vector3, color: Color, energy: float) -> Node3D:
	var mesh := F.oval(parent,at,size,color)
	var material := F.material(color).duplicate() as StandardMaterial3D
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh

func opening_landmarks() -> void:
	for raw in [Vector3(-3.5,0,14.5),Vector3(-5.4,0,7.1),Vector3(-7.8,0,1.9),Vector3(-8.9,0,-6.8),Vector3(-10.1,0,-14.6)]:
		var marker := F.pivot(deck_root,Land.grounded(raw))
		F.beam(marker,Vector3.ZERO,Vector3.UP*1.20,0.09,0.058,TIMBER,6)
		lamp(marker,Vector3.UP*1.18,AMBER)
	# A pair of low stones leaves the fox clearing open and turns the path back toward the arch.
	for raw in [Vector3(-9.0,0,-11.5),Vector3(-8.4,0,-13.1),Vector3(-7.2,0,-15.1)]:
		var stone_at := Land.grounded(raw)
		var stepping_stone := F.shape(deck_root,Nature.pebble(),stone_at,Vector3.ONE,Color("#726d58"))
		stepping_stone.transform = Land.surface_frame(stone_at,stone_at.z,1.0).scaled_local(Vector3(0.42,0.21,0.28))
	for side in [-1.0,1.0]:
		var post := F.pivot(deck_root,Land.grounded(FORK+Vector3(4.15*side,0,-0.6)))
		F.beam(post,Vector3.ZERO,Vector3.UP*1.38,0.22,0.15,STONE,6)
		lamp(post,Vector3.UP*1.42,JADE)

func station_gate() -> void:
	var host := deck_root.get_parent()
	var at := Land.ground(0,12)
	if Production.gate(deck_root,at,host):
		return
	var gate := F.pivot(deck_root,at)
	var span := 1.13
	var headroom := 0.52
	Art.place(gate,"gate_span",Vector3.UP*headroom,Vector3(span,1,1))
	Art.place(gate,"post_roof",Vector3.UP*(2.47+headroom),Vector3(1.30*span,0.63,0.61))
	for side in [-1.0,1.0]:
		var pier := Land.ground(side*2.25*span,12)-at
		var height := (4.18+headroom-pier.y)/4.18
		Art.place(gate,"gate_pier",pier,Vector3(1,height,1))
		Art.place(gate,"lantern",Vector3(side*1.87*span,3.49+headroom,0))
		host.register_obstacle(at+pier,0.36)
		host.register_camera_volume(Transform3D(Basis.from_scale(Vector3(0.25,2.17*height,0.26)),at+pier+Vector3.UP*2.09*height),false,true)
	host.register_camera_volume(Transform3D(Basis.from_scale(Vector3(2.90*span,0.39,0.34)),at+Vector3.UP*(4.13+headroom)),false,true)
	host.register_camera_volume(Transform3D(Basis.from_scale(Vector3(3.10*span,0.55,1.05)),at+Vector3.UP*(4.96+headroom)),false,true)

func arch(raw: Vector3, width: float, height: float, wood: Color, light: Color) -> void:
	var arch_root := F.pivot(deck_root,Land.grounded(raw))
	var stone := wood.lerp(STONE,0.7)
	for side in [-1.0,1.0]:
		var foot := Vector3(side*width*0.5,0,0)
		foot.y = Land.grounded(raw+foot).y-arch_root.position.y
		var top := Vector3(side*width*0.46,height,0)
		F.beam(arch_root,foot-Vector3.UP*0.12,foot+Vector3.UP*0.4,0.37,0.31,stone,6)
		F.beam(arch_root,foot,top+Vector3.UP*0.16,0.19,0.135,wood,5)
		arch_volume(arch_root,foot,top+Vector3.UP*0.65,0.33)
		F.beam(arch_root,top+Vector3.UP*0.02,top+Vector3.UP*0.68,0.28,0.19,stone,7)
		var end := top+Vector3(side*0.64,0.43,0)
		F.arc(arch_root,[Vector3(0,height+0.33,0),top+Vector3.UP*0.22,end,end+Vector3(side*0.35,0.23,0)],0.21,wood)
		var peg := top-Vector3(0,0.28,0)
		F.beam(arch_root,peg,peg-Vector3.UP*0.66,0.024,0.024,stone)
		lamp(arch_root,peg-Vector3.UP*0.82,light)
	F.beam(arch_root,Vector3(-width*0.61,height-0.12,0),Vector3(width*0.61,height-0.12,0),0.14,0.14,stone,6)
	F.beam(arch_root,Vector3(-width*0.52,height-0.49,0),Vector3(width*0.52,height-0.49,0),0.085,0.085,wood,6)

	var span_center := arch_root.to_global(Vector3(0,height-0.02,0))
	var span_size := Vector3(width*0.68,0.81,0.43)
	deck_root.get_parent().register_camera_volume(Transform3D(Basis.from_scale(span_size),span_center))

func arch_volume(parent: Node3D, base: Vector3, tip: Vector3, radius: float) -> void:
	var axis := tip-base
	var shape := Basis(Quaternion(Vector3.UP,axis.normalized()))
	shape = shape.scaled_local(Vector3(radius,axis.length()*0.78,radius))
	var midpoint := parent.to_global((base+tip)*0.5)
	deck_root.get_parent().register_camera_volume(Transform3D(shape,midpoint))
	# Camera volumes only steer the lens; without a matching body disc the arch
	# post is visual-only and a mounted beast walks straight through the stone.
	deck_root.get_parent().register_obstacle(midpoint,radius)

func lamp(parent: Node3D, at: Vector3, color: Color) -> void:
	var pivot := F.pivot(parent,at)
	F.beam(pivot,Vector3(0,-0.26,0),Vector3(0,-0.17,0),0.18,0.23,TIMBER,6)
	F.beam(pivot,Vector3(0,0.19,0),Vector3(0,0.29,0),0.23,0.15,TIMBER,6)
	glow(pivot,Vector3.ZERO,Vector3(0.17,0.23,0.17),color,0.6)
	for n in range(6):
		var offset := Vector3(cos(TAU*n/6.0),0,sin(TAU*n/6.0))*0.18
		F.beam(pivot,offset-Vector3.UP*0.20,offset+Vector3.UP*0.20,0.016,0.016,TIMBER,4)
	lanterns.append(pivot)

func add_sign(at: Vector3, name: String, tint: Color) -> void:
	var label := Marker3D.new()
	label.set_meta(&"caption",name)
	label.set_meta(&"tint",tint.lightened(0.23))
	label.position = Land.grounded(at)+Vector3.UP*2.2
	label.visible = false
	deck_root.add_child(label)
	flag(Land.grounded(at),tint)
	signs.append(label)

func flag(at: Vector3, color: Color) -> void:
	F.beam(deck_root,at,at+Vector3.UP*2.05,0.08,0.045,TIMBER,5)
	var flag_root := F.pivot(deck_root,at+Vector3.UP*1.95)
	F.arc(flag_root,[Vector3.ZERO,Vector3(0.31,-0.035,0),Vector3(0.68,0.05,0.05),Vector3(1.0,-0.065,0)],0.10,color)
	flags.append(flag_root)

# The existing jade tablet is the camp reward. Keep its journal index and
# leave the central turning circle clear for a mounted return through the arch.
func hidden_camp() -> void:
	var camp := F.pivot(deck_root,Land.ground(-32.9,-48.8))
	camp.name = "BellkeeperCamp"
	camp.basis = Land.surface_frame(camp.position,0.24,1.0).basis
	var cloth := Color("#3c6961")
	var gold := Color("#dfac60")
	for side in [-1.0,1.0]:
		var ridge := Vector3(0,1.96,side*1.27)
		F.beam(camp,Vector3(0,-0.16,side*1.27),ridge,0.08,0.055,TIMBER,6)
		F.beam(camp,ridge,Vector3(side*1.27,0,side*1.27),0.045,0.04,gold,5)
		var awning := F.shape(camp,BoxMesh.new(),Vector3(side*0.64,0.95,0),Vector3(2.39,0.065,2.9),cloth)
		awning.rotation.z = -side*0.98
		F.beam(camp,Vector3(side*1.3,0.01,-1.45),Vector3(side*1.3,0.01,1.45),0.05,0.05,gold)
	F.beam(camp,Vector3(0,1.97,-1.67),Vector3(0,1.97,1.67),0.078,0.078,TIMBER)
	lamp(camp,Vector3(0,1.51,1.58),AMBER)
	add_sign(Vector3(-31.2,0,-47.9),"隐铃营 · 玉牒",AMBER)

func shelter() -> void:
	var rest := F.pivot(deck_root,Land.grounded(CAMP+Vector3(-0.7,0,4.5)))
	F.beam(rest,Vector3(0,-0.23,0),Vector3(0,0.16,0),1.95,1.82,STONE,9)
	for n in range(9):
		var a := TAU*n/9.0
		var direction := Vector3(cos(a),0,sin(a))
		F.oval(rest,direction*0.97+Vector3.UP*0.20,Vector3(0.26,0.19,0.30),STONE).rotation.y = a
		F.beam(rest,direction*0.82+Vector3.UP*0.15,Vector3.UP*0.58,0.075,0.06,TIMBER,5)
	for i in range(4):
		var flame := glow(rest,Vector3((i-1.5)*0.15,0.52+i*0.07,0),Vector3(0.22,0.32,0.20),AMBER.lerp(Color("#ed6745"),i/4.0),0.9)
		lanterns.append(flame)
	var light := OmniLight3D.new()
	light.position = Vector3.UP*1.0
	light.omni_range = 5.8
	light.light_energy = 1.7
	light.light_color = AMBER
	rest.add_child(light)
	for side in [-1.0,1.0]:
		var seat := Land.grounded(CAMP+Vector3(side*2.85-0.7,0,4.5))-rest.position
		F.beam(rest,seat+Vector3(0,0.25,-0.7),seat+Vector3(0,0.25,0.7),0.27,0.25,TIMBER,7)
		flag(rest.position+seat,JADE)

	var awning := F.pivot(deck_root,Land.grounded(CAMP+Vector3(5.5,0,2.0)))
	var corner_heights := PackedFloat32Array([2.8,2.2,2.0,2.65])
	var corners := [Vector3(-1.8,0,1.8),Vector3(1.8,0,1.8),Vector3(1.8,0,-1.8),Vector3(-1.8,0,-1.8)]
	for i in range(4):
		var corner: Vector3 = corners[i]
		var bottom := Land.grounded(awning.position+corner)-awning.position
		var top := corner+Vector3.UP*corner_heights[i]
		F.beam(awning,bottom,top+Vector3.UP*0.15,0.085,0.047,TIMBER,6)
		corners[i] = top
	var sail := SurfaceTool.new()
	sail.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(0,2.12,0)
	for i in range(4):
		var next := (i+1)%4
		sail.add_vertex(corners[i])
		sail.add_vertex(corners[next])
		sail.add_vertex(center)
		F.beam(awning,corners[i],corners[next],0.025,0.025,AMBER.darkened(0.24),6)
	sail.generate_normals()
	var canvas := F.shape(awning,sail.commit(),Vector3.ZERO,Vector3.ONE,Color("#568783"))
	var textile := F.material(Color("#568783")).duplicate() as StandardMaterial3D
	textile.cull_mode = BaseMaterial3D.CULL_DISABLED
	canvas.material_override = textile
	for i in range(3):
		var pot := Land.grounded(awning.position+Vector3(0.95,0,0.92-i*0.6))-awning.position
		F.oval(awning,pot+Vector3.UP*0.28,Vector3(0.25,0.35,0.26),Color("#bf8a63").darkened(i*0.12))
		F.beam(awning,pot+Vector3.UP*0.54,pot+Vector3.UP*0.63,0.15,0.17,Color("#825951"),6)

func look_out(world: Node3D, beast: Node3D, floor_pos: Vector3, delta: float) -> void:
	if beast.id >= 8 or beast.hp < float(beast.HEALTH[beast.kind])-0.99 or beast.move_age >= 0 or beast.stagger > 0:
		return
	var to_player := (floor_pos-beast.position).slide(Vector3.UP)
	var distance := to_player.length()
	if distance < 8.8 and beast.kind != 2 and to_player.length_squared() > 0.1:
		world.combat.turn(beast,world.heading(to_player),delta*(1.7 if beast.kind == 0 else 0.69))
	if distance < 6.0:
		return
	var day: float = world.t+beast.id*2.4
	var offset := Vector3.ZERO
	match beast.kind:
		0:
			var sweep := sin(day*0.44)
			offset = Vector3(sweep*1.58,0,-smoothstep(-0.75,0.2,sweep)*1.6)
		1:
			offset = Vector3(sin(day*0.24)*2.35,0,cos(day*0.24)*2.25)
		2:
			offset = Vector3(sin(day*0.15)*1.45,0,0)
	beast.home = Land.grounded(world.SPAWNS[beast.id]+offset)

func update(world: Node3D, from: Vector3, at: Vector3, delta: float) -> void:
	caption_time = maxf(0.0,caption_time-delta)
	# Reveal scales the existing wisp, including after a companion or region change.
	guide.update(world,delta)
	var reveal := guide.available(world)
	if world.trails != null:
		world.trails.set_trace_highlight(reveal)
	for i in range(trace_nodes.size()):
		var pulse: float = 1.8+0.25*sin(world.t*4.0+i) if reveal and TRACES[i].z < guide.SOUTH and not trail_notes.has(i) else 1.0
		trace_nodes[i].scale = TRACE_SIZE*pulse
		trace_nodes[i].visible = not trail_notes.has(i) and (i != 5 or opened_stone)
		trace_nodes[i].position.y = 0.89+sin(world.t*2.4+i)*0.15
	for signpost in signs:
		signpost.visible = Space.flat(at-signpost.position).length_squared() < 185.0
	for i in range(flags.size()):
		flags[i].rotation.y = sin(world.t*1.8+i*0.7)*0.48-0.28
	for i in range(lanterns.size()):
		lanterns[i].scale.y = 1.0+sin(world.t*3.5+i*1.5)*0.10
	stone.visible = not opened_stone
	if world.mounted and world.active == 0 and not rode_fox:
		rode_fox = true
		playtest.emit("chapter_milestone",{"id":"first_fox_ride"})
		show("烛尾狐踏上旧山道。跟着暖灯去赤叶坡。",3.3)
	if from.z >= -31.0 and at.z < -31.0 and absf(at.x-Routes.EMBER_GAP.x) < 1.25 and world.mounted and world.active == 0:
		record_route(1,"余烬窄径 · 烛尾狐穿过山脊")
	if from.z >= -34 and at.z < -34 and absf(at.x-FOOT_GATE.x) < 4.25:
		record_route(2,"渡谷旧道 · 沿旧铃越过山脊")
	if from.z >= -69.0 and at.z < -69.0 and Routes.in_crosswind(at) and world.mounted and world.active == 1:
		record_route(4,"迎风坡 · 听岚鹿踏风而上")
	if from.z >= -69.0 and at.z < -69.0 and absf(at.x-LOWER_PATH.x) < 5.0:
		record_route(8,"下风石道 · 从山脊背风面登门")
	if world.seals.has(2) and not departure and at.z < -60:
		departure = true
		playtest.emit("chapter_milestone",{"id":"left_tinglan"})
		world.play_sound("bond",Land.grounded(CAMP))
		if caption_time <= 0.0:
			show("灯火留在身后。石柱间就是归墟。",4.5)

func record_route(bit: int, line: String) -> void:
	if taken_routes & bit:
		return
	taken_routes |= bit
	playtest.emit("route_taken",{"id":bit,"name":line})
	show(line,3.6)
	print("SLICE ROUTE %d" % bit)

func constrain_stone(from: Vector3, next: Vector3, padding := Space.WALK_RADIUS) -> Vector3:
	if opened_stone:
		return next
	var side := signf(from.z-STONE_GATE.z)
	if side == 0.0:
		side = 1.0
	var edge := STONE_GATE.z+side*(STONE_HALF_DEPTH+padding)
	if absf(from.z-STONE_GATE.z) < STONE_HALF_DEPTH+padding:
		edge = from.z
	if (from.z-edge)*side >= 0.0 and (next.z-edge)*side < 0.0:
		var crossing_x := lerpf(from.x,next.x,(edge-from.z)/(next.z-from.z))
		if absf(crossing_x-STONE_GATE.x) < STONE_HALF_WIDTH+padding:
			next.z = edge
	return next

func boarding_lane_clear(from: Vector3, to: Vector3) -> bool:
	return Space.flat(constrain_stone(from,to)-to).length_squared() < 0.02

func near_stone(at: Vector3) -> bool:
	var floor := Land.grounded(at)
	return not opened_stone and Space.flat(floor-STONE_GATE).length_squared() <= 28.0 and absf(floor.y-Land.grounded(STONE_GATE).y) < 2.1

# Eligibility belongs to ExploreActions; a spent gate can never pay out twice.
func break_stone(world: Node3D) -> bool:
	if opened_stone:
		return false
	opened_stone = true
	stone.hide()
	playtest.emit("stone_result",{"status":"opened"})
	var at := Land.grounded(STONE_GATE)
	world.play_sound("stone_slam",at)
	world.effect(at,Color("#b6a0c6"),3.0,0.70)
	show("石隙已开，隐铃营里藏有巡山玉牒。",5.4)
	world.notify("封铃石隙已开启 · 前往隐铃营察看玉牒",3.5)
	print("SLICE STONE OPEN")
	return true

func nearest_trace(at: Vector3) -> int:
	for i in range(TRACES.size()):
		if (i != 5 or opened_stone) and not trail_notes.has(i) and Space.flat(TRACES[i]-at).length_squared() < 5.3:
			return i
	return -1

func collect(world: Node3D, index: int) -> void:
	trail_notes[index] = true
	var yield_text := reward(world,index)
	playtest.emit("trace",{"index":index,"fruit":world.fruit,"tokens":world.tokens})
	world.play_sound("bond",Land.grounded(TRACES[index]))
	world.notify(TRACE_TEXT[index]+" "+yield_text,5.6)
	print("SLICE TRACE %d" % index)

func reward(world: Node3D, index: int) -> String:
	match index:
		1:
			world.fruit += 2
			return "获得灵果 ×2"
		2:
			world.tokens += 2
			return "获得契印 ×2"
		3:
			world.fruit += 3
			return "获得灵果 ×3"
		5:
			world.fruit += 2
			world.tokens += 2
			return "获得灵果 ×2、契印 ×2"
		6, 8, 10:
			world.fruit += 2
			return "获得灵果 ×2"
		7, 9:
			world.tokens += 2
			return "获得契印 ×2"
		11:
			world.fruit += 3
			world.tokens += 3
			return "获得灵果 ×3、契印 ×3"
	world.fruit += 1
	return "获得灵果 ×1"

func show(line: String, duration: float) -> void:
	caption = line
	caption_time = duration

func objective(world: Node3D) -> Array:
	if not world.party.has(0) and not world.victory:
		var at: Vector3 = world.SPAWNS[0]
		if is_instance_valid(world.target) and world.target.kind == 0:
			at = world.target.position
		return ["沿焦痕寻访烛尾狐",at]
	if world.victory:
		if world.seals.has(3) and world.expedition != null:
			return world.expedition.objective(world)
		return ["雾谷之旅已完成" if world.seals.has(3) else "点亮归墟门，回望来路",Land.SHRINES[3]]
	if world.seals.has(2):
		return ["穿过山口，挑战归墟守兽",Land.SHRINES[3]]
	if not rode_fox and world.active == 0 and world.player.position.z > -18.0:
		return ["R  骑上烛尾狐，试走旧山道",FORK]
	var at: Vector3 = world.player.position
	if at.z > -22.0:
		return ["循暖灯到赤叶坡岔口",FORK]
	if at.z > -34.0 and (taken_routes & 3) == 0:
		return ["挑一条路：余烬窄径 / 渡谷旧道",Routes.EMBER_GAP if world.mounted and world.active == 0 else FOOT_GATE]
	return ["到听岚台驿火休整",CAMP]

func pack() -> Dictionary:
	return {"notes":trail_notes.keys(),"routes":taken_routes,"rode_fox":rode_fox,"opened_stone":opened_stone}

func restore(data: Variant) -> void:
	guide.stop()
	if not data is Dictionary:
		data = {}
	trail_notes.clear()
	var notes: Variant = data.get("notes",[])
	if notes is Array:
		for note in notes:
			if (note is int or note is float) and int(note) in range(TRACES.size()):
				trail_notes[int(note)] = true
	taken_routes = int(data.get("routes",0)) & 15
	rode_fox = data.get("rode_fox",false) == true
	opened_stone = data.get("opened_stone",false) == true
	if is_instance_valid(stone):
		stone.visible = not opened_stone
