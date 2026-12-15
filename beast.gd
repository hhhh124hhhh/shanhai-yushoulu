extends Node3D

const F = preload("res://forms.gd")
const Fox = preload("res://candle_fox.gd")
const Production = preload("res://production_assets.gd")
const Steps = preload("res://ground_steps.gd")
const STEP_LENGTH := [0.0,2.34,2.30,2.72,1.65,2.22]
const STEP_LIFT := [0.0,0.34,0.25,0.32,0.15,0.23]
const STEP_SUPPORT := [0.0,0.61,0.67,0.58,0.79,0.70]
const BO_STEPS: Array[float] = [0.04,0.57,0.23,0.76]
const SHELL_STEPS: Array[float] = [0.04,0.55,0.32,0.82]
const BAI_STEPS: Array[float] = [0.03,0.55,0.43,0.12]
var framing_meshes: Array[Node] = []
var production_pose: Dictionary = {}
const Herd = preload("res://herd_model.gd")
var herd: Herd
const NAMES = ["烛尾狐", "听岚鹿", "裂碑狰", "丹鬃驳", "鉴渊旋龟", "建木白泽"]
const TITLES = ["青丘 · 离火", "敖岸 · 风翎", "章莪 · 玄岩", "中曲 · 食虎", "怪水 · 玄甲", "东望 · 通晓"]
const LORE = ["取意青丘九尾狐。焰尾照夜，领旅人渡迷谷。", "取意夫诸。四角如枝，角间风声能辨山雨。", "取意章莪之狰。五尾一角，其吼如击石。", "取意中曲之驳。白身黑尾，独角能御虎豹；结契后杖击更重。", "取意怪水旋龟。鸟首虺尾，玄甲藏潮；同行可减免伤害。", "取意白泽通晓万物。金瞳识灵，能映出附近未察的兽迹。"]
const COLORS = [Color("#ff9a55"), Color("#a6fff0"), Color("#e0674a"), Color("#f2ddbd"), Color("#5fc4aa"), Color("#f1d58a")]
const HEALTH = [70.0, 95.0, 185.0, 125.0, 150.0, 235.0]
const DEER_STEPS: Array[float] = [0.0,0.50,0.53,0.03]
const ZHENG_STEPS: Array[float] = [0.0,0.28,0.52,0.79]

var kind := 0
var id := 0
var hp := 70.0
var home := Vector3.ZERO
var phase := 0.0
var cooldown := 0.0
var windup := 0.0
var hit := 0.0
var seen := false
var owned := false
var rig: Node3D
var head: Node3D
var legs: Array[Node3D] = []
var tails: Array[Node3D] = []
var moving := 0.0
var lunge := 0.0
var gait := 0.0
var fox: Fox
var bank := 0.0
var slope := 0.0
var recovery := 0.0
var ember_mark := 0.0
var knees: Array[Node3D] = []
var saddle: Node3D
var dorsal_folds: Array[Node3D] = []
var move_age := -1.0
var move_phase := 0.0
var move_from := Vector3.ZERO
var move_end := Vector3.ZERO
var move_target: Node3D
var move_impact := false
var move_hit := false
var stagger := 0.0
var impulse := Vector3.ZERO
var hit_from := 0.0
var pose_hold := 0.0
var pending_pose_hold := 0.0
var guard_style := -1
var guard_pose := 0.0
var contact_recoil := 0.0
var recoil_axis := Vector3.ZERO
var brace_pose := 0.0
var tail_focus := 0.0
var autonomous_move := false
var attention := 0.0
var vigilance := 0.0
var yield_pose := 0.0
var stepper := Steps.new()
var foot_neutral: Array[Vector3] = []
var landing_load := 0.0
var flight := 0.0
var turn_lean := 0.0
var drive := 0.0
var transient_load := 0.0
var wild_intent := "roam"
var wild_notice := 0.0
var wild_engaged := false
var wild_provoked := false
var wild_committed := false
var wild_memory := 0.0
var wild_known := Vector3.ZERO
var wild_last_hp := INF
var wild_turn := 0.0
var wild_side := 1.0
var wild_blocked := 0.0
var wild_escape := 0.0
var wild_chain := 0
var wild_close_push := false
var hp_bar_root: Node3D
var hp_bar_fill: MeshInstance3D
var hp_bar_fill_mat: StandardMaterial3D
var hp_bar_bg_mat: StandardMaterial3D
var hp_bar_tick: MeshInstance3D
var hp_bar_tick_mat: StandardMaterial3D
var hp_bar_hold := 0.0
var hp_bar_alpha := 0.0

func build(species: int, companion := false) -> void:
	kind = species
	hp = HEALTH[kind]
	owned = companion
	rig = F.pivot(self, Vector3.ZERO)
	if kind == 0:
		fox = Fox.new()
		rig.add_child(fox)
		fox.build(companion)
		if not companion:
			add_hp_bar(2.05)
		return
	if kind in [1,2,3,5]:
		herd=Herd.new()
		if herd.attach(self):
			if companion: add_tack()
			else: add_hp_bar(Herd.HEIGHT[kind]+1.35)
			return
		herd=null # Non-destructive fallback when working before asset import.
	# The stone beast used to be lilac, which read as a plush toy instead of the
	# duel boss. Basalt body, raw-stone underside, cinnabar accents.
	var fur: Color = [Color("#d04f2b"),Color("#237577"),Color("#343a3e"),Color("#a59a87"),Color("#315c58"),Color("#d6c48e")][kind]
	var pale: Color = [Color("#ffdfaf"),Color("#e4ffe5"),Color("#a89684"),Color("#efe1c5"),Color("#85b9a0"),Color("#fff1c9")][kind]
	var dark: Color = [Color("#4a2632"),Color("#234350"),Color("#20242a"),Color("#252c36"),Color("#173b3c"),Color("#65533c")][kind]
	var gold: Color = COLORS[kind]
	if kind == 2 and owned:
		fur = Color("#243e4e")
		pale = Color("#698f92")
		dark = Color("#17282d")
		gold = Color("#e8b976")
	var tall: float = [1.23,1.53,1.36,1.42,1.02,1.58][kind]
	# The stone beast inherits the fox's cartoon head proportions, which read as a
	# plush toy at fighting distance. Narrow skull, muzzle and cheeks for it only;
	# nothing here is used by the combat solver.
	var slim: float = 0.80 if kind == 2 else 1.0
	F.oval(rig, Vector3(0,tall,0), Vector3(0.61,0.54,1.03), fur)
	F.oval(rig, Vector3(0,tall,-0.59), Vector3(0.62,0.67,0.59), fur)
	F.oval(rig, Vector3(0,tall-0.24,-0.77), Vector3(0.47,0.41,0.49), pale)
	F.oval(rig, Vector3(0,tall+0.24,-0.77), Vector3(0.47,0.7 if kind == 1 else 0.48,0.43), fur)
	head = F.pivot(rig, Vector3(0,tall+(0.94 if kind == 1 else 0.61),-0.88))
	F.oval(head, Vector3(0,0,-0.13), Vector3(0.53*slim,0.4,0.52), fur)
	F.oval(head, Vector3(0,-0.14,-0.53), Vector3(0.32*slim,0.23,0.45), pale)
	F.oval(head, Vector3(0,-0.10,-0.91), Vector3(0.15,0.11,0.13), dark)
	F.oval(head, Vector3(0,0.26,-0.46), Vector3(0.10,0.16,0.08), gold)
	for side in [-1.0,1.0]:
		F.oval(head, Vector3(0.43*side*slim,-0.13,-0.36), Vector3(0.15*slim,0.18,0.29), pale)
		F.oval(head, Vector3(0.40*side,0.10,-0.46), Vector3(0.15,0.105,0.12), dark)
		# Angled brows give the guardian and deer different expressions at a distance.
		var brow := F.oval(head,Vector3(0.36*side*slim,0.205,-0.445),Vector3(0.143,0.033,0.047),gold if kind in [2,5] else pale)
		brow.rotation.y = -side*0.56
		brow.rotation.z = side*(0.41 if kind == 2 else 0.13)
		F.oval(head, Vector3(0.45*side,0.113,-0.52), Vector3(0.067,0.072,0.063), gold)
		F.oval(head, Vector3(0.479*side,0.108,-0.566),Vector3(0.032,0.052,0.034),Color("#161927"))
		F.oval(head, Vector3(0.478*side,0.139,-0.594), Vector3(0.018,0.018,0.017), Color.WHITE)
		var ear := F.oval(head, Vector3(side*0.41,0.43,0.05), Vector3(0.14,0.38 if kind == 0 else 0.22,0.13), dark)
		ear.rotation.z = -side*0.47
		F.oval(head, Vector3(side*0.46,0.47,-0.053), Vector3(0.07,0.17,0.046), pale).rotation.z = -side*0.47
		if kind == 1:
			# Leaf-shaped ears and a tapered tine beyond the existing antler branches.
			F.oval(head,Vector3(side*.571,.375,.082),Vector3(.105,.34,.113),fur).rotation.z = -side*1.02
			for offset in [0.0,0.29]:
				var base := Vector3(side*(0.21+offset*0.5),0.23,offset)
				F.arc(head,[base,base+Vector3(side*0.18,0.38,0.11),base+Vector3(side*0.35,0.72,0.22),base+Vector3(side*0.33,1.11,0.28)],0.092,gold)
				F.arc(head,[base+Vector3(side*0.21,0.42,0.12),base+Vector3(side*0.51,0.59,0.04),base+Vector3(side*0.58,0.82,-0.11)],0.059,pale)
				F.beam(head,base+Vector3(side*.33,1.11,.28),base+Vector3(side*.26,1.34,.37),.052,.004,gold,9)
		if kind == 3:
			for strand in range(3):
				var strand_mesh := F.oval(head,Vector3(side*.18,.32-strand*.17,.30+strand*.108),Vector3(.105,.26,.29),Color("#833f30"))
				strand_mesh.rotation.x = -.7
				if companion: dorsal_folds.append(strand_mesh)
		if kind == 4:
			F.oval(head,Vector3(side*.39,.22,-.295),Vector3(.217,.081,.207),dark).rotation.z = side*.23
		for rear in [-1.0,1.0]:
			var leg := F.pivot(rig, Vector3(0.37*side,tall-0.10,rear*0.60))
			var length := tall-0.18
			F.oval(leg, Vector3(0,-length*0.29,0), Vector3(0.22,0.41,0.25),fur)
			var knee := F.pivot(leg,Vector3(0,-length*0.42,0.10))
			F.beam(knee,Vector3(0,-length*0.57,-0.13),Vector3.ZERO,0.094,0.153,dark,12)
			F.oval(knee,Vector3(0,-length*0.58,-0.16),Vector3(0.15,0.12,0.23),dark)
			foot_neutral.append(leg.position+Vector3(0,-leg.position.y+0.105,-0.055))
			knees.append(knee)
			legs.append(leg)
		for i in range(3):
			F.oval(rig,Vector3(side*(0.54-i*0.023),tall+0.22-i*0.13,0.16+i*0.23),Vector3(0.07,0.083,0.16),gold)
	if kind == 2:
		# A wide centred cone read as a party hat once the accent turned cinnabar.
		# A narrower horn raked forward keeps the single-horn silhouette.
		F.arc(head,[Vector3(0,0.24,-0.50),Vector3(0,0.57,-0.72),Vector3(0,0.84,-0.90)],0.10,gold)
	elif kind == 3:
		F.beam(head,Vector3(0,.24,-.46),Vector3(0,.55,-.64),.154,.088,dark,10)
		F.beam(head,Vector3(0,.55,-.64),Vector3(0,.92,-.88),.09,.005,gold,10)
	elif kind == 5:
		F.arc(head,[Vector3(0,0.25,-0.46),Vector3(0,0.57,-0.48),Vector3(0,0.76,-0.23)],0.15,gold)
	if kind in [2,3,5]:
		# Tapered dorsal plates, a swept mane and a layered ruff, respectively.
		for i in range(5):
			var base_z := -0.55+i*0.27
			if kind == 2:
				var fold := F.beam(rig,Vector3(0,tall+0.37,base_z),Vector3(0,tall+1.04-i*0.085,base_z+0.31),0.214,0.038,pale,5)
				if companion and i < 4: dorsal_folds.append(fold)
			elif kind == 3:
				var fold := F.oval(rig,Vector3(0,tall+0.80-i*0.071,base_z-0.04),Vector3(0.145,0.42-i*0.044,0.15),dark)
				fold.rotation.x = 0.86
				if companion and i < 4: dorsal_folds.append(fold)
			else:
				var fold := F.oval(rig,Vector3(0,tall+0.69-i*0.035,base_z),Vector3(0.222,0.38,0.218),pale)
				fold.rotation.x = 0.92
				if companion and i < 4: dorsal_folds.append(fold)
		if kind == 5:
			for side in [-1.0,1.0]:
				for i in 3:
					F.oval(head,Vector3(side*(0.47+0.045*i),0.09-0.18*i,-0.04),Vector3(0.156,0.18,0.43),pale).rotation.z = -side*0.5

	if kind == 4:
		F.oval(rig,Vector3(0,tall+0.19,0.16),Vector3(0.98,0.16,1.21),gold.darkened(0.32))
		F.oval(rig,Vector3(0,tall+0.28,0.16),Vector3(0.96,0.49,1.16),dark)
		for i in range(7):
			var a := TAU*i/7.0
			F.oval(rig,Vector3(cos(a)*0.48,tall+0.655,sin(a)*0.57+0.12),Vector3(0.28,0.08,0.31),gold.darkened(0.25))
	if kind == 5:
		for side in [-1.0,1.0]:
			F.arc(head,[Vector3(side*0.3,0.2,0),Vector3(side*0.65,0.75,0.1),Vector3(side*0.82,1.2,0.3)],0.12,gold)
			F.beam(head,Vector3(side*0.82,1.2,0.3),Vector3(side*0.71,1.43,0.44),0.061,0.006,gold,10)
			F.arc(head,[Vector3(side*0.2,-0.20,-0.68),Vector3(side*0.51,-0.31,-0.72),Vector3(side*0.78,-0.27,-0.6),Vector3(side*0.93,-0.09,-0.33)],0.038,pale)
	var tail_count: int = [9,1,5,1,1,3][kind]
	for i in range(tail_count):
		var spread := i-(tail_count-1)*0.5
		var tail := F.pivot(rig,Vector3(spread*0.065,tall+0.07,0.77))
		tail.rotation.y = -spread*0.18
		var length: float = [2.45,0.78,1.94,1.45,1.05,2.1][kind]-absf(spread)*0.13
		var lift := 0.65+0.20*(1+cos(i*1.8))
		if kind == 4:
			lift = -0.41
		if kind == 2:
			tail.rotation.y = -spread*0.115
			lift = 0.26+0.27*(1.0-absf(spread)*0.32)
		elif kind == 5 and not companion:
			# Fold the fan along the spine so the outer tails can follow a sidestep.
			tail.rotation.y = -spread*0.13
			length = 1.62-absf(spread)*0.17
			lift = 0.42+0.15*(1.0-absf(spread))
		var compact_tail := kind == 2 or (kind == 5 and not companion)
		var tip := Vector3(0,lift+(0.37 if compact_tail else 0.66),length)
		if compact_tail:
			tail.set_meta(&"silhouette_tip",tip)
		F.arc(tail,[Vector3.ZERO,Vector3(0,0.02,length*0.28),Vector3(0,lift*0.45,length*0.60),Vector3(0,lift,length*0.86),tip],0.27 if kind == 0 else 0.21,fur)
		F.oval(tail, tip+Vector3(0,-0.22,-0.15),Vector3(0.114,0.32,0.14),gold).rotation.x = 0.58
		tails.append(tail)
	scale = Vector3.ONE * [1.12,1.26,1.53,1.34,1.28,1.48][kind]
	# Seat height and how far back the rider sits are per species: the deer carries
	# its antlers straight over the shoulders, so its saddle moves back and up,
	# while the shelled turtle needs the rider clear of the carapace ridge.
	var seat_height: float = [0.51,0.63,0.53,0.54,0.62,0.55][kind]
	var seat_back: float = [0.02,0.17,0.05,0.07,0.03,0.11][kind]
	if kind == 4:
		production_pose = Production.drivers(rig)
	saddle = F.pivot(rig,Vector3(0,tall+seat_height,seat_back))
	if kind == 4:
		saddle.name = "RideAnchor"
	if companion:
		add_tack()
	else:
		add_hp_bar(tall+1.35)

func add_hp_bar(height: float) -> void:
	hp_bar_root = Node3D.new()
	hp_bar_root.position = Vector3(0,height,0)
	hp_bar_root.scale = Vector3.ONE / maxf(scale.x, 1.0)
	hp_bar_root.visible = false
	add_child(hp_bar_root)
	var bg := MeshInstance3D.new()
	var bg_mesh := QuadMesh.new()
	bg_mesh.size = Vector2(1.26,0.13)
	bg.mesh = bg_mesh
	hp_bar_bg_mat = StandardMaterial3D.new()
	hp_bar_bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hp_bar_bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hp_bar_bg_mat.albedo_color = Color(0.07,0.09,0.11,0.0)
	hp_bar_bg_mat.render_priority = 2
	bg.material_override = hp_bar_bg_mat
	hp_bar_root.add_child(bg)
	hp_bar_fill = MeshInstance3D.new()
	var fill_mesh := QuadMesh.new()
	fill_mesh.size = Vector2(1.18,0.08)
	hp_bar_fill.mesh = fill_mesh
	hp_bar_fill.position = Vector3(0,0,0.004)
	hp_bar_fill_mat = StandardMaterial3D.new()
	hp_bar_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hp_bar_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hp_bar_fill_mat.albedo_color = Color("#e0674a")
	hp_bar_fill_mat.render_priority = 3
	hp_bar_fill.material_override = hp_bar_fill_mat
	hp_bar_root.add_child(hp_bar_fill)
	if id != 8:
		hp_bar_tick = MeshInstance3D.new()
		var tick_mesh := QuadMesh.new()
		tick_mesh.size = Vector2(0.03,0.11)
		hp_bar_tick.mesh = tick_mesh
		hp_bar_tick.position = Vector3(-0.59+1.18*0.43,0,0.008)
		hp_bar_tick_mat = StandardMaterial3D.new()
		hp_bar_tick_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hp_bar_tick_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hp_bar_tick_mat.albedo_color = Color(1.0,0.96,0.82,0.0)
		hp_bar_tick_mat.render_priority = 4
		hp_bar_tick.material_override = hp_bar_tick_mat
		hp_bar_root.add_child(hp_bar_tick)

func rest_wild() -> void:
	hp = HEALTH[kind]
	owned = false
	cooldown = 0.0
	windup = 0.0
	hit = 0.0
	moving = 0.0
	lunge = 0.0
	gait = 0.0
	recovery = 0.0
	ember_mark = 0.0
	move_age = -1.0
	move_impact = false
	move_hit = false
	stagger = 0.0
	impulse = Vector3.ZERO
	attention = 0.0
	vigilance = 0.0
	wild_intent = "roam"
	wild_notice = 0.0
	wild_engaged = false
	wild_provoked = false
	wild_committed = false
	wild_memory = 0.0
	wild_known = Vector3.ZERO
	wild_last_hp = hp
	wild_turn = 0.0
	wild_blocked = 0.0
	wild_escape = 0.0
	wild_chain = 0
	wild_close_push = false
	hp_bar_hold = 0.0
	hp_bar_alpha = 0.0
	if is_instance_valid(hp_bar_root):
		hp_bar_root.visible = false

func update_hp_bar(delta: float) -> void:
	if not is_instance_valid(hp_bar_root) or owned:
		return
	hp_bar_hold = maxf(0.0,hp_bar_hold-delta)
	var max_hp: float = HEALTH[kind]
	var ratio := clampf(hp/maxf(max_hp,1.0),0.0,1.0)
	var damaged := hp < max_hp-0.5
	var active := hp > 0.0 and (damaged or wild_engaged or windup > 0.0 or ember_mark > 0.0 or hp_bar_hold > 0.0)
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam != null and global_position.distance_squared_to(cam.global_position) > 784.0:
		active = false
	hp_bar_alpha = move_toward(hp_bar_alpha,1.0 if active else 0.0,delta*(8.0 if active else 2.5))
	hp_bar_root.visible = hp_bar_alpha > 0.02
	if not hp_bar_root.visible:
		return
	if cam != null:
		hp_bar_root.global_basis = cam.global_basis
	hp_bar_fill.scale.x = maxf(ratio,0.001)
	hp_bar_fill.position.x = -0.59*(1.0-ratio)
	var bar_color := Color("#e7a766") if id == 8 else (Color("#64e2b8") if ratio <= 0.43 else Color("#e0674a"))
	bar_color.a = hp_bar_alpha
	hp_bar_fill_mat.albedo_color = bar_color
	hp_bar_bg_mat.albedo_color = Color(0.07,0.09,0.11,0.80*hp_bar_alpha)
	if is_instance_valid(hp_bar_tick_mat):
		hp_bar_tick.visible = id != 8
		hp_bar_tick_mat.albedo_color = Color(1.0,0.96,0.82,0.85*hp_bar_alpha)

func add_tack() -> void:
	framing_meshes.clear()
	if herd!=null:
		herd.tack(self)
		return
	if is_instance_valid(fox):
		fox.add_tack(fox.socket)
		return
	if kind == 4:
		preload("res://saddle_cloth.gd").mount(saddle,false)
		return
	var leather := Color("#32313a")
	var brass := Color("#d99b60")
	F.oval(saddle,Vector3(0,-0.075,0),Vector3(0.56,0.10,0.47),brass)
	F.oval(saddle,Vector3(0,-0.015,-0.02),Vector3(0.48,0.088,0.43),leather)
	for side in [-1.0,1.0]:
		F.arc(saddle,[Vector3(side*0.31,-0.03,-0.24),Vector3(side*0.37,0.06,-0.61),Vector3(side*0.30,0.18,-0.94)],0.025,leather).set_meta(&"rider_replaced",true)

func camera_parts() -> Array[Node]:
	if framing_meshes.is_empty():
		framing_meshes = find_children("*","MeshInstance3D",true,false)
		if not production_pose.is_empty():
			framing_meshes = framing_meshes.filter(func(mesh: Node) -> bool: return (mesh as MeshInstance3D).visible)
	return framing_meshes

func animate(delta: float) -> void:
	update_hp_bar(delta)
	stepper.sample(self,delta)
	if pose_hold > 0.0:
		pose_hold = maxf(0.0,pose_hold-delta)
		return
	phase += delta
	var speed := stepper.velocity.length()
	gait += delta*minf(15.0,speed*1.64)
	var stride := clampf(speed*0.19,0,0.82)
	var local_acceleration := global_basis.orthonormalized().inverse()*stepper.acceleration
	drive = lerpf(drive,clampf(-local_acceleration.z*0.013,-0.29,0.25),1.0-exp(-delta*13.0))
	turn_lean = lerpf(turn_lean,clampf(-stepper.turn_rate*speed*0.015,-0.28,0.28),1.0-exp(-delta*13.0))
	transient_load = landing_load
	landing_load = move_toward(landing_load,0.0,delta*3.9)
	var mirrored := signf(hit_from) if absf(hit_from) > 0.06 else 1.0
	var recoil_amount := contact_recoil
	contact_recoil = move_toward(contact_recoil,0.0,delta*2.55)
	brace_pose = move_toward(brace_pose,0.0,delta*1.95)
	rig.position.x = recoil_axis.x*recoil_amount*0.23
	rig.position.z = recoil_axis.z*recoil_amount*0.26
	if not owned and id != 8 and wild_intent != "roam":
		var attentive := wild_intent in ["watch","brace","pursue","flank","search"]
		vigilance = move_toward(vigilance,0.68 if attentive else 0.0,delta*3.0)
		attention = move_toward(attention,wild_turn*0.36 if attentive else 0.0,delta*3.0)
		wild_turn = move_toward(wild_turn,0.0,delta*4.2)
	var anticipation := move_phase if move_phase >= 0.0 else 0.0
	var follow_through := -move_phase if move_phase < 0.0 else 0.0
	if is_instance_valid(fox):
		fox.tail_focus = maxf(tail_focus,yield_pose*0.93)
		fox.attention = attention
		fox.vigilance = vigilance
		fox.pose(phase,gait,stride,anticipation*0.80,follow_through,hit*hit_from,slope,bank+turn_lean,drive,flight,transient_load)
		fox.plant_on_ground(stepper,self,delta,flight,maxf(anticipation,follow_through))
		hit = move_toward(hit,0,delta*3.8)
		lunge = move_toward(lunge,0,delta*3.6)
		return
	var deer := kind == 1
	var lift := anticipation*(0.34 if deer else 0.51)-follow_through*(0.03 if deer else 0.28)
	if guard_style == 0:
		lift = -anticipation*0.34-follow_through*0.16
	elif guard_style == 1:
		lift = anticipation*0.12-follow_through*0.14
	rig.position.y = -guard_pose+sin(phase*2.5)*0.024+absf(sin(gait))*stride*0.08+lift
	rig.rotation.x = slope+anticipation*(0.21 if deer else 0.38)-follow_through*(0.10 if deer else 0.24)
	rig.rotation.z = bank+sin(gait)*stride*0.043+hit*hit_from*0.14+mirrored*recoil_amount*0.19
	rig.position.y -= recoil_amount*0.21+brace_pose*0.20+yield_pose*0.17
	rig.rotation.x += recoil_amount*0.18-brace_pose*0.14+yield_pose*0.13
	if deer and owned:
		rig.position.z += anticipation*0.18
		rig.rotation.x -= anticipation*0.14
	elif kind == 2 and owned:
		# Drop the chest over the paws while keeping the horn behind the front collision proxy.
		rig.position.z += anticipation*0.22+follow_through*0.27
		rig.rotation.x = slope+anticipation*0.56-follow_through*0.08
		rig.position.y -= follow_through*0.12
	head.rotation.x = sin(phase*2.9)*0.04+anticipation*(0.29 if deer else -0.25)-follow_through*(0.32 if deer else 0.10)
	head.rotation.y = sin(phase*2.3)*follow_through*0.26 if deer else -hit*hit_from*0.37
	head.rotation.x += recoil_amount*0.35+brace_pose*0.31
	if owned:
		var idle_pose := 1.0-maxf(anticipation,follow_through)
		head.rotation.y += attention*idle_pose*(0.84 if deer else 0.58)
		head.rotation.x -= vigilance*idle_pose*(0.14 if deer else 0.07)
		rig.rotation.z += yield_pose*attention*0.20
	if guard_style == 0:
		rig.rotation.x = slope-anticipation*0.34+flight*0.47-follow_through*0.19
		head.rotation.x = anticipation*0.26-flight*0.22-follow_through*0.20
	elif guard_style == 1:
		rig.rotation.z += anticipation*0.34-follow_through*0.26
		rig.rotation.y = anticipation*0.38-follow_through*0.38
		head.rotation.y = anticipation*0.56-follow_through*0.61
	else:
		rig.rotation.y = 0.0
	if not owned and id != 8:
		head.rotation.y += attention*(1.0-maxf(anticipation,follow_through))
		rig.rotation.z += 0.075*attention
		if wild_committed:
			match kind:
				3:
					rig.position.y -= anticipation*0.38
					rig.rotation.x -= anticipation*0.32
					head.rotation.x += anticipation*0.30-follow_through*0.31
				4:
					rig.position.y -= anticipation*0.57
					rig.rotation.x -= anticipation*0.43
					rig.rotation.y += follow_through*0.52
					head.rotation.x += anticipation*0.48
					if move_from.distance_squared_to(move_end) > 0.05:
						rig.position.z -= follow_through*0.22
						rig.rotation.x += follow_through*0.20
				5:
					rig.position.y -= anticipation*0.39
					rig.rotation.x -= anticipation*0.28
					head.rotation.x += anticipation*0.40-follow_through*0.24
	var body_load := sin(PI*clampf(transient_load,0.0,1.0)*0.78)
	var poise := 1.0-maxf(anticipation,follow_through)
	var breath := sin(phase*(2.15 if kind == 4 else 2.85))*(0.016 if kind == 4 else 0.029)
	rig.position.y += breath*poise*(1.0-stride)
	if not owned and id != 8 and wild_engaged and wild_intent in ["pursue","flank"] and kind in [2,3]:
		rig.position.y -= 0.055*poise
		head.rotation.x += 0.14*poise
	match kind:
		1:
			head.rotation.x -= anticipation*0.23
			rig.position.z += anticipation*0.13-follow_through*0.06
		3:
			rig.position.z += anticipation*0.18-follow_through*0.22
			rig.rotation.x += poise*drive*0.23
		4:
			rig.position.y -= body_load*0.07
			head.rotation.x += breath*1.9
		5:
			head.rotation.x -= anticipation*0.18
			rig.position.z += anticipation*0.20-follow_through*0.11
	rig.position.y += flight*0.53-body_load*(0.17 if deer else 0.27)-absf(drive)*0.14-0.095-stride*(0.052 if deer else 0.085)
	rig.position.z += drive*0.18+(anticipation*0.14 if guard_style == 2 else 0.0)
	rig.rotation.x += drive*0.30+body_load*0.15
	rig.rotation.z += turn_lean+clampf(local_acceleration.x*0.005,-0.085,0.085)
	head.rotation.x -= drive*0.23+body_load*0.10
	for i in range(legs.size()):
		var fore := i%2 == 0
		var step := sin(gait+(PI if i == 1 or i == 2 else 0.0))*stride
		legs[i].rotation.x = step+(anticipation*(0.91 if deer else 0.82)-follow_through*0.37 if fore else -anticipation*0.19)
		knees[i].rotation.x = maxf(0.0,-step)*0.63+(anticipation*(-0.92 if deer else -0.71) if fore else 0.0)
		if kind == 2 and owned and fore:
			var plant := follow_through*(0.48 if i == 0 else 0.67)
			legs[i].rotation.x -= plant
			knees[i].rotation.x += plant*0.52
		if deer and owned:
			legs[i].rotation.x += brace_pose*(0.27 if fore else -0.24)
			knees[i].rotation.x += brace_pose*(0.45 if fore else 0.19)
		if guard_style == 0:
			legs[i].rotation.x = anticipation*(-0.48 if fore else 0.34)+follow_through*(0.63 if fore else -0.35)
			knees[i].rotation.x = anticipation*0.76+follow_through*0.27
			legs[i].rotation.x += flight*(0.65 if fore else -0.58)
			knees[i].rotation.x -= flight*(0.39 if fore else 0.23)
		elif guard_style == 1:
			legs[i].rotation.x = (anticipation-follow_through)*(-0.33 if i < 2 else 0.26)
		elif wild_committed and kind in [3,4,5]:
			# The ring and beam brace through the forefeet while the charge pushes off the hind legs.
			var push := anticipation if kind == 3 else follow_through
			legs[i].rotation.x += push*(-0.24 if fore else 0.23)
			knees[i].rotation.x += push*(0.32 if fore else -0.11)
	place_feet(delta,maxf(anticipation,follow_through))
	for i in range(tails.size()):
		tails[i].rotation.x = sin(phase*3.2+i*0.55)*0.15-stride*0.20-anticipation*0.27
		tails[i].rotation.z = sin(phase*2.1+i*0.52)*0.13+follow_through*0.16-mirrored*recoil_amount*0.32-turn_lean*0.65
		if owned and kind == 2:
			tails[i].rotation.x += (anticipation+follow_through)*0.28+tail_focus*0.18
	if herd!=null:
		herd.animate(self,stride)
	if not production_pose.is_empty():
		var calm := speed < .24 and absf(stepper.turn_rate) < .3 and poise > .97 and hit < .05 and recoil_amount < .05 and flight < .02
		Production.animate(production_pose,self,delta,calm)
	hit = move_toward(hit,0,delta*3.8)
	lunge = move_toward(lunge,0,delta*3.6)
	pose_hold = pending_pose_hold
	pending_pose_hold = 0.0

func place_feet(delta: float, attack_pose: float) -> void:
	var timing := DEER_STEPS if kind == 1 else ZHENG_STEPS
	match kind:
		3: timing = BO_STEPS
		4: timing = SHELL_STEPS
		5: timing = BAI_STEPS
	stepper.place(self,foot_neutral,timing,delta,STEP_LENGTH[kind],STEP_LIFT[kind],STEP_SUPPORT[kind],flight < 0.66)
	var influence := (1.0-smoothstep(0.09,0.65,flight))*lerpf(0.98,0.60,attack_pose)
	influence = maxf(influence,transient_load*0.85)
	for i in stepper.targets.size():
		var hip := legs[i].position
		var upper_rest := knees[i].position
		var lower_rest := Vector3(0,-(hip.y-0.08)*0.58,-0.16)
		var angles := Steps.solve(upper_rest,lower_rest,rig.to_local(stepper.targets[i])-hip,Vector3.FORWARD if i%2 == 0 else Vector3.BACK)
		legs[i].quaternion = legs[i].quaternion.slerp(angles[0],influence)
		knees[i].quaternion = knees[i].quaternion.slerp(angles[1],influence)

func seat() -> Vector3:
	if is_instance_valid(fox):
		return fox.socket.to_global(Vector3(0,1.92,-0.05))
	return saddle.to_global(Vector3.UP*0.063)
