extends SceneTree

const Hud = preload("res://hud.gd")

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var hud := Hud.new()
	root.add_child(hud)
	hud.build(false)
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
	hud.status.text = "R  下鞍"
	hud.update_context(0.1,false,false,true,false)
	expect(hud.party.is_visible_in_tree() and hud.status.is_visible_in_tree(),"mount gives priority to partner and dismount")
	hud.reveal()
	hud.update_context(0.1,false,false,false,false)
	expect(hud.resources.is_visible_in_tree() and hud.area.is_visible_in_tree(),"manual reveal restores supplies and navigation")
	hud.update_context(9.0,false,false,false,true)
	expect(not hud.resources.is_visible_in_tree() and hud.area.is_visible_in_tree(),"tracking keeps navigation after manual reveal expires")
	hud.show_target("手作台","E 使用",-1)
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
	expect(not hud.toast.is_visible_in_tree() and not hud.target.is_visible_in_tree(),
		"the bond beat keeps the toast and the target card off the name card")
	hud.set_state(&"camp")
	hud.update_context(0.1,false,false,false,false)
	expect(hud.resources.is_visible_in_tree() and hud.party.is_visible_in_tree(),
		"standing at a workbench raises supplies and partner")
	hud.set_state(&"travel")
	hud.update_context(0.1,false,false,false,false)
	expect(not hud.resources.is_visible_in_tree() and not hud.party.is_visible_in_tree(),
		"leaving the camp drops them again")
	hud.status.text = "F  尾火   2.0 秒     R  上鞍"
	hud.update_context(0.1,false,false,false,false)
	expect(hud.status.text.contains("R  上鞍"),"a ride prompt is never folded into F1 状态")
	hud.show_toast("续程已保存")
	# Promo capture happens mid-travel, not during the bond beat; leaving the
	# state on the beat would test a sequence that cannot occur in play.
	hud.set_state(&"travel")
	hud.show_target("烛尾狐","R 上鞍",0.5)
	hud.promo = true
	hud.update_context(0.1,false,false,false,false)
	expect(hud.target.is_visible_in_tree() and not hud.area.is_visible_in_tree() \
		and not hud.party.is_visible_in_tree() and not hud.toast.is_visible_in_tree(),
		"promo output keeps only the target card")
	print("CONTEXT HUD %d/%d" % [checks-failures,checks])
	quit(1 if failures > 0 else 0)

func expect(ok: bool, name: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ")+name)
	failures += int(not ok)
