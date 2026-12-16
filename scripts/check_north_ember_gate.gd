extends "res://scripts/check_gameplay_regressions.gd"

const game_capability = preload("res://beast_capabilities.gd")

func _run() -> void:
	if FileAccess.file_exists(SAVE) or FileAccess.file_exists("user://journey-valley-slice.json"):
		push_error("Run with an isolated user directory.")
		quit(2)
		return
	for kind in range(-1,7):
		check(not game_capability.can_traverse(kind,&"ember_path",false) and game_capability.can_traverse(kind,&"ember_path",true) == (kind == 0),"whitelist %d"%kind)
	for side in [-1.0,1.0]:
		var anchor := Vector3(-19.965,0,-31.0+0.22*side)
		var pos := anchor
		for i in 220:
			pos = Routes.constrain(pos,pos+Vector3.FORWARD*side*0.125,false)
		check(pos == anchor,"220-step edge stable " + str(anchor))
		check(Routes.constrain(pos,pos+Vector3.BACK*side,false) == pos+Vector3.BACK*side,"can step back")
		var inner := Vector3(-19.965,0,-31.0+0.1*side)
		check(Routes.constrain(inner,inner+Vector3.BACK*side,false) == inner+Vector3.BACK*side,"legacy position can exit")
		check(Routes.constrain(inner,inner+Vector3.FORWARD*side,false) == inner,"legacy position cannot move deeper")
		check(Routes.constrain(anchor,anchor+Vector3.FORWARD*5*side,true) == anchor+Vector3.FORWARD*5*side,"fox sweep")
		check(Routes.constrain(anchor,anchor+Vector3.FORWARD*5*side,false) == anchor,"no fox sweep")
	for kind in [-1,1,0]:
		await load_fixture(Vector3(-19.965,0,-27),[kind] if kind >= 0 else [],kind)
		await ticks(60)
		if kind >= 0:
			if not check(await board(),"mounted "+str(kind)):
				continue
			await walk_near(Vector3(-19.965,0,-28.5),0.38,64)
		print("start ",kind," ",game.player.position," yaw ",game.yaw)
		var low_z := 1.0e3
		send(KEY_W,true)
		for frame in (218 if kind != 0 else 52):
			await ticks(1)
			var z: float = game.companion.position.z if game.mounted else game.player.position.z
			low_z = minf(low_z,z)
		send(KEY_W,false)
		await ticks(2)
		print("min ground z ",low_z)
		print("out ",kind," ",game.player.position," tip ",game.hud.tip.text," route ",game.journey.taken_routes," mounted ",game.mounted)
		if kind != 0:
			check(absf(low_z+30.78)<0.001,"real W held, gate remains closed")
			check(game.hud.terrain_hint.is_visible_in_tree() and game.hud.terrain_hint.text == Routes.EMBER_WARNING,"bottom tip")
			check(not bool(game.journey.taken_routes & 1),"no false traversal")
			await key(KEY_S,42)
			check(game.player.position.z > -30.3,"can back out")
		else:
			check(game.player.position.z < -31 and bool(game.journey.taken_routes & 1),"fox passed route")
	print("EMBER CHECKS ",checks," passed=",not failed)
	quit(1 if failed else 0)
