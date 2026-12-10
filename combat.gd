extends RefCounted

const PlaytestLog = preload("res://playtest_log.gd")

const Space = preload("res://combat_space.gd")
const Studies = preload("res://companion_studies.gd")
const Motion = preload("res://combat_motion.gd")
const PartnerBrain = preload("res://partner_brain.gd")
const Guardian = preload("res://guardian.gd")
const FX = preload("res://combat_fx.gd")
const Land = preload("res://landscape.gd")
const Traveler = preload("res://traveler.gd")
const Beast = preload("res://beast.gd")
const WildEcology = preload("res://wild_ecology.gd")
const IMPACT := [0.42,0.56,0.72,0.46,0.74,0.58]
const FINISH := [0.76,0.98,1.24,0.88,1.32,1.06]
const WIDTH := [0.74,0.84,2.35,1.06,2.05,1.35]
const REACH := [3.15,7.6,1.45,4.65,1.1,6.4]
const START_RANGE := [3.35,5.6,3.65,4.1,3.4,5.4]
# A fox is kept HEAD_REACH+HEAD_RADIUS off the quarry by its own snout proxy, so the bite lane must reach the snout, not the torso.
const FOX_BITE: float = Space.HEAD_REACH[0]+Space.HEAD_RADIUS[0]+WIDTH[0]
const ALLY_START_RANGE := [3.75,5.3,4.65,4.4,4.3,5.0]
# The blade is culled at 18 m^2 in staff_collision, so a swing really does sweep
# 4.24 m. The aim assist has to cover that same ground. It used to stop at 3.55 m
# inside a 66 deg cone, which left exactly two holes a traveler walks into: a
# beast at four paces, and standing still while only the camera turns - the body
# yaw never follows the camera, so the swing sailed past a target the player was
# looking straight at. Now the assist opens at whatever the strike can touch.
const AIM_REACH := 4.2
# From the saddle the mount's neck and shoulders sit between the rider and the
# quarry, so the mounted cut aims past the body the foot version would stand in.
const AIM_MOUNT_REACH := 5.6
const AIM_BIAS := 0.25

var world: Node3D
var playtest: PlaytestLog
var vfx: FX
var guardian: Guardian
var brain: PartnerBrain
var staff_age := -1.0
var staff_buffer := 0.0
var buffered_heavy := false
var chain_window := 0.0
var alternate_swing := false
var staff_yaw := 0.0
var staff_hit := false
var staff_whoosh := false
var blade := PackedVector3Array()
var blade_age := 0.0
var ally_target: Beast
var ally_wait := 0.0
var staff_contacts := 0
var staff_whiffs := 0
var whiff_notice := 0.0
var arts_cast := [0,0,0,0,0,0]
var arts_hit := [0,0,0,0,0,0]
var interrupts := 0
var avoided := [0,0,0,0,0,0]
var recovery_hold := 0.0

var wild: WildEcology

func _init(host: Node3D) -> void:
	world = host
	wild = WildEcology.new(world,self)
	playtest = host.playtest
	vfx = FX.new()
	world.add_child(vfx)
	guardian = Guardian.new(world,self)
	world.add_child(guardian)
	brain = PartnerBrain.new(world,self)
	world.add_child(brain)

func blockers(at: Vector3, omit: Node3D, include_player := true) -> Array[Vector3]:
	var result := scenery(at)
	result.append_array(bodies(at,omit,include_player))
	return result

func scenery(at: Vector3) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for obstacle in world.spatial_obstacles:
		if Space.flat(at-obstacle).length_squared() < 49.0:
			result.append(obstacle)
	if world.habitat != null:
		result.append_array(world.habitat.station_obstacles(at))
	return result

func bodies(at: Vector3, omit: Node3D, include_player := true) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for beast in world.beasts:
		if beast != omit and absf(beast.position.y-at.y) < 2.4 and Space.flat(at-beast.position).length_squared() < 49.0:
			result.append_array(Space.body(beast.position,beast.rotation.y,beast.kind))
	if is_instance_valid(world.companion) and world.companion != omit and (not world.mounted or include_player):
		var ally: Beast = world.companion
		if absf(ally.position.y-at.y) < 2.4 and Space.flat(at-ally.position).length_squared() < 49.0:
			result.append_array(Space.body(ally.position,ally.rotation.y,ally.kind))
	if include_player and not world.mounted:
		result.append(Space.disc(world.player.position,Space.WALK_RADIUS))
	return result

func player_move(from: Vector3, to: Vector3, mounted: bool) -> Vector3:
	var obstacles := blockers(from,world.companion if mounted else null,false)
	if not mounted:
		return Space.move(from,to,Space.WALK_RADIUS,obstacles)
	return body_move(from,to,world.companion.rotation.y,world.active,obstacles)

func mount_approach_room(from: Vector3) -> float:
	if not world.mounted or not is_instance_valid(world.companion):
		return 0.0
	var ally: Beast = world.companion
	var toward := Space.flat(from-ally.position).normalized()
	var reach := float(Space.BODY_RADIUS[ally.kind])
	for part in Space.body(ally.position,ally.rotation.y,ally.kind):
		reach = maxf(reach,Space.flat(part-ally.position).dot(toward)+part.y)
	return clampf(reach-Space.WALK_RADIUS,0.0,1.15)

func foot_clearance(at: Vector3) -> float:
	var clearance := INF
	for shape in blockers(at,null,false):
		clearance = minf(clearance,Space.flat(at-shape).length()-shape.y-Space.WALK_RADIUS)
	return clearance

func body_move(from: Vector3, to: Vector3, yaw: float, kind: int, obstacles: Array[Vector3]) -> Vector3:
	var frame := Space.body(Vector3.ZERO,yaw,kind)
	var result := to
	for sample in frame:
		var offset := Vector3(sample.x,0,sample.z)
		result = Space.move(from+offset,result+offset,sample.y,obstacles)-offset
	for sample in frame:
		var placed := result+Vector3(sample.x,0,sample.z)
		if not Space.clear(placed,sample.y-0.001,obstacles):
			# One proxy can deflect the body back into a proxy already processed.
			# Resolve the same translation against the union only for this case.
			var combined: Array[Vector3] = []
			for part in frame:
				for obstacle in obstacles:
					combined.append(Vector3(obstacle.x-part.x,obstacle.y+part.y,obstacle.z-part.z))
			result = Space.move(from,to,0.0,combined)
			break
	if kind < 2 or Space.flat(result-from).length_squared() < 0.000001 or not terrain_step_blocks(from,result,yaw,kind):
		return result
	# A collision slide can bend the route. Validate interpolated poses against
	# both footing and obstacle discs before shortening the step.
	var low := 0.0
	var high := 1.0
	for i in 5:
		var fraction := (low+high)*0.5
		var probe := from.lerp(result,fraction)
		var valid := not terrain_step_blocks(from,probe,yaw,kind)
		if valid:
			for part in frame:
				if not Space.clear(probe+Vector3(part.x,0,part.z),part.y-0.001,obstacles):
					valid = false
					break
		if not valid:
			high = fraction
		else:
			low = fraction
	return from.lerp(result,low)

func terrain_step_blocks(from: Vector3, to: Vector3, yaw: float, kind: int) -> bool:
	var base := Land.elevation(from.x,from.z)
	var floor := Land.elevation(to.x,to.z)
	if absf(floor-base) > 0.52+Space.flat(to-from).length()*0.52:
		return true
	var axis := Vector3.FORWARD.rotated(Vector3.UP,yaw)*float(Space.BODY_HALF_LENGTH[kind])*0.73
	for offset in [axis,-axis]:
		var origin: Vector3 = from+offset
		var end: Vector3 = to+offset
		var old_slope := absf(Land.elevation(origin.x,origin.z)-base)
		var slope := absf(Land.elevation(end.x,end.z)-floor)
		if slope > maxf(0.84+float(Space.BODY_RADIUS[kind])*0.22,old_slope+0.04):
			return true
	return false

func move_beast(beast: Beast, goal: Vector3, delta: float) -> void:
	var before := beast.position
	var moved := body_move(before,goal,beast.rotation.y,beast.kind,blockers(before,beast))
	beast.position = Land.grounded(moved)
	beast.moving = Space.flat(moved-before).length()/maxf(delta,0.001)

func separate_beast(beast: Beast, delta: float) -> void:
	var push := Space.separation(beast.position,beast.rotation.y,beast.kind,bodies(beast.position,beast,true))
	if push.length_squared() <= 0.0001:
		return
	var step := push.limit_length(minf(push.length(),maxf(delta,0.016)*6.5))
	var goal := beast.position+Vector3(step.x,0,step.y)
	var moved := body_move(beast.position,goal,beast.rotation.y,beast.kind,scenery(beast.position))
	beast.position = Land.grounded(moved)

func body_release(at: Vector3, yaw: float, kind: int, stone: Array[Vector3]) -> Vector2:
	var apart := Vector2.ZERO
	for sample in Space.body(at,yaw,kind):
		for obstacle in stone:
			var reach := float(sample.y)+float(obstacle.y)
			var from := Space.flat(sample-obstacle)
			if from.length_squared() < reach*reach and from.length_squared() > 0.000001:
				apart += from.normalized()*(reach-from.length())
	return apart

func turn(beast: Beast, angle: float, delta: float, limit := 0.0) -> void:
	var yaw := rotate_toward(beast.rotation.y,angle,limit*delta) if limit > 0.0 else lerp_angle(beast.rotation.y,angle,1.0-exp(-delta*11.0))
	var obstacles := blockers(beast.position,beast)
	for candidate: float in [yaw,lerp_angle(beast.rotation.y,yaw,0.42)]:
		var clear := true
		for sphere in Space.body(beast.position,candidate,beast.kind):
			if not Space.clear(sphere,sphere.y,obstacles):
				clear = false
				break
		if clear:
			beast.rotation.y = candidate
			return

func cancel_staff() -> void:
	if staff_age >= 0.0:
		playtest.emit("staff_result",{"status":"cancelled","age":staff_age})
	staff_age = -1.0
	staff_buffer = 0.0
	buffered_heavy = false
	chain_window = 0.0
	alternate_swing = false
	recovery_hold = 0.0

# Aiming is a promise made at the moment of commitment: take the beast the blade
# can actually reach and turn the swing onto it. Turning the body is cheap because
# world.gd eases player.rotation.y toward staff_yaw at 23/s while the swing runs.
func aim_yaw() -> float:
	var pick: Beast = null
	var best := INF
	var reach := AIM_MOUNT_REACH if world.mounted else AIM_REACH
	for enemy in world.beasts:
		if enemy == null:
			continue
		var offset: Vector3 = (enemy.position-world.player.position).slide(Vector3.UP)
		var gap := offset.length()
		if gap < 0.01 or gap > reach:
			continue
		var weight := gap+(AIM_BIAS if enemy != world.target else 0.0)
		if weight < best:
			best = weight
			pick = enemy
	if pick == null:
		return world.player.rotation.y
	return world.heading((pick.position-world.player.position).slide(Vector3.UP))

func start_staff(allow_buffer := false, heavy := false) -> void:
	if guardian.hero_stun > 0.0:
		playtest.emit("staff_result",{"status":"blocked","reason":"stunned"})
		return
	if world.boarding() or (world.mounted and world.companion.move_age >= 0.0):
		playtest.emit("staff_result",{"status":"blocked","reason":"boarding_or_mounted_art"})
		return
	if world.attack_cd > 0.0 or staff_age >= 0.0 or world.dodge_time > 0.01:
		var release: bool = staff_age >= Traveler.STAFF_CONTACT_END or (staff_age < 0.0 and world.attack_cd <= 0.10)
		if allow_buffer and (release or world.dodge_time > 0.0) and world.dodge_time <= 0.105:
			staff_buffer = 0.46 if staff_age >= 0.0 else 0.16
			buffered_heavy = heavy
			playtest.emit("staff_result",{"status":"buffered"})
		else:
			playtest.emit("staff_result",{"status":"blocked","reason":"commitment_or_cooldown"})
		return
	staff_buffer = 0.0
	buffered_heavy = false
	staff_age = 0.0
	world.player.staff_style = Traveler.StaffStyle.SWING
	if guardian.landed_vault and guardian.vault > 0.0 and world.active == 0:
		world.player.staff_style = Traveler.StaffStyle.VAULT
	elif guardian.riposte > 0.0 and world.active == 1:
		world.player.staff_style = Traveler.StaffStyle.RIPOSTE
	elif not world.mounted and not guardian.nearby():
		if world.tactics != null and is_instance_valid(world.target) and world.tactics.has_opening(world.target.id):
			world.player.staff_style = Traveler.StaffStyle.COUNTER
		elif heavy:
			world.player.staff_style = Traveler.StaffStyle.OVERHEAD
		elif alternate_swing and chain_window > 0.0:
			world.player.staff_style = Traveler.StaffStyle.RETURN
	world.attack_cd = Traveler.STAFF_DURATION/float(Traveler.STAFF_RATE[world.player.staff_style])+0.025
	chain_window = 0.0
	staff_yaw = aim_yaw()
	staff_hit = false
	staff_whoosh = false
	blade = world.player.weapon_segment()
	blade_age = 0.0
	playtest.emit("staff_result",{"status":"started","style":world.player.staff_style,"yaw":staff_yaw})
	world.play_sound("grip")

func staff_pose(delta: float) -> float:
	whiff_notice = maxf(0.0,whiff_notice-delta)
	chain_window = maxf(0.0,chain_window-delta)
	if staff_buffer > 0.0:
		staff_buffer = maxf(0.0,staff_buffer-delta)
		if staff_buffer > 0.0 and staff_age < 0.0 and world.attack_cd <= 0.0 and world.dodge_time <= 0.01:
			start_staff(false,buffered_heavy)
	if staff_age < 0.0:
		return -1.0
	if recovery_hold > 0.0:
		recovery_hold = maxf(0.0,recovery_hold-delta)
		return staff_age
	staff_age += delta*float(Traveler.STAFF_RATE[world.player.staff_style])
	if staff_age >= Traveler.STAFF_DURATION:
		if not staff_hit:
			staff_whiffs += 1
			playtest.emit("staff_result",{"status":"whiff"})
			report_whiff()
		alternate_swing = world.player.staff_style == Traveler.StaffStyle.SWING
		chain_window = 0.24
		staff_age = -1.0
	return staff_age

func staff_step() -> Vector3:
	if world.mounted or staff_age < 0.0 or recovery_hold > 0.0:
		return Vector3.ZERO
	var style: int = world.player.staff_style
	if style not in [Traveler.StaffStyle.RETURN,Traveler.StaffStyle.OVERHEAD,Traveler.StaffStyle.COUNTER]:
		return Vector3.ZERO
	var transfer := smoothstep(0.10,0.22,staff_age)*(1.0-smoothstep(0.23,0.35,staff_age))
	return Vector3.FORWARD.rotated(Vector3.UP,staff_yaw)*transfer*(2.9 if style == Traveler.StaffStyle.COUNTER else 1.7)

# A miss used to be completely silent, which reads as a broken button rather than
# a swing that went past. The ladder writes its own line and its own toasts, so
# this stays quiet while the teaching is running.
func report_whiff() -> void:
	if whiff_notice > 0.0:
		return
	whiff_notice = 2.4
	var ladder = world.get("tutorial")
	if ladder != null and not ladder.done:
		return
	var nearest := INF
	for enemy in world.beasts:
		if enemy == null:
			continue
		var gap: float = (enemy.position-world.player.position).slide(Vector3.UP).length()
		nearest = minf(nearest,gap)
	var reach := AIM_MOUNT_REACH if world.mounted else AIM_REACH
	if nearest == INF:
		world.notify("挥空了 · 附近没有目标",1.6)
	elif nearest > reach:
		world.notify("没打到 · 走近两步再出手",1.6)
	else:
		world.notify("被它让开了 · 等它落地再打",1.6)

func trace_staff() -> void:
	if staff_age < 0.0 or staff_age <= blade_age:
		return
	var segment: PackedVector3Array = world.player.weapon_segment()
	if staff_age >= Traveler.STAFF_WINDUP and blade_age < Traveler.STAFF_CONTACT_END:
		var interval := staff_age-blade_age
		var start := clampf((Traveler.STAFF_WINDUP-blade_age)/interval,0.0,1.0)
		var finish := clampf((Traveler.STAFF_CONTACT_END-blade_age)/interval,0.0,1.0)
		var base_start := blade[0].lerp(segment[0],start)
		var tip_start := blade[1].lerp(segment[1],start)
		var base_end := blade[0].lerp(segment[0],finish)
		var tip_end := blade[1].lerp(segment[1],finish)
		if not staff_whoosh:
			world.play_sound("staff_air",base_start)
			staff_whoosh = true
		vfx.weapon_trail(base_start,tip_start,base_end,tip_end)
		if not staff_hit:
			staff_collision(base_start,tip_start,base_end,tip_end)
	blade = segment
	blade_age = staff_age

func staff_collision(base_start: Vector3, tip_start: Vector3, base_end: Vector3, tip_end: Vector3) -> void:
	var travel := maxf(base_start.distance_to(base_end),tip_start.distance_to(tip_end))
	var samples := clampi(ceili(travel/0.075),4,10)
	var direction := Vector3.FORWARD.rotated(Vector3.UP,staff_yaw)
	var nearest: Beast
	var best := Vector3.INF
	var distance := INF
	var cull := 49.0 if world.mounted else 18.0
	for enemy in world.beasts:
		var offset: Vector3 = (enemy.position-world.player.position).slide(Vector3.UP)
		if offset.length_squared() > cull or direction.dot(offset) < -0.20:
			continue
		if world.mounted:
			var saddle_hit := mounted_contact(enemy,direction)
			if saddle_hit != Vector3.INF:
				var saddle_gap := base_start.distance_squared_to(saddle_hit)
				if saddle_gap < distance:
					nearest = enemy
					best = saddle_hit
					distance = saddle_gap
			continue
		for i in range(samples+1):
			var ratio := float(i)/samples
			var grip := base_start.lerp(base_end,ratio)
			var tip := tip_start.lerp(tip_end,ratio)
			var hit := target_contact(enemy,grip,tip)
			if hit != Vector3.INF and grip.distance_squared_to(hit) < distance:
				nearest = enemy
				best = hit
				distance = grip.distance_squared_to(hit)
	if nearest == null:
		return
	staff_hit = true
	staff_contacts += 1
	recovery_hold = Motion.STOP[0]
	var marked := nearest.ember_mark > 0.0
	var special := Vector2.ZERO
	if nearest.id == 8:
		special = guardian.staff_damage(nearest,best,direction,marked)
		if special.y < 0.2:
			world.player.impact_weight = maxf(world.player.impact_weight,0.37)
			world.player.impact_direction = world.player.global_basis.x.dot(-direction)
			recovery_hold = 0.016
			world.contact_feedback(4,best,direction)
			playtest.emit("staff_result",{"status":"guarded","target":nearest.id})
			world.damage(nearest,special.x,direction,special.y)
			return
		if special.y > 1.0:
			recovery_hold = Motion.STOP[world.player.staff_style]
	var signature: int = world.player.staff_style if nearest.id == 8 and special.y > 1.0 else 0
	playtest.emit("staff_result",{"status":"hit","target":nearest.id,"marked":marked,"counter":special.y > 1.0})
	if nearest.id == 8:
		world.contact_feedback(signature,best,direction)
	else:
		vfx.contact_stamp(1 if marked else 0,best,direction)
		world.camera_contact = 0.72 if marked else 0.45
		world.camera_contact_style = 1 if marked else 0
	nearest.ember_mark = 0.0
	vfx.update_mark(nearest,0.0)
	vfx.weapon_hit(best,direction,marked)
	if nearest.id != 8:
		world.play_sound("ember_break" if marked else ("staff_rock" if nearest.kind == 2 else "staff_hit"),best)
	if nearest.id == 8:
		world.damage(nearest,special.x,direction,special.y)
	else:
		var overhead: bool = world.player.staff_style == Traveler.StaffStyle.OVERHEAD
		var braced: bool = nearest.windup > 0.0
		var shell_block := nearest.kind == 4 and nearest.recovery <= 0.0 and (-nearest.global_basis.z).dot(-direction) > 0.34 and not marked
		var force := 0.24 if shell_block else (1.0 if marked else (0.85 if overhead and not braced else 0.52))
		if overhead and not shell_block:
			recovery_hold = Motion.STOP[1]
			world.player.impact_weight = maxf(world.player.impact_weight,0.25)
		var dmg := (24.0 if world.mounted else 21.0)+(5.0 if world.active == 3 else 0.0)+(13.0 if marked else 0.0)+(4.0 if overhead else 0.0)
		if shell_block:
			dmg *= 0.50
			world.play_sound("staff_rock",best)
			world.notify("旋龟玄甲护面 · 绕侧、长枪或等收势",1.1)
		world.damage(nearest,dmg,direction,force)
	if marked and special.y < 1.0:
		world.notify("击破余烬 · 追击",1.2)

func target_contact(beast: Beast, from: Vector3, tip: Vector3) -> Vector3:
	var axis := Vector3.FORWARD.rotated(Vector3.UP,beast.rotation.y)
	var radius: float = Space.BODY_RADIUS[beast.kind]
	var top: float = Space.HEAD_HEIGHT[beast.kind]
	var forward_extent: float = Space.BODY_HALF_LENGTH[beast.kind]
	var head := beast.position+axis*forward_extent
	var rear := beast.position-axis*forward_extent*0.55
	var point := Space.blade_contact(from,tip,head,top,radius*0.82)
	return point if point != Vector3.INF else Space.blade_contact(from,tip,rear,top*0.81,radius)

# The saddle puts the rider behind the mount's neck, and body separation holds a
# quarry roughly a body length away. That is why a literal blade trace from the
# rider missed everything below the staff tip. A mounted cut starts at the
# mount's shoulder and reaches as far as the mount plus the arm and staff can.
func mounted_contact(beast: Beast, direction: Vector3) -> Vector3:
	var origin: Vector3 = world.companion.position
	var offset := Space.flat(beast.position-origin)
	if offset.length_squared() > 32.0 or absf(beast.position.y-origin.y) > 1.8:
		return Vector3.INF
	var facing := direction.normalized()
	var plane := Vector2(facing.x,facing.z).normalized()
	if offset.length_squared() > 0.0001 and plane.dot(offset.normalized()) < 0.15:
		return Vector3.INF
	var shoulder := origin+facing*minf(1.55,float(Space.HEAD_REACH[world.active])*0.82)
	var reach: float = Traveler.STAFF_LENGTH+0.42
	var point := Vector3.INF
	var closest := INF
	for shape in Space.body(beast.position,beast.rotation.y,beast.kind):
		var gap := Space.flat(shape-shoulder).length()-float(shape.y)
		if gap <= reach and gap < closest:
			closest = gap
			point = Vector3(shape.x,beast.position.y+minf(1.46,float(Space.HEAD_HEIGHT[beast.kind])*0.74),shape.z)
	return point

func request_art() -> void:
	if not is_instance_valid(world.companion):
		playtest.emit("art_request",{"status":"blocked","reason":"partner_missing"})
		world.notify("尚未结契同行伙伴 · 削弱异兽后按 E 结契")
		return
	if world.skill_cd > 0.0:
		playtest.emit("art_request",{"status":"blocked","reason":"cooldown"})
		world.notify("伙伴技冷却 · %d 秒" % ceili(world.skill_cd),1.1)
		return
	if world.boarding():
		playtest.emit("art_request",{"status":"blocked","reason":"boarding"})
		world.notify("上下鞍时无法发动伙伴技",1.2)
		return
	var partner: Beast = world.companion
	if not is_instance_valid(world.target):
		if world.mounted and partner.kind == 1:
			cast_saddle_ward(partner)
			return
		playtest.emit("art_request",{"status":"blocked","reason":"target_out_of_range"})
		world.notify("靠近异兽，再唤伙伴出招。")
		return
	if Space.flat(world.target.position-world.player.position).length() > 10.0:
		playtest.emit("art_request",{"status":"blocked","reason":"target_out_of_range"})
		world.notify("靠近异兽，再唤伙伴出招。")
		return
	if partner.move_age >= 0.0 and not partner.autonomous_move:
		playtest.emit("art_request",{"status":"blocked","reason":"partner_committed"})
		world.notify(Beast.NAMES[partner.kind]+" · 正在行动",1.1)
		return
	var skill_wait: float = [3.0,3.8,4.5,3.6,5.0,4.2][partner.kind]
	world.skill_cd = skill_wait
	ally_target = world.target
	ally_wait = 2.6
	playtest.emit("art_request",{"status":"accepted","species":partner.kind,"target":ally_target.id,"mounted":world.mounted})
	if world.mounted:
		start_move(partner,ally_target.position,ally_target)

# 风枝回响 is a support art, so from the saddle it can answer even with no quarry
# in sight. Without this the mounted deer's F was silent whenever nothing was
# targeted, which reads as a dead key.
func cast_saddle_ward(partner: Beast) -> void:
	world.skill_cd = 3.8
	var before: float = world.hp
	world.hp = minf(100.0,world.hp+12.0)
	var at := Land.grounded(world.companion.position)
	var forward := Vector3.FORWARD.rotated(Vector3.UP,partner.rotation.y)
	vfx.deer_wave(at-forward*1.9,at+forward*1.9,at)
	world.play_sound("deer_ring",at)
	playtest.emit("art_request",{"status":"accepted","species":partner.kind,"target":"self","mounted":true})
	var gain := roundi(world.hp-before)
	var line := "风枝回响 · 护持"
	if gain > 0:
		line = "风枝回响 · 生命 +%d" % gain
	world.notify(line,1.5)

func follow(partner: Beast, destination: Vector3, delta: float) -> void:
	if partner.move_age >= 0.0:
		advance_move(partner,world.player.position,delta)
		return
	if is_instance_valid(ally_target) and ally_wait > 0.0:
		var away := (ally_target.position-partner.position).slide(Vector3.UP)
		if away.length() <= float(ALLY_START_RANGE[partner.kind]):
			start_move(partner,ally_target.position,ally_target)
			return
		ally_wait -= delta
		destination = ally_target.position
	elif ally_target != null or ally_wait > 0.0:
		if ally_wait <= 0.0:
			playtest.emit("art_request",{"status":"expired","reason":"could_not_get_in_range","species":partner.kind})
		ally_target = null
		ally_wait = 0.0
	if world.bond_settle > 0.0:
		partner.moving = 0.0
		return
	var path := (destination-partner.position).slide(Vector3.UP)
	if path.length() < 0.35:
		partner.moving = 0.0
		return
	turn(partner,world.heading(path),delta)
	var motion := minf(path.length(),minf(10.2,maxf(1.8,path.length()*4))*delta)
	move_beast(partner,partner.position+path.normalized()*motion,delta)
	separate_beast(partner,delta)

func update_wild(beast: Beast, floor_pos: Vector3, delta: float) -> void:
	beast.cooldown = maxf(0.0,beast.cooldown-delta)
	beast.recovery = maxf(0.0,beast.recovery-delta)
	beast.ember_mark = maxf(0.0,beast.ember_mark-delta)
	beast.stagger = maxf(0.0,beast.stagger-delta)
	vfx.update_mark(beast,beast.ember_mark)
	if beast.id == 8:
		guardian.update(beast,floor_pos,delta)
		separate_beast(beast,delta)
		return
	var modern := world.habitat != null
	if modern and world.frontier != null and world.frontier.casts.has(beast.id):
		if world.frontier.wild_volley(beast,beast.position.distance_to(floor_pos),delta,true):
			return
	if beast.stagger > 0.0 and beast.move_age < 0.0:
		move_beast(beast,beast.position+beast.impulse*delta,delta)
		beast.impulse = beast.impulse.move_toward(Vector3.ZERO,27.0*delta)
		beast.moving = 0.0
		return
	if beast.move_age >= 0.0:
		advance_move(beast,floor_pos,delta)
		if Space.flat(floor_pos-beast.position).length_squared() < 144.0:
			separate_beast(beast,delta)
		return
	if beast.recovery > 0.0:
		beast.moving = 0.0
		if Space.flat(floor_pos-beast.position).length_squared() < 144.0:
			separate_beast(beast,delta)
		return
	if modern:
		wild.step(beast,floor_pos,delta)
		if Space.flat(floor_pos-beast.position).length_squared() < 144.0:
			separate_beast(beast,delta)
		return
	var to_player := (floor_pos-beast.position).slide(Vector3.UP)
	var distance := to_player.length()
	var search_range := 13.5 if beast.kind == 2 else 10.5
	if world.tactics != null:
		search_range = world.tactics.alert_range(beast.kind,search_range)
	var aggro: bool = distance < search_range and (beast.kind == 2 or beast.hp < Beast.HEALTH[beast.kind]-1) and not world.shrine_guard(beast.position)
	if world.frontier != null and world.frontier.wild_volley(beast,distance,delta):
		return
	if aggro:
		turn(beast,world.heading(to_player),delta)
		var range_limit: float = START_RANGE[beast.kind]
		var cue_distance := player_gap(beast.position,floor_pos,distance)
		var facing := (-beast.global_basis.z.normalized()).dot(to_player.normalized())
		if cue_distance <= range_limit and facing > 0.60 and beast.cooldown <= 0.0:
			start_move(beast,floor_pos)
		elif cue_distance > range_limit*0.75:
			var speed := (3.75 if beast.kind == 2 else 2.55)*(0.63 if beast.ember_mark > 0.0 else 1.0)
			move_beast(beast,beast.position+to_player.normalized()*speed*delta,delta)
		else:
			beast.moving = 0.0
		return
	var a: float = world.t*0.33+beast.id
	var goal := beast.home+Vector3(cos(a),0,sin(a))*1.8
	var path := (goal-beast.position).slide(Vector3.UP)
	if path.length_squared() > 0.05 and distance > 5.4:
		turn(beast,world.heading(path),delta*0.36)
	move_beast(beast,beast.position+path.normalized()*minf(path.length()*1.2,1.2)*delta,delta)

func start_move(beast: Beast, goal: Vector3, victim: Beast = null, autonomous := false, committed := false, group_attack := false) -> void:
	beast.wild_committed = committed
	var direction := -beast.global_basis.z.slide(Vector3.UP).normalized() if committed else (goal-beast.position).slide(Vector3.UP).normalized()
	if direction.length_squared() < 0.01:
		direction = -beast.global_basis.z.normalized()
	var desired_yaw: float = world.heading(direction)
	if not committed and world.body_fits(beast.position,desired_yaw,beast.kind,blockers(beast.position,beast)):
		beast.rotation.y = desired_yaw
	else:
		direction = -beast.global_basis.z.normalized()
	if beast.id == 8:
		guardian.begin(beast,goal,2)
		return
	beast.move_age = 0.0
	beast.move_phase = 0.0
	beast.move_impact = false
	beast.move_hit = false
	beast.windup = 0.38 if committed and beast.wild_close_push else float(IMPACT[beast.kind])
	beast.move_from = beast.position
	beast.move_end = Land.grounded(beast.position+direction*float(REACH[beast.kind]))
	if committed and beast.wild_close_push:
		beast.move_end = beast.move_from
	elif committed and beast.kind == 4:
		# The shell drives the ring through its forefeet while the body stays planted.
		beast.move_end = Land.grounded(beast.move_from+direction*0.64) if group_attack else beast.move_from
	beast.move_target = victim
	beast.autonomous_move = autonomous
	beast.moving = 0.0
	if not beast.owned:
		if committed and beast.wild_close_push:
			vfx.ground_rim(beast.move_end,2.45,Color("#96e5d1") if beast.kind == 1 else Color("#f1d58a"),beast.windup,true,beast)
		elif committed and beast.kind == 4:
			vfx.ground_rim(beast.move_end,WIDTH[4],Color("#64cba8"),beast.windup,true,beast)
		else:
			vfx.tell(beast.kind,beast.move_from,beast.move_end,WIDTH[beast.kind],beast.windup,beast)
	if playtest.enabled:
		playtest.emit("beast_attack",{"actor":beast.id,"species":beast.kind,"owned":beast.owned,"autonomous":autonomous,
			"target":victim.id if is_instance_valid(victim) else "player","phase":"commit",
			"origin":PlaytestLog.point(beast.move_from),"end":PlaytestLog.point(beast.move_end),"windup":beast.windup})
	world.play_sound(["fox_draw","deer_draw","stone_draw","pounce_draw","deer_draw","ward_catch"][beast.kind],beast.position)

func mounted_rush(partner: Beast) -> Vector3:
	if partner.kind == 0 and partner.move_age >= 0.25 and partner.move_age < float(IMPACT[0]):
		return (partner.move_end-partner.move_from).slide(Vector3.UP).normalized()
	return Vector3.ZERO

func advance_move(beast: Beast, floor_pos: Vector3, delta: float) -> void:
	var prev := beast.move_age
	beast.move_age += delta
	var close_push := beast.wild_committed and beast.wild_close_push
	var opening_fox: bool = beast.id == 0 and ((world.opening != null and not world.opening.departed) or world.tutorial != null)
	var impact: float = 0.38 if close_push else (0.48 if opening_fox else float(IMPACT[beast.kind]))
	var finish: float = 0.74 if close_push else (0.90 if opening_fox else float(FINISH[beast.kind]))
	beast.windup = maxf(0.0,impact-beast.move_age)
	beast.moving = 0.0
	if beast.move_age < impact:
		beast.move_phase = pow(clampf(beast.move_age/maxf(0.01,impact*0.72),0.0,1.0),0.56)
	else:
		beast.move_phase = -(1.0-smoothstep(impact,finish,beast.move_age))
	if beast.kind == 0 and beast.move_age >= 0.22 and prev < impact:
		beast.flight = sin(PI*clampf((beast.move_age-0.22)/(impact-0.22),0.0,1.0))
		if not (beast.owned and world.mounted):
			var progress := smoothstep(0.20,impact,beast.move_age)
			move_beast(beast,beast.move_from.lerp(beast.move_end,progress),delta)
		beast.move_phase = -0.77
	if beast.wild_committed and beast.kind == 3 and beast.move_age >= 0.19 and prev < impact:
		var charge := smoothstep(0.19,impact,beast.move_age)*0.72
		move_beast(beast,beast.move_from.lerp(beast.move_end,charge),delta)
		beast.move_phase = -0.72
	if not beast.move_impact and beast.move_age >= impact:
		beast.move_impact = true
		beast.flight = 0.0
		beast.landing_load = 0.82 if beast.kind == 0 else (0.52 if beast.kind == 1 else 0.96)
		contact(beast,floor_pos)
	if beast.move_age >= finish:
		beast.move_age = -1.0
		beast.move_phase = 0.0
		beast.windup = 0.0
		var gap := Space.flat(floor_pos-beast.position).length()
		beast.cooldown = 1.25 if opening_fox else float([0.78,1.05,1.10,0.82,1.25,0.95][beast.kind])
		beast.recovery = 1.82 if opening_fox else (0.34 if beast.kind == 0 else 0.16)
		if not beast.owned and not opening_fox:
			if close_push:
				beast.cooldown = 0.48
				beast.recovery = 0.12
			elif beast.kind == 3 and not beast.move_hit and beast.wild_chain == 0 and gap < 6.5:
				beast.wild_chain = 1
				beast.cooldown = 0.14
				beast.recovery = 0.10
				turn(beast,world.heading(floor_pos-beast.position),0.26,8.0)
			elif beast.kind == 2 and not beast.move_hit and beast.wild_chain == 0 and gap < 3.9:
				beast.wild_chain = 1
				beast.cooldown = 0.24
				beast.recovery = 0.14
			elif beast.kind == 0 and beast.wild_chain == 0 and gap < 5.8:
				beast.wild_chain = 1
				beast.cooldown = 0.56
				beast.recovery = 0.24
			else:
				if beast.wild_chain > 0:
					beast.recovery = maxf(beast.recovery,0.48 if beast.kind == 0 else 0.55)
				beast.wild_chain = 0
		if beast.owned and not beast.autonomous_move:
			ally_target = null
			ally_wait = 0.0
		beast.autonomous_move = false
		beast.wild_committed = false
		beast.wild_close_push = false

func motion_contact(beast: Beast, at: Vector3, radius: float) -> bool:
	if beast.wild_committed and not wild.line_clear(beast.position,Land.grounded(at)):
		return false
	if beast.wild_committed and beast.wild_close_push:
		return Space.flat(at-beast.position).length_squared() <= pow(2.45+radius,2)
	var facing := (beast.move_end-beast.move_from).slide(Vector3.UP).normalized()
	if beast.wild_committed:
		match beast.kind:
			3:
				var muzzle := beast.position+facing*1.49
				return Space.lane_contact(at,beast.move_from+facing*0.34,muzzle,WIDTH[3],radius)
			4:
				return Space.flat(at-beast.move_end).length_squared() <= pow(float(WIDTH[4])+radius,2)
			5:
				return Space.lane_contact(at,beast.move_from+facing*0.92,beast.move_end,WIDTH[5],radius)
	match beast.kind:
		0:
			var muzzle := beast.position+facing*FOX_BITE
			return Space.lane_contact(at,beast.move_from+facing*0.34,muzzle,WIDTH[0],radius)
		1:
			return Space.lane_contact(at,beast.move_from+facing*0.92,beast.move_end,WIDTH[1],radius)
	return Space.flat(at-beast.move_end).length_squared() <= pow(float(WIDTH[2])+radius,2)

func contact(beast: Beast, floor_pos: Vector3) -> void:
	var direction := (beast.move_end-beast.move_from).slide(Vector3.UP).normalized()
	var sound_at := beast.position
	match beast.kind:
		0:
			vfx.fox_rush(beast.move_from,beast.position+direction*FOX_BITE)
		1:
			if beast.wild_committed and beast.wild_close_push:
				vfx.ground_rim(beast.position,2.45,Color("#96e5d1"),0.28)
			else:
				vfx.deer_wave(beast.move_from,beast.move_end,world.player.position if beast.owned else Vector3.INF)
		2:
			sound_at = beast.move_end
			vfx.stone_slam(sound_at,WIDTH[2])
		3:
			if beast.wild_committed:
				sound_at = beast.position+direction*1.49
				vfx.fox_rush(beast.move_from,sound_at)
		4:
			if beast.wild_committed:
				sound_at = beast.move_end
				vfx.ground_rim(sound_at,WIDTH[4],Color("#7ce1bf"),0.28)
		5:
			if beast.wild_committed:
				if beast.wild_close_push:
					vfx.ground_rim(beast.position,2.45,Color("#f1d58a"),0.28)
				else:
					world.projectile(beast.move_from+Vector3.UP*1.3,beast.move_end+Vector3.UP*1.0,Color("#f2d58f"),0.20)
	world.play_sound(["fox_slice","deer_ring","stone_slam","pounce_hit","wind_contact","ward_catch"][beast.kind],sound_at)
	if beast.owned:
		resolve_ally_art(beast,direction)
	elif reaches_player(beast,floor_pos) and world.invuln <= 0.0:
		beast.move_hit = true
		playtest.emit("beast_attack",{"actor":beast.id,"species":beast.kind,"owned":false,"phase":"result","result":"hit"})
		var move := "wild_art"
		if beast.wild_committed:
			move = ["wild_lunge","wild_gust","wild_stomp","wild_charge","wild_ring","wild_ray"][beast.kind]
		if beast.wild_close_push or direction.length_squared() < 0.01:
			direction = (floor_pos-beast.position).slide(Vector3.UP).normalized()
		world.take_hit([13.0,14.0,24.0,19.0,22.0,19.0][beast.kind],direction,beast.kind,beast.id,move)
	else:
		avoided[beast.kind] += 1
		playtest.emit("beast_attack",{"actor":beast.id,"species":beast.kind,"owned":false,"phase":"result",
			"result":"invulnerable" if playtest.enabled and reaches_player(beast,floor_pos) else "out_of_range"})

func reaches_player(beast: Beast, floor_pos: Vector3) -> bool:
	if world.mounted:
		for shape in Space.body(floor_pos,world.companion.rotation.y,world.active):
			if motion_contact(beast,shape,shape.y):
				return true
		return false
	return motion_contact(beast,floor_pos,Space.WALK_RADIUS)

func player_gap(from: Vector3, at: Vector3, distance: float) -> float:
	if world.mounted:
		for shape in Space.body(at,world.companion.rotation.y,world.active):
			var gap := Space.flat(from-shape).length()-shape.y+Space.WALK_RADIUS
			distance = minf(distance,gap)
	return distance

func resolve_ally_art(beast: Beast, direction: Vector3) -> void:
	var autonomous := beast.autonomous_move
	if not autonomous:
		arts_cast[beast.kind] += 1
	if autonomous and beast.kind == 1:
		if is_instance_valid(beast.move_target) and beast.move_target.id == 8 and Space.flat(beast.position-world.player.position).length() < 4.65:
			guardian.arm_ward(world.player.position,true)
		elif world.studies.order(beast.kind) == Studies.Order.GUARD and Space.flat(beast.position-world.player.position).length() < 4.65:
			world.hp = minf(100.0,world.hp+12.0)
			playtest.emit("partner_art",{"species":beast.kind,"autonomous":true,"result":"guard_heal"})
			return
		playtest.emit("partner_art",{"species":beast.kind,"autonomous":true,"result":"ward_attempt"})
		return
	if beast.kind == 1:
		world.hp = minf(100.0,world.hp+12.0)
	elif beast.kind == 4:
		world.hp = minf(100.0,world.hp+20.0)
		world.invuln = maxf(world.invuln,0.65)
	elif beast.kind == 5:
		world.tokens = mini(9,world.tokens+1)
		if is_instance_valid(beast.move_target) and beast.move_target.id == 8:
			guardian.arm_ward(world.player.position)
	var enemy: Beast = beast.move_target
	if not is_instance_valid(enemy) or not world.beasts.has(enemy):
		playtest.emit("partner_art",{"species":beast.kind,"autonomous":autonomous,"result":"target_lost"})
		return
	var radius: float = Space.BODY_RADIUS[enemy.kind]
	var body := Space.body(enemy.position,enemy.rotation.y,enemy.kind)
	var connected := motion_contact(beast,body[0],radius) or motion_contact(beast,body[1],radius)
	if not connected and not autonomous and world.tactics != null and world.tactics.has_opening(enemy.id):
		var short_reach := Space.flat(beast.position-enemy.position).length() <= radius+1.44
		connected = short_reach and Space.lane_clear(beast.position,enemy.position,0.10,world.spatial_obstacles)
	if not connected:
		playtest.emit("partner_art",{"species":beast.kind,"autonomous":autonomous,"target":enemy.id,"result":"miss"})
		return
	playtest.emit("partner_art",{"species":beast.kind,"autonomous":autonomous,"target":enemy.id,"result":"hit"})
	if autonomous:
		brain.hits[beast.kind] += 1
	else:
		arts_hit[beast.kind] += 1
	if enemy.id == 8 and beast.kind != 1:
		var facing_contact := enemy.position-direction*0.77
		var point := facing_contact+Vector3.UP*(0.44 if beast.kind == 2 else 1.25)
		world.contact_feedback(3 if beast.kind == 2 else 5,point,direction)
		if beast.kind == 2:
			beast.pending_pose_hold = Motion.STOP[3]
	if beast.kind == 0 and not autonomous:
		enemy.ember_mark = 3.1 if enemy.id == 8 else 2.4
		vfx.update_mark(enemy,enemy.ember_mark)
		if enemy.id == 8 and world.mounted:
			guardian.vault = 2.6
			guardian.landed_vault = false
			world.notify("余烬命中 · R 跃鞍，J 截击",2.0)
	elif beast.kind == 2 and enemy.windup > 0.0:
		playtest.emit("partner_interrupt",{"species":beast.kind,"autonomous":autonomous,"target":enemy.id})
		if autonomous:
			brain.interrupts += 1
		else:
			interrupts += 1
		enemy.move_age = -1.0
		enemy.windup = 0.0
		enemy.move_phase = 0.0
		if enemy.flight > 0.0:
			enemy.landing_load = maxf(enemy.landing_load,enemy.flight*0.82)
		enemy.flight = 0.0
		enemy.cooldown = 1.35
		vfx.cancel_tell(enemy)
		vfx.weapon_hit(enemy.position+Vector3.UP*1.45,direction,true)
		world.play_sound("break_stone",enemy.position)
		world.notify("玄岩崩 · 打断蓄力",1.65)
	if enemy.id == 8 and beast.kind == 0:
		guardian.fox_pressure(enemy,beast)
	if autonomous:
		if enemy.id == 8:
			guardian.add_posture(enemy,14.0 if beast.kind == 0 else 27.0)
		world.damage(enemy,9.0 if beast.kind == 0 else 16.0,direction,0.42 if beast.kind == 0 else 1.04,"partner_autonomous")
		return
	if enemy.id == 8:
		guardian.add_posture(enemy,[31.0,18.0,66.0,42.0,35.0,48.0][beast.kind])
	var record: Dictionary = world.party[beast.kind]
	var amount: float = [29.0,25.0,41.0,36.0,32.0,38.0][beast.kind]
	var force: float = [0.80,0.28,1.48,0.94,0.75,0.68][beast.kind]
	world.damage(enemy,amount+float(record.level-1)*7.0,direction,force,"partner_command")
	world.gain_xp(beast.kind,1)

func reset_input() -> void:
	guardian.ward = 0.0
	guardian.autonomous_ward = false
	guardian.riposte = 0.0
	guardian.vault = 0.0
	guardian.landed_vault = false
	cancel_staff()
	ally_target = null
	ally_wait = 0.0
