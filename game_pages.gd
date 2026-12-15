extends CanvasLayer

const TitleChoice = preload("res://ui/title_choice.gd")
const TITLE_GOLD = preload("res://assets/ui/title_gold.gdshader")
const KeyHints = preload("res://ui/key_hints.gd")

signal action_requested(action: StringName)
signal volume_changed(value: float)
signal fullscreen_changed(enabled: bool)

const Life = preload("res://world_life.gd")
const Field = preload("res://field_tactics.gd")
const Creator = preload("res://ui/traveler_creator.gd")
const TrailMap = preload("res://world_trail.gd")
const Palette = preload("res://ui/shanhai_skin.gd")
const Ornament = preload("res://ui/shanhai_ornament.gd")
const PAPER := Palette.PAPER
const BRASS := Palette.GOLD
const SUBTLE := Palette.MUTED
const INK := Palette.INK
const MINT := Palette.JADE
const GUIDE := [
	["行走与环视","WASD 移动，Shift 疾行。← → 转镜头。右键锁定鼠标后移动鼠标环视，再按右键释放。"],
	["杖击与闪避","J 或左键杖击，Space 闪避。看清起手与落点。"],
	["结契与骑乘","E 使用契印或驿火，R 从异兽侧面上下鞍。"],
	["伙伴与手札","G 同行手札，Q 快速换伴，V 切换指令。F 伙伴技，T 喂灵果，F5 存档。"],
]

var view: Control
var shade: TextureRect
var anchor: MarginContainer
var sound_font: Font
var title_font: Font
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
var creator: Creator
var name_field: LineEdit
var mark_field: LineEdit

const WorkshopItems = preload("res://workshop_items.gd")
const QuantityStepper = preload("res://ui/quantity_stepper.gd")
var workshop_selection := {}
var workshop_quantity := 1
var recipe_grid: GridContainer
var roster_controls: GridContainer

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
	var same_page := current == page and is_instance_valid(anchor)
	var previous_scroll := scroll.scroll_vertical if same_page else 0
	var focused_action: StringName
	if same_page:
		focused_action = actions.find_key(view.get_viewport().gui_get_focus_owner()) if actions.values().has(view.get_viewport().gui_get_focus_owner()) else &""
	current = page
	actions.clear()
	buttons.clear()
	recipe_grid = null
	roster_controls = null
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
	panel.add_theme_stylebox_override("panel",Palette.plate(Color.TRANSPARENT,Color.TRANSPARENT,0,10,7) if cover else Palette.panel(19,14))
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
	body.add_theme_constant_override("separation",(10 if portrait else 14) if cover else 7)
	scroll.add_child(body)
	anchor.resized.connect(fit_page)
	match page:
		&"title":
			cover_heading(body)
			if not portrait:
				divider(body)
			var saved := bool(data.get("saved",false))
			if saved:
				button(body,"继续旅程", &"continue",true)
			button(body,"开始新旅程",&"new",not saved)
			button(body,"自定义旅人",&"customize")
			button(body,"操作指南",&"guide")
			button(body,"设置",&"settings")
			if not OS.has_feature("web"):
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
			if not OS.has_feature("web"):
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
				if data.get("world_life",false):
					text(body,"回到最近驿火，生命回满，契印补至至少 3 枚。饱足与体力至少回到 %d 和 %d，伤势降至至多 %d，经过 %d 分钟。" % [Life.RETRY_SATIETY,Life.RETRY_ENERGY,Life.RETRY_WOUND,Life.RETRY_MINUTES],15,SUBTLE)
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
			button(body,"取消，返回",&"back")
			button(body,"确认开始新旅程",&"restart")
		&"guide":
			header(body,"操作指南","键盘与鼠标")
			for item in GUIDE:
				text(body,item[0],17,BRASS)
				key_hints(body,item[1])
			key_hints(body,"F1 展开状态 · F2 显隐开篇提示")
			if not OS.has_feature("web"):
				button(body,"专项试战 · 裂碑狰",&"practice")
			if bool(data.get("world_life",false)):
				text(body,"旅行与生存",17,BRASS)
				key_hints(body,"C 采集，I 行囊，X 进食，L 行灯。到驿火或营地休息，打开旅行手记查看足迹。")
				if data.get("tactics") != null:
					key_hints(body,"B 换武器，J 杖击或投石，H 按住格挡，Z 观察。")
				if data.get("habitat") != null:
					key_hints(body,"O 装备，K 建设，M 旅行手记。靠近铺盖、工作台、土炉或储箱按 E。")
				elif data.get("frontier") != null:
					key_hints(body,"I → 工坊。持带枪头的行杖按 U，持藤索按 Y 切换铁弹。")
			button(body,"返回",&"back",true)
		&"journal":
			header(body,"异兽图鉴",String(data.get("progress","")))
			show_beast_book(body,data.get("discovered",[]))
			var traces: Array = data.get("traces",[])
			if not traces.is_empty():
				text(body,"兽迹 %d / 12" % traces.size(),16,BRASS)
				text(body," · ".join(traces),16,SUBTLE)
			button(body,"返回",&"back",true)
		&"roster":
			show_roster(body,data.get("roster",{}))
		&"settings":
			header(body,"设置","音量与显示")
			var volume_readout := HBoxContainer.new()
			body.add_child(volume_readout)
			text(volume_readout,"主音量",18,PAPER).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var percent := text(volume_readout,"",17,BRASS)
			percent.autowrap_mode = TextServer.AUTOWRAP_OFF
			percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			var volume := HSlider.new()
			volume.max_value = 100.0
			volume.step = 1.0
			volume.value = float(data.get("volume",100.0))
			volume.custom_minimum_size.y = 28
			percent.text = "%d%%" % roundi(volume.value)
			volume.tooltip_text = "主音量"
			volume.value_changed.connect(func(value: float) -> void:
				percent.text = "%d%%" % roundi(value)
				volume_changed.emit(value))
			body.add_child(volume)
			var fullscreen := CheckButton.new()
			fullscreen.text = "全屏显示"
			fullscreen.button_pressed = bool(data.get("fullscreen",false))
			fullscreen.add_theme_font_override("font",sound_font)
			fullscreen.add_theme_font_size_override("font_size",18)
			fullscreen.toggled.connect(func(enabled: bool) -> void: fullscreen_changed.emit(enabled))
			body.add_child(fullscreen)
			button(body,"返回",&"back")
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
	if actions.has(focused_action) and not actions[focused_action].disabled:
		actions[focused_action].grab_focus()
	elif page == &"settings":
		body.find_children("*","HSlider",true,false)[0].grab_focus()
	elif page == &"create":
		name_field.grab_focus()
	elif not buttons.is_empty():
		var first := int(data.roster.selected) if page == &"roster" else 0
		for offset in buttons.size():
			var candidate := buttons[(first+offset)%buttons.size()]
			if not candidate.disabled:
				candidate.grab_focus()
				break
	if same_page:
		scroll.set_deferred("scroll_vertical",previous_scroll)

func fit_page() -> void:
	if not is_instance_valid(scroll) or not is_instance_valid(anchor) or not is_instance_valid(menu_body):
		return
	var available := view.size
	if available.x <= 0.0 or available.y <= 0.0:
		available = get_viewport().get_visible_rect().size
	if current == &"create" and is_instance_valid(creator):
		creator.vertical = portrait or available.x < 850.0
		creator.frame.custom_minimum_size = Vector2(300,328) if creator.vertical else Vector2(430,clampf(available.y-266.0,300.0,655.0))
		var width := minf(1230.0,available.x-(47.0 if portrait else 108.0))
		scroll.custom_minimum_size = Vector2(maxf(335.0,width),minf(menu_body.get_combined_minimum_size().y,maxf(220.0,available.y-101.0)))
		return
	var narrow := portrait or available.x < 740.0
	var compact := current in [&"settings",&"confirm",&"pause",&"site_bed"]
	var desired := 360.0 if current == &"title" else (450.0 if compact else (468.0 if narrow else 634.0))
	scroll.custom_minimum_size.x = maxf(240.0,minf(desired,available.x-(70.0 if narrow else 132.0)))
	if is_instance_valid(recipe_grid):
		recipe_grid.columns = 2 if scroll.custom_minimum_size.x < 420.0 else 4
	if is_instance_valid(roster_controls):
		roster_controls.columns = 1 if scroll.custom_minimum_size.x < 400.0 else 2
	scroll.custom_minimum_size.y = minf(menu_body.get_combined_minimum_size().y,maxf(160.0,available.y-108.0))

const BookSpecies = preload("res://beast.gd")
const BOOK_FORMS := ["","听风鹿","裂锦狰","丹驯狡","",""]
const BOOK_IMAGES = [preload("res://assets/codex_beasts/0.png"),preload("res://assets/codex_beasts/1.png"),preload("res://assets/codex_beasts/2.png"),preload("res://assets/codex_beasts/3.png"),preload("res://assets/codex_beasts/4.png"),preload("res://assets/codex_beasts/5.png")]

func show_beast_book(body: VBoxContainer, entries: Array) -> void:
	var spread := BoxContainer.new()
	spread.vertical = portrait or view.size.x < 740
	spread.add_theme_constant_override("separation",16)
	body.add_child(spread)
	var index := GridContainer.new()
	index.columns = 2 if spread.vertical else 1
	index.custom_minimum_size.x = 160
	spread.add_child(index)
	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spread.add_child(detail)
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size.y = 166 if spread.vertical else 228
	detail.add_child(art)
	var heading := text(detail,"",23,BRASS,true)
	var story := text(detail,"",17,PAPER)
	story.custom_minimum_size.y = 58
	var first := -1
	var group := ButtonGroup.new()
	for k in mini(6,entries.size()):
		var known := String(entries[k]).begins_with(BookSpecies.NAMES[k])
		var tab := Button.new()
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.text = BookSpecies.NAMES[k] if known else "未发现"
		tab.disabled = not known
		tab.icon = BOOK_IMAGES[k] if known else Palette.icon(&"beast")
		tab.expand_icon = true
		tab.add_theme_constant_override("icon_max_width",48 if known and not spread.vertical else 20)
		tab.custom_minimum_size.y = 46
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.toggle_mode = true
		tab.button_group = group
		tab.add_theme_stylebox_override("pressed",Palette.plate(Color("#31574b"),BRASS,6,10,6))
		tab.add_theme_color_override("font_pressed_color",BRASS)
		index.add_child(tab)
		if known:
			var select_entry := func() -> void:
				art.texture = BOOK_IMAGES[k]
				heading.text = BookSpecies.NAMES[k]+"   "+BookSpecies.TITLES[k]
				if not BOOK_FORMS[k].is_empty(): heading.text += "  ·  "+BOOK_FORMS[k]
				heading.add_theme_color_override("font_color",BookSpecies.COLORS[k])
				story.text = BookSpecies.LORE[k]
			tab.pressed.connect(select_entry)
			if first < 0:
				buttons.append(tab)
				first = k
				tab.button_pressed = true
				select_entry.call()
	if first < 0:
		art.hide()
		heading.text = "初入山海"
		story.text = "靠近野外的异兽，就能在这里查看它的形貌和来历。"

func show_creator(body: VBoxContainer, profile: Dictionary) -> void:
	profile_values = Life.normalize_profile(profile)
	var heading := HBoxContainer.new()
	body.add_child(heading)
	var title := text(heading,"创建旅人",38,PAPER,true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var location := text(heading,"山海驭兽录  /  驿火渡",15,BRASS)
	location.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	location.autowrap_mode = TextServer.AUTOWRAP_OFF
	divider(body)
	creator = Creator.new()
	body.add_child(creator)
	creator.build(profile_values,portrait or view.size.x < 850.0)
	name_field = creator.name_field
	var footer := HBoxContainer.new()
	body.add_child(footer)
	button(footer,"返回",&"create_cancel")
	actions[&"create_cancel"].size_flags_horizontal = Control.SIZE_FILL
	actions[&"create_cancel"].custom_minimum_size.x = 94
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(gap)
	button(footer,"启程",&"create_begin",true)
	actions[&"create_begin"].size_flags_horizontal = Control.SIZE_FILL
	actions[&"create_begin"].custom_minimum_size.x = 144

func creator_choice(index: int, key: String) -> void:
	creator.choose(index,key)

func creator_profile() -> Dictionary:
	var result := profile_values.duplicate()
	result["name"] = name_field.text
	return Life.normalize_profile(result)

func field(body: VBoxContainer, placeholder: String, limit: int) -> LineEdit:
	var input := LineEdit.new()
	input.placeholder_text = placeholder
	input.max_length = limit
	input.custom_minimum_size.y = 39
	input.add_theme_font_override("font",sound_font)
	input.add_theme_font_size_override("font_size",17)
	body.add_child(input)
	return input

func valley_nav(body: VBoxContainer) -> void:
	var tabs := GridContainer.new()
	tabs.columns = 3
	body.add_child(tabs)
	for item in [["行囊","life"],["装备","equipment"],["随身制作","craft"],["建设","construction"],["异兽","roster"],["手记","trail"]]:
		if current != StringName(item[1]):
			button(tabs,item[0],StringName(item[1]))
		else:
			var selected := Button.new()
			selected.text = item[0]
			selected.alignment = HORIZONTAL_ALIGNMENT_LEFT
			selected.theme_type_variation = &"SelectedButton"
			selected.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			selected.focus_mode = Control.FOCUS_NONE
			selected.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tabs.add_child(selected)
	body.move_child(tabs,mini(3,body.get_child_count()-1))
	button(body,"返回世界",&"resume")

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
			stocks.add_theme_constant_override("h_separation",10)
			stocks.add_theme_constant_override("v_separation",8)
			body.add_child(stocks)
			for i in range(Life.MATERIALS.size()):
				stat_tile(stocks,Life.MATERIALS[i],str(life.inventory[i]),[&"wood",&"stone",&"herb",&"fruit"][i])
			text(body,"芦纤 %d　松脂 %d　烤莓团 %d" % [habitat.reeds,habitat.resin,life.meals],16,SUBTLE)
			text(body,"铁矿 %d　木炭 %d　熟铁 %d　铁弹 %d" % [work.ores,work.charcoal,work.iron,work.sharp],16,SUBTLE)
			if habitat.shale > 0 or habitat.quartz > 0:
				text(body,"风页岩 %d　石英 %d" % [habitat.shale,habitat.quartz],16,SUBTLE)
			eat_button(body,life,true)
			button(body,"隐藏章节指引" if data.goal_visible else "显示章节指引",&"life_goal")
			valley_nav(body)
		&"equipment":
			header(body,"旅人装备",field.weapon_name())
			var equipment := {"staff":"行木杖","sling":"藤索","bracer":"藤木护臂","cloak":"御寒斗篷","lantern":"行灯","axe":"石斧","pick":"石镐","pike":"嵌铁枪头","oilcloth":"防雨扎带","carry_frame":"驮材架","pike_collar":"稳枪箍"}
			for gear in equipment:
				if life.gear.has(gear) and gear in ["staff","sling"]:
					button(body,("已持用 " if field.weapon == gear else "装备 ")+equipment[gear],StringName("station_equip_"+gear))
					if field.weapon == gear:
						buttons.back().theme_type_variation = &"SelectedButton"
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
			header(body,"工作台" if table else "随身制作",life.stamp())
			var keys: Array = WorkshopItems.FIELD.duplicate()
			if table:
				keys.append_array(WorkshopItems.BENCH)
			show_recipes(body,page,habitat,keys)
			if table:
				button(body,"请同行异兽收集材料",&"station_commission")
				if not habitat.assigned.is_empty():
					var delay: int = maxi(0,ceili((float(habitat.assigned.ready)-life.minute)/15.0))
					text(body,"协作 %s · %s" % [habitat.assigned.kind,("剩余 %d 刻" % delay if delay > 0 else "到储箱旁领取")],15,MINT)
				button(body,"离开工作台",&"resume")
			else:
				valley_nav(body)
		&"site_bed":
			header(body,"铺盖",life.condition())
			text(body,"小憩消耗 5 饱足，睡眠消耗 24 饱足。饱足不足时，恢复减少。",15,SUBTLE)
			button(body,"小憩",&"station_rest",true)
			button(body,"睡一觉",&"station_sleep")
			button(body,"起身",&"resume")
		&"site_fire":
			header(body,"灶火",life.stamp())
			show_recipes(body,page,habitat,["meal"])
			eat_button(body,life)
			button(body,"离开灶火",&"resume")
		&"site_kiln":
			header(body,"土炉",work.status())
			if not work.job.is_empty():
				var gauge := ProgressBar.new()
				gauge.custom_minimum_size.y = 19
				gauge.value = work.batch_progress()*100.0
				body.add_child(gauge)
			show_recipes(body,page,habitat,WorkshopItems.KILN)
			button(body,"离开土炉",&"resume")
		&"site_box":
			header(body,"储箱","每次存取至多 4 份")
			var slots := GridContainer.new()
			slots.columns = 1 if portrait else 2
			body.add_child(slots)
			storage_buttons(slots,life,work,"station_")
			button(body,"领取伙伴作业产物",&"station_claim")
			button(body,"合上储箱",&"resume")

func show_recipes(body: VBoxContainer, page: StringName, habitat: RefCounted, keys: Array) -> void:
	var selected: String = workshop_selection.get(page,keys.front())
	if keys.size() > 1:
		recipe_grid = GridContainer.new()
		body.add_child(recipe_grid)
		for key: String in keys:
			var item := WorkshopItems.detail(key,habitat)
			button(recipe_grid,item[0],StringName("recipe_"+key))
			if key == selected:
				buttons.back().theme_type_variation = &"SelectedButton"
			buttons.back().icon = Palette.icon(WorkshopItems.icon(key))
			buttons.back().expand_icon = true
			buttons.back().add_theme_constant_override("icon_max_width",18)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel",Palette.panel(12,7))
	body.add_child(plate)
	var detail := VBoxContainer.new()
	plate.add_child(detail)
	var data := WorkshopItems.detail(selected,habitat)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation",13)
	detail.add_child(heading)
	WorkshopItems.preview(heading,selected,142 if page == &"site_fire" and not portrait else 108)
	var overview := VBoxContainer.new()
	overview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(overview)
	text(overview,data[0],25,PAPER,true)
	text(overview,String(data[1]).trim_suffix(" · 需营火") if selected == "meal" else data[1],16,SUBTLE)
	text(overview,data[2],14,BRASS)
	var cost_labels := {}
	var stock := WorkshopItems.stock(habitat)
	if not data[3].is_empty():
		var costs := GridContainer.new()
		costs.columns = 2
		detail.add_child(costs)
		for material in data[3]:
			var label := text(costs,"",15,MINT)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cost_labels[material] = label
	var quantity: QuantityStepper
	var commit := StringName("station_"+selected if page == &"site_kiln" else "station_make_"+selected)
	if selected in ["seal","meal"]:
		var row := HBoxContainer.new()
		detail.add_child(row)
		var caption := text(row,"制作数量",15,SUBTLE)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		quantity = QuantityStepper.new()
		quantity.value = workshop_quantity
		row.add_child(quantity)
	else:
		workshop_quantity = 1
	var status := text(detail,"",15,Palette.ALERT)
	button(detail,"出炉" if selected == "collect" else ("封炉" if selected in ["char","iron"] else "开始制作"),commit,true)
	var submit: Button = buttons.back()
	var refresh_materials := func(amount: int) -> void:
		workshop_quantity = amount
		var sufficient := true
		for material in data[3]:
			var needed: int = int(data[3][material])*amount
			var owned: int = int(stock[material])
			var enough := owned >= needed
			var label: Label = cost_labels[material]
			var caption: String = {"木":"枝木","石":"砾石"}.get(material,material)
			label.text = "%s  %d / %d  ·  %s" % [caption,owned,needed,"充足" if enough else "缺 %d" % (needed-owned)]
			label.add_theme_color_override("font_color",MINT if enough else Palette.ALERT)
			sufficient = sufficient and enough
		var problem: String = habitat.production_problem(selected,amount)
		if problem.begins_with("缺少"):
			problem = "材料不足"
		status.text = problem
		status.visible = not problem.is_empty()
		submit.disabled = not sufficient or not problem.is_empty()
		submit.tooltip_text = problem
		call_deferred("fit_page")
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
	body.add_child(grid)
	var life: Life = frontier.host.life
	var batch_ready: bool = not frontier.job.is_empty() and frontier.batch_progress() >= 1.0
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
		var key: String = pair[1]
		var reason := workshop_problem(frontier,life,key)
		button(grid,pair[0],StringName("life_work_"+key),reason.is_empty() and (key == "collect" or (key == "char" and not batch_ready)))
		buttons.back().disabled = not reason.is_empty()
		buttons.back().tooltip_text = pair[2] if reason.is_empty() else reason
	if frontier.at_workshop():
		var storage := GridContainer.new()
		storage.columns = 2
		body.add_child(storage)
		storage_buttons(storage,life,frontier,"life_work_")
	var ally: int = frontier.support()
	text(body,"同行支援 · "+frontier.ROLES[ally] if ally >= 0 else "让异兽同行并靠近你，即可得到它的支援。",15,BRASS)
	button(body,"返回行囊",&"life")
	buttons.back().theme_type_variation = &"QuietButton"
	for index in frontier.ROLES.size():
		if index != ally:
			text(body,frontier.ROLES[index],14,SUBTLE)

func storage_buttons(grid: GridContainer, life: Life, frontier: RefCounted, prefix: String) -> void:
	for i in Life.MATERIALS.size():
		var material: String = Life.MATERIALS[i]
		button(grid,"存入 %s · 持有 %d" % [material,life.inventory[i]],StringName(prefix+"put_"+str(i)))
		buttons.back().disabled = life.inventory[i] <= 0
		buttons.back().tooltip_text = "身上没有"+material if buttons.back().disabled else "每次最多存入 4 份"
		button(grid,"取出 %s · 存量 %d" % [material,frontier.cache[i]],StringName(prefix+"take_"+str(i)))
		buttons.back().disabled = frontier.cache[i] <= 0
		buttons.back().tooltip_text = "储箱没有"+material if buttons.back().disabled else "每次最多取出 4 份"

func workshop_problem(frontier: RefCounted, life: Life, key: String) -> String:
	if life.blocked(frontier.host):
		return "离开战斗并下鞍后再操作。"
	match key:
		"pick":
			if life.gear.has("pick"):
				return "已有石镐。"
		"build":
			if not frontier.job.is_empty() or frontier.cache != [0,0,0,0]:
				return "迁炉前先出炉并取空储箱。"
			if frontier.at_workshop():
				return "已在炉边。"
			if not life.shelter(frontier.host):
				return "先扎营，或到已点亮的驿火旁。"
		_:
			if not frontier.at_workshop():
				return "回到土炉旁操作。"
			if frontier.host.habitat != null:
				return frontier.host.habitat.production_problem(key,1)
			return ""
	return "需要枝木 2、砾石 2。" if life.inventory[0] < 2 or life.inventory[1] < 2 else ""

func eat_button(body: Container, life: Life, primary := false) -> void:
	button(body,"进食",&"life_eat",primary)
	var reason := ""
	if life.satiety >= 98.0:
		reason = "现在已经吃饱了。"
	elif life.meals <= 0 and life.inventory[3] <= 0:
		reason = "需要烤莓团或浆果。"
	if not reason.is_empty():
		buttons.back().disabled = true
		buttons.back().tooltip_text = reason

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
		button(grid,"%d  %s" % [species+1,data.entries[species]],StringName("roster_%d" % species))
		if species == data.selected and data.owned:
			var chosen: Button = buttons.back()
			chosen.icon = BOOK_IMAGES[species]
			chosen.expand_icon = true
			chosen.add_theme_constant_override("icon_max_width",42)
		if species == data.selected:
			buttons.back().theme_type_variation = &"SelectedButton"
		buttons.back().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text(body,data.title+(("   ·   当前指令 "+String(data.order)) if data.owned else ""),23,BRASS,true)
	if data.owned:
		text(body,data.use,17,PAPER)
		text(body,"观察已完成" if data.observed else data.clue,16,SUBTLE)
		var controls := GridContainer.new()
		roster_controls = controls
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
	var portrait_cover := cover and portrait
	if portrait_cover:
		# Keep the traveler lit above the stacked portrait navigation.
		gradient.offsets = PackedFloat32Array([0.0,0.57,1.0])
		gradient.colors = PackedColorArray([Color(INK,0.07),Color(INK,0.30),Color(INK,0.99)])
	elif cover:
		# Keep the subtitle legible over sunlit ground; stop at 45%.
		gradient.set_color(0,Color("#0c1b20",0.96))
		gradient.set_color(1,Color("#0c1b20",0.0))
		for index in range(1,33):
			var t := float(index)/32.0
			gradient.add_point(t*0.45,Color("#0c1b20",0.96*(1.0-smoothstep(0.35,1.0,t))))
	else:
		gradient.offsets = PackedFloat32Array([0.0,0.57,1.0])
		gradient.colors = PackedColorArray([Color(INK,0.44),Color(INK,0.31),Color(INK,0.56)])
	var texture := GradientTexture2D.new()
	texture.width = 1 if portrait_cover else 512
	texture.height = 512 if portrait_cover else 1
	texture.gradient = gradient
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2.DOWN if portrait_cover else Vector2.RIGHT
	shade.texture = texture

func cover_heading(body: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	body.add_child(row)
	var seal := Palette.emblem(&"summit",40)
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(seal)
	var title := text(row,"山海驭兽录",56,Color.WHITE,true)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.add_theme_color_override("font_outline_color",Color("#3c2818"))
	title.add_theme_constant_override("outline_size",3)
	var gilding := ShaderMaterial.new()
	gilding.shader = TITLE_GOLD
	title.material = gilding
	title.resized.connect(func() -> void: gilding.set_shader_parameter("line_height",title.size.y))
	var subtitle := text(body,"踏入青丘暮谷，与山海异兽同行",17,Color("#f1ddba"))
	var tracked := FontVariation.new()
	tracked.base_font = sound_font
	tracked.spacing_glyph = 3
	subtitle.add_theme_font_override("font",tracked)
	subtitle.add_theme_color_override("font_outline_color",Color("#392519"))
	subtitle.add_theme_constant_override("outline_size",1)
	for heading: Label in [title,subtitle]:
		heading.add_theme_color_override("font_shadow_color",Color("#22160f",0.95))
		heading.add_theme_constant_override("shadow_offset_y",3 if heading == title else 2)
		heading.add_theme_constant_override("shadow_outline_size",3)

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
	tile.add_theme_stylebox_override("panel",Palette.panel(12,8))
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(tile)
	var line := HBoxContainer.new()
	tile.add_child(line)
	line.add_child(Palette.emblem(glyph,26))
	var title := text(line,caption,17,PAPER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var value := text(line,amount,21,BRASS)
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
	var control: Button = TitleChoice.new() if current == &"title" else Button.new()
	control.text = value
	control.alignment = HORIZONTAL_ALIGNMENT_LEFT
	control.custom_minimum_size.y = 48 if current == &"title" and not portrait else (39 if portrait else 36)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.add_theme_font_size_override("font_size",20 if current == &"title" else (16 if portrait else 17))
	control.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	control.tooltip_text = value
	var glyph: StringName = {
		&"customize":&"traveler",&"quit":&"back",&"continue":&"pin",&"new":&"traveler",&"tutorial":&"book",&"practice":&"sword",&"guide":&"book",
		&"settings":&"gear",&"life":&"bag",&"equipment":&"sword",&"craft":&"tool",&"construction":&"camp",
		&"workshop":&"tool",&"roster":&"beast",&"journal":&"book",&"trail":&"pin",&"resume":&"back",&"back":&"back"
	}.get(key,&"")
	if glyph != &"":
		control.icon = Palette.icon(glyph)
		control.expand_icon = true
		control.add_theme_constant_override("icon_max_width",18)
	if primary and current != &"title":
		Palette.primary(control)
	elif key in [&"resume",&"back",&"create_cancel",&"title"]:
		control.theme_type_variation = &"QuietButton"
	control.pressed.connect(func() -> void: action_requested.emit(key))
	body.add_child(control)
	buttons.append(control)
	actions[key] = control

func key_hints(parent: Control, content: String) -> void:
	var line := KeyHints.new()
	line.font_size = 16
	parent.add_child(line)
	line.set_hint(content,PAPER)
