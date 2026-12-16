extends RefCounted

const Beasts = preload("res://beast.gd")
const Capabilities = preload("res://beast_capabilities.gd")
const Space = preload("res://combat_space.gd")
const TARGETS := {
	&"ember_path": ["丹穴余烬窄径", "采撷火晶"],
	&"ride_wind": ["迎风坡顶", "摘取岚果"],
	&"trace_reveal": ["建木白泽", "瑞眼巡踪"],
	&"break_stone": ["封铃石隙", "破障"],
	&"break_thorn": ["丹穴荆障", "开障"],
	&"lake_resonance": ["鉴湖灵印", "湖心共鸣"],
}

# A snapshot, not a reservation. Re-evaluate on keydown rather than trusting
# the previous frame's hint: a dismount, swap or enemy may have intervened.
static func evaluate_f_action(world: Node3D) -> Dictionary:
	var result := {"state":&"NONE", "action_id":&"", "required_kind":-1,
		"required_name":"", "remaining":0.0, "title":"", "hint":"", "caption":""}
	if not is_instance_valid(world.player) or world.paused:
		return result
	if (world.contract != null and world.contract.active()) or (world.habitat != null and not world.habitat.task.is_empty()):
		return result # These modal interactions own the keyboard.
	var at: Vector3 = world.player.position
	var id: StringName = &""
	if world.journey != null and world.journey.near_stone(at):
		id = &"break_stone"
	elif world.expedition != null:
		id = world.expedition.near_exploration(at)
	if id == &"" and world.trails != null:
		id = world.trails.near_exploration(at)
	# An ambient guide must never reserve F against a local interaction or
	# a combat partner order in range, even during the combat cooldown.
	if id == &"" and world.journey != null and world.journey.guide.available(world):
		var combat_target := is_instance_valid(world.target) and Space.flat(world.target.position-at).length_squared() <= 100.0
		if not combat_target and world.journey.guide.nearest(world).is_finite():
			id = &"trace_reveal"
	if not TARGETS.has(id):
		return result
	for kind in range(Beasts.NAMES.size()):
		var ability := Capabilities.ability(kind)
		if ability.explore_action_id != id:
			continue
		result.action_id = id
		result.required_kind = kind
		result.required_name = Beasts.NAMES[kind]
		result.title = TARGETS[id][0]
		result.caption = TARGETS[id][1]
		if world.active != kind or not is_instance_valid(world.companion):
			result.state = &"WRONG_BEAST"
			result.hint = ("需骑乘【%s】" if ability.requires_mount else "需出战【%s】") % result.required_name
		elif world.boarding():
			result.state = &"NEED_MOUNT"
			result.hint = "请先完成上鞍" if world.board_up else "请先完成下鞍"
		elif ability.requires_mount and not world.mounted:
			result.state = &"NEED_MOUNT"
			result.hint = "R 骑乘%s后再试" % result.required_name
		elif world.explore_cd > 0.0:
			result.state = &"COOLDOWN"
			result.remaining = world.explore_cd
			result.hint = "探索技冷却 · %.1f 秒" % (ceilf(world.explore_cd*10.0)/10.0)
		else:
			result.state = &"READY"
			result.hint = "[F] "+result.caption
		break
	return result

static func execute(world: Node3D, action: Dictionary) -> bool:
	if action.state != &"READY" or action != evaluate_f_action(world):
		return false
	var done: bool
	if action.action_id == &"break_stone":
		done = world.journey.break_stone(world)
	elif action.action_id == &"trace_reveal":
		done = world.journey.guide.cast(world)
	elif action.action_id in [&"ember_path",&"ride_wind"]:
		done = world.trails.use_ability(world,action.action_id)
	else:
		done = world.expedition.use_ability(world,action.action_id)
	if done:
		world.explore_cd = Capabilities.ability(action.required_kind).explore_cd
	return done
