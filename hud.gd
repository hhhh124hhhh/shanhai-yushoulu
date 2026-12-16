extends CanvasLayer

const Palette = preload("res://ui/shanhai_skin.gd")
const KeyHints = preload("res://ui/key_hints.gd")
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
var survival_detail: KeyHints
var season_detail := &""
var world_prompt: PanelContainer
var prompt_key: Label
var prompt_caption: Label

var view: Control
var wound_edge: ColorRect
var objective: Label
var waypoint: Label
var lesson_controls: KeyHints
var lesson_progress: ProgressBar
var area: Label
var resources: Label
var survival: Label
var field_reticle: Label
var target: Label
var tip: KeyHints
var explore_hint: KeyHints
var terrain_hint: Label
var ride_hints: KeyHints
var condition_panel: Control
var right_stack: VBoxContainer
var target_panel: PanelContainer
var landmark_marks := {}
var party: Label
var toast: Label
var toast_panel: PanelContainer
var toast_hints: KeyHints
var journey_summary := ""
var status: Label
var camera_help: KeyHints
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
	panel.add_theme_stylebox_override("panel",Palette.panel())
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
	node.custom_minimum_size = Vector2(width,9)
	node.add_theme_stylebox_override("background",style(Color(INK,0.62),Color("#678175",0.65),3))
	node.add_theme_stylebox_override("fill",style(color,color.lightened(0.19),4))
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node

# CanvasItem uses only UV math (no screen/depth textures), including in GL.
func build_wound_edge() -> void:
	wound_edge = ColorRect.new()
	wound_edge.name = "WoundEdge"
	wound_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(wound_edge)
	wound_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded;
uniform float strength = 0.0;
void fragment() {
	vec2 d = min(UV,vec2(1.0)-UV);
	float side = 1.0-smoothstep(0.0,0.16,d.x);
	float end = 1.0-smoothstep(0.0,0.20,d.y);
	COLOR = vec4(vec3(0.49,0.105,0.065),max(side,end)*strength*0.44);
}
"""
	var effect := ShaderMaterial.new()
	effect.shader = shader
	wound_edge.material = effect
	wound_edge.hide()

func set_wound_pulse(weight: float) -> void:
	wound_edge.visible = weight > 0.005
	if wound_edge.visible:
		(wound_edge.material as ShaderMaterial).set_shader_parameter("strength",weight)

func build(is_portrait: bool) -> void:
	portrait = is_portrait
	view = Control.new()
	view.theme = Palette.theme()
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_wound_edge()
	var header := block(Vector4.ZERO,Vector4(25,76 if portrait else 29,25,76 if portrait else 29))
	route_panel = panel_of(header)
	ornament(route_panel)
	lesson_caption = row(header)
	lesson_caption.add_child(Palette.emblem(&"book",21))
	lesson_caption_text = label(lesson_caption,14,GOLD)
	lesson_caption.hide()
	goal_display = label(header,20,GOLD)
	goal_display.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_display.custom_minimum_size.x = 230 if portrait else 212
	objective = label(view,19)
	objective.hide()
	lesson_controls = hints(header,13)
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
	party.custom_minimum_size.x = 133 if portrait else 149
	party.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	partner_mark = Palette.emblem(&"beast",22)
	crew.add_child(partner_mark)
	partner_mark.hide()
	health = bar(bottom,Color("#e49a79"),130)
	camera_help = hints(bottom,12)
	camera_help.set_hint("G 同行 · V 指令 · F5 存档")
	var center := block(Vector4(0.5,1,0.5,1),Vector4(-171,-156,171,-156),Backdrop.CENTER)
	target_panel = panel_of(center)
	target_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	target = label(center,19)
	target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_hp = bar(center,Color("#e7a766"),300)
	tip = hints(center,14)
	tip.alignment = FlowContainer.ALIGNMENT_CENTER
	explore_hint = hints(center,14)
	explore_hint.alignment = FlowContainer.ALIGNMENT_CENTER
	explore_hint.hide()
	# Ground restrictions belong with the lower action prompts, never in
	# the two-line receipt at the top. The VBox also owns their hit bounds
	# for world-space prompts and grows upward around the bottom HUD.
	terrain_hint = label(center,15,GOLD)
	terrain_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	terrain_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	terrain_hint.hide()
	# Account for the larger portrait type so the southern cache clue fits.
	var half_width := 242 if portrait else 196
	var top := 228 if portrait else 108
	var notice := block(Vector4(0.5,0,0.5,0),Vector4(-half_width,top,half_width,top),Backdrop.CENTER)
	toast_panel = notice.get_parent().get_parent() as PanelContainer
	toast = label(notice,18)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Long notices used to wrap past the panel and print over the target card.
	toast.max_lines_visible = 2
	toast.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	toast_hints = hints(notice,15)
	toast_hints.alignment = FlowContainer.ALIGNMENT_CENTER
	toast_hints.hide()
	toast_panel.hide()
	right_stack = block(Vector4(1,1,1,1),Vector4(-240,-24,-25,-24),Backdrop.PILL)
	panel_of(right_stack).grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel_of(right_stack).grow_horizontal = Control.GROW_DIRECTION_BEGIN
	status = label(right_stack,13,MINT)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ride_hints = hints(right_stack,13)
	right_stack.add_theme_constant_override("separation",6)
	view.resized.connect(layout_bottom)
	panel_of(right_stack).resized.connect(layout_bottom)
	panel_of(party).resized.connect(layout_bottom)
	target_panel.resized.connect(layout_bottom)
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
	pill.add_theme_stylebox_override("panel",Palette.panel(11,5))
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
	area = label(landmark,23,GOLD)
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
	var readout := VBoxContainer.new()
	readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_stack.add_child(readout)
	condition_panel = readout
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
	survival.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	survival.custom_minimum_size.x = 149
	survival.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	survival_detail = hints(readout,12)
	survival_detail.hide()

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
	survival_detail.set_hint(details)

func hints(parent: Control, size: int) -> KeyHints:
	var node := KeyHints.new()
	node.font_size = roundi(size*(1.1 if portrait else 1.0))
	parent.add_child(node)
	return node

func layout_bottom() -> void:
	var side := maxf(panel_of(party).size.x,panel_of(right_stack).size.x)
	var narrow := view.size.x < target_panel.size.x+2.0*(side+41.0)
	var foot := 105.0
	if narrow:
		if panel_of(party).visible:
			foot = maxf(foot,panel_of(party).size.y+43.0)
		if panel_of(right_stack).visible:
			foot = maxf(foot,panel_of(right_stack).size.y+43.0)
	target_panel.offset_bottom = -foot

func make_world_prompt() -> void:
	world_prompt = PanelContainer.new()
	world_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_prompt.add_theme_stylebox_override("panel",Palette.panel(10,5))
	view.add_child(world_prompt)
	var line := row(world_prompt)
	prompt_key = KeyHints.keycap(line,14 if not portrait else 16)
	prompt_caption = label(line,14)
	var pointer := Polygon2D.new()
	pointer.color = Color(GOLD,0.80)
	pointer.polygon = PackedVector2Array([Vector2(-4,0),Vector2(4,0),Vector2(0,6)])
	world_prompt.add_child(pointer)
	world_prompt.resized.connect(func() -> void: pointer.position = Vector2(world_prompt.size.x*0.5,world_prompt.size.y))
	world_prompt.hide()

func position_prompt(camera: Camera3D, at: Vector3, key: String, title: String, ritual := false) -> void:
	if not is_instance_valid(camera) or promo or (state == &"bond" and not ritual):
		world_prompt.hide()
		return
	if prompt_key.text != key or prompt_caption.text != title:
		prompt_key.text = key
		prompt_key.get_parent().visible = not key.is_empty()
		prompt_caption.text = title
		world_prompt.reset_size()
	var screen := camera.unproject_position(at) if not camera.is_position_behind(at) else Vector2.INF
	if ritual and not view.get_rect().grow(-20.0).has_point(screen):
		screen = Vector2(view.size.x*0.5,view.size.y*0.68)
	var position := clear_prompt_position(screen,world_prompt.size)
	world_prompt.visible = position.is_finite()
	if world_prompt.visible:
		world_prompt.position = position

func clear_prompt_position(screen: Vector2, size: Vector2) -> Vector2:
	var bounds := view.get_rect().grow(-16.0)
	if not bounds.grow(12.0).has_point(screen):
		return Vector2.INF
	var x := clampf(screen.x-size.x/2.0,bounds.position.x,bounds.end.x-size.x)
	for y in [screen.y-size.y-12.0,screen.y+15.0,screen.y-size.y-54.0,bounds.get_center().y]:
		for left in [x,clampf(x-size.x*0.58,bounds.position.x,bounds.end.x-size.x),clampf(x+size.x*0.58,bounds.position.x,bounds.end.x-size.x)]:
			var rect := Rect2(Vector2(left,y).round(),size)
			if bounds.encloses(rect) and not overlaps_hud(rect):
				return rect.position
	return Vector2.INF

func overlaps_hud(rect: Rect2) -> bool:
	for panel in [route_panel,landmark,resources_strip,panel_of(party),target_panel,toast_panel,panel_of(right_stack)]:
		if panel.visible and rect.intersects(panel.get_rect().grow(7.0)):
			return true
	return false

func place_landmark_signs(camera: Camera3D, signs: Array[Node3D]) -> void:
	for sign in landmark_marks.keys():
		if not is_instance_valid(sign) or not signs.has(sign):
			landmark_marks[sign].queue_free()
			landmark_marks.erase(sign)
	if signs.size() != landmark_marks.size():
		for sign in signs:
			if landmark_marks.has(sign):
				continue
			var mark := label(view,14,GOLD)
			mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mark.add_theme_color_override("font_color",sign.get_meta(&"tint",GOLD))
			mark.hide()
			landmark_marks[sign] = mark
	var placed: Array[Rect2] = []
	for sign in signs:
		var mark: Label = landmark_marks[sign]
		mark.hide()
		var at := sign.global_position
		var distance := camera.global_position.distance_to(at)
		if not sign.visible or promo or state in [&"combat",&"bond"] or distance > 28.0 or distance < 3.5 or camera.is_position_behind(at):
			continue
		mark.text = str(sign.get_meta(&"caption"))
		if landmark.visible and mark.text == area.text:
			continue
		mark.reset_size()
		var center := camera.unproject_position(at)
		var rect := Rect2(center-mark.size*0.5,mark.size)
		if not view.get_rect().grow(-22.0).encloses(rect) or overlaps_hud(rect) or (world_prompt.visible and rect.intersects(world_prompt.get_rect().grow(10.0))):
			continue
		var collides := false
		for other in placed:
			if rect.intersects(other.grow(8.0)):
				collides = true
				break
		if not collides:
			mark.position = rect.position.round()
			mark.modulate.a = smoothstep(3.5,6.5,distance)*(1.0-smoothstep(18.0,28.0,distance))
			mark.show()
			placed.append(rect)

func show_toast(message: String) -> void:
	toast.text = message
	var has_keys := toast_hints.pattern.search(message) != null
	toast.visible = not has_keys
	toast_hints.set_hint(message if has_keys else "",CREAM)
	# The bond card owns the top strip during its beat. Mount and discovery
	# toasts land right after a bond and used to print over the card title.
	toast_panel.visible = not message.is_empty() and state != &"bond"

func show_lesson(action: String, completed: int, total: int) -> void:
	lesson_active = total > 0
	lesson_controls.set_hint(action if lesson_active else "")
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
	lesson_controls.set_hint(action)
	lesson_progress.hide()

func show_target(title: String, help: String, ratio: float, warning := false) -> void:
	target.text = title
	target.visible = not title.is_empty()
	var tint := ALERT if warning else GOLD if help.begins_with("E ") or help.begins_with("F ") else MINT
	tip.set_hint(help,tint)
	target_hp.visible = ratio >= 0.0
	target_hp.value = ratio*100
	target_panel.visible = target.visible or terrain_hint.visible

func show_terrain(message: String) -> void:
	terrain_hint.text = message
	terrain_hint.visible = not message.is_empty()
	target_panel.visible = target.visible or terrain_hint.visible

# Reuse the ink-and-gold target card. Keep the F prompt on a second line
# when a live attack warning or E interaction needs the primary line.
func show_exploration(action: Dictionary, share_card: bool) -> void:
	explore_hint.set_hint(action.hint if share_card else "",GOLD if action.state == &"READY" else MINT)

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

func set_mount_controls(skill: String, mount: String, boarding: String, progress := "") -> void:
	ride_hints.set_hint("F "+skill+("   R "+mount if not mount.is_empty() else "") if not skill.is_empty() else "")
	status.text = boarding
	journey_summary = progress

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
	camera_help.visible = revealed or (state == &"camp" and not lesson_active)
	panel_of(party).visible = health.visible or party.visible or camera_help.visible
	resources_strip.visible = revealed or state in [&"camp",&"bond"]
	route_panel.visible = show_route and state != &"bond" and (goal_display.visible or waypoint.visible or lesson_active)
	landmark.visible = (revealed or tracking or landmark_time > 0.0) and state not in [&"bond",&"combat"] and not area.text.is_empty()
	landmark.modulate.a = 1.0 if revealed or tracking else minf(smoothstep(0.0,0.88,landmark_time),smoothstep(0.0,0.40,4.4-landmark_time+maxf(delta,0.11)))
	if status.text.is_empty() and revealed:
		status.text = journey_summary
	var show_mount := state != &"bond" and (revealed or riding or state == &"combat" or not status.text.is_empty() or ride_hints.previous.contains("R "))
	ride_hints.visible = show_mount and not ride_hints.previous.is_empty()
	status.visible = state != &"bond" and not status.text.is_empty()
	if condition_panel != null:
		condition_panel.visible = state != &"bond" and (revealed or state != &"combat" and (strained or state == &"camp"))
		survival_detail.visible = revealed and not survival_detail.previous.is_empty()
	panel_of(right_stack).visible = status.visible or ride_hints.visible or (condition_panel != null and condition_panel.visible)
	layout_bottom()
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

func set_status_shortcuts(has_partner: bool, practice: bool, has_inventory: bool) -> void:
	var shortcuts := "F1 状态"
	if has_inventory:
		shortcuts += " · I 行囊"
	if has_partner:
		shortcuts += " · G 同行 · V 指令"
	elif practice:
		shortcuts += " · Q 唤伙伴"
	if not practice:
		shortcuts += " · F5 存档"
	camera_help.set_hint(shortcuts)
