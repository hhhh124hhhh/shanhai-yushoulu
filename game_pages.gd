extends CanvasLayer

const KeyHints = preload("res://ui/key_hints.gd")

signal action_requested(action: StringName)
signal volume_changed(value: float)
signal fullscreen_changed(enabled: bool)

const Life = preload("res://world_life.gd")
const Field = preload("res://field_tactics.gd")
const Traveler = preload("res://traveler.gd")
const TrailMap = preload("res://world_trail.gd")
const Palette = preload("res://ui/shanhai_skin.gd")
const Ornament = preload("res://ui/shanhai_ornament.gd")
const PAPER := Palette.PAPER
const BRASS := Palette.GOLD
const SUBTLE := Palette.MUTED
const INK := Palette.INK
const MINT := Palette.JADE
const GUIDE := [
	["行走与环视","WASD 移动，Shift 疾行。方向键或右键转镜头。"],
	["杖击与闪避","J 或左键杖击，Space 闪避。看清起手与落点。"],
	["结契与骑乘","E 使用契印或驿火，R 从异兽侧面上下鞍。"],
	["伙伴与手札","G 同行手札，Q 快速换伴，V 切换指令。F 伙伴技，T 喂灵果，F5 存档。"],
]

var view: Control
var shade: TextureRect
var anchor: MarginContainer
var sound_font: SystemFont
var title_font: SystemFont
var panel: PanelContainer
var scroll: ScrollContainer
var menu_body: VBoxContainer
var feedback_label: Label
var buttons: Array[Button] = []
var actions: Dictionary = {}
var portrait := false
var current: StringName
var anim: Tween
var profile_values: Dictionary = {}
var creator_options: Dictionary = {}
var name_field: LineEdit
var mark_field: LineEdit
var preview: Node3D

const WorkshopItems = preload("res://workshop_items.gd")
var workshop_selection := {}
var workshop_quantity := 1

func build(is_portrait: bool) -> void:
	layer = 10
	portrait = is_portrait
	sound_font = Palette.font()
	title_font = Palette.font(true)
	view = Control.new()
	view.theme = Palette.theme()
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade = TextureRect.new()
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.hide()

func display(page: StringName, data: Dictionary = {}) -> void:
	current = page
	actions.clear()
	buttons.clear()
	if is_instance_valid(anchor):
		view.remove_child(anchor)
		anchor.queue_free()
	var cover := page == &"title"
	set_shade(cover)
	anchor = MarginContainer.new()
	view.add_child(anchor)
	anchor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset := 23 if portrait else 45
	for side in ["left","right"]:
		anchor.add_theme_constant_override("margin_"+side,inset)
	for side in ["top","bottom"]:
		anchor.add_theme_constant_override("margin_"+side,24 if portrait else 31)
	var placement := HBoxContainer.new()
	placement.alignment = BoxContainer.ALIGNMENT_BEGIN if cover and not portrait else BoxContainer.ALIGNMENT_CENTER
	anchor.add_child(placement)
	panel = PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_SHRINK_END if cover and portrait else Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel",Palette.plate(Color(INK,0.0) if cover else Color(INK,0.92),Color(BRASS,0) if cover else Color(BRASS,0.64),16,10 if cover else 19,7 if cover else 14))
	placement.add_child(panel)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	panel.add_child(scroll)
	var body := VBoxContainer.new()
	menu_body = body
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var practice := bool(data.get("practice",false))
	body.add_theme_constant_override("separation",9 if cover else 7)
	scroll.add_child(body)
	anchor.resized.connect(fit_page)
	match page:
		&"title":
			text(body,"山海驭兽录",58 if portrait else 72,PAPER,true)
			divider(body)
			var saved := bool(data.get("saved",false))
			if saved:
				button(body,"继续旅程", &"continue",true)
			button(body,"开始新旅程",&"new",not saved)
			button(body,"操作指南",&"guide")
			button(body,"设置",&"settings")
			button(body,"退出游戏",&"quit")
		&"pause":
			header(body,"旅人手札",String(data.get("region","青丘雾谷")))
			text(body,String(data.get("progress","")),17,SUBTLE)
			button(body,"继续旅程",&"resume",true)
			if practice:
				button(body,"重试守兽战",&"practice")
			else:
				button(body,"保存进度",&"save")
				button(body,"重开游戏",&"new")
			button(body,"异兽图鉴",&"journal")
			if not practice:
				var companions := HBoxContainer.new()
				body.add_child(companions)
				button(companions,"同行手札",&"roster")
				if bool(data.get("world_life",false)):
					button(companions,"旅人行囊",&"life")
			button(body,"操作指南",&"guide")
			button(body,"设置",&"settings")
			if bool(data.get("opening_available",false)):
				button(body,"显示开篇提示" if data.get("opening_hidden",false) else "隐藏开篇提示",&"opening_hints")
			button(body,"返回标题",&"title")
			button(body,"退出游戏" if practice else "存档并退出",&"quit")
		&"create":
			show_creator(body,data.get("profile",{}))
		&"life":
			if data.get("habitat") != null:
				show_valley_body(body,page,data)
			else:
				show_life(body,data.life,data.goal_visible,data.get("tactics"),data.get("frontier") != null)
		&"equipment",&"craft",&"construction",&"site_bench",&"site_bed",&"site_fire",&"site_kiln",&"site_box":
			show_valley_body(body,page,data)
		&"workshop":
			show_workshop(body,data.frontier)
		&"trail":
			show_trail(body,data.life,data.get("tactics"))
			if data.get("habitat") != null:
				var tags: Array[String] = []
				for kind in data.habitat.known:
					tags.append("%s %d 次" % [data.habitat.LABELS.get(kind,kind),data.habitat.known[kind]])
				if not tags.is_empty():
					text(body,"  ·  ".join(tags),14,SUBTLE)
		&"failure":
			header(body,"旅人力竭","归墟试战" if practice else "最近驿火 · "+String(data.get("checkpoint","驿火渡")))
			if practice:
				button(body,"重试守兽战",&"practice",true)
			else:
				button(body,"从驿火重试",&"retry",true)
				button(body,"重开游戏",&"new")
			button(body,"返回标题",&"title")
		&"complete":
			header(body,"守兽已伏" if practice else ("建木行记完成" if data.get("finale",false) else "雾谷之旅完成"),"建木灯明" if data.get("finale",false) else "归墟灯明")
			if practice:
				button(body,"重试守兽战",&"practice",true)
			else:
				text(body,String(data.get("progress","")),17,SUBTLE)
				for line in data.get("revisit",[]):
					text(body,String(line),15,BRASS)
				button(body,"继续探索",&"resume",true)
				button(body,"重开游戏",&"new")
			button(body,"返回标题",&"title")
		&"confirm":
			header(body,"重开游戏","新旅程将替换当前存档，角色与异兽进度将从头开始。")
			button(body,"取消，返回",&"back",true)
			button(body,"确认开始新旅程",&"restart")
		&"guide":
			header(body,"操作指南","键盘与鼠标")
			for item in GUIDE:
				text(body,item[0],17,BRASS)
				key_hints(body,item[1])
			key_hints(body,"F1 展开状态 · F2 显隐开篇提示")
			button(body,"专项试战 · 裂碑狰",&"practice")
			if bool(data.get("world_life",false)):
				text(body,"旅行与生存",17,BRASS)
				key_hints(body,"C 采集，I 行囊，X 进食，L 行灯。到驿火或营地休息，打开旅行手记查看足迹。")
				if data.get("tactics") != null:
					key_hints(body,"B 换武器，J 杖击或投石，H 按住格挡，Z 观察。")
				if data.get("habitat") != null:
					key_hints(body,"O 装备，K 建设，M 旅行手记。靠近铺盖、手作台、土炉或储箱按 E。")
				elif data.get("frontier") != null:
					key_hints(body,"I → 工坊。持带枪头的行杖按 U，持藤索按 Y 切换铁弹。")
			button(body,"返回",&"back",true)
		&"journal":
			header(body,"异兽图鉴",String(data.get("progress","")))
			for entry in data.get("discovered",[]):
				text(body,String(entry),18,PAPER)
			var traces: Array = data.get("traces",[])
			if not traces.is_empty():
				text(body,"兽迹 %d / 12" % traces.size(),16,BRASS)
				text(body," · ".join(traces),16,SUBTLE)
			button(body,"返回",&"back",true)
		&"roster":
			show_roster(body,data.get("roster",{}))
		&"settings":
			header(body,"设置","音量与显示")
			text(body,"主音量",18,PAPER)
			var volume := HSlider.new()
			volume.max_value = 100.0
			volume.step = 1.0
			volume.value = float(data.get("volume",100.0))
			volume.custom_minimum_size.y = 28
			volume.add_theme_stylebox_override("slider",card(Color("#213638"),Color("#587573"),8))
			volume.add_theme_stylebox_override("grabber_area",card(Color("#a77848"),Color("#a77848"),8))
			volume.value_changed.connect(func(value: float) -> void: volume_changed.emit(value))
			body.add_child(volume)
			var fullscreen := CheckButton.new()
			fullscreen.text = "全屏显示"
			fullscreen.button_pressed = bool(data.get("fullscreen",false))
			fullscreen.add_theme_font_override("font",sound_font)
			fullscreen.add_theme_font_size_override("font_size",18)
			fullscreen.toggled.connect(func(enabled: bool) -> void: fullscreen_changed.emit(enabled))
			body.add_child(fullscreen)
			button(body,"返回",&"back",true)
	feedback_label = text(body,"",14,BRASS)
	feedback_label.hide()
	view.show()
	fit_page()
	call_deferred("fit_page")
	if anim != null and anim.is_running():
		anim.kill()
	panel.modulate.a = 0.0
	anim = create_tween()
	anim.tween_property(panel,"modulate:a",1.0,0.17)
	if not buttons.is_empty():
		var first := int(data.roster.selected) if page == &"roster" else 0
		buttons[first].grab_focus()

func fit_page() -> void:
	if not is_instance_valid(scroll) or not is_instance_valid(anchor) or not is_instance_valid(menu_body):
		return
	var available := view.size
	if available.x <= 0.0 or available.y <= 0.0:
		available = get_viewport().get_visible_rect().size
	var narrow := portrait or available.x < 740.0
	var desired := 450.0 if current == &"title" else (468.0 if narrow else 634.0)
	scroll.custom_minimum_size.x = maxf(240.0,minf(desired,available.x-(70.0 if narrow else 132.0)))
	scroll.custom_minimum_size.y = minf(menu_body.get_combined_minimum_size().y,maxf(160.0,available.y-108.0))

func show_creator(body: VBoxContainer, profile: Dictionary) -> void:
	profile_values = profile.duplicate()
	creator_options.clear()
	header(body,"创建旅人","从驿火渡启程")
	name_field = field(body,"旅人姓名",12)
	name_field.text = String(profile_values.name)
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation",14)
	body.add_child(middle)
	var options := VBoxContainer.new()
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(options)
	var labels := {"face":"脸型","skin":"肤色","eyes":"眉眼","hair":"发式","body":"体型","coat":"衣装"}
	for key in Life.OPTIONS:
		var row := HBoxContainer.new()
		options.add_child(row)
		var caption := text(row,labels[key],15,BRASS)
		caption.custom_minimum_size.x = 40
		var choices := OptionButton.new()
		choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choices.add_theme_font_override("font",sound_font)
		choices.add_theme_font_size_override("font_size",16)
		choices.get_popup().add_theme_font_override("font",sound_font)
		for option in Life.OPTIONS[key]:
			choices.add_item(option)
		choices.selected = int(profile_values[key])
		creator_options[key] = choices
		choices.item_selected.connect(creator_choice.bind(key))
		row.add_child(choices)
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(155 if portrait else 195,220)
	frame.stretch = true
	middle.add_child(frame)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.transparent_bg = true
	frame.add_child(viewport)
	preview = Traveler.new()
	viewport.add_child(preview)
	preview.build()
	preview.customize(profile_values,false,false,false)
	var key_light := DirectionalLight3D.new()
	key_light.light_energy = 1.35
	key_light.rotation_degrees = Vector3(-32,152,0)
	viewport.add_child(key_light)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.position = Vector3(0.60,1.45,-3.65)
	camera.fov = 35
	camera.look_at(Vector3(0,1.09,0))
	camera.current = true
	button(body,"启程",&"create_begin",true)
	button(body,"返回",&"create_cancel")

func creator_choice(index: int, key: String) -> void:
	profile_values[key] = index
	preview.customize(profile_values,false,false,false)

func creator_profile() -> Dictionary:
	var result := profile_values.duplicate()
	result["name"] = name_field.text
	return result

func field(body: VBoxContainer, placeholder: String, limit: int) -> LineEdit:
	var input := LineEdit.new()
	input.placeholder_text = placeholder
	input.max_length = limit
	input.add_theme_font_override("font",sound_font)
	input.add_theme_font_size_override("font_size",17)
	body.add_child(input)
	return input

func valley_nav(body: VBoxContainer) -> void:
	var tabs := GridContainer.new()
	tabs.columns = 3
	body.add_child(tabs)
	for item in [["行囊","life"],["装备","equipment"],["野外手作","craft"],["建设","construction"],["异兽","roster"],["手记","trail"]]:
		if current != StringName(item[1]):
			button(tabs,item[0],StringName(item[1]))
		else:
			var selected := Label.new()
			selected.text = item[0]
			selected.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			selected.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			selected.add_theme_color_override("font_color",BRASS)
			tabs.add_child(selected)
	body.move_child(tabs,mini(3,body.get_child_count()-1))
	button(body,"返回世界",&"resume",true)

func show_valley_body(body: VBoxContainer, page: StringName, data: Dictionary) -> void:
	var habitat = data.habitat
	var life: Life = data.life
	var work = data.frontier
	var field: Field = data.tactics
	match page:
		&"life":
			header(body,life.profile.name+"的行囊",life.stamp())
			text(body,life.condition(),17,MINT)
			var stocks := GridContainer.new()
			stocks.columns = 2
			body.add_child(stocks)
			for i in range(Life.MATERIALS.size()):
				stat_tile(stocks,Life.MATERIALS[i],str(life.inventory[i]),[&"tool",&"seal",&"food",&"fruit"][i])
			text(body,"芦纤 %d　松脂 %d　烤莓团 %d" % [habitat.reeds,habitat.resin,life.meals],16,SUBTLE)
			text(body,"铁矿 %d　木炭 %d　熟铁 %d　铁弹 %d" % [work.ores,work.charcoal,work.iron,work.sharp],16,SUBTLE)
			if habitat.shale > 0 or habitat.quartz > 0:
				text(body,"风页岩 %d　石英 %d" % [habitat.shale,habitat.quartz],16,SUBTLE)
			button(body,"进食",&"life_eat")
			button(body,"隐藏章节指引" if data.goal_visible else "显示章节指引",&"life_goal")
			valley_nav(body)
		&"equipment":
			header(body,"旅人装备",field.weapon_name())
			var equipment := {"staff":"行木杖","sling":"藤索","bracer":"藤木护臂","cloak":"御寒斗篷","lantern":"行灯","axe":"石斧","pick":"石镐","pike":"嵌铁枪头","oilcloth":"防雨扎带","carry_frame":"驮材架","pike_collar":"稳枪箍"}
			for gear in equipment:
				if life.gear.has(gear) and gear in ["staff","sling"]:
					button(body,("已持用 " if field.weapon == gear else "装备 ")+equipment[gear],StringName("station_equip_"+gear))
				elif life.gear.has(gear):
					text(body,({"bracer":"防具","cloak":"外衣"}.get(gear,"工具"))+"　"+equipment[gear],17,PAPER)
			key_hints(body,"B 换武 · H 防守 · U 突刺 · Y 更换藤索弹药")
			valley_nav(body)
		&"construction":
			header(body,"营地建设","在安全缓坡扎营，建成后靠近工位按 E。")
			craft_button(body,"camp",Life.RECIPES.camp,life)
			button(body,"在脚下搭营",&"station_pitch")
			button(body,"在现有营火旁砌炉与储箱",&"station_kiln")
			text(body,"砌炉需枝木 2、砾石 2。营火旁可下榻和热食。",15,SUBTLE)
			valley_nav(body)
		&"craft", &"site_bench":
			var table := page == &"site_bench"
			header(body,"手作台" if table else "野外手作",life.stamp())
			var keys: Array = WorkshopItems.FIELD.duplicate()
			if table:
				keys.append_array(WorkshopItems.BENCH)
			show_recipes(body,page,habitat,keys)
			if table:
				button(body,"请同行异兽收集材料",&"station_commission")
				if not habitat.assigned.is_empty():
					var delay: int = maxi(0,ceili((float(habitat.assigned.ready)-life.minute)/15.0))
					text(body,"协作 %s · %s" % [habitat.assigned.kind,("剩余 %d 刻" % delay if delay > 0 else "到储箱旁领取")],15,MINT)
				button(body,"离开手作台",&"resume",true)
			else:
				text(body,"石斧、石镐和防雨扎带要到 3D 手作台制作。",15,SUBTLE)
				valley_nav(body)
		&"site_bed":
			header(body,"铺盖",life.condition())
			button(body,"小憩",&"station_rest")
			button(body,"睡一觉",&"station_sleep")
			button(body,"起身",&"resume",true)
		&"site_fire":
			header(body,"灶火",life.stamp())
			show_recipes(body,page,habitat,["meal"])
			button(body,"进食",&"life_eat")
			button(body,"离开灶火",&"resume",true)
		&"site_kiln":
			header(body,"土炉",work.status())
			if not work.job.is_empty():
				var gauge := ProgressBar.new()
				gauge.custom_minimum_size.y = 19
				gauge.value = work.batch_progress()*100.0
				body.add_child(gauge)
			show_recipes(body,page,habitat,WorkshopItems.KILN)
			button(body,"离开土炉",&"resume",true)
		&"site_box":
			header(body,"储箱","每次存取至多 4 份")
			var slots := GridContainer.new()
			slots.columns = 1 if portrait else 2
			body.add_child(slots)
			for i in range(Life.MATERIALS.size()):
				button(slots,"存入 "+Life.MATERIALS[i],StringName("station_put_"+str(i)))
				button(slots,"取出 %s · %d" % [Life.MATERIALS[i],work.cache[i]],StringName("station_take_"+str(i)))
			button(body,"领取伙伴作业产物",&"station_claim")
			button(body,"合上储箱",&"resume",true)

func show_recipes(body: VBoxContainer, page: StringName, habitat: RefCounted, keys: Array) -> void:
	var selected: String = workshop_selection.get(page,keys.front())
	var arrangement: BoxContainer = VBoxContainer.new() if portrait else HBoxContainer.new()
	arrangement.add_theme_constant_override("separation",14)
	body.add_child(arrangement)
	var list := GridContainer.new()
	list.columns = 2
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arrangement.add_child(list)
	for key: String in keys:
		var item := WorkshopItems.detail(key,habitat)
		button(list,item[0],StringName("recipe_"+key),key == selected)
		buttons.back().icon = Palette.icon(WorkshopItems.icon(key))
		buttons.back().expand_icon = true
		buttons.back().add_theme_constant_override("icon_max_width",19)
	var plate := PanelContainer.new()
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.add_theme_stylebox_override("panel",card(Color("#101f24"),Color("#615741"),9))
	arrangement.add_child(plate)
	var detail := VBoxContainer.new()
	plate.add_child(detail)
	var data := WorkshopItems.detail(selected,habitat)
	var heading := HBoxContainer.new()
	detail.add_child(heading)
	WorkshopItems.preview(heading,selected)
	var overview := VBoxContainer.new()
	overview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(overview)
	text(overview,data[0],24,MINT,true)
	text(overview,data[1],15,SUBTLE)
	text(overview,data[2],14,SUBTLE)
	var materials := text(detail,"",15,MINT)
	var quantity: SpinBox
	var stock := WorkshopItems.stock(habitat)
	var commit := StringName("station_"+selected if page == &"site_kiln" else "station_make_"+selected)
	if selected in ["seal","meal"]:
		quantity = SpinBox.new()
		var row := HBoxContainer.new()
		detail.add_child(row)
		text(row,"数量",15,SUBTLE)
		quantity.min_value = 1
		quantity.max_value = 5
		quantity.value = workshop_quantity
		row.add_child(quantity)
	else:
		workshop_quantity = 1
	button(detail,"出炉" if selected == "collect" else ("封炉" if selected in ["char","iron"] else "开始制作"),commit,true)
	var submit: Button = buttons.back()
	var refresh_materials := func(amount: float) -> void:
		workshop_quantity = int(amount)
		var requirements: Array[String] = []
		var sufficient := true
		for material in data[3]:
			var needed: int = int(data[3][material])*int(amount)
			var owned: int = int(stock[material])
			requirements.append("%s %d/%d" % [material,owned,needed])
			sufficient = sufficient and owned >= needed
		var problem: String = habitat.production_problem(selected,int(amount))
		materials.text = "　".join(requirements)
		if not problem.is_empty() and sufficient:
			materials.text += ("\n" if not materials.text.is_empty() else "")+problem
		materials.modulate = Color.WHITE if sufficient else Color("#f8a17f")
		submit.disabled = not sufficient or not problem.is_empty()
	if is_instance_valid(quantity):
		quantity.value_changed.connect(refresh_materials)
	refresh_materials.call(workshop_quantity)

func craft_button(body: Container, key: String, recipe: Dictionary, life: Life) -> void:
	var needs: Array[String] = []
	for i in range(recipe.cost.size()):
		if int(recipe.cost[i]) > 0:
			needs.append("%s %d" % [Life.MATERIALS[i],recipe.cost[i]])
	button(body,recipe.name+" · "+("已有" if life.gear.has(key) else " ".join(needs)),StringName("station_make_"+key))
	buttons.back().tooltip_text = recipe.description
	if portrait:
		buttons.back().add_theme_font_size_override("font_size",13)

func show_life(body: VBoxContainer, life: Life, goal: bool, tactics: Field, has_workshop: bool) -> void:
	header(body,life.profile.name+"的行囊",life.stamp())
	text(body,life.condition(),17,MINT)
	var supplies: Array[String] = []
	for i in range(Life.MATERIALS.size()):
		supplies.append("%s %d" % [Life.MATERIALS[i],life.inventory[i]])
	supplies.append("烤莓团 %d" % life.meals)
	text(body,"  ·  ".join(supplies),15,PAPER)
	var recipes := Life.RECIPES.duplicate()
	if tactics != null:
		recipes.merge(Life.FIELD_RECIPES)
	var equipment: Array[String] = []
	for key in life.gear:
		if recipes.has(key) and not (key == "staff" and life.gear.has("reinforced")):
			equipment.append(recipes[key].name)
	text(body,"装备 · "+("空手" if equipment.is_empty() else "、".join(equipment)),15,SUBTLE)
	divider(body)
	var recipe_grid := GridContainer.new()
	recipe_grid.columns = 2
	recipe_grid.add_theme_constant_override("h_separation",7)
	body.add_child(recipe_grid)
	for key in recipes:
		var recipe: Dictionary = recipes[key]
		var requirements: Array[String] = []
		for i in range(recipe.cost.size()):
			if recipe.cost[i] > 0:
				requirements.append("%s%d" % [Life.MATERIALS[i],recipe.cost[i]])
		var owned: bool = life.gear.has(key)
		var costs := " ".join(requirements)
		button(recipe_grid,recipe.name+"  ·  "+("已装备" if owned else costs),StringName("life_make_"+key))
		buttons.back().tooltip_text = recipe.description
		buttons.back().clip_text = false
		if portrait:
			buttons.back().add_theme_font_size_override("font_size",14)
	var actions_grid := GridContainer.new()
	actions_grid.columns = 3
	actions_grid.add_theme_constant_override("h_separation",7)
	body.add_child(actions_grid)
	button(actions_grid,"进食",&"life_eat")
	button(actions_grid,"小憩",&"life_rest")
	button(actions_grid,"睡眠",&"life_sleep")
	button(actions_grid,"扎营",&"life_camp")
	button(actions_grid,"旅行手记",&"trail")
	button(actions_grid,"隐藏指引" if goal else "显示指引",&"life_goal")
	if has_workshop:
		button(body,"工坊与伙伴分工",&"life_workshop")
	button(body,"继续旅行",&"resume",true)

func show_workshop(body: VBoxContainer, frontier: RefCounted) -> void:
	header(body,"工坊","石镐开矿，营火砌炉。封炉后可去探索，也可在火边休息。")
	text(body,frontier.status(),16,MINT)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",7)
	body.add_child(grid)
	for pair in [
		["绑制石镐","pick","枝木 2、砾石 2"],
		["砌炉与储箱","build","枝木 2、砾石 2。在营火旁搭建"],
		["封炉制炭","char","枝木 2，丹鬃驳随行时 1"],
		["起炉炼铁","iron","铁矿 3、木炭 1。白泽随行时铁矿 2"],
		["取出产物","collect","在土炉旁取出已加工完成的材料"],
		["嵌铁枪头 · U","pike","熟铁 2，须有行木杖"],
		["敲制铁弹 · Y","sharp","熟铁 1 制四枚，须有藤索"],
		["搭遮雨炉棚","roof","熟铁 1、枝木 3。需发现四处地域"]
	]:
		button(grid,pair[0],StringName("life_work_"+pair[1]))
		buttons.back().tooltip_text = pair[2]
	if frontier.at_workshop():
		var storage := GridContainer.new()
		storage.columns = 2
		body.add_child(storage)
		for i in range(Life.MATERIALS.size()):
			button(storage,"存 "+Life.MATERIALS[i]+" ≤4",StringName("life_work_put_"+str(i)))
			button(storage,"取 %s · 存量 %d" % [Life.MATERIALS[i],frontier.cache[i]],StringName("life_work_take_"+str(i)))
	var ally: int = frontier.support()
	text(body,"同行支援 · "+frontier.ROLES[ally] if ally >= 0 else "让异兽同行并靠近你，即可得到它的支援。",15,BRASS)
	for role in frontier.ROLES:
		text(body,role,14,SUBTLE)
	button(body,"返回行囊",&"life",true)

func show_trail(body: VBoxContainer, life: Life, tactics: Field) -> void:
	header(body,"旅行手记","已发现 %d 处地域 · 绘出走过的路" % life.discoveries.size())
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation",12)
	body.add_child(middle)
	var atlas := TrailMap.new()
	atlas.points = life.trail
	atlas.discoveries = life.discoveries
	atlas.font = sound_font
	var last: Vector2 = life.last_point
	atlas.now = last if last != Vector2.INF else Vector2(0,18)
	atlas.custom_minimum_size = Vector2(140,300)
	middle.add_child(atlas)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(222,300)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(scroll)
	var records := VBoxContainer.new()
	records.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(records)
	if tactics != null:
		text(records,"山行观察",16,BRASS)
		if tactics.evidence.is_empty():
			text(records,"Z 远望异兽，E 调查兽迹。",14,SUBTLE)
		for species in range(Field.HINTS.size()):
			if tactics.known(species):
				text(records,Field.HINTS[species],14,MINT)
		divider(records)
	var notes := life.entries.duplicate()
	notes.reverse()
	for note in notes:
		text(records,note,14,PAPER)
	mark_field = field(body,"写下此地的见闻",48)
	var controls := HBoxContainer.new()
	body.add_child(controls)
	button(controls,"记在此处",&"life_mark",true)
	button(controls,"返回行囊",&"life")

func trail_note() -> String:
	return mark_field.text.strip_edges()

func dismiss() -> void:
	current = &""
	view.hide()

func show_roster(body: VBoxContainer, data: Dictionary) -> void:
	header(body,"同行手札","实地观察 %d / 6   ·   灵果 %d" % [data.count,data.fruit])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",6)
	body.add_child(grid)
	for species in data.entries.size():
		button(grid,"%d  %s" % [species+1,data.entries[species]],StringName("roster_%d" % species),species == data.selected)
		buttons.back().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text(body,data.title+(("   ·   当前指令 "+String(data.order)) if data.owned else ""),23,BRASS,true)
	if data.owned:
		text(body,data.use,17,PAPER)
		text(body,"观察已完成" if data.observed else data.clue,16,SUBTLE)
		var controls := HBoxContainer.new()
		controls.add_theme_constant_override("separation",8)
		body.add_child(controls)
		if not data.active:
			button(controls,"召为同行",&"roster_deploy",true)
		button(controls,"改为"+String(data.next_order),&"roster_order")
		if not data.observed:
			button(controls,"取消追踪" if data.tracked else "追踪观察",&"roster_track")
		elif not data.trained:
			if data.at_fire and data.fruit > 0:
				button(controls,"训练护卫 · 1 灵果",&"roster_train",true)
			else:
				text(body,"到已点亮的驿火，用 1 灵果训练护卫。",16,SUBTLE)
		text(body,"协战会主动出招。随行保留 F 指令。护卫只在你受威胁时出招。",15,SUBTLE)
	else:
		text(body,data.clue,17,SUBTLE)
	button(body,"返回旅程  ·  G",&"resume")
	text(body,"按 1–6 直接召出已结契的伙伴。",15,SUBTLE)

func feedback(message: String) -> void:
	if is_instance_valid(feedback_label):
		feedback_label.text = message
		feedback_label.visible = not message.is_empty()
		call_deferred("fit_page")

func set_shade(cover: bool) -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0,0.57,1.0])
	if not cover:
		gradient.colors = PackedColorArray([Color(INK,0.44),Color(INK,0.31),Color(INK,0.56)])
	elif portrait:
		gradient.colors = PackedColorArray([Color(INK,0.07),Color(INK,0.30),Color(INK,0.99)])
	else:
		gradient.colors = PackedColorArray([Color(INK,0.97),Color(INK,0.56),Color(INK,0.03)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2.DOWN if portrait else Vector2.RIGHT
	shade.texture = texture

func header(body: VBoxContainer, title: String, subtitle: String) -> void:
	text(body,title,36,PAPER,true)
	if not subtitle.is_empty():
		text(body,subtitle,15,SUBTLE)
	divider(body)

func divider(body: VBoxContainer) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",8)
	body.add_child(line)
	line.add_child(Palette.emblem(&"mark",15))
	var rule := ColorRect.new()
	rule.color = Color(BRASS,0.49)
	rule.custom_minimum_size = Vector2(0,1)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(rule)
	var motif := Ornament.new()
	motif.custom_minimum_size = Vector2(88,20)
	line.add_child(motif)

func stat_tile(parent: Container, caption: String, amount: String, glyph: StringName) -> void:
	var tile := PanelContainer.new()
	tile.add_theme_stylebox_override("panel",Palette.plate(Color("#203b38"),Color(BRASS,0.23),8,9,5))
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(tile)
	var line := HBoxContainer.new()
	tile.add_child(line)
	line.add_child(Palette.emblem(glyph,20))
	var title := text(line,caption,15,SUBTLE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var value := text(line,amount,19,PAPER)
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	value.custom_minimum_size.x = 38
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func text(body: Container, value: String, font_size: int, color: Color, heading := false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font",title_font if heading else sound_font)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(label)
	return label

func button(body: Container, value: String, key: StringName, primary := false) -> void:
	var control := Button.new()
	control.text = value
	control.alignment = HORIZONTAL_ALIGNMENT_LEFT
	control.custom_minimum_size.y = 39 if portrait else 36
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.add_theme_font_size_override("font_size",16 if portrait else 17)
	control.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	control.tooltip_text = value
	var glyph: StringName = {
		&"continue":&"pin",&"new":&"traveler",&"tutorial":&"book",&"practice":&"sword",&"guide":&"book",
		&"settings":&"gear",&"life":&"bag",&"equipment":&"sword",&"craft":&"tool",&"construction":&"camp",
		&"workshop":&"tool",&"roster":&"beast",&"journal":&"book",&"trail":&"pin",&"resume":&"back",&"back":&"back"
	}.get(key,&"")
	if glyph != &"":
		control.icon = Palette.icon(glyph)
		control.expand_icon = true
		control.add_theme_constant_override("icon_max_width",18)
	if primary:
		Palette.primary(control)
	control.pressed.connect(func() -> void: action_requested.emit(key))
	body.add_child(control)
	buttons.append(control)
	actions[key] = control

func card(fill: Color, edge: Color, padding: int) -> StyleBoxFlat:
	return Palette.plate(fill,edge,7,padding+3,roundi(padding*0.73))

func key_hints(parent: Control, content: String) -> void:
	var line := KeyHints.new()
	line.font_size = 16
	parent.add_child(line)
	line.set_hint(content,PAPER)
