extends RefCounted

const Topography = preload("res://valley_topography.gd")
const Land = preload("res://landscape.gd")
const Journey = preload("res://valley_journey.gd")

enum Order { ASSIST, FOLLOW, GUARD }

const ORDERS := ["协战", "随行", "护卫"]
const CLUES := [
	"骑烛尾狐走过赤叶坡余烬窄径。",
	"骑听岚鹿从听岚台东侧踏上迎风坡。",
	"骑裂碑狰在封铃石隙按 F 破障，探访隐铃营。",
	"派丹鬃驳出战，在丹穴荆障按 F 开障。",
	"骑鉴渊旋龟至湖心青金印，按 F 共鸣。",
	"带建木白泽靠近一处可达兽迹，观察它辨认痕迹。",
]
const USES := [
	"骑乘穿过窄径，丹穴尽头按 F 采赤焰晶。杖击可引爆狐火印记。",
	"骑乘借风上坡，坡顶按 F 摘岚果。护卫型伙伴，主动技回血；敌人蓄力袭来时贴身反击护主，守兽战中援护更积极。",
	"骑乘破开石障。伙伴技可打断蓄力。",
	"破煞角打开荆障。同行强化杖击。",
	"骑乘泅渡。同行减伤，伙伴技回血。",
	"南段按 F 瑞眼巡踪，循光后按 E 察看兽迹。近敌时 F 仍为伙伴技。",
]
const SITES := [
	Vector3(-20,0,-31), Vector3(27,0,-66), Journey.STONE_GATE,
	Vector3(11,0,-152), Topography.RESONANCE,
]

var observed := {}
var trained := {}
var orders := {}
var tracked := -1
var pending_notice := -1

func order(species: int) -> int:
	return int(orders.get(species,Order.ASSIST))

func next_order(species: int) -> int:
	return (order(species)+1) % (3 if trained.has(species) else 2)

func location(world: Node3D, species: int) -> Vector3:
	if species < SITES.size():
		return SITES[species]
	var closest := Vector3.INF
	for i in Journey.TRACES.size():
		if i == 5 and not world.journey.opened_stone:
			continue
		var at: Vector3 = Journey.TRACES[i]
		if closest == Vector3.INF or world.player.position.distance_squared_to(at) < world.player.position.distance_squared_to(closest):
			closest = at
	return closest

func update(world: Node3D) -> void:
	if pending_notice >= 0 and world.toast_time <= 0.0:
		world.notify("观察完成 · %s可在驿火训练护卫" % world.Beast.NAMES[pending_notice],3.6)
		pending_notice = -1
	var species: int = world.active
	if species < 0 or world.practice or (world.demo_mode and not world.study_showcase) or observed.has(species):
		return
	var journey = world.journey
	var qualified := false
	match species:
		0: qualified = bool(journey.taken_routes & 1)
		1: qualified = bool(journey.taken_routes & 4)
		2: qualified = journey.opened_stone
		3: qualified = world.expedition.opened_thorn
		4: qualified = world.expedition.lake_attuned
		5:
			var at := location(world,5)
			var offset: Vector3 = at-world.player.position
			qualified = Vector2(offset.x,offset.z).length_squared() < 36.0
	if qualified:
		observed[species] = true
		if tracked == species:
			tracked = -1
		world.playtest.emit("companion_study",{"species":species,"status":"observed"})
		pending_notice = species

func pack() -> Dictionary:
	var modes := {}
	for species in orders:
		modes[str(species)] = orders[species]
	return {"observed":observed.keys(),"trained":trained.keys(),"orders":modes,"tracked":tracked}

func restore(data: Dictionary, party: Dictionary) -> void:
	observed.clear()
	trained.clear()
	orders.clear()
	pending_notice = -1
	var prior_observations: Array = data.get("observed",[])
	var prior_training: Array = data.get("trained",[])
	var prior_orders: Dictionary = data.get("orders",{})
	for species in party:
		if species in prior_observations or float(species) in prior_observations:
			observed[species] = true
		if observed.has(species) and (species in prior_training or float(species) in prior_training):
			trained[species] = true
		var mode := int(prior_orders.get(str(species),Order.ASSIST))
		orders[species] = clampi(mode,Order.ASSIST,Order.GUARD if trained.has(species) else Order.FOLLOW)
	tracked = int(data.get("tracked",-1))
	if not party.has(tracked) or observed.has(tracked):
		tracked = -1
