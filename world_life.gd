extends RefCounted

const Nature := preload("res://qingqiu_nature.gd")
const Land = preload("res://landscape.gd")
const Form = preload("res://forms.gd")
const SEASONS := ["春","夏","秋","冬"]
const WEATHER := ["晴","薄雾","山雨","飞雪"]
const MATERIALS := ["枝木","砾石","野草","浆果"]
const COLORS := [Color("#c3925d"),Color("#b0c5c3"),Color("#a3c986"),Color("#dc805c")]
const OPTIONS := {
	"face":["圆脸","长脸","方脸","阔颧"],
	"skin":["麦色","浅棕","深棕","瓷暖","赤陶","乌木"],
	"eyes":["细眼","圆眼","上挑","平眉"],
	"hair":["斗笠","高束","短发","披发"],
	"body":["匀称","高挑","结实"],
	"coat":["青布衣","赭布衣","松烟衣"],
	"hair_color":["墨黑","栗褐","青灰","茶棕","银白"],
	"iris":["墨色","苔绿","黛蓝","琥珀"],
}
const BODY_AXES := ["stature","breadth"]
const RETRY_SATIETY := 66.0
const RETRY_ENERGY := 50.0
const RETRY_WOUND := 35.0
const RETRY_MINUTES := 75.0
const FIELD_RECIPES := {
	"sling":{"name":"藤索","cost":[1,0,1,0],"description":"投掷一枚砾石。远处观察蓄势，雨雪时射程变短"},
	"bracer":{"name":"藤木护臂","cost":[1,1,2,0],"description":"H 格挡。看准正面攻击的时机，留下自己或伙伴追击的空当"}
}
const RECIPES := {
	"seal":{"name":"木纹契印","cost":[1,0,1,0],"description":"刻成普通契印 ×2，可在旅途中补充"},
	"staff":{"name":"行木杖","cost":[2,1,0,0],"description":"恢复原有杖击与反击招式"},
	"reinforced":{"name":"嵌石行杖","cost":[2,4,1,0],"description":"杖击伤害提高 20% · 需先制作行木杖"},
	"cloak":{"name":"御寒斗篷","cost":[1,0,5,0],"description":"减轻寒夜和雨雪造成的疲惫，降低受伤速度"},
	"lantern":{"name":"行灯","cost":[2,1,2,0],"description":"夜路照明 · L 点亮或熄灭"},
	"camp":{"name":"行囊铺盖","cost":[3,1,4,0],"description":"在平缓安全处扎营，能小憩、睡眠和烹饪"},
	"meal":{"name":"烤莓团","cost":[1,0,0,3],"description":"恢复 44 饱足和少量体力 · 需营火"},
	"dressing":{"name":"草药绷带","cost":[0,0,3,0],"description":"制作并使用，疗伤并恢复 24 生命"}
}

var profile: Dictionary = default_profile()
var minute := 480.0
var satiety := 100.0
var energy := 100.0
var wound := 0.0
var gear: Dictionary = {}
var inventory := [0,0,0,0]
var meals := 0
var daylight_lamp := false
var picked: Dictionary = {}
var discoveries: Dictionary = {}
var entries: Array = []
var trail: Array = []
var camp: Array = []
var nodes: Array[Dictionary] = []
var environment: Environment
var sun: DirectionalLight3D
var sun_color: Color
var ambient_color: Color
var fog_color: Color
var sun_energy: float
var sun_rotation: Vector3
var ambient_energy: float
var fog_density: float
var lamp: OmniLight3D
var fire: Node3D
var show_weather := -1
var precipitation: CPUParticles3D
var sky: ShaderMaterial
var ground_material: ShaderMaterial
var rendered_season := -1
var precipitation_mesh: BoxMesh
var last_point := Vector2.INF
var refresh := 0.0

static func default_profile() -> Dictionary:
	return {"name":"旅人","face":0,"skin":0,"eyes":0,"hair":0,"body":0,"coat":0,
		"hair_color":0,"iris":0,"stature":0.0,"breadth":0.0}

static func normalize_profile(data: Dictionary) -> Dictionary:
	var normalized := default_profile()
	normalized.name = String(data.get("name","")).strip_edges().substr(0,12)
	if normalized.name.is_empty():
		normalized.name = "旅人"
	for key in OPTIONS:
		var value = data.get(key,0)
		if value is int or (value is float and is_finite(value)):
			normalized[key] = int(clampf(float(value),0,OPTIONS[key].size()-1))
	for key in BODY_AXES:
		var value = data.get(key,0.0)
		if value is int or (value is float and is_finite(value)):
			normalized[key] = clampf(float(value),-1.0,1.0)
	return normalized

func pack() -> Dictionary:
	return {"profile":profile,"minute":minute,"satiety":satiety,"energy":energy,"wound":wound,
		"gear":gear,"inventory":inventory,"meals":meals,"lamp":daylight_lamp,"picked":picked,
		"discoveries":discoveries,"entries":entries,"trail":trail,"camp":camp}

func restore(data: Dictionary, legacy: bool) -> void:
	var saved_profile = data.get("profile",{})
	profile = normalize_profile(saved_profile if saved_profile is Dictionary else {})
	minute = maxf(480,float(data.get("minute",480)))
	satiety = clampf(float(data.get("satiety",100)),0,100)
	energy = clampf(float(data.get("energy",100)),0,100)
	wound = clampf(float(data.get("wound",0)),0,100)
	gear = data.get("gear",{"staff":true} if legacy else {})
	inventory = data.get("inventory",[0,0,0,0])
	if inventory.size() != MATERIALS.size():
		inventory = [0,0,0,0]
	for i in range(inventory.size()):
		inventory[i] = maxi(0,int(inventory[i]))
	meals = maxi(0,int(data.get("meals",0)))
	daylight_lamp = bool(data.get("lamp",false)) and gear.has("lantern")
	picked = data.get("picked",{})
	discoveries = data.get("discoveries",{})
	entries = data.get("entries",[])
	trail = data.get("trail",[])
	camp = data.get("camp",[])
	if not trail.is_empty() and trail.back() is Array and trail.back().size() >= 3:
		last_point = Vector2(float(trail.back()[0]),float(trail.back()[1]))

func day() -> int:
	return floori(minute/1440.0)

func season() -> int:
	return floori(day()/4.0)%4

func weather() -> int:
	if day() == 0 and fposmod(minute,1440) < 990:
		return 0
	var kind := posmod(day()*7+floori(fposmod(minute,1440)/360)*3,11)
	if kind < 5:
		return 0
	if kind < 8:
		return 1
	return 3 if season() == 3 else 2

func night() -> float:
	var hour := fposmod(minute,1440)/60.0
	var sunrise: float = [6.0,5.0,6.5,7.5][season()]
	var sunset: float = [19.0,20.0,18.0,17.0][season()]
	return 1.0-smoothstep(sunrise-0.8,sunrise+0.8,hour)*(1.0-smoothstep(sunset-0.8,sunset+0.8,hour))

func stamp() -> String:
	var clock := int(fposmod(minute,1440))
	return "%s · 第 %d 日  %02d:%02d · %s" % [SEASONS[season()],day()+1,floori(clock/60.0),clock%60,WEATHER[weather()]]

func record(message: String) -> void:
	entries.append("%s · %s" % [stamp(),message])
	if entries.size() > 150:
		entries.pop_front()

func build(world: Node3D) -> void:
	for child in world.get_children():
		if child is WorldEnvironment:
			environment = child.environment
		elif child is DirectionalLight3D:
			sun = child
		elif child is MeshInstance3D and child.material_override is ShaderMaterial:
			var surface: ShaderMaterial = child.material_override
			if surface.shader.resource_path == "res://valley_ground.gdshader":
				ground_material = surface
	if environment != null:
		ambient_color = environment.ambient_light_color
		ambient_energy = environment.ambient_light_energy
		fog_color = environment.fog_light_color
		fog_density = environment.fog_density
		sky = environment.sky.sky_material as ShaderMaterial
	if sun != null:
		sun_color = sun.light_color
		sun_energy = sun.light_energy
		sun_rotation = sun.rotation_degrees
	var sites: Array[Vector3] = [Land.START]
	for at in Land.SHRINES:
		sites.append(at)
	var offsets := [Vector3(-2.4,0,-2.0),Vector3(1.9,0,-3.7),Vector3(4.0,0,-2.2),Vector3(-4.4,0,-4.8)]
	for index in range(sites.size()):
		for material in range(MATERIALS.size()):
			var offset: Vector3 = offsets[material]
			if world.opening != null and index == 0:
				if material == 0:
					offset = Vector3(-3.5,0,-2.4)
				elif material == 1:
					offset = Vector3(2.55,0,-5.2)
			if index == 0 and material >= 2:
				offset = Vector3(3.1,0,1.9) if material == 2 else Vector3(-0.3,0,5.4)
			var at := Land.grounded(sites[index]+offset)
			var marker := Node3D.new()
			world.add_child(marker)
			marker.position = at
			var color: Color = COLORS[material]
			match material:
				0:
					Form.beam(marker,Vector3(-0.35,0.09,-0.09),Vector3(0.36,0.12,0.16),0.07,0.05,color)
					Form.beam(marker,Vector3(-0.22,0.09,0.28),Vector3(0.18,0.15,-0.18),0.062,0.04,color.darkened(0.17))
				1:
					var rock_color := Color("#817b68").lerp(Color("#748354"),float(index%4)*0.18)
					Form.shape(marker,Nature.pebble(),Vector3(0.04,0.055,-0.05),Vector3(0.31,0.28,0.23),rock_color)
					Form.shape(marker,Nature.pebble(),Vector3(-0.24,0.033,0.1),Vector3(0.17,0.17,0.14),rock_color.darkened(0.22))
				_:
					for stem in range(5):
						var tip := Vector3((stem-2)*0.12,0.33+sin(stem*2.0)*0.09,sin(stem*3.0)*0.16)
						Form.beam(marker,Vector3(0,0.02,0),tip,0.028,0.015,Color("#647a50"))
						Form.oval(marker,tip,Vector3(0.085,0.065,0.08),color)
			nodes.append({"id":"%d-%d" % [index,material],"at":at,"kind":material,"marker":marker})
	lamp = OmniLight3D.new()
	lamp.light_color = Color("#ffca87")
	lamp.omni_range = 11.0
	lamp.light_energy = 1.15
	world.add_child(lamp)
	precipitation = CPUParticles3D.new()
	precipitation.amount = 1250
	precipitation.lifetime = 1.8
	precipitation.local_coords = true
	precipitation.emitting = false
	precipitation.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	precipitation.emission_box_extents = Vector3(13,0,13)
	precipitation.direction = Vector3(0.17,-1,0.04)
	precipitation.spread = 8.0
	precipitation.gravity = Vector3.ZERO
	precipitation.initial_velocity_min = 8.0
	precipitation.initial_velocity_max = 11.0
	precipitation_mesh = BoxMesh.new()
	var particle_color := StandardMaterial3D.new()
	particle_color.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_color.albedo_color = Color("#abc1cd")
	precipitation_mesh.material = particle_color
	precipitation.mesh = precipitation_mesh
	world.add_child(precipitation)
	fire = Node3D.new()
	world.add_child(fire)
	Form.beam(fire,Vector3(-0.32,0.05,-0.22),Vector3(0.32,0.05,0.22),0.12,0.12,Color("#825c48"))
	Form.beam(fire,Vector3(0.32,0.05,-0.22),Vector3(-0.32,0.05,0.22),0.12,0.12,Color("#825c48"))
	var ember: MeshInstance3D = Form.oval(fire,Vector3(0,0.24,0),Vector3(0.14,0.24,0.14),Color("#f19754"))
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#f19754")
	material.emission_enabled = true
	material.emission = Color("#e57a37")
	ember.material_override = material
	var fire_light := OmniLight3D.new()
	fire_light.light_color = Color("#ffba6d")
	fire_light.omni_range = 7.0
	fire.add_child(fire_light)
	sync(world)

func sync(world: Node3D) -> void:
	world.player.customize(profile,gear.has("staff"),gear.has("reinforced"),gear.has("cloak"))
	update_world(world)

func update_world(world: Node3D) -> void:
	var dark := night()
	var wet := weather()
	var hour := fposmod(minute,1440.0)/60.0
	var sunset: float = [19.0,20.0,18.0,17.0][season()]
	var twilight := smoothstep(sunset-2.0,sunset-0.35,hour)*(1.0-smoothstep(sunset,sunset+0.7,hour))
	var dusk: float = 0.0 if Land.golden_hour else maxf(world.dusk,twilight)
	if ground_material != null and rendered_season != season():
		rendered_season = season()
		ground_material.set_shader_parameter("season_index",rendered_season)
	if sky != null:
		sky.set_shader_parameter("night_amount",dark)
		sky.set_shader_parameter("dusk_amount",dusk)
		sky.set_shader_parameter("cloud_cover",0.0 if wet == 0 else (0.4 if wet == 1 else 0.75))
	if sun != null:
		sun.rotation_degrees = sun_rotation.lerp(Vector3(-19.0,-106.0,0.0),dusk)
		if ground_material != null:
			ground_material.set_shader_parameter("sunward",sun.global_basis.z.normalized())
		sun.light_energy = lerpf(sun_energy,1.06,dusk)*lerpf(1.0 if wet == 0 else 0.64,0.19,dark)
		var seasonal_tint: Color = [sun_color,Color("#ffe2ab"),Color("#efc29c"),Color("#cddef8")][season()]
		sun.light_color = seasonal_tint.lerp(Color("#ffc08f"),dusk).lerp(Color("#819fdf"),dark)
	if environment != null:
		environment.ambient_light_color = ambient_color.lerp(Color("#a7bcd4"),dusk).lerp(Color("#8fa8df"),dark*0.8)
		environment.ambient_light_energy = lerpf(ambient_energy,0.44,dusk)*lerpf(1.0,0.48,dark)
		if environment.fog_mode == Environment.FOG_MODE_DEPTH:
			environment.fog_light_color = preload("res://lookdev_environment.gd").evening_fog(fog_color,dusk,dark)
			environment.fog_density = preload("res://lookdev_environment.gd").fog_strength(fog_density, dusk, wet)
			var procedural := environment.sky.sky_material as ProceduralSkyMaterial
			if procedural != null:
				preload("res://lookdev_environment.gd").recolor_sky(procedural, dark, dusk, wet)
		else:
			environment.fog_light_color = fog_color.lerp(Color("#a4b2be"),dusk).lerp(Color("#344a70"),dark*0.84)
			environment.fog_density = lerpf(fog_density,0.0078,dusk)*(1.0 if wet == 0 else (1.69 if wet == 1 else 1.40))
	if show_weather != wet:
		show_weather = wet
		if ground_material != null:
			ground_material.set_shader_parameter("rain",wet == 2)
		if world.environment_art != null:
			world.environment_art.set_rain(wet == 2)
		precipitation.emitting = wet >= 2
		precipitation.initial_velocity_min = 2.6 if wet == 3 else 8.0
		precipitation.initial_velocity_max = 4.0 if wet == 3 else 11.0
		precipitation_mesh.size = Vector3(0.04,0.04,0.04) if wet == 3 else Vector3(0.012,0.31,0.012)
	precipitation.position = world.player.position+Vector3(0,5.5,0)
	for spot in nodes:
		spot.marker.visible = available(spot)
	lamp.visible = daylight_lamp
	lamp.position = world.player.position+Vector3(0,1.55,0)
	fire.visible = camp.size() == 2
	if fire.visible:
		fire.position = camp_position()

func available(spot: Dictionary) -> bool:
	return day() >= int(picked.get(spot.id,-1))

func nearby_resource(at: Vector3) -> Dictionary:
	var best := 2.95
	var result: Dictionary = {}
	for spot in nodes:
		var distance := at.distance_to(spot.at)
		if distance < best and available(spot):
			best = distance
			result = spot
	return result

func gather(world: Node3D) -> String:
	if world.mounted or world.boarding():
		return "下鞍后可以采集。"
	if threatened(world):
		return "附近有异兽警戒，先离开战斗。"
	var spot := nearby_resource(world.player.position)
	if spot.is_empty():
		return "靠近枝木、砾石、野草或浆果后按 C。"
	var kind: int = spot.kind
	var amount: int = [4,3,3,[2,3,4,1][season()]][kind]
	if world.tactics != null and kind == 2 and weather() == 2:
		amount += 1
	if world.frontier != null and kind == 2 and world.frontier.support() == 1:
		amount += 2
	inventory[kind] += amount
	picked[spot.id] = day()+1
	energy = maxf(0,energy-0.7)
	var result := "采集 %s ×%d" % [MATERIALS[kind],amount]
	record(result)
	update_world(world)
	return result

func threatened(world: Node3D) -> bool:
	if not is_instance_valid(world.target) or world.player.position.distance_to(world.target.position) >= 7.5:
		return false
	if world.habitat == null:
		return true
	var foe: Node3D = world.target
	return foe.id == 8 or foe.wild_engaged or foe.windup > 0.0 or foe.move_age >= 0.0

func tick(world: Node3D, delta: float, moving: bool, sprint: bool) -> void:
	minute += delta*2.2
	var cold := (night() > 0.55 and season() == 3) or weather() >= 2
	satiety = maxf(0,satiety-delta*(0.115 if sprint and moving else 0.068))
	var exertion := (0.23 if sprint else 0.05) if moving else (-0.024 if hungry() else -0.048)
	if cold:
		exertion += 0.01 if gear.has("cloak") else 0.042
	if world.frontier != null and world.mounted and world.active == 1 and moving:
		exertion -= 0.034
	if world.mounted and moving and gear.has("carry_frame"):
		exertion -= 0.036 if sprint else 0.018
	energy = clampf(energy-delta*exertion,0,100)
	var severe_wound := wound >= 75.0
	var drain := delta*(0.8 if hungry() else 0.4) if hungry() or severe_wound else 0.0
	world.tick_status_damage(drain,severe_wound)
	refresh -= delta
	if refresh > 0:
		return
	refresh = 0.24
	var spot := Vector2(world.player.position.x,world.player.position.z)
	if last_point == Vector2.INF or spot.distance_to(last_point) >= 5.0:
		trail.append([spot.x,spot.y,day()])
		last_point = spot
		if trail.size() > 1800:
			trail.pop_front()
	var region: String = Land.REGIONS[world.region_at_player()]
	if not discoveries.has(region):
		discoveries[region] = [spot.x,spot.y,day()]
		record("抵达 "+region)
	update_world(world)

func camp_position() -> Vector3:
	return Land.ground(float(camp[0]),float(camp[1])) if camp.size() == 2 else Vector3.INF

func shelter(world: Node3D) -> bool:
	if world.habitat != null and world.habitat.is_sheltered(world.player.position):
		return true
	return world.seals.has(world.nearby_shrine()) or world.player.position.distance_to(camp_position()) < 4.0 or world.player.position.distance_to(Land.grounded(Land.START)) < 4.0

func blocked(world: Node3D) -> bool:
	return world.mounted or world.boarding() or threatened(world)

func hungry() -> bool:
	return satiety <= 0.0

func can_sprint() -> bool:
	return not hungry() and energy >= 15.0

func recover_at_checkpoint() -> void:
	satiety = maxf(satiety,RETRY_SATIETY)
	energy = maxf(energy,RETRY_ENERGY)
	wound = minf(wound,RETRY_WOUND)
	minute += RETRY_MINUTES
	record("在驿火旁醒来")

func make(world: Node3D, key: String, quantity := 1) -> String:
	quantity = clampi(quantity,1,5) if key in ["meal","seal"] else 1
	if not RECIPES.has(key) and not (world.tactics != null and FIELD_RECIPES.has(key)):
		return ""
	var recipe: Dictionary = RECIPES.get(key,FIELD_RECIPES.get(key,{}))
	var consumable := key in ["meal","dressing","seal"]
	if gear.has(key) and not consumable:
		return "已拥有"+recipe.name
	if key == "reinforced" and not gear.has("staff"):
		return "先制作行木杖。"
	if key == "meal" and not shelter(world):
		return "在驿火或营地旁烹饪。"
	if blocked(world):
		return "离开战斗并下鞍后再制作。"
	for i in range(inventory.size()):
		if inventory[i] < recipe.cost[i]*quantity:
			return "缺少"+MATERIALS[i]
	for i in range(inventory.size()):
		inventory[i] -= recipe.cost[i]*quantity
	match key:
		"meal":
			meals += quantity
		"seal":
			world.tokens += 2*quantity
		"dressing":
			wound = maxf(0,wound-45)
			world.hp = minf(100,world.hp+24)
		_:
			gear[key] = true
	minute += 12.0*quantity
	record("制作 "+recipe.name+(" ×%d" % quantity if quantity > 1 else ""))
	sync(world)
	return "完成制作 · "+recipe.name+(" ×%d" % (quantity*2 if key == "seal" else quantity) if key in ["meal","seal"] else "")

func eat() -> String:
	if satiety >= 98.0:
		return "现在已经吃饱了。"
	if meals > 0:
		meals -= 1
		satiety = minf(100,satiety+44)
		energy = minf(100,energy+10)
		record("吃了烤莓团")
		return "烤莓团 · 饱足与体力恢复"
	if inventory[3] > 0:
		inventory[3] -= 1
		satiety = minf(100,satiety+14)
		return "浆果 · 饱足恢复"
	return "没有食物。C 采浆果，或在火边烤莓团。"

func pitch(world: Node3D) -> String:
	if not gear.has("camp"):
		return "先制作行囊铺盖。"
	if blocked(world):
		return "离开战斗并下鞍后再扎营。"
	var at: Vector3 = world.player.position
	if Land.grounded(at+Vector3.RIGHT).distance_to(Land.grounded(at-Vector3.RIGHT)) > 2.3 or Land.grounded(at+Vector3.FORWARD).distance_to(Land.grounded(at-Vector3.FORWARD)) > 2.3:
		return "这里坡度太大，找一处缓坡扎营。"
	camp = [at.x,at.z]
	record("在 "+Land.REGIONS[world.region_at_player()]+" 扎营")
	update_world(world)
	return "已扎营 · 可在火边做饭或休息"

func rest(world: Node3D, sleep: bool) -> String:
	if blocked(world) or not shelter(world):
		return "下鞍，离开战斗，在驿火或营地旁休息。"
	var cost := 24.0 if sleep else 5.0
	var nourishment := clampf(satiety/cost,0.0,1.0)
	var stamina_recovery := lerpf(0.35,1.0,nourishment)
	satiety = maxf(0,satiety-cost)
	if sleep:
		var hour := fposmod(minute,1440.0)
		var duration := maxf(360.0,fposmod(420.0-hour,1440.0)) if hour >= 1080.0 or hour < 300.0 else 360.0
		minute += duration
		energy = minf(100,energy+75*stamina_recovery)
		wound = maxf(0,wound-32*nourishment)
		world.hp = minf(100,world.hp+42*nourishment)
	else:
		minute += 45.0
		energy = minf(100,energy+30*stamina_recovery)
		world.hp = minf(100,world.hp+10*nourishment)
	if world.frontier != null and world.frontier.support() == 4:
		wound = maxf(0,wound-16)
		record("鉴渊旋龟守夜 · 伤势缓解")
	record("在火边睡了一觉" if sleep else "在火边小憩")
	update_world(world)
	if nourishment < 1.0:
		return "休息结束 · 饱足不足，恢复减少 · X 进食"
	return "睡醒了 · 体力和伤势有所恢复" if sleep else "小憩结束 · 恢复体力"

func mark(world: Node3D, note: String) -> String:
	var at: Vector3 = world.player.position
	trail.append([at.x,at.z,day(),note])
	record(note)
	return "已记入旅行手记"

func condition() -> String:
	return "饱足 %d   体力 %d   伤势 %d" % [roundi(satiety),roundi(energy),roundi(wound)]
