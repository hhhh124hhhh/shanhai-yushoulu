extends Node

const Score = preload("res://score.gd")
const BUS_LAYOUT = preload("res://audio_bus_layout.tres")
const SILENT_DB := -80.0
const CUE_DB := {
	"title": -6.0, "valley": -11.0, "heights": -11.0, "night": -14.0,
	"rain": -14.0, "ride": -12.0, "camp": -11.0, "danger": -14.0,
	"battle": -9.0, "boss": -8.0, "ritual": -10.0, "chapter": -8.0, "workshop": -15.0
}
const HOLDS := {"boss": 5.0, "battle": 3.6, "danger": 2.5}
const INTENSITY := {"danger": 1, "battle": 2, "boss": 3}
const INTERMITTENT := ["valley", "heights", "night", "rain", "camp", "workshop"]
const GAPS := {"valley": 25.0, "heights": 20.0, "night": 32.0, "rain": 31.0, "camp": 18.0, "workshop": 30.0}
const BED_DB := {"wind": -22.0, "rain": -18.0, "water": -16.0, "night": -21.0}
const BED_LAYERS := ["wind", "rain", "water", "night"]
const BIRD_FILES := ["bird_1", "bird_2", "bird_3"]
const TRACKS := {
	"music": [&"Music"],
	"environment": [&"Environment"],
	"action": [&"Foley", &"Combat"],
	"interface": [&"UI", &"Accents"],
}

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
	var seed_arg := ""
	var excluded: PackedStringArray = []
	var solo := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mute-audio="):
			excluded = arg.trim_prefix("--mute-audio=").split(",",false)
		elif arg.begins_with("--solo-audio="):
			solo = arg.trim_prefix("--solo-audio=")
		elif arg.begins_with("--audio-seed="):
			seed_arg = arg.trim_prefix("--audio-seed=")
	for track in TRACKS:
		var muted: bool = track in excluded or (TRACKS.has(solo) and track != solo)
		for bus in TRACKS[track]:
			AudioServer.set_bus_mute(AudioServer.get_bus_index(bus),muted)
	if DisplayServer.get_name() == "headless":
		return
	rng.randomize()
	if seed_arg.is_valid_int():
		rng.seed = seed_arg.to_int()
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
		call.unit_size = 4.5
		call.max_distance = 27.0
		call.volume_db = -13.0
		call.max_db = call.volume_db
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
			if animal.is_finite() and animal.distance_squared_to(origin) <= 22.0*22.0 and rng.randf() < 0.42:
				play_call("beast", animal)
			else:
				var direction := Vector3.FORWARD.rotated(Vector3.UP,rng.randf_range(0.0,TAU))
				play_call(BIRD_FILES[rng.randi_range(0, BIRD_FILES.size() - 1)],
					origin + direction*rng.randf_range(7.0,13.0) + Vector3.UP*3.0)

func switch_to(cue: String) -> void:
	if current in ["camp","workshop"] and cue in ["camp","workshop"]:
		current = cue
		return
	var outgoing := music[active_slot]
	var outgoing_asset := "camp" if current == "workshop" else current
	if current in INTERMITTENT:
		if outgoing.playing:
			positions[outgoing_asset] = outgoing.get_playback_position()
		else:
			positions.erase(outgoing_asset)
	fade_from = db_to_linear(outgoing.volume_db)
	active_slot = 1 - active_slot
	var incoming := music[active_slot]
	incoming.stop()
	incoming.stream = null
	incoming.volume_db = SILENT_DB
	var asset := "camp" if cue == "workshop" else cue
	var stream := load_audio("music/" + asset, cue not in INTERMITTENT and cue != "chapter")
	if asset == "camp" and stream == null:
		stream = original_score
	if stream != null:
		incoming.stream = stream
		var resume := float(positions.get(asset, 0.0)) if cue in INTERMITTENT else 0.0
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
	target = maxf(SILENT_DB,target + linear_to_db(maxf(0.0001,phrase_fade)))
	incoming.volume_db = move_toward(incoming.volume_db,target,delta*120.0) if fade >= 1.0 else target
	phrase_fade = minf(1.0, phrase_fade + delta / 1.5)

func move_gain(player: AudioStreamPlayer, target: float, step: float) -> void:
	player.volume_db = move_toward(player.volume_db, maxf(SILENT_DB, target), step)

func play_call(key: String, point: Vector3) -> void:
	var stream := load_audio("environment/" + key)
	if stream == null:
		return
	for call in calls:
		if not call.playing:
			call.volume_db = -9.0 if key == "beast" else -13.0
			call.max_db = call.volume_db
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
		ui.volume_db = -11.0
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
