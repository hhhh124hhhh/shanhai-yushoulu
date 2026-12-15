extends Button

# Keep the hit rectangle and keyboard neighbours fixed. Move only the plate,
# lettering and rune, so the pointer cannot oscillate at the leading edge.
const TRAVEL := 8.0
var skins: Array[StyleBoxFlat] = []
var motion: Tween
var glow := 0.0

func _ready() -> void:
	for state in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
		var box := get_theme_stylebox(state).duplicate() as StyleBoxFlat
		skins.append(box)
		add_theme_stylebox_override(state,box)
	add_theme_constant_override("h_separation",10)
	_move(0.0)
	mouse_entered.connect(grab_focus)
	focus_entered.connect(_select.bind(true))
	focus_exited.connect(_select.bind(false))

func _select(active: bool) -> void:
	if motion:
		motion.kill()
	motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_method(_move,glow,1.0 if active else 0.0,0.17)

func _move(amount: float) -> void:
	glow = amount
	var shift := amount*TRAVEL
	for box in skins:
		box.expand_margin_left = -shift
		box.expand_margin_right = shift-TRAVEL
		box.content_margin_left = 42.0+shift
		box.content_margin_right = 14.0+TRAVEL-shift
	queue_redraw()

func _draw() -> void:
	if glow <= 0.0:
		return
	var center := Vector2(21.0+glow*TRAVEL,size.y*0.5)
	var gold := Color("#ffe4a0",glow)
	draw_circle(center,13.0,Color("#fed575",glow*0.10),true,-1.0,true)
	var shape := PackedVector2Array([center+Vector2.UP*10,center+Vector2.RIGHT*7,center+Vector2.DOWN*10,center+Vector2.LEFT*7,center+Vector2.UP*10])
	draw_polyline(shape,gold,1.25,true)
	for i in 4:
		shape[i] = center.lerp(shape[i],0.48)
	shape.resize(4)
	draw_colored_polygon(shape,gold)
