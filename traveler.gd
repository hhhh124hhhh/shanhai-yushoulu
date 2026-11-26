extends Node3D

const F = preload("res://forms.gd")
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
	F.beam(staff,Vector3(-0.35,-0.73,0),Vector3(0.42,0.89,-0.03),0.035,0.048,Color("#ad7d54"))
	F.oval(staff,Vector3(0.42,0.89,-0.03),Vector3(0.083,0.14,0.078),Color("#99ded0"))
	F.beam(staff,Vector3(0.32,0.69,-0.03),Vector3(0.39,0.82,-0.03),0.056,0.054,silk)
	for side in [-1.0,1.0]:
		F.arc(upper,[Vector3(0,1.39,-0.15),Vector3(side*0.16,1.22,-0.22),Vector3(side*0.24,0.91,-0.25)],0.024,silk)
		F.oval(upper,Vector3(side*0.28,0.96,0.025),Vector3(0.091,0.15,0.13),Color("#926345"))
		var arm := F.pivot(upper,Vector3(side*0.28,1.42,0))
		F.oval(arm,Vector3(side*0.045,-0.19,0),Vector3(0.12,0.275,0.12),blue)
		F.oval(arm,Vector3(side*0.062,-0.34,-0.01),Vector3(0.097,0.063,0.09),silk)
		F.oval(arm,Vector3(side*0.068,-0.41,-0.015),Vector3(0.08,0.11,0.08),face)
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

func animate(delta: float, speed: float, mounted: bool, action: float, transition: float) -> void:
	gait += delta*(3.3+speed*1.1)
	var stride := clampf(speed*0.19,0,0.87)
	var seat_blend := smoothstep(0.0,0.81,transition) if mounted else 0.0
	upper.position = (saddle_offset if mounted else Vector3.ZERO)+Vector3.UP*absf(sin(gait))*stride*lerpf(0.12,0.023,seat_blend)
	upper.rotation.x = -stride*0.13-action*0.20+saddle_slope*0.63
	upper.rotation.z = saddle_bank*0.82
	scarf.rotation.x = sin(gait*0.6)*0.25-stride*0.37
	scarf.rotation.y = sin(gait*0.4)*0.18
	staff.position = Vector3(0.0,1.2,0.24).lerp(Vector3(0.46,1.06,-0.55),smoothstep(0.0,0.28,action))
	staff.rotation = Vector3(-action*1.24,action*2.4,action*1.06)
	for i in range(2):
		var step := sin(gait+PI*i)*stride
		legs[i].rotation.x = lerpf(step,-0.66,seat_blend)
		legs[i].rotation.z = seat_blend*(0.64 if i == 1 else -0.64)
		knees[i].rotation.x = lerpf(maxf(0.0,-step)*0.45,1.03,seat_blend)
		arms[i].rotation.x = lerpf(-step*0.66,-0.92,seat_blend)-action*(1.04 if i == 1 else 0.34)
