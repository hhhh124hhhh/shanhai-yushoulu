extends "res://slice_showcase.gd"

var showed_studies := false

func start(scene: Node3D) -> void:
	super.start(scene)
	world.camera_distance = 7.6
	print("EXPEDITION START · fresh save to Jianmu")

func finish() -> void:
	if not world.seals.has(3):
		fail("Guixu checkpoint missing")
		return
	ride_pause = elapsed+1.0
	beat(40,"Guixu complete; southern route opens")

func update(delta: float) -> Vector3:
	if stage < 40:
		return super.update(delta)
	elapsed += delta
	if elapsed > 360.0:
		fail("Expedition timed out at %d position=%s" % [stage,world.player.position])
		return Vector3.ZERO
	match stage:
		40:
			return travel(Vector3(9,0,-113),2.0,41,delta)
		41:
			return travel(Vector3(24,0,-134.5),2.2,42,delta)
		42:
			return activate_shrine(4,43)
		43:
			if world.study_showcase and not showed_studies:
				showed_studies = true
				demonstrate_training()
				return Vector3.ZERO
			return inspect_trace(6,44,delta)
		44:
			return bond_species(11,3,48.0,45,delta)
		45:
			return inspect_trace(7,46,delta)
		46:
			if not world.expedition.opened_thorn:
				face(Vector3(11,0,-152),delta,1.8)
				if flat_distance(Vector3(11,0,-152)) > 5.0:
					return follow_path(Vector3(11,0,-152),delta)
				world.skill()
				return Vector3.ZERO
			return travel(Vector3(-4,0,-157),2.0,47,delta)
		47:
			return travel(Vector3(-24,0,-173.5),2.2,48,delta)
		48:
			return activate_shrine(5,49)
		49:
			return inspect_trace(8,50,delta)
		50:
			return bond_species(15,4,60.0,51,delta)
		51:
			return climb(59)
		59:
			if world.expedition.lake_attuned:
				return inspect_trace(9,52,delta)
			if world.evaluate_f_action().state == &"READY":
				world.skill()
				return Vector3.ZERO
			return follow_path(world.Topography.RESONANCE,delta)
		52:
			return travel(Vector3(0,0,-204),2.0,53,delta)
		53:
			return inspect_trace(10,54,delta)
		54:
			return inspect_trace(11,55,delta)
		55:
			if world.mounted:
				world.ride()
				return Vector3.ZERO
			if world.boarding():
				return Vector3.ZERO
			return bond_species(21,5,92.0,56,delta)
		56:
			return travel(Vector3(0,0,-221.5),2.2,57,delta)
		57:
			return activate_shrine(6,58)
		58:
			if world.finale_time > 0.0:
				return Vector3.ZERO
			if not world.save_game(false):
				fail("Final expedition save failed")
				return Vector3.ZERO
			print("EXPEDITION PASS %.2fs party=%s seals=%s notes=%s" % [elapsed,world.party.keys(),world.seals.keys(),world.journey.trail_notes.keys()])
			if world.study_showcase:
				show_completed_journey()
			else:
				world.get_tree().quit()
	return Vector3.ZERO

func demonstrate_training() -> void:
	world.roster_species = 0
	world.open_page(&"roster")
	await world.get_tree().create_timer(2.1).timeout
	world.page_action(&"roster_train")
	await world.get_tree().create_timer(2.1).timeout
	world.resume_play()

func show_completed_journey() -> void:
	world.open_page(&"complete")
	await world.get_tree().create_timer(2.8).timeout
	world.get_tree().quit()

func activate_shrine(index: int, next: int) -> Vector3:
	if world.nearby_shrine() != index:
		return toward(Land.SHRINES[index])
	world.interact()
	if world.seals.has(index):
		beat(next,"shrine %d" % index)
	else:
		fail("Shrine %d refused activation" % index)
	return Vector3.ZERO

func bond_species(id: int, species: int, threshold: float, next: int, delta: float) -> Vector3:
	var beast := lookup(id)
	if world.claimed.has(id) and not world.party.has(species):
		beat(next,"trial cleared "+str(id))
		return Vector3.ZERO
	if world.party.has(species):
		world.set_companion(species)
		beat(next,"bond "+str(species))
		return Vector3.ZERO
	if not is_instance_valid(beast):
		fail("Missing expedition beast %d" % id)
		return Vector3.ZERO
	face(beast.position,delta,1.7)
	if beast.hp <= threshold and world.target == beast and flat_distance(beast.position) < 5.5:
		world.interact()
		if world.party.has(species):
			return Vector3.ZERO
	return duel(beast,threshold,2.8)
