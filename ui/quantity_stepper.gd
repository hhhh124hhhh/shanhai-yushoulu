extends HBoxContainer

signal value_changed(amount: int)

const MINIMUM := 1
const MAXIMUM := 5

var value := MINIMUM:
	set(amount):
		var next := clampi(amount,MINIMUM,MAXIMUM)
		var changed := next != value
		value = next
		if is_node_ready():
			refresh()
		if changed:
			value_changed.emit(value)

var decrease: Button
var increase: Button
var entry: LineEdit

func _ready() -> void:
	name = "QuantityStepper"
	size_flags_horizontal = Control.SIZE_SHRINK_END
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_theme_constant_override("separation",5)
	decrease = step_button("−","减少制作数量",-1)
	entry = LineEdit.new()
	entry.custom_minimum_size = Vector2(53,36)
	entry.add_theme_constant_override("minimum_character_width",2)
	entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
	entry.max_length = 3
	entry.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	entry.tooltip_text = "制作数量（1–5）"
	entry.text_submitted.connect(func(_text: String) -> void: commit())
	entry.focus_exited.connect(commit)
	add_child(entry)
	increase = step_button("+","增加制作数量",1)
	refresh()

func step_button(symbol: String, description: String, delta: int) -> Button:
	var button := Button.new()
	button.text = symbol
	button.tooltip_text = description
	button.custom_minimum_size = Vector2(36,36)
	button.add_theme_stylebox_override("normal",preload("res://ui/shanhai_skin.gd").plate(Color("#203b38"),Color("#77664b"),8,4,5))
	button.pressed.connect(func() -> void: value += delta)
	add_child(button)
	return button

func commit() -> void:
	var entered := entry.text.strip_edges()
	if entered.is_valid_int():
		value = entered.to_int()
	else:
		refresh()

func refresh() -> void:
	entry.text = str(value)
	decrease.disabled = value <= MINIMUM
	increase.disabled = value >= MAXIMUM
