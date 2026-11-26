extends Node3D

const F = preload("res://forms.gd")
var upper: Node3D
var arms: Array[Node3D] = []
var legs: Array[Node3D] = []
var scarf: Node3D
var gait := 0.0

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
	F.oval(upper,Vector3(0,1.46,0),Vector3(0.28,0.13,0.25),red)
	scarf = F.pivot(upper,Vector3(0.16,1.49,0.19))
	F.arc(scarf,[Vector3.ZERO,Vector3(0.10,-0.04,0.31),Vector3(0.18,0.01,0.65),Vector3(0.10,0.12,0.98)],0.12,red)
	F.oval(upper,Vector3(0.01,1.17,0.19),Vector3(0.23,0.26,0.15),Color("#906046"))
	F.beam(upper,Vector3(-0.35,0.47,0.24),Vector3(0.42,2.09,0.21),0.043,0.057,silk)
	F.oval(upper,Vector3(0.42,2.09,0.21),Vector3(0.093,0.15,0.09),Color("#93f3de"))
	for side in [-1.0,1.0]:
		var arm := F.pivot(upper,Vector3(side*0.28,1.42,0))
		F.oval(arm,Vector3(side*0.045,-0.19,0),Vector3(0.12,0.275,0.12),blue)
		F.oval(arm,Vector3(side*0.068,-0.41,-0.015),Vector3(0.08,0.11,0.08),face)
		arms.append(arm)
		var leg := F.pivot(upper,Vector3(side*0.15,0.79,0))
		F.oval(leg,Vector3(0,-0.22,0),Vector3(0.12,0.31,0.12),ink)
		F.oval(leg,Vector3(0,-0.60,-0.065),Vector3(0.11,0.21,0.16),ink)
		legs.append(leg)

func animate(delta: float, speed: float, mounted: bool, action: float) -> void:
	gait += delta*(3.3+speed*1.1)
	var stride := clampf(speed*0.19,0,0.87)
	upper.position.y = absf(sin(gait))*stride*(0.07 if mounted else 0.12)
	upper.position.z = 0.37 if mounted else 0.0
	upper.rotation.x = -stride*0.13-action*0.20
	scarf.rotation.x = sin(gait*0.6)*0.25-stride*0.37
	scarf.rotation.y = sin(gait*0.4)*0.18
	for i in range(2):
		var step := sin(gait+PI*i)*stride
		legs[i].rotation.x = -0.93 if mounted else step
		legs[i].rotation.z = (0.45 if i == 1 else -0.45) if mounted else 0.0
		arms[i].rotation.x = -0.68 if mounted else -step*0.66-action*1.32
