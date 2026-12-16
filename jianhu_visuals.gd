extends RefCounted

# Pure presentation. No geometry contributes to movement, camera or interaction tests.
const F = preload("res://forms.gd")
const L = preload("res://landscape.gd")
const Topography = preload("res://valley_topography.gd")
const Palette = preload("res://ui/shanhai_skin.gd")
const SEAL = preload("res://jianhu_seal.gdshader")
const BRONZE := Color("#b4894b")
const PATINA := Color("#225356")
const GOLD := Color("#ffcf73")
const JADE := Color("#69f5de")
const WAVE_SECONDS := 1.85

var site: Node3D
var seal: MeshInstance3D
var mark: Node3D
var route: Node3D
var treasure: Node3D
var glyph: Label3D
var sparks: Array[Node3D] = []
var crystals := {}
var luminous := {}
var clock := 0.0
var pulse_age := WAVE_SECONDS

func build(root: Node3D, _world: Node3D, bank_reward: Vector3) -> void:
	site = F.pivot(root,Vector3.ZERO)
	site.name = "JianhuWayfinding"
	site.set_meta(&"moving_field_props",true)
	_stele()
	var lake := Topography.RESONANCE + Vector3.UP*(Topography.jianhu_surface(L)+0.048)
	var disk := PlaneMesh.new()
	disk.size = Vector2(14.0,14.0)
	seal = F.shape(site,disk,lake,Vector3.ONE,JADE)
	seal.name = "JianhuResonance"
	seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := ShaderMaterial.new()
	ink.shader = SEAL
	seal.material_override = ink
	mark = F.pivot(seal,Vector3.UP)
	_crystal(mark,Vector3.ZERO,0.26,0.57,JADE)
	_hoop(mark,0.67,GOLD).rotation.x = PI/2
	for i in range(18):
		var mote := _crystal(seal,Vector3.ZERO,0.036,0.086,GOLD if i%3 == 0 else JADE)
		sparks.append(mote)
	var bank := L.grounded(bank_reward)
	_route(lake,bank)
	_altar(bank)

func _stele() -> void:
	var slab := F.pivot(site,L.ground(-34.9,-175.4))
	slab.name = "JianhuStele"
	slab.rotation.y = 0.48
	# Two staggered courses under a projecting sill. Sink the lower course
	# below the sloping bank so the uphill edge cannot reveal a floating shoe.
	for tier in range(2):
		var count := 4-tier
		var width := (2.70-tier*0.18)/count
		for i in range(count):
			var x := (i-0.5*(count-1))*width
			var stone := Color("#55594f").lightened(0.055*float((i+tier)%3))
			_block(slab,Vector3(x,-0.06 if tier == 0 else 0.31,0),
				Vector3(width-0.008,0.52 if tier == 0 else 0.22,1.02-tier*0.15),0.028,stone)
	_block(slab,Vector3.UP*0.475,Vector3(2.55,0.12,0.92),0.034,Color("#858371"))
	_block(slab,Vector3.UP*1.25,Vector3(2.28,1.47,0.56),0.068,PATINA)
	_block(slab,Vector3.UP*1.25,Vector3(2.14,1.31,0.60),0.03,BRONZE)
	_block(slab,Vector3.UP*1.25,Vector3(2.09,1.26,0.63),0.025,Color("#183c3c"))
	_block(slab,Vector3.UP*1.98,Vector3(2.39,0.14,0.72),0.032,BRONZE)
	_eaves(slab)
	_crystal(slab,Vector3.UP*2.42,0.105,0.17,JADE)
	_caption(slab,"鉴 湖",1.49,0.42,GOLD)
	glyph = _caption(slab,"乘旋龟 · 湖心 F 共鸣",0.91,0.178,JADE)

# Bevel all twelve edges; each course shares the same matte stone palette.
func _block(parent: Node3D, at: Vector3, size: Vector3, bevel: float, tint: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var half := size*0.5
	var previous := PackedVector3Array()
	for height in [-half.y,-half.y+bevel,half.y-bevel,half.y]:
		var inset := bevel*0.72 if absf(height) == half.y else 0.0
		var x := half.x-inset
		var z := half.z-inset
		var cut := bevel-inset*0.67
		var ring := PackedVector3Array()
		for p in [Vector2(x-cut,z),Vector2(-x+cut,z),Vector2(-x,z-cut),Vector2(-x,-z+cut),
				Vector2(-x+cut,-z),Vector2(x-cut,-z),Vector2(x,-z+cut),Vector2(x,z-cut)]:
			ring.append(Vector3(p.x,height,p.y))
		for i in range(8):
			var j := (i+1)%8
			if not previous.is_empty():
				for p in [previous[i],previous[j],ring[j],previous[i],ring[j],ring[i]]:
					st.add_vertex(p)
			if inset > 0.0:
				st.add_vertex(Vector3.UP*height)
				st.add_vertex(ring[i] if height > 0 else ring[j])
				st.add_vertex(ring[j] if height > 0 else ring[i])
		previous = ring
	st.generate_normals()
	F.shape(parent,st.commit(),at,Vector3.ONE,tint)

func _eaves(parent: Node3D) -> void:
	# Fold both slopes over the ridge. A dipped roof plane, lifted corners
	# and a narrow gilded fascia cast a real shadow on the inscription.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var previous := PackedVector3Array()
	for i in range(25):
		var t := i/12.0-1.0
		var profile := PackedVector3Array()
		for p in [Vector3(1.34,2.035,-0.53),Vector3(1.38,2.10,-0.56),Vector3(1.11,2.19,-0.29),
				Vector3(0.98,2.36,0),Vector3(1.11,2.19,0.29),Vector3(1.38,2.10,0.56),Vector3(1.34,2.035,0.53)]:
			var lift := pow(absf(t),4.0)*(0.095+0.23*absf(p.z))
			profile.append(Vector3(t*p.x,p.y+lift,p.z))
		if i > 0:
			for k in range(profile.size()-1):
				var trim := k == 0 or k == profile.size()-2
				st.set_color(BRONZE if trim else PATINA.darkened(0.21 if i%2 == 0 else 0.12))
				for p in [previous[k],profile[k],profile[k+1],previous[k],profile[k+1],previous[k+1]]:
					st.add_vertex(p)
		previous = profile
	st.generate_normals()
	var roof := F.shape(parent,st.commit(),Vector3.ZERO,Vector3.ONE,Color.WHITE)
	var tile := StandardMaterial3D.new()
	tile.vertex_color_use_as_albedo = true
	tile.vertex_color_is_srgb = true
	tile.cull_mode = BaseMaterial3D.CULL_DISABLED
	tile.roughness = 0.88
	roof.material_override = tile
	for sign_x in [-1.0,1.0]:
		F.arc(parent,[Vector3(0,2.36,0),Vector3(sign_x*0.66,2.38,0),Vector3(sign_x,2.45,0),
			Vector3(sign_x*1.15,2.59,0)],0.05,BRONZE)

func _caption(parent: Node3D, title: String, y: float, scale_m: float, color: Color) -> Label3D:
	var text := Label3D.new()
	parent.add_child(text)
	text.font = Palette.font()
	text.font_size = 64
	text.pixel_size = scale_m/64.0
	text.position = Vector3(0,y,0.33)
	text.text = title
	text.modulate = color
	text.outline_size = 5
	text.outline_modulate = Color("#0c272a")
	text.double_sided = false
	return text

func _route(lake: Vector3, bank: Vector3) -> void:
	route = F.pivot(site,Vector3.ZERO)
	route.name = "JianhuLightRoute"
	route.hide()
	# Parallel rows leave the riding lane clear. Each is pinned to the higher
	# of the actual water and the new sloped beach, never an interpolated Y.
	var direction := (bank-lake).slide(Vector3.UP).normalized()
	var side := direction.cross(Vector3.UP)
	for i in range(6):
		var center := lake.lerp(bank,0.31+0.114*i)
		for sign_x: float in [-1.0,1.0]:
			var pt := center+side*sign_x*1.86
			pt = L.grounded(pt)
			pt.y += Topography.jianhu_depth(pt,L)+0.14
			_crystal(route,pt,0.11,0.27,JADE)
			_crystal(route,pt+Vector3.UP*0.38,0.067,0.10,GOLD)

func _altar(bank: Vector3) -> void:
	var plinth := F.pivot(site,bank)
	plinth.name = "JianhuVault"
	F.beam(plinth,Vector3.DOWN*0.44,Vector3.UP*0.26,1.14,0.86,PATINA)
	F.beam(plinth,Vector3.UP*0.26,Vector3.UP*0.36,0.86,1.0,BRONZE)
	F.beam(plinth,Vector3.UP*0.36,Vector3.UP*0.49,0.97,0.84,PATINA)
	treasure = F.pivot(plinth,Vector3.UP*0.5)
	treasure.hide()
	_hoop(treasure,0.73,GOLD)
	for i in range(5):
		var radial := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5.0)
		var shard := _crystal(treasure,radial*0.35+Vector3.UP*0.24,0.17,0.39,JADE)
		shard.quaternion = Quaternion(Vector3.UP,(Vector3.UP+radial*0.67).normalized())
	_crystal(treasure,Vector3.UP*0.48,0.22,0.68,GOLD)
	# The old outer radius was 0.54 + 0.028 m. Scale the complete rune
	# instead of shrinking only its toes. No dependency on HDR bloom.
	var trace := F.pivot(treasure,Vector3.UP*1.92)
	trace.name = "JianhuPawRune"
	trace.rotation.x = -0.15
	trace.scale = Vector3.ONE*0.65
	var face := QuadMesh.new()
	face.size = Vector2.ONE*1.136
	var rune := F.shape(trace,face,Vector3.ZERO,Vector3.ONE,JADE)
	rune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://jianhu_paw.gdshader")
	rune.material_override = ink

func _hoop(parent: Node3D, radius: float, color: Color) -> MeshInstance3D:
	var hoop := TorusMesh.new()
	hoop.inner_radius = radius-0.028
	hoop.outer_radius = radius+0.028
	hoop.rings = 40
	hoop.ring_segments = 6
	return _glow(F.shape(parent,hoop,Vector3.ZERO,Vector3.ONE,color),color)

func _crystal(parent: Node3D, at: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var size := Vector2(radius,height)
	if not crystals.has(size):
		var gem := SphereMesh.new()
		gem.radius = radius
		gem.height = height*2.0
		gem.radial_segments = 5
		gem.rings = 1
		crystals[size] = gem
	return _glow(F.shape(parent,crystals[size],at,Vector3.ONE,color),color)

func _glow(node: MeshInstance3D, color: Color) -> MeshInstance3D:
	if not luminous.has(color):
		var mat := F.material(color).duplicate() as StandardMaterial3D
		mat.albedo_color = color.darkened(0.67)
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 0.94
		luminous[color] = mat
	node.material_override = luminous[color]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func update(world: Node3D, attuned: bool, claimed: bool, delta: float) -> void:
	site.visible = world.player.position.distance_squared_to(Topography.RESONANCE) < 58.0*58.0
	if not site.visible:
		return
	clock += delta
	pulse_age = minf(WAVE_SECONDS,pulse_age+delta)
	route.visible = attuned and not claimed
	treasure.visible = route.visible
	seal.visible = not attuned or pulse_age < WAVE_SECONDS
	glyph.text = "循光登岸 · 觅兽迹" if route.visible else ("玄甲已鸣" if attuned else "乘旋龟 · 湖心 F 共鸣")
	if not seal.visible:
		return
	var ink := seal.material_override as ShaderMaterial
	ink.set_shader_parameter("clock_s",clock)
	ink.set_shader_parameter("wave",pulse_age/WAVE_SECONDS)
	mark.visible = not attuned
	mark.position.y = 1.68 + 0.12*sin(clock*1.96)
	mark.rotation.y = 0.45*sin(clock)
	for i in range(sparks.size()):
		var phase := fposmod(i*0.618+clock*0.45,1.0)
		var radius := (2.86 if i%2 == 0 else 1.8) + (pulse_age*1.6 if attuned else 0.0)
		var angle := i*TAU/sparks.size()+clock*0.25
		sparks[i].position = Vector3(radius*cos(angle),phase*1.88,radius*sin(angle))
		sparks[i].scale = Vector3.ONE*maxf(0.01,sin(PI*phase))*(1.8 if attuned else 1.0)

func pulse(world: Node3D) -> void:
	pulse_age = 0.0
	if not is_instance_valid(world.companion):
		return
	var turtle: Node = world.companion.find_child("XuanGuiModel",true,false)
	if not turtle:
		return
	# The calibrated material is cached across every turtle in the scene.
	# Flash a private override only, then put the exact previous override back.
	for mesh: MeshInstance3D in turtle.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i) as StandardMaterial3D
			if mat != null and mat.resource_name == "Mat_RuneGlow":
				var previous := mesh.get_surface_override_material(i)
				var lit := mat.duplicate() as StandardMaterial3D
				lit.emission_energy_multiplier = 5.2
				mesh.set_surface_override_material(i,lit)
				var tween := mesh.create_tween()
				tween.tween_property(lit,"emission_energy_multiplier",mat.emission_energy_multiplier,WAVE_SECONDS)
				tween.tween_callback(mesh.set_surface_override_material.bind(i,previous))
