extends "res://valley_showcase.gd"

const ARENA := Vector3(0.0,0,-20.7)
const ROUNDS := [[0],[1],[2],[3],[4],[5],[0,3,4]]
const START_GAP := [6.7,5.4,3.6,4.6,3.45,5.2]

var round_index := -1
var round_time := 0.0
var actors: Array[Node3D] = []
var attacks := {}
var round_attacks := {}
var simultaneous_tells := 0
var active_tells := {}
var dodged := false

func update(game: Node3D, delta: float) -> Vector3:
	if game.preparing_camera:
		return Vector3.ZERO
	round_time += delta
	if round_index < 0:
		if round_time < 1.2 or game.preparing_camera:
			return Vector3.ZERO
		if game.paused:
			game.resume_play()
			return Vector3.ZERO
		for beast in game.beasts:
			beast.queue_free()
		game.beasts.clear()
		game.habitat.residents.clear()
		for i in range(game.habitat.TERRITORIES.size()):
			game.habitat.wildlife_rest[str(game.SPAWNS.size()+i)] = 50
		next_round(game)
		return Vector3.ZERO
	if game.paused:
		fail(game,"Wildlife capture paused in round %d at %.2fs page=%s hp=%.1f" % [round_index,round_time,game.pages.current,game.hp])
		return Vector3.ZERO
	if round_time >= 11.5:
		next_round(game)
		return Vector3.ZERO
	var opponent: Node3D = null
	var tells := 0
	for beast in actors:
		if not is_instance_valid(beast):
			continue
		var cue: bool = beast.windup > 0.0
		tells += int(cue)
		if cue and not active_tells.get(beast.id,false):
			attacks[beast.kind] = int(attacks.get(beast.kind,0))+1
			round_attacks[round_index] = int(round_attacks.get(round_index,0))+1
			print("WILD RECORD commit species=%d frame=%d time=%.2f round=%d" % [beast.kind,Engine.get_process_frames(),round_time,round_index])
			dodged = false
		active_tells[beast.id] = cue
		if opponent == null or cue or (opponent.windup <= 0.0 and beast.position.distance_squared_to(game.player.position) < opponent.position.distance_squared_to(game.player.position)):
			opponent = beast
	if round_index == 6:
		simultaneous_tells = maxi(simultaneous_tells,tells)
	if not is_instance_valid(opponent):
		return Vector3.ZERO
	var line: Vector3 = (opponent.position-game.player.position).slide(Vector3.UP)
	if line.length_squared() < 0.01:
		return Vector3.ZERO
	var facing := line.normalized()
	game.yaw = lerp_angle(game.yaw,game.heading(facing),1.0-exp(-delta*3.6))
	if round_time < 1.65:
		return Vector3.ZERO
	if opponent.windup > 0.0:
		if opponent.windup < 0.36 and not dodged:
			dodged = true
			if opponent.kind in [0,2,4]:
				game.dodge()
				game.dodge_dir = (facing.cross(Vector3.UP)*0.84-facing*0.47).normalized()
			else:
				game.dodge()
				game.dodge_dir = facing.cross(Vector3.UP)
		return Vector3.ZERO
	if game.dodge_time > 0.0:
		return Vector3.ZERO
	if round_time > 4.0 and line.length() <= 4.15 and game.frontier.strike_cd <= 0.0 and opponent.move_age < 0.0 and opponent.recovery > 0.18:
		game.frontier.begin_thrust()
		return Vector3.ZERO
	if opponent.kind in [1,5] and line.length() > 7.0:
		return facing*0.44
	if opponent.kind in [2,4] and line.length() > 3.45:
		return facing*0.4
	if line.length() < (4.65 if opponent.kind == 0 and round_time < 4.6 else 2.6):
		return -facing*0.65
	return Vector3.ZERO

func next_round(game: Node3D) -> void:
	for beast in actors:
		if is_instance_valid(beast):
			game.beasts.erase(beast)
			beast.queue_free()
	actors.clear()
	game.frontier.reset_combat()
	game.combat.reset_input()
	game.target = null
	round_index += 1
	round_time = 0.0
	if round_index >= ROUNDS.size():
		for k in range(6):
			if int(round_attacks.get(k,0)) < 1:
				fail(game,"Wildlife capture missed species %d" % k)
				return
		if simultaneous_tells > 1 or int(round_attacks.get(6,0)) < 2:
			fail(game,"Mixed encounter did not alternate cues")
			return
		print("WILD RECORD PASS %s rounds=%s max_tells=%d" % [attacks,round_attacks,simultaneous_tells])
		game.get_tree().quit()
		return
	game.player.position = Land.grounded(ARENA)
	game.player.rotation.y = 0.0
	game.yaw = 0.0
	game.camera_distance = 7.0
	game.velocity = Vector3.ZERO
	game.knock = Vector3.ZERO
	game.dodge_cd = 0.0
	game.dodge_time = 0.0
	game.invuln = 0.0
	game.hp = 100.0
	game.life.minute = 655.0+round_index*22.0
	game.life.energy = 100.0
	game.life.satiety = 100.0
	game.life.wound = 0.0
	game.life.gear = {"staff":true,"sling":true,"bracer":true,"pike":true,"oilcloth":true,"pike_collar":true}
	game.life.inventory = [0,18,0,0]
	game.life.sync(game)
	game.tactics.weapon = "staff"
	game.tactics.sync()
	var line_up: Array = ROUNDS[round_index]
	for i in range(line_up.size()):
		var kind: int = line_up[i]
		var offset := Vector3(float(i-1)*4.4,0.0,-0.8) if line_up.size() > 1 else Vector3.ZERO
		var pos := ARENA+Vector3.FORWARD*float(START_GAP[kind])+offset
		var beast: Node3D = game.spawn_wild(100+round_index*10+i,kind,pos)
		beast.rotation.y = game.heading(game.player.position-beast.position)
		beast.hp -= 1.25
		beast.seen = true
		actors.append(beast)
	game.update_camera(0.0,true)
	print("WILD RECORD begin round=%d frame=%d species=%s" % [round_index,Engine.get_process_frames(),line_up])
