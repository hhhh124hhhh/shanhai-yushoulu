extends RefCounted

const PAPER := Color("#fff0d7")
const GOLD := Color("#ebc584")
const MUTED := Color("#c0cec1")
const JADE := Color("#acd9c4")
const INK := Color("#142d2d")
const NIGHT := Color("#0f2224")
const ALERT := Color("#ffc1a0")

static var interface_font: Font
static var display_font: Font
static var interface_theme: Theme
static var icon_cache: Dictionary[StringName, Texture2D] = {}

static func font(display := false) -> Font:
	if interface_font == null:
		if OS.has_feature("web") and ResourceLoader.exists("res://assets/fonts/shanhai_ui.ttf"):
			interface_font = load("res://assets/fonts/shanhai_ui.ttf") as Font
			display_font = load("res://assets/fonts/shanhai_display.ttf") as Font if ResourceLoader.exists("res://assets/fonts/shanhai_display.ttf") else interface_font
		else:
			var sys_ui := SystemFont.new()
			sys_ui.font_names = PackedStringArray(["Microsoft YaHei UI","Noto Sans CJK SC","Microsoft YaHei"])
			interface_font = sys_ui
			var sys_display := SystemFont.new()
			sys_display.font_names = PackedStringArray(["KaiTi","STKaiti","Microsoft YaHei UI"])
			sys_display.font_weight = 700
			display_font = sys_display
	return display_font if display else interface_font

static func plate(fill: Color, edge: Color, radius: int, padding_x := 0, padding_y := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1 if edge.a > 0 else 0)
	box.set_corner_radius_all(radius)
	box.corner_detail = 8
	box.content_margin_left = padding_x
	box.content_margin_right = padding_x
	box.content_margin_top = padding_y
	box.content_margin_bottom = padding_y
	return box

static func panel(opacity := 0.86, roundness := 14) -> StyleBoxFlat:
	var box := plate(Color(INK,opacity),Color(GOLD,0.63),roundness)
	box.shadow_color = Color(NIGHT,0.22)
	box.shadow_size = 8
	box.shadow_offset = Vector2(0,2)
	return box

static func theme() -> Theme:
	if interface_theme != null:
		return interface_theme
	var base := Theme.new()
	base.default_font = font()
	base.default_font_size = 17
	base.set_color("font_color","Label",PAPER)
	base.set_color("font_color","Button",PAPER)
	base.set_color("font_hover_color","Button",GOLD)
	base.set_color("font_focus_color","Button",PAPER)
	base.set_color("font_pressed_color","Button",PAPER)
	base.set_color("font_disabled_color","Button",Color(MUTED,0.52))
	base.set_stylebox("normal","Button",plate(Color("#203b38"),Color(GOLD,0.24),8,13,7))
	base.set_stylebox("hover","Button",plate(Color("#376150"),Color(GOLD,0.94),8,13,7))
	base.set_stylebox("pressed","Button",plate(Color("#182e2c"),Color(GOLD,0.85),8,13,7))
	base.set_stylebox("disabled","Button",plate(Color("#1a3030"),Color(GOLD,0.13),8,13,7))
	base.set_stylebox("focus","Button",plate(Color.TRANSPARENT,JADE,8))
	base.set_stylebox("hover_pressed","Button",plate(Color("#29443e"),Color(GOLD,0.85),8,13,7))
	base.set_type_variation("SelectedButton","Button")
	base.set_stylebox("normal","SelectedButton",plate(Color("#2b4940"),GOLD,8,13,7))
	base.set_color("font_color","SelectedButton",GOLD)
	base.set_type_variation("QuietButton","Button")
	base.set_stylebox("normal","QuietButton",plate(Color(NIGHT,0.43),Color(GOLD,0.20),8,13,7))
	base.set_color("font_color","QuietButton",MUTED)
	base.set_stylebox("normal","LineEdit",plate(NIGHT,Color(GOLD,0.40),7,9,5))
	base.set_stylebox("read_only","LineEdit",plate(Color("#1a3030"),Color(GOLD,0.16),7,9,5))
	base.set_stylebox("focus","LineEdit",plate(Color.TRANSPARENT,JADE,7))
	base.set_color("font_color","LineEdit",PAPER)
	base.set_color("font_uneditable_color","LineEdit",MUTED)
	base.set_color("font_placeholder_color","LineEdit",MUTED)
	base.set_color("caret_color","LineEdit",GOLD)
	base.set_color("selection_color","LineEdit",Color("#42665a"))
	base.set_color("font_selected_color","LineEdit",PAPER)
	base.set_icon("arrow","OptionButton",control_icon("arrow",GOLD))
	base.set_constant("modulate_arrow","OptionButton",1)
	base.set_constant("arrow_margin","OptionButton",12)
	base.set_stylebox("panel","PopupMenu",plate(NIGHT,Color(GOLD,0.68),8,5,5))
	base.set_stylebox("hover","PopupMenu",plate(Color("#36534b"),Color(GOLD,0.57),5,6,3))
	base.set_color("font_color","PopupMenu",PAPER)
	base.set_color("font_hover_color","PopupMenu",GOLD)
	base.set_color("font_disabled_color","PopupMenu",Color(MUTED,0.52))
	base.set_constant("v_separation","PopupMenu",7)
	base.set_icon("radio_checked","PopupMenu",control_icon("marked",GOLD))
	base.set_icon("radio_unchecked","PopupMenu",control_icon("empty",Color(GOLD,0.36)))
	base.set_icon("checked","CheckButton",control_icon("on",GOLD))
	base.set_icon("unchecked","CheckButton",control_icon("off",MUTED))
	base.set_icon("checked_disabled","CheckButton",control_icon("on",Color(MUTED,0.50)))
	base.set_icon("unchecked_disabled","CheckButton",control_icon("off",Color(MUTED,0.50)))
	for kind in ["HSlider","VSlider"]:
		var vertical: bool = kind == "VSlider"
		base.set_stylebox("slider",kind,plate(NIGHT,Color(GOLD,0.28),4,4 if vertical else 0,0 if vertical else 4))
		base.set_stylebox("grabber_area",kind,plate(Color("#946a42"),Color.TRANSPARENT,4))
		base.set_stylebox("grabber_area_highlight",kind,plate(Color("#af8050"),Color.TRANSPARENT,4))
		base.set_icon("grabber",kind,control_icon("handle",GOLD))
		base.set_icon("grabber_highlight",kind,control_icon("handle",PAPER))
		base.set_icon("grabber_disabled",kind,control_icon("handle",Color(MUTED,0.50)))
	base.set_stylebox("panel","TooltipPanel",plate(NIGHT,Color(GOLD,0.67),7,11,7))
	base.set_color("font_color","TooltipLabel",PAPER)
	base.set_font_size("font_size","TooltipLabel",15)
	base.set_stylebox("background","ProgressBar",plate(NIGHT,Color(GOLD,0.32),5,3,3))
	base.set_stylebox("fill","ProgressBar",plate(Color("#527f6e"),Color(JADE,0.53),5,3,3))
	base.set_color("font_color","ProgressBar",PAPER)
	base.set_font_size("font_size","ProgressBar",14)
	base.set_constant("separation","HBoxContainer",8)
	base.set_constant("separation","VBoxContainer",7)
	base.set_constant("h_separation","GridContainer",8)
	base.set_constant("v_separation","GridContainer",7)
	for kind in ["VScrollBar","HScrollBar"]:
		var vertical: bool = kind == "VScrollBar"
		var fills := {"scroll":Color(NIGHT,0.47),"scroll_focus":Color(NIGHT,0.66),"grabber":Color(GOLD,0.56),"grabber_highlight":GOLD,"grabber_pressed":PAPER}
		for state in fills:
			base.set_stylebox(state,kind,plate(fills[state],Color.TRANSPARENT,4,4 if vertical else 0,0 if vertical else 4))
	interface_theme = base
	return base

static func control_icon(id: String, color: Color) -> Texture2D:
	var arrow := id == "arrow"
	var toggle := id in ["on","off"]
	var radio := id in ["marked","empty"]
	var dimensions := Vector2i(30,16) if toggle else (Vector2i(12,8) if arrow else Vector2i(15,15))
	var image := Image.create_empty(dimensions.x,dimensions.y,false,Image.FORMAT_RGBA8)
	for y in dimensions.y:
		for x in dimensions.x:
			if arrow:
				if y >= 2 and y <= 6 and absi(2*x-11) <= (7-y)*2:
					image.set_pixel(x,y,color)
				continue
			var center := Vector2(clampf(x,7.5,21.5),7.5) if toggle else Vector2(7,7)
			var distance := Vector2(x,y).distance_to(center)
			if distance <= 7.5:
				var thumb := Vector2(21.5 if id == "on" else 7.5,7.5)
				var accented := not toggle or distance >= 6.0 or Vector2(x,y).distance_to(thumb) <= 4.5
				if radio:
					accented = (distance >= 5.0 and distance <= 6.5) or (id == "marked" and distance <= 3.0)
				if accented or not radio:
					image.set_pixel(x,y,color if accented else NIGHT)
	return ImageTexture.create_from_image(image)

static func primary(button: Button) -> void:
	for state in ["normal","hover","pressed","hover_pressed"]:
		var fill: Color = {"normal":Color("#e0b775"),"hover":Color("#f6d397"),"pressed":Color("#bf975c"),"hover_pressed":Color("#cba36a")}[state]
		button.add_theme_stylebox_override(state,plate(fill,Color("#ffde9e"),8,13,7))
	for state in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		button.add_theme_color_override(state,NIGHT)
	for state in ["icon_normal_color","icon_focus_color","icon_hover_color","icon_pressed_color"]:
		button.add_theme_color_override(state,NIGHT)
	var focus := plate(Color.TRANSPARENT,Color("#fff3cb"),8)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus",focus)

static func icon(id: StringName) -> Texture2D:
	if icon_cache.has(id):
		return icon_cache[id]
	var ink := "#efcb86"
	var art: String
	match id:
		&"book": art = '<path d="M3 5q5-2 9 2v13q-4-4-9-2zM21 5q-5-2-9 2v13q4-4 9-2zM6 8l3 1m-3 3 3 1m9-5-3 1m3 3-3 1"/>'
		&"pin": art = '<path d="M12 22s-6-7-6-13a6 6 0 1 1 12 0c0 6-6 13-6 13z"/><circle cx="12" cy="9" r="2.3"/>'
		&"seal": art = '<circle cx="12" cy="12" r="10"/><circle cx="12" cy="12" r="7"/><path d="m8 12 4-4 4 4-4 4z"/>'
		&"wood": art = '<path d="m4 15 11-11q6-1 6 6L10 21" fill="#92633e"/><circle cx="7" cy="18" r="4" fill="#dca05d"/><path d="m10 14 8-8M7 18h1"/>'
		&"stone": art = '<path d="m2 16 5-10 9-2 6 11-6 5H6z" fill="#809ca1" stroke="#bed4dc"/><path d="m7 6 6 7 3-9m-3 9 9 2M13 13l-7 7" stroke="#d5e7eb"/>'
		&"herb": art = '<path d="M12 20Q0 18 3 6q10 3 9 14M12 16Q9 3 21 2q1 12-9 14" fill="#65ad81" stroke="#b4df9b"/><path d="m11 22 6-14m-6 11-5-8"/>'
		&"fruit": art = '<path d="M12 8c-3-4-9-1-9 4 0 6 4 9 9 6 4 3 9 0 9-6 0-5-6-8-9-4z" fill="#d87d58" stroke="#efb58b"/><path d="M12 8q0-5 5-6m-5 3Q8 2 7 3"/>'
		&"traveler": art = '<path d="m2 10 9-7 11 7-11 3z" fill="#efcb86"/><path d="M7 13q0 5 5 6m-7 3c0-3 2-5 5-5m3-4q3 3 8 3m-8 1q3 3 8 4"/>'
		&"beast": art = '<path d="m3 3 7 5 4 0 7-5-2 12-7 6-7-6z"/><path d="m7 12 2 1m6 0 2-1m-6 5h2"/>'
		&"deer": art = '<path d="M5 3v6l4 3m-7-7 3 4m14-6v6l-4 3m7-7-3 4m-11 3 4-3 4 3-1 7-3 2-3-2z"/>'
		&"shell": art = '<path d="M3 15c1-8 7-11 12-9 3 1 5 4 6 9zM5 18h14m-9-6 2-3 3 3"/>'
		&"food": art = '<path d="M3 10h18q0 8-9 9-9-1-9-9zm5-3q2-1 0-4m5 4q2-1 0-4m5 4q2-1 0-4"/>'
		&"energy": art = '<path d="m13 2-9 12h7l-1 8 10-12h-7z" fill="#efcb86"/>'
		&"wound": art = '<path d="M9 3h6v6h6v6h-6v6H9v-6H3V9h6z"/>'
		&"sun": art = '<circle cx="12" cy="12" r="4.5"/><path d="M12 2v3m0 14v3M2 12h3m14 0h3M5 5l2 2m10 10 2 2M5 19l2-2M17 7l2-2"/>'
		&"rain": art = '<path d="M4 13a4 4 0 1 1 2-7 5 5 0 0 1 9-1 4 4 0 1 1 4 8zm4 3-2 3m7-3-2 4m7-4-2 3"/>'
		&"fog": art = '<path d="M4 7h12q5 0 3-3m2 8H5q-4 0-2 3m3 3h12"/>'
		&"moon": art = '<path d="M20 15A9 9 0 0 1 9 3a9 9 0 1 0 11 12z"/>'
		&"bag": art = '<path d="M6 7h12l3 5v9H3v-9zm2 0V4h8v3m-9 6h10v4H7z"/>'
		&"tool": art = '<path d="m4 20 12-12m-6-4 7-2 4 4-2 7-4-4z"/>'
		&"camp": art = '<path d="M2 20 12 3l10 17zM8 20l4-8 4 8"/>'
		&"sword": art = '<path d="m5 16 12-13 4-1-1 4L7 18m-3-5 7 7m-9 2 5-5"/>'
		&"gear": art = '<circle cx="12" cy="12" r="6"/><circle cx="12" cy="12" r="2.3"/><path d="M12 1v5m0 12v5M1 12h5m12 0h5M4 4l4 4m8 8 4 4M4 20l4-4m8-8 4-4"/>'
		&"back": art = '<path d="m10 5-7 7 7 7m-7-7h12q6 0 6 6"/>'
		_: art = '<path d="m12 3 9 9-9 9-9-9z"/><path d="m12 8 4 4-4 4-4-4z"/>'
	var source := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><g stroke="%s" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" fill="none">%s</g></svg>' % [ink,art]
	var image := Image.new()
	image.load_svg_from_string(source,2.0)
	var texture := ImageTexture.create_from_image(image)
	icon_cache[id] = texture
	return texture

static func emblem(id: StringName, extent: int) -> TextureRect:
	var item := TextureRect.new()
	item.texture = icon(id)
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.custom_minimum_size = Vector2(extent,extent)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item
