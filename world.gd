extends Node3D

const L = preload("res://landscape.gd")
const F = preload("res://forms.gd")
const Beast = preload("res://beast.gd")
const Traveler = preload("res://traveler.gd")
const Hud = preload("res://hud.gd")
const Pages = preload("res://game_pages.gd")
const Demo = preload("res://showcase.gd")
const DuelDemo = preload("res://duel_showcase.gd")
const PartnerDemo = preload("res://partner_showcase.gd")
const GuardianDemo = preload("res://guardian_showcase.gd")
const CombatDemo = preload("res://combat_showcase.gd")
const AudioTopography = preload("res://valley_topography.gd")
const AudioDirector = preload("res://soundscape.gd")
const Routes = preload("res://valley_routes.gd")
const Capabilities = preload("res://beast_capabilities.gd")
const Journey = preload("res://valley_journey.gd")
const SixTrails = preload("res://six_trails.gd")
const Interactions = preload("res://valley_interactions.gd")
const ExploreActions = preload("res://explore_actions.gd")
const EnvironmentArt = preload("res://valley_environment.gd")
const Framing = preload("res://valley_camera.gd")
const Topography = preload("res://valley_topography.gd")
const SliceDemo = preload("res://slice_showcase.gd")
const Expedition = preload("res://expedition.gd")
const Studies = preload("res://companion_studies.gd")
const ExpansionDemo = preload("res://expansion_showcase.gd")
const Combat = preload("res://combat.gd")
const Space = preload("res://combat_space.gd")
const PartnerBrain = preload("res://partner_brain.gd")
const PlaytestLog = preload("res://playtest_log.gd")
const ContractRitual = preload("res://contract_ritual.gd")
const BondMoment = preload("res://bond_moment.gd")
const Tutorial = preload("res://tutorial.gd")
const Opening = preload("res://opening.gd")
const TitleScene = preload("res://title_scene.gd")
const Palette = preload("res://ui/shanhai_skin.gd")

@onready var playtest: PlaytestLog = get_node("/root/Playtest")
const SPAWNS = [
	Vector3(-2,0,3),Vector3(-15,0,-8),Vector3(-28,0,-32),Vector3(14,0,-40),
	Vector3(25,0,-51),Vector3(34,0,-62),Vector3(-25,0,-59),Vector3(32,0,-78),
	Vector3(0,0,-92),Vector3(-13,0,-105),Vector3(14,0,-105),
	Vector3(18,0,-128),Vector3(31,0,-144),Vector3(-16,0,-143),Vector3(16,0,-159),
	Vector3(-19,0,-169),Vector3(-29,0,-184),Vector3(-13,0,-194),Vector3(17,0,-194),
	Vector3(-17,0,-211),Vector3(14,0,-216),Vector3(0,0,-222)
]
const SPECIES = [0,0,0,0,1,1,1,2,2,2,2,3,3,3,1,4,4,4,5,3,4,5]
const SKILLS = ["烛火旋","风枝回响","玄岩崩","破煞角","玄甲潮","万物瞳"]
const Life = preload("res://world_life.gd")
const LifeShowcase = preload("res://world_life_showcase.gd")
const DepthShowcase = preload("res://world_depth_showcase.gd")
const Field = preload("res://field_tactics.gd")
const Frontier = preload("res://frontier.gd")
const FrontierShowcase = preload("res://frontier_showcase.gd")
const Habitat = preload("res://habitat.gd")
const ValleyShowcase = preload("res://valley_showcase.gd")
const WildShowcase = preload("res://wild_showcase.gd")
const WORLD_SAVE = "user://journey-world-v08.json"
const WORLD_V07_SAVE = "user://journey-world-v07.json"
const WORLD_V06_SAVE = "user://journey-world-v06.json"
const WORLD_V05_SAVE = "user://journey-world-v05.json"
const WORLD_V04_SAVE = "user://journey-world-v04.json"
const WORLD_V03_SAVE = "user://journey-world-v03.json"
const WORLD_PREVIOUS_SAVE = "user://journey-world-v02.json"
const SAVE = "user://journey-valley-slice.json"
const COMBAT_SAVE = "user://journey-combat.json"
const PREVIOUS_SAVE = "user://journey-v03.json"
const DEMO_SAVE = "user://showcase-combat.json"
const MENU_SAVE = "user://showcase-pages.json"
const TEST_SAVE = "user://page-check-journey.json"
const SETTINGS = "user://settings.cfg"
const TEST_SETTINGS = "user://page-check-settings.cfg"
const ENTER_PRACTICE = &"enter_guardian_practice"
const ENTER_FRESH = &"enter_fresh"
const ENTER_TUTORIAL = &"enter_tutorial"
const CAPTURE_ROUND = &"capture_round"

var player: Traveler
var hud: Hud
var pages: Pages
var camera: Camera3D
var field_listener: AudioListener3D
var landmark_signs: Array[Node3D] = []
var showcase: Demo
var combat: Combat
var beasts: Array[Beast] = []
var companion: Beast
var target: Beast
var imminent_threat: Beast
var orbs: Array[Node3D]
var effects: Array[Dictionary] = []
var falling: Array[Dictionary] = []
var party := {}
var seen := {}
var claimed := {}
var seals := {0:true}
var active := -1
var mounted := false
var hp := 100.0
var fruit := 4
var tokens := 6
var jade_seals := 0
var use_jade_seal := false
var contract: ContractRitual
var slips := {}
var checkpoint := 0
var gate_finish_pending := false
var toast_message := ""
var victory := false
var paused := false
var cinematic := false
var demo_mode := false
var portrait := false
var t := 0.0
var attack_cd := 0.0
var skill_cd := 0.0
var explore_cd := 0.0
var dodge_cd := 0.0
var dodge_time := 0.0
var dodge_dir := Vector3.ZERO
var hero_recovery := 0.0
var invuln := 0.0
var ember_warning_until := -1.0
var mount_stall := 0.0
var mount_idle := 0.0
var mount_stall_origin := Vector3.ZERO
var mount_trail: Array[Vector3] = []
var toast_time := 0.0
var focus_time := 0.0
var yaw := 0.0
var pitch := 0.29
var camera_distance := 7.5
# Fixed low-angle hero framing for cover/key-art capture. Bypasses Framing.compose().
var hero_shot := false
var hero_pitch := 0.06
var hero_distance := 6.2
var hero_yaw := 0.0
var hero_fov := 46.0
var velocity := Vector3.ZERO
var capture_on := false
var right_held := false
var right_dragged := false
var right_press_pos := Vector2.ZERO
var right_press_ms := 0
var capture_grace_ms := 0
var voices: Array[AudioStreamPlayer3D] = []
var voice_index := 0
var tones := {}
@onready var game_audio: AudioDirector = get_node("/root/GameAudio")
var audio_title_family := false
var audio_workshop_time := 0.0
var presentation_yaw := 0.0
var camera_shoulder := 0.0
var combat_view := false
var camera_contact := 0.0
var camera_contact_style := 0
var bond_moment: BondMoment
var hide_combat_hud := false
var companion_clear_time := 0.0
var companion_clear_lane := Vector3.ZERO
var footstep_time := 0.0
var bond_settle := 0.0
var spatial_obstacles: Array[Vector3] = []
var camera_volumes_by_lane: Dictionary[int, Array] = {}
var board_t := -1.0
var board_up := true
var board_origin := Vector3.ZERO
var board_ground := Vector3.ZERO
var board_side := 0.0
var parent_page: StringName
var has_saved := false
var menu_capture := false
var page_elapsed := 0.0
var capture_round := 0
var master_volume := 100.0
var fullscreen := false
var rider_blend := 0.0
var queued_partner := -1
enum PlayerDamage { COMBAT_HIT, STATUS_DOT }

var combat_hit_serial := 0
var combat_hit_pose_left := 0.0
var status_damage_age := -1.0
var recoil := 0.0
var knock := Vector3.ZERO
var board_vault := false
var practice := false
var practice_finish := 0.0
var tutorial: Tutorial
var opening: Opening
var title_scene: TitleScene
var finale_time := 0.0
var journey: Journey
var trails: SixTrails
var life: Life
var tactics: Field
var frontier: Frontier
var habitat: Habitat
var life_showcase: LifeShowcase
var creator_parent: StringName
var journey_goal_visible := true
var expedition: Expedition
var studies := Studies.new()
var roster_species := -1
var study_showcase := false
var environment_art: EnvironmentArt
var framing: Framing
var preparing_camera := false
var reference_view := false
var slice_capture_slot := ""
var dusk := 0.0
var playtest_resume_pending := false
var playtest_region := ""
var playtest_partner_signature := ""

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--world-depth-showcase" in args or "--world-life-showcase" in args:
		life_showcase = DepthShowcase.new() if "--world-depth-showcase" in args else LifeShowcase.new()
		life_showcase.verify = "--verify" in args
	if "--frontier-showcase" in args:
		life_showcase = FrontierShowcase.new()
		life_showcase.verify = "--verify" in args
	if "--valley-showcase" in args or "--valley-journey" in args:
		life_showcase = ValleyShowcase.new()
		life_showcase.verify = "--verify" in args
	if "--wild-encounters" in args:
		life_showcase = WildShowcase.new()
		life_showcase.verify = "--verify" in args
	var combat_demo := "--combat-showcase" in args
	var guardian_demo := "--guardian-showcase" in args
	var partner_demo := "--partner-showcase" in args
	var duel_demo := "--duel-showcase" in args or "--fox-duel-showcase" in args
	# Capture-friendly: a real riding shot still needs a frame with no HUD on it.
	hide_combat_hud = duel_demo or ((guardian_demo or partner_demo) and "--clean-combat" in args) or "--no-hud" in args
	menu_capture = "--menu-showcase" in args
	var slice_demo := "--slice-showcase" in args or "--expansion-showcase" in args
	study_showcase = "--study-showcase" in args and "--expansion-showcase" in args
	reference_view = "--camera-reference" in args
	hero_shot = "--hero-shot" in args
	if hero_shot:
		for arg in args:
			if arg.begins_with("--hero-pitch="):
				hero_pitch = arg.get_slice("=",1).to_float()
			elif arg.begins_with("--hero-distance="):
				hero_distance = arg.get_slice("=",1).to_float()
			elif arg.begins_with("--hero-yaw="):
				hero_yaw = arg.get_slice("=",1).to_float()
			elif arg.begins_with("--hero-fov="):
				hero_fov = arg.get_slice("=",1).to_float()
	if slice_demo:
		var variant := "fox"
		if "--slice-foot" in args:
			variant = "deer"
		elif "--slice-zheng" in args:
			variant = "zheng"
		slice_capture_slot = "user://slice-showcase-%s.json" % variant
	demo_mode = slice_demo or "--showcase" in args or combat_demo or guardian_demo or partner_demo or duel_demo or menu_capture
	practice = get_tree().has_meta(ENTER_PRACTICE)
	if practice:
		get_tree().remove_meta(ENTER_PRACTICE)
	var fresh := get_tree().has_meta(ENTER_FRESH)
	if fresh:
		get_tree().remove_meta(ENTER_FRESH)
	var ladder := get_tree().has_meta(ENTER_TUTORIAL) and not practice and not demo_mode
	if ladder:
		get_tree().remove_meta(ENTER_TUTORIAL)
		fresh = true
	var show_title := not demo_mode and not practice and not fresh and (not get_tree().has_meta(&"page_test") or get_tree().has_meta(&"test_title_flow"))
	capture_round = int(get_tree().get_meta(CAPTURE_ROUND,0))
	portrait = "--portrait" in args or "--portrait" in OS.get_cmdline_user_args()
	if portrait:
		get_tree().root.content_scale_size = Vector2i(540,960)
	if not practice and (not demo_mode or slice_demo):
		journey = Journey.new()
	playtest.enter_scene("practice" if practice else ("showcase" if demo_mode else "journey"))
	L.golden_hour = "--goldenhour" in args
	orbs = L.make(self,journey != null,practice)
	Routes.build(self)
	if journey != null:
		journey.build(self)
		landmark_signs.append_array(journey.signs)
		expedition = Expedition.new()
		expedition.build(self)
		environment_art = EnvironmentArt.new()
		environment_art.build(self)
		if not demo_mode and not practice and not get_tree().has_meta(&"page_test") and (life_showcase == null or life_showcase is ValleyShowcase) and "--legacy-world-tests" not in args:
			habitat = Habitat.new(self)
			habitat.build()
		framing = Framing.new()
		framing.register_scene(self)
	combat = Combat.new(self)
	combat.guardian.controlled_drill = combat_demo or guardian_demo or partner_demo
	if player == null:
		player = Traveler.new()
		add_child(player)
		player.build()
		player.position = L.grounded(L.START)
		player.rotation.y = 0
	if hud == null:
		hud = Hud.new()
		add_child(hud)
		hud.build(portrait)
		hud.promo = "--promo-hud" in args
	if pages == null:
		pages = Pages.new()
		add_child(pages)
		pages.build(portrait)
		pages.action_requested.connect(page_action)
		pages.volume_changed.connect(change_volume)
		pages.fullscreen_changed.connect(change_fullscreen)
	if OS.has_feature("web") and DisplayServer.get_name() != "headless":
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	if OS.has_feature("web") and fresh and not demo_mode and not get_tree().has_meta(&"page_test") and DisplayServer.get_name() != "headless":
		var veil := build_embark_veil()
		add_child(veil)
		var tween := create_tween()
		tween.tween_interval(0.18)
		tween.tween_property(veil.get_child(0),"modulate:a",0.0,0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_callback(veil.queue_free)
	if not practice and not demo_mode and not get_tree().has_meta(&"page_test"):
		life = Life.new()
		life.build(self)
		if life_showcase == null or life_showcase is DepthShowcase:
			tactics = Field.new(self)
			player.build_field_kit()
			hud.add_field_reticle()
		if life_showcase == null or life_showcase is FrontierShowcase:
			frontier = Frontier.new(self)
			frontier.build()
		if habitat != null:
			player.build_labor_tools()
		hud.add_survival_readout()
	if habitat != null and frontier != null and journey != null:
		trails = SixTrails.new()
		trails.build(self)
		expedition.build_grove(self)
	load_settings()
	if camera == null:
		camera = Camera3D.new()
		camera.fov = 51 if portrait else 56
		camera.far = 280
		add_child(camera)
		camera.current = true
	if DisplayServer.get_name() != "headless":
		field_listener = AudioListener3D.new()
		add_child(field_listener)
		field_listener.make_current()
		for i in range(8):
			var voice := AudioStreamPlayer3D.new()
			voice.unit_size = 3.8
			voice.max_distance = 28.0
			voice.volume_db = -2.0
			add_child(voice)
			voices.append(voice)
		prepare_audio()
	if (not demo_mode or menu_capture) and not practice:
		has_saved = load_game()
	if life != null:
		life.sync(self)
	if tactics != null:
		tactics.sync()
	if practice:
		party = {0:{"level":1,"xp":0,"bond":1},1:{"level":1,"xp":0,"bond":1},2:{"level":1,"xp":0,"bond":1}}
		seen = {0:true,1:true,2:true}
		seals = {0:true,1:true,2:true}
		checkpoint = 3
		active = -1
		player.position = L.grounded(Vector3(0.0,0,-84.7))
		camera_distance = 6.8
	spawn_world(duel_demo)
	set_companion(active)
	if show_title:
		open_page(&"title")
	if demo_mode and not menu_capture:
		if duel_demo:
			showcase = DuelDemo.new()
		elif partner_demo:
			showcase = PartnerDemo.new()
		elif slice_demo:
			showcase = ExpansionDemo.new() if "--expansion-showcase" in args else SliceDemo.new()
		elif guardian_demo:
			showcase = GuardianDemo.new()
		else:
			showcase = CombatDemo.new() if combat_demo else Demo.new()
		showcase.start(self)
		playtest.begin_play("showcase")
	elif practice:
		update_camera(0.0,true)
		playtest_resume_pending = true
		resume_play()
		notify("归墟试战 · 步战开局，Q 唤异兽",3.0)
	elif fresh:
		update_camera(0.0,true)
		playtest_resume_pending = true
		resume_play()
		if ladder:
			tutorial = Tutorial.new()
			tutorial.start(self)
		if menu_capture:
			print("MENU CAPTURE: new journey %d" % capture_round)
			if capture_round == 1:
				showcase = Demo.new()
				showcase.start(self)
	elif not show_title:
		update_camera(0.0,true)
	add_child(preload("res://lookdev_contacts.gd").new())

func reset_wild_beasts() -> void:
	var by_id := {}
	for beast in beasts:
		if not is_instance_valid(beast) or claimed.has(beast.id):
			if is_instance_valid(beast):
				beast.queue_free()
			continue
		by_id[beast.id] = beast
	beasts.clear()
	for i in range(SPAWNS.size()):
		if claimed.has(i):
			continue
		var beast: Beast = by_id.get(i)
		if beast == null:
			spawn_beast(i)
			continue
		var at: Vector3 = Vector3(-2.5,0,-3.4) if i == 0 and opening != null else SPAWNS[i]
		beast.home = L.grounded(at)
		beast.rotation.y = 2.15 if i == 0 else i*1.7
		beast.seen = seen.has(beast.kind)
		beast.rest_wild()
		seat_beast(beast)
		beasts.append(beast)

func spawn_world(guardian_only := false) -> void:
	for i in range(SPAWNS.size()):
		if claimed.has(i) or ((practice or guardian_only) and i != 8):
			continue
		spawn_beast(i)

func spawn_beast(id: int) -> void:
	var at: Vector3 = Vector3(-2.5,0,-3.4) if id == 0 and opening != null else SPAWNS[id]
	spawn_wild(id,SPECIES[id],at)

func spawn_wild(id: int, species: int, at: Vector3) -> Beast:
	var beast := Beast.new()
	add_child(beast)
	beast.build(species)
	beast.id = id
	beast.seen = seen.has(beast.kind)
	beast.home = L.grounded(at)
	beast.rotation.y = 2.15 if id == 0 else id*1.7
	seat_beast(beast)
	beasts.append(beast)
	return beast

# An animal set down with its silhouette through a trunk or a shrine stone is lost: the same gate that
# keeps bodies out of stone has no step and no turn that frees a body already inside it, so the beast
# stands as a statue for the rest of the run, never roams, and never starts the attack the encounter
# was built for. Set it down facing a way that fits, and where the ground itself has no room, carry the
# body clear of what holds it and let that be its territory instead of the monument.
func seat_beast(beast: Beast) -> void:
	var obstacles := combat.scenery(beast.home)
	for heading in range(8):
		var yaw: float = beast.rotation.y+TAU*float(heading)/8.0
		if body_fits(beast.home,yaw,beast.kind,obstacles):
			fit_beast(beast,beast.home,yaw)
			return
	var away := combat.body_release(beast.home,beast.rotation.y,beast.kind,obstacles)
	var drift := Vector3(away.x,0.0,away.y)
	if drift.length_squared() < 0.000001:
		fit_beast(beast,beast.home,beast.rotation.y)
		return
	drift = drift.normalized()
	for ring in range(1,5):
		var seat := L.grounded(beast.home+drift*float(ring)*1.1)
		for heading in range(8):
			var yaw: float = beast.rotation.y+TAU*float(heading)/8.0
			if body_fits(seat,yaw,beast.kind,combat.scenery(seat)):
				beast.home = seat
				fit_beast(beast,seat,yaw)
				return
	var outer := L.grounded(beast.home+drift*5.5)
	beast.home = outer
	fit_beast(beast,outer,beast.rotation.y)

func fit_beast(beast: Beast, at: Vector3, yaw: float) -> void:
	beast.position = at
	beast.rotation.y = yaw

# The post calls every beast a step off its den so the traveler never wakes beneath one. Take the step
# only where the silhouette clears what stands there and otherwise leave the animal on the seat it was
# given: terrain keeps its veto over a pose for the rest of the run, so a body set down inside a rock
# is a statue that never roams and never attacks.
func rest_beast(beast: Beast, at: Vector3) -> void:
	for heading in range(8):
		var yaw: float = beast.rotation.y+TAU*float(heading)/8.0
		if body_fits(at,yaw,beast.kind,combat.scenery(at)):
			fit_beast(beast,at,yaw)
			return
	fit_beast(beast,beast.home,beast.rotation.y)

func _input(event: InputEvent) -> void:
	if demo_mode or preparing_camera:
		return
	if event is InputEventMouseMotion and not paused:
		if OS.has_feature("web"):
			if right_held:
				if (event.position - right_press_pos).length() >= 6.0 or Time.get_ticks_msec() - right_press_ms >= 220:
					right_dragged = true
				yaw -= event.relative.x*0.004
				pitch = clampf(pitch+event.relative.y*0.003,0.05,0.92)
			elif capture_on and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				yaw -= event.relative.x*0.004
				pitch = clampf(pitch+event.relative.y*0.003,0.05,0.92)
		elif capture_on:
			yaw -= event.relative.x*0.004
			pitch = clampf(pitch+event.relative.y*0.003,0.05,0.92)
	if contract != null and contract.active():
		if event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_E: contract.answer()
				KEY_ESCAPE: contract.cancel("已收印 · 契印未消耗")
				KEY_F5: save_game(true,"manual_key")
		return
	if habitat != null and not habitat.task.is_empty():
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode == KEY_ESCAPE or event.physical_keycode == KEY_SPACE:
				habitat.cancel_task("动作已取消 · 材料留在行囊")
				get_viewport().set_input_as_handled()
			elif event.physical_keycode == KEY_F5:
				save_game(true,"manual_key")
		return
	if event is InputEventMouseButton and not paused:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if OS.has_feature("web"):
				if event.pressed:
					right_held = true
					right_dragged = false
					right_press_pos = event.position
					right_press_ms = Time.get_ticks_msec()
				else:
					var was_drag := right_dragged or (Time.get_ticks_msec() - right_press_ms >= 250)
					right_held = false
					right_dragged = false
					if was_drag:
						capture_on = false
						Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
					else:
						capture_on = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
						if capture_on:
							capture_grace_ms = Time.get_ticks_msec() + 350
						Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture_on else Input.MOUSE_MODE_VISIBLE
					playtest.emit("camera_input",{"mouse_capture":capture_on})
			elif event.pressed:
				capture_on = not capture_on
				playtest.emit("camera_input",{"mouse_capture":capture_on})
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture_on else Input.MOUSE_MODE_VISIBLE
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			playtest.emit("input",{"action":"strike","device":"mouse"})
			strike()
	if event is InputEventKey and event.physical_keycode == KEY_H and tactics != null:
		if not event.pressed:
			tactics.stop_guard()
		elif not paused and not event.echo and not cinematic:
			tactics.start_guard()
		if not paused:
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if life != null and event.physical_keycode == KEY_I and (not paused or pages.current in [&"life",&"workshop"]):
			page_action(&"resume") if paused else open_page(&"life")
			get_viewport().set_input_as_handled()
			return
		if habitat != null and not paused and event.physical_keycode in [KEY_O,KEY_K,KEY_M]:
			var shortcut: StringName = {KEY_O:&"equipment",KEY_K:&"construction",KEY_M:&"trail"}[event.physical_keycode]
			open_page(shortcut)
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_G and not practice and (not paused or pages.current == &"roster"):
			if paused:
				resume_play()
			else:
				roster_species = maxi(0,active)
				open_page(&"roster")
			get_viewport().set_input_as_handled()
			return
		if pages.current == &"roster" and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_6:
			roster_species = event.physical_keycode-KEY_1
			if party.has(roster_species):
				roster_action(&"roster_deploy")
			else:
				open_page(&"roster")
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode in [KEY_ESCAPE,KEY_TAB]:
			toggle_pause()
			get_viewport().set_input_as_handled()
			return
		if paused:
			return
		if event.physical_keycode == KEY_F5:
			playtest.emit("input",{"action":"save","device":"keyboard"})
			save_game(true,"manual_key")
		if event.physical_keycode == KEY_F9 and OS.is_debug_build():
			cinematic = not cinematic
		match event.physical_keycode:
			KEY_F1: hud.reveal()
			KEY_F2: toggle_opening_hints()
			KEY_N:
				use_jade_seal = jade_seals > 0 and not use_jade_seal
				notify("选用青玉契印 · 余 %d" % jade_seals if use_jade_seal else "选用木纹契印 · 余 %d" % tokens)
			KEY_E: playtest_input("interact",interact)
			KEY_F: playtest_input("art",skill)
			KEY_R: playtest_input("ride",ride)
			KEY_T: playtest_input("feed",feed)
			KEY_Q: playtest_input("switch_partner",cycle)
			KEY_V: playtest_input("partner_order",cycle_order)
			KEY_SPACE: playtest_input("dodge",dodge)
			KEY_J: playtest_input("strike",strike)
			KEY_B:
				if tactics != null:
					tactics.swap()
			KEY_Z:
				if tactics != null:
					tactics.examine()
			KEY_U:
				if frontier != null and not cinematic:
					frontier.begin_thrust()
			KEY_Y:
				if frontier != null:
					tactics.toggle_ammo()
			KEY_C:
				if life != null and not cinematic:
					var mined := frontier.mine() if frontier != null else ""
					if not mined.is_empty():
						notify(mined)
					elif habitat == null or not habitat.try_gather():
						notify(life.gather(self))
			KEY_X:
				if life != null and not cinematic:
					notify(life.eat())
			KEY_L:
				if life != null and not cinematic:
					if life.gear.has("lantern"):
						life.daylight_lamp = not life.daylight_lamp
						life.update_world(self)
						notify("点亮行灯" if life.daylight_lamp else "熄灭行灯")
					else:
						notify("在 I 旅人行囊制作行灯。")

func playtest_input(action: String, execute: Callable) -> void:
	if playtest.enabled:
		playtest.emit("input",{"action":action,"device":"keyboard","state":playtest_state()})
	execute.call()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		right_held = false
		right_dragged = false
		capture_on = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(pages) and not demo_mode and pages.current not in [&"title",&"failure"] and hp > 0.0:
		save_game(false,"window_close")

func _process(_delta: float) -> void:
	if OS.has_feature("web") and capture_on and not paused and Time.get_ticks_msec() > capture_grace_ms and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		capture_on = false
	if title_scene != null and pages.current == &"title":
		title_scene.tick(self,_delta)
	if not game_audio.music.is_empty() and is_instance_valid(player):
		update_soundscape(_delta)
	if not playtest.ai_run.is_empty():
		playtest.observe_ai(self)

func update_soundscape(delta: float) -> void:
	if field_listener != null:
		field_listener.position = player.position+Vector3.UP*1.48
		field_listener.rotation.y = yaw
	audio_workshop_time = maxf(0.0, audio_workshop_time - delta)
	var at := player.position
	var page := pages.current
	var darkness := life.night() if life != null else dusk
	var wet := life != null and life.weather() == 2
	var lake_distance := Vector2(at.x, at.z).distance_to(AudioTopography.TARN)
	var water := 1.0 - smoothstep(5.0, 21.0, lake_distance)
	var animal := target.position if is_instance_valid(target) else Vector3.INF
	var cue := audio_cue(page, darkness, wet)
	game_audio.tick(delta, cue, darkness, wet, water, at,
		paused or cue in ["ritual", "boss", "battle", "danger", "chapter"], animal)

func audio_cue(page: StringName, darkness: float, wet: bool) -> String:
	if audio_title_family or page == &"title":
		return "title"
	if finale_time > 0.0 or page == &"complete":
		return "chapter"
	if page == &"failure":
		return ""
	if contract != null and contract.active():
		return "ritual"
	if not paused and combat.guardian.nearby():
		return "boss"
	if not paused and is_instance_valid(target) and target.hp > 0.0:
		var distance := target.position.distance_to(player.position)
		if distance < 13.0:
			if target.move_age >= 0.0 or target.windup > 0.0 or target.hp < Beast.HEALTH[target.kind]:
				return "battle"
			if target.wild_engaged or distance < 5.0:
				return "danger"
	if audio_workshop_time > 0.0 or page in [&"craft", &"site_bench", &"site_kiln", &"workshop"]:
		return "workshop"
	if paused and page not in [&"life", &"site_fire", &"site_bed"]:
		return game_audio.current
	if mounted:
		return "ride"
	if player.position.distance_to(L.START) < 11.0 or player.position.distance_to(Journey.CAMP) < 12.0:
		return "camp"
	if wet:
		return "rain"
	# Hysteresis avoids a dawn/dusk cue flip at the edge of the visual blend.
	if darkness > (0.36 if game_audio.current == "night" else 0.64):
		return "night"
	return "heights" if region_at_player() in [2, 4, 6] else "valley"

func _physics_process(delta: float) -> void:
	var recorded_direction := life_showcase.update(self,delta) if life_showcase != null else Vector3.ZERO
	if menu_capture:
		advance_menu_capture(delta)
	if not is_instance_valid(player) or paused:
		return
	t += delta
	# Dusk settles in past Guixu Gate and lifts again if the player walks back:
	# a change in the place, not a filter over the camera.
	if journey != null and not demo_mode:
		var want_dusk := 1.0 if player.position.z < -88.0 else 0.0
		if absf(dusk-want_dusk) > 0.001:
			dusk = move_toward(dusk,want_dusk,delta*0.5)
			if life == null:
				L.set_dusk(self,dusk)
	playtest.advance(delta)
	if practice_finish > 0.0:
		practice_finish -= delta
		if practice_finish <= 0.0:
			open_page(&"complete")
			return
	if finale_time > 0.0:
		finale_time -= delta
		yaw += delta*0.12
		if finale_time <= 0.0:
			cinematic = false
			playtest.emit("chapter_complete",{"chapter":"jianmu","party":party.keys(),"seals":seals.keys()})
			if not demo_mode or menu_capture:
				open_page(&"complete")
				pages.feedback("建木天门已点亮 · 山海行记续章完成")
				return
	attack_cd = maxf(0,attack_cd-delta)
	skill_cd = maxf(0,skill_cd-delta)
	explore_cd = maxf(0.0,explore_cd-delta)
	dodge_cd = maxf(0,dodge_cd-delta)
	dodge_time = maxf(0,dodge_time-delta)
	hero_recovery = maxf(0.0,hero_recovery-delta)
	combat_hit_pose_left = maxf(0.0,combat_hit_pose_left-delta)
	invuln = maxf(0,invuln-delta)
	combat.guardian.tick(delta)
	recoil = move_toward(recoil,0.0,delta*4.0)
	knock = knock.move_toward(Vector3.ZERO,delta*21.0)
	toast_time = maxf(0,toast_time-delta)
	focus_time = maxf(0,focus_time-delta)
	bond_settle = maxf(0,bond_settle-delta)
	var direction := Vector3.ZERO
	var sprint := Input.is_physical_key_pressed(KEY_SHIFT) or (life_showcase is FrontierShowcase and life_showcase.expansion != null)
	if demo_mode and showcase != null:
		direction = showcase.update(delta)
		sprint = true
	else:
		var turn := float(Input.is_physical_key_pressed(KEY_LEFT))-float(Input.is_physical_key_pressed(KEY_RIGHT))
		yaw += turn*delta*2.0
		direction = movement_input() if life_showcase == null else recorded_direction
	var ride_drive := direction.length_squared() > 0.25 and not demo_mode
	if dodge_time > 0:
		direction = dodge_dir
	var duel := combat.guardian.nearby() and not mounted
	if life != null and not life.can_sprint():
		sprint = false
	var speed := (5.35 if sprint else 3.75) if duel else (5.9 if sprint else 3.9)
	if contract != null and contract.active():
		direction = Vector3.ZERO
		player.show_labor("bond",ContractRitual.DURATION-contract.age)
	if habitat != null and not habitat.task.is_empty():
		direction *= 0.10
	if frontier != null and frontier.strike_time > 0.0:
		direction *= 0.17
	if tactics != null and tactics.guard_holding:
		speed *= 0.55
	if tactics != null and not mounted and tactics.shot_bracing():
		speed *= 0.50
	if mounted:
		speed = [11.4,14.6,10.2,12.0,8.4,11.0][active] if sprint else [8.0,9.7,7.4,8.4,6.2,7.8][active]
	if environment_art != null and not duel:
		speed *= Topography.travel_speed(player.position,direction,active if mounted else -1,L)
		speed *= expedition.travel_modifier(self,direction)
	var in_wind := Routes.in_crosswind(player.position)
	if in_wind and not Capabilities.can_traverse(active,&"headwind_slope",mounted):
		speed *= 0.57
		direction = direction.lerp(Vector3.LEFT,direction.length()*0.18)
	if dodge_time > 0:
		speed = (10.6+3.8*sin(PI*clampf(dodge_time/0.28,0.0,1.0))) if duel else 14.5
	var locked := combat.staff_age >= 0.0
	if locked and dodge_time <= 0.0:
		speed *= 0.27
		player.rotation.y = lerp_angle(player.rotation.y,combat.staff_yaw,1.0-exp(-delta*23.0))
	var rushing := false
	if mounted and not boarding() and companion.move_age >= 0.0 and dodge_time <= 0.0:
		direction = combat.mounted_rush(companion)
		rushing = direction.length_squared() > 0.01
		speed = 11.8 if rushing else 0.0
	if combat.guardian.hero_stun > 0.0:
		speed *= 0.17
	if hero_recovery > 0.0 and not mounted:
		speed *= 0.36
	var traction := 13.0
	if duel:
		traction = 18.0 if dodge_time > 0.0 else (8.0 if direction.dot(velocity) < 0.0 else 10.5)
	elif not mounted and dodge_time <= 0.0:
		if direction.length_squared() < 0.01:
			traction = 22.0
		elif direction.dot(velocity) < -0.25:
			traction = 17.0
	velocity = velocity.lerp(direction*speed,1.0-exp(-delta*traction))
	var facing_held := tactics != null and (tactics.guard_holding or tactics.shot_bracing()) and not mounted and dodge_time <= 0.0
	if direction.length_squared() > 0.01 and not locked and not facing_held and (frontier == null or frontier.strike_time <= 0.0):
		player.rotation.y = lerp_angle(player.rotation.y,heading(direction),1.0-exp(-delta*13.0))
	var floor_pos := L.grounded(companion.position if mounted else player.position)
	var old_floor := floor_pos
	var next := floor_pos+(velocity+knock+combat.staff_step())*delta
	next.x = clampf(next.x,-53,53)
	next.z = clampf(next.z,-238,38)
	if boarding():
		reset_ride_recovery()
		velocity = Vector3.ZERO
		floor_pos = advance_boarding(delta)
	else:
		next = combat.player_move(floor_pos,next,mounted)
		var intended := next
		var can_cross := Capabilities.can_traverse(active,&"ember_path",mounted)
		next = Routes.constrain(floor_pos,next,can_cross)
		var north_ember_block := not can_cross and next != intended and absf(next.x-Routes.EMBER_GAP.x) <= 1.4
		if north_ember_block:
			ember_warning_until = t+1.2
		# A sealed shortcut is not a stuck ride; don't let recovery move it through.
		if north_ember_block or (intended != next and Routes.in_southern_embers(intended)):
			ride_drive = false
			mount_stall = 0.0
		if journey != null:
			var gate_approach := next
			next = journey.constrain_stone(floor_pos,next,Space.BODY_RADIUS[active] if mounted else Space.WALK_RADIUS)
			next = expedition.constrain(self,floor_pos,next)
			if next != gate_approach:
				ride_drive = false
				mount_stall = 0.0
			var wanted := next
			next = Topography.keep_to_bank(floor_pos,wanted,L,active if mounted else -1)
			if next != wanted and Topography.jianhu_depth(wanted,L) > Topography.WADE_LIMIT:
				expedition.warn_water(self)
				# An intentional barrier is not a stuck mount. Don't teleport the
				# rider to a previous checkpoint while they keep steering into it.
				ride_drive = false
				mount_stall = 0.0
		floor_pos = L.grounded(next)
		if mounted:
			var voluntary := ride_drive and combat.guardian.hero_stun <= 0.0 and knock.length_squared() < 0.04 \
				and dodge_time <= 0.0 and not locked and companion.move_age < 0.0
			var refuge := ride_recovery(old_floor,floor_pos,voluntary,delta)
			if refuge != floor_pos:
				# Both bodies and downstream route checks start from the same recovered ground anchor.
				floor_pos = refuge
				old_floor = refuge
				companion.position = refuge
				velocity = Vector3.ZERO
		player.position = floor_pos
		if is_instance_valid(companion):
			update_companion(delta,floor_pos,Space.flat(floor_pos-old_floor).length()/delta,rushing)
	var traveled := Space.flat(floor_pos-old_floor).length()/delta if not boarding() else 0.0
	var evade := sin(PI*clampf(dodge_time/(0.28 if duel else 0.23),0.0,1.0)) if not mounted else 0.0
	player.dodge_weight = lerpf(player.dodge_weight,evade,1.0-exp(-delta*23.0))
	var rush_pose := 1.0 if rushing else (0.27 if mounted and active == 0 and velocity.length() > 7.5 else 0.0)
	player.mount_weight = lerpf(player.mount_weight,rush_pose,1.0-exp(-delta*17.0))
	if tactics != null:
		tactics.tick(delta)
		tactics.sync()
	if frontier != null:
		player.pike_head.visible = life.gear.has("pike")
		player.staff_tip.visible = not player.pike_head.visible
		var pose := 1.0-frontier.strike_time/0.38 if frontier.strike_time > 0.0 else 0.0
		player.pike_pose = pose if frontier.strike_time > 0.0 else move_toward(player.pike_pose,0.0,delta*7.0)
	player.animate(delta,traveled,rider_blend,combat.staff_pose(delta),recoil,board_side if boarding() else 0.0,combat_hit_pose_left)
	combat.trace_staff()
	footstep_time -= delta
	var planted_step := player.footfalls > 0 if not mounted else companion.stepper.contacts > 0
	if planted_step and traveled > 0.75 and footstep_time <= 0.0:
		# Cadence tops out at 4.10 Hz and both feet land, so a sprint fires eight
		# footfalls a second. The old 0.135 s gate was shorter than one stride and
		# let every one of them through.
		footstep_time = 0.15 if mounted else 0.19
		var contacts: PackedVector3Array = companion.stepper.contact_points if mounted else player.steps.contact_points
		var contact := contacts[0] if not contacts.is_empty() else floor_pos
		play_sound("hoof" if mounted else "foot",contact)
	update_wild(delta,floor_pos)
	if contract != null and contract.active():
		contract.tick(delta)
	if journey != null:
		journey.update(self,old_floor,floor_pos,delta)
		expedition.update(self,delta)
		if trails != null:
			trails.update(self,delta)
		studies.update(self)
		environment_art.update(floor_pos,t)
	update_camera(delta)
	update_effects(delta)
	update_falls(delta)
	if bond_moment != null:
		bond_moment.tick(delta)
	combat.vfx.advance(delta)
	if life != null and not cinematic:
		var was_hungry := life.hungry()
		if status_damage_age >= 0.0:
			status_damage_age = fmod(status_damage_age+delta,1.15)
		life.tick(self,delta,direction.length_squared() > 0.01,sprint)
		if hp <= 0.0:
			collapse()
			return
		if life.hungry() and not was_hungry:
			notify("饱足耗尽 · 无法疾行，生命持续下降，力竭即止 · X 进食")
		if frontier != null:
			frontier.tick(delta)
		if habitat != null:
			habitat.tick(delta)
	if tutorial != null:
		tutorial.tick(delta,traveled*delta if mounted else 0.0)
	if opening != null:
		opening.tick()
	update_hud(delta)
	if playtest.enabled:
		playtest.observe_resources(hp,fruit,tokens)
		if playtest_region != hud.area.text:
			playtest_region = hud.area.text
			playtest.emit("region_enter",{"region":playtest_region,"position":PlaytestLog.point(player.position)})
		var held := ""
		for key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			if Input.is_physical_key_pressed(key):
				held += OS.get_keycode_string(key)+" "
		playtest.sample(self,held.strip_edges(),sprint)
		observe_playtest_partner()
	for i in range(orbs.size()):
		orbs[i].position.y = 1.82+sin(t*2.3+i)*0.29
		orbs[i].rotation.y = t*0.65
		orbs[i].scale = Vector3.ONE*(1.2 if seals.has(i) else 0.63)

func reset_ride_recovery() -> void:
	mount_stall = 0.0
	mount_idle = 0.0
	mount_trail.clear()

func ride_recovery(previous: Vector3, at: Vector3, driving: bool, delta: float) -> Vector3:
	if not driving:
		mount_idle += delta
		if mount_idle >= 0.15:
			mount_stall = 0.0
		elif mount_stall > 0.0:
			mount_stall += delta
		return at
	mount_idle = 0.0
	if mount_stall == 0.0:
		mount_stall_origin = previous
	# Measure net displacement across input attempts, including sub-frame obstacle jitter.
	if Space.flat(at-mount_stall_origin).length_squared() >= 0.36:
		mount_stall = 0.0
		if mount_trail.is_empty() or Space.flat(at-mount_trail[-1]).length_squared() >= 4.0:
			mount_trail.append(at)
			if mount_trail.size() > 8:
				mount_trail.pop_front()
		return at
	mount_stall += delta
	if mount_stall < 2.5:
		return at
	var refuge := Vector3.INF
	for i in range(mount_trail.size()-1,-1,-1):
		var candidate := mount_trail[i]
		var gap := Space.flat(candidate-at).length_squared()
		if gap >= 2.25 and gap <= 900.0 and ride_refuge_clear(candidate):
			refuge = candidate
			break
	# A bank can clamp both movement axes after entering deep water at a corner.
	# With no recent dry trail, look for the nearest legal bank before falling back to a shrine.
	var ahead := at+velocity.slide(Vector3.UP).normalized()*0.45
	if refuge == Vector3.INF and (not Topography.can_stand(at,L) or not Topography.can_stand(ahead,L)):
		for radius: float in [1.6,2.4,3.2,4.8,6.4]:
			for sector in range(12):
				var candidate := L.grounded(at+Vector3.BACK.rotated(Vector3.UP,TAU*sector/12.0)*radius)
				if Routes.constrain(at,candidate,Capabilities.can_traverse(active,&"ember_path",mounted)) != candidate or (journey != null and not journey.boarding_lane_clear(at,candidate)):
					continue
				if ride_refuge_clear(candidate) and dry_ride_margin(candidate):
					refuge = candidate
					break
			if refuge != Vector3.INF:
				break
	if refuge == Vector3.INF and not practice:
		for offset: Vector3 in [Vector3(0,0,6.2),Vector3(6.2,0,0),Vector3(-6.2,0,0),Vector3(0,0,-6.2)]:
			var candidate := L.grounded(L.SHRINES[checkpoint]+offset)
			if Space.flat(candidate-at).length_squared() >= 2.25 and ride_refuge_clear(candidate):
				refuge = candidate
				break
	if refuge == Vector3.INF:
		mount_stall = 0.0
		return at
	playtest.emit("mount_stuck",{"from":PlaytestLog.point(at),"to":PlaytestLog.point(refuge),"drive_s":mount_stall})
	notify("坐骑受困 · 已回到路面",2.6)
	reset_ride_recovery()
	return refuge

func ride_refuge_clear(at: Vector3) -> bool:
	return Topography.can_stand(at,L) and body_fits(at,companion.rotation.y,active,combat.blockers(at,companion))

func dry_ride_margin(at: Vector3) -> bool:
	for offset: Vector3 in [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT]:
		if not Topography.can_stand(at+offset*0.85,L):
			return false
	return true

func movement_input() -> Vector3:
	var local := Vector3(
		float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,
		float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	return local.normalized().rotated(Vector3.UP,yaw)

func heading(direction: Vector3) -> float:
	return atan2(-direction.x,-direction.z)

func update_camera(delta: float, instant := false) -> void:
	if title_scene != null and pages.current == &"title":
		return
	if hero_shot and is_instance_valid(player):
		update_hero_shot_camera(delta,instant)
		return
	combat_view = practice or showcase is GuardianDemo or showcase is PartnerDemo or showcase is DuelDemo or (is_instance_valid(target) and target.id == 8)
	camera_contact = move_toward(camera_contact,0.0,delta*4.6)
	var pulse := sin(PI*camera_contact)*camera_contact
	if framing != null and not reference_view:
		update_journey_camera(delta,instant,pulse)
		return
	var look := player.position+Vector3(0,0.87 if mounted else 1.18,0)
	if not instant:
		var lead := player.steps.velocity.limit_length(5.0)*(0.073 if not mounted else 0.105)
		look += lead*(0.54 if combat_view else 1.0)
	if is_instance_valid(target):
		if demo_mode and focus_time > 0 and not showcase is GuardianDemo:
			look = look.lerp(target.position+Vector3(0,1.7,0),0.52)
		elif target.id == 8:
			var offset := (target.position-player.position).slide(Vector3.UP)
			if offset.length() < 9.0 and offset.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP,yaw)) > 0.54:
				look += offset.limit_length(4.0)*0.23
				look.y += (0.13+target.flight*0.24)*(1.0-smoothstep(3.0,9.0,offset.length()))
	var exploring_at_speed := environment_art != null and mounted and not combat_view and not boarding()
	var gait_lens := smoothstep(6.5,14.5,velocity.slide(Vector3.UP).length()) if exploring_at_speed else 0.0
	var distance := camera_distance+(0.70 if mounted else 0.0)+gait_lens*0.64
	var read_fox := tactical_camera() and is_instance_valid(companion) and companion.kind == 0 and not mounted
	if read_fox:
		distance += 0.44
	if combat_view:
		distance += 0.30 if not portrait else 0.95
		distance += pulse*[0.06,0.14,-0.10,0.20,0.0,0.09][camera_contact_style]
	var orbit := Vector3(0,sin(pitch)*distance+1.1-gait_lens*0.18,cos(pitch)*distance)
	if combat_view:
		orbit.y += 0.76+(0.26*pulse if camera_contact_style == 3 else 0.0)
	if read_fox:
		orbit.y += 0.28
	var shoulder := choose_combat_shoulder(look,orbit) if combat_view else 0.0
	camera_shoulder = lerpf(camera_shoulder,shoulder,1.0 if instant else 1.0-exp(-delta*6.0))
	var desired := look+orbit.rotated(Vector3.UP,yaw+camera_shoulder)
	desired.y = maxf(desired.y,L.elevation(desired.x,desired.z)+1.1)
	var exploring := environment_art != null and not combat_view
	var blend := 1.0 if instant else 1.0-exp(-delta*9.0)
	var open_fraction := exploration_clearance(look,desired) if exploring else camera_clearance(look,desired)
	var pinched := exploring and open_fraction < 0.83
	if pinched:
		var rear := desired-look
		for angle in [0.0,-0.62,0.62,-1.07,1.07]:
			var alternate := look+rear.rotated(Vector3.UP,angle)+Vector3.UP*1.68
			var clearance := exploration_clearance(look,alternate)
			if clearance > open_fraction+0.12:
				desired = alternate
				open_fraction = clearance
			if open_fraction >= 0.99:
				break
	desired = look.lerp(desired,open_fraction)
	if open_fraction < 0.99 or pinched:
		blend = maxf(blend,0.74)
	var next_camera := camera.position.lerp(desired,blend)
	if exploring:
		next_camera = look.lerp(next_camera,exploration_clearance(look,next_camera))
	if tactical_camera():
		# A safe destination can still cross a column mid-shoulder change.
		next_camera = look.lerp(next_camera,camera_clearance(look,next_camera))
		var head := guardian_camera_head()
		var clearance := camera_clearance(head,next_camera)
		if clearance < 0.99:
			var shoulder_goal := look+orbit.rotated(Vector3.UP,yaw+shoulder)
			shoulder_goal = look.lerp(shoulder_goal,camera_clearance(look,shoulder_goal))
			if camera_clearance(head,shoulder_goal) >= 0.99:
				var bridge := next_camera.move_toward(shoulder_goal,0.38)
				if camera_clearance(look,bridge) >= 0.99 and camera_clearance(head,bridge) > clearance:
					next_camera = bridge
	camera.position = next_camera
	if camera.position.distance_squared_to(look) > 0.01:
		camera.look_at(look)
	camera.fov = lerpf(camera.fov,(51.0 if portrait else 56.0)+(6.0 if mounted else 0.0)+2.4*gait_lens,blend)

func update_hero_shot_camera(delta: float, instant: bool) -> void:
	# Fixed ground-level framing for cover art. No compose(), no clearance
	# lifting, no shoulder search -> the silhouette and face stay large.
	var look := player.position+Vector3(0,1.15 if mounted else 1.25,0)
	var ally: Node3D = companion
	if mounted and is_instance_valid(ally):
		look = ally.position+Vector3(0,1.05,0)
	elif is_instance_valid(ally) and ally.position.distance_squared_to(player.position) < 64.0:
		look = look.lerp(ally.position+Vector3(0,1.0,0),0.32)
	if is_instance_valid(target) and demo_mode:
		look = look.lerp(target.position+Vector3(0,1.35,0),0.28)
	var dist := hero_distance
	var orbit := Vector3(0,sin(hero_pitch)*dist+0.55,cos(hero_pitch)*dist)
	var desired := look+orbit.rotated(Vector3.UP,hero_yaw)
	desired.y = maxf(desired.y,L.elevation(desired.x,desired.z)+0.6)
	var blend := 1.0 if instant else 1.0-exp(-delta*9.0)
	camera.position = camera.position.lerp(desired,blend)
	if camera.position.distance_squared_to(look) > 0.01:
		camera.look_at(look)
	camera.fov = lerpf(camera.fov,hero_fov,blend)

func update_journey_camera(delta: float, instant: bool, pulse: float) -> void:
	var ride := smoothstep(0.0,1.0,rider_blend)
	var pace := smoothstep(5.8,14.6,velocity.slide(Vector3.UP).length())*ride
	var distance := camera_distance+0.64+0.55*ride+0.15*framing.encounter_mix+0.5*pace+0.10*pulse
	if bond_moment != null:
		distance -= bond_moment.push()
	var orbit := Vector3(0,sin(pitch-0.055)*distance+0.44,cos(pitch-0.055)*distance)
	camera.position = framing.compose(self,orbit,delta,instant)
	if life != null and life.ground_material != null:
		var ground_mat: ShaderMaterial = life.ground_material
		var at := player.position
		var clearance := maxf(0.0,at.y-L.elevation(at.x,at.z))
		ground_mat.set_shader_parameter("traveler_contact",Vector4(at.x,at.z,0.86,(1.0-smoothstep(0.10,0.65,clearance))*0.48))
		var contact := Vector4.ZERO
		if is_instance_valid(companion):
			var ally_at := companion.position
			var width: float = Space.BODY_RADIUS[companion.kind]*1.3
			contact = Vector4(ally_at.x,ally_at.z,maxf(width,0.75),0.42)
		ground_mat.set_shader_parameter("companion_contact",contact)
	if camera.position.distance_squared_to(framing.aim) > 0.01:
		camera.look_at(framing.aim)
	var lens := (51.0 if portrait else 58.0)+4.5*ride+1.6*pace+2.5*framing.encounter_mix
	camera.fov = lerpf(camera.fov,lens,framing.weight(delta,6.5,instant))

func exploration_clearance(look: Vector3, destination: Vector3) -> float:
	var available := camera_clearance(look,destination)
	for i in range(1,13):
		var fraction := float(i)/12.0
		var sample := look.lerp(destination,fraction)
		if fraction >= available:
			break
		if sample.y < L.elevation(sample.x,sample.z)+0.32:
			return maxf(0.15,fraction-0.09)
	return available

func choose_combat_shoulder(look: Vector3, orbit: Vector3) -> float:
	var candidates: Array[Beast] = [companion,target]
	var best_angle := 0.0
	var best_cost := INF
	for angle: float in [0.0,-0.46,0.46,-0.86,0.86,-1.16,1.16]:
		var destination := look+orbit.rotated(Vector3.UP,yaw+angle)
		var open_fraction := camera_clearance(look,destination)
		var clipping := (1.0-open_fraction)*1.3
		destination = look.lerp(destination,open_fraction)
		var cost := clipping+absf(angle)*0.14+absf(angle-camera_shoulder)*0.19
		for actor in candidates:
			if not is_instance_valid(actor):
				continue
			var height := 1.0 if actor.kind == 0 else 1.43
			var body := actor.position+Vector3.UP*height
			var start := look+(destination-look).normalized()*(1.45 if actor == companion and mounted else 0.68)
			cost += screen_obstruction(body,start,destination,1.12)
			var rear := actor.global_basis.z.normalized()
			var head := body-rear*(1.31 if actor.kind == 0 else 1.68)+Vector3.UP*0.55
			cost += screen_obstruction(head,start,destination,0.92)*0.86
			var tail := body+rear*(2.2 if actor.kind == 0 else 1.71)+Vector3.UP*0.56
			cost += screen_obstruction(tail,start,destination,1.70 if actor.kind == 0 else 1.18)
		if tactical_camera():
			cost += tactical_occlusion(destination)
		if cost < best_cost:
			best_cost = cost
			best_angle = angle
	return best_angle

func tactical_camera() -> bool:
	return is_instance_valid(target) and target.id == 8 and not combat.guardian.controlled_drill

func guardian_camera_head() -> Vector3:
	return target.position-target.global_basis.z.normalized()*1.42+Vector3.UP*1.97

func tactical_occlusion(destination: Vector3) -> float:
	var boss_head := target.position-target.global_basis.z*1.38+Vector3.UP*1.85
	var hero_chest := player.position+Vector3.UP*1.12
	var cost := (1.0-camera_clearance(boss_head,destination))*2.8
	cost += (1.0-camera_clearance(hero_chest,destination))*3.4
	if not is_instance_valid(companion) or companion.kind != 0 or mounted:
		return cost
	var fox_body := companion.position+Vector3.UP*0.93
	var tail := fox_body+companion.global_basis.z*2.0+Vector3.UP*0.54
	cost += screen_obstruction(fox_body,boss_head,destination,1.02)*1.35
	cost += screen_obstruction(tail,boss_head,destination,1.43)*1.45
	cost += screen_obstruction(tail,hero_chest,destination,1.61)*1.15
	return cost

func screen_obstruction(point: Vector3, start: Vector3, end: Vector3, radius: float) -> float:
	var closest := Geometry3D.get_closest_point_to_segment(point,start,end)
	return maxf(0.0,radius-closest.distance_to(point))

func update_companion(delta: float, floor_pos: Vector3, speed: float, rushing: bool) -> void:
	var clear := companion_clear_time > 0.0 and not mounted
	companion_clear_time = maxf(0.0,companion_clear_time-delta)
	var combat_tail := 0.62 if companion.kind == 0 and combat.guardian.nearby() else 0.0
	companion.tail_focus = lerpf(companion.tail_focus,1.0 if clear or rushing else combat_tail,1.0-exp(-delta*10.0))
	if mounted:
		var angular_change := angle_difference(presentation_yaw,player.rotation.y)
		companion.position = floor_pos
		companion.attention = move_toward(companion.attention,0.0,delta*4.6)
		companion.yield_pose = move_toward(companion.yield_pose,0.0,delta*4.6)
		if companion.move_age < 0.0:
			combat.turn(companion,player.rotation.y,delta*2.8)
		else:
			combat.advance_move(companion,floor_pos,delta)
		presentation_yaw = companion.rotation.y
		companion.bank = lerpf(companion.bank,clampf(angular_change*0.85,-0.11,0.11),1.0-exp(-delta*6.5))
		companion.moving = speed if companion.move_age < 0.0 or rushing else 0.0
		update_beast_pose(companion,delta)
		player.rotation.y = companion.rotation.y if combat.staff_age < 0.0 else player.rotation.y
		player.position = rider_root(companion.seat())
		player.set_saddle_offset(Vector3.ZERO,companion.slope,companion.bank)
		rider_blend = 1.0
	else:
		player.set_saddle_offset(Vector3.ZERO,0.0,0.0)
		companion.bank = lerpf(companion.bank,0.0,delta*8.0)
		var before := companion.position
		if clear and companion.move_age < 0.0 and combat.ally_wait <= 0.0:
			var step := companion_clear_lane*3.8*delta
			combat.move_beast(companion,companion.position+step,delta)
		else:
			var work: Vector3 = habitat.partner_work_point() if habitat != null else Vector3.INF
			if work.is_finite() and combat.ally_wait <= 0.0 and companion.move_age < 0.0 and not life.threatened(self):
				combat.follow(companion,work,delta)
			else:
				combat.brain.step(companion,floor_pos,delta)
		# A following partner can otherwise walk offshore and lose its
		# boarding point just when the traveler needs to switch mounts.
		if journey != null and Topography.jianhu_depth(companion.position,L) > Topography.WADE_LIMIT:
			companion.position = L.grounded(Topography.keep_to_bank(before,companion.position,L))
			companion.moving = Space.flat(companion.position-before).length()/maxf(delta,0.001)
		update_beast_pose(companion,delta)
		rider_blend = 0.0

func update_beast_pose(beast: Beast, delta: float) -> void:
	var ahead := Vector3.FORWARD.rotated(Vector3.UP,beast.rotation.y)*0.72
	var rise := L.grounded(beast.position+ahead).y-L.grounded(beast.position-ahead).y
	beast.slope = lerpf(beast.slope,atan2(rise,1.44),1.0-exp(-delta*10.0))
	beast.animate(delta)

func rider_root(seat: Vector3) -> Vector3:
	return seat-Vector3.UP*0.755

func register_obstacle(at: Vector3, radius: float) -> void:
	spatial_obstacles.append(Space.disc(at,radius))

const CAMERA_BOX := AABB(Vector3(-1,-1,-1),Vector3(2,2,2))
const CAMERA_LANE_LENGTH := 12.0

func register_camera_volume(shape: Transform3D, canopy := false, box := false) -> void:
	var bounds_radius := maxf(shape.basis.x.length(),maxf(shape.basis.y.length(),shape.basis.z.length()))
	if box:
		bounds_radius = (shape.basis.x+shape.basis.y+shape.basis.z).length()
	var volume := {"center":shape.origin,"inverse":shape.affine_inverse(),"canopy":canopy,"box":box,"radius":bounds_radius}
	var first := floori((shape.origin.z-bounds_radius)/CAMERA_LANE_LENGTH)
	var last := floori((shape.origin.z+bounds_radius)/CAMERA_LANE_LENGTH)
	for lane in range(first,last+1):
		if not camera_volumes_by_lane.has(lane):
			camera_volumes_by_lane[lane] = []
		camera_volumes_by_lane[lane].append(volume)

func camera_clearance(from: Vector3, to: Vector3, include_canopy := true) -> float:
	var ray := to-from
	var middle := from+ray*0.5
	var half_length := ray.length()*0.50
	if half_length < 0.001:
		return 1.0
	var best := 1.0
	var first := floori(minf(from.z,to.z)/CAMERA_LANE_LENGTH)
	var last := floori(maxf(from.z,to.z)/CAMERA_LANE_LENGTH)
	for lane in range(first,last+1):
		for volume in camera_volumes_by_lane.get(lane,[]):
			var reach := half_length+float(volume.radius)
			if (not include_canopy and volume.canopy) or middle.distance_squared_to(volume.center) > reach*reach:
				continue
			var fraction := camera_volume_fraction(volume,from,to)
			if fraction > 0.0 and fraction < best:
				best = maxf(0.04,fraction-0.036)
	return best

func camera_volume_fraction(volume: Dictionary, from: Vector3, to: Vector3) -> float:
	var inverse: Transform3D = volume.inverse
	var start := inverse*from
	var vector := inverse*to-start
	if volume.box:
		if CAMERA_BOX.has_point(start):
			return 1.0
		var intersection: Variant = CAMERA_BOX.intersects_segment(start,start+vector)
		return 1.0 if intersection == null else start.distance_to(intersection)/vector.length()
	var c := start.length_squared()-1.0
	var a := vector.length_squared()
	var b := start.dot(vector)
	var discriminant := b*b-a*c
	if c <= 0.0 or a < 0.001 or b >= 0.0 or discriminant < 0.0:
		return 1.0
	return (-b-sqrt(discriminant))/a

func camera_eye_inside(eye: Vector3) -> bool:
	var lane := floori(eye.z/CAMERA_LANE_LENGTH)
	for volume in camera_volumes_by_lane.get(lane,[]):
		var radius: float = volume.radius
		if eye.distance_squared_to(volume.center) > radius*radius:
			continue
		var local: Vector3 = volume.inverse*eye
		if (CAMERA_BOX.has_point(local) if volume.box else local.length_squared() < 1.0):
			return true
	return false

func update_wild(delta: float, floor_pos: Vector3) -> void:
	target = null
	imminent_threat = null
	var closest := 12.0
	var facing := Vector3.FORWARD.rotated(Vector3.UP,player.rotation.y)
	for beast in beasts:
		var relative := beast.position-floor_pos
		var distance_sq := relative.length_squared()
		var local_wildlife := beast.id >= SPAWNS.size()
		var visible_in_range := distance_sq < (676.0 if local_wildlife else 4624.0)
		if beast.visible != visible_in_range:
			beast.visible = visible_in_range
		if distance_sq > (1024.0 if local_wildlife else 6724.0):
			continue
		if distance_sq < 144.0:
			var score := sqrt(distance_sq)+(1.65 if facing.dot(relative) < 0.0 else 0.0)
			if score < closest:
				target = beast
				closest = score
		if distance_sq < 81.0 and not beast.seen:
			beast.seen = true
			if not seen.has(beast.kind):
				seen[beast.kind] = true
				playtest.emit("species_discovered",{"target":beast.id,"species":beast.kind})
				notify("图鉴发现 · "+Beast.NAMES[beast.kind])
		if journey != null:
			journey.look_out(self,beast,floor_pos,delta)
		if contract == null or contract.enemy != beast:
			combat.update_wild(beast,floor_pos,delta)
		if habitat != null and distance_sq < 110.0 and beast.windup > 0.0:
			if imminent_threat == null or beast.windup < imminent_threat.windup:
				imminent_threat = beast
		update_beast_pose(beast,delta)

func unarmed_hint() -> String:
	if mounted:
		return "F 伙伴技 · R 下鞍"
	var cost: Array = Life.RECIPES["staff"].cost
	var wood := mini(int(life.inventory[0]),cost[0])
	var stone := mini(int(life.inventory[1]),cost[1])
	if wood == cost[0] and stone == cost[1]:
		return "I 打开行囊 · 制作行木杖"
	return "C 采集 · 枝木%d/%d 砾石%d/%d" % [wood,cost[0],stone,cost[1]]

func strike() -> void:
	if hero_recovery > 0.0:
		return
	if habitat != null and not habitat.task.is_empty():
		return
	if frontier != null and frontier.strike_time > 0.0:
		return
	if tactics != null:
		if tactics.weapon == "sling" and not mounted:
			tactics.shoot()
			return
		tactics.stop_guard()
	if life != null and not life.gear.has("staff") and (not mounted or tactics != null):
		notify("空手 · "+unarmed_hint())
		return
	combat.start_staff(not demo_mode,Input.is_physical_key_pressed(KEY_SHIFT))

func evaluate_f_action() -> Dictionary:
	return ExploreActions.evaluate_f_action(self)

func skill() -> void:
	var action := evaluate_f_action()
	if ExploreActions.execute(self,action):
		return
	if tactics != null and active >= 0:
		tactics.stop_guard()
	var previous_cd := skill_cd
	combat.request_art()
	# A companion order can succeed next to a gate without opening it.
	# Acknowledge both outcomes; don't hide a cooldown or boarding warning.
	if action.state == &"NEED_MOUNT" and not boarding() and previous_cd <= 0.0:
		if skill_cd > 0.0:
			notify("已下达伙伴技指令 · "+action.hint,1.8)
		elif not is_instance_valid(target):
			notify(action.hint)

func damage(enemy: Beast, amount: float, direction: Vector3, force: float, source := "staff") -> void:
	if life != null and source == "staff" and life.gear.has("reinforced"):
		amount *= 1.2
	if tactics != null:
		amount = tactics.followup(enemy,amount,source)
	var before := enemy.hp
	enemy.hp = maxf(0,enemy.hp-amount)
	if tutorial != null:
		enemy.hp = maxf(tutorial.lesson_floor(enemy),enemy.hp)
	elif opening != null and not opening.departed and not opening.hidden and party.is_empty() and enemy.id == 0:
		enemy.hp = maxf(1.0,enemy.hp)
	if playtest.enabled:
		playtest.emit("damage",{"source":source,"target":enemy.id,"species":enemy.kind,"before":before,
			"after":enemy.hp,"amount":before-enemy.hp,"force":force,"position":PlaytestLog.point(enemy.position)})
	enemy.hit = minf(1.25,force+0.37)
	if enemy.id == 8:
		enemy.recoil_axis = enemy.global_basis.inverse()*direction
		enemy.contact_recoil = maxf(enemy.contact_recoil,minf(1.2,force*0.77))
	var flank := enemy.global_basis.x.dot(direction)
	enemy.hit_from = clampf(flank+0.47,-1.0,1.0)
	var hold := 0.041 if force >= 0.51 and enemy.move_age < 0.0 else 0.0
	if enemy.id == 8:
		enemy.pending_pose_hold = hold
	else:
		enemy.pose_hold = hold
	var braced := enemy.kind in [2,3,4] and enemy.move_age >= 0.0
	if not braced and enemy.move_age < 0.0 and (enemy.id != 8 or force > 0.3):
		var heavy := 0.55 if enemy.kind in [2,4] else 1.0
		enemy.stagger = (0.19+force*0.16)*heavy
		enemy.impulse = direction*(1.7+force*3.2)*heavy
	if enemy.hp <= 0:
		playtest.emit("beast_defeated",{"target":enemy.id,"species":enemy.kind,"guardian":enemy.id == 8})
		if enemy.id == 21:
			claimed[21] = true
			journey.show("白泽颔首 · 建木天门已经回应",4.0)
		if enemy.id == 8:
			victory = true
			if practice:
				practice_finish = 2.15
			claimed[8] = true
			notify("归墟已定 · 从旅人到山海驭兽师",4)
		else:
			notify("异兽遁去 · 获得灵果")
		fruit += 1
		if active >= 0:
			gain_xp(active,2)
		remove_beast(enemy,true)

# Only an actual hit advances the interrupt token. Passive HP drain never
# enters take_hit, so it cannot confer invulnerability, push or add recovery.
func apply_player_damage(amount: float, kind: PlayerDamage) -> void:
	if amount <= 0.0:
		return
	if kind == PlayerDamage.COMBAT_HIT:
		hp -= amount
		combat_hit_serial += 1
	elif kind == PlayerDamage.STATUS_DOT:
		hp = maxf(0.0,hp-amount)

func tick_status_damage(amount: float, severe_wound: bool) -> void:
	apply_player_damage(amount,PlayerDamage.STATUS_DOT)
	if severe_wound and status_damage_age < 0.0:
		status_damage_age = 0.11
	elif not severe_wound:
		status_damage_age = -1.0

func take_hit(amount: float, from: Vector3, species: int, attacker := -1, move := "wild_art", attack_id := 0) -> void:
	var before := hp
	if active == 4 and is_instance_valid(companion):
		amount *= 0.68
		playtest.emit("partner_passive",{"species":4,"effect":"damage_reduction"})
	var impact_scale := 1.0
	if tactics != null:
		var unguarded := amount
		amount = tactics.receive(amount,from,attacker,species,move)
		impact_scale = 0.26 if amount < unguarded else 1.0
	if life != null:
		life.wound = minf(100.0,life.wound+amount*(0.34 if life.gear.has("cloak") else 0.44))
	if frontier != null and amount >= 5.0:
		frontier.strike_time = 0.0
	apply_player_damage(amount,PlayerDamage.COMBAT_HIT)
	if amount > 0.0 and not mounted and not boarding():
		combat_hit_pose_left = player.HIT_POSE_SECONDS
	invuln = 0.50
	recoil = float([0.61,0.40,1.0,0.52,0.75,0.46][species])*impact_scale
	knock = from*float([3.2,2.0,5.2,3.6,4.2,2.8][species])*impact_scale
	if impact_scale == 1.0:
		if not mounted and attacker not in [-1,8,21] and amount >= 5.0:
			hero_recovery = 0.19
			combat.cancel_staff()
			attack_cd = 0.0
		play_sound("hurt_stone" if species == 2 else "hurt_light")
	var hit_seq := 0
	if playtest.enabled:
		hit_seq = playtest.emit("damage",{"source":move,"damage_kind":"COMBAT_HIT","attacker":attacker,"attack_id":attack_id,"species":species,
			"target":"player","before":before,"after":maxf(0.0,hp),"amount":minf(before,amount),
			"position":PlaytestLog.point(player.position),"direction":PlaytestLog.point(from)})
	if hp <= 0.0:
		collapse(hit_seq)

# Both status damage and weapon hits reach the same failure page.
func collapse(hit_seq := 0) -> void:
	if hp > 0.0:
		return
	if demo_mode and not menu_capture:
		retreat()
		return
	hp = 0.0
	if playtest.enabled:
		playtest.mark_death(playtest_state(),hit_seq)
	open_page(&"failure")

func nearby_shrine() -> int:
	if journey != null:
		return Interactions.shrine_at(self)
	for i in range(L.SHRINES.size()):
		if L.grounded(player.position).distance_to(L.grounded(L.SHRINES[i])) <= 3.8:
			return i
	return -1

func interact() -> void:
	var focus := Interactions.choose(self)
	if habitat != null and habitat.allows_station(focus):
		if habitat.interact():
			return
	if playtest.enabled:
		playtest.emit("interaction",{"verb":str(focus.get("verb","none")),"target":focus.get("index",-1),
			"status":"unavailable" if focus.is_empty() or not focus.problem.is_empty() else "selected",
			"reason":str(focus.get("problem",""))})
	if focus.is_empty():
		notify("完成上下鞍后再互动。" if boarding() else ("试战中无法使用驿火或结契。" if practice else "靠近驿火、兽迹或异兽后按 E。"))
	elif not focus.problem.is_empty():
		notify(focus.problem)
	else:
		match focus.verb:
			&"shrine":
				var existed := seals.has(focus.index)
				attune(focus.index)
				if life != null and not existed and seals.has(focus.index):
					life.record("点亮 "+L.REGIONS[focus.index])
			&"trace":
				journey.collect(self,focus.index)
				if tactics != null:
					var species: int = [0,0,-1,1,2,-1,3,3,4,4,5,5][focus.index]
					if species >= 0:
						tactics.learn(species,Field.TRACK,"由兽迹辨认 "+Beast.NAMES[species])
			&"shore_cache": expedition.claim_bank(self)
			&"bond": attempt_bond()

func attempt_bond() -> void:
	var problem := Interactions.bond_problem(self)
	if not problem.is_empty():
		notify(problem)
		return
	if contract == null:
		contract = ContractRitual.new(self)
	contract.begin(target,use_jade_seal and jade_seals > 0)

func resolve_contract(bonded: Beast, jade: bool, chance: float, answered: bool) -> void:
	if not is_instance_valid(bonded) or (jade_seals if jade else tokens) <= 0:
		return
	if jade:
		jade_seals -= 1
		use_jade_seal = jade_seals > 0
	else:
		tokens -= 1
	var species := bonded.kind
	var point := bonded.position
	var had_fox := party.has(0)
	var success := chance >= 1.0 or randf() < chance
	playtest.emit("bond_result",{"target":bonded.id,"species":species,"success":success,"chance":chance,"jade":jade,"answered":answered})
	if not success:
		slips[bonded.id] = int(slips.get(bonded.id,0))+1
		bonded.recovery = maxf(bonded.recovery,2.4)
		effect(point,Color("#db7c64"),2.1,0.52)
		play_sound("hit_stone",point)
		notify("灵纹断裂 · "+Beast.NAMES[species]+"挣脱。再结契时把握更高。",3.2)
		return
	slips.erase(bonded.id)
	playtest.emit("bond",{"target":bonded.id,"species":species,"first_of_species":not party.has(species),"tokens":tokens})
	effect(point,Color("#ffce82"),3.3,0.77)
	effect(point,Beast.COLORS[species],2.2,1.05)
	if not game_audio.play_accent("bonded"):
		play_sound("bond",point)
	if party.has(species):
		gain_xp(species,2)
	else:
		party[species] = {"level":1,"xp":0,"bond":2 if jade else 1}
	if life != null:
		life.record("与 "+Beast.NAMES[species]+" 结契")
	if bonded.id == 8:
		victory = true
	claimed[bonded.id] = true
	if habitat != null:
		habitat.retire(bonded.id)
	seen[species] = true
	var first := active < 0
	if first:
		beasts.erase(bonded)
		target = null
		bonded.owned = true
		bonded.lunge = 0.0
		bonded.moving = 0.0
		bonded.windup = 0.0
		bonded.move_phase = 0.0
		bonded.move_age = -1.0
		bonded.flight = 0.0
		combat.vfx.cancel_tell(bonded)
		bonded.add_tack()
		companion = bonded
		active = species
		bond_settle = 0.75
	else:
		remove_beast(bonded)
	notify("结契成功 · "+Beast.NAMES[species],3.6)
	if bond_moment == null:
		bond_moment = BondMoment.new(self)
	bond_moment.start(species,L.grounded(point))
	if journey != null and species == 2:
		journey.show("裂碑狰擅破山石。赤叶坡西侧有一处封铃石隙。",5.2)
	if journey != null and species == 0 and not had_fox:
		journey.show("尾火不再戒备。靠近烛尾狐，按 R 上鞍。",5.2)

func remove_beast(enemy: Beast, knocked_out := false) -> void:
	if habitat != null:
		habitat.retire(enemy.id)
	if frontier != null:
		frontier.casts.erase(enemy.id)
	combat.vfx.update_mark(enemy,0.0)
	combat.vfx.cancel_tell(enemy)
	beasts.erase(enemy)
	if target == enemy:
		target = null
	if knocked_out:
		var fall_direction := -1.0 if enemy.hit_from < 0.0 else 1.0
		falling.append({"beast":enemy,"age":0.0,"direction":fall_direction,"start":enemy.rig.rotation})
	else:
		enemy.queue_free()

func update_falls(delta: float) -> void:
	for index in range(falling.size()-1,-1,-1):
		var fall := falling[index]
		fall.age += delta
		var body: Beast = fall.beast
		var collapse := smoothstep(0.0,0.36,fall.age)
		body.rig.rotation = fall.start+Vector3(-0.17,0,0.60*float(fall.direction))*collapse
		body.rig.position.y = -0.32*collapse
		body.rig.scale = Vector3.ONE*(1.0-smoothstep(0.36,0.64,fall.age))
		if fall.age >= 0.64:
			body.queue_free()
			falling.remove_at(index)

func attune(index: int) -> void:
	if index == 6 and not claimed.has(21):
		notify("白泽试炼尚未完成 · 击退或结契建木白泽")
		return
	if index == 3 and not victory:
		notify("归墟门尚未平息 · 迎战守门裂碑狰")
		return
	checkpoint = index
	hp = 100.0
	tokens = maxi(tokens,6)
	var first_visit := not seals.has(index)
	if first_visit:
		seals[index] = true
		fruit += 3
		effect(L.grounded(L.SHRINES[index]),Color("#9effda"),5.7,1.0)
		play_sound("bond")
		if index in [3,6]:
			gate_finish_pending = true
	var saved := save_game(false,"shrine")
	playtest.emit("shrine",{"checkpoint":index,"first_light":first_visit,"saved":saved,
		"hp":hp,"tokens":tokens,"fruit":fruit})
	var result := "生命与契印已补给 · 续程已保存" if saved else "补给完成 · 存档失败，按 F5 重试"
	var state := "驿火已点亮 · 灵果 +3 · 力竭后会回到这里" if first_visit else "驿火补给"
	notify("%s · %s\n%s" % [L.REGIONS[index],state,result],4.2)
	if index == 6 and saved and gate_finish_pending:
		gate_finish_pending = false
		finale_time = 3.2
		cinematic = true
		journey.show("七处驿火连成归途 · 你与异兽的名字留在建木年轮",3.2)
	elif index == 3 and saved and gate_finish_pending and (not demo_mode or menu_capture):
		gate_finish_pending = false
		open_page(&"complete")
		pages.feedback("归墟门驿火已点亮 · 续程已保存")

func retreat() -> void:
	if contract != null and contract.active():
		contract.cancel()
	if habitat != null:
		habitat.cancel_task()
	if frontier != null:
		frontier.reset_combat()
	if tactics != null:
		tactics.reset_transient()
	if life != null:
		life.recover_at_checkpoint()
	combat.guardian.reset_transient()
	var opening_camp := opening != null and not opening.departed and checkpoint == 0
	player.position = L.grounded(L.START if opening_camp else L.SHRINES[checkpoint]+Vector3(0,0,4))
	hp = 100
	mounted = false
	board_t = -1.0
	rider_blend = 0.0
	queued_partner = -1
	velocity = Vector3.ZERO
	knock = Vector3.ZERO
	combat_hit_pose_left = 0.0
	status_damage_age = -1.0
	combat.reset_input()
	invuln = 4.0
	reset_ride_recovery()
	tokens = maxi(tokens,3)
	for beast in beasts:
		if beast.owned or beast.id == 8:
			continue
		if Space.flat(beast.position-player.position).length() < 14.0:
			var resting: Vector3 = beast.home if opening_camp and beast.id == 0 else beast.home+Vector3(0.9,0,0.7)
			rest_beast(beast,L.grounded(resting))
			beast.move_age = -1.0
			beast.windup = 0.0
			beast.recovery = 0.0
			beast.cooldown = 2.5
			beast.wild_engaged = false
			beast.wild_memory = 0.0
			beast.wild_provoked = false
			beast.wild_intent = "roam"
	notify("驿火唤醒 · 生命恢复，时间前进 75 分钟" if life != null else "驿火把你唤回 · 旅程继续",3.6)

func shrine_guard(at: Vector3) -> bool:
	for index in seals:
		if Space.flat(at-L.SHRINES[index]).length_squared() < 64.0:
			return true
	return false

func set_companion(species: int) -> void:
	if journey != null:
		journey.guide.stop()
	playtest.emit("companion_selected",{"previous":active,"requested":species})
	reset_ride_recovery()
	combat.brain.change_partner()
	companion_clear_time = 0.0
	mounted = false
	board_t = -1.0
	rider_blend = 0.0
	combat.reset_input()
	if is_instance_valid(companion):
		companion.queue_free()
		companion = null
	active = species if party.has(species) else -1
	if active >= 0:
		companion = Beast.new()
		add_child(companion)
		companion.build(active,true)
		companion.rotation.y = player.rotation.y
		var center := L.grounded(player.position)
		var obstacles := combat.blockers(center,companion)
		for offset in [Vector3(2.48,0,1.69),Vector3(-2.48,0,1.69),Vector3(0,0,3.8),Vector3(0,0,-4.1)]:
			var spot := L.grounded(center+offset.rotated(Vector3.UP,player.rotation.y))
			if body_fits(spot,companion.rotation.y,active,obstacles) and (journey == null or (journey.boarding_lane_clear(center,spot) and Topography.can_stand(spot,L))):
				companion.position = spot
				return
		if journey != null:
			# Search the walkable side of walls before using a distant fallback.
			for distance: float in [2.9,3.5,4.1,4.7,5.9]:
				for sector in range(12):
					var angle := player.rotation.y+TAU*sector/12.0
					var spot := L.grounded(center+Vector3.BACK.rotated(Vector3.UP,angle)*distance)
					if absf(spot.y-center.y) < 1.55 and Topography.can_stand(spot,L) and journey.boarding_lane_clear(center,spot) and body_fits(spot,companion.rotation.y,active,obstacles):
						companion.position = spot
						return
		var fallback := L.grounded(center+Vector3(0,0,5.2).rotated(Vector3.UP,player.rotation.y))
		companion.position = restore_bank(fallback) if journey != null else fallback

func cycle() -> void:
	if boarding():
		if journey != null:
			notify("完成上下鞍后再换伙伴。")
		return
	for i in range(1,7):
		var k := posmod(active+i,6)
		if party.has(k):
			if k != active:
				request_companion(k)
			elif journey != null:
				notify("只有一只已结契的伙伴。")
			return

func request_companion(species: int) -> void:
	if not party.has(species) or species == active:
		return
	if boarding():
		notify("完成上下鞍后再换伙伴。")
		return
	if mounted:
		if begin_boarding(false):
			queued_partner = species
		return
	set_companion(species)
	notify(Beast.NAMES[species]+" · 出战")

func cycle_order() -> void:
	if active < 0 or practice:
		return
	change_order(active)
	notify(Beast.NAMES[active]+" · "+Studies.ORDERS[studies.order(active)])

func change_order(species: int) -> void:
	studies.orders[species] = studies.next_order(species)
	if species == active:
		combat.brain.next_plan = 0.0
	playtest.emit("partner_order",{"species":species,"order":Studies.ORDERS[studies.order(species)]})

func ride() -> void:
	begin_boarding(not mounted)

func boarding() -> bool:
	return board_t >= 0.0

func body_fits(at: Vector3, heading_y: float, kind: int, obstacles: Array[Vector3]) -> bool:
	var floor_height := L.elevation(at.x,at.z)
	for sphere in Space.body(at,heading_y,kind):
		if not Space.clear(sphere,sphere.y,obstacles) or absf(L.elevation(sphere.x,sphere.z)-floor_height) > 0.96+sphere.y*0.25:
			return false
	return true

func boarding_approach_clear(from: Vector3, to: Vector3, ember_origin := Vector3.INF) -> bool:
	# Boarding is a walking transition, not a free pass through a gate.
	return journey.boarding_lane_clear(from,to) and Routes.constrain(ember_origin if ember_origin.is_finite() else from,to,false) == to \
		and expedition.constrain(self,from,to) == to and Topography.dry_approach(from,to,L)

func boarding_plan(up: bool) -> Dictionary:
	if not is_instance_valid(companion):
		return {"problem":"结契后即可骑乘。"}
	if journey != null and not boarding() and not Topography.can_stand(companion.position,L):
		return {"problem":"请让伙伴靠近岸边再上鞍" if up else "当前地形无法下鞍，请靠近岸边"}
	var vaulting := not up and active == 0 and combat.guardian.vault > 0.0
	var can_interrupt := (vaulting and companion.move_impact) or (up and companion.autonomous_move and not companion.move_impact)
	var committed := companion.move_age >= 0.0 and not can_interrupt
	if boarding() or committed or combat.staff_age >= 0.0 or dodge_time > 0.0:
		return {"problem":"当前动作尚未结束。"}
	var from := L.grounded(player.position)
	if journey != null and not up and Routes.in_southern_embers(from):
		return {"problem":"余烬灼热，请离开窄径后下鞍"}
	if journey != null and not Topography.can_stand(from,L):
		return {"problem":"请靠近岸边再上鞍" if up else "当前地形无法下鞍，请靠近岸边"}
	if up and Space.flat(from-companion.position).length() > 4.9:
		return {"problem":"先靠近伙伴，再从侧面上鞍。"}
	var right := companion.global_basis.x.normalized()
	var preferred := -1.0 if right.dot(from-companion.position) < 0.0 else 1.0
	if vaulting and is_instance_valid(target) and target.id == 8:
		preferred = -1.0 if right.dot(target.position-companion.position) < 0.0 else 1.0
	var obstacles := combat.blockers(companion.position,companion,false)
	# Standard side landings stay first. A long mount in a narrow avenue can
	# also step diagonally, provided the entire approach is walkable.
	var sweeps := [0.0] if up or vaulting else [0.0,-0.48,0.48,-0.88,0.88]
	for angle: float in sweeps:
		for side: float in [preferred,-preferred]:
			var reach := float(Space.BODY_RADIUS[active])+(1.28 if vaulting else 0.70)
			var direction := (right*side).rotated(Vector3.UP,angle)
			var point := L.grounded(companion.position+direction*reach)
			if absf(angle) > 0.01 and not Space.clear(point,Space.WALK_RADIUS,Space.body(companion.position,companion.rotation.y,active)):
				continue
			if vaulting and not Space.lane_clear(from,point,Space.WALK_RADIUS,obstacles):
				point = L.grounded(companion.position+right*side*(float(Space.BODY_RADIUS[active])+0.70))
				if not Space.lane_clear(from,point,Space.WALK_RADIUS,obstacles):
					continue
			if not Space.clear(point,Space.WALK_RADIUS+0.06,obstacles):
				continue
			if up and Space.flat(Space.move(from,point,Space.WALK_RADIUS,combat.blockers(from,null,false))-point).length() > 0.18:
				continue
			if not up and journey != null and not Space.lane_clear(from,point,Space.WALK_RADIUS,obstacles):
				continue
			if journey != null:
				# The visible saddle can overhang an ember edge; landing starts
				# on the mount's ground side, not beyond it at the saddle socket.
				if not boarding_approach_clear(from,point,from if up else companion.position):
					continue
				if not up and absf(point.y-from.y) > 0.78:
					continue
				if up and (not boarding_approach_clear(point,companion.position) or Routes.constrain(from,companion.position,false) != companion.position):
					continue
			elif Routes.constrain(from if up else companion.position,point,false) != point or (up and Routes.constrain(from,companion.position,false) != companion.position):
				continue
			return {"from":from,"point":point,"side":side,"vault":vaulting}
	return {"problem":"这里没有安全站位，移到伙伴外侧再试。"}

func begin_boarding(up: bool) -> bool:
	var plan := boarding_plan(up)
	if plan.has("problem"):
		playtest.emit("ride_result",{"up":up,"species":active,"status":"blocked","reason":plan.problem})
		if journey != null or not boarding():
			notify(plan.problem)
		return false
	board_origin = plan.from
	board_ground = plan.point
	board_side = plan.side
	board_up = up
	if up and companion.autonomous_move and not companion.move_impact:
		companion.move_age = -1.0
		companion.move_phase = 0.0
		companion.windup = 0.0
		companion.landing_load = maxf(companion.landing_load,companion.flight*0.72)
		companion.flight = 0.0
		companion.autonomous_move = false
	board_vault = plan.vault
	if board_vault:
		companion.move_age = -1.0
		combat.ally_target = null
		combat.ally_wait = 0.0
		companion.move_phase = 0.0
		companion.windup = 0.0
		play_sound("staff_air",companion.position)
	board_t = 0.0
	playtest.emit("ride_result",{"up":up,"species":active,"status":"started","vault":board_vault})
	player.saddle_kind = active
	if player.avatar != null:
		player.avatar.tack.bind(companion)
	velocity = Vector3.ZERO
	play_sound("grip",companion.position)
	return true

func advance_boarding(delta: float) -> Vector3:
	board_t += delta
	var duration := 0.34 if board_vault else (0.88 if board_up else 0.57)
	var progress := clampf(board_t/duration,0.0,1.0)
	var approach := 0.32 if board_up else 0.0
	var climb := smoothstep(approach,1.0,progress) if board_up else 1.0-smoothstep(0.0,1.0,progress)
	companion.moving = 0.0
	update_beast_pose(companion,delta)
	var seat := rider_root(companion.seat())
	if progress < approach:
		player.position = L.grounded(board_origin.lerp(board_ground,smoothstep(0.0,approach,progress)))
	else:
		player.position = board_ground.lerp(seat,smoothstep(0.34,0.92,climb))
		player.position.y = lerpf(board_ground.y,seat.y,smoothstep(0.05,0.84,climb))+sin(PI*climb)*(0.58 if board_vault else 0.29)
	var facing := companion.rotation.y
	if progress < approach and board_origin.distance_squared_to(board_ground) > 0.15:
		facing = heading(board_ground-board_origin)
	player.rotation.y = lerp_angle(player.rotation.y,facing,1.0-exp(-delta*20.0))
	rider_blend = smoothstep(0.22,0.90,climb)
	player.set_saddle_offset(Vector3.ZERO,companion.slope*rider_blend,companion.bank*rider_blend)
	if progress >= 1.0:
		mounted = board_up
		board_t = -1.0
		playtest.emit("ride_result",{"up":mounted,"species":active,"status":"complete","vault":board_vault})
		if not mounted and combat_view:
			companion_clear_time = 0.53 if board_vault else 0.43
			companion_clear_lane = companion.global_basis.x.normalized()*(-board_side)
			bond_settle = minf(bond_settle,0.26)
		if board_vault:
			board_vault = false
			combat.guardian.landed_vault = true
			player.vault_landing = 1.0
			play_sound("vault_land",board_ground)
			attack_cd = 0.0
		presentation_yaw = companion.rotation.y
		play_sound("saddle" if mounted else "foot",player.position)
		if not combat.guardian.landed_vault or combat.guardian.vault <= 0.0:
			notify(("骑乘 · " if mounted else "同行 · ")+Beast.NAMES[active],1.6)
		if queued_partner >= 0:
			var species := queued_partner
			queued_partner = -1
			set_companion(species)
			notify(Beast.NAMES[species]+" · 出战")
	return companion.position if mounted else L.grounded(player.position)

func feed() -> void:
	if active < 0 or fruit <= 0:
		playtest.emit("feed_result",{"status":"blocked","species":active,"fruit":fruit})
		notify("需要出战伙伴和灵果。")
		return
	fruit -= 1
	var record: Dictionary = party[active]
	record.bond += 1
	if opening != null:
		opening.greeted = true
	hp = minf(100,hp+17)
	gain_xp(active,3)
	playtest.emit("feed_result",{"status":"ok","species":active,"fruit":fruit,"bond":record.bond,"hp":hp})
	effect(companion.position,Color("#80e9bf"),2.45,0.56)
	play_sound("bond")
	notify(Beast.NAMES[active]+" · 羁绊 %d   等级 %d" % [record.bond,record.level])

func gain_xp(species: int, amount: int) -> void:
	var record: Dictionary = party[species]
	var before: int = record.level
	record.xp += amount
	while record.xp >= record.level*3:
		record.xp -= record.level*3
		record.level += 1
	if record.level > before:
		game_audio.play_accent("growth")
	playtest.emit("growth",{"species":species,"xp_added":amount,"xp":record.xp,"level":record.level,"level_before":before,"bond":record.bond})

func dodge() -> void:
	if dodge_cd > 0 or boarding() or combat.guardian.hero_stun > 0.0 or hero_recovery > 0.10:
		playtest.emit("dodge_result",{"status":"blocked","reason":"cooldown" if dodge_cd > 0 else ("boarding" if boarding() else "stunned")})
		return
	var duel := combat.guardian.nearby() and not mounted
	if combat.staff_age >= 0.0 and not mounted:
		var heavy := player.staff_style == Traveler.StaffStyle.OVERHEAD
		if (duel and combat.staff_age < Traveler.STAFF_CONTACT_END+0.13) or (heavy and combat.staff_age >= 0.10 and combat.staff_age < Traveler.STAFF_CONTACT_END+0.05):
			combat.guardian.denied_cancel += 1
			playtest.emit("dodge_result",{"status":"blocked","reason":"staff_commitment"})
			return
		combat.cancel_staff()
	dodge_cd = 0.91 if duel else 0.85
	if tactics != null:
		tactics.stop_guard()
	dodge_time = 0.28 if duel else 0.23
	invuln = maxf(invuln,0.205 if duel else 0.35)
	dodge_dir = velocity.normalized() if velocity.length() > 0.8 else Vector3.FORWARD.rotated(Vector3.UP,player.rotation.y)
	if not demo_mode:
		var input := movement_input()
		if input.length_squared() > 0.1:
			dodge_dir = input
	effect(L.grounded(player.position),Color("#caf4de"),1.7,0.32)
	if playtest.enabled:
		playtest.emit("dodge_result",{"status":"started","direction":PlaytestLog.point(dodge_dir),"invuln_s":invuln})
	play_sound("dodge")

func notify(message: String, seconds := 2.6) -> void:
	playtest.emit("feedback",{"message":message,"seconds":seconds})
	toast_message = message
	hud.show_toast(message)
	toast_time = seconds

func toggle_opening_hints() -> void:
	if opening == null or opening.departed:
		return
	opening.hidden = not opening.hidden
	notify("开篇提示已隐藏 · F2 恢复" if opening.hidden else "开篇提示已显示")

func update_hud(delta := 0.0) -> void:
	hud.view.visible = not cinematic and not paused and not hide_combat_hud
	var wound_pulse := 0.0
	if life != null and life.wound >= 75.0 and status_damage_age >= 0.0:
		wound_pulse = pow(1.0-clampf(absf(status_damage_age-0.13)/0.41,0.0,1.0),2.0)
	hud.set_wound_pulse(wound_pulse)
	var notice := toast_message if toast_time > 0.0 else ""
	var water_warning := expedition != null and expedition.show_water_warning(self)
	if not water_warning and notice.is_empty() and journey != null and journey.caption_time > 0.0 and not combat.guardian.nearby():
		notice = journey.caption
	hud.show_toast(notice)
	var route_hint := trails.route_hint(self) if trails != null else ""
	if route_hint.is_empty() and journey != null and journey.guide.available(self) and not journey.guide.nearest(self).is_finite():
		route_hint = "南段兽迹已寻齐"
	var north_ember_warning := t < ember_warning_until and Routes.near_ember_gap(player.position) \
		and not Capabilities.can_traverse(active,&"ember_path",mounted)
	hud.show_terrain(Expedition.WATER_WARNING if water_warning else (Routes.EMBER_WARNING if north_ember_warning else route_hint))
	hud.area.text = L.REGIONS[region_at_player()]
	var route_target: Array = journey.objective(self) if journey != null else []
	if practice:
		hud.objective.text = "归墟试战 · 守兽已伏" if victory else "归墟试战 · 裂碑狰"
	elif journey != null:
		hud.objective.text = route_target[0]
	elif victory and seals.has(3):
		hud.objective.text = "山海驭兽师 · 可继续探索雾谷"
	elif victory:
		hud.objective.text = "点亮归墟门，完成雾谷之旅"
	elif party.is_empty():
		hud.objective.text = "寻访烛尾狐，与它结契"
	elif not seals.has(2):
		hud.objective.text = "骑乘向东，点亮听岚台"
	else:
		hud.objective.text = "深入归墟门，挑战裂碑狰"
	if journey != null and party.has(studies.tracked) and not practice:
		hud.waypoint.text = "观察 · %s" % direction_to(studies.location(self,studies.tracked))
	elif not victory or not seals.has(3):
		var destination: Vector3 = L.SHRINES[3] if victory or seals.has(2) else L.SHRINES[2]
		if party.is_empty() and is_instance_valid(target):
			destination = target.position
		elif party.is_empty():
			destination = SPAWNS[0]
		if journey != null:
			destination = route_target[1]
		hud.waypoint.text = direction_to(destination)
	else:
		hud.waypoint.text = "终章已完成" if seals.has(6) else direction_to(route_target[1]) if not route_target.is_empty() else ""
	hud.set_resources(tokens,fruit)
	if life != null:
		var gear_detail := ""
		if tactics != null:
			hud.field_reticle.visible = tactics.weapon == "sling" and not mounted
			gear_detail = tactics.weapon_name()+" · B 换武  Z 观察"
			if frontier != null and frontier.ore_site() >= 0:
				gear_detail += " · C 开采"
			if tactics.guard_holding:
				gear_detail += " · 格挡"
			elif tactics.opening > 0.0:
				gear_detail += " · J 追击"
		if life.hungry():
			gear_detail = "饥饿 · 无法疾行 · X 进食"
		elif not life.can_sprint():
			gear_detail = "体力不足 · 无法疾行"
		hud.set_condition([roundi(life.satiety),roundi(life.energy),roundi(life.wound)],life.stamp(),life.weather(),life.night() > 0.3,gear_detail)
		if not journey_goal_visible:
			hud.objective.text = ""
			hud.waypoint.text = ""
		elif not life.gear.has("staff") and not life.gear.has("sling") and party.is_empty():
			hud.objective.text = "采集材料，制作行杖或藤索" if tactics != null else "采集枝木与砾石，制作第一把行木杖"
			hud.waypoint.text = direction_to(L.START)
	if opening != null and not opening.departed and not opening.hidden:
		hud.objective.text = opening.objective()
		var bearing := opening.bearing()
		hud.waypoint.text = direction_to(bearing) if bearing.is_finite() else ""
		hud.show_opening(opening.action())
	elif tutorial != null and (not tutorial.done or tutorial.completion_time > 0.0):
		hud.objective.text = tutorial.line()
		var bearing := tutorial.bearing()
		hud.waypoint.text = direction_to(bearing) if bearing.is_finite() else ""
		hud.show_lesson(tutorial.controls(),tutorial.index,Tutorial.STEPS.size())
	else:
		hud.show_opening("")
	hud.health.value = hp
	hud.set_partner(active)
	if active < 0:
		hud.party.text = "旅人 · 尚无异兽伙伴"
	else:
		hud.party.text = "%s  Lv.%d\n羁绊 %d" % [Beast.NAMES[active],party[active].level,party[active].bond]
	var exploration := evaluate_f_action()
	var skill_caption := ""
	var mount_caption := ""
	var saddle_status := ""
	if active >= 0:
		skill_caption = SKILLS[active]
		if exploration.state == &"READY":
			skill_caption = exploration.caption
		elif skill_cd > 0.0:
			skill_caption += " · %d 秒" % ceili(skill_cd)
		if boarding():
			saddle_status = "正在上鞍" if board_up else "正在下鞍"
		elif journey == null or not boarding_plan(not mounted).has("problem"):
			mount_caption = "下鞍" if mounted else "上鞍"
	hud.set_mount_controls(skill_caption,mount_caption,saddle_status,"驿火 %d / 7" % seals.size() if active < 0 else "")
	hud.set_status_shortcuts(active >= 0,practice,life != null)
	var close_target := is_instance_valid(target) and L.grounded(player.position).distance_to(target.position) < 5.0
	var focus := Interactions.choose(self)
	var verb: StringName = focus.get("verb",&"")
	var ritual := contract != null and contract.active()
	var danger := tactical_camera() or is_instance_valid(imminent_threat) or (life != null and life.threatened(self))
	var combat_focus := imminent_threat if is_instance_valid(imminent_threat) else target
	# Keep local input prompts available between attacks. A live warning takes
	# the target card while the player actually needs to react.
	var focused_action: bool = verb in [&"shrine",&"trace",&"bond",&"shore_cache"]
	var near_exploration: bool = exploration.state != &"NONE"
	var progression_prompt := focused_action or near_exploration
	var combat_priority: bool = danger and not ritual and is_instance_valid(combat_focus) and (not progression_prompt or is_instance_valid(imminent_threat))
	if combat_priority:
		verb = &"combat"
	var share_card: bool = combat_priority or verb in [&"shrine",&"trace",&"shore_cache"] or (verb == &"bond" and focus.problem.is_empty())
	hud.show_exploration(exploration,share_card)
	if near_exploration and not share_card:
		hud.show_target(exploration.title,exploration.hint,-1)
	elif verb == &"shore_cache":
		hud.show_target("南岸秘宝台","R  下鞍后拾取" if mounted else "E  拾取石英与白泽兽迹",-1)
	elif verb == &"shrine":
		var index: int = focus.index
		var hint := "已燃  ·  E 补给并存档" if seals.has(index) else "E 点亮驿火并存档"
		if not focus.problem.is_empty():
			hint = focus.problem
			if index == 3 and tactical_camera():
				hint += "\n"+combat.guardian.hint(target)
		elif habitat != null and habitat.station_over_torch(L.SHRINES[index]):
			hint = "已燃  ·  E "+String(Habitat.LABELS[habitat.nearest_station(player.position).kind])
		hud.show_target(L.REGIONS[index],hint,-1)
	elif verb == &"trace":
		hud.show_target(Journey.TRACE_NAMES[focus.index],"E  察看兽迹",-1)
	elif not combat_priority and not close_target and Routes.near_ember_gap(player.position):
		hud.show_target("余烬窄径","尾火可引路" if Capabilities.can_traverse(active,&"ember_path",mounted) else "烛尾狐骑乘可穿行 · 步道向东",-1)
	elif not combat_priority and not close_target and route_hint.is_empty() and Routes.in_crosswind(player.position):
		hud.show_target("迎风坡","听岚鹿踏风而行" if Capabilities.can_traverse(active,&"headwind_slope",mounted) else "侧风阻碍 · 可走西侧缓坡",-1)
	elif combat_priority or is_instance_valid(target):
		var focus_beast := combat_focus if combat_priority else target
		focus_beast.hp_bar_hold = maxf(focus_beast.hp_bar_hold, 0.35)
		var ratio: float = focus_beast.hp/Beast.HEALTH[focus_beast.kind]
		var sling_ready := tactics != null and tactics.weapon == "sling" and not mounted
		var has_staff := life == null or life.gear.has("staff")
		var hint := "J 杖击 · Shift＋J 重击"
		var title: String = Beast.NAMES[focus_beast.kind]
		if focus_beast.ember_mark > 0.0:
			hint = "J  杖击引爆余烬"
			title += " · 余烬"
		if focus_beast.id == 8:
			hint = combat.guardian.hint(focus_beast)
		elif focus_beast.windup > 0:
			hint = ["狐将扑击 · 横向闪避","鹿角引风 · 离开风线","裂碑狰将踏落 · 离开落点","驳将突进 · 侧向闪避","旋龟将旋甲 · 离开水环","白泽金瞳蓄光 · 横向脱离"][focus_beast.kind]
		if habitat != null and focus_beast.id != 8:
			if frontier.casts.has(focus_beast.id):
				hint = "尾火离地 · 走出锁定落点"
			elif focus_beast.windup > 0.0:
				hint = combat.WildEcology.CUES[focus_beast.kind]
			elif focus_beast.wild_intent == "watch" and focus_beast.wild_notice > 0.1:
				hint = "受到注视 · 放慢脚步或绕开"
		# Keep danger cues and actionable bonding ahead of equipment guidance.
		var incoming: bool = focus_beast.windup > 0.0 or (frontier != null and frontier.casts.has(focus_beast.id))
		if not incoming:
			if sling_ready:
				hint = "J 投石 · B 换行杖" if has_staff else "J 投石"
			elif not has_staff:
				title = Beast.NAMES[focus_beast.kind]+" · 你正空手"
				hint = unarmed_hint()
		if verb == &"bond" and not incoming:
			if focus.problem.is_empty():
				hint = "E 结契 · %s %d%%" % ["青玉" if use_jade_seal else "木纹",roundi(ContractRitual.chance(self,focus_beast,use_jade_seal)*100.0)]
			elif (has_staff or sling_ready) and ratio <= 0.43 and focus_beast.id != 8:
				hint = focus.problem
		hud.show_target(title,hint,ratio,incoming)
	else:
		hud.show_target("","",-1)
	if habitat != null:
		var strained := life.energy < 42.0 or life.satiety < 38.0 or life.wound >= 16.0 or life.night() > 0.72
		hud.set_state(hud_state(verb,danger))
		hud.update_context(delta,danger,strained,mounted,studies.tracked >= 0)
		if ritual:
			hud.position_prompt(camera,contract.circle.global_position+Vector3.UP*1.86,("" if contract.opening_chance >= 0.99 else contract.hint_key),contract.hint_caption,true)
		elif danger:
			hud.world_prompt.hide()
		elif verb == &"shore_cache" and not mounted:
			hud.position_prompt(camera,L.grounded(Expedition.BANK_REWARD)+Vector3.UP*1.25,"E","南岸秘宝")
		else:
			habitat.update_prompt(focus)
	else:
		var fighting := tactical_camera()
		hud.set_state(&"combat" if fighting else &"travel")
		hud.update_context(delta,fighting,false,mounted,false)
		var stock := life.nearby_resource(player.position) if life != null else {}
		if stock.is_empty() or fighting or mounted:
			hud.world_prompt.hide()
		else:
			hud.position_prompt(camera,stock.at+Vector3.UP*0.55,"C",Life.MATERIALS[stock.kind])
	hud.place_landmark_signs(camera,landmark_signs)

# Which moment the traveler is in, so the panels can answer that instead of only
# "a fight is happening". Order matters: the bond beat and a live threat outrank
# everything else, a workbench outrides the mount it stands next to.
func hud_state(verb: StringName, danger: bool) -> StringName:
	if (contract != null and contract.active()) or (bond_moment != null and bond_moment.active()):
		return &"bond"
	if danger:
		return &"combat"
	if verb == &"shrine" or not habitat.station_focus.is_empty() or not habitat.site_focus.is_empty():
		return &"camp"
	if mounted:
		return &"ride"
	if verb == &"trace" or studies.tracked >= 0:
		return &"observe"
	return &"travel"

func toggle_pause() -> void:
	match pages.current:
		&"": open_page(&"pause")
		&"pause", &"roster": resume_play()
		&"confirm", &"guide", &"journal", &"settings": open_page(parent_page)
		&"life": resume_play()
		&"trail": open_page(&"life")
		&"create": cancel_creator()

func direction_to(destination: Vector3) -> String:
	var offset := destination-player.position
	var bearings := ["北","东北","东","东南","南","西南","西","西北"]
	var direction: String = bearings[posmod(roundi(atan2(offset.x,-offset.z)/(PI/4.0)),8)]
	return "%s   ·   %d 米" % [direction,roundi(Vector2(offset.x,offset.z).length())]

func roster_data() -> Dictionary:
	var entries: Array[String] = []
	for species in Beast.NAMES.size():
		if party.has(species):
			var record: Dictionary = party[species]
			entries.append("%s  Lv.%d%s" % [Beast.NAMES[species],record.level," · 同行" if active == species else ""])
		else:
			entries.append("%s · 未结契" % Beast.NAMES[species] if seen.has(species) else "未发现的异兽")
	var species := roster_species
	var owned := party.has(species)
	var title: String = Beast.NAMES[species] if owned or seen.has(species) else "未发现的异兽"
	var clue: String = Studies.CLUES[species] if owned else "观察并结契后，可在这里安排行动。"
	return {
		"entries":entries, "selected":species, "title":title, "owned":owned, "active":active == species,
		"use":Studies.USES[species] if owned else "",
		"order":Studies.ORDERS[studies.order(species)], "next_order":Studies.ORDERS[studies.next_order(species)],
		"clue":clue, "tracked":studies.tracked == species, "observed":studies.observed.has(species),
		"trained":studies.trained.has(species), "at_fire":seals.has(nearby_shrine()),
		"fruit":fruit, "count":studies.observed.size(),
	}

func roster_action(action: StringName) -> void:
	var command := String(action).trim_prefix("roster_")
	if command.is_valid_int():
		roster_species = clampi(int(command),0,Beast.NAMES.size()-1)
		open_page(&"roster")
		return
	var species := roster_species
	if not party.has(species):
		return
	var message := ""
	match command:
		"deploy":
			resume_play()
			request_companion(species)
			return
		"order":
			change_order(species)
		"track":
			if not studies.observed.has(species):
				studies.tracked = -1 if studies.tracked == species else species
				playtest.emit("companion_study",{"species":species,"status":"tracked" if studies.tracked == species else "untracked"})
		"train":
			if studies.observed.has(species) and not studies.trained.has(species) and seals.has(nearby_shrine()) and fruit > 0:
				fruit -= 1
				studies.trained[species] = true
				studies.orders[species] = Studies.Order.GUARD
				if species == active:
					combat.brain.next_plan = 0.0
				playtest.emit("companion_study",{"species":species,"status":"trained","cost_fruit":1})
				message = "已学会护卫，现为该伙伴的行动指令。"
	open_page(&"roster")
	pages.feedback(message)

func open_page(name: StringName) -> void:
	if name == &"title":
		audio_title_family = true
	if name == &"title" and title_scene == null and not practice:
		title_scene = TitleScene.new()
		title_scene.build(self)
	if tactics != null:
		tactics.stop_guard()
	playtest.emit("page",{"from":str(pages.current),"page":str(name)})
	if name == &"complete":
		if pages.current != &"complete":
			game_audio.play_accent("chapter")
		playtest.end_play("complete")
	paused = true
	page_elapsed = 0.0
	hud.view.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var discovered: Array[String] = []
	for species in range(6):
		discovered.append(Beast.NAMES[species]+"  ·  "+Beast.LORE[species] if seen.has(species) else "尚未发现的异兽")
	var notes: Array[String] = []
	if journey != null:
		for index in journey.trail_notes:
			notes.append(Journey.TRACE_NAMES[index])
	pages.display(name,{
		"saved":has_saved, "practice":practice, "region":hud.area.text if not hud.area.text.is_empty() else L.REGIONS[checkpoint],
		"opening_available":opening != null and not opening.departed,
		"opening_hidden":opening != null and opening.hidden,
		"checkpoint":L.REGIONS[checkpoint], "progress":"已点亮 %d / 7 处驿火 · 已结契 %d / 6 种异兽" % [seals.size(),party.size()],
		"revisit":revisit_lines(),
		"volume":master_volume, "fullscreen":fullscreen, "discovered":discovered, "traces":notes, "finale":seals.has(6),
		"roster":roster_data() if name == &"roster" else {},
		"life":life if name in [&"life",&"trail",&"equipment",&"construction",&"craft",&"site_bench",&"site_fire",&"site_bed",&"site_kiln",&"site_box"] else null, "world_life":life != null,
		"goal_visible":journey_goal_visible,
		"tactics":tactics, "frontier":frontier, "habitat":habitat,
		"profile":Life.default_profile() if name == &"create" else {},
	})
	if name == &"title":
		var focus := L.grounded(Vector3(-5.5,0,-0.7))+Vector3.UP*1.5
		camera.position = L.grounded(Vector3(7.7,0,15.6))+Vector3.UP*5.10
		camera.look_at(focus)
	if menu_capture:
		print("MENU CAPTURE: page ",name)

func revisit_lines() -> Array[String]:
	var lines: Array[String] = []
	var unbonded: Array[String] = []
	for species in range(6):
		if not party.has(species):
			unbonded.append(Beast.NAMES[species])
	if unbonded.is_empty():
		lines.append("六种异兽都已结契")
	else:
		lines.append("尚未结契 · "+"、".join(unbonded))
	if journey != null:
		var open := Journey.TRACE_NAMES.size()-journey.trail_notes.size()
		lines.append("兽迹 %d / %d" % [journey.trail_notes.size(),Journey.TRACE_NAMES.size()])
		if open > 0:
			lines.append("还有 %d 处兽迹未调查，可返回各处驿火附近寻找" % open)
	return lines

func page_action(action: StringName) -> void:
	if preparing_camera:
		return
	game_audio.play_ui("ui", tones.get("grip"))
	playtest.emit("page_action",{"action":str(action),"page":str(pages.current)})
	if pages.current == &"roster" and String(action).begins_with("roster_"):
		roster_action(action)
		return
	if String(action).begins_with("recipe_"):
		pages.workshop_selection[pages.current] = String(action).trim_prefix("recipe_")
		pages.workshop_quantity = 1
		open_page(pages.current)
		return
	if habitat != null and String(action).begins_with("station_"):
		station_action(String(action).trim_prefix("station_"))
		return
	if life != null and String(action).begins_with("life_"):
		life_action(String(action).trim_prefix("life_"))
		return
	match action:
		&"opening_hints":
			toggle_opening_hints()
			open_page(&"pause")
		&"life", &"trail", &"equipment", &"craft", &"construction": open_page(action)
		&"create_cancel": cancel_creator()
		&"create_begin": start_new_journey(pages.creator_profile())
		&"practice":
			playtest.end_play("enter_practice")
			get_tree().set_meta(ENTER_PRACTICE,true)
			get_tree().reload_current_scene()
		&"tutorial":
			if not get_tree().has_meta(&"legacy_ladder_probe"):
				return
			playtest.end_play("enter_tutorial")
			get_tree().set_meta(ENTER_TUTORIAL,true)
			get_tree().reload_current_scene()
		&"new":
			if pages.current == &"title" and not has_saved:
				start_new_journey()
			else:
				parent_page = pages.current
				open_page(&"confirm")
		&"customize": begin_creator()
		&"restart": start_new_journey()
		&"continue", &"resume": resume_play()
		&"back": open_page(parent_page)
		&"roster":
			roster_species = maxi(0,active)
			open_page(&"roster")
		&"guide", &"journal", &"settings":
			parent_page = pages.current
			open_page(action)
		&"save":
			pages.feedback("已保存进度" if save_game(false,"pause_menu") else "保存失败，请检查存储空间。")
		&"retry":
			var before := playtest_state() if playtest.enabled else {}
			retreat()
			set_companion(active)
			var saved := save_game(false,"retry")
			playtest_resume_pending = true
			resume_play()
			if not saved and not practice:
				notify("已回到驿火 · 存档失败，按 F5 重试")
			if playtest.enabled:
				playtest.emit("checkpoint_retry",{"before":before,"after":playtest_state(),"saved":saved})
				playtest.recover("retry",playtest_state())
		&"title":
			var defeated := pages.current == &"failure"
			if defeated or practice or save_game(false,"return_title"):
				if defeated and playtest.enabled:
					playtest.recover("title",playtest_state())
				playtest.end_play("title")
				get_tree().reload_current_scene()
			else:
				pages.feedback("保存失败。请留在当前旅程。")
		&"quit":
			if pages.current == &"title" or practice or save_game(false,"menu_quit"):
				if OS.has_feature("web"):
					pages.feedback("进度已保存，可直接关闭浏览器标签页。")
				else:
					get_tree().quit()
			else:
				pages.feedback("保存失败，旅程仍在运行。")

func resume_play() -> void:
	audio_title_family = false
	if preparing_camera:
		return
	# Compatibility renders compile GPU programs on first draw. Walk the entry
	# camera's fade materials behind the loading veil so the first approach at
	# the arch does not stall ~1.3s in front of the player. Restored after the
	# call was lost during later edits; the orphaned preparing_camera guard below
	# is the tell-tale of that regression.
	if framing != null and not framing.entry_fades_prepared and not demo_mode \
			and DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() == "gl_compatibility":
		preparing_camera = true
		paused = true
		await framing.prepare_entry_fades(camera)
		preparing_camera = false
	if title_scene != null:
		title_scene.finish(self)
		title_scene = null
	var from_title := pages.current == &"title" or pages.current == &""
	if from_title or playtest_resume_pending:
		var reason := "practice" if practice and pages.current == &"" else ("continue" if pages.current == &"title" else ("retry" if pages.current == &"failure" else "new"))
		playtest.begin_play(reason)
	playtest_resume_pending = false
	playtest.emit("play_resume",{"from":str(pages.current)})
	pages.dismiss()
	paused = false
	hud.view.visible = not cinematic
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture_on else Input.MOUSE_MODE_VISIBLE
	if from_title:
		update_camera(0.0,true)
		# The entry fades resume after _ready, so this line would land on top of the
		# ladder's own first announcement. The ladder owns guidance while it runs.
		if tutorial == null and opening == null:
			notify("沿山径寻找烛尾狐 · Tab 打开手札" if active < 0 else "旅程继续 · "+Beast.NAMES[active],3.0)

func station_action(action: String) -> void:
	var current: StringName = pages.current
	if action in ["equip_staff","equip_sling"]:
		var requested := action.trim_prefix("equip_")
		if life.gear.has(requested):
			tactics.weapon = requested
			tactics.sync()
		open_page(current)
		return
	if action.begins_with("put_") or action.begins_with("take_"):
		var receipt := frontier.action(action)
		open_page(current)
		pages.feedback(receipt)
		return
	if action in ["commission","claim"]:
		var receipt := habitat.commission() if action == "commission" else habitat.claim_work()
		open_page(current)
		pages.feedback(receipt)
		return
	if life.blocked(self):
		pages.feedback("离开战斗并下鞍后再操作。")
		return
	if action in ["char","iron","collect","pike","sharp","roof"] or action.begins_with("make_"):
		if habitat.start_production(action.trim_prefix("make_"),pages.workshop_quantity):
			resume_play()
		return
	resume_play()
	if action in ["sleep","rest"]:
		habitat.start_task("rest",action == "sleep",1.10 if action == "sleep" else 0.70,"bed")
	elif action in ["pitch","kiln"]:
		habitat.start_task("build",action,0.82,"craft")

func life_action(action: String) -> void:
	var result := ""
	match action:
		"eat": result = life.eat()
		"rest": result = life.rest(self,false)
		"sleep": result = life.rest(self,true)
		"camp": result = life.pitch(self)
		"workshop":
			open_page(&"workshop")
			return
		"goal":
			journey_goal_visible = not journey_goal_visible
			result = "章节目标已重新显示" if journey_goal_visible else "自由旅行 · 已隐藏章节指引"
		"mark":
			var note := pages.trail_note()
			if note.is_empty():
				pages.feedback("写下想记录的事情。")
				return
			result = life.mark(self,note)
	if action.begins_with("make_"):
		var item := action.trim_prefix("make_")
		result = life.make(self,item)
		if tactics != null and life.gear.has(item):
			tactics.select_new(item)
	if frontier != null and action.begins_with("work_"):
		result = frontier.action(action.trim_prefix("work_"))
	var page := pages.current
	open_page(page)
	pages.feedback(result)

func begin_creator() -> void:
	if life == null:
		start_new_journey()
		return
	creator_parent = pages.current
	open_page(&"create")

func cancel_creator() -> void:
	open_page(creator_parent)

func build_embark_veil(message := "正在凝聚青丘灵脉 · 踏入山海世界") -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 120
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(root)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.051,0.122,0.125,1.0)
	root.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation",14)
	root.add_child(box)
	var crest := Label.new()
	crest.text = "山海驭兽录"
	crest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crest.add_theme_font_override("font",Palette.font(true))
	crest.add_theme_font_size_override("font_size",44)
	crest.add_theme_color_override("font_color",Palette.PAPER)
	box.add_child(crest)
	var sub := Label.new()
	sub.text = message
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font",Palette.font(false))
	sub.add_theme_font_size_override("font_size",17)
	sub.add_theme_color_override("font_color",Palette.GOLD)
	box.add_child(sub)
	return layer

func start_new_journey(profile: Dictionary = {}) -> void:
	if get_tree().has_meta(&"starting_journey"):
		return
	var data := {"version":1,"position":[L.START.x,L.START.z],"party":{},"seen":[],"claimed":[],
		"seals":[0],"active":-1,"fruit":4,"tokens":6,"hp":100,"checkpoint":0,"victory":false}
	if life != null:
		var fresh_life := Life.new()
		fresh_life.profile = Life.normalize_profile(profile)
		fresh_life.record("空手从驿火渡启程")
		data["life"] = fresh_life.pack()
		data["opening"] = {}
	if not write_journey(data,"new_journey"):
		pages.feedback("无法创建旅程，当前存档仍保留。")
		return
	playtest.end_play("restart")
	if menu_capture or practice or demo_mode or life == null:
		get_tree().set_meta(ENTER_FRESH,true)
		if menu_capture:
			get_tree().set_meta(CAPTURE_ROUND,capture_round+1)
		if OS.has_feature("web") and not demo_mode and not get_tree().has_meta(&"page_test") and DisplayServer.get_name() != "headless":
			get_tree().set_meta(&"starting_journey",true)
			add_child(build_embark_veil())
			await get_tree().process_frame
			await get_tree().process_frame
			get_tree().remove_meta(&"starting_journey")
		var error := get_tree().reload_current_scene()
		if error != OK:
			get_tree().remove_meta(ENTER_FRESH)
			pages.feedback("已保存新旅程，请从标题继续。")
		return
	if not load_game():
		pages.feedback("已保存新旅程，请从标题继续。")
		return
	has_saved = true
	begin_loaded_journey()

func begin_loaded_journey() -> void:
	reset_wild_beasts()
	for entry in effects:
		if is_instance_valid(entry.node):
			entry.node.queue_free()
	effects.clear()
	target = null
	gate_finish_pending = false
	velocity = Vector3.ZERO
	yaw = 0.0
	pitch = 0.29
	camera_distance = 7.5
	set_companion(active)
	if life != null:
		life.sync(self)
	if tactics != null:
		tactics.sync()
	if habitat != null:
		habitat.refresh()
	player.rotation.y = 0
	playtest_resume_pending = true
	resume_play()

func advance_menu_capture(delta: float) -> void:
	page_elapsed += delta
	if pages.current == &"title" and page_elapsed > 3.0:
		start_new_journey()
	elif pages.current == &"complete" and page_elapsed > 3.1:
		page_action(&"new")
	elif pages.current == &"confirm" and page_elapsed > 2.35:
		page_action(&"restart")
	elif pages.current == &"failure" and page_elapsed > 1.3:
		page_action(&"retry")
	elif capture_round > 1 and page_elapsed > 2.2:
		print("MENU CAPTURE PASS: title, journey, completion, confirmation and clean restart")
		get_tree().quit()

func settings_path() -> String:
	return TEST_SETTINGS if get_tree().has_meta(&"page_test") else SETTINGS

func load_settings() -> void:
	if demo_mode:
		return
	var config := ConfigFile.new()
	if config.load(settings_path()) == OK:
		master_volume = clampf(float(config.get_value("audio","volume",100.0)),0.0,100.0)
		fullscreen = bool(config.get_value("display","fullscreen",false))
	apply_settings()

func apply_settings() -> void:
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master,master_volume <= 0.0)
	AudioServer.set_bus_volume_db(master,linear_to_db(maxf(0.001,master_volume/100.0)))
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)

func change_volume(value: float) -> void:
	master_volume = value
	apply_settings()
	save_settings()

func change_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	apply_settings()
	save_settings()

func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio","volume",master_volume)
	config.set_value("display","fullscreen",fullscreen)
	if config.save(settings_path()) != OK:
		pages.feedback("设置已应用，无法保存到本机。")

func save_game(announce := true, reason := "gameplay") -> bool:
	if practice:
		playtest.save_result("write",save_path(),"skipped","","practice")
		if announce:
			notify("练习独立于旅程存档")
		return false
	var data := {"version":1,"position":[player.position.x,player.position.z],
		"party":pack_keys(party),"seen":seen.keys(),"claimed":claimed.keys(),"seals":seals.keys(),
		"active":active,"fruit":fruit,"tokens":tokens,"jade_seals":jade_seals,"use_jade_seal":use_jade_seal,"contract_slips":pack_keys(slips),"hp":hp,"checkpoint":checkpoint,
		"victory":victory}
	if journey != null:
		data["valley"] = journey.pack()
		data["expedition"] = expedition.pack()
		if trails != null:
			data["trails"] = trails.pack()
		data["studies"] = studies.pack()
	if life != null:
		data["life"] = life.pack()
		data["show_goal"] = journey_goal_visible
		if opening != null:
			data["opening"] = opening.pack()
	if tactics != null:
		data["field"] = tactics.pack()
	if frontier != null:
		data["frontier"] = frontier.pack()
	if habitat != null:
		data["habitat"] = habitat.pack()
	var ok := write_journey(data,reason)
	has_saved = has_saved or ok
	if announce:
		notify("旅程已保存" if ok else "存档写入失败")
	return ok

func save_path() -> String:
	if life_showcase is WildShowcase:
		return "user://wild-v08-capture.json"
	if life_showcase is ValleyShowcase:
		return "user://valley-v08-capture.json"
	if life_showcase is FrontierShowcase:
		return "user://world-frontier-capture.json"
	if life_showcase != null:
		return "user://world-depth-capture.json" if life_showcase is DepthShowcase else "user://world-life-capture.json"
	if get_tree().has_meta(&"page_test"):
		return TEST_SAVE
	if menu_capture:
		return MENU_SAVE
	if not slice_capture_slot.is_empty():
		return slice_capture_slot
	return DEMO_SAVE if demo_mode else (WORLD_SAVE if life != null else SAVE)

func write_journey(data: Dictionary, reason := "gameplay") -> bool:
	var path := save_path()
	var staging := path+".tmp"
	var payload := JSON.stringify(data)
	var file := FileAccess.open(staging,FileAccess.WRITE)
	if file == null:
		playtest.save_result("write",path,"staging_open_failed","",reason)
		return false
	file.store_string(payload)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if ok:
		ok = DirAccess.rename_absolute(staging,path) == OK
	if not ok:
		DirAccess.remove_absolute(staging)
		playtest.save_result("write",path,"staging_or_replace_failed","",reason)
		return false
	var verified := FileAccess.get_file_as_string(path) == payload
	playtest.save_result("write",path,"ok" if verified else "verify_failed",payload.sha256_text() if verified and playtest.enabled else "",reason)
	return verified

func pack_keys(source: Dictionary) -> Dictionary:
	var result := {}
	for k in source:
		result[str(k)] = source[k]
	return result

# Seats are transient in v1 saves. A former lake crossing must resume on
# standable ground, not silently spawn a walking traveler in deep water.
func restore_bank(at: Vector3) -> Vector3:
	# Mounted state is transient: never restore a walking traveler in fire.
	if Routes.in_southern_embers(at):
		return L.ground(Routes.SOUTH_EMBERS.get_center().x,Routes.SOUTH_EMBERS.end.z+1.0)
	if Topography.jianhu_depth(at,L) <= Topography.WADE_LIMIT:
		return at
	for ring in range(1,33):
		for sector in range(16):
			var offset := Vector3.BACK.rotated(Vector3.UP,TAU*sector/16.0)*(ring*0.5)
			var candidate := L.grounded(at+offset)
			if Topography.jianhu_depth(candidate,L) <= 0.08 and Space.clear(candidate,Space.WALK_RADIUS+0.14,spatial_obstacles):
				return candidate
	return L.grounded(L.SHRINES[5]+Vector3.BACK*4.0)

func load_game() -> bool:
	var path := save_path()
	if path == WORLD_SAVE and not FileAccess.file_exists(path):
		for previous in [WORLD_V07_SAVE,WORLD_V06_SAVE,WORLD_V05_SAVE,WORLD_V04_SAVE,WORLD_V03_SAVE,WORLD_PREVIOUS_SAVE,SAVE]:
			path = previous
			if FileAccess.file_exists(previous):
				break
	if path == SAVE and not FileAccess.file_exists(path):
		path = COMBAT_SAVE if FileAccess.file_exists(COMBAT_SAVE) else PREVIOUS_SAVE
	if not FileAccess.file_exists(path):
		playtest.save_result("load",path,"missing")
		return false
	var payload := FileAccess.get_file_as_string(path)
	var revision := payload.sha256_text() if playtest.enabled else ""
	var data = JSON.parse_string(payload)
	if not data is Dictionary or data.get("version",0) != 1:
		playtest.save_result("load",path,"invalid_version_or_json",revision)
		return false
	if not data.get("position",[]) is Array or not data.get("party",{}) is Dictionary:
		playtest.save_result("load",path,"invalid_shape",revision)
		return false
	for section in ["seen","claimed","seals"]:
		if not data.get(section,[]) is Array:
			playtest.save_result("load",path,"invalid_shape",revision,section)
			return false
	for record in data.get("party",{}).values():
		if not record is Dictionary:
			playtest.save_result("load",path,"invalid_shape",revision,"party_record")
			return false
	explore_cd = 0.0 # Transient; keep version-1 saves unchanged.
	var coords: Array = data.get("position",[L.START.x,L.START.z])
	if coords.size() == 2:
		player.position = L.ground(clampf(float(coords[0]),-53,53),clampf(float(coords[1]),-238,38))
		if journey != null:
			player.position = restore_bank(Interactions.shrine_free_position(player.position,spatial_obstacles))
	party.clear()
	for k in data.get("party",{}):
		var i := int(k)
		if i in range(6):
			var record: Dictionary = data.party[k]
			party[i] = {"level":maxi(1,int(record.get("level",1))),"xp":maxi(0,int(record.get("xp",0))),"bond":maxi(1,int(record.get("bond",1)))}
	for pair in [[seen,"seen"],[claimed,"claimed"],[seals,"seals"]]:
		pair[0].clear()
		for k in data.get(pair[1],[]):
			pair[0][int(k)] = true
	seals[0] = true
	active = int(data.get("active",-1))
	fruit = int(data.get("fruit",4))
	tokens = maxi(0,int(data.get("tokens",6)))
	jade_seals = maxi(0,int(data.get("jade_seals",0)))
	use_jade_seal = jade_seals > 0 and bool(data.get("use_jade_seal",false))
	slips.clear()
	var attempts = data.get("contract_slips",{})
	if attempts is Dictionary:
		for key in attempts:
			if str(key).is_valid_int() and (attempts[key] is float or attempts[key] is int):
				slips[int(key)] = clampi(int(attempts[key]),0,3)
	hp = clampf(float(data.get("hp",100.0)),1,100)
	checkpoint = clampi(int(data.get("checkpoint",0)),0,6)
	victory = data.get("victory",false)
	if journey != null:
		journey.restore(data.get("valley",{}))
		expedition.restore(data.get("expedition",{}))
		if trails != null:
			trails.restore(data.get("trails",{}))
		var study_data = data.get("studies",{})
		studies.restore(study_data if study_data is Dictionary else {},party)
	if life != null:
		var layer = data.get("life",{})
		life.restore(layer if layer is Dictionary else {},not data.has("life"))
		if tactics != null:
			var field = data.get("field",{})
			tactics.restore(field if field is Dictionary else {})
		if frontier != null:
			var production = data.get("frontier",{})
			frontier.restore(production if production is Dictionary else {})
		if habitat != null:
			var region_data = data.get("habitat",{})
			habitat.restore(region_data if region_data is Dictionary else {})
		journey_goal_visible = bool(data.get("show_goal",true))
		var opening_data = data.get("opening")
		if opening_data is Dictionary:
			opening = Opening.new(self,opening_data)
	playtest.save_result("load",path,"ok",revision)
	return true

func region_at_player() -> int:
	var at := player.position
	if at.z < -204:
		return 6
	if at.z < -158:
		return 5
	if at.z < -119:
		return 4
	if at.z < -79:
		return 3
	if at.z < -39 and at.x > 7:
		return 2
	return 1 if at.z < -18 else 0

func playtest_state() -> Dictionary:
	var guard = combat.guardian
	var enemy := target
	if is_instance_valid(enemy) and enemy.position.distance_squared_to(player.position) > 144.0:
		enemy = null
	var boss: Beast = guard.guardian_body if is_instance_valid(guard.guardian_body) else null
	var engaged: bool = (is_instance_valid(enemy) and (enemy.move_age >= 0.0 or enemy.hp < Beast.HEALTH[enemy.kind])) or guard.nearby()
	var partner := playtest_beast(companion)
	if not partner.is_empty():
		partner["intent"] = combat.brain.intent
		partner["goal"] = PlaytestLog.point(combat.brain.goal)
	var guardian_state := playtest_beast(boss) if is_instance_valid(boss) and beasts.has(boss) and Space.flat(boss.position-player.position).length_squared() < 225.0 else {}
	if not guardian_state.is_empty():
		guardian_state.merge({"attack":guard.attack,"attack_id":guard.turn_index,"posture":guard.posture,
			"exposed":guard.exposed,"opening":guard.opening,"opening_from_fox":guard.opening_from_fox,
			"aim": "fox" if is_instance_valid(guard.fox_aim) else "player","ward":guard.ward})
	return {"position":PlaytestLog.point(player.position),"velocity":PlaytestLog.point(velocity),"yaw":snappedf(player.rotation.y,0.001),
		"camera_yaw":snappedf(yaw,0.001),"camera_pitch":snappedf(pitch,0.001),"region":L.REGIONS[region_at_player()],
		"hp":hp,"fruit":fruit,"tokens":tokens,"checkpoint":checkpoint,"mounted":mounted,"boarding":boarding(),
		"survival":{"satiety":life.satiety,"energy":life.energy,"wound":life.wound,"minute":life.minute} if life != null else {},
		"active":active,"party":pack_keys(party),"seen":seen.keys(),"seals":seals.keys(),"victory":victory,
		"journey":journey.pack() if journey != null else {},"target":playtest_beast(enemy),"partner":partner,
		"guardian":guardian_state,"engaged":engaged,"staff_age":combat.staff_age,"dodge_left":dodge_time,
		"invuln":invuln,"stun":guard.hero_stun,"art_cd":skill_cd}

func ai_public_screen() -> Dictionary:
	var view := {"page":str(pages.current) if paused else "playing","hud":{},"buttons":[]}
	if paused:
		var viewport_size := get_viewport().get_visible_rect().size
		for action in pages.actions:
			var button: Button = pages.actions[action]
			if button.disabled or not button.is_visible_in_tree():
				continue
			var center := button.get_global_rect().get_center()/viewport_size
			view.buttons.append({"action":str(action),"label":button.text,"x":center.x,"y":center.y,"focused":button.has_focus()})
		return view
	if not hud.view.is_visible_in_tree():
		return view
	view.hud = {"region":hud.area.text,"objective":hud.objective.text,"waypoint":hud.waypoint.text,
		"resources":hud.resources.text,"party":hud.party.text,"status":hud.ride_hints.text if hud.ride_hints.is_visible_in_tree() else hud.status.text,
		"notice":hud.toast.text if hud.toast_panel.is_visible_in_tree() else "",
		"target":hud.target.text if hud.target.is_visible_in_tree() else "",
		"hint":hud.tip.text if hud.tip.is_visible_in_tree() else "",
		"hp":hud.health.value,"hp_max":hud.health.max_value}
	if hud.target_hp.is_visible_in_tree():
		view.hud["target_health_fraction"] = hud.target_hp.value/hud.target_hp.max_value
	view["self_motion"] = {"position_xz":[snappedf(player.position.x,0.10),snappedf(player.position.z,0.10)],
		"camera_heading":snappedf(yaw,0.03),"body_heading":snappedf(player.rotation.y,0.03),"mounted":mounted}
	if is_instance_valid(target) and view.hud.target.contains(Beast.NAMES[target.kind]):
		var chest := target.position+Vector3.UP*(1.4 if target.kind == 2 else 0.75)
		if camera.is_position_in_frustum(chest) and camera_clearance(camera.position,chest) >= 0.99:
			var screen := camera.unproject_position(chest)/get_viewport().get_visible_rect().size
			var offset := Space.flat(target.position-player.position)
			view["visible_target"] = {"x":snappedf(screen.x,0.01),"y":snappedf(screen.y,0.01),
				"range":snappedf(offset.length(),0.5),"bearing":snappedf(atan2(offset.x,-offset.y),PI/12.0)}
	return view

func playtest_beast(beast: Beast) -> Dictionary:
	if not is_instance_valid(beast):
		return {}
	return {"id":beast.id,"species":beast.kind,"position":PlaytestLog.point(beast.position),"hp":beast.hp,
		"yaw":snappedf(beast.rotation.y,0.001),"move_age":beast.move_age,"windup":beast.windup,
		"recovery":beast.recovery,"ember_mark":beast.ember_mark}

func observe_playtest_partner() -> void:
	if not is_instance_valid(companion):
		playtest_partner_signature = ""
		return
	var intent: String = "mounted" if mounted else ("boarding" if boarding() else str(PartnerBrain.Intent.keys()[combat.brain.intent]).to_lower())
	var enemy: Beast = combat.brain.last_enemy
	var enemy_id := enemy.id if is_instance_valid(enemy) else -1
	var signature := "%d:%s:%d" % [active,intent,enemy_id]
	if playtest_partner_signature != signature:
		playtest_partner_signature = signature
		playtest.emit("partner_intent",{"species":active,"intent":intent,"target":enemy_id,"goal":PlaytestLog.point(combat.brain.goal),
			"position":PlaytestLog.point(companion.position)})

var effect_torus: TorusMesh

func warm_combat_effects() -> void:
	var at := camera.global_position+(-camera.global_transform.basis.z)*4.0
	effect(at,Color(0.9,0.6,0.3),1.0,0.2,true)
	projectile(at,at+Vector3.RIGHT,Color(0.9,0.6,0.3),0.2)
	for style in range(6):
		combat.vfx.contact_stamp(style,at,Vector3.FORWARD)
	await get_tree().process_frame
	await get_tree().process_frame

func effect(at: Vector3, hue: Color, radius: float, life: float, burst := true) -> void:
	var node := F.pivot(self,at+Vector3.UP*0.10)
	if effect_torus == null:
		effect_torus = TorusMesh.new()
		effect_torus.inner_radius = 0.92
		effect_torus.outer_radius = 1.0
		effect_torus.rings = 32
		effect_torus.ring_segments = 9
	var torus: TorusMesh = effect_torus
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

func contact_feedback(style: int, at: Vector3, direction: Vector3) -> void:
	combat.vfx.contact_stamp(style,at,direction)
	play_sound(["wood_contact","ember_contact","wind_contact","bedrock_contact","armor_contact","fox_contact"][style],at)
	camera_contact = 1.0
	camera_contact_style = style

func prepare_audio() -> void:
	# The first hit of a session must not pay for opening and decoding its one-shot.
	for effect in ["strike","mine","hurt","dodge","forge","wood","ui","crafted","growth","bonded","chapter"]:
		game_audio.load_audio("effects/" + effect)
	var specs := {
		"bond":[392.0,0.79,0.04,0.40], "step":[158.0,0.24,0.27,0.42],
		"hoof":[102.0,0.15,0.42,0.26], "foot":[122.0,0.093,0.52,0.20],
		"grip":[152.0,0.13,0.79,0.27], "saddle":[123.0,0.24,0.68,0.39],
		"staff_air":[192.0,0.19,0.88,0.50], "staff_hit":[217.0,0.17,0.63,0.87],
		"staff_rock":[315.0,0.23,0.76,0.82], "ember_break":[481.0,0.31,0.59,0.89],
		"fox_draw":[218.0,0.29,0.71,0.61], "fox_slice":[321.0,0.31,0.90,0.79],
		"deer_draw":[348.0,0.50,0.07,0.47], "deer_ring":[518.0,0.73,0.04,0.74],
		"stone_draw":[54.0,0.64,0.33,0.62], "stone_slam":[79.0,0.64,0.77,1.0],
		"break_stone":[254.0,0.38,0.82,0.83],
		"pounce_draw":[79.0,0.40,0.42,0.62], "pounce_hit":[101.0,0.27,0.79,0.87],
		"sweep_draw":[166.0,0.52,0.90,0.60], "sweep_hit":[146.0,0.31,0.83,0.88],
		"guard_tik":[400.0,0.15,0.31,0.62], "ward_catch":[620.0,0.50,0.06,0.82],
		"wood_contact":[181.0,0.16,0.54,0.92], "ember_contact":[355.0,0.27,0.72,0.90],
		"wind_contact":[407.0,0.43,0.12,0.82], "bedrock_contact":[48.0,0.49,0.78,1.0],
		"armor_contact":[410.0,0.14,0.44,0.63], "fox_contact":[306.0,0.20,0.83,0.70],
		"vault_land":[77.0,0.17,0.67,0.49], "hurt_light":[127.0,0.16,0.38,0.52], "hurt_stone":[56.0,0.37,0.46,0.75],
		"hit_stone":[236.0,0.21,0.70,0.84],
		"fire":[74.0,0.32,0.28,0.37], "ward_ping":[784.0,0.38,0.03,0.49],
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7303
	for key in specs:
		var bytes := PackedByteArray()
		var freq: float = specs[key][0]
		var duration: float = specs[key][1]
		bytes.resize(int(22050*duration)*2)
		var memory := 0.0
		for i in range(bytes.size()/2):
			var x := float(i)/22050
			var u := x/duration
			var env := minf(x*230.0,1.0)*pow(1.0-u,2.3)
			var raw := rng.randf_range(-1.0,1.0)
			memory = lerpf(memory,raw,0.087)
			var noise := (raw*0.49+memory*1.4)*float(specs[key][2])
			var wave := 0.51*sin(TAU*x*freq*(1.0-u*0.44))+0.21*sin(TAU*x*freq*1.51)
			if key.ends_with("_draw") or key == "staff_air":
				env = sin(PI*u)*smoothstep(0.0,0.32,u)
			if key.begins_with("deer") or key in ["bond","ward_catch"]:
				wave = 0.56*sin(TAU*x*freq)+0.22*sin(TAU*x*freq*1.498+sin(x*12.0))+0.13*sin(TAU*x*freq*2.01)
			elif key == "stone_slam":
				wave += 0.56*sin(TAU*x*38.0)*(1.0-u)+noise*sin(TAU*u*7.0)*0.43
			elif key == "staff_air" or key == "fox_slice" or key == "fox_draw":
				wave = wave*0.19+(raw-memory)*float(specs[key][2])*0.61
				noise *= 0.58
			if key == "staff_rock" or key == "staff_hit" or key == "hit_stone":
				wave += 0.29*sin(TAU*x*freq*3.96)*exp(-x*38.0)
			match key:
				"wood_contact", "armor_contact":
					wave += sin(TAU*x*freq*4.6)*exp(-x*91.0)*0.52
				"ember_contact", "fox_contact":
					wave = wave*0.40+sin(TAU*x*freq*(1.3-0.7*u))*exp(-u*3.8)*0.24
					noise += (raw-memory)*exp(-u*4.0)*0.45
				"wind_contact":
					wave = sin(TAU*x*freq)*0.34+sin(TAU*x*freq*1.495)*0.29+sin(TAU*x*105.0)*exp(-u*11.0)*0.44
				"bedrock_contact":
					wave += sin(TAU*x*(57.0-26.0*u))*0.46
					noise += memory*exp(-pow((u-0.24)*14.0,2))*0.66
			var value := clampf((wave+noise)*env*float(specs[key][3]),-1.0,1.0)
			bytes.encode_s16(i*2,int(value*23900.0))
		var sample := AudioStreamWAV.new()
		sample.format = AudioStreamWAV.FORMAT_16_BITS
		sample.mix_rate = 22050
		sample.data = bytes
		tones[key] = sample

func play_sound(key: String, at := Vector3.INF) -> void:
	if voices.is_empty():
		return
	var replacement := str({"staff_hit": "strike", "staff_rock": "mine", "hurt_light": "hurt",
		"dodge": "dodge", "chop_tree": "wood", "mine_rock": "mine", "forge_strike": "forge"}.get(key, ""))
	var stream: AudioStream = game_audio.load_audio("effects/" + replacement) if not replacement.is_empty() else null
	if stream == null:
		var original := str({"dodge": "step", "chop_tree": "staff_hit", "mine_rock": "staff_rock",
			"forge_strike": "hit_stone"}.get(key, key))
		stream = tones.get(original)
	if stream == null:
		return
	var foley := key in ["foot", "hoof", "saddle", "vault_land", "fire", "step", "chop_tree", "mine_rock", "forge_strike"]
	# Separate short foley from combat so steps cannot cut off impact transients.
	var first := 0 if foley else 3
	var count := 3 if foley else 5
	var selected := first + posmod(voice_index, count)
	for offset in range(count):
		var index := first + posmod(voice_index + offset, count)
		if not voices[index].playing:
			selected = index
			break
	voice_index += 1
	var voice := voices[selected]
	voice.global_position = player.position if at == Vector3.INF else at
	voice.bus = &"Foley" if foley else &"Combat"
	voice.unit_size = 2.6 if foley else 4.6
	voice.max_distance = 16.0 if foley else 30.0
	# Preserve headroom for clustered hits and quiet background loops.
	voice.volume_db = -8.0 if foley else -5.0
	match key:
		"foot": voice.volume_db = -5.0
		"hoof": voice.volume_db = -3.0
		"saddle", "vault_land": voice.volume_db = -4.0
		"staff_hit", "dodge": voice.volume_db = -3.0
		"chop_tree", "mine_rock", "forge_strike": voice.volume_db = -5.0
	# Nearby sources keep their authored level when the listener is at the traveler.
	voice.max_db = voice.volume_db
	voice.pitch_scale = game_audio.rng.randf_range(0.93, 1.07)
	voice.stream = stream
	voice.play()
