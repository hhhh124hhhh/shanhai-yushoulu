extends "res://scripts/check_opening.gd"

func _run() -> void:
	if FileAccess.file_exists(SAVE):
		quit(2)
		return
	await open_title()
	await pick(&"new")
	await ticks(90)
	game = current_scene
	var enemy = lesson_fox()
	for actor in game.beasts:
		if actor.kind == 2 and actor.id != 8:
			enemy = actor
			break
	game.player.position = Vector3(0,0,11)
	enemy.position = game.player.position + Vector3.FORWARD * 3
	game.target = enemy
	game.imminent_threat = null
	enemy.windup = 0.0
	enemy.wild_intent = ""
	game.life.inventory[0] = 1
	game.life.inventory[1] = 0
	game.update_hud()
	var tip = game.hud.tip
	print(game.hud.target.text," ",tip.text)
	check(tip.text.contains("枝木1/2") and tip.text.contains("砾石0/1") and not tip.text.contains("杖击"),"empty hands show missing materials")
	game.strike()
	check(game.hud.toast.text.contains(tip.text),"J repeats gathering guidance")
	game.life.inventory[0] = 2
	game.life.inventory[1] = 1
	game.update_hud()
	check(tip.text.contains("I 打开行囊"),"materials ready")
	enemy.windup = 0.5
	game.update_hud()
	check(not tip.text.contains("行囊") and not tip.text.contains("杖击"),"incoming attack has priority")
	enemy.windup = 0.0
	game.life.gear["sling"] = true
	game.tactics.weapon = "sling"
	game.update_hud()
	check(tip.text == "J 投石","sling only")
	game.life.gear["staff"] = true
	game.tactics.weapon = "staff"
	game.update_hud()
	check(tip.text.contains("杖击"),"staff equipped")
	await report()
