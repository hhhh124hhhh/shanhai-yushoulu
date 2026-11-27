extends SceneTree

const Scene = preload("res://world.tscn")
const Space = preload("res://combat_space.gd")
const Land = preload("res://landscape.gd")
const Beast = preload("res://beast.gd")
const STEP := 1.0/60.0
var chest_blocked := 0
var chest_run := 0
var chest_longest := 0
var head_blocked := 0
var head_run := 0
var head_longest := 0
var boss_out := 0
var max_overlap := 0.0
var overlap_frames := 0
var air_frames := 0
var stale_flight := 0
var max_position_jump := 0.0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--duel-showcase" not in args and "--fox-duel-showcase" not in args:
		push_error("Run with --duel-showcase or --fox-duel-showcase")
		quit(2)
		return
	var field: Node3D = Scene.instantiate()
	root.add_child(field)
	field.set_physics_process(false)
	var guardian: Beast = field.showcase.boss
	if "--check-transitions" in args:
		check_transitions(field,guardian)
		return
	var previous := field.player.position as Vector3
	var visited := 0
	for frame in 60*60:
		field._physics_process(STEP)
		visited += 1
		var step: Vector3 = field.player.position-previous
		max_position_jump = maxf(max_position_jump,Space.flat(step).length())
		previous = field.player.position
		if field.victory:
			break
		if not is_instance_valid(guardian):
			push_error("Guardian departed before victory")
			quit(2)
			return
		var ally: Beast = field.companion
		var hero := Space.disc(field.player.position,Space.WALK_RADIUS)
		var boss_shapes := Space.body(guardian.position,guardian.rotation.y,guardian.kind)
		var penetration := penetration_between([hero],boss_shapes)
		if is_instance_valid(ally):
			var ally_shapes := Space.body(ally.position,ally.rotation.y,ally.kind)
			penetration = maxf(penetration,maxf(penetration_between([hero],ally_shapes),penetration_between(ally_shapes,boss_shapes)))
		max_overlap = maxf(max_overlap,penetration)
		if penetration > 0.02:
			overlap_frames += 1
		var camera: Camera3D = field.camera
		var chest: Vector3 = field.player.position+Vector3.UP*1.12
		var head := guardian.position-guardian.global_basis.z.normalized()*1.42+Vector3.UP*1.97
		var chest_obscured: bool = field.camera_clearance(chest,camera.position) < 0.99
		var head_obscured: bool = field.camera_clearance(head,camera.position) < 0.99
		chest_blocked += int(chest_obscured)
		head_blocked += int(head_obscured)
		chest_run = chest_run+1 if chest_obscured else 0
		head_run = head_run+1 if head_obscured else 0
		chest_longest = maxi(chest_longest,chest_run)
		head_longest = maxi(head_longest,head_run)
		boss_out += int(not camera.is_position_in_frustum(head))
		air_frames += int(guardian.flight > 0.04)
		stale_flight += int(guardian.flight > 0.01 and guardian.move_age < 0.0)
		if frame%180 == 179:
			await process_frame
	var guard: Node = field.combat.guardian
	print("AUDIT frames=%d victory=%s HP=%.1f contacts=%d counters=%d breaks=%d fox_open=%d fox_punish=%d" % [visited,field.victory,field.hp,field.combat.staff_contacts,guard.clean_punishes,guard.breaks,guard.fox_openings,guard.lure_punishes])
	print("AUDIT penetration_max=%.5fm overlap_over_2cm=%d shielded_chest=%d chest_run=%d shielded_head=%d head_run=%d head_offscreen=%d air_frames=%d stale_flight=%d max_hero_step=%.3fm" % [max_overlap,overlap_frames,chest_blocked,chest_longest,head_blocked,head_longest,boss_out,air_frames,stale_flight,max_position_jump])
	var guard_event_ok: bool = guard.breaks > 0 and guard.clean_punishes > 0
	if "--fox-duel-showcase" in args:
		guard_event_ok = guard_event_ok and guard.lure_punishes > 0
	quit(0 if field.victory and guard_event_ok and stale_flight == 0 and overlap_frames == 0 else 1)

func penetration_between(left: Array, right: Array) -> float:
	var result := 0.0
	for a: Vector3 in left:
		for b: Vector3 in right:
			result = maxf(result,a.y+b.y-Space.flat(a-b).length())
	return result

func check_transitions(field: Node3D, guardian: Beast) -> void:
	field.party = {0:{"level":1,"xp":0,"bond":1}}
	field.player.position = Land.grounded(Vector3(2.55,0,0))
	field.set_companion(0)
	var fox: Beast = field.companion
	fox.position = Land.grounded(Vector3.ZERO)
	fox.rotation.y = 0.0
	fox.move_age = 0.34
	fox.windup = 0.14
	fox.flight = 0.7
	fox.autonomous_move = true
	if not field.begin_boarding(true) or fox.flight > 0.0 or fox.move_age >= 0.0:
		fail("Boarding did not clear an interrupted fox pounce")
		return
	for i in 54:
		field.advance_boarding(STEP)
	if not field.mounted or field.boarding() or not field.begin_boarding(false):
		fail("Boarding did not reach a valid mounted state")
		return
	for i in 37:
		field.advance_boarding(STEP)
	if field.mounted or field.boarding():
		fail("Dismount did not restore foot control")
		return
	field.set_companion(-1)
	field.player.position = Land.grounded(guardian.position+Vector3(2.6,0,0))
	field.target = guardian
	guardian.hp = 55.0
	guardian.move_age = 0.50
	guardian.windup = 0.15
	guardian.flight = 0.72
	field.combat.guardian.guardian_body = guardian
	if not field.combat.guardian.nearby():
		fail("Guardian fixture is outside combat range")
		return
	field.attempt_bond()
	if not field.victory or guardian != field.companion or guardian.flight > 0.0 or guardian.move_age >= 0.0 or guardian.windup > 0.0 or field.combat.guardian.nearby():
		fail("First guardian bond did not clear the battle action")
		return
	print("TRANSITIONS PASS: mount during fox pounce, dismount, first guardian bond during active motion")
	quit(0)

func fail(message: String) -> void:
	push_error(message)
	quit(1)
