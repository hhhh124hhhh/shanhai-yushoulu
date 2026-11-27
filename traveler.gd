extends Node3D

const F = preload("res://forms.gd")
const Motion = preload("res://combat_motion.gd")
const Steps = preload("res://ground_steps.gd")
const STAFF_LENGTH := 1.43
const STAFF_WINDUP := 0.18
const STAFF_CONTACT_END := 0.33
const STAFF_DURATION := 0.62
var upper: Node3D
var arms: Array[Node3D] = []
var legs: Array[Node3D] = []
var scarf: Node3D
var gait := 0.0
var saddle_offset := Vector3.ZERO
var saddle_slope := 0.0
var saddle_bank := 0.0
var staff: Node3D
var knees: Array[Node3D] = []
var forearms: Array[Node3D] = []
var saddle_kind := 0

enum StaffStyle { SWING, VAULT, RIPOSTE }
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

func build() -> void:
	var ink := Color("#172e42")
	var blue := Color("#397887")
	var silk := Color("#f0c984")
	var red := Color("#d14a39")
	var face := Color("#d99a74")
	upper = F.pivot(self,Vector3.ZERO)
	F.oval(upper,Vector3(0,1.17,0),Vector3(0.29,0.43,0.20),ink)
	F.beam(upper,Vector3(0,0.72,0),Vector3(0,1.23,0),0.42,0.28,blue,9)
	F.beam(upper,Vector3(0,1.10,0),Vector3(0,1.16,0),0.32,0.31,silk)
	F.oval(upper,Vector3(0,1.65,-0.03),Vector3(0.20,0.24,0.17),face)
	F.oval(upper,Vector3(0,1.78,0.03),Vector3(0.21,0.18,0.19),ink)
	F.beam(upper,Vector3(0,1.76,0),Vector3(0,1.95,0),0.43,0.14,Color("#c99669"),12)
	F.beam(upper,Vector3(0,1.75,0),Vector3(0,1.78,0),0.46,0.42,silk,12)
	for row in range(4):
		var radius := 0.40-row*0.064
		var y := 1.792+row*0.035
		var weave: Array[Vector3] = []
		for k in range(17):
			var a := TAU*k/16
			weave.append(Vector3(sin(a)*radius,y,cos(a)*radius))
		F.arc(upper,weave,0.0065,Color("#80563e"))
	F.oval(upper,Vector3(0,1.46,0),Vector3(0.28,0.13,0.25),red)
	scarf = F.pivot(upper,Vector3(0.16,1.49,0.19))
	F.arc(scarf,[Vector3.ZERO,Vector3(0.10,-0.04,0.31),Vector3(0.18,0.01,0.65),Vector3(0.10,0.12,0.98)],0.12,red)
	F.oval(upper,Vector3(0.01,1.17,0.19),Vector3(0.23,0.26,0.15),Color("#906046"))
	staff = F.pivot(upper,Vector3(0.0,1.2,0.24))
	F.beam(staff,Vector3.DOWN*0.42,Vector3.UP*STAFF_LENGTH,0.036,0.044,Color("#ad7d54"))
	F.oval(staff,Vector3.UP*(STAFF_LENGTH-0.04),Vector3(0.074,0.115,0.073),Color("#99ded0"))
	F.beam(staff,Vector3.UP*1.20,Vector3.UP*1.33,0.054,0.054,silk)
	for side in [-1.0,1.0]:
		F.arc(upper,[Vector3(0,1.39,-0.15),Vector3(side*0.16,1.22,-0.22),Vector3(side*0.24,0.91,-0.25)],0.024,silk)
		F.oval(upper,Vector3(side*0.28,0.96,0.025),Vector3(0.091,0.15,0.13),Color("#926345"))
		var arm := F.pivot(upper,Vector3(side*0.28,1.42,0))
		F.oval(arm,Vector3(0,-0.135,0),Vector3(0.114,0.196,0.115),blue)
		var elbow := F.pivot(upper,arm.position+Vector3.DOWN*0.285)
		F.oval(elbow,Vector3(0,-0.112,0),Vector3(0.09,0.156,0.084),blue)
		F.oval(elbow,Vector3(0,-0.221,0),Vector3(0.086,0.048,0.083),silk)
		F.oval(elbow,Vector3(0,-0.282,0),Vector3(0.069,0.075,0.071),face)
		forearms.append(elbow)
		arms.append(arm)
		var leg := F.pivot(upper,Vector3(side*0.15,0.79,0))
		F.oval(leg,Vector3(0,-0.22,0),Vector3(0.12,0.31,0.12),ink)
		var knee := F.pivot(leg,Vector3(0,-0.36,0))
		F.oval(knee,Vector3(0,-0.16,-0.038),Vector3(0.106,0.23,0.115),ink)
		F.oval(knee,Vector3(0,-0.35,-0.080),Vector3(0.103,0.091,0.17),Color("#2a222b"))
		knees.append(knee)
		legs.append(leg)

func set_saddle_offset(offset: Vector3, slope: float, bank: float) -> void:
	saddle_offset = Vector3(offset.x,0,offset.z)
	saddle_slope = slope
	saddle_bank = bank

func animate(delta: float, speed: float, seated: float, attack: float, recoil: float, boarding_side := 0.0) -> void:
	steps.sample(self,delta)
	gait += delta*minf(18.0,speed*2.6)
	var stride := clampf(speed*0.19,0,0.87)
	var local_acceleration := global_basis.inverse()*steps.acceleration
	var moving_load := Vector3(clampf(local_acceleration.z*0.012,-0.23,0.20),0,clampf(-local_acceleration.x*0.009,-0.16,0.16))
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
	upper.rotation.x = -stride*0.12+saddle_slope*0.63+recoil*0.26-moving_attack*0.16
	upper.rotation.y = lerpf(0.0,lerpf(-0.55,0.64,sweep),moving_attack)
	upper.rotation.z = saddle_bank*0.82+boarding_side*0.36*sin(PI*seated)-recoil*0.13+roll*(1.0-seated*0.86)
	upper.rotation.x += dodge_weight*0.54-mount_weight*0.38+vault_landing*0.36+counter_load*0.25
	upper.rotation.z += impact_direction*counter_load*0.17
	var locomotion := (1.0-in_hand)*(1.0-seated)
	var cushion := sin(evasion_land*PI*0.81)*locomotion
	upper.position.y -= (0.048+stride*0.070+absf(brake_pose.x)*0.18+cushion*0.105)*locomotion
	upper.position.z += brake_pose.x*0.31*locomotion
	upper.rotation.x += (brake_pose.x+cushion*0.18)*locomotion
	upper.rotation.z += (brake_pose.z+clampf(-steps.turn_rate*speed*0.010,-0.14,0.14))*locomotion
	if attack >= 0.0:
		var load := sin(PI*clampf(attack/STAFF_WINDUP,0.0,1.0))*(1.0-seated*0.84)
		var settle := sin(PI*recover)*(1.0-seated*0.84)
		upper.position += Vector3(load*0.075,-load*0.09-settle*0.06,load*0.085-settle*0.055)
		upper.rotation.y -= load*0.22
		upper.rotation.z += -load*0.12+settle*0.08
	scarf.rotation.x = sin(gait*0.6)*0.25-stride*0.37
	scarf.rotation.y = sin(gait*0.4)*0.18-roll*2.1
	scarf.rotation.x -= mount_weight*0.82+dodge_weight*0.42
	var swing_angle := lerpf(-1.34,1.30,sweep)
	var stick_direction := Vector3(sin(-swing_angle),lerpf(0.31,-0.15,sweep),-cos(swing_angle)).normalized()
	var grip := Vector3(0.51,1.27,0.10).lerp(Vector3(0.31,1.25,-0.36),sweep)
	var support := Vector3(-0.47,1.21,0.12)
	match staff_style:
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
	staff.position = Vector3(0.32,1.00,0.09).lerp(grip,in_hand)
	var rest_direction := Vector3(0.52,0.83,0.11).normalized()
	staff.quaternion = Quaternion(Vector3.UP,rest_direction).slerp(Quaternion(Vector3.UP,stick_direction),in_hand)
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var step := sin(gait+PI*i)*stride
		step = lerpf(step,-0.30 if i == 0 else 0.24,plant)
		var flex := plant*(0.34 if i == 0 else 0.19)+dodge_weight*0.37+vault_landing*(0.56 if i == 0 else 0.38)
		legs[i].rotation.x = lerpf(step,-0.91,seated)
		legs[i].rotation.z = seated*(0.90+0.08*saddle_kind)*side+plant*side*0.11
		knees[i].rotation.x = lerpf(maxf(0.0,-step)*0.57+flex,1.24,seated)
		var hand := Vector3(side*0.32,0.89,-step*0.38).lerp(Vector3(side*0.31,1.05,-0.39),seated)
		if i == 1:
			hand = staff.position
		else:
			hand = hand.lerp(support,moving_attack*(0.86 if staff_style == StaffStyle.RIPOSTE else 0.65))
		point_arm(i,hand,side)
		if saddle_kind == 0 and seated > 0.1:
			stirrup_pose(i,side,seated)
	grounded_feet(delta,seated,plant)

func grounded_feet(delta: float, seated: float, attack_plant: float) -> void:
	var grounded := seated < 0.18 and mount_weight < 0.24 and dodge_weight < 0.62
	steps.place(self,feet,STRIDE_TIMING,delta,1.43,0.21,0.60,grounded)
	footfalls = steps.contacts
	var influence := lerpf(0.98,0.69,attack_plant)*(1.0-smoothstep(0.14,0.64,dodge_weight))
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
