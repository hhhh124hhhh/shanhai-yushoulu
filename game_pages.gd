extends CanvasLayer

signal action_requested(action: StringName)
signal volume_changed(value: float)
signal fullscreen_changed(enabled: bool)

const PAPER := Color("#f4e9d1")
const BRASS := Color("#ebba76")
const SUBTLE := Color("#b8c9c2")
const INK := Color("#142527")
const MINT := Color("#bfe6cb")
const GUIDE := [
	["行走与环视","WASD 移动，Shift 疾行。方向键或右键转镜头。"],
	["杖击与闪避","J 或左键杖击，Space 闪避。看清起手与落点。"],
	["结契与骑乘","E 使用契印或驿火，R 从异兽侧面上下鞍。"],
	["伙伴与手札","F 伙伴技，Q 换伙伴，T 喂灵果。Esc / Tab 打开手札，F5 存档。"],
]

var view: Control
var shade: TextureRect
var anchor: MarginContainer
var sound_font: SystemFont
var title_font: SystemFont
var panel: PanelContainer
var feedback_label: Label
var buttons: Array[Button] = []
var actions: Dictionary = {}
var portrait := false
var current: StringName
var anim: Tween

func build(is_portrait: bool) -> void:
	layer = 10
	portrait = is_portrait
	sound_font = SystemFont.new()
	sound_font.font_names = PackedStringArray(["Microsoft YaHei UI","Noto Sans CJK SC","Microsoft YaHei"])
	title_font = SystemFont.new()
	title_font.font_names = PackedStringArray(["KaiTi","STKaiti","Microsoft YaHei UI"])
	title_font.font_weight = 700
	view = Control.new()
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade = TextureRect.new()
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.hide()

func display(page: StringName, data: Dictionary = {}) -> void:
	current = page
	actions.clear()
	buttons.clear()
	if is_instance_valid(anchor):
		view.remove_child(anchor)
		anchor.queue_free()
	var cover := page == &"title"
	set_shade(cover)
	anchor = MarginContainer.new()
	view.add_child(anchor)
	anchor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset := 30 if portrait else 66
	for side in ["left","right"]:
		anchor.add_theme_constant_override("margin_"+side,inset)
	for side in ["top","bottom"]:
		anchor.add_theme_constant_override("margin_"+side,30 if portrait else 36)
	var placement := HBoxContainer.new()
	placement.alignment = BoxContainer.ALIGNMENT_BEGIN if cover and not portrait else BoxContainer.ALIGNMENT_CENTER
	anchor.add_child(placement)
	panel = PanelContainer.new()
	panel.custom_minimum_size.x = 416 if portrait else 460
	panel.size_flags_vertical = Control.SIZE_SHRINK_END if cover and portrait else Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel",card(Color(INK,0.0) if cover else Color(INK,0.97),Color(BRASS,0) if cover else Color(BRASS,0.40),0 if cover else 22))
	placement.add_child(panel)
	var body := VBoxContainer.new()
	var practice := bool(data.get("practice",false))
	body.add_theme_constant_override("separation",12 if cover else 9)
	panel.add_child(body)
	match page:
		&"title":
			text(body,"青丘雾谷",18,BRASS)
			text(body,"山海驭兽录",61 if portrait else 78,PAPER,true)
			text(body,"与异兽结契，走进雾谷。",19,SUBTLE)
			divider(body)
			var saved := bool(data.get("saved",false))
			if saved:
				button(body,"继续旅程", &"continue",true)
			button(body,"开始新旅程",&"new",not saved)
			button(body,"试战裂碑狰",&"practice")
			button(body,"操作指南",&"guide")
			button(body,"设置",&"settings")
			button(body,"退出游戏",&"quit")
		&"pause":
			header(body,"旅人手札",String(data.get("region","青丘雾谷")))
			text(body,String(data.get("progress","")),17,SUBTLE)
			button(body,"继续旅程",&"resume",true)
			if practice:
				button(body,"重试守兽战",&"practice")
			else:
				button(body,"保存进度",&"save")
				button(body,"重开游戏",&"new")
			button(body,"异兽图鉴",&"journal")
			button(body,"操作指南",&"guide")
			button(body,"设置",&"settings")
			button(body,"返回标题",&"title")
			button(body,"退出游戏" if practice else "存档并退出",&"quit")
		&"failure":
			header(body,"旅人力竭","归墟试战" if practice else "最近驿火 · "+String(data.get("checkpoint","驿火渡")))
			if practice:
				button(body,"重试守兽战",&"practice",true)
			else:
				button(body,"从驿火重试",&"retry",true)
				button(body,"重开游戏",&"new")
			button(body,"返回标题",&"title")
		&"complete":
			header(body,"守兽已伏" if practice else ("建木行记完成" if data.get("finale",false) else "雾谷之旅完成"),"建木灯明" if data.get("finale",false) else "归墟灯明")
			if practice:
				button(body,"重试守兽战",&"practice",true)
			else:
				text(body,String(data.get("progress","")),17,SUBTLE)
				button(body,"继续探索",&"resume",true)
				button(body,"重开游戏",&"new")
			button(body,"返回标题",&"title")
		&"confirm":
			header(body,"重开游戏","新旅程将替换当前存档，角色与异兽进度将从头开始。")
			button(body,"取消，返回",&"back",true)
			button(body,"确认开始新旅程",&"restart")
		&"guide":
			header(body,"操作指南","键盘与鼠标")
			for item in GUIDE:
				text(body,item[0],17,BRASS)
				text(body,item[1],17,PAPER)
			button(body,"返回",&"back",true)
		&"journal":
			header(body,"异兽图鉴",String(data.get("progress","")))
			for entry in data.get("discovered",[]):
				text(body,String(entry),18,PAPER)
			var traces: Array = data.get("traces",[])
			if not traces.is_empty():
				text(body,"兽迹 %d / 12" % traces.size(),16,BRASS)
				text(body," · ".join(traces),16,SUBTLE)
			button(body,"返回",&"back",true)
		&"settings":
			header(body,"设置","音量与显示")
			text(body,"主音量",18,PAPER)
			var volume := HSlider.new()
			volume.max_value = 100.0
			volume.step = 1.0
			volume.value = float(data.get("volume",100.0))
			volume.custom_minimum_size.y = 28
			volume.add_theme_stylebox_override("slider",card(Color("#213638"),Color("#587573"),8))
			volume.add_theme_stylebox_override("grabber_area",card(Color("#a77848"),Color("#a77848"),8))
			volume.value_changed.connect(func(value: float) -> void: volume_changed.emit(value))
			body.add_child(volume)
			var fullscreen := CheckButton.new()
			fullscreen.text = "全屏显示"
			fullscreen.button_pressed = bool(data.get("fullscreen",false))
			fullscreen.add_theme_font_override("font",sound_font)
			fullscreen.add_theme_font_size_override("font_size",18)
			fullscreen.toggled.connect(func(enabled: bool) -> void: fullscreen_changed.emit(enabled))
			body.add_child(fullscreen)
			button(body,"返回",&"back",true)
	feedback_label = text(body,"",14,BRASS)
	view.show()
	if anim != null and anim.is_running():
		anim.kill()
	panel.modulate.a = 0.0
	anim = create_tween()
	anim.tween_property(panel,"modulate:a",1.0,0.17)
	if not buttons.is_empty():
		buttons[0].grab_focus()

func dismiss() -> void:
	current = &""
	view.hide()

func feedback(message: String) -> void:
	if is_instance_valid(feedback_label):
		feedback_label.text = message

func set_shade(cover: bool) -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0,0.57,1.0])
	if not cover:
		gradient.colors = PackedColorArray([Color(INK,0.66),Color(INK,0.55),Color(INK,0.66)])
	elif portrait:
		gradient.colors = PackedColorArray([Color(INK,0.07),Color(INK,0.30),Color(INK,0.99)])
	else:
		gradient.colors = PackedColorArray([Color(INK,0.97),Color(INK,0.56),Color(INK,0.03)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2.DOWN if portrait else Vector2.RIGHT
	shade.texture = texture

func header(body: VBoxContainer, title: String, subtitle: String) -> void:
	text(body,title,46,PAPER,true)
	text(body,subtitle,18,SUBTLE)
	divider(body)

func divider(body: VBoxContainer) -> void:
	var line := ColorRect.new()
	line.color = Color(BRASS,0.66)
	line.custom_minimum_size = Vector2(54,2)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(line)

func text(body: VBoxContainer, value: String, font_size: int, color: Color, heading := false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font",title_font if heading else sound_font)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(label)
	return label

func button(body: VBoxContainer, value: String, key: StringName, primary := false) -> void:
	var control := Button.new()
	control.text = value
	control.alignment = HORIZONTAL_ALIGNMENT_LEFT
	control.custom_minimum_size.y = 48 if portrait else 42
	control.add_theme_font_override("font",sound_font)
	control.add_theme_font_size_override("font_size",19)
	control.add_theme_color_override("font_color",INK if primary else PAPER)
	control.add_theme_color_override("font_hover_color",INK if primary else BRASS)
	control.add_theme_color_override("font_focus_color",INK if primary else PAPER)
	control.add_theme_color_override("font_pressed_color",INK if primary else PAPER)
	control.add_theme_stylebox_override("normal",card(BRASS if primary else Color("#243936"),Color(BRASS,0.40),13))
	control.add_theme_stylebox_override("hover",card(Color("#f5cd94") if primary else Color("#314d46"),BRASS,13))
	control.add_theme_stylebox_override("pressed",card(Color("#cf9b63") if primary else Color("#172c29"),BRASS,13))
	control.add_theme_stylebox_override("focus",card(Color.TRANSPARENT,MINT,13))
	control.pressed.connect(func() -> void: action_requested.emit(key))
	body.add_child(control)
	buttons.append(control)
	actions[key] = control

func card(fill: Color, edge: Color, padding: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	box.content_margin_left = padding+3
	box.content_margin_right = padding+3
	box.content_margin_top = padding*0.73
	box.content_margin_bottom = padding*0.73
	return box
