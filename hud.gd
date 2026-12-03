extends CanvasLayer

const Palette = preload("res://ui/shanhai_skin.gd")
const Ornament = preload("res://ui/shanhai_ornament.gd")
const INK := Palette.INK
const CREAM := Palette.PAPER
const GOLD := Palette.GOLD
const MINT := Palette.JADE
const ALERT := Palette.ALERT

enum Backdrop { LEFT, RIGHT, CENTER, PILL }

var route_panel: PanelContainer
var resources_strip: HBoxContainer
var fruit_count: Label
var lesson_caption: HBoxContainer
var lesson_caption_text: Label
var goal_display: Label
var route_icon: TextureRect
var landmark: Control
var landmark_time := 0.0
var partner_mark: TextureRect
var condition_icons: Array[Label] = []
var weather_mark: TextureRect
var survival_detail: Label
var season_detail := &""
var world_prompt: PanelContainer
var prompt_key: Label
var prompt_caption: Label

var view: Control
var objective: Label
var waypoint: Label
var lesson_controls: Label
var lesson_key: Label
var lesson_progress: ProgressBar
var area: Label
var resources: Label
var survival: Label
var field_reticle: Label
var target: Label
var tip: Label
var party: Label
var toast: Label
var toast_panel: PanelContainer
var status: Label
var camera_help: Label
var health: ProgressBar
var target_hp: ProgressBar
var portrait := false
var state := &"travel"
var promo := false
var reveal_time := 0.0
var danger_time := 0.0
var location_time := 0.0
var previous_area := ""
var previous_objective := ""
var lesson_active := false
var target_tint := MINT

func style(color: Color, border: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	return box

func label(parent: Control, size: int, color := CREAM) -> Label:
	var node := Label.new()
	# Portrait output is shown on phones at about a third of the desktop scale,
	# so every HUD line gets 20% more size there.
	var scaled := int(round(size*(1.2 if portrait else 1.0)))
	node.add_theme_font_size_override("font_size",scaled)
	node.add_theme_color_override("font_color",color)
	node.add_theme_color_override("font_outline_color",Color("#182a29"))
	node.add_theme_constant_override("outline_size",4)
	node.add_theme_color_override("font_shadow_color",Color(INK,0.70))
	node.add_theme_constant_override("shadow_offset_y",2)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node

func block(rect: Vector4, offset: Vector4, alignment := Backdrop.LEFT) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",Palette.panel(0.76 if alignment == Backdrop.CENTER else 0.84,19 if alignment == Backdrop.PILL else 13))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(panel)
	panel.anchor_left = rect.x
	panel.anchor_top = rect.y
	panel.anchor_right = rect.z
	panel.anchor_bottom = rect.w
	panel.offset_left = offset.x
	panel.offset_top = offset.y
	panel.offset_right = offset.z
	panel.offset_bottom = offset.w
	var margin := MarginContainer.new()
	for edge in ["left","top","right","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,12 if edge in ["left","right"] else 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",3)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	return column

func bar(parent: Control, color: Color, width: int) -> ProgressBar:
	var node := ProgressBar.new()
	node.show_percentage = false
	node.custom_minimum_size = Vector2(width,6)
	node.add_theme_stylebox_override("background",style(Color(INK,0.62),Color("#678175",0.65),3))
	node.add_theme_stylebox_override("fill",style(color,color,3))
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node

func build(is_portrait: bool) -> void:
	portrait = is_portrait
	view = Control.new()
	view.theme = Palette.theme()
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var header := block(Vector4.ZERO,Vector4(25,76 if portrait else 29,25,76 if portrait else 29))
	route_panel = panel_of(header)
	ornament(route_panel)
	lesson_caption = row(header)
	lesson_caption.add_child(Palette.emblem(&"book",21))
	lesson_caption_text = label(lesson_caption,14,GOLD)
	lesson_caption.hide()
	goal_display = label(header,19)
	goal_display.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_display.custom_minimum_size.x = 230 if portrait else 212
	objective = label(view,19)
	objective.hide()
	var controls := row(header)
	lesson_key = make_key(controls)
	lesson_key.get_parent().size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lesson_controls = label(controls,13,Palette.MUTED)
	lesson_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lesson_controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lesson_controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lesson_controls.hide()
	var direction := row(header)
	route_icon = Palette.emblem(&"pin",15)
	direction.add_child(route_icon)
	waypoint = label(direction,14,GOLD)
	lesson_progress = bar(header,GOLD,3)
	lesson_progress.custom_minimum_size.y = 3
	lesson_progress.hide()
	make_landmark()
	resources_strip = HBoxContainer.new()
	resources_strip.alignment = BoxContainer.ALIGNMENT_END
	resources_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resources_strip.add_theme_constant_override("separation",8)
	view.add_child(resources_strip)
	resources_strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	resources_strip.offset_right = -24
	resources_strip.offset_left = -236
	resources_strip.offset_top = 184 if portrait else 29
	resources = capsule(&"seal","契印")
	fruit_count = capsule(&"fruit","灵果")
	var bottom := block(Vector4(0,1,0,1),Vector4(25,-24,235,-24),Backdrop.PILL)
	var crew := row(bottom)
	panel_of(bottom).grow_vertical = Control.GROW_DIRECTION_BEGIN
	crew.add_child(Palette.emblem(&"traveler",25))
	party = label(crew,15,GOLD)
	party.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party.custom_minimum_size.x = 168 if portrait else 149
	party.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	partner_mark = Palette.emblem(&"beast",22)
	crew.add_child(partner_mark)
	partner_mark.hide()
	health = bar(bottom,Color("#e49a79"),130)
	camera_help = label(bottom,12,Palette.MUTED)
	camera_help.text = "G 同行   V 指令   F5 存档"
	var center := block(Vector4(0.5,1,0.5,1),Vector4(-171,-156,171,-156),Backdrop.CENTER)
	target = label(center,19)
	target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_hp = bar(center,Color("#e7a766"),300)
	tip = label(center,15,MINT)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var notice := block(Vector4(0.5,0,0.5,0),Vector4(-196,228 if portrait else 108,196,228 if portrait else 108),Backdrop.CENTER)
	toast_panel = notice.get_parent().get_parent() as PanelContainer
	toast = label(notice,18)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Long notices used to wrap past the panel and print over the target card.
	toast.max_lines_visible = 2
	toast.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	toast_panel.hide()
	var status_stack := block(Vector4(1,1,1,1),Vector4(-264,-24,-25,-24),Backdrop.PILL)
	var status_panel := panel_of(status_stack)
	status_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	status_panel.hide()
	status = label(status_stack,13,MINT)
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	make_world_prompt()

func add_field_reticle() -> void:
	field_reticle = label(view,20,MINT)
	field_reticle.text = "+"
	field_reticle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	field_reticle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	field_reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	field_reticle.offset_left = -13.0
	field_reticle.offset_right = 13.0
	field_reticle.offset_top = -13.0
	field_reticle.offset_bottom = 13.0
	field_reticle.hide()

func row(parent: Control) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation",7)
	parent.add_child(line)
	return line

func ornament(parent: Control, is_landmark := false) -> void:
	var motif := Ornament.new()
	motif.landmark = is_landmark
	parent.add_child(motif)
	motif.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.resized.connect(motif.queue_redraw)

func capsule(id: StringName, title: String) -> Label:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel",Palette.plate(Color(INK,0.86),Color(GOLD,0.76),19,11,5))
	resources_strip.add_child(pill)
	var line := row(pill)
	line.add_child(Palette.emblem(id,21))
	label(line,13,Palette.MUTED).text = title
	var number := label(line,16)
	number.custom_minimum_size.x = 19
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return number

func make_landmark() -> void:
	landmark = Control.new()
	landmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(landmark)
	landmark.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	landmark.offset_left = -150
	landmark.offset_right = 150
	landmark.offset_top = 17
	landmark.offset_bottom = 65
	ornament(landmark,true)
	area = label(landmark,29,GOLD)
	area.add_theme_font_override("font",Palette.font(true))
	area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	area.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	area.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	landmark.hide()

func set_resources(tokens: int, fruits: int) -> void:
	resources.text = str(tokens)
	fruit_count.text = str(fruits)

func set_partner(kind: int) -> void:
	partner_mark.visible = kind >= 0
	if kind >= 0:
		partner_mark.texture = Palette.icon(&"deer" if kind == 1 else &"shell" if kind == 4 else &"beast")

func add_survival_readout() -> void:
	var readout := block(Vector4(1,1,1,1),Vector4(-266 if portrait else -309,-44,-24,-44),Backdrop.RIGHT)
	panel_of(readout).grow_vertical = Control.GROW_DIRECTION_BEGIN
	ornament(panel_of(readout))
	var metrics := row(readout)
	for id in [&"food",&"energy",&"wound"]:
		metrics.add_child(Palette.emblem(id,16))
		var value := label(metrics,14)
		value.custom_minimum_size.x = 28
		condition_icons.append(value)
	var climate := row(readout)
	weather_mark = Palette.emblem(&"sun",17)
	climate.add_child(weather_mark)
	survival = label(climate,13,Palette.MUTED)
	survival.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	survival.custom_minimum_size.x = 149
	survival.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	survival_detail = label(readout,12,Palette.MUTED)
	survival_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	survival_detail.hide()
	if portrait:
		target.get_parent().get_parent().get_parent().offset_top = -247

func set_condition(values: Array[int], climate: String, weather: int, dark: bool, details: String) -> void:
	if survival == null:
		return
	for i in condition_icons.size():
		var next := str(values[i])
		if condition_icons[i].text == next:
			continue
		condition_icons[i].text = next
		condition_icons[i].add_theme_color_override("font_color",ALERT if (i == 2 and values[i] > 0) or (i != 2 and values[i] < 35) else CREAM)
	survival.text = climate
	var emblem_id := &"rain" if weather >= 2 else &"fog" if weather == 1 else &"moon" if dark else &"sun"
	if season_detail != emblem_id:
		season_detail = emblem_id
		weather_mark.texture = Palette.icon(emblem_id)
	survival_detail.text = details

func make_key(parent: Container) -> Label:
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_theme_stylebox_override("panel",Palette.plate(Color("#d9ae6c"),Color(GOLD,0.74),5,5,0))
	parent.add_child(cap)
	var key := label(cap,14,INK)
	key.remove_theme_constant_override("outline_size")
	key.add_theme_constant_override("outline_size",0)
	key.remove_theme_color_override("font_shadow_color")
	return key

func make_world_prompt() -> void:
	world_prompt = PanelContainer.new()
	world_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_prompt.add_theme_stylebox_override("panel",Palette.plate(Color(INK,0.87),Color(GOLD,0.86),16,10,5))
	view.add_child(world_prompt)
	var line := row(world_prompt)
	prompt_key = make_key(line)
	prompt_caption = label(line,14)
	var pointer := Polygon2D.new()
	pointer.color = Color(GOLD,0.80)
	pointer.polygon = PackedVector2Array([Vector2(-4,0),Vector2(4,0),Vector2(0,6)])
	world_prompt.add_child(pointer)
	world_prompt.resized.connect(func() -> void: pointer.position = Vector2(world_prompt.size.x*0.5,world_prompt.size.y))
	world_prompt.hide()

func position_prompt(camera: Camera3D, at: Vector3, key: String, title: String) -> void:
	if not is_instance_valid(camera) or promo or state == &"bond" or camera.is_position_behind(at):
		world_prompt.hide()
		return
	var screen := camera.unproject_position(at)
	var bounds := get_viewport().get_visible_rect().grow(-15.0)
	if not bounds.has_point(screen):
		world_prompt.hide()
		return
	if prompt_key.text != key or prompt_caption.text != title:
		prompt_key.text = key
		prompt_caption.text = title
		world_prompt.reset_size()
	var point := screen-Vector2(world_prompt.size.x*0.5,world_prompt.size.y+8.0)
	world_prompt.position = Vector2(clampf(point.x,bounds.position.x,maxf(bounds.position.x,bounds.end.x-world_prompt.size.x)),maxf(point.y,bounds.position.y)).round()
	world_prompt.show()

func show_toast(message: String) -> void:
	toast.text = message
	# The bond card owns the top strip during its beat. Mount and discovery
	# toasts land right after a bond and used to print over the card title.
	toast_panel.visible = not message.is_empty() and state != &"bond"

func show_lesson(action: String, completed: int, total: int) -> void:
	lesson_active = total > 0
	lesson_key.get_parent().hide()
	lesson_controls.get_parent().visible = lesson_active
	lesson_controls.text = action
	lesson_controls.visible = lesson_active and not action.is_empty()
	lesson_progress.visible = lesson_active and completed > 0
	lesson_caption.visible = lesson_active
	if lesson_active:
		lesson_caption_text.text = "教学  %d/%d" % [mini(completed+1,total),total]
		lesson_progress.max_value = total
		lesson_progress.value = completed

func show_opening(action: String) -> void:
	lesson_active = not action.is_empty()
	lesson_caption.visible = lesson_active
	lesson_caption_text.text = "初入山海"
	var key := action.get_slice(" ",0)
	var has_key := key in ["WASD","C","I","J","Z","E","T","R"]
	lesson_key.get_parent().visible = has_key
	lesson_key.text = key if has_key else ""
	lesson_controls.text = action.substr(key.length()+1) if has_key else action
	lesson_controls.visible = lesson_active
	lesson_controls.get_parent().visible = lesson_active
	lesson_progress.hide()

func show_target(title: String, help: String, ratio: float, warning := false) -> void:
	target.text = title
	tip.text = help
	var tint := ALERT if warning else GOLD if help.begins_with("E ") else MINT
	if tint != target_tint:
		target_tint = tint
		tip.add_theme_color_override("font_color",tint)
	target_hp.visible = ratio >= 0.0
	target_hp.value = ratio*100
	target.get_parent().get_parent().get_parent().visible = not title.is_empty()

func reveal() -> void:
	reveal_time = 8.0

func set_state(next: StringName) -> void:
	state = next

func panel_of(node: Control) -> PanelContainer:
	var ancestor := node.get_parent()
	while ancestor != null and ancestor != view:
		if ancestor is PanelContainer:
			return ancestor
		ancestor = ancestor.get_parent()
	return null

func carries_prompt() -> bool:
	return status.text.contains("R  ") or status.text.contains("鞍中")

func update_context(delta: float, danger: bool, strained: bool, riding: bool, tracking: bool) -> void:
	reveal_time = maxf(0.0,reveal_time-delta)
	danger_time = 4.5 if danger else maxf(0.0,danger_time-delta)
	if area.text != previous_area:
		landmark_time = 4.4
	else:
		landmark_time = maxf(0.0,landmark_time-delta)
	if area.text != previous_area or objective.text != previous_objective:
		location_time = 4.0
		previous_area = area.text
		previous_objective = objective.text
	else:
		location_time = maxf(0.0,location_time-delta)
	var revealed := reveal_time > 0.0
	var fighting := danger_time > 0.0
	# Running toward the next wayfire is the answer to most bad fights, so the bearing
	# stays on screen while a guardian hunts instead of being the first thing taken away.
	var show_route := lesson_active or revealed or tracking or (not fighting and not riding and location_time > 0.0)
	var goal := objective.text
	if lesson_active and goal.begins_with("教学 ") and goal.contains(" · "):
		goal = goal.get_slice(" · ",1)
	if goal_display.text != goal:
		goal_display.text = goal
	goal_display.visible = not goal.is_empty()
	waypoint.visible = not waypoint.text.is_empty()
	waypoint.get_parent().visible = waypoint.visible
	route_icon.visible = waypoint.visible
	health.visible = revealed or fighting or riding or health.value < health.max_value*0.7
	party.visible = revealed or fighting or riding or state == &"camp"
	party.get_parent().visible = party.visible
	camera_help.visible = revealed
	panel_of(party).visible = health.visible or party.visible or camera_help.visible
	resources_strip.visible = revealed or state in [&"camp",&"bond"]
	route_panel.visible = show_route and state != &"bond" and (goal_display.visible or waypoint.visible or lesson_active)
	landmark.visible = (revealed or tracking or landmark_time > 0.0) and state != &"bond" and not area.text.is_empty()
	landmark.modulate.a = 1.0 if revealed or tracking else minf(smoothstep(0.0,0.88,landmark_time),smoothstep(0.0,0.40,4.4-landmark_time+maxf(delta,0.11)))
	panel_of(status).visible = state != &"bond" and (revealed or riding or carries_prompt()) and not status.text.is_empty()
	if survival != null:
		# Numbers about food, wound and weather are background, not a fighting interface,
		# and the bond beat already puts a name card on the same screen.
		panel_of(survival).visible = (revealed or fighting or strained or state == &"camp") \
			and state != &"combat" and state != &"bond"
		survival_detail.visible = revealed and not survival_detail.text.is_empty()
	if promo:
		route_panel.hide()
		landmark.hide()
		resources_strip.hide()
		world_prompt.hide()
		panel_of(party).hide()
		panel_of(toast).hide()
		panel_of(status).hide()
		if field_reticle != null:
			field_reticle.hide()
		if survival != null:
			panel_of(survival).hide()
	elif state == &"bond":
		# The bond card owns the top strip during its beat. The discovery toast,
		# the target card and the objective banner all used to print over it.
		for band in [toast,target,objective]:
			var panel := panel_of(band)
			if panel != null:
				panel.hide()
		route_panel.hide()
		landmark.hide()
		world_prompt.hide()
