extends RefCounted
## Drives a separate capture slot through the same menus and movement as a player.

const Land = preload("res://landscape.gd")
const ROUTE := [
	["wait",1.5],["key",KEY_J],["wait",1.5],
	["gather","0-0"],["wait",1.2],["gather","0-1"],["wait",1.2],
	["page",&"life"],["wait",1.5],["click",&"life_make_staff"],["wait",2.3],["click",&"resume"],
	["gather","0-2"],["wait",1.0],["gather","0-3"],["wait",1.0],
	["walk",Land.START],["page",&"life"],["wait",1.0],
	["click",&"life_make_lantern"],["wait",1.4],["click",&"life_sleep"],["wait",1.4],
	["click",&"life_sleep"],["wait",1.7],["click",&"resume"],["key",KEY_L],["wait",2.2],
	["key",KEY_X],["wait",1.0],["walk",Vector3(-2.5,0,13.0)],["wait",1.5],
	["page",&"life"],["click",&"trail"],["wait",1.5],["note","从驿火渡出发。今夜山径有风，火光照亮归路。"],
	["wait",3.0],["click",&"life"],["click",&"resume"],["walk",Land.START],["page",&"life"],
	["click",&"life_sleep"],["wait",1.2],["click",&"resume"],["wait",2.0],["key",KEY_F5],
	["wait",1.5],["fox",0],["wait",2.2],["finish",0]
]

var elapsed := 0.0
var clock := 0.0
var phase := 0
var last_menu: StringName
var fox_state := 0
var captured: Dictionary = {}
var verify := false

func update(game: Node3D, delta: float) -> Vector3:
	if game.preparing_camera:
		return Vector3.ZERO
	if game.pages.current in [&"title",&"confirm",&"create"]:
		menu(game,delta)
		return Vector3.ZERO
	elapsed += delta
	clock += delta
	if not verify and clock < 0.15:
		return Vector3.ZERO
	var step: Array = route_steps()[phase]
	match step[0]:
		"wait":
			if clock >= float(step[1]):
				next(game,"")
		"key":
			key(game,int(step[1]))
			if step[1] == KEY_L and not game.life.daylight_lamp:
				fail(game,"行灯没有点亮")
				return Vector3.ZERO
			next(game,"key_%s" % OS.get_keycode_string(step[1]))
		"page":
			if step[1] == &"life":
				key(game,KEY_I)
			else:
				game.open_page(step[1])
			next(game,"page_"+String(step[1]))
		"click":
			click(game,step[1])
			if step[1] == &"life_make_staff" and not game.life.gear.has("staff"):
				fail(game,"行木杖没有制成")
				return Vector3.ZERO
			next(game,"click_"+String(step[1]))
		"walk":
			return walk(game,step[1],1.0)
		"gather":
			for spot in game.life.nodes:
				if spot.id != step[1]:
					continue
				var near: Dictionary = game.life.nearby_resource(game.player.position)
				if near.get("id","") == spot.id:
					key(game,KEY_C)
					if not game.life.picked.has(spot.id):
						fail(game,"采集失败 "+spot.id)
						return Vector3.ZERO
					next(game,"gather_"+spot.id)
					return Vector3.ZERO
				return walk(game,spot.at,0.35)
		"note":
			game.pages.mark_field.text = step[1]
			click(game,&"life_mark")
			next(game,"marked")
		"fox":
			return fox(game)
		"finish":
			print("WORLD LIFE CAPTURE PASS equipment=",game.life.gear.keys()," day=",game.life.day()+1,
				" entries=",game.life.entries.size()," route=",game.life.trail.size()," party=",game.party.keys())
			game.get_tree().quit()
		_:
			return extra_step(game,step)
	if clock > 18.0 and step[0] != "fox":
		fail(game,"行程停在 "+str(step))
	return Vector3.ZERO

func route_steps() -> Array:
	return ROUTE

func extra_step(_game: Node3D, _step: Array) -> Vector3:
	return Vector3.ZERO

func menu(game: Node3D, delta: float) -> void:
	var page: StringName = game.pages.current
	if last_menu != page:
		last_menu = page
		clock = 0
	clock += delta
	if page == &"title" and clock > 1.4:
		click(game,&"new")
	elif page == &"confirm":
		click(game,&"restart")
	elif page == &"create":
		if clock > 0.4 and clock < 0.4+delta:
			game.pages.name_field.text = "青禾"
			for choice in {"hair":1,"eyes":2,"face":1,"coat":1}:
				game.pages.creator_options[choice].select(1 if choice != "eyes" else 2)
				game.pages.creator_choice(1 if choice != "eyes" else 2,choice)
			snapshot(game,"creator")
		if clock > 3.8:
			click(game,&"create_begin")

func walk(game: Node3D, destination: Vector3, radius: float) -> Vector3:
	var toward: Vector3 = destination-game.player.position
	toward.y = 0
	if toward.length() <= radius:
		if route_steps()[phase][0] == "walk":
			next(game,"arrived")
		return Vector3.ZERO
	if clock > 16.0:
		fail(game,"行走被阻 "+str(destination))
	return toward.normalized()*minf(1.0,toward.length()*0.75)

func fox(game: Node3D) -> Vector3:
	var wild = null
	for beast in game.beasts:
		if beast.id == 0:
			wild = beast
			break
	if game.party.has(0):
		if clock < 1.8:
			return Vector3.ZERO
		if game.mounted:
			snapshot(game,"mounted")
			if clock > 4.0:
				next(game,"fox_mounted")
			return Vector3(0.1,0,-0.8)
		var plan: Dictionary = game.boarding_plan(true)
		if not plan.has("problem"):
			if not game.boarding():
				key(game,KEY_R)
			return Vector3.ZERO
		if clock > 21.0:
			fail(game,"结契成功，骑乘未完成")
			return Vector3.ZERO
		if is_instance_valid(game.companion):
			var seat: Vector3 = game.companion.position+game.companion.global_basis.x*1.25
			return walk_fox(game,seat,0.30)
		return Vector3.ZERO
	if not is_instance_valid(wild) or game.paused or clock > 42.0:
		fail(game,"烛尾狐结契未完成")
		return Vector3.ZERO
	var distance: float = game.player.position.distance_to(wild.position)
	if distance > 2.25:
		return walk_fox(game,wild.position,1.9)
	var aim: Vector3 = wild.position-game.player.position
	if game.combat.staff_age < 0.0 and aim.length() > 0.1:
		game.player.rotation.y = game.heading(aim)
	if wild.hp <= game.Beast.HEALTH[0]*0.43:
		if game.Interactions.bond_problem(game).is_empty():
			key(game,KEY_E)
			clock = 0.0
			snapshot(game,"bond")
	elif wild.windup > 0.0 and wild.windup < 0.14:
		key(game,KEY_SPACE)
	elif game.attack_cd <= 0.0 and wild.move_age < 0:
		key(game,KEY_J)
	return Vector3.ZERO

func walk_fox(game: Node3D, destination: Vector3, radius: float) -> Vector3:
	var toward: Vector3 = destination-game.player.position
	toward.y = 0
	return toward.normalized()*0.68 if toward.length() > radius else Vector3.ZERO

func key(game: Node3D, code: int) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.physical_keycode = code
	game._input(event)

func click(game: Node3D, action: StringName) -> void:
	if not game.pages.actions.has(action):
		fail(game,"页面入口缺少 "+String(action))
		return
	game.pages.actions[action].pressed.emit()

func next(game: Node3D, name: String) -> void:
	if not name.is_empty():
		print("WORLD LIFE STEP frame=%d %.2fs %s" % [Engine.get_process_frames(),elapsed,name])
		if name in ["click_life_make_staff","key_L","marked"]:
			snapshot(game,name)
	clock = 0.0
	phase += 1

func snapshot(game: Node3D, key_name: String) -> void:
	if captured.has(key_name) or DisplayServer.get_name() == "headless":
		return
	captured[key_name] = true
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--world-capture-frames="):
			screenshot(game,argument.trim_prefix("--world-capture-frames=")+"/"+key_name+".png")
			break

func screenshot(game: Node3D, target: String) -> void:
	await RenderingServer.frame_post_draw
	var picture: Image = game.get_viewport().get_texture().get_image()
	picture.save_png(target)

func fail(game: Node3D, message: String) -> void:
	push_error("WORLD LIFE CAPTURE FAIL %.2fs %s" % [elapsed,message])
	game.get_tree().quit(1)
