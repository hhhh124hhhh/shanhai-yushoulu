extends RefCounted

# Presentation-only beat that plays when a bond succeeds. It never changes
# bonding rules: it adds light, a rising ring, a camera push, and a name card.

const F = preload("res://forms.gd")
const Beast = preload("res://beast.gd")
const Palette = preload("res://ui/shanhai_skin.gd")

const DURATION := 1.9
const RING_COUNT := 3

var host: Node3D
var age := -1.0
var species := 0
var node: Node3D
var rings: Array[MeshInstance3D] = []
var motes: Array[MeshInstance3D] = []
var card: PanelContainer
var card_title: Label
var card_lore: Label
var layer: CanvasLayer

func _init(world: Node3D) -> void:
	host = world

func active() -> bool:
	return age >= 0.0

# Scale of the camera push, read by the world camera. Zero when idle.
func push() -> float:
	if not active():
		return 0.0
	var u := age/DURATION
	return sin(PI*clampf(u,0.0,1.0))*0.9

func start(kind: int, at: Vector3) -> void:
	clear()
	species = kind
	age = 0.0
	node = F.pivot(host,at)
	var hue: Color = Beast.COLORS[kind]
	for index in range(RING_COUNT):
		var torus := TorusMesh.new()
		torus.inner_radius = 0.94
		torus.outer_radius = 1.0
		torus.rings = 40
		torus.ring_segments = 8
		var ring := F.shape(node,torus,Vector3.ZERO,Vector3(1,0.2,1),hue)
		ring.material_override = glow_material(hue)
		rings.append(ring)
	for index in range(14):
		var mote := F.oval(node,Vector3.ZERO,Vector3(0.07,0.07,0.07),hue.lightened(0.35))
		mote.material_override = glow_material(hue.lightened(0.35))
		motes.append(mote)
	build_card()

func glow_material(hue: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = hue
	return mat

func build_card() -> void:
	layer = CanvasLayer.new()
	layer.layer = 40
	host.add_child(layer)
	var strip := VBoxContainer.new()
	strip.theme = Palette.theme()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	strip.offset_top = 96.0
	layer.add_child(strip)
	card = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.055,0.115,0.155,0.80)
	box.border_color = Beast.COLORS[species]
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	box.content_margin_left = 30.0
	box.content_margin_right = 30.0
	box.content_margin_top = 14.0
	box.content_margin_bottom = 16.0
	card.add_theme_stylebox_override("panel",box)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.modulate.a = 0.0
	strip.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	card_title = make_label(column,36,Beast.COLORS[species])
	card_title.text = "结契 · "+Beast.NAMES[species]
	card_lore = make_label(column,17,Color("#f9ead1"))
	card_lore.text = Beast.TITLES[species]

func make_label(parent: Control, size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font",Palette.font(size >= 28))
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color("#102d3d"))
	label.add_theme_constant_override("outline_size",6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func tick(delta: float) -> void:
	if not active():
		return
	age += delta
	var u := age/DURATION
	if u >= 1.0:
		clear()
		return
	for index in range(rings.size()):
		var start := 0.14*float(index)
		var f := clampf((u-start)/(1.0-start),0.0,1.0)
		var radius := lerpf(0.5,4.8,1.0-pow(1.0-f,2.4))
		rings[index].scale = Vector3(radius,0.2,radius)
		rings[index].position.y = 0.1+f*1.6
		rings[index].material_override.albedo_color.a = (1.0-f)*0.9
	for index in range(motes.size()):
		var angle := TAU*float(index)/float(motes.size())+u*2.4
		var spread := 0.6+u*2.1
		motes[index].position = Vector3(cos(angle)*spread,0.3+u*3.2+0.25*sin(angle*3.0),sin(angle)*spread)
		motes[index].material_override.albedo_color.a = (1.0-u)*0.95
	var fade_in := smoothstep(0.0,0.14,u)
	var fade_out := 1.0-smoothstep(0.78,1.0,u)
	card.modulate.a = fade_in*fade_out

func clear() -> void:
	age = -1.0
	rings.clear()
	motes.clear()
	if is_instance_valid(node):
		node.queue_free()
	node = null
	if is_instance_valid(layer):
		layer.queue_free()
	layer = null
	card = null
