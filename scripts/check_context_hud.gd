extends SceneTree

const Hud = preload("res://hud.gd")

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if root.size.x < root.size.y:
		root.content_scale_size = Vector2i(540,960) # Match the live --portrait HUD.
	var hud := Hud.new()
	root.add_child(hud)
	hud.build(root.size.x < root.size.y)
	hud.add_survival_readout()
	hud.area.text = "丹穴火林"
	hud.objective.text = "点亮驿火"
	hud.health.value = 100
	hud.update_context(0.1,false,false,false,false)
	expect(hud.area.is_visible_in_tree(),"entering a region shows the route")
	hud.update_context(8.0,false,false,false,false)
	expect(not hud.area.is_visible_in_tree() and not hud.party.is_visible_in_tree(),"quiet travel clears passive panels")
	hud.update_context(0.1,true,false,false,false)
	expect(hud.health.is_visible_in_tree() and hud.party.is_visible_in_tree(),"combat raises health and partner")
	hud.update_context(5.0,false,true,false,false)
	expect(hud.survival.is_visible_in_tree() and not hud.health.is_visible_in_tree(),"weather or injury raises only survival context")
	hud.set_mount_controls("烛尾狐驭兽技","下鞍","")
	hud.update_context(0.1,false,false,true,false)
	expect(hud.party.is_visible_in_tree() and hud.ride_hints.is_visible_in_tree(),"mount gives priority to partner and dismount")
	hud.reveal()
	hud.update_context(0.1,false,false,false,false)
	expect(hud.resources.is_visible_in_tree() and hud.area.is_visible_in_tree(),"manual reveal restores supplies and navigation")
	hud.update_context(9.0,false,false,false,true)
	expect(not hud.resources.is_visible_in_tree() and hud.area.is_visible_in_tree(),"tracking keeps navigation after manual reveal expires")
	hud.show_target("工作台","E 使用",-1)
	expect(hud.target.is_visible_in_tree() and not hud.target_hp.is_visible_in_tree(),"interaction has no health bar")
	hud.set_state(&"combat")
	hud.update_context(0.1,true,true,false,false)
	expect(hud.health.is_visible_in_tree() and not hud.survival.is_visible_in_tree(),
		"a fight keeps the health bar but drops the survival numbers")
	hud.update_context(5.0,false,false,false,false)
	hud.set_state(&"bond")
	hud.update_context(0.1,false,false,false,false)
	expect(not hud.survival.is_visible_in_tree() and not hud.party.is_visible_in_tree(),
		"the bond beat leaves the name card the only busy element")
	hud.show_toast("骑乘 · 烛尾狐")
	hud.show_target("烛尾狐","R 上鞍",0.5)
	hud.update_context(0.1,false,false,false,false)
	expect(not hud.toast_panel.is_visible_in_tree() and not hud.target.is_visible_in_tree(),
		"the bond beat keeps the toast and the target card off the name card")
	hud.set_state(&"camp")
	hud.update_context(0.1,false,false,false,false)
	expect(hud.resources.is_visible_in_tree() and hud.party.is_visible_in_tree(),
		"standing at a workbench raises supplies and partner")
	hud.set_state(&"travel")
	hud.update_context(0.1,false,false,false,false)
	expect(not hud.resources.is_visible_in_tree() and not hud.party.is_visible_in_tree(),
		"leaving the camp drops them again")
	hud.set_mount_controls("尾火 · 2 秒","上鞍","")
	hud.update_context(0.1,false,false,false,false)
	expect(has_keys(hud.ride_hints,["F","R"]),"a ride prompt is never folded into F1 状态")
	hud.show_toast("续程已保存")
	# Promo capture happens mid-travel, not during the bond beat; leaving the
	# state on the beat would test a sequence that cannot occur in play.
	hud.set_state(&"travel")
	hud.show_target("烛尾狐","R 上鞍",0.5)
	hud.promo = true
	hud.update_context(0.1,false,false,false,false)
	expect(hud.target.is_visible_in_tree() and not hud.area.is_visible_in_tree() \
		and not hud.party.is_visible_in_tree() and not hud.toast_panel.is_visible_in_tree(),
		"promo output keeps only the target card")
	hud.promo = false
	hud.set_state(&"ride")
	hud.health.value = 57
	hud.set_partner(0)
	hud.party.text = "烛尾狐  Lv.24\n羁绊 123"
	hud.set_mount_controls("尾火 · 2 秒","下鞍","")
	hud.set_status_shortcuts(true,false,true)
	hud.set_condition([66,49,14],"初秋 · 逆风 · 夜",2,true,"行木杖 · B 换武 · Z 观察")
	hud.show_opening("WASD 移动 · 右键转镜头 · E 交互")
	hud.reveal()
	hud.show_target("烛尾狐","左键 / J 杖击 · 空格闪避",0.45)
	var receipt := "南岸秘宝 · 石英 +2\n高阶兽迹 · 白泽蹄印指向建木天门前的无字碑"
	hud.show_toast(receipt)
	hud.show_exploration({"hint":"F 湖心共鸣","state":&"READY"},true)
	hud.show_terrain("水深湍急，需骑乘【鉴渊旋龟】渡湖")
	hud.update_context(0.1,true,true,true,false)
	for frame in range(8):
		await process_frame
	expect(has_keys(hud.tip,["左键","J","空格"]) and has_keys(hud.camera_help,["F1","I"]),
		"combat and status use the shared keycaps")
	expect(has_keys(hud.lesson_controls,["WASD","右键","E"]),"every lesson input uses a keycap")
	expect(hud.condition_panel.get_parent() == hud.ride_hints.get_parent() and
		not hud.condition_panel.get_global_rect().intersects(hud.ride_hints.get_global_rect()),
		"riding actions and condition have separate space in one column")
	var bottom: Array[Control] = [hud.panel_of(hud.party),hud.target_panel,hud.panel_of(hud.right_stack)]
	var safe := true
	for i in bottom.size():
		safe = safe and root.get_visible_rect().grow(-12.0).encloses(bottom[i].get_global_rect())
		for j in range(i+1,bottom.size()):
			safe = safe and not bottom[i].get_global_rect().intersects(bottom[j].get_global_rect())
	expect(safe,"bottom panels fit without overlap at "+str(root.size))
	var candidate := hud.clear_prompt_position(hud.target_panel.get_rect().get_center(),Vector2(125,31))
	expect(candidate.is_finite() and not hud.overlaps_hud(Rect2(candidate,Vector2(125,31))),
		"projected interaction finds a free position when its anchor overlaps HUD")
	expect(hud.toast.is_visible_in_tree() and hud.toast.text == receipt and hud.toast.get_line_count() == 2
		and hud.terrain_hint.is_visible_in_tree()
		and hud.toast_panel.get_global_rect().end.y < hud.target_panel.get_global_rect().position.y,
		"a two-line pickup receipt and terrain warning have independent upper and lower slots")
	expect(hud.explore_hint.is_visible_in_tree() and hud.tip.get_global_rect().end.y <= hud.explore_hint.get_global_rect().position.y
		and hud.explore_hint.get_global_rect().end.y <= hud.terrain_hint.get_global_rect().position.y,
		"combat, exploration and terrain prompts stack without overlap")
	hud.show_exploration({"hint":"","state":&"NONE"},false)
	hud.show_target("","",-1)
	hud.show_toast("")
	expect(hud.terrain_hint.is_visible_in_tree() and not hud.toast_panel.visible and not hud.target.visible,
		"terrain survives an expired receipt without a target")
	hud.show_toast("图鉴发现 · 鉴渊旋龟")
	hud.show_terrain("")
	expect(not hud.target_panel.visible and hud.toast.is_visible_in_tree(),"leaving the terrain keeps the discovery receipt")
	print("CONTEXT HUD %d/%d" % [checks-failures,checks])
	quit(1 if failures > 0 else 0)

func expect(ok: bool, name: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ")+name)
	failures += int(not ok)

func has_keys(container: Control, keys: Array[String]) -> bool:
	var found: Array[String] = []
	for group in container.get_children():
		for cap in group.get_children():
			if cap is PanelContainer:
				found.append(cap.get_child(0).text)
	for key in keys:
		if not found.has(key):
			return false
	return true
