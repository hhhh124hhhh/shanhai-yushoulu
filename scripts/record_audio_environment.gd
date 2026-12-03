extends SceneTree

const Game = preload("res://world.tscn")
const Land = preload("res://landscape.gd")
const Topography = preload("res://valley_topography.gd")

var game: Node3D
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	game = Game.instantiate()
	root.add_child(game)
	if "--chapter-only" in OS.get_cmdline_user_args():
		await record_chapter()
		quit(0 if errors == 0 else 1)
		return
	await witness("TITLE", 6.5, "title")
	game.resume_play()
	await witness("CAMP", 6.0, "camp")
	var bank := Vector3(Topography.TARN.x - 7.9, 0, Topography.TARN.y + 5.0)
	game.player.position = Land.grounded(bank)
	game.yaw = -0.9
	game.update_camera(0.0, true)
	game.life.minute = 13.0 * 60.0
	await witness("WATER_DAY", 8.0, "valley")
	var rainy := find_weather(2)
	if rainy >= 0.0:
		game.life.minute = rainy
	await witness("RAIN", 8.0, "rain")
	var clear_night := find_weather(0, true)
	if clear_night >= 0.0:
		game.life.minute = clear_night
	await witness("NIGHT", 8.0, "night")
	quit(0 if errors == 0 else 1)

func record_chapter() -> void:
	game.resume_play()
	await create_timer(2.6).timeout
	game.seals = {0: true, 1: true, 2: true, 3: true, 4: true, 5: true}
	game.victory = true
	game.claimed[21] = true
	var shrine: Vector3 = Land.SHRINES[6]
	game.player.position = Land.grounded(shrine + Vector3(1.0, 0, 4.0))
	game.yaw = game.heading(shrine - game.player.position)
	game.update_camera(0.0, true)
	game.attune(6)
	await witness("CHAPTER", 6.0, "chapter")
	if game.pages.current != &"complete":
		errors += 1

func find_weather(kind: int, at_night := false) -> float:
	var previous: float = game.life.minute
	for minute in range(360 if not at_night else 0, 10 * 1440, 180):
		game.life.minute = minute
		if game.life.weather() == kind and (not at_night or game.life.night() > 0.9):
			game.life.minute = previous
			return minute
	game.life.minute = previous
	return -1.0

func witness(label: String, seconds: float, expected: String) -> void:
	await create_timer(seconds).timeout
	var mixer := root.get_node("GameAudio")
	var layers: Array = mixer.music
	var current: String = mixer.current
	var played: bool = not layers.is_empty() and layers[mixer.active_slot].playing
	if not played or current != expected:
		errors += 1
	print("AUDIO ", label, " cue=", current, " playing=", played,
		" darkness=", game.life.night(), " weather=", game.life.weather())
