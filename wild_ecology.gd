extends RefCounted

const Beast = preload("res://beast.gd")
const Space = preload("res://combat_space.gd")
const Land = preload("res://landscape.gd")

const VISION := [11.5,13.5,15.0,14.0,8.8,14.5]
const LEASH := [17.5,19.5,17.0,21.5,12.0,19.0]
const TURN := [3.95,3.60,3.25,3.85,2.45,3.50]
const WALK := [3.85,3.15,3.85,4.15,2.35,3.10]
const CONTACT := [3.35,6.8,3.65,4.55,3.05,5.8]
const BUFFER := [2.4,5.2,2.6,3.4,1.85,4.5]
const NOTICE := [0.35,0.28,0.22,0.18,0.44,0.30]
const RESET_DELAY := [4.0,4.2,4.5,4.8,3.6,4.5]
# Standoff distance while another beast owns the approach. The ranged species
# work from the outer ring; the shell beast closes only to land its water ring.
const STAGING := [4.2,5.6,4.4,4.7,4.1,4.8]
const CUES := [
	"压身收尾 · 留意扑击","角间蓄风 · 横离风线","前足扬起 · 退开落点",
	"独角压低 · 避开直线","鳞甲合拢 · 离开水环","金瞳聚光 · 横离光路",
]

var host: Node3D
var combat: RefCounted
var last_commit := -1
var last_commit_time := -100.0

func _init(world: Node3D, controller: RefCounted) -> void:
	host = world
	combat = controller

func shift(beast: Beast, next: String) -> void:
	if beast.wild_intent == next:
		return
	beast.wild_intent = next
	if host.playtest.enabled and next in ["watch","pursue","return"]:
		host.playtest.emit("wild_intent",{"actor":beast.id,"species":beast.kind,"intent":next})

func line_clear(from: Vector3, to: Vector3) -> bool:
	if absf(from.y-to.y) > 3.15 or not Space.lane_clear(from,to,0.045,host.spatial_obstacles):
		return false
	if host.habitat != null and not Space.lane_clear(from,to,0.035,host.habitat.station_obstacles(from.lerp(to,0.5))):
		return false
	for sample in [0.25,0.50,0.75]:
		var at := from.lerp(to,sample)
		if Land.elevation(at.x,at.z) > at.y+0.75:
			return false
	return true

func senses(beast: Beast, at: Vector3, pace: float) -> bool:
	var offset := (at-beast.position).slide(Vector3.UP)
	var gap := offset.length()
	var vision := float(VISION[beast.kind])
	if host.tactics != null:
		vision = host.tactics.alert_range(beast.kind,vision)
	var in_cone := gap < vision and -beast.global_basis.z.normalized().dot(offset.normalized()) > (0.15 if beast.wild_engaged else 0.50)
	var heard := gap <= (4.5 if beast.wild_engaged else (4.2 if pace > 3.35 else 1.55))
	return (in_cone or heard) and line_clear(beast.position,at)

func is_opening_fox(beast: Beast) -> bool:
	return beast.id == 0 and ((host.opening != null and not host.opening.departed) or host.tutorial != null)

func territorial(beast: Beast, at: Vector3) -> bool:
	if beast.kind == 2:
		return true
	if beast.kind == 5 and beast.id == 21:
		return true
	if float(host.t) > 2.0:
		match beast.kind:
			1:
				return Space.flat(at-beast.position).length_squared() < 28.0
			3:
				return Space.flat(at-beast.home).length_squared() < 110.0
			4:
				return Space.flat(at-beast.home).length_squared() < 42.0
			5:
				return Space.flat(at-beast.home).length_squared() < 90.0
	return false

func is_foe(beast: Beast, at: Vector3) -> bool:
	return beast.hp > 0.0 and not beast.owned and absf(beast.position.y-at.y) < 2.8 and Space.flat(beast.position-at).length_squared() < 110.0

func present(beast: Beast, at: Vector3) -> bool:
	return is_foe(beast,at) and (beast.id == 8 or beast.wild_engaged or beast.move_age >= 0.0)

func rivals(beast: Beast, at: Vector3) -> Array[Beast]:
	var nearby: Array[Beast] = []
	for other: Beast in host.beasts:
		if other != beast and present(other,at):
			nearby.append(other)
	return nearby

func ranged(beast: Beast) -> bool:
	return beast.kind in [1,5]

func slot_open(beast: Beast, at: Vector3, group: Array[Beast] = []) -> bool:
	var beast_ranged := ranged(beast)
	for rival: Beast in host.beasts:
		if rival == beast or rival.hp <= 0.0 or rival.position.distance_squared_to(at) > 150.0:
			continue
		var rival_ranged: bool = ranged(rival) or (host.frontier != null and host.frontier.casts.has(rival.id))
		# Allow one ranged beast (or volley) to pressure concurrently with a melee beast,
		# while keeping two melee commits or two ranged casts from stacking at the exact same moment.
		if beast_ranged:
			if rival_ranged and (rival.windup > 0.0 or (rival.move_age >= 0.0 and not rival.move_impact)):
				return false
			continue
		if rival_ranged:
			continue
		if rival.windup > 0.0 or (rival.move_age >= 0.0 and (group.is_empty() or not rival.move_impact or rival.move_hit)):
			return false
	if not group.is_empty() and last_commit == beast.id and host.t-last_commit_time < 1.1:
		for rival in group:
			if ranged(rival) == beast_ranged and rival.cooldown <= 0.15 and rival.recovery <= 0.10 and attack_position(rival,at):
				return false
	return true

func note_commit(beast: Beast) -> void:
	last_commit = beast.id
	last_commit_time = host.t

func attack_position(beast: Beast, at: Vector3) -> bool:
	var offset := (at-beast.position).slide(Vector3.UP)
	var gap: float = combat.player_gap(beast.position,at,offset.length())
	var reach := float(CONTACT[beast.kind])
	if beast.id == 8:
		reach = 5.1
	return gap <= reach and line_clear(beast.position,at)

func firing_lane(beast: Beast, at: Vector3, group: Array[Beast]) -> bool:
	for rival in group:
		for part in Space.body(rival.position,rival.rotation.y,rival.kind):
			if Space.lane_contact(part,beast.position,at,0.30,part.y):
				return false
	return true

func group_step(beast: Beast, at: Vector3, forward: Vector3, delta: float, group: Array[Beast]) -> void:
	var k := beast.kind
	var staging := float(STAGING[k])+float(combat.mount_approach_room(beast.position))*0.55
	var ready := beast.cooldown < 0.32 and slot_open(beast,at,group)
	var radius := staging
	if ready and not ranged(beast):
		radius = (2.72 if k == 4 else float(CONTACT[k])-0.20)+float(combat.mount_approach_room(beast.position))*0.56
	var away := -forward
	var rear := Vector3.BACK.rotated(Vector3.UP,host.yaw)
	var obstacles: Array[Vector3] = combat.blockers(beast.position,beast)
	var best := INF
	var destination := beast.position
	var route := Vector3.ZERO
	for angle: float in [0.0,0.42,-0.42,0.85,-0.85,1.32,-1.32,1.85,-1.85,PI]:
		var radial := away.rotated(Vector3.UP,angle)
		var candidate := Land.grounded(at+radial*radius)
		if absf(candidate.y-at.y) > 1.6 or Space.flat(candidate-beast.home).length() > float(LEASH[k])-0.4:
			continue
		var yaw: float = host.heading(-radial)
		if not host.body_fits(candidate,yaw,k,combat.blockers(candidate,beast)) or not line_clear(candidate,at):
			continue
		var course := (candidate-beast.position).slide(Vector3.UP)
		var probe := course.limit_length(0.85)
		var step: Vector3 = combat.body_move(beast.position,beast.position+probe,beast.rotation.y,k,obstacles)
		var progress := Space.flat(step-beast.position).dot(Space.flat(probe.normalized()))
		var score := absf(angle)*0.68+(probe.length()-progress)*4.8
		score += smoothstep(0.54,0.98,rear.dot(radial))*1.55
		for rival in group:
			var rival_direction := (rival.position-at).slide(Vector3.UP).normalized()
			var separation := Space.flat(rival.position-candidate).length()
			score += 4.4*smoothstep(0.30,0.94,radial.dot(rival_direction))
			score += maxf(0.0,3.8-separation)*1.6
			# Avoid crossing a committed approach or standing in its follow-through.
			if rival.windup > 0.0 and Space.lane_contact(candidate,rival.move_from,rival.move_end,0.55,float(Space.BODY_RADIUS[k])):
				score += 4.0
		if score < best:
			best = score
			destination = candidate
			route = course
	if best == INF:
		# A pocket in the terrain can fit no ideal slot. Work around the flank
		# from the current position instead of walking through the player.
		route = (away*0.72+forward.cross(Vector3.UP)*beast.wild_side).normalized()
		destination = beast.position+route
	var distance := Space.flat(destination-beast.position).length()
	if distance < 0.30:
		var orbit := (forward.cross(Vector3.UP)*beast.wild_side+forward*0.18).normalized()
		shift(beast,"flank")
		stride(beast,orbit,float(WALK[k])*0.58,delta,false)
		return
	shift(beast,"flank")
	var course := route.normalized()
	# Turn into long flank runs, but keep the head on the player on short steps.
	var turn_into_step := distance > 1.0 and course.dot(forward) < 0.28
	stride(beast,course,float(WALK[k])*lerpf(0.52,1.18,smoothstep(0.25,1.4,distance)),delta,turn_into_step)

func step(beast: Beast, at: Vector3, delta: float) -> void:
	var k := beast.kind
	var to_hero := (at-beast.position).slide(Vector3.UP)
	var gap := to_hero.length()
	var visible := senses(beast,at,host.velocity.length())
	if is_inf(beast.wild_last_hp):
		beast.wild_side = -1.0 if beast.id % 2 == 0 else 1.0
	var hurt := beast.hp < minf(beast.wild_last_hp,Beast.HEALTH[k])-0.25
	beast.wild_last_hp = beast.hp
	var safe: bool = host.shrine_guard(at) or host.shrine_guard(beast.position)
	var beyond := maxf(Space.flat(beast.home-beast.position).length(),Space.flat(beast.home-at).length()-1.7) > float(LEASH[k])
	if not safe and not beyond and (visible or hurt and gap < 14.0):
		beast.wild_known = at
		beast.wild_memory = RESET_DELAY[k]
		if hurt:
			beast.wild_provoked = true
		elif k == 0 and not is_opening_fox(beast):
			for ally: Beast in host.beasts:
				if ally != beast and ally.hp > 0.0 and not ally.owned and ally.wild_engaged and ally.position.distance_squared_to(beast.position) < 72.0:
					beast.wild_provoked = true
					break
		if beast.wild_provoked or territorial(beast,at) or (k == 0 and beast.hp <= Beast.HEALTH[0]*0.43 and gap < 4.5):
			beast.wild_notice = minf(1.0,beast.wild_notice+delta/float(NOTICE[k]))
	else:
		beast.wild_memory = maxf(0.0,beast.wild_memory-delta)
		beast.wild_notice = maxf(0.0,beast.wild_notice-0.4*delta)
	if safe or beyond or beast.wild_memory <= 0.0:
		beast.wild_engaged = false
		beast.wild_provoked = false
		beast.wild_notice = 0.0
		beast.wild_chain = 0
		beast.wild_close_push = false
		var home := (beast.home-beast.position).slide(Vector3.UP)
		if home.length() > 3.1:
			shift(beast,"return")
			stride(beast,home.normalized(),2.6,delta)
		else:
			roam(beast,at,gap,delta)
		return
	beast.wild_engaged = beast.wild_engaged or beast.wild_notice >= 0.99
	if not beast.wild_engaged:
		shift(beast,"watch")
		beast.moving = 0.0
		face(beast,to_hero,delta*0.75)
		return
	var path := (beast.wild_known-beast.position).slide(Vector3.UP)
	var group := rivals(beast,at)
	if not visible and not hurt and path.length() > 1.4 and group.is_empty():
		shift(beast,"pursue")
		stride(beast,path.normalized(),float(WALK[k])*0.95,delta)
		return
	if gap <= 0.05:
		beast.moving = 0.0
		return
	var forward := to_hero/gap
	var opening_fox := is_opening_fox(beast)
	face(beast,forward,delta*(1.0 if opening_fox else 1.45))
	var aligned := -beast.global_basis.z.normalized().dot(forward)
	var contact_gap: float = combat.player_gap(beast.position,at,gap)
	var attack_range := 3.05 if opening_fox else float(CONTACT[k])
	var clear := line_clear(beast.position,at)
	var cornered_fox := k == 0 and beast.hp <= Beast.HEALTH[0]*0.43 and contact_gap <= attack_range
	var min_align := 0.55 if k in [2,4] else (0.62 if cornered_fox else (0.945 if opening_fox else (0.84 if k in [1,5] else 0.78)))
	var angle_ok := k == 4 or aligned > min_align
	var aware := visible or ((k == 4 or cornered_fox) and gap < 3.6)
	var can_commit := aware and clear and angle_ok and beast.cooldown <= 0.0 and slot_open(beast,at,group)
	if can_commit and not group.is_empty():
		var volley_lane := k in [0,3] and gap >= 4.4 and firing_lane(beast,at,group)
		can_commit = volley_lane or (attack_position(beast,at) and (not ranged(beast) or contact_gap < 2.35 or firing_lane(beast,at,group)))
		if k == 4:
			can_commit = can_commit and aligned > 0.65
	if can_commit and k in [0,3] and not opening_fox and gap >= (4.4 if k == 0 else 5.0) and host.frontier != null and host.frontier.wild_volley(beast,gap,delta,true):
		shift(beast,"cast")
		note_commit(beast)
		return
	if can_commit and contact_gap <= attack_range:
		var aim_at := at
		if not opening_fox:
			var lead: Vector3 = host.velocity.slide(Vector3.UP)*(0.15 if k in [1,5] else 0.22)
			var candidate := Land.grounded(at+lead.limit_length(1.15))
			if line_clear(beast.position,candidate):
				aim_at = candidate
				face(beast,(aim_at-beast.position).slide(Vector3.UP).normalized(),delta*4.0)
		beast.wild_close_push = not opening_fox and k in [1,5] and contact_gap < 2.35
		shift(beast,"commit")
		combat.start_move(beast,aim_at,null,false,true,not group.is_empty())
		note_commit(beast)
		return
	if not group.is_empty():
		group_step(beast,at,forward,delta,group)
		return
	if not visible and path.length() <= 1.4:
		shift(beast,"search")
		beast.moving = 0.0
		face(beast,-beast.global_basis.z.rotated(Vector3.UP,beast.wild_side*0.55),delta*0.75)
		return
	var tangent := forward.cross(Vector3.UP)*beast.wild_side
	var desired := forward
	var speed := 2.55 if opening_fox else float(WALK[k])
	if not clear or beast.wild_blocked > 0.28:
		desired = (forward*0.47+tangent).normalized()
	elif opening_fox and contact_gap < 1.82:
		desired = (-forward*0.74+tangent*0.67).normalized()
		speed *= 0.69
	elif contact_gap < float(BUFFER[k])*0.65 and k in [1,5]:
		desired = (-forward*0.74+tangent*0.67).normalized()
		speed *= 0.85
	elif contact_gap <= attack_range:
		if opening_fox:
			desired = (tangent+forward*0.17).normalized()
			speed *= 0.69
		else:
			desired = (tangent*0.86+forward*0.32).normalized()
			speed *= 0.82
	shift(beast,"pursue" if contact_gap > attack_range else "flank")
	stride(beast,desired,speed,delta,false)

func roam(beast: Beast, at: Vector3, player_gap: float, delta: float) -> void:
	shift(beast,"roam")
	if player_gap < 2.35:
		# Parking beside the traveler cannot mean going blind: a beast that stops facing away never
		# gets them back into its cone, so it turns to watch and gives ground out of its own shoulders.
		var away := (beast.position-at).slide(Vector3.UP).normalized()
		face(beast,-away,delta*0.62)
		stride(beast,away,float(WALK[beast.kind])*0.34,delta,false)
		return
	var angle: float = host.t*0.33+beast.id
	var center := beast.home+Vector3(cos(angle),0,sin(angle))*1.8
	var path := (center-beast.position).slide(Vector3.UP)
	if path.length_squared() < 0.05:
		beast.moving = 0.0
		return
	stride(beast,path.normalized(),minf(path.length()*1.2,1.2),delta,player_gap > 5.4)

func face(beast: Beast, direction: Vector3, delta: float) -> void:
	if direction.length_squared() < 0.01:
		return
	var before := beast.rotation.y
	combat.turn(beast,host.heading(direction),delta,TURN[beast.kind])
	beast.wild_turn = clampf(angle_difference(before,beast.rotation.y)/maxf(0.001,delta*float(TURN[beast.kind])),-1.0,1.0)

func stride(beast: Beast, direction: Vector3, speed: float, delta: float, align := true) -> void:
	if beast.wild_escape > 0.0:
		# Grinding on the spot never opens a way out. A beast that has pushed at the same shoulder for
		# a second takes its body back along its own axis, which parts the rock without a turn.
		beast.wild_escape = maxf(0.0,beast.wild_escape-delta)
		direction = -direction
		align = false
	if align:
		face(beast,direction,delta)
	var forward := -beast.global_basis.z.slide(Vector3.UP).normalized()
	var motion := clampf(0.50+forward.dot(direction)*0.50,0.40,1.0)
	if beast.ember_mark > 0.0:
		motion *= 0.63
	var from := beast.position
	combat.move_beast(beast,from+direction*(speed*motion*delta),delta)
	if beast.moving < speed*0.19:
		beast.wild_blocked += delta
		if beast.wild_blocked > 1.1:
			beast.wild_side = -beast.wild_side
			beast.wild_blocked = 0.15
			beast.wild_escape = 0.8
	else:
		beast.wild_blocked = maxf(0.0,beast.wild_blocked-delta*1.4)
