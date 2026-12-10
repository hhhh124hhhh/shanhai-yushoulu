extends SceneTree

const Scene = preload("res://world.tscn")
const Land = preload("res://landscape.gd")
const Space = preload("res://combat_space.gd")
const STEP := 1.0/60.0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var failed := false
	var field: Node3D = Scene.instantiate()
	root.add_child(field)
	field.set_physics_process(false)
	var boss = field.showcase.boss if field.showcase != null else null
	field.showcase = null
	if boss != null:
		boss.position = Land.grounded(boss.position+Vector3(0,0,-70))
	field.party = {1:{"level":1,"xp":0,"bond":1}}
	field.set_companion(1)
	field._physics_process(STEP)
	var mount = field.companion
	print("SETUP mount=%s player=%s" % [mount.position,field.player.position])
	for attempt in range(8):
		field.player.position = Land.grounded(mount.position+Vector3(2.4,0,0).rotated(Vector3.UP,attempt*0.55))
		field.update_camera(0.0,true)
		if field.begin_boarding(true):
			break
	for i in range(70):
		field._physics_process(STEP)
	print("MOUNTED mounted=%s boarding=%s player_y=%.2f seat_y=%.2f" % [field.mounted,field.boarding(),field.player.position.y,mount.seat().y])
	if not field.mounted:
		print("FAIL boarding")
		quit(2)
		return
	var yaw: float = mount.rotation.y
	var forward := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var at := Land.grounded(mount.position+forward*3.0)
	var wild = field.spawn_wild(100,1,at)
	wild.position = at
	wild.home = at
	wild.rotation.y = yaw+PI
	field.update_camera(0.0,true)
	for i in range(30):
		field._physics_process(STEP)
	print("PRE target=%s gap=%.2f wild_hp=%.0f player_y=%.2f" % [field.target,Space.flat(wild.position-mount.position).length(),wild.hp,field.player.position.y])
	field.player.rotation.y = field.heading(wild.position-field.player.position)
	var contacts_before: int = field.combat.staff_contacts
	var hp_before: float = wild.hp
	field.strike()
	var logged := 0
	for i in range(80):
		field._physics_process(STEP)
		if field.combat.staff_age >= 0.0 and logged < 10:
			logged += 1
			var seg: PackedVector3Array = field.player.weapon_segment()
			print("SWING age=%.3f base=%s tip=%s wild_top=%s" % [field.combat.staff_age,seg[0],seg[1],wild.position+Vector3.UP*1.89])
	print("STAFF contacts=%d hit=%s wild_hp=%.0f from %.0f player_y=%.2f" % [field.combat.staff_contacts-contacts_before,field.combat.staff_hit,wild.hp,hp_before,field.player.position.y])
	failed = failed or field.combat.staff_contacts-contacts_before < 1 or wild.hp >= hp_before
	mount.position = Land.grounded(mount.position+Vector3(0,0,-4.0))
	wild.rotation.y = mount.rotation.y+PI
	wild.position = Land.grounded(mount.position+Vector3.FORWARD.rotated(Vector3.UP,mount.rotation.y)*4.9)
	wild.home = wild.position
	for i in range(35):
		field._physics_process(STEP)
	field.player.rotation.y = field.heading(wild.position-field.player.position)
	contacts_before = field.combat.staff_contacts
	hp_before = wild.hp
	field.strike()
	for i in range(80):
		field._physics_process(STEP)
	print("HEADON gap=%.2f contacts=%d hit=%s wild_hp=%.0f from %.0f" % [Space.flat(wild.position-mount.position).length(),field.combat.staff_contacts-contacts_before,field.combat.staff_hit,wild.hp,hp_before])
	failed = failed or field.combat.staff_contacts-contacts_before < 1 or wild.hp >= hp_before
	field.skill_cd = 0.0
	field.combat.ally_wait = 0.0
	field.combat.ally_target = null
	field.hp = 50.0
	mount.move_age = -1.0
	field.player.rotation.y = field.heading(wild.position-field.player.position)
	var wild_before: float = wild.hp
	var arts_before: int = field.combat.arts_cast[1]
	var healed := false
	field.skill()
	print("ART press cd=%.2f move=%s target=%s" % [field.skill_cd,mount.move_age,field.target])
	for i in range(120):
		field._physics_process(STEP)
		healed = healed or field.hp > 50.0
		if i % 10 == 0:
			print("ART t=%.2f cd=%.2f move=%.2f hp=%.1f wild_hp=%.0f arts=%d target=%s" % [i*STEP,field.skill_cd,mount.move_age,field.hp,wild.hp,field.combat.arts_cast[1],field.target])
	print("ART result hp=%.1f wild_hp=%.0f from %.0f arts=%d" % [field.hp,wild.hp,wild_before,field.combat.arts_cast[1]])
	failed = failed or field.combat.arts_cast[1]-arts_before < 1 or not healed
	field.skill_cd = 0.0
	field.combat.ally_wait = 0.0
	field.combat.ally_target = null
	field.hp = 50.0
	wild.position = Land.grounded(wild.position+Vector3(0,0,40))
	wild.home = wild.position
	for i in range(3):
		field._physics_process(STEP)
	var ward_before: float = field.hp
	field.skill()
	print("WARD press cd=%.2f hp=%.1f target=%s" % [field.skill_cd,field.hp,field.target])
	for i in range(3):
		field._physics_process(STEP)
	print("WARD result hp=%.1f from %.0f cd=%.2f" % [field.hp,ward_before,field.skill_cd])
	failed = failed or field.hp <= ward_before or field.skill_cd <= 0.0
	print("MOUNT CHECK %s" % ("FAIL" if failed else "PASS"))
	quit(1 if failed else 0)
