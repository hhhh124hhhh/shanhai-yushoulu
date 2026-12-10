extends RefCounted

const Land = preload("res://landscape.gd")

var velocity := Vector3.ZERO
var acceleration := Vector3.ZERO
var turn_rate := 0.0
var contacts := 0
var contact_points := PackedVector3Array()
var targets: Array[Vector3] = []
var planted: Array[bool] = []
var starts: Array[Vector3] = []
var anchors: Array[Vector3] = []
var swing_age: Array[float] = []
var swing_time: Array[float] = []
var last_phase: Array[float] = []
var cycle := 0.0
var cadence := 0.0
var last_root := Vector3.INF
var last_heading := 0.0

func sample(root: Node3D, delta: float) -> void:
	var at := root.global_position
	var heading := root.global_rotation.y
	if last_root == Vector3.INF or last_root.distance_to(at) > 3.5:
		last_root = at
		last_heading = heading
		velocity = Vector3.ZERO
		acceleration = Vector3.ZERO
		turn_rate = 0.0
		targets.clear()
	var instant := (at-last_root).slide(Vector3.UP)/maxf(delta,0.001)
	var next_velocity := velocity.lerp(instant,1.0-exp(-delta*16.0))
	acceleration = acceleration.lerp((next_velocity-velocity)/maxf(delta,0.001),1.0-exp(-delta*10.0))
	velocity = next_velocity
	var spin := angle_difference(last_heading,heading)/maxf(delta,0.001)
	turn_rate = lerpf(turn_rate,spin,1.0-exp(-delta*13.0))
	last_root = at
	last_heading = heading

func place(root: Node3D, feet: Array[Vector3], offsets: Array[float], delta: float, step_length: float, lift: float, support: float, enabled: bool) -> void:
	contacts = 0
	contact_points.clear()
	if not enabled:
		targets.clear()
		cadence = 0.0
		return
	if targets.is_empty():
		for list in [targets,planted,starts,anchors,swing_age,swing_time,last_phase]:
			list.resize(feet.size())
		for i in feet.size():
			var at := neutral(root,feet[i])
			targets[i] = at
			anchors[i] = at
			starts[i] = at
			planted[i] = true
			last_phase[i] = fposmod(cycle+offsets[i],1.0)
	var speed := velocity.length()
	var intent := speed+absf(turn_rate)*0.39*root.global_basis.x.length()
	var frequency := clampf(intent/step_length,0.0,4.10)
	cadence = move_toward(cadence,frequency,delta*13.0)
	if intent > 0.22:
		cycle = fposmod(cycle+delta*cadence,1.0)
	var swing_slots := maxi(1,floori(feet.size()*0.5))
	var swinging := planted.count(false)
	for i in feet.size():
		var phase := fposmod(cycle+offsets[i],1.0)
		var under := neutral(root,feet[i])
		var drift := (under-anchors[i]).slide(Vector3.UP).length()
		var enters_swing := last_phase[i] < support and phase >= support
		last_phase[i] = phase
		var max_drift := step_length*0.46 if intent > 0.39 else 0.11
		# Preserve a supporting diagonal (or one planted human foot) in a tight turn.
		if planted[i] and (speed > 1.45 or swinging < swing_slots) and ((enters_swing and intent > 0.39) or drift > max_drift):
			planted[i] = false
			swinging += 1
			swing_age[i] = 0.0
			swing_time[i] = clampf((1.0-support)/maxf(1.15,cadence),0.105,0.29)
			starts[i] = targets[i]
		if planted[i]:
			targets[i] = anchors[i]
			continue
		swing_age[i] += delta
		var u := minf(1.0,swing_age[i]/swing_time[i])
		var lead := (velocity*(swing_time[i]*(1.0-u)+support/maxf(cadence,1.0)*0.46)).limit_length(step_length*0.43)
		var rotated := feet[i].rotated(Vector3.UP,turn_rate*(0.12-0.065*u))
		var end := ground(root.to_global(rotated)+lead,feet[i].y*root.global_basis.y.length())
		var point := starts[i].lerp(end,smoothstep(0.0,1.0,u))
		point.y = maxf(point.y,Land.elevation(point.x,point.z)+feet[i].y*root.global_basis.y.length())
		point.y += sin(PI*u)*lift*clampf(intent*0.23+0.43,0.48,1.0)
		targets[i] = point
		if u >= 1.0:
			anchors[i] = end
			planted[i] = true
			swinging -= 1
			if intent > 0.58:
				contacts += 1
				contact_points.append(end)

func neutral(root: Node3D, at: Vector3) -> Vector3:
	return ground(root.to_global(at),at.y*root.global_basis.y.length())

func ground(at: Vector3, height: float) -> Vector3:
	return Vector3(at.x,Land.elevation(at.x,at.z)+height,at.z)

static func solve(upper_rest: Vector3, lower_rest: Vector3, toward: Vector3, knee_hint: Vector3) -> Array[Quaternion]:
	var first := upper_rest.length()
	var second := lower_rest.length()
	var axis := toward.normalized()
	if axis.length_squared() < 0.1:
		axis = Vector3.DOWN
	var distance := clampf(toward.length(),absf(first-second)+0.025,first+second-0.009)
	var along := (first*first+distance*distance-second*second)/(2.0*distance)
	var knee := knee_hint.slide(axis).normalized()*sqrt(maxf(0.0,first*first-along*along))
	var upper := axis*along+knee
	var lower := axis*distance-upper
	var a := Quaternion(upper_rest.normalized(),upper.normalized())
	var b := Quaternion(lower_rest.normalized(),(a.inverse()*lower).normalized())
	return [a,b]
