extends Node3D

const F = preload("res://forms.gd")
const Fox = preload("res://candle_fox.gd")
const NAMES = ["烛尾狐", "听岚鹿", "裂碑狰"]
const TITLES = ["青丘 · 离火", "敖岸 · 风翎", "章莪 · 玄岩"]
const LORE = ["取意青丘九尾狐。焰尾照夜，领旅人渡迷谷。", "取意夫诸。四角如枝，角间风声能辨山雨。", "取意章莪之狰。五尾一角，其吼如击石。"]
const COLORS = [Color("#ff9a55"), Color("#a6fff0"), Color("#d78ef4")]
const HEALTH = [70.0, 95.0, 185.0]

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

func build(species: int, companion := false) -> void:
	kind = species
	hp = HEALTH[kind]
	owned = companion
	rig = F.pivot(self, Vector3.ZERO)
	if kind == 0:
		fox = Fox.new()
		rig.add_child(fox)
		fox.build(companion)
		return
	var fur: Color = [Color("#d04f2b"),Color("#237577"),Color("#422d58")][kind]
	var pale: Color = [Color("#ffdfaf"),Color("#e4ffe5"),Color("#ae78bd")][kind]
	var dark: Color = [Color("#4a2632"),Color("#234350"),Color("#281d35")][kind]
	var gold: Color = COLORS[kind]
	var tall: float = [1.23,1.53,1.36][kind]
	F.oval(rig, Vector3(0,tall,0), Vector3(0.61,0.54,1.03), fur)
	F.oval(rig, Vector3(0,tall,-0.59), Vector3(0.62,0.67,0.59), fur)
	F.oval(rig, Vector3(0,tall-0.24,-0.77), Vector3(0.47,0.41,0.49), pale)
	F.oval(rig, Vector3(0,tall+0.24,-0.77), Vector3(0.47,0.7 if kind == 1 else 0.48,0.43), fur)
	head = F.pivot(rig, Vector3(0,tall+(0.94 if kind == 1 else 0.61),-0.88))
	F.oval(head, Vector3(0,0,-0.13), Vector3(0.53,0.4,0.52), fur)
	F.oval(head, Vector3(0,-0.14,-0.53), Vector3(0.32,0.23,0.45), pale)
	F.oval(head, Vector3(0,-0.10,-0.91), Vector3(0.15,0.11,0.13), dark)
	F.oval(head, Vector3(0,0.26,-0.46), Vector3(0.10,0.16,0.08), gold)
	for side in [-1.0,1.0]:
		F.oval(head, Vector3(0.43*side,-0.13,-0.36), Vector3(0.15,0.18,0.29), pale)
		F.oval(head, Vector3(0.40*side,0.10,-0.46), Vector3(0.15,0.105,0.12), dark)
		F.oval(head, Vector3(0.45*side,0.113,-0.52), Vector3(0.067,0.072,0.063), gold)
		F.oval(head, Vector3(0.46*side,0.133,-0.555), Vector3(0.026,0.03,0.023), Color.WHITE)
		var ear := F.oval(head, Vector3(side*0.41,0.43,0.05), Vector3(0.14,0.38 if kind == 0 else 0.22,0.13), dark)
		ear.rotation.z = -side*0.47
		F.oval(head, Vector3(side*0.46,0.47,-0.053), Vector3(0.07,0.17,0.046), pale).rotation.z = -side*0.47
		if kind == 1:
			for offset in [0.0,0.29]:
				var base := Vector3(side*(0.21+offset*0.5),0.23,offset)
				F.arc(head,[base,base+Vector3(side*0.18,0.38,0.11),base+Vector3(side*0.35,0.72,0.22),base+Vector3(side*0.33,1.11,0.28)],0.092,gold)
				F.arc(head,[base+Vector3(side*0.21,0.42,0.12),base+Vector3(side*0.51,0.59,0.04),base+Vector3(side*0.58,0.82,-0.11)],0.059,pale)
		for rear in [-1.0,1.0]:
			var leg := F.pivot(rig, Vector3(0.37*side,tall-0.10,rear*0.60))
			var length := tall-0.18
			F.oval(leg, Vector3(0,-length*0.29,0), Vector3(0.22,0.41,0.25),fur)
			F.beam(leg,Vector3(0,-length*0.87,0.06),Vector3(0,-length*0.35,0.13),0.10,0.16,dark)
			F.oval(leg,Vector3(0,-length,-0.06),Vector3(0.15,0.12,0.23),dark)
			legs.append(leg)
		for i in range(3):
			F.oval(rig,Vector3(side*(0.54-i*0.023),tall+0.22-i*0.13,0.16+i*0.23),Vector3(0.07,0.083,0.16),gold)
	if kind == 2:
		F.arc(head,[Vector3(0,0.25,-0.46),Vector3(0,0.63,-0.48),Vector3(0,0.97,-0.23)],0.21,gold)
		for i in range(5):
			F.arc(rig,[Vector3(0,tall+0.40,-0.5+i*0.28),Vector3(0,tall+0.78,-0.34+i*0.28),Vector3(0,tall+0.94,-0.09+i*0.28)],0.19,pale)
	var tail_count: int = [9,1,5][kind]
	for i in range(tail_count):
		var spread := i-(tail_count-1)*0.5
		var tail := F.pivot(rig,Vector3(spread*0.065,tall+0.07,0.77))
		tail.rotation.y = -spread*0.18
		var length: float = [2.45,0.78,2.4][kind]-absf(spread)*0.13
		var lift := 0.65+0.20*(1+cos(i*1.8))
		var tip := Vector3(0,lift+0.66,length)
		F.arc(tail,[Vector3.ZERO,Vector3(0,0.02,length*0.28),Vector3(0,lift*0.45,length*0.60),Vector3(0,lift,length*0.86),tip],0.27 if kind == 0 else 0.21,fur)
		F.oval(tail, tip+Vector3(0,-0.22,-0.15),Vector3(0.114,0.32,0.14),gold).rotation.x = 0.58
		tails.append(tail)
	scale = Vector3.ONE * [1.12,1.26,1.53][kind]

func animate(delta: float) -> void:
	phase += delta
	gait += delta*(3.0+moving*1.3)
	var stride := clampf(moving*0.21,0,0.78)
	if is_instance_valid(fox):
		fox.pose(phase, gait, stride, windup, lunge, hit, slope, bank)
		hit = move_toward(hit,0,delta*3.8)
		lunge = move_toward(lunge,0,delta*3.6)
		return
	rig.position.y = sin(phase*2.5)*0.032 + absf(sin(gait))*stride*0.13
	rig.rotation.x = (0.19 if windup > 0 else 0.0)-lunge*0.19
	rig.rotation.z = sin(gait)*stride*0.054+hit*0.18
	head.rotation.x = sin(phase*2.9)*0.04-windup*0.18+lunge*0.25
	for i in range(legs.size()):
		legs[i].rotation.x = sin(gait+(PI if i == 1 or i == 2 else 0.0))*stride
	for i in range(tails.size()):
		tails[i].rotation.x = sin(phase*3.2+i*0.55)*0.15-stride*0.20
		tails[i].rotation.z = sin(phase*2.1+i*0.52)*0.13
	hit = move_toward(hit,0,delta*3.8)
	lunge = move_toward(lunge,0,delta*3.6)

func seat() -> Vector3:
	if is_instance_valid(fox):
		return fox.socket.to_global(Vector3(0,1.08,-0.11))
	return global_position+Vector3.UP*([1.60,2.22,2.64][kind]+rig.position.y)
