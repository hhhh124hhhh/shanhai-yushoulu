extends RefCounted

const Beast = preload("res://beast.gd")
const Space = preload("res://combat_space.gd")
const Land = preload("res://landscape.gd")

const VISION := [10.5,12.0,13.5,11.6,7.2,13.0]
const LEASH := [13.0,15.0,12.2,17.0,8.4,14.5]
const TURN := [3.75,3.0,2.45,2.7,1.75,2.7]
const WALK := [2.55,2.35,3.30,2.55,1.90,2.30]
const CONTACT := [3.05,6.2,3.35,4.15,2.85,5.0]
const BUFFER := [2.8,5.2,2.75,3.7,1.65,4.4]
const NOTICE := [0.38,0.52,0.64,0.51,0.72,0.63]
const RESET_DELAY := [2.2,2.8,2.14,2.15,2.75,2.45]
const CUES := [
	"压身收尾 · 留意扑击","角间蓄风 · 横离风线","前足扬起 · 退开落点",
	"独角压低 · 避开直线","鳞甲合拢 · 离开水环","金瞳聚光 · 横离光路",
]

var host: Node3D
var combat: RefCounted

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
	var heard := gap <= (4.2 if pace > 3.35 else 1.55)
	return (in_cone or heard) and line_clear(beast.position,at)

func territorial(beast: Beast, at: Vector3) -> bool:
	if beast.kind == 2:
		return true
	if beast.kind in [3,4] and float(host.t) > 6.0:
		return Space.flat(at-beast.home).length_squared() < (32.0 if beast.kind == 3 else 10.0)
	return false

func slot_open(beast: Beast, at: Vector3) -> bool:
	for rival: Beast in host.beasts:
		if rival == beast or rival.hp <= 0.0 or rival.position.distance_squared_to(at) > 150.0:
			continue
		if rival.windup > 0.0 or rival.move_age >= 0.0:
			return false
		if host.frontier != null and host.frontier.casts.has(rival.id):
			return false
	return true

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
		if beast.wild_provoked or territorial(beast,at) or (k == 0 and beast.hp <= Beast.HEALTH[0]*0.43 and gap < 4.5):
			beast.wild_notice = minf(1.0,beast.wild_notice+delta/float(NOTICE[k]))
	else:
		beast.wild_memory = maxf(0.0,beast.wild_memory-delta)
		beast.wild_notice = maxf(0.0,beast.wild_notice-0.4*delta)
	if safe or beyond or beast.wild_memory <= 0.0:
		beast.wild_engaged = false
		beast.wild_provoked = false
		beast.wild_notice = 0.0
		var home := (beast.home-beast.position).slide(Vector3.UP)
		if home.length() > 3.1:
			shift(beast,"return")
			stride(beast,home.normalized(),1.9,delta)
		else:
			roam(beast,at,gap,delta)
		return
	beast.wild_engaged = beast.wild_engaged or beast.wild_notice >= 0.99
	if not beast.wild_engaged:
		shift(beast,"watch")
		beast.moving = 0.0
		face(beast,to_hero,delta*0.62)
		return
	var path := (beast.wild_known-beast.position).slide(Vector3.UP)
	if not visible and not hurt and path.length() > 1.4:
		shift(beast,"pursue")
		stride(beast,path.normalized(),float(WALK[k])*0.88,delta)
		return
	if gap <= 0.05:
		beast.moving = 0.0
		return
	var forward := to_hero/gap
	face(beast,forward,delta)
	var aligned := -beast.global_basis.z.normalized().dot(forward)
	var contact_gap: float = combat.player_gap(beast.position,at,gap)
	var attack_range := float(CONTACT[k])
	var clear := line_clear(beast.position,at)
	var cornered_fox := k == 0 and beast.hp <= Beast.HEALTH[0]*0.43 and contact_gap <= attack_range
	var angle_ok := k == 4 or aligned > (0.62 if cornered_fox else 0.945)
	var aware := visible or ((k == 4 or cornered_fox) and gap < 3.1)
	var can_commit := aware and clear and angle_ok and beast.cooldown <= 0.0 and slot_open(beast,at)
	if can_commit and k == 0 and gap >= 5.0 and host.frontier != null and host.frontier.wild_volley(beast,gap,delta,true):
		shift(beast,"cast")
		return
	if can_commit and contact_gap <= attack_range and (k not in [1,5] or contact_gap >= 2.0):
		shift(beast,"commit")
		combat.start_move(beast,at,null,false,true)
		return
	if not visible and path.length() <= 1.4:
		shift(beast,"search")
		beast.moving = 0.0
		face(beast,-beast.global_basis.z.rotated(Vector3.UP,beast.wild_side*0.55),delta*0.55)
		return
	var tangent := forward.cross(Vector3.UP)*beast.wild_side
	var desired := forward
	var speed := float(WALK[k])
	if not clear or beast.wild_blocked > 0.28:
		desired = (forward*0.47+tangent).normalized()
	elif contact_gap < float(BUFFER[k])*0.65 and k in [0,1,5]:
		desired = (-forward*0.74+tangent*0.67).normalized()
		speed *= 0.69
	elif contact_gap <= attack_range:
		if k in [2,4] and aligned > 0.80 and beast.cooldown > 0.0:
			shift(beast,"brace")
			beast.moving = 0.0
			return
		desired = (tangent+forward*0.17).normalized()
		speed *= 0.69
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
