extends RefCounted

const PAPER := Color("#fff0d7")
const GOLD := Color("#ebc584")
const MUTED := Color("#c0cec1")
const JADE := Color("#acd9c4")
const INK := Color("#142d2d")
const NIGHT := Color("#0f2224")
const ALERT := Color("#ffc1a0")

static var interface_font: SystemFont
static var display_font: SystemFont
static var icon_cache: Dictionary[StringName, Texture2D] = {}

static func font(display := false) -> SystemFont:
	if interface_font == null:
		interface_font = SystemFont.new()
		interface_font.font_names = PackedStringArray(["Microsoft YaHei UI","Noto Sans CJK SC","Microsoft YaHei"])
		display_font = SystemFont.new()
		display_font.font_names = PackedStringArray(["KaiTi","STKaiti","Microsoft YaHei UI"])
		display_font.font_weight = 700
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
	box.shadow_size = 5
	box.shadow_offset = Vector2(0,2)
	return box

static func theme() -> Theme:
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
	base.set_stylebox("hover","Button",plate(Color("#36534b"),Color(GOLD,0.73),8,13,7))
	base.set_stylebox("pressed","Button",plate(Color("#182e2c"),Color(GOLD,0.85),8,13,7))
	base.set_stylebox("disabled","Button",plate(Color("#1a3030"),Color(GOLD,0.13),8,13,7))
	base.set_stylebox("focus","Button",plate(Color.TRANSPARENT,JADE,8))
	base.set_constant("h_separation","GridContainer",8)
	base.set_constant("v_separation","GridContainer",7)
	base.set_stylebox("scroll","VScrollBar",plate(Color(NIGHT,0.47),Color.TRANSPARENT,4,3))
	base.set_stylebox("grabber","VScrollBar",plate(Color(GOLD,0.56),Color.TRANSPARENT,4,3))
	base.set_stylebox("grabber_highlight","VScrollBar",plate(GOLD,Color.TRANSPARENT,4,3))
	return base

static func primary(button: Button) -> void:
	for state in ["normal","hover","pressed"]:
		var fill: Color = {"normal":Color("#e0b775"),"hover":Color("#f6d397"),"pressed":Color("#bf975c")}[state]
		button.add_theme_stylebox_override(state,plate(fill,Color("#ffde9e"),8,13,7))
	for state in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		button.add_theme_color_override(state,NIGHT)
	button.add_theme_stylebox_override("focus",plate(Color.TRANSPARENT,Color("#fff3cb"),8))

static func icon(id: StringName) -> Texture2D:
	if icon_cache.has(id):
		return icon_cache[id]
	var ink := "#efcb86"
	var art: String
	match id:
		&"book": art = '<path d="M3 5q5-2 9 2v13q-4-4-9-2zM21 5q-5-2-9 2v13q4-4 9-2zM6 8l3 1m-3 3 3 1m9-5-3 1m3 3-3 1"/>'
		&"pin": art = '<path d="M12 22s-6-7-6-13a6 6 0 1 1 12 0c0 6-6 13-6 13z"/><circle cx="12" cy="9" r="2.3"/>'
		&"seal": art = '<circle cx="12" cy="12" r="10"/><circle cx="12" cy="12" r="7"/><path d="m8 12 4-4 4 4-4 4z"/>'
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
