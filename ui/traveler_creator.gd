extends BoxContainer

const Traveler = preload("res://traveler.gd")
const Appearance = preload("res://traveler_appearance.gd")
const Life = preload("res://world_life.gd")
const Palette = preload("res://ui/shanhai_skin.gd")
const F = preload("res://forms.gd")
const TABS := ["脸部","发式","体型","衣装"]
const PRESETS := [
	{"face":0,"skin":0,"eyes":0,"hair":0,"body":0,"coat":0,"hair_color":0,"iris":0},
	{"face":1,"skin":1,"eyes":3,"hair":2,"body":1,"coat":2,"hair_color":2,"iris":2},
	{"face":2,"skin":2,"eyes":2,"hair":1,"body":2,"coat":1,"hair_color":1,"iris":3},
]

var profile: Dictionary
var actor: Traveler
var camera: Camera3D
var frame: SubViewportContainer
var editor: VBoxContainer
var palette: VBoxContainer
var name_field: LineEdit
var tabs: Array[Button] = []
var view_buttons: Array[Button] = []
var choices := {}
var active_tab := 0
var closeup := true
var yaw := -0.18
var pitch := 0.0
var zoom := 1.0
var dragging := false
var preview_time := 0.0
var mounted := false

func build(data: Dictionary, narrow: bool) -> void:
	profile = data
	vertical = narrow
	add_theme_constant_override("separation",17)
	var stage := VBoxContainer.new()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(stage)
	var frame_border := PanelContainer.new()
	frame_border.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame_border.add_theme_stylebox_override("panel",Palette.plate(Color("#142a2a"),Color(Palette.GOLD,.45),4,1,1))
	stage.add_child(frame_border)
	frame = SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(300 if narrow else 430,328 if narrow else 455)
	frame.stretch = true
	var backlight := TextureRect.new()
	backlight.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backlight.stretch_mode = TextureRect.STRETCH_SCALE
	backlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color("#42655a"),Color("#142c2d")])
	var halo := GradientTexture2D.new()
	halo.gradient = ramp
	halo.width = 640
	halo.height = 400
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(.49,.44)
	halo.fill_to = Vector2(.99,.89)
	backlight.texture = halo
	frame_border.add_child(backlight)
	frame.mouse_default_cursor_shape = Control.CURSOR_DRAG
	frame.gui_input.connect(orbit_input)
	frame.mouse_exited.connect(func() -> void: dragging = false)
	frame_border.add_child(frame)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.transparent_bg = true
	frame.add_child(viewport)
	light_studio(viewport,false)
	var plinth := Node3D.new()
	viewport.add_child(plinth)
	F.beam(plinth,Vector3(0,-.16,0),Vector3(0,-.041,0),1.08,1.03,Color("#253d38"),64)
	F.beam(plinth,Vector3(0,-.043,0),Vector3(0,-.031,0),1.027,1.024,Color("#a48351"),64)
	F.beam(plinth,Vector3(0,-.035,0),Vector3(0,-.014,0),1.005,1.005,Color("#37544a"),64)
	F.oval(plinth,Vector3(0,-.012,0),Vector3(.57,.004,.40),Color("#2b443e"))
	actor = Traveler.new()
	viewport.add_child(actor)
	actor.build()
	actor.customize(profile,false,false,false)
	camera = Camera3D.new()
	viewport.add_child(camera)
	camera.current = true
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var commands := HBoxContainer.new()
	stage.add_child(commands)
	view_buttons.append(control(commands,"面部",set_view.bind(true)))
	view_buttons.append(control(commands,"全身",set_view.bind(false)))
	for b in view_buttons:
		b.toggle_mode = true
	control(commands,"正面",reset_camera)
	var help := caption(commands,"拖动旋转 · 滚轮缩放",13,Palette.MUTED)
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 352
	panel.add_theme_stylebox_override("panel",Palette.plate(Color("#19615a").darkened(.59),Color(Palette.GOLD,.33),9,13,12))
	add_child(panel)
	editor = VBoxContainer.new()
	editor.add_theme_constant_override("separation",10)
	panel.add_child(editor)
	caption(editor,"旅人姓名",14,Palette.GOLD)
	name_field = LineEdit.new()
	name_field.max_length = 12
	name_field.placeholder_text = "旅人"
	name_field.text = profile.name
	name_field.custom_minimum_size.y = 35
	editor.add_child(name_field)
	var presets := HBoxContainer.new()
	editor.add_child(presets)
	for index in PRESETS.size():
		control(presets,["行脚","望月","逐火"][index],apply_preset.bind(index)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tab_row := HBoxContainer.new()
	editor.add_child(tab_row)
	for index in TABS.size():
		var item := control(tab_row,TABS[index],select_tab.bind(index))
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.toggle_mode = true
		tabs.append(item)
	select_tab(0)
	set_view(false)
	mounted = true
	update_camera(1.0)

func light_studio(viewport: SubViewport, thumbnail: bool) -> void:
	var world_environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#253e3b") if thumbnail else Color("#243f3a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d9e9e5")
	env.ambient_light_energy = .66
	world_environment.environment = env
	viewport.add_child(world_environment)
	studio_light(viewport,Vector3(-30,-28,0),Color("#ffe1b9"),.94)
	studio_light(viewport,Vector3(-22,52,0),Color("#addde5"),.58)
	studio_light(viewport,Vector3(-33,165,0),Color("#ffe1a0"),.82)

func studio_light(parent: Node, angles: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = color
	light.light_energy = energy
	parent.add_child(light)

func select_tab(index: int) -> void:
	active_tab = index
	set_view(index < 2)
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(i==index)
	build_palette()
	tabs[index].grab_focus()

func build_palette() -> void:
	if is_instance_valid(palette):
		editor.remove_child(palette)
		palette.queue_free()
	choices.clear()
	palette = VBoxContainer.new()
	palette.add_theme_constant_override("separation",7)
	palette.size_flags_vertical = Control.SIZE_EXPAND_FILL
	editor.add_child(palette)
	match active_tab:
		0:
			tiles("脸型","face")
			option_row("眉眼","eyes")
			swatches("肤色","skin",Appearance.SKIN)
			swatches("瞳色","iris",Appearance.IRIS)
		1:
			tiles("发式","hair")
			swatches("发色","hair_color",Appearance.HAIR)
		2:
			option_row("体型","body")
			slider("身高","stature")
			slider("肩身宽度","breadth")
		3:
			tiles("衣装","coat")

func tiles(title: String, key: String) -> void:
	caption(palette,title,15,Palette.GOLD)
	var row := HBoxContainer.new()
	palette.add_child(row)
	for index in Life.OPTIONS[key].size():
		var tile := option(row,key,index)
		tile.custom_minimum_size = Vector2(69,135 if key=="coat" else 99)
		var title_text := tile.text
		tile.text = ""
		var viewport := SubViewport.new()
		viewport.size = Vector2i(100,96 if key=="coat" else 80)
		viewport.own_world_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		tile.add_child(viewport)
		light_studio(viewport,true)
		var model := Traveler.new()
		viewport.add_child(model)
		model.build()
		var sample := profile.duplicate()
		sample[key] = index
		if key == "face":
			sample.hair = 2
		model.customize(sample,false,false,false)
		model.pose_preview(0.0)
		var lens := Camera3D.new()
		viewport.add_child(lens)
		lens.projection = Camera3D.PROJECTION_ORTHOGONAL
		lens.size = 2.18 if key=="coat" else .57
		var target := Vector3(0,(.91 if key=="coat" else (model.PlayerModel.FACE_Y if model.avatar != null else 1.68))*model.upper.scale.y,0)
		lens.position = target+Vector3(-.63,.14,-2.68)
		lens.look_at(target)
		lens.current = true
		var image := TextureRect.new()
		image.texture = viewport.get_texture()
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(image)
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		image.offset_left = 5
		image.offset_right = -5
		image.offset_top = 5
		image.offset_bottom = -25
		var nameplate := caption(tile,title_text,13,Palette.PAPER)
		nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nameplate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nameplate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nameplate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		nameplate.offset_top = -24
		nameplate.offset_bottom = -3

func option_row(title: String, key: String) -> void:
	caption(palette,title,15,Palette.GOLD)
	var row := HBoxContainer.new()
	palette.add_child(row)
	for index in Life.OPTIONS[key].size():
		option(row,key,index)

func swatches(title: String, key: String, colors: Array) -> void:
	caption(palette,title,15,Palette.GOLD)
	var row := HBoxContainer.new()
	palette.add_child(row)
	for index in colors.size():
		var chip := option(row,key,index)
		chip.text = " "
		chip.custom_minimum_size = Vector2(41,29)
		chip.add_theme_stylebox_override("normal",Palette.plate(colors[index],Color(Palette.PAPER,.22),6))
		chip.add_theme_stylebox_override("hover",Palette.plate(colors[index],Palette.PAPER,6))
		var selected := Palette.plate(colors[index],Palette.GOLD,6)
		selected.set_border_width_all(3)
		chip.add_theme_stylebox_override("pressed",selected)
		chip.add_theme_stylebox_override("hover_pressed",selected)

func option(parent: Container, key: String, index: int) -> Button:
	var label: String = Life.OPTIONS[key][index]
	var item := control(parent,label,choose.bind(index,key))
	item.tooltip_text = label
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.toggle_mode = true
	item.set_pressed_no_signal(index==profile[key])
	if not choices.has(key):
		choices[key] = []
	choices[key].append(item)
	return item

func slider(title: String, key: String) -> void:
	var row := HBoxContainer.new()
	palette.add_child(row)
	var label := caption(row,title,15,Palette.GOLD)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value := caption(row,"%+.0f" % (profile[key]*100),13,Palette.MUTED)
	var scale_slider := HSlider.new()
	scale_slider.min_value = -1.0
	scale_slider.max_value = 1.0
	scale_slider.step = .02
	scale_slider.value = profile[key]
	scale_slider.custom_minimum_size.y = 24
	scale_slider.value_changed.connect(func(amount: float) -> void:
		value.text = "%+.0f" % (amount*100)
		profile[key] = amount
		refresh())
	palette.add_child(scale_slider)

func choose(index: int, key: String) -> void:
	profile[key] = index
	if choices.has(key):
		for i in choices[key].size():
			choices[key][i].set_pressed_no_signal(i==index)
	refresh()

func apply_preset(index: int) -> void:
	profile.merge(PRESETS[index],true)
	profile.stature = 0.0
	profile.breadth = 0.0
	refresh()
	build_palette()

func refresh() -> void:
	actor.customize(profile,false,false,false)

func set_view(detail: bool) -> void:
	closeup = detail
	if detail and absf(yaw) > PI*.45:
		yaw = 0.0
	zoom = 1.0
	pitch = 0.0
	for i in view_buttons.size():
		view_buttons[i].set_pressed_no_signal(i==int(not detail))

func reset_camera() -> void:
	yaw = 0.0
	pitch = 0.0
	zoom = 1.0

func orbit_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT:
				dragging = event.pressed
				accept_event()
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					zoom = clampf(zoom*(.89 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.12),.72,1.34)
				accept_event()
	elif event is InputEventMouseMotion and dragging:
		yaw = wrapf(yaw-event.relative.x*.011,-PI,PI)
		pitch = clampf(pitch+event.relative.y*.008,-.41,.46)
		accept_event()

func _process(delta: float) -> void:
	if not mounted or not is_visible_in_tree():
		return
	preview_time += delta
	actor.pose_preview(preview_time)
	update_camera(1.0-exp(-delta*13.0))

func update_camera(weight: float) -> void:
	var target := Vector3(0,((actor.PlayerModel.FACE_Y if actor.avatar != null else 1.69) if closeup else .91)*actor.upper.scale.y,0)
	var direction := Vector3(sin(yaw)*cos(pitch),sin(pitch)+(.025 if closeup else .12),-cos(yaw)*cos(pitch))
	camera.position = camera.position.lerp(target+direction*3.0,weight)
	camera.look_at(camera.position-direction*3.0)
	camera.size = lerpf(camera.size,(.82 if closeup else 2.29*actor.upper.scale.y)*zoom,weight)

func control(parent: Container, title: String, action: Callable) -> Button:
	var item := Button.new()
	item.text = title
	item.add_theme_font_size_override("font_size",14)
	item.pressed.connect(action)
	parent.add_child(item)
	return item

func caption(parent: Control, title: String, font_size: int, color: Color) -> Label:
	var item := Label.new()
	item.text = title
	item.add_theme_font_size_override("font_size",font_size)
	item.add_theme_color_override("font_color",color)
	parent.add_child(item)
	return item
