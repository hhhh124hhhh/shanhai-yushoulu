extends Node3D

const L = preload("res://landscape.gd")
const F = preload("res://forms.gd")
const Beast = preload("res://beast.gd")
const Traveler = preload("res://traveler.gd")
const Hud = preload("res://hud.gd")
const Demo = preload("res://showcase.gd")
const Score = preload("res://score.gd")
const Routes = preload("res://valley_routes.gd")
const SPAWNS = [
	Vector3(-2,0,3),Vector3(-15,0,-8),Vector3(-28,0,-32),Vector3(14,0,-40),
	Vector3(25,0,-51),Vector3(34,0,-62),Vector3(-25,0,-59),Vector3(32,0,-78),
	Vector3(0,0,-92),Vector3(-13,0,-105),Vector3(14,0,-105)
]
const SPECIES = [0,0,0,0,1,1,1,2,2,2,2]
const SKILLS = ["烛火旋","风枝回响","玄岩崩"]
const SAVE = "user://journey-v03.json"
const DEMO_SAVE = "user://showcase-v03.json"

var player: Traveler
var hud: Hud
var camera: Camera3D
var showcase: Demo
var beasts: Array[Beast] = []
var companion: Beast
var target: Beast
var orbs: Array[Node3D]
var effects: Array[Dictionary] = []
var party := {}
var seen := {}
var claimed := {}
var seals := {0:true}
var active := -1
var mounted := false
var hp := 100.0
var fruit := 4
var tokens := 6
var checkpoint := 0
var victory := false
var paused := false
var cinematic := false
var demo_mode := false
var portrait := false
var t := 0.0
var attack_cd := 0.0
var skill_cd := 0.0
var dodge_cd := 0.0
var dodge_time := 0.0
var dodge_dir := Vector3.ZERO
var invuln := 0.0
var action := 0.0
var toast_time := 0.0
var focus_time := 0.0
var yaw := 0.0
var pitch := 0.29
var camera_distance := 7.5
var velocity := Vector3.ZERO
var capture_on := false
var voices: Array[AudioStreamPlayer3D] = []
var voice_index := 0
var tones := {}
var mount_time := 0.0
var mount_origin := Vector3.ZERO
var presentation_yaw := 0.0
var footstep_time := 0.0
var bond_settle := 0.0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	demo_mode = "--showcase" in args
	portrait = "--portrait" in args
	if portrait:
		get_tree().root.content_scale_size = Vector2i(540,960)
	orbs = L.make(self)
	Routes.build(self)
	player = Traveler.new()
	add_child(player)
	player.build()
	player.position = L.grounded(L.START)
	player.rotation.y = 0
	hud = Hud.new()
	add_child(hud)
	hud.build(portrait)
	hud.continue_button.pressed.connect(toggle_pause)
	hud.save_button.pressed.connect(save_game)
	hud.quit_button.pressed.connect(exit_game)
	camera = Camera3D.new()
	camera.fov = 51 if portrait else 56
	camera.far = 280
	add_child(camera)
	camera.current = true
	if DisplayServer.get_name() != "headless":
		for i in range(8):
			var voice := AudioStreamPlayer3D.new()
			voice.unit_size = 11.0
			voice.volume_db = -5.0
			add_child(voice)
			voices.append(voice)
		prepare_audio()
		Score.play(self)
	if not demo_mode:
		load_game()
	spawn_world()
	set_companion(active)
	update_camera(0.0,true)
	if demo_mode:
		showcase = Demo.new()
		showcase.start(self)
	else:
		if party.is_empty():
			notify("WASD 沿山径前行 · Tab 查看手札",5.0)
		else:
			notify("旅程继续 · "+Beast.NAMES[active],3.0)

func spawn_world() -> void:
	for i in range(SPAWNS.size()):
		if claimed.has(i):
			continue
		var beast := Beast.new()
		add_child(beast)
		beast.build(SPECIES[i])
		beast.id = i
		beast.seen = seen.has(beast.kind)
		beast.home = L.grounded(SPAWNS[i])
		beast.position = beast.home
		beast.rotation.y = 2.15 if i == 0 else i*1.7
		beasts.append(beast)

func _input(event: InputEvent) -> void:
	if demo_mode:
		return
	if event is InputEventMouseMotion and capture_on and not paused:
		yaw -= event.relative.x*0.004
		pitch = clampf(pitch+event.relative.y*0.003,0.05,0.92)
	if event is InputEventMouseButton and event.pressed and not paused:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			capture_on = not capture_on
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture_on else Input.MOUSE_MODE_VISIBLE
		if event.button_index == MOUSE_BUTTON_LEFT:
			strike()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_ESCAPE,KEY_TAB]:
			toggle_pause()
		if event.physical_keycode == KEY_F5:
			save_game()
		if event.physical_keycode == KEY_F9 and not paused:
			cinematic = not cinematic
		if paused:
			return
		match event.physical_keycode:
			KEY_E: interact()
			KEY_F: skill()
			KEY_R: ride()
			KEY_T: feed()
			KEY_Q: cycle()
			KEY_SPACE: dodge()
			KEY_J: strike()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(player) and not demo_mode:
		save_game(false)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or paused:
		return
	t += delta
	attack_cd = maxf(0,attack_cd-delta)
	skill_cd = maxf(0,skill_cd-delta)
	dodge_cd = maxf(0,dodge_cd-delta)
	dodge_time = maxf(0,dodge_time-delta)
	invuln = maxf(0,invuln-delta)
	action = maxf(0,action-delta*3.8)
	toast_time = maxf(0,toast_time-delta)
	focus_time = maxf(0,focus_time-delta)
	bond_settle = maxf(0,bond_settle-delta)
	var direction := Vector3.ZERO
	var sprint := Input.is_physical_key_pressed(KEY_SHIFT)
	if demo_mode:
		direction = showcase.update(delta)
		sprint = true
	else:
		var turn := float(Input.is_physical_key_pressed(KEY_LEFT))-float(Input.is_physical_key_pressed(KEY_RIGHT))
		yaw += turn*delta*2.0
		var local := Vector3(
			float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,
			float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
		direction = local.normalized().rotated(Vector3.UP,yaw)
	if dodge_time > 0:
		direction = dodge_dir
	var speed := 5.9 if sprint else 3.9
	if mounted:
		speed = [11.4,14.6,10.2][active] if sprint else [8.0,9.7,7.4][active]
		if mount_time < 0.42:
			speed *= smoothstep(0.12,0.42,mount_time)
	var in_wind := Routes.in_crosswind(player.position)
	if in_wind and not (mounted and active == 1):
		speed *= 0.57
		direction = direction.lerp(Vector3.LEFT,direction.length()*0.18)
	if dodge_time > 0:
		speed = 14.5
	velocity = velocity.lerp(direction*speed,1.0-exp(-delta*13.0))
	if direction.length_squared() > 0.01:
		player.rotation.y = lerp_angle(player.rotation.y,heading(direction),1.0-exp(-delta*13.0))
	var next := player.position+velocity*delta
	next.x = clampf(next.x,-53,53)
	next.z = clampf(next.z,-119,38)
	next = Routes.constrain(player.position,next,mounted and active == 0)
	var floor_pos := L.grounded(next)
	player.position = floor_pos
	if is_instance_valid(companion):
		update_companion(delta,floor_pos)
	player.animate(delta,velocity.length(),mounted,action,clampf(mount_time/0.42,0,1))
	if not mounted:
		mount_time = 0.0
	footstep_time -= delta
	if velocity.length() > 1.6 and footstep_time <= 0.0:
		footstep_time = 0.38 if mounted else 0.29
		play_sound("hoof" if mounted else "foot",floor_pos)
	update_wild(delta,floor_pos)
	update_camera(delta)
	update_effects(delta)
	update_hud()
	for i in range(orbs.size()):
		orbs[i].position.y = 1.82+sin(t*2.3+i)*0.29
		orbs[i].rotation.y = t*0.65
		orbs[i].scale = Vector3.ONE*(1.2 if seals.has(i) else 0.63)

func heading(direction: Vector3) -> float:
	return atan2(-direction.x,-direction.z)

func update_camera(delta: float, instant := false) -> void:
	var look := player.position+Vector3(0,0.87 if mounted else 1.18,0)
	if is_instance_valid(target) and demo_mode and focus_time > 0:
		look = look.lerp(target.position+Vector3(0,1.7,0),0.52)
	var distance := camera_distance+(0.70 if mounted else 0.0)
	var orbit := Vector3(0,sin(pitch)*distance+1.1,cos(pitch)*distance).rotated(Vector3.UP,yaw)
	var desired := look+orbit
	desired.y = maxf(desired.y,L.elevation(desired.x,desired.z)+1.1)
	var blend := 1.0 if instant else 1.0-exp(-delta*9.0)
	camera.position = camera.position.lerp(desired,blend)
	if camera.position.distance_squared_to(look) > 0.01:
		camera.look_at(look)
	camera.fov = lerpf(camera.fov,(51.0 if portrait else 56.0)+(6.0 if mounted else 0.0),blend)

func update_companion(delta: float, floor_pos: Vector3) -> void:
	if mounted:
		mount_time += delta
		var blend := smoothstep(0.0,0.34,mount_time)
		var angular_change := angle_difference(presentation_yaw,player.rotation.y)
		companion.position = mount_origin.lerp(floor_pos,blend)
		companion.bank = lerpf(companion.bank,clampf(angular_change*1.45,-0.23,0.23),1.0-exp(-delta*9.0))
		companion.rotation.y = player.rotation.y
		presentation_yaw = player.rotation.y
		companion.moving = velocity.length()
		var ahead := floor_pos+Vector3.FORWARD.rotated(Vector3.UP,player.rotation.y)*0.9
		companion.slope = lerpf(companion.slope,atan2(L.elevation(ahead.x,ahead.z)-floor_pos.y,0.9),1.0-exp(-delta*9.0))
		companion.animate(delta)
		var seat := companion.seat()
		player.position.y = lerpf(floor_pos.y,seat.y,blend)+sin(PI*blend)*0.55
		player.set_saddle_offset((seat-floor_pos).rotated(Vector3.UP,-player.rotation.y)*blend,companion.slope*blend,companion.bank*blend)
		return
	else:
		player.set_saddle_offset(Vector3.ZERO,0.0,0.0)
		companion.bank = lerpf(companion.bank,0.0,delta*8.0)
		companion.slope = lerpf(companion.slope,0.0,delta*8.0)
		var behind := L.grounded(floor_pos+Vector3(2.1,0,1.3).rotated(Vector3.UP,player.rotation.y))
		var d := companion.position.distance_to(behind)
		companion.moving = 0.0
		if d > 0.45 and bond_settle <= 0.0:
			var v := behind-companion.position
			companion.moving = minf(10,d*3.7)
			companion.position = L.grounded(companion.position.move_toward(behind,delta*companion.moving))
			companion.rotation.y = lerp_angle(companion.rotation.y,heading(v),delta*7.0)
		companion.animate(delta)

func update_wild(delta: float, floor_pos: Vector3) -> void:
	target = null
	var closest := 12.0
	for beast in beasts:
		var d := floor_pos.distance_to(beast.position)
		if d < closest:
			target = beast
			closest = d
		if d < 9 and not beast.seen:
			beast.seen = true
			if not seen.has(beast.kind):
				seen[beast.kind] = true
				notify("图鉴发现 · "+Beast.NAMES[beast.kind])
		beast.cooldown = maxf(0,beast.cooldown-delta)
		beast.recovery = maxf(0,beast.recovery-delta)
		beast.ember_mark = maxf(0,beast.ember_mark-delta)
		var aggro: bool = d < (14.0 if beast.kind == 2 else 11.0) and (beast.kind == 2 or beast.hp < Beast.HEALTH[beast.kind]-1)
		if beast.windup > 0:
			beast.windup -= delta
			beast.moving = 0
			if beast.windup <= 0:
				beast.lunge = 1
				beast.recovery = 1.85 if beast.kind == 0 else 1.10
				beast.cooldown = 2.2 if beast.kind == 2 else 2.9
				effect(beast.position,Color("#e67a69"),3.0 if beast.kind != 2 else 4.0,0.42)
				play_sound("beat",beast.position)
				if d < (4.1 if beast.kind == 2 else 3.1) and invuln <= 0:
					hp -= 22 if beast.kind == 2 else 13
					invuln = 0.48
					if hp <= 0:
						retreat()
		elif aggro:
			var v := floor_pos-beast.position
			beast.rotation.y = lerp_angle(beast.rotation.y,heading(v),delta*7)
			beast.moving = 0
			if d > 2.55:
				beast.moving = (4.0 if beast.kind == 2 else 2.35)*(0.56 if beast.ember_mark > 0 else 1.0)
				beast.position = L.grounded(beast.position.move_toward(floor_pos,beast.moving*delta))
			elif beast.cooldown <= 0:
				beast.windup = 0.72 if beast.kind == 2 else 0.89
				effect(beast.position,Color("#df6b5b"),3.0 if beast.kind != 2 else 4.0,beast.windup,false)
		else:
			var a := t*0.33+beast.id
			var roam := beast.home+Vector3(cos(a),0,sin(a))*1.8
			var v := roam-beast.position
			beast.moving = minf(v.length()*1.2,1.2)
			beast.position = L.grounded(beast.position.move_toward(roam,beast.moving*delta))
			if v.length_squared() > 0.05 and d > 6:
				beast.rotation.y = lerp_angle(beast.rotation.y,heading(v),delta*2)
		beast.animate(delta)

func strike() -> void:
	if attack_cd > 0:
		return
	attack_cd = 0.55
	action = 1.0
	var around := L.grounded(player.position)
	play_sound("strike")
	effect(around,Color("#ffce84"),2.8,0.32)
	if is_instance_valid(target) and around.distance_to(target.position) < 4.0:
		var combo := target.ember_mark > 0
		if combo:
			target.ember_mark = 0.0
			effect(target.position,Color("#ffd58c"),2.25,0.48)
			play_sound("ember",target.position)
			notify("击破余烬 · 追击",1.3)
		damage(target,(24.0 if mounted else 21.0)+(13.0 if combo else 0.0))

func skill() -> void:
	if not is_instance_valid(companion) or skill_cd > 0:
		return
	if not is_instance_valid(target) or L.grounded(player.position).distance_to(target.position) > 10:
		notify("靠近异兽，再唤伙伴出招。")
		return
	var enemy := target
	var record: Dictionary = party[active]
	skill_cd = [3.0,3.8,4.5][active]
	companion.lunge = 1
	companion.rotation.y = heading(enemy.position-companion.position)
	if not mounted:
		companion.position = L.grounded(enemy.position.move_toward(companion.position,1.95))
	effect(enemy.position,Beast.COLORS[active],4.1,0.63)
	effect(companion.position,Beast.COLORS[active],2.4,0.37)
	projectile(companion.position+Vector3.UP*1.1,enemy.position+Vector3.UP*1.05,Beast.COLORS[active],0.26)
	play_sound(["ember","wind","beat"][active],enemy.position)
	var hint: String = [" · 杖击引爆余烬"," · 恢复旅人体力"," · 打断蓄力"][active]
	notify(SKILLS[active]+hint,1.6)
	if active == 0:
		enemy.ember_mark = 2.4
	if active == 1:
		hp = minf(100,hp+12)
	if active == 2:
		enemy.windup = 0
		enemy.cooldown = 1.3
	damage(enemy,[29.0,25.0,41.0][active]+float(record.level-1)*7.0)
	gain_xp(active,1)

func damage(enemy: Beast, amount: float) -> void:
	enemy.hp = maxf(0,enemy.hp-amount)
	enemy.hit = 1.0
	if enemy.hp <= 0:
		if enemy.id == 8:
			victory = true
			claimed[8] = true
			notify("归墟已定 · 从旅人到山海驭兽师",4)
		else:
			notify("异兽遁去 · 获得灵果")
		fruit += 1
		if active >= 0:
			gain_xp(active,2)
		remove_beast(enemy)

func nearby_shrine() -> int:
	for i in range(L.SHRINES.size()):
		if L.grounded(player.position).distance_to(L.grounded(L.SHRINES[i])) <= 3.8:
			return i
	return -1

func interact() -> void:
	var shrine := nearby_shrine()
	if shrine >= 0:
		attune(shrine)
		return
	attempt_bond()

func attempt_bond() -> void:
	if not is_instance_valid(target) or L.grounded(player.position).distance_to(target.position) > 7.0:
		notify("靠近异兽才能结契。")
		return
	if target.hp/Beast.HEALTH[target.kind] > 0.43:
		notify("先将异兽的体力降至四成。")
		return
	if target.kind == 0 and target.recovery <= 0.0:
		notify("等烛尾狐扑击落地，再用契印。")
		return
	if tokens <= 0:
		notify("契印耗尽，前往一处驿火补给。")
		return
	tokens -= 1
	var species := target.kind
	var point := target.position
	projectile(player.position+Vector3.UP*1.25,point+Vector3.UP*1.15,Color("#ffce82"),0.30)
	effect(point,Color("#ffce82"),4.4,0.8)
	effect(point,Beast.COLORS[species],2.5,1.05)
	play_sound("bond",point)
	if party.has(species):
		gain_xp(species,2)
	else:
		party[species] = {"level":1,"xp":0,"bond":1}
	if target.id == 8:
		victory = true
	claimed[target.id] = true
	seen[species] = true
	var first := active < 0
	var bonded := target
	if first:
		beasts.erase(bonded)
		target = null
		bonded.owned = true
		bonded.lunge = 0.0
		bonded.moving = 0.0
		bonded.windup = 0.0
		if is_instance_valid(bonded.fox):
			bonded.fox.add_tack(bonded.fox.socket)
		companion = bonded
		active = species
		bond_settle = 0.75
	else:
		remove_beast(bonded)
	notify("结契成功 · "+Beast.NAMES[species],3.6)

func remove_beast(enemy: Beast) -> void:
	beasts.erase(enemy)
	if target == enemy:
		target = null
	enemy.queue_free()

func attune(index: int) -> void:
	if index == 3 and not victory:
		notify("归墟门尚未平息 · 迎战守门裂碑狰")
		return
	checkpoint = index
	hp = 100.0
	tokens = maxi(tokens,6)
	if not seals.has(index):
		seals[index] = true
		fruit += 3
		effect(L.grounded(L.SHRINES[index]),Color("#9effda"),5.7,1.0)
		play_sound("bond")
		notify("点亮地标 · "+L.REGIONS[index])
	else:
		notify(L.REGIONS[index]+" · 体力和契印已恢复")
	save_game(false)

func retreat() -> void:
	player.position = L.grounded(L.SHRINES[checkpoint]+Vector3(0,0,4))
	hp = 100
	mounted = false
	invuln = 2.5
	tokens = maxi(tokens,3)
	notify("驿火把你唤回 · 旅程继续",3.6)

func set_companion(species: int) -> void:
	mounted = false
	if is_instance_valid(companion):
		companion.queue_free()
		companion = null
	active = species if party.has(species) else -1
	if active >= 0:
		companion = Beast.new()
		add_child(companion)
		companion.build(active,true)
		companion.position = L.grounded(player.position+Vector3(1.9,0,0.8))
		companion.rotation.y = player.rotation.y

func cycle() -> void:
	for i in range(1,4):
		var k := posmod(active+i,3)
		if party.has(k):
			if k != active:
				set_companion(k)
				notify(Beast.NAMES[k]+" · 出战")
			return

func ride() -> void:
	if active < 0:
		notify("结契后即可骑乘。")
		return
	mounted = not mounted
	mount_time = 0.0
	if mounted:
		mount_origin = companion.position
		presentation_yaw = player.rotation.y
	else:
		player.set_saddle_offset(Vector3.ZERO,0.0,0.0)
	play_sound("step")
	if mounted:
		effect(L.grounded(player.position),Beast.COLORS[active],2.8,0.52)
	notify(("骑乘 · " if mounted else "同行 · ")+Beast.NAMES[active],1.6)

func feed() -> void:
	if active < 0 or fruit <= 0:
		notify("需要出战伙伴和灵果。")
		return
	fruit -= 1
	var record: Dictionary = party[active]
	record.bond += 1
	hp = minf(100,hp+17)
	gain_xp(active,3)
	effect(companion.position,Color("#80e9bf"),2.45,0.56)
	play_sound("bond")
	notify(Beast.NAMES[active]+" · 羁绊 %d   等级 %d" % [record.bond,record.level])

func gain_xp(species: int, amount: int) -> void:
	var record: Dictionary = party[species]
	record.xp += amount
	while record.xp >= record.level*3:
		record.xp -= record.level*3
		record.level += 1

func dodge() -> void:
	if dodge_cd > 0:
		return
	dodge_cd = 0.85
	dodge_time = 0.23
	invuln = 0.35
	dodge_dir = velocity.normalized() if velocity.length() > 0.8 else Vector3.FORWARD.rotated(Vector3.UP,player.rotation.y)
	effect(L.grounded(player.position),Color("#caf4de"),1.7,0.32)
	play_sound("step")

func notify(message: String, seconds := 2.6) -> void:
	hud.show_toast(message)
	toast_time = seconds

func update_hud() -> void:
	hud.view.visible = not cinematic or paused
	if toast_time <= 0:
		hud.show_toast("")
	var here := 0
	if player.position.z < -18:
		here = 1
	if player.position.z < -39 and player.position.x > 7:
		here = 2
	if player.position.z < -79:
		here = 3
	hud.area.text = L.REGIONS[here]
	if victory and seals.has(3):
		hud.objective.text = "山海驭兽师 · 可继续探索雾谷"
	elif victory:
		hud.objective.text = "点亮归墟门，完成雾谷之旅"
	elif party.is_empty():
		hud.objective.text = "寻访烛尾狐，与它结契"
	elif not seals.has(2):
		hud.objective.text = "骑乘向东，点亮听岚台"
	else:
		hud.objective.text = "深入归墟门，挑战裂碑狰"
	if not victory or not seals.has(3):
		var destination: Vector3 = L.SHRINES[3] if victory or seals.has(2) else L.SHRINES[2]
		if party.is_empty() and is_instance_valid(target):
			destination = target.position
		elif party.is_empty():
			destination = SPAWNS[0]
		var offset := destination-player.position
		var bearings := ["北","东北","东","东南","南","西南","西","西北"]
		var direction: String = bearings[posmod(roundi(atan2(offset.x,-offset.z)/(PI/4.0)),8)]
		hud.waypoint.text = "%s   ·   %d 米" % [direction,roundi(Vector2(offset.x,offset.z).length())]
	else:
		hud.waypoint.text = "已完成雾谷之旅"
	hud.resources.text = "契印 %d   灵果 %d" % [tokens,fruit]
	hud.health.value = hp
	hud.party.text = "旅人    /    尚无异兽伙伴" if active < 0 else "%s   Lv.%d   羁绊 %d" % [Beast.NAMES[active],party[active].level,party[active].bond]
	hud.status.text = "驿火 %d / 4" % seals.size()
	if active >= 0:
		hud.status.text = ("F  %s   %.1f 秒" % [SKILLS[active],skill_cd]) if skill_cd > 0.0 else "F  %s    R  %s" % [SKILLS[active],"下鞍" if mounted else "上鞍"]
	var shrine := nearby_shrine()
	var close_target := is_instance_valid(target) and L.grounded(player.position).distance_to(target.position) < 5.0
	if shrine >= 0:
		hud.show_target(L.REGIONS[shrine],"E  点亮驿火 / 补给 / 存档",-1)
	elif not close_target and Routes.near_ember_gap(player.position):
		hud.show_target("余烬窄径","尾火可引路" if mounted and active == 0 else "烛尾狐骑乘可穿行 · 步道向东",-1)
	elif not close_target and Routes.in_crosswind(player.position):
		hud.show_target("迎风坡","听岚鹿踏风而行" if mounted and active == 1 else "侧风阻碍 · 可走西侧缓坡",-1)
	elif is_instance_valid(target):
		var ratio: float = target.hp/Beast.HEALTH[target.kind]
		var hint := "E  结契" if ratio <= 0.43 else "左键 / J  杖击   F  伙伴技"
		var title: String = Beast.NAMES[target.kind]
		if target.kind == 0 and ratio <= 0.43:
			hint = "E  趁落地结契" if target.recovery > 0.0 else "等它扑击落地"
		if target.ember_mark > 0.0:
			hint = "J  杖击引爆余烬"
			title += " · 余烬"
		if target.windup > 0:
			hint = "异兽蓄力   Space  闪避"
		hud.show_target(title,hint,ratio)
	else:
		hud.show_target("","",-1)

func toggle_pause() -> void:
	paused = not paused
	hud.modal.visible = paused
	hud.view.visible = not cinematic or paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused or not capture_on else Input.MOUSE_MODE_CAPTURED
	if paused:
		var lines := ["WASD 移动   Shift 疾行   方向键 / 右键转镜头",
			"左键 / J 杖击   Space 闪避   E 交互 / 结契",
			"F 伙伴技   R 骑乘   Q 换伙伴   T 喂灵果",""]
		for i in range(3):
			lines.append(Beast.NAMES[i]+"  "+Beast.LORE[i] if seen.has(i) else "未发现的异兽")
		hud.book.text = "\n".join(lines)

func save_game(announce := true) -> bool:
	var path := DEMO_SAVE if demo_mode else SAVE
	var data := {"version":1,"position":[player.position.x,player.position.z],
		"party":pack_keys(party),"seen":seen.keys(),"claimed":claimed.keys(),"seals":seals.keys(),
		"active":active,"fruit":fruit,"tokens":tokens,"hp":hp,"checkpoint":checkpoint,
		"victory":victory}
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file == null:
		if announce:
			notify("存档写入失败")
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if ok:
		ok = DirAccess.rename_absolute(path+".tmp",path) == OK
	if announce:
		notify("旅程已保存" if ok else "存档写入失败")
	return ok

func pack_keys(source: Dictionary) -> Dictionary:
	var result := {}
	for k in source:
		result[str(k)] = source[k]
	return result

func load_game() -> bool:
	var path := DEMO_SAVE if demo_mode else SAVE
	if not FileAccess.file_exists(path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("version",0) != 1:
		return false
	var coords: Array = data.get("position",[L.START.x,L.START.z])
	if coords.size() == 2:
		player.position = L.ground(clampf(float(coords[0]),-53,53),clampf(float(coords[1]),-119,38))
	party.clear()
	for k in data.get("party",{}):
		var i := int(k)
		if i in [0,1,2]:
			var record: Dictionary = data.party[k]
			party[i] = {"level":int(record.level),"xp":int(record.xp),"bond":int(record.bond)}
	for pair in [[seen,"seen"],[claimed,"claimed"],[seals,"seals"]]:
		pair[0].clear()
		for k in data.get(pair[1],[]):
			pair[0][int(k)] = true
	seals[0] = true
	active = int(data.get("active",-1))
	fruit = int(data.get("fruit",4))
	tokens = int(data.get("tokens",6))
	hp = clampf(float(data.get("hp",100.0)),1,100)
	checkpoint = clampi(int(data.get("checkpoint",0)),0,3)
	victory = data.get("victory",false)
	return true

func exit_game() -> void:
	if save_game(false):
		get_tree().quit()
	else:
		toggle_pause()
		notify("存档写入失败，旅程仍在运行。")

func effect(at: Vector3, hue: Color, radius: float, life: float, burst := true) -> void:
	var node := F.pivot(self,at+Vector3.UP*0.10)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 9
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = hue
	F.shape(node,torus,Vector3.ZERO,Vector3(1,0.27,1),hue).material_override = mat
	var embers: Array[Node3D] = []
	if burst:
		for i in range(12):
			var a := TAU*i/12.0
			var spark := F.oval(node,Vector3(cos(a),0.12,sin(a)),Vector3(0.052,0.18,0.052),hue)
			spark.material_override = mat
			embers.append(spark)
	effects.append({"node":node,"age":0.0,"life":life,"radius":radius,"mat":mat,"embers":embers,"burst":burst})

func projectile(from: Vector3, to: Vector3, hue: Color, life: float) -> void:
	var node := F.pivot(self,from)
	for i in range(6):
		var s := 0.16-float(i)*0.017
		F.oval(node,Vector3.ZERO,Vector3.ONE*s,hue)
	effects.append({"node":node,"age":0.0,"life":life,"from":from,"to":to})

func update_effects(delta: float) -> void:
	for i in range(effects.size()-1,-1,-1):
		var entry: Dictionary = effects[i]
		entry.age += delta
		var f: float = entry.age/entry.life
		if f >= 1.0:
			entry.node.queue_free()
			effects.remove_at(i)
			continue
		if entry.has("to"):
			for j in range(entry.node.get_child_count()):
				var u := clampf(f-j*0.046,0,1)
				entry.node.get_child(j).global_position = entry.from.lerp(entry.to,u)+Vector3.UP*sin(u*PI)*0.7
		else:
			var s: float = entry.radius*(0.19+0.81*f) if entry.burst else entry.radius
			entry.node.scale = Vector3(s,1,s)
			entry.mat.albedo_color.a = (1.0-f)*0.88
			for spark in entry.embers:
				spark.position.y = 0.12+sin(f*PI)*1.2

func prepare_audio() -> void:
	var specs := {
		"strike":[196.0,0.19,0.38], "bond":[392.0,0.79,0.04],
		"beat":[87.0,0.33,0.27], "step":[158.0,0.24,0.27],
		"ember":[234.0,0.45,0.39], "wind":[312.0,0.59,0.28],
		"hoof":[110.0,0.15,0.48], "foot":[122.0,0.093,0.81],
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7303
	for key in specs:
		var bytes := PackedByteArray()
		var freq: float = specs[key][0]
		var duration: float = specs[key][1]
		bytes.resize(int(22050*duration)*2)
		for i in range(bytes.size()/2):
			var x := float(i)/22050
			var env := minf(x*155,1.0)*pow(1.0-x/duration,2.5)
			var noise: float = rng.randf_range(-1.0,1.0)*float(specs[key][2])*pow(1.0-x/duration,3.0)
			var wave := 0.51*sin(TAU*x*freq*(1.0-x*0.56))+0.21*sin(TAU*x*freq*1.51)
			if key == "bond" or key == "wind":
				wave += 0.29*sin(TAU*x*freq*2.01)+0.13*sin(TAU*x*freq*3.02)
			if key == "foot" or key == "hoof":
				wave *= 0.35
			bytes.encode_s16(i*2,int((wave+noise)*env*9800))
		var sample := AudioStreamWAV.new()
		sample.format = AudioStreamWAV.FORMAT_16_BITS
		sample.mix_rate = 22050
		sample.data = bytes
		tones[key] = sample

func play_sound(key: String, at := Vector3.INF) -> void:
	if voices.is_empty():
		return
	var voice := voices[voice_index]
	voice_index = (voice_index+1)%voices.size()
	voice.global_position = player.position if at == Vector3.INF else at
	voice.stream = tones[key]
	voice.play()
