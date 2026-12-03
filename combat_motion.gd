extends RefCounted

# Silhouettes are authored around the unchanged windup, contact and release windows.
# Vector3 channels describe lateral transfer, drop, and forward transfer of the hips.
const STAFF_PATH := [
	[Vector3.ZERO,Vector3(0.11,-0.075,0.10),Vector3(-0.06,-0.12,-0.08),Vector3(-0.13,-0.08,-0.07),Vector3.ZERO],
	[Vector3.ZERO,Vector3(0.10,0.06,0.03),Vector3(-0.03,-0.085,-0.08),Vector3(-0.07,-0.16,-0.13),Vector3.ZERO],
	[Vector3.ZERO,Vector3(-0.03,-0.12,0.12),Vector3(0.03,-0.07,-0.11),Vector3(0.04,-0.055,-0.11),Vector3.ZERO],
	[Vector3.ZERO,Vector3(-0.09,-0.06,-0.04),Vector3(0.04,-0.09,-0.13),Vector3(0.13,-0.06,-0.08),Vector3.ZERO],
	[Vector3.ZERO,Vector3(0.06,0.07,0.07),Vector3(-0.05,-0.14,-0.14),Vector3(-0.04,-0.13,-0.12),Vector3.ZERO],
	[Vector3.ZERO,Vector3(-0.02,-0.11,0.05),Vector3(0.02,-0.10,-0.15),Vector3(0.02,-0.08,-0.14),Vector3.ZERO],
]
const STAFF_BANK := [
	[0.0,-0.15,0.10,0.14,0.0],
	[0.0,-0.30,-0.10,0.16,0.0],
	[0.0,0.08,0.0,0.03,0.0],
	[0.0,0.12,-0.10,-0.13,0.0],
	[0.0,-0.08,0.04,0.10,0.0],
	[0.0,0.04,0.02,0.03,0.0],
]
const STOP := [0.045,0.069,0.055,0.085] # staff, vault, riposte, stone

static func cursor(age: float, windup: float, contact_end: float, finish: float) -> float:
	if age < 0.0:
		return 0.0
	if age < windup:
		return smoothstep(0.0,windup,age)
	var pivot := lerpf(windup,contact_end,0.54)
	if age < pivot:
		return 1.0+smoothstep(windup,pivot,age)
	if age < contact_end:
		return 2.0+smoothstep(pivot,contact_end,age)
	return 3.0+smoothstep(contact_end,finish,age)
