extends RefCounted

const L = preload("res://landscape.gd")
const F = preload("res://forms.gd")
const Topography = preload("res://valley_topography.gd")
# A local eight-metre bed of live coals, not a second map-wide gate. X/Z
# match the visible border. Ignore height (mounted riders sit above ground).
const SOUTH_EMBERS := AABB(Vector3(24.4,-1,-130),Vector3(3.2,2,8))
const EMBER_WARNING := "余烬灼脚，需骑乘【烛尾狐】通行"
const EMBER_GAP := Vector3(-20,0,-31)
const WIND_ENTRY := Vector3(27,0,-59)

static func build(world: Node3D) -> void:
	var slate := Color("#344e59")
	var moss := Color("#7f8170")
	for i in range(12):
		var x := -32.0+i*2.18
		if absf(x-EMBER_GAP.x) < 2.3:
			continue
		var at := L.ground(x,EMBER_GAP.z+sin(i*2.3)*0.35)
		F.oval(world,at+Vector3.UP*0.66,Vector3(1.39,1.17+0.42*sin(i*1.7),1.27),slate).rotation.z = sin(i*2.0)*0.24
		F.oval(world,at+Vector3(0.26,1.27,0.09),Vector3(0.78,0.44,0.75),moss)
		world.register_obstacle(at,1.05)
	for side in [-1.0,1.0]:
		var post := L.grounded(EMBER_GAP+Vector3(side*1.30,0,0))
		F.beam(world,post,post+Vector3.UP*1.42,0.19,0.14,Color("#7c4538"))
		F.oval(world,post+Vector3.UP*1.54,Vector3(0.22,0.27,0.22),Color("#f6ae59"))
		for h in [1.31,1.77]:
			F.beam(world,post+Vector3.UP*(h-0.04),post+Vector3.UP*(h+0.04),0.23,0.19,Color("#48353a"),8)
		F.beam(world,post+Vector3.UP*1.81,post+Vector3.UP*1.97,0.29,0.055,Color("#40545a"),8)
		var lantern := OmniLight3D.new()
		lantern.position = post+Vector3.UP*1.64
		lantern.light_color = Color("#ff945b")
		lantern.light_energy = 0.82
		lantern.omni_range = 3.5
		world.add_child(lantern)
	for i in range(15):
		var offset := Vector3(sin(i*2.39)*0.72,0,(i-7)*0.75)
		var at := L.grounded(EMBER_GAP+offset)+Vector3.UP*0.075
		F.oval(world,at,Vector3(0.13,0.045,0.28),Color("#f4b274"))
	for i in range(8):
		var at := L.grounded(WIND_ENTRY+Vector3(i*0.57-3.7,0,-i*2.8))
		F.beam(world,at,at+Vector3(0,1.43,0),0.11,0.065,slate)
		F.arc(world,[at+Vector3(0,1.39,0),at+Vector3(0.39,1.35,0),at+Vector3(0.76,1.48,0)],0.068,Color("#9bd7c6"))

static func in_crosswind(at: Vector3) -> bool:
	return Topography.in_crosswind(at)

static func near_ember_gap(at: Vector3) -> bool:
	return absf(at.z-EMBER_GAP.z) < 6.0 and absf(at.x-EMBER_GAP.x) < 7.0

static func in_southern_embers(at: Vector3) -> bool:
	return SOUTH_EMBERS.has_point(at.slide(Vector3.UP))

static func constrain(from: Vector3, next: Vector3, can_use_ember_path: bool) -> Vector3:
	if not can_use_ember_path and minf(from.z,next.z) <= SOUTH_EMBERS.end.z and maxf(from.z,next.z) >= SOUTH_EMBERS.position.z:
		# Sweep even long steps (dodge, boarding, recovery); slide along the
		# outside edge. Never trap an actor already inside the old save area.
		var start := from.slide(Vector3.UP)
		var finish := next.slide(Vector3.UP)
		if not SOUTH_EMBERS.has_point(start) and SOUTH_EMBERS.intersects_segment(start,finish) != null:
			if start.x < SOUTH_EMBERS.position.x or start.x > SOUTH_EMBERS.end.x:
				next.x = from.x
			else:
				next.z = from.z
	var sign_at_entry := signf(from.z-EMBER_GAP.z)
	# A clamped Vector3 can round a fraction inside the edge. Block further
	# inward travel on either side, but let actors inside the strip back out.
	if (next.z-from.z)*sign_at_entry >= 0.0:
		return next
	var edge := EMBER_GAP.z+sign_at_entry*minf(0.22,absf(from.z-EMBER_GAP.z))
	if (next.z-edge)*sign_at_entry >= 0.0:
		return next
	var crossing_x := lerpf(from.x,next.x,(edge-from.z)/(next.z-from.z))
	if crossing_x < -33.3 or crossing_x > -6.7:
		return next
	if can_use_ember_path and absf(crossing_x-EMBER_GAP.x) < 1.18:
		return next
	next.z = edge
	return next
