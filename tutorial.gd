extends RefCounted

# The two-minute ladder a first traveler walks: move, gather, craft, wear the
# lesson fox down, bond, ride. Every rung reads a rule the open world already
# enforces, so clearing the ladder is proof the real loop works rather than a
# separate practice hall.

const Beast = preload("res://beast.gd")

const LESSON := 0
const BONDABLE := 0.43
const WALK := 12.0
const SADDLE := 8.0

const STEPS := ["走出驿火渡","拾取枝木与砾石","制作行木杖","与烛尾狐交手","与烛尾狐结契","上鞍出发"]
const CONTROLS := [
	"WASD 移动 · ← → 转镜头 · 右键切换鼠标环视",
	"C 拾取",
	"I 行囊 → 野外手作",
	"J 杖击  ·  空格闪避",
	"E 结契  ·  等力竭的狐落地",
	"R 上鞍  ·  从狐侧面靠近",
]

var host: Node3D
var clock := 0.0
var index := 0
var done := false
var origin := Vector3.ZERO
var ridden := 0.0
var completion_time := 0.0

func start(world: Node3D) -> void:
	host = world
	origin = world.player.position

func tick(delta: float, riding_distance: float) -> void:
	if done:
		completion_time = maxf(0.0,completion_time-delta)
		return
	clock += delta
	ridden += riding_distance
	if reached():
		index += 1
		if index == STEPS.size():
			done = true
			completion_time = 5.0

func line() -> String:
	if done:
		return "教学关毕业 · %d 秒走完六步" % roundi(clock)
	return "教学 %d/%d · %s" % [index+1,STEPS.size(),STEPS[index]]

func controls() -> String:
	if done:
		return ""
	if index == 1:
		return "%s  ·  枝木 %d/2  ·  砾石 %d/1" % [CONTROLS[index],mini(2,int(host.life.inventory[0])),mini(1,int(host.life.inventory[1]))]
	if index == 5 and host.mounted:
		return "WASD 骑行  ·  %d / %d 米" % [floori(ridden),int(SADDLE)]
	return CONTROLS[index]

func reached() -> bool:
	match index:
		0:
			return flat(origin,host.player.position) >= WALK
		1:
			return host.life != null and int(host.life.inventory[0]) >= 2 and int(host.life.inventory[1]) >= 1
		2:
			return host.life != null and host.life.gear.has("staff")
		3:
			return weak()
		4:
			return host.party.has(LESSON)
		5:
			return ridden >= SADDLE
	return false

func weak() -> bool:
	for actor in host.beasts:
		if actor.kind == LESSON and actor.hp <= Beast.HEALTH[LESSON]*BONDABLE:
			return true
	return false

# A bearing beats a paragraph: the ladder points at whatever the current rung
# actually wants, so the traveler never has to read a map to find the fox.
func bearing() -> Vector3:
	if index <= 1:
		return stock_spot()
	if index == 2 or done:
		return Vector3.INF
	if index == 5:
		return host.companion.position if not host.mounted and is_instance_valid(host.companion) else Vector3.INF
	return lesson_spot()

# Bare hands only lift what already lies on the ground. The red-leaf tree and the
# vein want a stone axe and a pick the traveler cannot own yet, so the arrow aims
# at a branch or a pebble instead of a wall that C will refuse.
func stock_spot() -> Vector3:
	var result: Vector3 = host.player.position
	var best := 999.0
	if host.life == null:
		return result
	for spot in host.life.nodes:
		var kind := int(spot.kind)
		if kind > 1 or int(host.life.inventory[kind]) >= (2 if kind == 0 else 1) or not host.life.available(spot):
			continue
		var gap: float = host.player.position.distance_to(spot.at)
		if gap < best:
			best = gap
			result = spot.at
	return result

func lesson_spot() -> Vector3:
	for actor in host.beasts:
		if actor.kind == LESSON:
			return actor.position
	return host.player.position

# The lesson fox is the only bondable beast on the ladder, so it keeps one breath
# left no matter how many swings land. This is the single rule the ladder bends.
func lesson_floor(beast: Node) -> float:
	return 1.0 if not done and beast.kind == LESSON else 0.0

func flat(a: Vector3, b: Vector3) -> float:
	return sqrt(pow(a.x-b.x,2.0)+pow(a.z-b.z,2.0))
