extends HFlowContainer

const Palette = preload("res://ui/shanhai_skin.gd")
const KEYS := "(?<![A-Za-z0-9])(?:WASD|Shift|Space|Enter|Esc|Tab|F[0-9]+|[A-Z]|左键|右键|空格|方向键)(?![A-Za-z0-9])"

var font_size := 14
var tint := Palette.MUTED
var previous := ""
var text: String:
	get: return previous
var pattern := RegEx.create_from_string(KEYS)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("h_separation",4)
	add_theme_constant_override("v_separation",3)

static func keycap(parent: Container, size: int) -> Label:
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.add_theme_stylebox_override("panel",Palette.plate(Color("#d9ae6c"),Color(Palette.GOLD,0.74),5,5,0))
	parent.add_child(cap)
	var key := Label.new()
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.add_theme_font_size_override("font_size",size)
	key.add_theme_color_override("font_color",Palette.INK)
	key.add_theme_constant_override("outline_size",0)
	cap.add_child(key)
	return key

func set_hint(message: String, color := Palette.MUTED) -> void:
	if message == previous and color == tint:
		return
	previous = message
	tint = color
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var group := make_group()
	var cursor := 0
	for token in pattern.search_all(message):
		var words := message.substr(cursor,token.get_start()-cursor).strip_edges()
		if not words.is_empty():
			add_words(group,words)
		if not words.is_empty() and words != "/" and words != "或":
			group = make_group()
		keycap(group,font_size).text = "空格" if token.get_string() == "Space" else token.get_string()
		cursor = token.get_end()
	var tail := message.substr(cursor).strip_edges()
	if not tail.is_empty():
		add_words(group,tail)
	if group.get_child_count() == 0:
		remove_child(group)
		group.queue_free()
	visible = not message.is_empty()

func make_group() -> HBoxContainer:
	var group := HBoxContainer.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_theme_constant_override("separation",4)
	add_child(group)
	return group

func add_words(group: HBoxContainer, words: String) -> void:
	var caption := Label.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size",font_size)
	caption.add_theme_color_override("font_color",tint)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Bound long prose while keeping each key and its operation together.
	if caption.get_theme_font("font").get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > 175:
		caption.custom_minimum_size.x = 175
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.text = words
	group.add_child(caption)
