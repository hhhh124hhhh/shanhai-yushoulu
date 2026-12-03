extends Node

const Score = preload("res://score.gd")
const BUS_LAYOUT = preload("res://audio_bus_layout.tres")
const SILENT_DB := -80.0
const CUE_DB := {
	"title": -3.0, "valley": -10.0, "heights": -10.0, "night": -12.0,
	"rain": -13.0, "ride": -8.0, "camp": -10.0, "danger": -10.0,
	"battle": -5.0, "boss": -4.0, "ritual": -7.0, "chapter": -6.0, "workshop": -5.0
}
const HOLDS := {"boss": 5.0, "battle": 3.6, "danger": 2.5}
const INTENSITY := {"danger": 1, "battle": 2, "boss": 3}
const INTERMITTENT := ["valley", "heights", "night", "rain", "camp", "workshop"]
const GAPS := {"valley": 25.0, "heights": 20.0, "night": 32.0, "rain": 31.0, "camp": 18.0, "workshop": 30.0}
const BED_DB := {"wind": -19.0, "rain": -12.0, "water": -12.0, "night": -20.0}
const BED_LAYERS := ["wind", "rain", "water", "night"]
const BIRD_FILES := ["bird_1", "bird_2", "bird_3"]

var music: Array[AudioStreamPlayer] = []
var beds: Dictionary = {}
var streams: Dictionary = {}
var positions: Dictionary = {}
var current := ""
var candidate := ""
var candidate_time := 0.0
var hold := 0.0
var gap := 0.0
var duck := 0.0
var duck_db := 0.0
var active_slot := 0
var fade := 1.0
var fade_duration := 2.0
var fade_from := 0.0
var phrase_fade := 1.0
var calls: Array[AudioStreamPlayer3D] = []
var call_timer := 9.0
var rng := RandomNumberGenerator.new()
var ui: AudioStreamPlayer
var accent: AudioStreamPlayer
var accent_priority := 0
var original_score: AudioStreamWAV

func _ready() -> void:
	AudioServer.set_bus_layout(BUS_LAYOUT)
	if DisplayServer.get_name() == "headless":
		return
	rng.randomize()
	for i in range(2):
		music.append(make_player(&"Music"))
	for bed: String in BED_LAYERS:
		var stream := load_audio("environment/" + bed, true)
		if stream != null:
			var player := make_player(&"Environment")
			player.stream = stream
			player.play()
			beds[bed] = player
	for i in range(2):
		var call := AudioStreamPlayer3D.new()
		call.bus = &"Environment"
		call.unit_size = 8.0
		call.max_distance = 38.0
		call.volume_db = -9.0
		add_child(call)
		calls.append(call)
	ui = make_player(&"UI")
	accent = make_player(&"Accents")
	original_score = Score.make_stream()

func make_player(bus_name: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus_name
	player.volume_db = SILENT_DB
	add_child(player)
	return player

func load_audio(path: String, loop := false) -> AudioStream:
	if streams.has(path):
		return streams[path]
	var full := "res://assets/audio/" + path + ".ogg"
	if not ResourceLoader.exists(full):
		return null
	var stream := load(full) as AudioStreamOggVorbis
	if stream == null:
		return null
	stream.loop = loop
	streams[path] = stream
	return stream

func tick(delta: float, wanted: String, darkness: float, rain: bool, water: float,
		origin: Vector3, quiet: bool, animal: Vector3) -> void:
	if music.is_empty():
		return
	hold = maxf(0.0, hold - delta)
	duck = maxf(0.0, duck - delta)
	if wanted != candidate:
		candidate = wanted
		candidate_time = 0.0
	candidate_time += delta
	var immediate := wanted in ["", "title", "chapter", "ritual", "boss"]
	var escalation := int(INTENSITY.get(wanted, 0)) > int(INTENSITY.get(current, 0))
	var permitted := immediate or escalation or hold <= 0.0
	var settled := immediate or candidate_time >= (0.55 if HOLDS.has(wanted) else 2.2)
	if wanted != current and permitted and settled and fade >= 1.0:
		switch_to(wanted)
	if wanted == current and HOLDS.has(current):
		hold = HOLDS[current]
	update_music(delta)
	var gains := {
		"wind": 0.8 if rain else 1.0,
		"rain": 1.0 if rain else 0.0,
		"water": water,
		"night": darkness * (0.25 if rain else 1.0)
	}
	for bed: String in beds:
		var target := float(gains[bed]) * (0.58 if quiet else 1.0)
		move_gain(beds[bed], float(BED_DB[bed]) + linear_to_db(maxf(target, 0.0001)), delta * 17.0)
	call_timer -= delta
	if call_timer <= 0.0:
		call_timer = rng.randf_range(10.0, 24.0)
		if not quiet and not rain and darkness < 0.5 and current in INTERMITTENT:
			play_call(BIRD_FILES[rng.randi_range(0, BIRD_FILES.size() - 1)],
				origin + Vector3(rng.randf_range(-11, 11), 3, rng.randf_range(-11, 11)))
			if animal != Vector3.INF and rng.randf() < 0.56:
				play_call("beast", animal)

func switch_to(cue: String) -> void:
	var outgoing := music[active_slot]
	if current in INTERMITTENT:
		if outgoing.playing:
			positions[current] = outgoing.get_playback_position()
		else:
			positions.erase(current)
	fade_from = db_to_linear(outgoing.volume_db)
	active_slot = 1 - active_slot
	var incoming := music[active_slot]
	incoming.stop()
	incoming.stream = null
	incoming.volume_db = SILENT_DB
	var stream := load_audio("music/" + cue, cue not in INTERMITTENT and cue != "chapter")
	if cue == "workshop" or (cue == "camp" and stream == null):
		stream = original_score
	if stream != null:
		incoming.stream = stream
		var resume := float(positions.get(cue, 0.0)) if cue in INTERMITTENT else 0.0
		incoming.play(minf(resume, maxf(0.0, stream.get_length() - 1.0)))
	current = cue
	gap = 0.0
	fade = 0.0
	phrase_fade = 1.0
	fade_duration = 1.15 if HOLDS.has(cue) or cue == "ritual" else 2.8

func update_music(delta: float) -> void:
	var incoming := music[active_slot]
	var outgoing := music[1 - active_slot]
	if fade < 1.0:
		fade = minf(1.0, fade + delta / fade_duration)
		outgoing.volume_db = linear_to_db(maxf(0.0001, fade_from * cos(fade * PI * 0.5)))
		if fade >= 1.0:
			outgoing.stop()
	duck_db = move_toward(duck_db, -8.0 if duck > 0.0 else 0.0, delta * (34.0 if duck > 0.0 else 9.0))
	var target := float(CUE_DB.get(current, SILENT_DB)) + duck_db
	target += linear_to_db(maxf(0.0001, sin(fade * PI * 0.5)))
	if incoming.playing and current in INTERMITTENT:
		var remaining := incoming.stream.get_length() - incoming.get_playback_position()
		target += linear_to_db(maxf(0.0001, minf(1.0, remaining / 2.4)))
		gap = GAPS[current]
	elif incoming.stream != null and current in INTERMITTENT:
		gap -= delta
		if gap <= 0.0:
			incoming.play()
			phrase_fade = 0.0
			positions.erase(current)
	incoming.volume_db = maxf(SILENT_DB, target + linear_to_db(maxf(0.0001, phrase_fade)))
	phrase_fade = minf(1.0, phrase_fade + delta / 1.5)

func move_gain(player: AudioStreamPlayer, target: float, step: float) -> void:
	player.volume_db = move_toward(player.volume_db, maxf(SILENT_DB, target), step)

func play_call(key: String, point: Vector3) -> void:
	var stream := load_audio("environment/" + key)
	if stream == null:
		return
	for call in calls:
		if not call.playing:
			call.global_position = point
			call.stream = stream
			call.pitch_scale = rng.randf_range(0.91, 1.09)
			call.play()
			return

func play_ui(key: String, fallback: AudioStream = null) -> void:
	if ui == null:
		return
	var stream := load_audio("effects/" + key)
	if stream == null:
		stream = fallback
	if stream != null:
		ui.stream = stream
		ui.volume_db = -7.0
		ui.play()

func play_accent(key: String) -> bool:
	if accent == null:
		return false
	var priority := int({"crafted": 1, "growth": 1, "bonded": 2, "chapter": 3}.get(key, 0))
	if accent.playing and priority < accent_priority:
		return false
	var stream := load_audio("effects/" + key)
	if stream == null:
		return false
	accent.stream = stream
	accent_priority = priority
	accent.volume_db = -3.0
	accent.play()
	duck = maxf(duck, stream.get_length() + 0.25)
	return true
