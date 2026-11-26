extends CanvasLayer

const INK = Color("#142a36")
const CREAM = Color("#f9ead1")
const GOLD = Color("#eebe83")
const MINT = Color("#a3efe0")

var view: Control
var objective: Label
var waypoint: Label
var area: Label
var resources: Label
var target: Label
var tip: Label
var party: Label
var toast: Label
var status: Label
var camera_help: Label
var health: ProgressBar
var target_hp: ProgressBar
var modal: PanelContainer
var book: Label
var save_button: Button
var continue_button: Button
var quit_button: Button
var portrait := false

func style(color: Color, border: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	return box

func label(parent: Control, size: int, color := CREAM) -> Label:
	var node := Label.new()
	node.add_theme_font_size_override("font_size",size)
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
	label(header,13,GOLD).text = "山 海 驭 兽 录   /   青丘雾谷"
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
	camera_help.text = "Tab 图鉴   F5 存档   F9 取景"
	var center := block(Vector4(0.5,1,0.5,1),Vector4(-171,-182,171,-182))
	target = label(center,19)
	target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_hp = bar(center,Color("#e7a766"),300)
	tip = label(center,15,MINT)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var notice := block(Vector4(0.5,0,0.5,0),Vector4(-214,151,214,151))
	toast = label(notice,20)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.get_parent().get_parent().hide()
	status = label(view,13,MINT)
	status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	status.offset_left = -206
	status.offset_top = -53
	status.offset_right = -21
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var menu := block(Vector4(0.5,0.5,0.5,0.5),Vector4(-238,-181,238,195))
	modal = menu.get_parent().get_parent() as PanelContainer
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	label(menu,14,GOLD).text = "山 海 驭 兽 录"
	label(menu,29).text = "旅人手札"
	book = label(menu,17)
	book.custom_minimum_size = Vector2(420,240)
	book.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var buttons := HBoxContainer.new()
	menu.add_child(buttons)
	continue_button = button(buttons,"继续旅程")
	save_button = button(buttons,"保存旅程")
	quit_button = button(buttons,"存档并退出")
	modal.hide()

func button(parent: Control, caption: String) -> Button:
	var node := Button.new()
	node.text = caption
	node.custom_minimum_size = Vector2(135,38)
	parent.add_child(node)
	return node

func show_toast(message: String) -> void:
	toast.text = message
	toast.get_parent().get_parent().visible = not message.is_empty()

func show_target(title: String, help: String, ratio: float) -> void:
	target.text = title
	tip.text = help
	target_hp.visible = ratio >= 0.0
	target_hp.value = ratio*100
	target.get_parent().get_parent().get_parent().visible = not title.is_empty()
