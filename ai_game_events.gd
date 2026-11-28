extends RefCounted

const KEYS := {
	"w":KEY_W,"a":KEY_A,"s":KEY_S,"d":KEY_D,"e":KEY_E,"j":KEY_J,"f":KEY_F,"q":KEY_Q,
	"r":KEY_R,"t":KEY_T,"left":KEY_LEFT,"right":KEY_RIGHT,"up":KEY_UP,"down":KEY_DOWN,
	"space":KEY_SPACE,"shift":KEY_SHIFT,"enter":KEY_ENTER,"escape":KEY_ESCAPE,"f5":KEY_F5,
}

var directory: String
var run_id: String
var sequence := 0
var next_poll := 0
var held := {}
var taps := {}
var expire_held := 0
var mouse_up_at := 0
var mouse_at := Vector2.ZERO

func _init(path: String, id: String) -> void:
	directory = path
	run_id = id

func step(viewport: Viewport) -> void:
	var now := Time.get_ticks_msec()
	if now < next_poll:
		return
	next_poll = now+25
	for name in taps.keys():
		if now >= taps[name]:
			key_event(name,false)
			taps.erase(name)
	if not held.is_empty() and now >= expire_held:
		for name in held:
			key_event(name,false)
		held.clear()
	if mouse_up_at > 0 and now >= mouse_up_at:
		mouse_event(mouse_at,false)
		mouse_up_at = 0
	var path := directory.path_join("ai_command.json")
	if not FileAccess.file_exists(path):
		return
	var request = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not request is Dictionary or request.get("run","") != run_id or int(request.get("seq",0)) != sequence+1:
		return
	sequence += 1
	var status := apply(request,viewport,now)
	var ack := JSON.stringify({"run":run_id,"seq":sequence,"status":status})
	# Each acknowledgement is published once. In particular, never rename over
	# an older ack that the Windows driver might still have open for reading.
	write_atomic("ai_ack_%d.json" % sequence,ack.to_utf8_buffer())

func apply(request: Dictionary, viewport: Viewport, now: int) -> String:
	match request.get("op",""):
		"keys":
			var desired = request.get("keys",[])
			if not desired is Array or desired.size() > 5:
				return "invalid_keys"
			for name in desired:
				if not name is String or not KEYS.has(name):
					return "invalid_key"
			for name in held.keys():
				if not name in desired:
					key_event(name,false)
					held.erase(name)
			for name in desired:
				if not held.has(name):
					taps.erase(name)
					held[name] = true
					key_event(name,true)
			expire_held = now+8500
		"tap":
			var name = request.get("key","")
			if not name is String or not KEYS.has(name):
				return "invalid_key"
			if not held.has(name) and not taps.has(name):
				key_event(name,true)
				taps[name] = now+65
		"click":
			var x = request.get("x",-1)
			var y = request.get("y",-1)
			if not (x is float or x is int) or not (y is float or y is int) or not is_finite(x) or not is_finite(y) or x < 0.02 or x > 0.98 or y < 0.02 or y > 0.98 or mouse_up_at > 0:
				return "invalid_click"
			mouse_at = Vector2(x,y)*viewport.get_visible_rect().size
			var motion := InputEventMouseMotion.new()
			motion.position = mouse_at
			motion.global_position = mouse_at
			viewport.push_input(motion,true)
			mouse_event(mouse_at,true,viewport)
			mouse_up_at = now+65
			mouse_viewport = viewport
		"frame":
			var image := viewport.get_texture().get_image()
			if image == null or image.is_empty():
				return "no_render_frame"
			if image.get_width() > 960:
				image.resize(960,roundi(image.get_height()*960.0/image.get_width()),Image.INTERPOLATE_BILINEAR)
			if not write_atomic("ai_frame.jpg",image.save_jpg_to_buffer(0.76)):
				return "frame_write_failed"
		"close":
			close_client.call_deferred(viewport)
		_:
			return "invalid_operation"
	return "ok"

func close_client(viewport: Viewport) -> void:
	viewport.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	viewport.get_tree().quit()

var mouse_viewport: Viewport

func mouse_event(point: Vector2, pressed: bool, viewport: Viewport = null) -> void:
	var target := viewport if viewport != null else mouse_viewport
	if not is_instance_valid(target):
		return
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.position = point
	event.global_position = point
	event.pressed = pressed
	target.push_input(event,true)

func key_event(name: String, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEYS[name]
	event.physical_keycode = KEYS[name]
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func write_atomic(name: String, payload: PackedByteArray) -> bool:
	var path := directory.path_join(name)
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(payload)
	file.close()
	return DirAccess.rename_absolute(path+".tmp",path) == OK
