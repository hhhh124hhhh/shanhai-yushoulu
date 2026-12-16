extends RefCounted

# Two optional detours. Access is passive on the terrain; only the last,
# intentional harvest owns F. No extra checkpoints or required quest steps.
const Capabilities = preload("res://beast_capabilities.gd")
const F = preload("res://forms.gd")
const L = preload("res://landscape.gd")
const Nature = preload("res://qingqiu_nature.gd")
const Routes = preload("res://valley_routes.gd")
const Space = preload("res://combat_space.gd")

const FOX_REWARD := Vector3(26,0,-132)
const DEER_REWARD := Vector3(28.7,0,-61.3) # true crest, before the land falls to -79
# Keep the F focus on the riding line. Place the gems and fruit just to
# the side, within reach, so neither sits between the mount's legs.
const FIRE_CRYSTAL := FOX_REWARD + Vector3.RIGHT*2.0
const FRUIT_DAIS := DEER_REWARD + Vector3.LEFT*1.15
const REACH := 2.6
const SIGN := "乘烛尾狐可踏余烬窄径"
const CLUE := "高阶兽迹 · 丹鬃驳的蹄痕穿过赤果林，折向西南荆障"
const AMBER := Color("#ffb554")
const JADE := Color("#7ce7cb")

var fox_claimed := false
var deer_claimed := false
var trace_highlighted := false
var fire_path: Node3D
var fire_cache: Node3D
var trace: Node3D
var crest: Node3D
var fruit: Node3D

func build(world: Node3D) -> void:
	fire_path = F.pivot(world,Vector3.ZERO)
	fire_path.name = "DanxueEmbers"
	_build_embers()
	_build_cache(world)
	_build_crest(world)
	# Use the same projected, collision-aware labels as the northern fork.
	world.journey.add_sign(Vector3(23.8,0,-121.6),SIGN,AMBER)
	world.landmark_signs.append(world.journey.signs[-1])
	world.journey.add_sign(Vector3(25.3,0,-80.0),"听岚鹿直登 · 西绕背风道",JADE)
	world.landmark_signs.append(world.journey.signs[-1])

func pack() -> Dictionary:
	var state := {}
	if fox_claimed:
		state.fox_claimed = true
	if deer_claimed:
		state.deer_claimed = true
	return state

func restore(data: Variant) -> void:
	fox_claimed = data is Dictionary and data.get("fox_claimed",false) == true
	deer_claimed = data is Dictionary and data.get("deer_claimed",false) == true
	set_trace_highlight(false)

func near_exploration(at: Vector3) -> StringName:
	if not fox_claimed and Space.flat(at-FOX_REWARD).length_squared() <= REACH*REACH:
		return &"ember_path"
	if not deer_claimed and Space.flat(at-DEER_REWARD).length_squared() <= REACH*REACH:
		return &"ride_wind"
	return &""

func route_hint(world: Node3D) -> String:
	var at: Vector3 = world.player.position
	if near_exploration(at) != &"" or world.boarding():
		return ""
	if absf(at.x-26.0) < 5.0 and at.z >= -131.0 and at.z < -114.0:
		if not Capabilities.can_traverse(world.active,&"ember_path",world.mounted):
			return SIGN+" · 可绕两侧"
		return "踏火穿行 · 循焰寻赤焰晶" if not fox_claimed else ""
	if not deer_claimed and absf(at.x-29.0) < 6.0 and at.z <= -79.0 and at.z > -86.0:
		return "踏风直登 · 坡顶有岚果" if Capabilities.can_traverse(world.active,&"headwind_slope",world.mounted) else "骑听岚鹿可直登 · 向西绕行背风石道"
	return ""

func use_ability(world: Node3D, action_id: StringName) -> bool:
	if not world.mounted or action_id != near_exploration(world.player.position) or Capabilities.ability(world.active).explore_action_id != action_id:
		return false
	if action_id == &"ember_path":
		fox_claimed = true
		fire_cache.hide()
		set_trace_highlight(false)
		# Like the Jianhu cache, translate the rare node into usable stock
		# and permanent field evidence, not an uncraftable inventory string.
		world.habitat.quartz += 2
		world.frontier.charcoal += 2
		world.tactics.learn(3,world.Field.TRACK,CLUE)
		world.playtest.emit("exploration_event",{"id":"danxue_ember","result":"claimed","quartz":2,"charcoal":2,"track":3})
		_reward(world,FIRE_CRYSTAL,AMBER,"采得赤焰晶 · 石英 +2　木炭 +2\n"+CLUE)
	elif action_id == &"ride_wind":
		deer_claimed = true
		fruit.hide()
		world.fruit += 4
		world.playtest.emit("exploration_event",{"id":"tinglan_crest","result":"claimed","fruit":4})
		_reward(world,FRUIT_DAIS,JADE,"迎风坡顶 · 摘得稀有岚果　灵果 +4")
	else:
		return false
	return true

func _reward(world: Node3D, at: Vector3, tint: Color, message: String) -> void:
	world.life.record(message.replace("\n","　"))
	world.play_sound("bond",L.grounded(at))
	world.effect(L.grounded(at),tint,1.85,0.78)
	world.notify(message,4.5)

func unclaimed_trace(_world: Node3D) -> Vector3:
	return Vector3.INF if fox_claimed else L.grounded(FIRE_CRYSTAL)

func set_trace_highlight(active: bool) -> void:
	trace_highlighted = active and not fox_claimed
	if is_instance_valid(trace):
		trace.scale = Vector3.ONE*(1.6 if trace_highlighted else 1.0)

func update(world: Node3D, _delta: float) -> void:
	var at: Vector3 = world.player.position
	fire_path.visible = Space.flat(at-FOX_REWARD).length_squared() < 55.0*55.0
	crest.visible = Space.flat(at-DEER_REWARD).length_squared() < 45.0*45.0
	fire_cache.visible = not fox_claimed
	fruit.visible = not deer_claimed
	if fire_path.visible and not fox_claimed:
		trace.position.y = 1.63+sin(world.t*2.3)*0.065
	if crest.visible and not deer_claimed:
		fruit.rotation.y = sin(world.t*2.1)*0.09

func _build_embers() -> void:
	# Batched coal bed, with two bright banks matching the swept XZ limits.
	var bed := MultiMesh.new()
	bed.transform_format = MultiMesh.TRANSFORM_3D
	bed.use_colors = true
	bed.mesh = Nature.pebble()
	bed.instance_count = 9*20
	var lane := Routes.SOUTH_EMBERS
	for i in 20:
		for j in 9:
			var edge := j == 0 or j == 8
			var x := lane.position.x+lane.size.x*j/8.0
			var z := lane.position.z+lane.size.z*(i+0.5)/20.0
			var at := L.ground(x,z)
			var ember := edge or (i*7+j*3)%11 < 2
			var hue := (AMBER if i%2 else Color("#ff6231")) if ember else Color("#47292a").lightened(0.05*sin(i*j))
			var h := 0.29 if edge else (0.155 if ember else 0.118)
			bed.set_instance_transform(i*9+j,L.surface_frame(at,i*2.41+j*3.12,1.0).scaled_local(Vector3(0.29,h,0.32)))
			bed.set_instance_color(i*9+j,hue)
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = bed
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.91
	batch.material_override = mat
	fire_path.add_child(batch)

func _build_cache(world: Node3D) -> void:
	fire_cache = F.pivot(fire_path,L.grounded(FIRE_CRYSTAL))
	fire_cache.name = "EmberCrystal"
	# Distinct hot core and halo of dark-faceted crystals.
	for i in 7:
		var spoke := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/7.0)
		var tip := spoke*0.52+Vector3.UP*(0.6+0.2*cos(i*2.7))
		var facet := F.beam(fire_cache,spoke*0.18+Vector3.DOWN*0.12,tip,0.17,0.10,Color("#a43326"),5)
		F.beam(fire_cache,tip,tip+facet.basis.y*0.2,0.10,0.0,AMBER,5)
	world.journey.glow(fire_cache,Vector3.UP*0.59,Vector3(0.26,0.51,0.26),AMBER,0.65)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*0.75
	trace = F.shape(fire_cache,quad,Vector3.UP*1.63,Vector3.ONE,AMBER)
	trace.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://jianhu_paw.gdshader")
	ink.set_shader_parameter("ink",Color("#5d1e22"))
	ink.set_shader_parameter("jade",AMBER)
	trace.material_override = ink

func _build_crest(world: Node3D) -> void:
	crest = F.pivot(world,L.grounded(FRUIT_DAIS))
	crest.name = "TinglanCrest"
	var basalt := Color("#394e52")
	F.beam(crest,Vector3.DOWN*0.36,Vector3.UP*0.17,1.22,1.08,basalt)
	F.beam(crest,Vector3.UP*0.17,Vector3.UP*0.22,1.09,1.09,Color("#c19d67"))
	F.beam(crest,Vector3.UP*0.22,Vector3.UP*0.34,1.13,0.92,basalt.lightened(0.12))
	fruit = F.pivot(crest,Vector3.UP*0.34)
	for i in 4:
		var radial := Vector3.RIGHT.rotated(Vector3.UP,PI*0.5*i)
		var stem := radial*0.35+Vector3.UP*(0.7+0.15*i)
		F.arc(fruit,[Vector3.ZERO,radial*0.15+Vector3.UP*0.41,stem,stem+radial*0.13],0.064,Color("#644332"))
		var leaf := F.oval(fruit,stem+radial*0.17,Vector3(0.27,0.075,0.13),Color("#4daa88"))
		leaf.rotation.y = PI*0.5*i
		world.journey.glow(fruit,stem-Vector3.UP*0.15,Vector3(0.147,0.176,0.147),JADE,0.55)
