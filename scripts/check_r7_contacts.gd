extends "res://scripts/check_r6_visuals.gd"
## Run with a fresh profile. Exercise the same menu, six boards, six
## dismounts and animation assertions as R6, then probe the actual decals.

func advance() -> void:
	super.advance()
	var actor: Node3D = game.companion
	if not game.mounted:
		if actor.kind in [2,4,5]:
			var saved: Vector3 = game.velocity
			var previous := Vector2.ZERO
			var opens := true
			for speed: float in [0.0,2.95,5.9]:
				game.velocity = Vector3.FORWARD*speed
				game.combat.brain.plan(actor,null,game.player.position,false)
				var offset: Vector3 = (game.combat.brain.goal-game.player.position).rotated(Vector3.UP,-game.player.rotation.y)
				var lane := Vector2(absf(offset.x),offset.z)
				opens = opens and lane.x > previous.x and lane.y > previous.y and lane.x >= 3.21 and lane.y >= 1.449
				previous = lane
			game.velocity = saved
			expect(opens,"kind %s: detached rear clearance expands at walk and run"%actor.kind)
		return
	if actor.kind == 0:
		return
	var contacts := game.get_node("LookDevContactShadows")
	# The inherited journey test does not yield between selection and boarding.
	contacts._register(actor)
	contacts._register(actor)
	game.update_camera(DT,true)
	contacts._process(2.0*DT)
	var paws: Array[Dictionary] = []
	var torsos := 0
	var projected := true
	var distinct := {}
	for entry: Dictionary in contacts.decals:
		if entry.source.get_ref() != actor:
			continue
		var blob := entry.blob as MeshInstance3D
		if entry.foot < 0:
			torsos += int(blob.visible)
			continue
		paws.append(entry)
		var skin := entry.skin as Skeleton3D
		distinct[skin.get_bone_name(entry.bone)] = true
		var sole := skin.to_global(skin.get_bone_global_pose(entry.bone)*entry.sole)
		var plane := blob.global_position - blob.global_basis.y*0.02
		projected = projected and blob.visible and plane.distance_to(LAND.grounded(sole)) < 0.002
	var label := "kind %s: "%actor.kind
	expect(torsos == 1 and paws.size() == 4 and distinct.size() == 4,label+"one trunk, four distinct sole joints")
	expect(projected,label+"each decal 2 cm above terrain under the posed paw")
	if paws.size() == 4:
		# Drive just one joint in this test, then restore it before dismount.
		# A static offset or a controller proxy would fail this check.
		var paw := paws[0]
		var rig := paw.skin as Skeleton3D
		var joint: int = paw.bone
		var saved_pose := rig.get_bone_pose(joint)
		var before: Vector3 = paw.blob.global_position
		var other: Vector3 = paws[1].blob.global_position
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(joint))
		var step := (rig.global_transform*parent).basis.inverse()*Vector3.RIGHT*0.14
		rig.set_bone_pose_position(joint,saved_pose.origin+step)
		contacts._process(2.0*DT)
		var delta: Vector3 = paw.blob.global_position-before
		expect(absf(delta.x-0.14)<0.004 and paws[1].blob.global_position.is_equal_approx(other),label+"one joint moves only its own shadow")
		rig.set_bone_pose(joint,saved_pose)
	var airborne: float = actor.flight
	actor.flight = 1.0
	contacts._process(2.0*DT)
	var hidden := true
	for entry in paws:
		hidden = hidden and not entry.blob.visible
	expect(hidden,label+"airborne paws leave no dark stamps")
	actor.flight = airborne
	contacts._process(2.0*DT)
