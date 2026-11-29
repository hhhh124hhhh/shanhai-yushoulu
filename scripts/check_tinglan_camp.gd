extends "res://scripts/check_player_interactions.gd"

func _run() -> void:
	if FileAccess.file_exists(SAVE):
		push_error("A fresh test profile is required.")
		quit(2)
		return
	var save := FileAccess.open(SAVE,FileAccess.WRITE)
	save.store_string(JSON.stringify({"version":1,"position":[27.5,-48.1],"party":{},"seen":[],"claimed":[],
		"seals":[0,2],"active":-1,"fruit":4,"tokens":3,"hp":100,"checkpoint":2,"victory":false}))
	save.close()
	await restart_from_title(true)
	var deer: Node3D
	for actor in game.beasts:
		if actor.id == 4:
			deer = actor
			break
	if not is_instance_valid(deer):
		quit(2)
		return
	var start_hp: float = deer.hp
	# Recreate the historical trigger by upsetting the same beast using WASD and J.
	for i in range(34):
		if deer.hp < start_hp or game.paused:
			break
		var offset: Vector3 = deer.position-game.player.position
		var facing := atan2(-offset.x,-offset.z)
		if range_to(deer.position) > 2.9 or absf(angle_difference(game.player.rotation.y,facing)) > 0.6:
			await steer(offset,5)
		else:
			await key(KEY_J)
			await ticks(26)
	var attacked: bool = deer.hp < start_hp
	var approach := Vector3(29,0,-50)
	await walk_near(approach,0.55,34)
	var deer_gap := Vector2(deer.position.x-29,deer.position.z+54).length()
	if not attacked or range_to(approach) > 0.85 or deer_gap >= 8.0:
		print("CAMP PRECONDITION NOT MET: strike=",attacked," player_gap=",range_to(approach)," deer_gap=",deer_gap)
		quit(2)
		return
	var parked_hp: float = game.hp
	await ticks(900)
	print("BASELINE_METRIC ",JSON.stringify({"attacker_id":4,"deer_hp_before":start_hp,"deer_hp_after_strike":deer.hp,
		"deer_initial_gap_to_lit_shrine_m":deer_gap,"parked_hp":parked_hp,"after_15s_hp":game.hp}))
	check(game.hp == parked_hp and not game.paused,"provoked historical deer cannot damage player waiting at lit Tinglan respawn spot")
	print("BASELINE INPUT CHECKS count=",checks," passed=",not failed)
	quit(1 if failed else 0)
