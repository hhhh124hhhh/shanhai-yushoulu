extends Node

const AIEvents = preload("res://ai_game_events.gd")

const OUTPUT := "user://playtest"
const SCHEMA := 1
const FLUSH_MS := 2000
const MAX_BATCH := 128
const BEFORE_DEATH_MS := 12000
const AFTER_RETRY_S := 6.0

var enabled := false
var session_id := ""
var profile_id := ""
var build_id := ""
var source := ""
var output_dir := ""
var stream: FileAccess
var batch := PackedStringArray()
var start_ms := 0
var next_flush := 0
var started_utc := 0.0
var sequence := 0
var scene_id := 0
var attempt := 0
var mode := ""
var sim_s := 0.0
var attempts: Array[Dictionary] = []
var deaths: Array[Dictionary] = []
var counts := {}
var last_state := {}
var last_save := {}
var scene_save := {}
var recent: Array[Vector2i] = []
var recent_start := 0
var recovered_at := -1.0
var sample_at := 0.0
var last_inputs := ""
var last_resources := Vector3.ZERO
var have_resources := false
var ai_run := ""
var next_observation_ms := 0
var ai_events: AIEvents

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--no-playtest-log" in args:
		return
	var test := "--playtest-test" in args
	for arg in args:
		if arg.ends_with("-showcase") and not test:
			return
	source = "automated_test" if test else ("editor_playtest" if OS.has_feature("editor") else "player")
	if not test:
		for arg in args:
			if arg.begins_with("--ai-run="):
				ai_run = arg.trim_prefix("--ai-run=")
		var valid_id := RegEx.new()
		valid_id.compile("^[0-9a-f]{32}$")
		if valid_id.search(ai_run) != null:
			for candidate in ["vision_ai","state_ai","scripted_ai"]:
				if "--ai-player="+candidate in args:
					source = candidate
					break
		if not source in ["vision_ai","state_ai","scripted_ai"]:
			ai_run = ""
	if OS.has_feature("web") and not test:
		return
	if DisplayServer.get_name() == "headless" and not test and (ai_run.is_empty() or "--ai-transport=game_events" not in args):
		return
	build_id = str(ProjectSettings.get_setting("application/config/version","unversioned"))
	start_ms = Time.get_ticks_msec()
	started_utc = Time.get_unix_time_from_system()
	session_id = "%d-%s" % [int(started_utc),identifier()]
	output_dir = OUTPUT.path_join(session_id)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		return
	profile_id = FileAccess.get_file_as_string(OUTPUT.path_join("profile.txt")).strip_edges() if FileAccess.file_exists(OUTPUT.path_join("profile.txt")) else ""
	if profile_id.is_empty():
		profile_id = identifier()
		var profile := FileAccess.open(OUTPUT.path_join("profile.txt"),FileAccess.WRITE)
		if profile != null:
			profile.store_string(profile_id)
			profile.close()
	stream = FileAccess.open(output_dir.path_join("events.jsonl"),FileAccess.WRITE)
	enabled = stream != null
	if enabled and not ai_run.is_empty() and "--ai-transport=game_events" in args:
		ai_events = AIEvents.new(output_dir,ai_run)
	emit("session_start",{"started_utc_unix":started_utc,"source":source,"profile_id":profile_id,
		"engine":Engine.get_version_info().get("string",""),"platform":OS.get_name(),"physics_hz":Engine.physics_ticks_per_second,
		"video_recording":OS.get_cmdline_args().has("--write-movie"),"ai_run":ai_run,
		"ai_transport":"game_events" if ai_events != null else ("desktop" if not ai_run.is_empty() else "")})
	flush(true)

func identifier() -> String:
	return Crypto.new().generate_random_bytes(12).hex_encode()

func enter_scene(next_mode: String) -> void:
	if not enabled:
		return
	scene_id += 1
	mode = next_mode
	scene_save = {}
	emit("scene_enter",{"mode":mode})

func begin_play(reason: String) -> void:
	if not enabled:
		return
	end_play("replaced")
	attempt += 1
	attempts.append({"id":attempt,"mode":mode,"reason":reason,"start_seq":sequence+1,
		"start_play_ms":int(sim_s*1000.0)})
	sample_at = sim_s
	recent.clear()
	recent_start = 0
	last_inputs = ""
	last_state = {}
	have_resources = false
	emit("attempt_start",{"reason":reason,"mode":mode,"save":scene_save.duplicate()})

func end_play(reason: String) -> void:
	if not enabled or attempts.is_empty() or attempts[-1].has("end_seq"):
		return
	if recovered_at >= 0.0:
		deaths[-1]["recovery_end_seq"] = sequence
		recovered_at = -1.0
	attempts[-1].merge({"end_seq":sequence+1,"outcome":reason,"end_play_ms":int(sim_s*1000.0)},true)
	emit("attempt_end",{"outcome":reason})
	flush(true)

func advance(delta: float) -> void:
	if enabled:
		sim_s += delta

func observe_resources(hp: float, fruit: int, tokens: int) -> void:
	var current := Vector3(hp,fruit,tokens)
	if current != last_resources or not have_resources:
		var delta := current-last_resources if have_resources else Vector3.ZERO
		have_resources = true
		last_resources = current
		emit("resources",{"hp":hp,"fruit":fruit,"tokens":tokens,"hp_delta":delta.x,"fruit_delta":int(delta.y),"tokens_delta":int(delta.z)})

func sample(world: Node3D, inputs: String, sprint: bool) -> void:
	if not enabled:
		return
	var changed := last_inputs != inputs
	if changed:
		last_inputs = inputs
		emit("movement_input",{"held":inputs,"sprint":sprint})
	if recovered_at >= 0.0 and sim_s >= recovered_at:
		deaths[-1]["recovery_end_seq"] = sequence+1
		emit("death_recovery_end",{"death_seq":deaths[-1].seq})
		recovered_at = -1.0
		flush(true)
	if sim_s + 0.00001 < sample_at:
		return
	var state: Dictionary = world.playtest_state()
	last_state = state
	emit("state_sample",state)
	sample_at = sim_s + (0.20 if state.engaged else 0.50)

func mark_death(state: Dictionary, hit_seq: int) -> void:
	if not enabled:
		return
	if recovered_at >= 0.0:
		deaths[-1]["recovery_end_seq"] = sequence
		recovered_at = -1.0
	var cutoff := int(sim_s * 1000.0) - BEFORE_DEATH_MS
	while recent_start < recent.size() and recent[recent_start].y < cutoff:
		recent_start += 1
	var death := {"seq":sequence+1,"attempt":attempt,"hit_seq":hit_seq,"play_ms":int(sim_s*1000.0),
		"from_seq":recent[recent_start].x if recent_start < recent.size() else sequence+1,"state":state}
	deaths.append(death.duplicate(true))
	last_state = state
	emit("death",death)
	end_play("death")

func recover(reason: String, state: Dictionary) -> void:
	if not enabled or deaths.is_empty() or deaths[-1].has("resolution_seq"):
		return
	deaths[-1]["resolution_seq"] = sequence+1
	deaths[-1]["resolution"] = reason
	if reason == "retry":
		recovered_at = sim_s + AFTER_RETRY_S
		deaths[-1]["retry_attempt"] = attempt
	emit("death_resolution",{"death_seq":deaths[-1].seq,"resolution":reason,"state":state})
	flush(true)

func save_result(operation: String, slot: String, status: String, revision: String = "", reason: String = "") -> void:
	if not enabled:
		return
	var data := {"operation":operation,"slot":slot.get_file(),"status":status,"snapshot_sha256":revision,"reason":reason,
		"previous_snapshot_sha256":last_save.get("snapshot_sha256","") if last_save.get("slot","") == slot.get_file() else ""}
	if status == "ok":
		last_save = data.duplicate()
		scene_save = data.duplicate()
	emit("save_io",data)

func emit(event: String, data: Dictionary = {}) -> int:
	if not enabled:
		return 0
	sequence += 1
	var play_ms := int(sim_s*1000.0)
	batch.append(JSON.stringify({"schema":SCHEMA,"session":session_id,"build":build_id,"seq":sequence,
		"ms":Time.get_ticks_msec()-start_ms,"play_ms":play_ms,"scene":scene_id,"attempt":attempt,
		"event":event,"data":data}))
	counts[event] = int(counts.get(event,0))+1
	if not attempts.is_empty() and not attempts[-1].has("end_seq"):
		recent.append(Vector2i(sequence,play_ms))
		while recent_start < recent.size() and recent[recent_start].y < play_ms-BEFORE_DEATH_MS:
			recent_start += 1
		if recent_start >= MAX_BATCH:
			recent = recent.slice(recent_start)
			recent_start = 0
	if batch.size() >= MAX_BATCH:
		flush()
	return sequence

func _process(_delta: float) -> void:
	if enabled and Time.get_ticks_msec() >= next_flush:
		flush(true)

func observe_ai(world: Node3D) -> void:
	if not enabled or ai_run.is_empty():
		return
	if ai_events != null:
		ai_events.step(world.get_viewport())
	var now := Time.get_ticks_msec()
	if now < next_observation_ms:
		return
	next_observation_ms = now+150
	var result := {"schema":1,"run":ai_run,"session":session_id,"build":build_id,"source":source,
		"seq":sequence,"ms":now-start_ms,"play_ms":int(sim_s*1000.0)}
	if source != "vision_ai":
		result["screen"] = world.ai_public_screen()
	var temporary := output_dir.path_join("observation.tmp")
	var file := FileAccess.open(temporary,FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(result))
		file.close()
		DirAccess.rename_absolute(temporary,output_dir.path_join("observation.json"))

func flush(update_summary := false, complete := false) -> void:
	if not enabled:
		return
	if not batch.is_empty():
		stream.store_string("\n".join(batch)+"\n")
		stream.flush()
		batch.clear()
		if stream.get_error() != OK:
			stream.close()
			enabled = false
			return
	if not update_summary:
		return
	next_flush = Time.get_ticks_msec()+FLUSH_MS
	var summary := {"schema":SCHEMA,"session":session_id,"source":source,"profile_id":profile_id,"build":build_id,
		"started_utc_unix":started_utc,"duration_ms":Time.get_ticks_msec()-start_ms,"play_ms":int(sim_s*1000.0),
		"last_seq":sequence,"clean_exit":complete,"attempts":attempts,"deaths":deaths,"counts":counts,
		"latest_state":last_state,"latest_saved_snapshot":last_save,"event_file":"events.jsonl"}
	var target := output_dir.path_join("summary.json")
	var file := FileAccess.open(target+".tmp",FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(summary,"\t")+"\n")
		file.flush()
		var ok := file.get_error() == OK
		file.close()
		if ok:
			DirAccess.rename_absolute(target+".tmp",target)

func _exit_tree() -> void:
	if enabled:
		end_play("session_exit")
		emit("session_end")
		flush(true,true)
		if enabled:
			stream.close()

static func point(value: Vector3) -> Array:
	return [snappedf(value.x,0.01),snappedf(value.y,0.01),snappedf(value.z,0.01)]
