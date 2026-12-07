extends SceneTree

const Land = preload("res://landscape.gd")
const Space = preload("res://combat_space.gd")
const Game = preload("res://world.tscn")

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game := Game.instantiate()
	root.add_child(game)
	var work: RefCounted = game.habitat
	var life: RefCounted = game.life
	game.seals[4] = true
	game.seals[5] = true
	work.refresh()
	life.inventory[0] = 2
	life.inventory[1] = 2
	life.gear.pick = true
	life.gear.pike = true
	life.gear.staff = true
	game.tactics.weapon = "staff"
	var southern_rock: Dictionary = find_rock(work.sites,false)
	var lakeside_rock: Dictionary = find_rock(work.sites,true)
	if southern_rock.is_empty() or lakeside_rock.is_empty():
		expect(false,"both regions have working mineral sources")
		quit(1)
		return
	work.harvest(southern_rock)
	work.harvest(lakeside_rock)
	expect(work.shale == 1 and work.quartz == 1 and game.frontier.ores == 2,"local rock yields distinct materials and iron")
	game.player.position = at_bench(work.stations,0)
	work.make("carry_frame")
	expect(work.shale == 1 and not life.gear.has("carry_frame"),"wrong workshop cannot consume resources")
	game.player.position = at_bench(work.stations,4)
	work.make("carry_frame")
	expect(life.gear.has("carry_frame") and work.shale == 0,"southern bench makes the hauling frame")
	game.player.position = at_bench(work.stations,5)
	work.make("pike_collar")
	expect(life.gear.has("pike_collar") and work.quartz == 0 and game.frontier.ores == 1,"lakeside bench makes the pike collar")
	var blockers: Array[Vector3] = work.station_obstacles(game.player.position)
	expect(not Space.clear(game.player.position,Space.WALK_RADIUS,blockers),"workbench has a physical footprint")
	var enemy: Node3D = game.beasts[1]
	game.target = enemy
	game.tactics.opening = 1.3
	game.tactics.opening_id = enemy.id
	life.energy = 40.0
	game.frontier.begin_thrust()
	expect(is_equal_approx(life.energy,31.0) and is_equal_approx(game.frontier.strike_time,0.23),"pike collar changes counter thrust timing and cost")
	game.target = null
	game.player.position = game.frontier.ore_nodes[0].position
	var ores: int = game.frontier.ores
	life.energy = 5.0
	game.frontier.mine()
	expect(game.frontier.ores == ores and life.energy == 5.0,"unassisted ore vein rejects stamina below the full cost")
	game.party[2] = {"level":1,"xp":0,"bond":1}
	game.set_companion(2)
	game.companion.position = game.player.position+Vector3.RIGHT
	game.frontier.mine()
	expect(game.frontier.ores == ores+4 and life.energy == 0.0,"nearby stone ally mines on exactly five stamina")
	game.frontier.mine()
	expect(game.frontier.ores == ores+4,"mined vein cannot immediately pay out again")
	game.mounted = true
	life.gear.erase("carry_frame")
	life.energy = 40.0
	life.tick(game,1.0,true,true)
	var unassisted: float = life.energy
	life.gear.carry_frame = true
	life.energy = 40.0
	life.tick(game,1.0,true,true)
	expect(is_equal_approx(life.energy-unassisted,0.036),"hauling frame reduces mounted sprint stamina cost")
	game.mounted = false
	print("REGIONAL WORK %d/%d" % [checks-failures,checks])
	quit(1 if failures > 0 else 0)

func find_rock(sites: Array[Dictionary], deep: bool) -> Dictionary:
	for spot in sites:
		if spot.kind == "rock" and spot.at.z <= -115.0 and (spot.at.z <= -162.0) == deep:
			return spot
	return {}

func at_bench(stations: Array[Dictionary], region: int) -> Vector3:
	for station in stations:
		if station.kind == "bench" and station.region == region:
			return station.node.global_position
	return Land.START

func expect(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ")+message)
	failures += int(not ok)
