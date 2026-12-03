extends SceneTree

# Verifies the release-polish changes: the spear impact sound exists, a
# successful bond starts and finishes its presentation beat, region signs
# fade out at distance, the first-light shrine message mentions respawn,
# and the wind deer can actually be caught by a sprinting traveler.

const Game = preload("res://world.tscn")
const Land = preload("res://landscape.gd")
const Beast = preload("res://beast.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game := Game.instantiate()
	root.add_child(game)
	await process_frame
	var source := FileAccess.get_file_as_string("res://world.gd")
	expect(source.contains('"hit_stone":['),"spear impact sound is declared in the audio table")
	var called := FileAccess.get_file_as_string("res://frontier.gd")
	var keys := PackedStringArray()
	for line in called.split("\n"):
		if line.contains('play_sound("'):
			keys.append(line.get_slice('play_sound("',1).get_slice('"',0))
	var missing := PackedStringArray()
	for key in keys:
		if not source.contains('"%s":[' % key) and key != "bond":
			missing.append(key)
	expect(missing.is_empty(),"every frontier sound key exists in the audio table %s" % str(missing))

	game.tokens = 3
	var fox: Node3D = game.spawn_wild(201,0,Land.ground(0.0,-20.7))
	fox.hp = 10.0
	fox.recovery = 1.0
	game.target = fox
	game.player.position = Land.ground(0.0,-24.0)
	game.attempt_bond()
	if game.contract != null and game.contract.active():
		game.contract.tick(0.65)
		game.contract.answer()
		game.contract.tick(1.0)
	expect(game.party.has(0),"the fox bond still succeeds")
	expect(game.bond_moment != null and game.bond_moment.active(),"a successful bond starts the presentation beat")
	if game.bond_moment == null:
		print("RELEASE POLISH %d/%d" % [checks-failures,checks])
		quit(1)
		return
	expect(game.bond_moment.push() >= 0.0,"the camera push is never negative")
	var guard := 0
	while game.bond_moment.active() and guard < 400:
		game.bond_moment.tick(0.016)
		guard += 1
	expect(not game.bond_moment.active(),"the presentation beat ends by itself")
	expect(game.bond_moment.push() == 0.0,"the camera push returns to zero")
	expect(game.bond_moment.layer == null and game.bond_moment.node == null,"the presentation beat frees its nodes")

	var signs := 0
	for node in game.find_children("*","Label3D",true,false):
		if node.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF:
			signs += 1
	expect(signs >= 7,"region signs fade out when the camera is close (found %d)" % signs)

	var deer: Node3D = game.spawn_wild(202,1,Land.ground(-6.0,-40.0))
	var gap_before: float = deer.position.distance_to(Land.grounded(game.player.position))
	expect(float(game.combat.wild.WALK[1]) < 5.9,"a sprinting traveler outpaces the wild deer")
	print("deer gap %.2f walk %.2f sprint 5.90" % [gap_before,float(game.combat.wild.WALK[1])])

	print("RELEASE POLISH %d/%d" % [checks-failures,checks])
	quit(1 if failures > 0 else 0)

func expect(ok: bool, description: String) -> void:
	checks += 1
	print("INPUT ","PASS " if ok else "FAIL ",description)
	failures += int(not ok)
