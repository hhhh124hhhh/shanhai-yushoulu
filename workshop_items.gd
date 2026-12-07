extends RefCounted

const Form = preload("res://forms.gd")
const Life = preload("res://world_life.gd")
const MINT := Color("#8bc2af")
const BRASS := Color("#d8aa65")
const WOOD := Color("#806044")
const IRON := Color("#abb6b0")
const FIELD := ["staff","sling","bracer","lantern","cloak","dressing","reinforced","seal"]
const BENCH := ["axe","pick","oilcloth","carry_frame","pike_collar","jade_seal"]
const KILN := ["char","iron","collect","pike","sharp","roof"]
const EXTRA := {
	"axe":["石斧","可砍枝材并获取松脂","手作台",{"木":2,"石":1}],
	"pick":["石镐","可开采铁矿与地区矿物","手作台",{"木":2,"石":2}],
	"oilcloth":["防雨扎带","雨雪中恢复部分藤索射程","手作台",{"芦纤":4,"松脂":1}],
	"carry_frame":["驮材架","降低骑乘消耗，协采多运一份重料","丹穴及后续地区手作台",{"页岩":1,"木":2,"石":2}],
	"pike_collar":["稳枪箍","格挡后反刺更省体力，收枪更快","鉴湖泽手作台 · 需嵌铁枪头",{"石英":1,"铁矿":1}],
	"jade_seal":["青玉契印","结契率 +18%，初次结契羁绊 +1 · 产出 2 枚","结识一位伙伴后，在手作台刻制",{"芦纤":2,"松脂":1}],
	"char":["木炭","入炉烧成 2 份木炭 · 丹鬃驳可节省枝木","土炉空闲",{"木":2}],
	"iron":["熟铁","出炉得熟铁 2 · 烛尾狐看炉，白泽省矿","土炉空闲 · 雨雪需炉棚或烛尾狐",{"铁矿":3,"木炭":1}],
	"collect":["开启炉门","领取本批产物","当前批次完成",{}],
	"pike":["嵌铁枪头","解锁 U 架枪突刺","土炉 · 需行木杖",{"熟铁":2}],
	"sharp":["铁弹","产出 4 枚 · 持藤索按 Y 切换弹药","土炉 · 需藤索",{"熟铁":1}],
	"roof":["遮雨炉棚","雨雪中也能炼铁","走过四处地域",{"熟铁":1,"木":3}]
}

static func detail(key: String, habitat: RefCounted) -> Array:
	if EXTRA.has(key):
		var data: Array = EXTRA[key].duplicate(true)
		var ally: int = habitat.host.frontier.support()
		if key == "char" and ally == 3:
			data[3]["木"] = 1
		if key == "iron" and ally == 5:
			data[3]["铁矿"] = 2
		return data
	var recipe: Dictionary = Life.RECIPES.get(key,Life.FIELD_RECIPES.get(key,{}))
	var cost := {}
	for i in recipe.cost.size():
		if recipe.cost[i] > 0:
			cost[Life.MATERIALS[i]] = recipe.cost[i]
	var unlock := {"reinforced":"需行木杖 · 杖击伤害 100% → 120%","meal":"需可用灶火","seal":"野外可制 · 每份得普通契印 2 枚"}
	return [recipe.name,recipe.description,unlock.get(key,"野外可制"),cost]

static func stock(habitat: RefCounted) -> Dictionary:
	var host: Node3D = habitat.host
	var inv: Array = host.life.inventory
	return {"枝木":inv[0],"砾石":inv[1],"野草":inv[2],"浆果":inv[3],"木":inv[0],"石":inv[1],
		"芦纤":habitat.reeds,"松脂":habitat.resin,"页岩":habitat.shale,"石英":habitat.quartz,
		"铁矿":host.frontier.ores,"木炭":host.frontier.charcoal,"熟铁":host.frontier.iron}

static func icon(key: String) -> StringName:
	if key in ["staff","reinforced","pike","pike_collar","sharp"]:
		return &"sword"
	if key in ["seal","jade_seal"]:
		return &"beast"
	if key in ["meal","char","iron","collect","lantern"]:
		return &"camp"
	if key in ["dressing","cloak","oilcloth","carry_frame"]:
		return &"bag"
	return &"tool"

static func model(parent: Node3D, key: String) -> Node3D:
	var item := Form.pivot(parent,Vector3.ZERO)
	match key:
		"staff","reinforced","pike","axe","pick":
			Form.beam(item,Vector3.DOWN*0.82,Vector3.UP*0.67,0.055,0.075,WOOD)
			match key:
				"axe","pick":
					Form.beam(item,Vector3(-0.36,0.69,0),Vector3(0.36,0.78,0),0.085,0.045,IRON,5)
				"pike":
					Form.beam(item,Vector3.UP*0.60,Vector3.UP,0.14,0.003,IRON,4)
				"reinforced":
					Form.beam(item,Vector3.UP*0.54,Vector3.UP*0.85,0.1,0.065,IRON,6)
			item.rotation.z = -0.44
		"seal","jade_seal":
			var color := MINT if key == "jade_seal" else BRASS
			Form.beam(item,Vector3(0,-0.28,0),Vector3(0,0.55,0),0.28,0.28,color,4)
			for x in [-0.14,0.0,0.14]:
				Form.beam(item,Vector3(x,0.0,0.205),Vector3(x,0.31,0.205),0.017,0.017,WOOD)
			Form.beam(item,Vector3(-0.18,0.22,0.205),Vector3(0.18,0.22,0.205),0.017,0.017,WOOD)
			Form.beam(item,Vector3(0,0.52,0),Vector3(0,0.79,0),0.035,0.014,BRASS)
			item.rotation.y = PI*0.25
		"meal","lantern","collect","char","iron":
			Form.beam(item,Vector3.DOWN*0.32,Vector3.UP*0.04,0.26,0.53,WOOD,12)
			var color := BRASS if key in ["meal","lantern","collect"] else (IRON if key == "iron" else Color("#3e4742"))
			for i in 6:
				var at := Vector3(cos(i*TAU/6),0.0,sin(i*TAU/6))*0.31
				Form.beam(item,at,at+Vector3.UP*0.36,0.12,0.06,color,6)
		_:
			var color := MINT if key in ["cloak","oilcloth","dressing"] else WOOD
			for i in 3:
				var x := (i-1)*0.24
				Form.beam(item,Vector3(x,-0.46,0),Vector3(x,0.46,0),0.16,0.16,color,6)
			for y in [-0.28,0.28]:
				Form.beam(item,Vector3(-0.4,y,0.16),Vector3(0.4,y,0.16),0.043,0.043,BRASS)
	return item

static func preview(parent: Container, key: String, extent := 112) -> void:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = Vector2(extent,extent)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	frame.add_child(view)
	var scene := Node3D.new()
	view.add_child(scene)
	var turntable := Form.pivot(scene,Vector3.ZERO)
	model(turntable,key)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.40 if key == "meal" else 2.22
	scene.add_child(camera)
	camera.position = Vector3(0,0.87,3.8)
	camera.look_at(Vector3.ZERO)
	camera.make_current()
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-31,-42,0)
	key_light.light_energy = 1.42
	scene.add_child(key_light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(12,165,0)
	fill.light_energy = 0.45
	scene.add_child(fill)
	var orbit := frame.create_tween().set_loops()
	orbit.tween_property(turntable,"rotation:y",TAU,8.0).from(0.0)
