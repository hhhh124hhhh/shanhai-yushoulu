extends RefCounted

const Beast = preload("res://beast.gd")
const EXIT := Vector3(-6,0,-18)
const TEXT := ["沿灯走出驿火渡", "拾取林间的枝木和砾石", "制作一把行木杖", "观察林中的烛尾狐", "用行木杖削弱烛尾狐", "与烛尾狐合印", "初识同行伙伴", "骑往赤叶坡"]

var host: Node3D
var moved := false
var gathered := false
var met := false
var weakened := false
var greeted := false
var rode := false
var departed := false
var hidden := false
var index := 0

func _init(world: Node3D, saved: Dictionary) -> void:
	host = world
	moved = bool(saved.get("moved",false))
	gathered = bool(saved.get("gathered",false))
	met = bool(saved.get("met",false))
	weakened = bool(saved.get("weakened",false))
	greeted = bool(saved.get("greeted",false))
	rode = bool(saved.get("rode",false))
	departed = bool(saved.get("departed",false))
	hidden = bool(saved.get("hidden",false))
	refresh()

func pack() -> Dictionary:
	return {"moved":moved,"gathered":gathered,"met":met,"weakened":weakened,
		"greeted":greeted,"rode":rode,"departed":departed,"hidden":hidden}

func tick() -> void:
	if departed:
		return
	var at: Vector3 = host.player.position
	moved = moved or at.z < 13.6
	gathered = gathered or (int(host.life.inventory[0]) >= 2 and int(host.life.inventory[1]) >= 1)
	var fox := first_fox()
	if is_instance_valid(fox):
		if not met and at.distance_squared_to(fox.position) < 64.0:
			met = true
			host.game_audio.play_call("beast",fox.position)
		# A wounded fox can recover on reload. Keep the hint tied to its live state.
		weakened = fox.hp <= Beast.HEALTH[0]*0.43
	rode = rode or host.mounted
	if at.z < EXIT.z and (rode or hidden or at.z < EXIT.z-6.0):
		departed = true
		host.notify("赤叶坡 · 山海行路自此展开",3.5)
		host.play_sound("bond",at)
		host.playtest.emit("opening_complete",{"mounted":host.mounted,"bonded":not host.party.is_empty()})
	refresh()

func refresh() -> void:
	if departed:
		index = TEXT.size()
	elif not host.party.is_empty():
		index = 7 if rode else 6
	elif not moved:
		index = 0
	elif not host.life.gear.has("staff") and not host.life.gear.has("sling"):
		var ready: bool = int(host.life.inventory[0]) >= 2 and int(host.life.inventory[1]) >= 1
		index = 2 if ready else 1
	else:
		index = 5 if weakened else (4 if met else 3)

func first_fox() -> Node3D:
	for actor in host.beasts:
		if actor.id == 0:
			return actor
	return null

func objective() -> String:
	if index == 4 and host.tactics != null and host.tactics.weapon == "sling":
		return "投石削弱烛尾狐"
	return TEXT[index]

func action() -> String:
	match index:
		0: return "WASD 移动 · ← → 转镜头 · 右键切换鼠标环视 · E 交互"
		1: return "C 拾取 · 枝木 %d/2 · 砾石 %d/1" % [mini(host.life.inventory[0],2),mini(host.life.inventory[1],1)]
		2: return "I 行囊 · 随身制作"
		3: return "Z 观察 · 近看林间尾火"
		4: return "J 投石 · 空格闪避" if host.tactics != null and host.tactics.weapon == "sling" else "J / 左键出杖 · 空格闪避"
		5: return "E 起契 · 灵纹合拢时再按 E"
		6: return "R 从侧面上鞍" if greeted else "T 喂食 · R 从侧面上鞍"
		7: return "WASD 驭行 · 沿灯穿门" if host.mounted else "沿灯穿过山门 · R 可再上鞍"
	return ""

func bearing() -> Vector3:
	match index:
		0: return Vector3(0,0,12)
		1:
			var nearest := Vector3.INF
			var distance := INF
			for spot in host.life.nodes:
				var kind := int(spot.kind)
				if kind > 1 or int(host.life.inventory[kind]) >= (2 if kind == 0 else 1) or not host.life.available(spot):
					continue
				var gap: float = host.player.position.distance_squared_to(spot.at)
				if gap < distance:
					distance = gap
					nearest = spot.at
			return nearest
		3,4,5:
			var fox := first_fox()
			return fox.position if is_instance_valid(fox) else Vector3.INF
		6: return host.companion.position if is_instance_valid(host.companion) else Vector3.INF
		7: return EXIT
	return Vector3.INF
