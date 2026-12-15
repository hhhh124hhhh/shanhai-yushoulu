extends Node

const Land = preload("res://landscape.gd")
const Beast = preload("res://beast.gd")
const Space = preload("res://combat_space.gd")
const Studies = preload("res://companion_studies.gd")
const TEMPO := [3.9, 5.1, 4.8, 4.2, 5.4, 4.6]
const PACE := [7.35, 5.55, 4.75, 6.25, 4.25, 5.15]
const LEASH := [8.6, 5.0, 7.6, 6.4, 5.8, 7.2]
const REACH := [3.74, 5.8, 4.72, 4.5, 4.5, 5.1]
const FOX_FLANK_ANGLE := 1.25
const LARGE_FOLLOW_GAP := Vector3(1.85,0.0,1.45)

enum Intent { FOLLOW, WATCH, ORBIT, GUARD, SCREEN, EVADE, ACT }

var world: Node3D
var combat: RefCounted
var intent := Intent.FOLLOW
var goal := Vector3.ZERO
var last_enemy: Beast
var threatened_by: Beast
var next_plan := 0.0
var side := 1.0
var following := false
var pace := 0.0
var observed := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var repositioned := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var avoided_space := [0, 0, 0, 0, 0, 0]
var cast := [0, 0, 0, 0, 0, 0]
var hits := [0, 0, 0, 0, 0, 0]
var protects := 0
var interrupts := 0
var fox_support := 0
var next_action := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

func _init(host: Node3D, controller: RefCounted) -> void:
	world = host
	combat = controller

func change_partner() -> void:
	intent = Intent.FOLLOW
	last_enemy = null
	threatened_by = null
	next_plan = 0.0
	following = false
	pace = 0.0

func hostile(at: Vector3) -> Beast:
	var enemy: Beast = world.target
	if not is_instance_valid(enemy) or not world.beasts.has(enemy):
		return null
	var nearby := Space.flat(enemy.position-at).length() < 12.3
	if nearby and (enemy.id == 8 or enemy.windup > 0.0 or enemy.hp < Beast.HEALTH[enemy.kind]-1.0):
		return enemy
	return null

func step(partner: Beast, floor_pos: Vector3, delta: float) -> void:
	var order: int = world.studies.order(partner.kind)
	var enemy: Beast = null if order == Studies.Order.FOLLOW else hostile(floor_pos)
	if partner == combat.guardian.cornered_fox and combat.guardian.fox_disrupted > 0.0 and is_instance_valid(enemy):
		intent = Intent.EVADE
		observe(partner,enemy.position,true,delta)
		var away := (partner.position-enemy.position).slide(Vector3.UP).normalized()
		combat.move_beast(partner,partner.position+away*3.6*delta,delta)
		return
	var in_danger := false
	if is_instance_valid(enemy):
		observed[partner.kind] += delta
		in_danger = body_threat(enemy,partner.position,partner.rotation.y,partner.kind)
	if is_instance_valid(enemy) and enemy.windup > 0.0:
		if in_danger:
			threatened_by = enemy
		elif threatened_by == enemy:
			avoided_space[partner.kind] += 1
			threatened_by = null
	else:
		threatened_by = null
	var looked_at := floor_pos
	if is_instance_valid(enemy):
		looked_at = enemy.position
		if partner.kind == 1 and enemy.windup <= 0.0:
			var check_hero := smoothstep(0.28,0.87,sin(world.t*2.35))*0.91
			looked_at = looked_at.lerp(floor_pos,check_hero)
	observe(partner,looked_at,is_instance_valid(enemy),delta)
	if partner.move_age >= 0.0 or (is_instance_valid(combat.ally_target) and combat.ally_wait > 0.0):
		intent = Intent.ACT
		pace = move_toward(pace,0.0,delta*18.0)
		combat.follow(partner,floor_pos,delta)
		return
	if world.bond_settle > 0.0:
		partner.moving = 0.0
		return
	if is_instance_valid(enemy) and try_act(partner,enemy,floor_pos,in_danger,order):
		return
	next_plan -= delta
	if enemy != last_enemy or next_plan <= 0.0 or (in_danger and intent != Intent.EVADE):
		last_enemy = enemy
		plan(partner,enemy,floor_pos,in_danger)
		next_plan = 0.16 if in_danger else 0.29
	steer(partner,enemy,delta)

func observe(partner: Beast, at: Vector3, alert: bool, delta: float) -> void:
	var line := (at-partner.position).slide(Vector3.UP)
	var direction: float = world.heading(line)
	var scan := sin(world.t*1.72+partner.kind*0.70)*(0.29 if alert else 0.52)
	var look := angle_difference(partner.rotation.y,direction)+scan*(0.26 if alert else 0.86)
	if partner.move_age >= 0.0:
		look *= 0.18
	partner.attention = lerpf(partner.attention,clampf(look,-0.73,0.73),1.0-exp(-delta*8.0))
	partner.vigilance = move_toward(partner.vigilance,1.0 if alert else 0.0,delta*2.7)
	partner.yield_pose = move_toward(partner.yield_pose,1.0 if intent == Intent.EVADE else 0.0,delta*6.5)

func try_act(partner: Beast, enemy: Beast, floor_pos: Vector3, in_danger: bool, order := Studies.Order.ASSIST) -> bool:
	if world.t < float(next_action[partner.kind]) or (enemy.id != 8 and enemy.hp <= Beast.HEALTH[enemy.kind]*0.43):
		return false
	var distance := Space.flat(enemy.position-partner.position).length()
	var close_to_hero := Space.flat(floor_pos-partner.position).length()
	var uses_tactics := tactical_fox(partner,enemy)
	var limit: float = REACH[partner.kind]
	if distance > limit or close_to_hero > float(LEASH[partner.kind])+0.5:
		return false
	var to_hero := (floor_pos-enemy.position).slide(Vector3.UP).normalized()
	var to_partner := (partner.position-enemy.position).slide(Vector3.UP).normalized()
	var flank := to_hero.dot(to_partner) < 0.46
	var player_threat := point_threat(enemy,floor_pos,Space.WALK_RADIUS+0.18)
	var opportunity := false
	match partner.kind:
		0:
			opportunity = not in_danger and flank and enemy.windup <= 0.0 and enemy.recovery >= 0.29
			if uses_tactics:
				var player_lane := Space.lane_contact(partner.position,floor_pos,enemy.position,0.72,0.65)
				var on_player: bool = not combat.guardian.fox_committed
				var recovery := enemy.move_impact and enemy.move_age >= 0.0 or enemy.recovery >= 0.19
				var protects_commit: bool = player_threat and world.combat.staff_age >= 0.0 and enemy.windup > 0.46
				opportunity = not in_danger and flank and not player_lane and on_player and (recovery or protects_commit)
		1:
			# Guard-type partner: answers a deep windup aimed at the player while
			# staying close. Boss fights keep the lower gate; ordinary beasts need
			# a longer commitment so the deer reads as protective, not aggressive.
			var windup_gate := 0.66 if enemy.id == 8 else 0.78
			opportunity = player_threat and close_to_hero < 4.55 and enemy.windup > windup_gate
		2:
			opportunity = enemy.id == 8 and enemy.guard_style == 2 and enemy.windup > 0.84
		3:
			opportunity = not in_danger and flank and enemy.windup <= 0.0
		4:
			opportunity = player_threat and world.hp < 80.0
		5:
			opportunity = not in_danger and enemy.windup > 0.35
	if order == Studies.Order.GUARD:
		opportunity = player_threat and enemy.windup > 0.36 and close_to_hero < 4.55 and not in_danger
	if not opportunity:
		return false
	var direction := (enemy.position-partner.position).slide(Vector3.UP).normalized()
	if partner.kind != 1 and (-partner.global_basis.z.normalized()).dot(direction) < 0.48 and not world.body_fits(partner.position,world.heading(direction),partner.kind,combat.blockers(partner.position,partner)):
		return false
	intent = Intent.ACT
	next_action[partner.kind] = world.t+float(TEMPO[partner.kind])
	cast[partner.kind] += 1
	if tactical_fox(partner,enemy):
		fox_support += 1
	if order == Studies.Order.GUARD:
		world.playtest.emit("partner_guard",{"species":partner.kind,"target":enemy.id})
	combat.start_move(partner,enemy.position,enemy,true)
	return true

func tactical_fox(partner: Beast, enemy: Beast) -> bool:
	return partner.kind == 0 and enemy.id == 8 and not combat.guardian.controlled_drill

func plan(partner: Beast, enemy: Beast, floor_pos: Vector3, in_danger: bool) -> void:
	var from_hero := (partner.position-floor_pos).slide(Vector3.UP)
	if not is_instance_valid(enemy) or from_hero.length() > float(LEASH[partner.kind])+2.0 or world.studies.order(partner.kind) == Studies.Order.GUARD:
		var heading: float = world.player.rotation.y
		var forward := Vector3.FORWARD.rotated(Vector3.UP,heading)
		var lateral := forward.cross(Vector3.UP)
		if not following:
			side = -1.0 if lateral.dot(from_hero) < 0.0 else 1.0
		following = true
		var mobile: bool = world.velocity.length() > 1.05
		intent = Intent.FOLLOW if mobile or from_hero.length() > 4.5 else Intent.WATCH
		var width := float(Space.BODY_RADIUS[partner.kind])
		var offset := lateral*side*(2.25+width*0.95)
		var trail := forward*(2.1 if mobile else 0.9)
		# The active partner IS the mount. Reserve tail room only for free
		# following, never steer an occupied saddle or change combat/guard lanes.
		var relaxed: bool = not is_instance_valid(enemy) and world.studies.order(partner.kind) != Studies.Order.GUARD
		var large_free: bool = relaxed and partner.kind in [2,4,5] and not world.mounted
		if large_free:
			# Gap is skin-to-skin: treating 1.85 as centre distance would
			# actually shrink the old ~3.2 m lane for these large bodies.
			var pace_mix := smoothstep(0.0,5.9,world.velocity.length())
			offset = lateral*side*(LARGE_FOLLOW_GAP.x+Space.WALK_RADIUS+width+0.28*pace_mix)
			trail = forward*(LARGE_FOLLOW_GAP.z+0.75*pace_mix)
		var camera_eye: Vector3 = world.camera.position
		var best := INF
		goal = partner.position
		var frame_fox: bool = partner.kind == 0 and relaxed
		var fox_anchor := floor_pos + Vector3(1.15, 0.0, 0.65).rotated(Vector3.UP, heading)
		var candidates := [floor_pos+offset-trail,floor_pos-offset-trail,floor_pos-forward*(3.1+width),floor_pos+offset+forward*1.25,floor_pos-offset+forward*1.25]
		if frame_fox:
			for spread in [1.25, 0.65, 0.0]:
				candidates.push_front(fox_anchor + lateral*spread)
		for candidate in candidates:
			var spot := Land.grounded(candidate)
			var path := (spot-partner.position).slide(Vector3.UP)
			var facing: float = world.heading(path) if path.length_squared() > 0.25 else partner.rotation.y
			var blockers: Array[Vector3] = combat.blockers(spot,partner)
			if absf(spot.y-floor_pos.y) > 1.38 or not world.body_fits(spot,facing,partner.kind,blockers):
				continue
			var cost := path.length()*0.26
			var approach := partner.position+path.limit_length(2.1)
			var reachable: Vector3 = combat.body_move(partner.position,approach,partner.rotation.y,partner.kind,
				combat.blockers(partner.position,partner))
			cost += Space.flat(reachable-approach).length()*1.8
			if world.framing != null:
				cost += world.framing.obstruction(spot+Vector3.UP*1.25,floor_pos+Vector3.UP*1.25,camera_eye,width+0.65)*6.0
			cost += smoothstep(0.0,1.0,1.0-camera_eye.distance_to(spot)/4.0)*2.4
			if frame_fox:
				# Prefer camera-side clearance over forcing a screen overlap.
				var relative := (spot-floor_pos).slide(Vector3.UP)
				cost += Space.flat(spot-fox_anchor).length()*1.55
				# A clear right-rear position wins over a shorter left/front route.
				# The same obstruction cost still widens or rejects bad framing.
				if relative.dot(lateral) <= 0.35:
					cost += 9.0
				if relative.dot(forward) > -0.28:
					cost += 8.0
			else:
				cost += 0.9 if lateral.dot(spot-floor_pos)*side < 0.0 else 0.0
				# Keep the front lanes for blocked paths, not the default:
				# facing away up front would sweep the tail through the traveler.
				if large_free and forward.dot(spot-floor_pos) > 0.0:
					cost += 2.2
			# Never take the strip between the camera and the traveler. The fox used
			# to walk into that lane and either fill the frame or get its head cut
			# by the screen edge while the player stood still.
			var cam_gap := camera_eye.distance_to(spot)
			cost += smoothstep(8.0,4.2,cam_gap)*2.2
			var shot := floor_pos-camera_eye
			var shot_length := shot.length()
			if shot_length > 1.0:
				var axis := shot/shot_length
				var along := (spot-camera_eye).dot(axis)
				if along > 0.0 and along < shot_length:
					cost += smoothstep(2.8,0.8,((spot-camera_eye)-axis*along).length())*3.6
			if cost < best:
				best = cost
				goal = spot
		return
	following = false
	var axis := (floor_pos-enemy.position).slide(Vector3.UP).normalized()
	if axis.length_squared() < 0.01:
		axis = enemy.global_basis.z.normalized()
	var sideways := axis.cross(Vector3.UP)
	var uses_tactics := tactical_fox(partner,enemy)
	if absf(sideways.dot(from_hero)) > (2.15 if uses_tactics else 1.3):
		side = signf(sideways.dot(from_hero))
	var draw: Vector3
	var distance := Space.flat(floor_pos-enemy.position).length()
	match partner.kind:
		0:
			intent = Intent.ORBIT
			var range_to_foe := 3.45+0.48*sin(world.t*1.6)
			var angle := FOX_FLANK_ANGLE+0.32*sin(world.t*0.94)
			if uses_tactics:
				angle = 1.55 if combat.staff_age < 0.0 else 1.84
				range_to_foe = 3.18 if enemy.recovery > 0.0 else 3.75
			draw = enemy.position+axis.rotated(Vector3.UP,side*angle)*range_to_foe
		1:
			intent = Intent.GUARD
			draw = floor_pos+axis*(1.1 if enemy.windup <= 0.0 else 0.4)+sideways*side*2.75
		_:
			intent = Intent.SCREEN
			draw = enemy.position+axis*clampf(distance-1.2,3.6,4.7)+sideways*side*2.65
	if in_danger:
		intent = Intent.EVADE
		draw = partner.position+sideways*side*(3.65 if partner.kind == 0 else 2.72)+axis*0.66
		if uses_tactics:
			var from_strike := Space.flat(partner.position-enemy.move_end)
			var lane_side: Vector3 = combat.guardian.facing.cross(Vector3.UP)
			if from_strike.dot(Space.flat(lane_side)) < 0.0:
				lane_side = -lane_side
			draw = partner.position+lane_side*3.65-axis*0.46
			if enemy.guard_style == 1:
				var out := (partner.position-enemy.position).slide(Vector3.UP).normalized()
				draw = partner.position+(out+lane_side*0.30).normalized()*4.1
			if enemy.guard_style == 2:
				draw = partner.position+(partner.position-enemy.move_end).slide(Vector3.UP).normalized()*3.75
	goal = best_ground(partner,enemy,floor_pos,draw,axis,sideways)

func best_ground(partner: Beast, enemy: Beast, floor_pos: Vector3, draw: Vector3, axis: Vector3, sideways: Vector3) -> Vector3:
	var origins: Array[Vector3] = [
		draw, draw+sideways*side*1.4, draw-sideways*side*1.4, draw+axis*1.7,
		draw-axis*0.94, floor_pos+axis*2.8+sideways*side*2.5, floor_pos+axis*1.4-sideways*side*3.2,
	]
	var min_cost := INF
	var best := partner.position
	var predicted_yaw := partner.rotation.y
	for candidate in origins:
		var hero_gap := Space.flat(floor_pos-candidate).length()
		if hero_gap < 1.72 or hero_gap > float(LEASH[partner.kind])+0.4:
			continue
		var blockers: Array[Vector3] = combat.blockers(candidate,partner)
		if not world.body_fits(candidate,predicted_yaw,partner.kind,blockers):
			continue
		var danger := body_threat(enemy,candidate,predicted_yaw,partner.kind)
		var in_player_line := Space.lane_contact(candidate,floor_pos,enemy.position,0.38,0.52)
		var travel := Space.flat(candidate-partner.position).length()
		var cost := travel*0.46+Space.flat(candidate-draw).length()*0.84
		cost += 18.0 if danger else 0.0
		cost += 3.4 if in_player_line else 0.0
		if tactical_fox(partner,enemy):
			var crosses_lane := Geometry3D.get_closest_points_between_segments(
				partner.position.slide(Vector3.UP),candidate.slide(Vector3.UP),
				floor_pos.slide(Vector3.UP),enemy.position.slide(Vector3.UP))
			cost += 3.0 if crosses_lane[0].distance_to(crosses_lane[1]) < 0.85 and not in_player_line else 0.0
			cost += 5.4 if Space.lane_contact(candidate,floor_pos,enemy.position,0.85,0.60) else 0.0
			if world.framing != null:
				var eye: Vector3 = world.camera.position
				var camera_cost: float = world.framing.obstruction(candidate+Vector3.UP*1.28,floor_pos+Vector3.UP*1.25,eye,1.36)
				cost += camera_cost*1.7
			var path := (candidate-partner.position).slide(Vector3.UP).limit_length(2.15)
			var first_step: Vector3 = combat.body_move(partner.position,partner.position+path,predicted_yaw,partner.kind,combat.blockers(partner.position,partner))
			cost += Space.flat(first_step-partner.position-path).length()*0.55
		if cost < min_cost:
			min_cost = cost
			best = candidate
	return Land.grounded(best)

func steer(partner: Beast, enemy: Beast, delta: float) -> void:
	var displacement := (goal-partner.position).slide(Vector3.UP)
	if displacement.length() < (0.46 if intent != Intent.EVADE else 0.26):
		partner.moving = 0.0
		pace = move_toward(pace,0.0,delta*16.0)
		if is_instance_valid(enemy):
			var toward := (enemy.position-partner.position).slide(Vector3.UP)
			combat.turn(partner,world.heading(toward),delta*(0.73 if partner.kind == 0 else 0.45))
		return
	var direction := displacement.normalized()
	var speed: float = PACE[partner.kind]
	if intent == Intent.EVADE:
		speed *= 1.34
	elif intent == Intent.WATCH:
		speed *= 0.57
	pace = move_toward(pace,speed,delta*(27.0 if partner.kind == 0 else 17.0))
	var pivot := partner.position
	combat.turn(partner,world.heading(direction),delta*(1.2 if partner.kind == 0 else 0.83))
	var stride := minf(displacement.length(),pace*delta)
	combat.move_beast(partner,pivot+direction*stride,delta)
	if partner.moving < pace*0.33 and stride > 0.026:
		var start := partner.position
		var blockers: Array[Vector3] = combat.blockers(start,partner)
		var best_step := start
		var clearance := 0.0
		for turn in [side*0.91,-side*0.91,side*1.45,-side*1.45]:
			var sidestep := direction.rotated(Vector3.UP,turn)
			var step: Vector3 = combat.body_move(start,start+sidestep*stride*0.79,partner.rotation.y,partner.kind,blockers)
			var progress := start.distance_squared_to(step)
			if progress > clearance and world.body_fits(step,partner.rotation.y,partner.kind,blockers):
				best_step = step
				clearance = progress
		combat.move_beast(partner,best_step,delta)
	repositioned[partner.kind] += Space.flat(partner.position-pivot).length()

func point_threat(enemy: Beast, at: Vector3, radius: float) -> bool:
	if enemy.windup <= 0.0:
		return false
	if enemy.id == 8:
		return combat.guardian.covers(enemy,at,radius,true)
	if enemy.kind == 2:
		return Space.flat(at-enemy.move_end).length() <= float(combat.WIDTH[2])+radius
	return Space.lane_contact(at,enemy.move_from,enemy.move_end,float(combat.WIDTH[enemy.kind]),radius)

func body_threat(enemy: Beast, at: Vector3, heading: float, kind: int) -> bool:
	if enemy.windup <= 0.0:
		return false
	for shape in Space.body(at,heading,kind):
		if point_threat(enemy,shape,shape.y):
			return true
	return false
