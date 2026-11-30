extends SceneTree

const Game = preload("res://world.tscn")
const Land = preload("res://landscape.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game := Game.instantiate()
	root.add_child(game)
	var ecology: RefCounted = game.combat.wild
	var origin := Land.ground(0.0,-20.7)
	game.player.position = Land.ground(0.0,-24.5)
	var fox: Node3D = game.spawn_wild(111,0,origin)
	fox.rotation.y = 0.0
	var rear := Land.ground(0.0,-17.6)
	expect(not ecology.senses(fox,rear,0.0),"walking quietly behind is outside vision")
	expect(ecology.senses(fox,rear,5.0),"a sprint close behind can be heard")
	for i in range(15):
		ecology.step(fox,game.player.position,0.05)
	expect(not fox.wild_engaged,"an undisturbed fox observes instead of immediately attacking")
	fox.hp -= 2.0
	ecology.step(fox,game.player.position,0.05)
	expect(fox.wild_provoked and not fox.wild_engaged,"injury starts awareness with a reaction delay")
	for i in range(12):
		ecology.step(fox,game.player.position,0.05)
	expect(fox.wild_engaged,"a provoked fox acquires the player after the delay")
	fox.move_age = -1.0
	fox.windup = 0.0
	fox.cooldown = 2.0
	fox.rotation.y = 0.0
	ecology.face(fox,Vector3.BACK,0.05)
	expect(absf(fox.rotation.y) <= 0.20,"a half-turn cannot snap in one step")
	fox.position = Land.ground(7.2,-20.7)
	ecology.step(fox,Land.ground(35.0,-20.7),0.1)
	expect(not fox.wild_engaged and fox.wild_intent == "return","leash releases the player and sends the fox home")
	var bo: Node3D = game.spawn_wild(112,3,origin)
	bo.rotation.y = 0.0
	game.combat.start_move(bo,Land.ground(0.0,-24.7),null,false,true)
	var endpoint: Vector3 = bo.move_end
	game.combat.update_wild(bo,Land.ground(4.0,-22.0),0.1)
	expect(bo.move_end == endpoint and is_zero_approx(bo.rotation.y),"a committed charge preserves the declared direction")
	expect(not ecology.slot_open(fox,origin),"the second wild beast waits while the first commits")
	bo.move_age = -1.0
	bo.windup = 0.0
	expect(ecology.slot_open(fox,origin),"a second beast can commit after the first releases its turn")
	var turtle: Node3D = game.spawn_wild(113,4,Land.ground(5.0,-20.7))
	game.combat.start_move(turtle,Land.ground(5.0,-23.7),null,false,true)
	expect(turtle.move_end == turtle.move_from,"the shell ring is anchored around the turtle")
	var center: Vector3 = turtle.position
	expect(game.combat.motion_contact(turtle,Land.grounded(center+Vector3.RIGHT*1.2),0.0),"the shell ring covers the visible side")
	expect(not game.combat.motion_contact(turtle,Land.grounded(center+Vector3.RIGHT*2.8),0.0),"the shell ring does not cover beyond its border")
	var bai: Node3D = game.spawn_wild(114,5,Land.ground(-6.0,-20.7))
	bai.rotation.y = 0.0
	game.combat.start_move(bai,Land.ground(-6.0,-26.1),null,false,true)
	expect(not game.combat.motion_contact(bai,Land.ground(-2.7,-25.8),0.0),"side movement leaves the fixed White Ze ray")
	expect(not game.combat.motion_contact(bai,Land.ground(-6.0,-29.0),0.0),"the ray has a finite reach")
	print("WILD ECOLOGY %d/%d" % [checks-failures,checks])
	quit(1 if failures > 0 else 0)

func expect(ok: bool, description: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ")+description)
	failures += int(not ok)
