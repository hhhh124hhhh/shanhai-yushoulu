extends CanvasLayer

const INK = Color("#17282e")
const CREAM = Color("#f9ead1")
const GOLD = Color("#eebe83")
const MINT = Color("#a3efe0")

var view: Control
var objective: Label
var waypoint: Label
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
	node.add_theme_color_override("font_outline_color",Color("#102d3d"))
	node.add_theme_constant_override("outline_size",4)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node

func block(rect: Vector4, offset: Vector4) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",style(Color(0.055,0.115,0.155,0.86),Color(0.77,0.68,0.52,0.55),10))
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
	node.add_theme_stylebox_override("background",style(Color("#283e4c"),Color("#52616a"),3))
	node.add_theme_stylebox_override("fill",style(color,color,3))
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node

func build(is_portrait: bool) -> void:
	portrait = is_portrait
	view = Control.new()
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var header := block(Vector4(0,0,0,0),Vector4(21,20,21,20))
	area = label(header,25)
	objective = label(header,16,MINT)
	waypoint = label(header,13,GOLD)
	var supplies := block(Vector4(1,0,1,0),Vector4(-158,20,-21,20))
	resources = label(supplies,16)
	if portrait:
		supplies.get_parent().get_parent().offset_top = 132
	var bottom := block(Vector4(0,1,0,1),Vector4(21,-105,246,-21))
	party = label(bottom,16,GOLD)
	health = bar(bottom,Color("#df8e71"),145)
	camera_help = label(bottom,13)
	camera_help.text = "G 同行   V 指令   F5 存档"
	var center := block(Vector4(0.5,1,0.5,1),Vector4(-171,-182,171,-182))
	target = label(center,19)
	target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_hp = bar(center,Color("#e7a766"),300)
	tip = label(center,15,MINT)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var notice := block(Vector4(0.5,0,0.5,0),Vector4(-214,151,214,151))
	toast_panel = notice.get_parent().get_parent() as PanelContainer
	toast = label(notice,18)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Long notices used to wrap past the panel and print over the target card.
	toast.max_lines_visible = 2
	toast.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	toast_panel.hide()
	status = label(view,13,MINT)
	status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	status.offset_left = -206
	status.offset_top = -53
	status.offset_right = -21
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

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

func add_survival_readout() -> void:
	var readout := block(Vector4(1,1,1,1),Vector4(-270,-157,-21,-157))
	survival = label(readout,14)
	survival.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if portrait:
		resources.get_parent().get_parent().get_parent().offset_top = 208
		target.get_parent().get_parent().get_parent().offset_top = -247

func show_toast(message: String) -> void:
	toast.text = message
	# The bond card owns the top strip during its beat. Mount and discovery
	# toasts land right after a bond and used to print over the card title.
	toast_panel.visible = not message.is_empty() and state != &"bond"

func show_target(title: String, help: String, ratio: float) -> void:
	target.text = title
	tip.text = help
	target_hp.visible = ratio >= 0.0
	target_hp.value = ratio*100
	target.get_parent().get_parent().get_parent().visible = not title.is_empty()

func reveal() -> void:
	reveal_time = 8.0

func set_state(next: StringName) -> void:
	state = next

func panel_of(node: Control) -> PanelContainer:
	var column: Control = node.get_parent()
	if column == null:
		return null
	var margin: Control = column.get_parent()
	if margin == null:
		return null
	return margin.get_parent() as PanelContainer

func carries_prompt() -> bool:
	return status.text.contains("R  ") or status.text.contains("鞍中")

func update_context(delta: float, danger: bool, strained: bool, riding: bool, tracking: bool) -> void:
	reveal_time = maxf(0.0,reveal_time-delta)
	danger_time = 4.5 if danger else maxf(0.0,danger_time-delta)
	if area.text != previous_area or objective.text != previous_objective:
		location_time = 7.0
		previous_area = area.text
		previous_objective = objective.text
	else:
		location_time = maxf(0.0,location_time-delta)
	var revealed := reveal_time > 0.0
	var fighting := danger_time > 0.0
	# Running toward the next wayfire is the answer to most bad fights, so the bearing
	# stays on screen while a guardian hunts instead of being the first thing taken away.
	var show_route := revealed or tracking or location_time > 0.0
	objective.visible = not objective.text.is_empty()
	waypoint.visible = not waypoint.text.is_empty()
	health.visible = revealed or fighting or riding or health.value < health.max_value*0.7
	party.visible = revealed or fighting or riding or state == &"camp"
	camera_help.visible = revealed
	panel_of(party).visible = health.visible or party.visible or camera_help.visible
	panel_of(resources).visible = revealed or state == &"camp"
	panel_of(area).visible = show_route and state != &"bond"
	# Only the passive readout folds away; a line offering a press always stays.
	if not revealed and not fighting and not riding and not carries_prompt():
		status.text = "F1 状态"
	if survival != null:
		# Numbers about food, wound and weather are background, not a fighting interface,
		# and the bond beat already puts a name card on the same screen.
		panel_of(survival).visible = (revealed or fighting or strained or state == &"camp") \
			and state != &"combat" and state != &"bond"
	if promo:
		panel_of(area).hide()
		panel_of(resources).hide()
		panel_of(party).hide()
		panel_of(toast).hide()
		status.hide()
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
		panel_of(area).hide()
