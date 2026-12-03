extends "res://scripts/check_opening.gd"

var stems: Dictionary[String, AudioEffectRecord] = {}
var take_dir := ""

func _run() -> void:
	if "--portrait" in OS.get_cmdline_user_args():
		root.content_scale_size = Vector2i(540,960)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stems="):
			take_dir = arg.trim_prefix("--stems=")
	if not take_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(take_dir)
		for name in ["Music","Environment","Foley","Combat","UI","Accents"]:
			var bus := AudioServer.get_bus_index(name)
			var recorder := AudioEffectRecord.new()
			recorder.format = AudioStreamWAV.FORMAT_16_BITS
			AudioServer.add_bus_effect(bus,recorder)
			recorder.set_recording_active(true)
			stems[name] = recorder
	await super._run()

func report() -> void:
	for name in stems:
		var recorder := stems[name]
		recorder.set_recording_active(false)
		var recording := recorder.get_recording()
		var error := recording.save_to_wav(take_dir.path_join(name+".wav")) if recording != null else ERR_UNAVAILABLE
		print("OPENING STEM ",name," seconds=",recording.get_length() if recording != null else 0.0," error=",error)
		failed = failed or error != OK
	await super.report()
