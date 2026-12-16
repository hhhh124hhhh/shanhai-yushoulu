extends Node3D

const F = preload("res://forms.gd")
const Motion = preload("res://combat_motion.gd")
const Steps = preload("res://ground_steps.gd")
const Rig = preload("res://traveler_rig.gd")
const Appearance = preload("res://traveler_appearance.gd")
const Cloth = preload("res://traveler_cloth.gd")
const PlayerModel = preload("res://traveler_model.gd")
var avatar: PlayerModel
const HIT_POSE_SECONDS := 0.22
const STAFF_LENGTH := 1.43
const STAFF_WINDUP := 0.18
const STAFF_CONTACT_END := 0.33
const STAFF_DURATION := 0.62
var upper: Node3D
var head_control: Node3D
var rig: Rig
var arms: Array[Node3D] = []
var legs: Array[Node3D] = []
var scarf: Node3D
var gait := 0.0
var cloth_breath := 0.0
var saddle_offset := Vector3.ZERO
var saddle_slope := 0.0
var saddle_bank := 0.0
var staff: Node3D
var sling: Node3D
var bracer: Node3D
var sling_weight := 0.0
var guard_weight := 0.0
var knees: Array[Node3D] = []
var forearms: Array[Node3D] = []
var saddle_kind := 0

enum StaffStyle { SWING, VAULT, RIPOSTE, RETURN, OVERHEAD, COUNTER }
const STAFF_RATE := [1.0,1.0,1.0,1.17,0.73,1.25]
var staff_style := StaffStyle.SWING
var dodge_weight := 0.0
var mount_weight := 0.0
var impact_weight := 0.0
var impact_direction := 0.0
var vault_landing := 0.0
var hip_pose := Vector3.ZERO
var steps := Steps.new()
var feet: Array[Vector3] = [Vector3(-0.155,0.087,-0.07),Vector3(0.155,0.087,-0.07)]
const STRIDE_TIMING: Array[float] = [0.0,0.50]
var brake_pose := Vector3.ZERO
var evasion_land := 0.0
var last_evade := 0.0
var footfalls := 0
var face_mesh: MeshInstance3D
var hair_mesh: MeshInstance3D
var hanging_hair: Array[MeshInstance3D] = []
var hat: Node3D
var face_detail: Node3D
var side_locks: Array[MeshInstance3D] = []
var eyes: Array[MeshInstance3D] = []
var cloak: MeshInstance3D
var eyes_base: Array[Vector3] = []
var staff_tip: MeshInstance3D
var pike_head: Node3D
var pike_pose := 0.0
var labor_tools := {}
var labor_pose := ""
var labor_time := 0.0
var work_progress := -1.0

func build() -> void:
	var ink := Color("#172e42")
	var blue := Color("#397887")
	var silk := Color("#f0c984")
	var red := Color("#d14a39")
	var face := Color("#d99a74")
	upper = F.pivot(self,Vector3.ZERO)
	F.beam(upper,Vector3(0,0.972,0.010),Vector3(0,1.035,0.010),0.263,0.246,Color("#74503d"),12).scale.z = 0.70
	F.oval(upper,Vector3(0.025,1.003,-0.177),Vector3(0.069,0.043,0.022),silk)
	head_control = F.pivot(upper,Vector3(0,1.50,0))
	face_mesh = F.oval(head_control,Vector3(0,0.15,-0.03),Vector3(0.172,0.216,0.158),face)
	hair_mesh = F.oval(head_control,Vector3(0,0.28,0.03),Vector3(0.184,0.156,0.169),ink)
	face_detail = F.pivot(head_control,face_mesh.position)
	# Feature positions follow the face shape, without scaling the iris twice.
	for sign_x: float in [-1.0,1.0]:
		var brow := F.oval(face_detail,Vector3(sign_x*.064,.057,-.139),Vector3(.036,.007,.008),ink)
		brow.rotation.y = -sign_x*.38
		brow.rotation.z = sign_x*.13
		var fringe := F.oval(head_control,Vector3(sign_x*.143,.205,-.094),Vector3(.033,.093,.043),ink)
		fringe.rotation.z = sign_x*.20
		side_locks.append(fringe)
	F.arc(face_detail,[Vector3(-.028,-.048,-.152),Vector3(0,-.054,-.155),Vector3(.028,-.048,-.152)],.0055,Color("#873f38"))
	for side: float in [-1.0,1.0]:
		var lock := F.oval(head_control,Vector3(side*.139,.182,.058),Vector3(.060,.155,.089),ink)
		lock.rotation.z = side*-.19
		lock.hide()
		hanging_hair.append(lock)
	hat = F.pivot(head_control,Vector3.ZERO)
	cloak = F.oval(upper,Vector3(0,1.06,0.25),Vector3(0.35,0.48,0.10),Color("#736247"))
	cloak.hide()
	for side in [-1.0,1.0]:
		var eye := F.oval(head_control,Vector3(side*0.066,0.169,-0.172),Vector3(0.019,0.022,0.012),ink)
		F.oval(eye,Vector3(-.26,.29,-.86),Vector3(.25,.23,.23),Color("#fff5e4"))
		eye.hide()
		eyes.append(eye)
		eyes_base.append(eye.scale)
	Cloth.travel_hat(hat, ink, silk, red)
	# Cross collar and a narrow edge on the sash.
	Cloth.ribbon(upper, "CrossCollar", [Vector3(-.14,1.425,-.153),Vector3(.012,1.316,-.179),Vector3(.114,1.219,-.173),Vector3(.139,1.045,-.149)], [.068,.056,.043,.038], ink, Vector3.FORWARD)
	Cloth.ribbon(upper, "CollarBinding", [Vector3(.14,1.431,-.151),Vector3(.037,1.345,-.180),Vector3(-.129,1.179,-.176),Vector3(-.158,1.035,-.154)], [.055,.036,.028,.022], silk, Vector3.FORWARD)
	F.oval(upper,Vector3(0,1.452,0),Vector3(0.177,0.084,0.141),red)
	scarf = F.pivot(upper,Vector3(0.118,1.47,0.119))
	Cloth.ribbon(scarf, "LongScarfTail", [Vector3.ZERO,Vector3(.065,-.085,.245),Vector3(.118,-.14,.42),Vector3(.143,-.21,.57)], [.085,.126,.127,.055], red, Vector3.UP)
	Cloth.ribbon(scarf, "ShortScarfTail", [Vector3.ZERO,Vector3(.016,-.125,.18),Vector3(-.025,-.207,.29),Vector3(-.08,-.24,.415)], [.064,.090,.094,.032], red.darkened(.17), Vector3.UP)
	F.oval(upper,Vector3(0.01,1.18,0.185),Vector3(0.181,0.211,0.098),Color("#906046"))
	# Fold-over flap, binding and jade clasp on the travel pouch.
	F.oval(upper,Vector3(0.01,1.245,0.23),Vector3(0.186,0.108,0.076),Color("#633c2e"))
	F.arc(upper,[Vector3(-0.144,1.22,0.264),Vector3(0.01,1.149,0.292),Vector3(0.164,1.22,0.264)],0.011,silk)
	F.oval(upper,Vector3(0.01,1.173,0.304),Vector3(0.048,0.054,0.014),silk)
	F.oval(upper,Vector3(0.01,1.173,0.318),Vector3(0.032,0.037,0.011),Color("#257769"))
	Cloth.ribbon(upper, "TunicOverlap", [Vector3(-.10,1.018,-.173),Vector3(.007,.91,-.202),Vector3(.087,.785,-.210),Vector3(.123,.699,-.213)], [.14,.17,.18,.125], Color("#405e60"), Vector3.FORWARD)
	# Strap and cloak overlays live on existing controls; IK and input are untouched.
	staff = F.pivot(upper,Vector3(0.0,1.2,0.24))
	F.beam(staff,Vector3.DOWN*0.42,Vector3.UP*STAFF_LENGTH,0.036,0.044,Color("#ad7d54"))
	F.beam(staff,Vector3.DOWN*0.30,Vector3.UP*0.105,0.044,0.041,Color("#594b3a"),12)
	for wrap in [-0.255,-0.178,-0.101,-0.024,0.053]:
		F.beam(staff,Vector3.UP*(wrap-0.010),Vector3.UP*(wrap+0.010),0.047,0.046,Color("#ae8054"),12)
	staff_tip = F.oval(staff,Vector3.UP*(STAFF_LENGTH-0.04),Vector3(0.074,0.115,0.073),Color("#99ded0"))
	F.beam(staff,Vector3.UP*1.20,Vector3.UP*1.33,0.054,0.054,silk)
	for side in [-1.0,1.0]:
		Cloth.ribbon(upper, "PouchShoulderStrap", [Vector3(side*.115,1.417,-.098),Vector3(side*.145,1.275,-.170),Vector3(side*.18,1.024,-.158)], [.046,.052,.045], Color("#9b6c46"), Vector3.FORWARD)
		F.oval(upper,Vector3(side*0.242,0.971,0.052),Vector3(0.071,0.108,0.093),Color("#926345"))
		var arm := F.pivot(upper,Vector3(side*0.28,1.42,0))
		var elbow := F.pivot(upper,arm.position+Vector3.DOWN*0.285)
		forearms.append(elbow)
		arms.append(arm)
		var leg := F.pivot(upper,Vector3(side*0.15,0.79,0))
		var knee := F.pivot(leg,Vector3(0,-0.36,0))
		knees.append(knee)
		legs.append(leg)
	rig = Rig.new()
	add_child(rig)
	rig.build(upper,head_control,arms,forearms,legs,knees)
	rig.coat.albedo_color = blue.lightened(0.09)
	avatar = PlayerModel.new()
	if not avatar.attach(self):
		avatar = null

func pose_preview(clock: float) -> void:
	upper.rotation.z = sin(clock*1.32)*.008
	head_control.rotation.x = sin(clock*1.05)*.017
	point_arm(0,Vector3(-.303,.886,-.045),-1.0)
	point_arm(1,Vector3(.329,.888,-.020),1.0)
	scarf.rotation.z = sin(clock*1.25)*.08
	if avatar != null:
		avatar.preview(clock)
	else:
		rig.apply_pose(Vector3.ZERO,[],0.0)

func build_field_kit() -> void:
	pike_head = F.pivot(avatar.staff_visual if avatar != null else staff,Vector3.UP*(STAFF_LENGTH-0.05))
	F.beam(pike_head,Vector3.ZERO,Vector3.UP*0.30,0.072,0.008,Color("#9ba7a8"))
	F.beam(pike_head,Vector3.DOWN*0.13,Vector3.UP*0.03,0.065,0.054,Color("#765c42"))
	pike_head.hide()
	sling = F.pivot(forearms[1],Vector3(0,-0.285,-0.05))
	F.arc(sling,[Vector3(0,0,0),Vector3(0,-0.15,0.01),Vector3(0.07,-0.28,0.03),Vector3(0.12,-0.17,0.05),Vector3(0.02,-0.01,0)],0.032,Color("#bc9868"))
	F.oval(sling,Vector3(0.07,-0.24,0.03),Vector3(0.095,0.059,0.031),Color("#82634c"))
	bracer = F.pivot(forearms[0],Vector3(0,-0.13,-0.065))
	F.oval(bracer,Vector3(0,0,-0.028),Vector3(0.103,0.177,0.056),Color("#8f7251"))
	for rib in [-0.09,0.0,0.09]:
		F.beam(bracer,Vector3(-0.088,rib,-0.060),Vector3(0.088,rib,-0.060),0.015,0.015,Color("#e3b77b"))
	sling.hide()
	bracer.hide()

func build_labor_tools() -> void:
	for kind in ["tree","rock","hammer","cook","kiln","bond"]:
		var tool := F.pivot(forearms[1],Vector3(0,-0.29,-0.09))
		if kind == "bond":
			var talisman := preload("res://workshop_items.gd").model(tool,"seal")
			talisman.scale *= 0.22
		else:
			F.beam(tool,Vector3.DOWN*0.13,Vector3.UP*(0.42 if kind in ["tree","rock"] else 0.25),0.027,0.021,Color("#95704e"))
			var head := Color("#b8a083") if kind in ["cook","kiln"] else Color("#98a9ad")
			var level := 0.39 if kind in ["tree","rock"] else 0.22
			F.beam(tool,Vector3(-0.15,level,0),Vector3(0.15,level+0.04,0),0.063 if kind in ["tree","hammer"] else 0.031,0.025,head)
		tool.hide()
		labor_tools[kind] = tool

func show_labor(pose: String, time: float, progress := -1.0) -> void:
	labor_pose = pose
	labor_time = time
	work_progress = progress
	for kind in labor_tools:
		labor_tools[kind].visible = pose == kind

func show_field_gear(show_staff: bool, show_sling: bool, show_bracer: bool) -> void:
	staff.visible = show_staff and labor_pose.is_empty()
	sling.visible = show_sling
	bracer.visible = show_bracer

func customize(profile: Dictionary, equipped: bool, reinforced: bool, warm: bool) -> void:
	var skin: Color = Appearance.SKIN[profile.skin]
	var coat: Color = Appearance.COAT[profile.coat]
	var hair: Color = Appearance.HAIR[profile.get("hair_color",0)]
	var eyes_color: Color = Appearance.IRIS[profile.get("iris",0)]
	var width: float = [1.0,0.93,1.13][profile.body]+float(profile.get("breadth",0.0))*.09
	var height: float = [1.0,1.085,.945][profile.body]+float(profile.get("stature",0.0))*.075
	upper.scale = Vector3(width,height,1.0)
	face_mesh.scale = Appearance.face_scale(profile.face)
	face_detail.scale = face_mesh.scale / Vector3(.172,.216,.158)
	for fringe in side_locks:
		fringe.visible = profile.hair == 0 or profile.hair == 3
		paint(fringe,hair)
	hair_mesh.scale = Appearance.hair_scale(profile.hair)
	hair_mesh.position.y = .32 if profile.hair == 1 else .28
	hair_mesh.position.z = .03
	if profile.hair != 0:
		var extra_height := maxf(0.0,face_mesh.scale.y-.216)
		hair_mesh.position.y += extra_height*.78
		hair_mesh.position.z -= extra_height*.58
	hat.visible = profile.hair == 0
	paint(face_mesh,skin)
	paint(hair_mesh,hair)
	for lock in hanging_hair:
		lock.visible = profile.hair == 3
		paint(lock,hair)
	for i in eyes.size():
		eyes[i].show()
		eyes[i].scale.y = eyes_base[i].y*[1.0,1.85,.85,.72][profile.eyes]
		eyes[i].rotation.z = (-.30 if i == 0 else .30) if profile.eyes == 2 else 0.0
		eyes[i].position = face_mesh.position + Vector3(-.066 if i == 0 else .066,.019,-.145)*face_detail.scale
		paint(eyes[i],eyes_color)
	rig.coat.albedo_color = coat.lightened(0.09)
	rig.skin_tone.albedo_color = skin
	staff.visible = equipped
	cloak.visible = warm
	if avatar != null:
		avatar.customize(self,profile)
	paint(staff_tip,Color("#ebba76") if reinforced else Color("#99ded0"))

func paint(mesh: MeshInstance3D, color: Color) -> void:
	mesh.material_override = F.material(color)

func set_saddle_offset(offset: Vector3, slope: float, bank: float) -> void:
	saddle_offset = Vector3(offset.x,0,offset.z)
	saddle_slope = slope
	saddle_bank = bank

func animate(delta: float, speed: float, seated: float, attack: float, recoil: float, boarding_side := 0.0, hit_pose_left := 0.0) -> void:
	steps.sample(self,delta)
	gait += delta*minf(18.0,speed*2.6)
	var stride := clampf(speed*0.19,0,0.87)
	cloth_breath = fposmod(cloth_breath + delta*2.2, TAU)
	var local_acceleration := global_basis.inverse()*steps.acceleration
	var moving_load := Vector3(clampf(local_acceleration.z*0.012,-0.20,0.01),0,clampf(-local_acceleration.x*0.009,-0.12,0.12))
	brake_pose = brake_pose.lerp(moving_load,1.0-exp(-delta*16.0))
	if last_evade >= 0.36 and dodge_weight < 0.36:
		evasion_land = 1.0
	last_evade = dodge_weight
	evasion_land = move_toward(evasion_land,0.0,delta*5.4)
	var prepared := smoothstep(0.0,STAFF_WINDUP,maxf(0,attack))
	var sweep := smoothstep(STAFF_WINDUP,STAFF_CONTACT_END,attack)
	var recover := smoothstep(STAFF_CONTACT_END,STAFF_DURATION,attack)
	var in_hand := prepared*(1.0-recover)
	var moving_attack := prepared*(1.0-recover)
	var cursor := Motion.cursor(attack,STAFF_WINDUP,STAFF_CONTACT_END,STAFF_DURATION)
	var key := mini(3,floori(cursor))
	var path: Array = Motion.STAFF_PATH[staff_style]
	var bank_path: Array = Motion.STAFF_BANK[staff_style]
	var fraction := cursor-float(key)
	var target_hips: Vector3 = path[key].lerp(path[key+1],fraction)*(1.0-seated*0.82)
	hip_pose = hip_pose.lerp(target_hips,1.0-exp(-delta*31.0))
	var roll := lerpf(bank_path[key],bank_path[key+1],fraction)
	var plant := (1.0-recover)*prepared*(1.0-seated)
	var counter_load := impact_weight*(1.0-seated*0.35)
	impact_weight = move_toward(impact_weight,0.0,delta*3.0)
	vault_landing = move_toward(vault_landing,0.0,delta*4.2)
	upper.position = saddle_offset+Vector3.UP*(absf(sin(gait))*stride*lerpf(0.08,0.016,seated)-moving_attack*0.075)
	upper.position += hip_pose+Vector3(impact_direction*counter_load*0.045,-counter_load*0.13-vault_landing*0.16-dodge_weight*0.18,0.04*counter_load)
	upper.rotation.x = -0.025-stride*0.14+saddle_slope*0.63+recoil*0.26-moving_attack*0.16
	upper.rotation.y = lerpf(0.0,lerpf(-0.55,0.64,sweep),moving_attack)
	upper.rotation.z = saddle_bank*0.82+boarding_side*0.36*sin(PI*seated)-recoil*0.13+roll*(1.0-seated*0.86)
	upper.rotation.x += dodge_weight*0.54-mount_weight*0.38+vault_landing*0.36+counter_load*0.25
	upper.rotation.z += impact_direction*counter_load*0.17
	var locomotion := (1.0-in_hand)*(1.0-seated)
	var relaxed := (1.0-smoothstep(0.2,1.0,speed))*(1.0-seated)*(1.0-dodge_weight)*(1.0-guard_weight)
	if attack < 0.0 and labor_pose.is_empty() and pike_pose <= 0.0:
		upper.position.y += sin(cloth_breath)*0.011*relaxed
		# Keep mounted, tool-use and attack transforms unchanged. Negative
		# local X tilts the torso towards the model's -Z forward axis.
		upper.rotation.x = lerpf(upper.rotation.x,deg_to_rad(-12.0),smoothstep(3.8,6.0,speed)*locomotion)
	else:
		relaxed = 0.0
	var cushion := sin(evasion_land*PI*0.81)*locomotion
	upper.position.y -= (stride*0.045+absf(brake_pose.x)*0.12+cushion*0.075)*locomotion
	upper.position.z += clampf(brake_pose.x,-0.20,0.01)*0.20*locomotion
	upper.rotation.x += (brake_pose.x+cushion*0.03)*locomotion
	upper.rotation.z += (brake_pose.z+clampf(-steps.turn_rate*speed*0.010,-0.14,0.14))*locomotion
	var pivot_load := smoothstep(0.8,4.0,absf(steps.turn_rate))*(1.0-smoothstep(0.5,2.5,speed))*locomotion
	upper.position.y -= pivot_load*0.075
	upper.rotation.z -= signf(steps.turn_rate)*pivot_load*0.075
	var head_turn := clampf(-steps.turn_rate*0.056,-0.26,0.26)*locomotion
	var gaze := Vector3(-upper.rotation.x*0.48+recoil*0.12,head_turn-upper.rotation.y*0.42,-upper.rotation.z*0.50)
	head_control.rotation = head_control.rotation.lerp(gaze,1.0-exp(-delta*19.0))
	if attack >= 0.0:
		var load := sin(PI*clampf(attack/STAFF_WINDUP,0.0,1.0))*(1.0-seated*0.84)
		var settle := sin(PI*recover)*(1.0-seated*0.84)
		upper.position += Vector3(load*0.075,-load*0.09-settle*0.06,load*0.085-settle*0.055)
		upper.rotation.y -= load*0.22
		upper.rotation.z += -load*0.12+settle*0.08
	if not labor_pose.is_empty() and labor_pose not in ["tree","rock"]:
		upper.position.y -= 0.14 if labor_pose == "craft" else 0.31
		upper.rotation.x += 0.28 if labor_pose != "bed" else 0.52
	var work_contact := 0.0
	var work_raise := 0.0
	if work_progress >= 0.0:
		work_contact = smoothstep(0.31,0.51,work_progress)*(1.0-smoothstep(0.51,0.83,work_progress))
		work_raise = smoothstep(0.0,0.30,work_progress)*(1.0-smoothstep(0.30,0.51,work_progress))
		upper.rotation.x += 0.25*work_contact-0.12*work_raise
		upper.position.y -= 0.09*work_contact
	scarf.rotation.x = sin(gait*0.6)*0.25-stride*0.37
	scarf.rotation.y = sin(gait*0.4)*0.18-roll*2.1
	# The strip used to stick straight out at shoulder height and read as a
	# stretched arm in every riding close-up. Seated is the riding state;
	# mount_weight only tracks the gallop lean, so keying the droop to it left the
	# scarf horizontal whenever the beast was not rushing.
	scarf.rotation.x += seated*0.92+mount_weight*0.10+dodge_weight*0.42
	scarf.rotation.y += seated*0.26*sin(gait*1.15)
	scarf.rotation.z = seated*0.20*sin(gait*0.9+1.2) + (1.0-seated)*0.065*sin(gait*.77+.4)
	scarf.scale = Vector3.ONE*(1.0-0.30*seated)
	var swing_angle := lerpf(-1.34,1.30,sweep)
	var stick_direction := Vector3(sin(-swing_angle),lerpf(0.31,-0.15,sweep),-cos(swing_angle)).normalized()
	var grip := Vector3(0.51,1.27,0.10).lerp(Vector3(0.31,1.25,-0.36),sweep)
	var support := Vector3(-0.47,1.21,0.12)
	match staff_style:
		StaffStyle.RETURN:
			var reverse := lerpf(1.30,-1.25,sweep)
			stick_direction = Vector3(-sin(reverse),lerpf(-0.05,0.22,sweep),-cos(reverse)).normalized()
			grip = Vector3(0.28,1.24,-0.30).lerp(Vector3(0.53,1.22,0.03),sweep)
			upper.rotation.y = -upper.rotation.y*0.79
			upper.rotation.z += moving_attack*lerpf(0.15,-0.12,sweep)
		StaffStyle.OVERHEAD:
			var chop := lerpf(-0.47,2.17,sweep)
			stick_direction = Vector3(0.075,cos(chop),-sin(chop)).normalized()
			grip = Vector3(0.34,1.67,0.04).lerp(Vector3(0.21,1.18,-0.62),sweep)
			support = grip-stick_direction*0.27
			upper.rotation.y = -moving_attack*0.21
			upper.rotation.x += moving_attack*lerpf(-0.24,0.41,sweep)
			upper.position += Vector3(0.0,-0.12,-0.15)*moving_attack*sweep
		StaffStyle.COUNTER:
			var extension := smoothstep(0.0,0.67,sweep)
			stick_direction = Vector3(0.015,0.045,-1.0).normalized()
			grip = Vector3(0.31,1.22,0.08).lerp(Vector3(0.17,1.26,-0.60),extension)
			support = grip-stick_direction*0.28
			upper.rotation.y = moving_attack*0.18
			upper.position.z -= extension*moving_attack*0.16
		StaffStyle.VAULT:
			upper.rotation.x += moving_attack*lerpf(-0.19,0.23,sweep)
			upper.rotation.z -= moving_attack*0.18
			grip.y += lerpf(0.26,-0.11,sweep)
			stick_direction = (stick_direction+Vector3.UP*lerpf(0.37,-0.24,sweep)).normalized()
			support += Vector3(0.14,0.29,-0.19)
		StaffStyle.RIPOSTE:
			var thrust := sin(PI*sweep)
			upper.rotation.y *= 1.0-moving_attack*0.40
			upper.position.z -= thrust*moving_attack*0.15
			grip += Vector3(-0.12,0.02,-0.23)*thrust
			stick_direction = stick_direction.lerp(Vector3.FORWARD,0.33*thrust).normalized()
			support = grip+Vector3(-0.23,-0.02,0.18)
	if seated > 0.35 and in_hand > 0.0:
		# A saddle cut has to fall past the mount's neck and shoulders; keeping
		# the standing shoulder-height arc made every mounted swing sail high.
		var saddle_arc := seated*in_hand
		stick_direction = (stick_direction+Vector3(0.0,-0.82,-0.20)*saddle_arc).normalized()
		grip += Vector3(-0.02,-0.10,-0.10)*saddle_arc
		support += Vector3(0.0,-0.06,-0.08)*saddle_arc
	if pike_pose > 0.0:
		var lunge := smoothstep(0.55,0.98,pike_pose)
		var brace := smoothstep(0.0,0.32,pike_pose)
		in_hand = brace
		moving_attack = brace
		plant = brace*0.82
		upper.rotation.y = -0.32*brace
		upper.position.z -= lunge*0.21
		grip = Vector3(0.20,1.18,0.26).lerp(Vector3(0.16,1.21,-0.46),lunge)
		stick_direction = Vector3(0,0.08,-1.0).normalized()
		support = grip+Vector3(-0.06,0,-0.42)
	staff.position = Vector3(0.32,1.00,0.09).lerp(grip,in_hand)
	var rest_direction := Vector3(0.52,0.83,0.11).normalized()
	staff.quaternion = Quaternion(Vector3.UP,rest_direction).slerp(Quaternion(Vector3.UP,stick_direction),in_hand)
	for index in range(2):
		arms[index].position = Vector3(-0.28 if index == 0 else 0.28,1.42,0)
	if seated < 0.12 and attack < 0.0 and pike_pose <= 0.0:
		var brace := guard_weight*(1.0-dodge_weight)
		staff.position = staff.position.lerp(Vector3(0.25,1.21,-0.26),brace)
		var across := Quaternion(Vector3.UP,Vector3(-0.95,0.29,0.09).normalized())
		staff.quaternion = staff.quaternion.slerp(across,brace)
		staff.position = staff.position.lerp(Vector3(0.26,1.09,-0.12),dodge_weight*0.65)
		staff.quaternion = staff.quaternion.slerp(across,dodge_weight*0.50)
	if seated < 0.12 and staff.visible and labor_pose.is_empty():
		staff.position = reach_grip(1,staff.position,0.095)
		var cross_grip := staff.position+staff.quaternion*Vector3.DOWN*0.25
		if staff_style in [StaffStyle.RIPOSTE,StaffStyle.OVERHEAD,StaffStyle.COUNTER] or pike_pose > 0.0:
			support = cross_grip
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var step := sin(gait+PI*i)*stride
		step = lerpf(step,-0.30 if i == 0 else 0.24,plant)
		var flex := plant*(0.34 if i == 0 else 0.19)+dodge_weight*0.37+vault_landing*(0.56 if i == 0 else 0.38)
		legs[i].rotation.x = lerpf(step,-0.91,seated)
		legs[i].rotation.z = seated*(0.90+0.08*saddle_kind)*side+plant*side*0.11
		knees[i].rotation.x = lerpf(maxf(0.0,-step)*0.57+flex+0.082*relaxed,1.24,seated)
		var hand := Vector3(side*(0.32+0.023*relaxed),0.89+0.021*relaxed,-step*0.38-0.030*relaxed).lerp(Vector3(side*0.31,1.05,-0.39),seated)
		if i == 1:
			if staff.visible and (in_hand > 0.01 or guard_weight > 0.01 or dodge_weight > 0.01 or pike_pose > 0.01):
				hand = hand.lerp(staff.position,maxf(maxf(in_hand,guard_weight),maxf(dodge_weight,pike_pose)))
		else:
			var two_handed := staff_style in [StaffStyle.RIPOSTE,StaffStyle.OVERHEAD,StaffStyle.COUNTER]
			hand = hand.lerp(support,moving_attack*(0.94 if two_handed else 0.65))
		if seated < 0.1 and attack < 0.0:
			if i == 0 and guard_weight > 0.0:
				hand = hand.lerp(Vector3(-0.16,1.32,-0.39),guard_weight)
			if i == 1 and sling_weight > 0.0:
				hand = hand.lerp(Vector3(0.48,1.49,-0.68),sling_weight)
		if not labor_pose.is_empty():
			var swing := sin(clampf(labor_time*1.40,0.0,1.0)*PI)
			if work_progress >= 0.0:
				var working := sin(work_progress*TAU)*0.06
				var hammer := labor_pose == "hammer" and i == 1
				var lift := 0.64 if hammer else 0.20
				hand = Vector3(side*0.26+working,1.03+work_raise*lift-work_contact*0.13,
					-0.43+work_raise*0.16-work_contact*0.22)
			elif labor_pose in ["tree","rock","hammer"]:
				hand = Vector3(side*0.32,1.07+swing*0.67,-0.39+swing*0.26)
			elif labor_pose == "bond":
				var claim := smoothstep(1.2,0.18,labor_time)
				hand = Vector3(side*0.28,1.02+swing*0.18,-0.28-claim*(0.22 if i == 1 else 0.12))
			else:
				var working := sin(labor_time*(13.0 if labor_pose == "cook" else 8.0))
				hand = Vector3(side*0.24+working*0.07,0.94+working*0.065,-0.41-swing*0.10)
		if i == 0 and seated < 0.12 and (moving_attack > 0.02 or guard_weight > 0.02):
			hand = reach_grip(i,hand,0.080)
		point_arm(i,hand,side)
		if saddle_kind == 0 and seated > 0.1:
			stirrup_pose(i,side,seated)
	grounded_feet(delta,seated,plant)
	var rib_load := Vector3(-brake_pose.x*0.20,clampf(-steps.turn_rate*0.012,-0.10,0.10),-brake_pose.z*0.44)*locomotion
	rib_load += Vector3(0.12*sweep,-roll*0.28,roll*0.31)*moving_attack
	var sole_weight := (1.0-smoothstep(0.05,0.26,seated))*(1.0-smoothstep(0.12,0.58,dodge_weight))*0.82
	if avatar != null:
		var action := maxf(maxf(in_hand,guard_weight),maxf(sling_weight,dodge_weight))
		if not labor_pose.is_empty() or pike_pose > 0.0:
			action = 1.0
		avatar.tick(self,delta,speed,seated,clampf(action,0.0,1.0),hit_pose_left/HIT_POSE_SECONDS)
	else:
		rig.apply_pose(rib_load,steps.planted,sole_weight)

func reach_grip(index: int, target: Vector3, slide: float) -> Vector3:
	var arm := arms[index]
	var reach := target-arm.position
	var excess := clampf(reach.length()-0.558,0.0,slide)
	arm.position += reach.normalized()*excess
	return arm.position+(target-arm.position).limit_length(0.558)

func grounded_feet(delta: float, seated: float, attack_plant: float) -> void:
	var grounded := seated < 0.18 and mount_weight < 0.24 and dodge_weight < 0.62
	steps.place(self,feet,STRIDE_TIMING,delta,1.43,0.21,0.60,grounded)
	footfalls = steps.contacts
	var influence := lerpf(0.98,0.69,attack_plant)*(1.0-smoothstep(0.14,0.64,dodge_weight))
	if grounded and steps.targets.size() == 2:
		var slope_drop := clampf(global_position.y+feet[0].y-minf(steps.targets[0].y,steps.targets[1].y),0.0,0.08)
		upper.position.y -= slope_drop*influence
	for i in steps.targets.size():
		var hip := legs[i].position
		var angles := Steps.solve(knees[i].position,Vector3(0,-0.35,-0.08),upper.to_local(steps.targets[i])-hip,Vector3.FORWARD)
		legs[i].quaternion = legs[i].quaternion.slerp(angles[0],influence)
		knees[i].quaternion = knees[i].quaternion.slerp(angles[1],influence)

func point_arm(index: int, hand: Vector3, side: float) -> void:
	var shoulder := arms[index].position
	var distance := clampf(shoulder.distance_to(hand),0.07,0.558)
	var axis := (hand-shoulder).normalized()
	var bend := Vector3(side*0.68,-1.0,0.27).slide(axis).normalized()
	var elbow_at := shoulder+axis*distance*0.50+bend*sqrt(maxf(0.0,0.285*0.285-pow(distance*0.50,2)))
	arms[index].quaternion = Quaternion(Vector3.DOWN,(elbow_at-shoulder).normalized())
	forearms[index].position = elbow_at
	forearms[index].quaternion = Quaternion(Vector3.DOWN,(shoulder+axis*distance-elbow_at).normalized())

func weapon_segment() -> PackedVector3Array:
	return PackedVector3Array([staff.global_position,staff.to_global(Vector3.UP*STAFF_LENGTH)])

func stirrup_pose(index: int, side: float, seated: float) -> void:
	var thigh := legs[index]
	var shin := knees[index]
	var hip := thigh.position
	var ankle := Vector3(side*0.56,0.30,0.055)
	var lower_rest := Vector3(0,-0.35,-0.08)
	var lower_length := lower_rest.length()
	var axis := (ankle-hip).normalized()
	var distance := clampf(hip.distance_to(ankle),0.28,0.36+lower_length-0.012)
	var along := (0.36*0.36+distance*distance-lower_length*lower_length)/(2.0*distance)
	var bend := Vector3(0,0,-1).slide(axis).normalized()
	var thigh_axis := axis*along+bend*sqrt(maxf(0.0,0.36*0.36-along*along))
	var a := Quaternion(Vector3.DOWN,thigh_axis.normalized())
	var b := Quaternion(lower_rest.normalized(),(a.inverse()*(axis*distance-thigh_axis)).normalized())
	var blend := smoothstep(0.22,0.98,seated)
	thigh.quaternion = thigh.quaternion.slerp(a,blend)
	shin.quaternion = shin.quaternion.slerp(b,blend)
