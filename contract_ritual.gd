extends RefCounted

const Form = preload("res://forms.gd")
const Beast = preload("res://beast.gd")
const Items = preload("res://workshop_items.gd")
const DURATION := 1.62
const ANSWER_FROM := 0.59
const ANSWER_TO := 1.39

var host: Node3D
var enemy: Beast
var age := 0.0
var jade := false
var answered := false
var opening_chance := 0.0
var starting_hit_serial := 0
var circle: Node3D
var threads: Node3D
var slip: Node3D
var tablet: Node3D
var hint_key := ""
var hint_caption := ""
var original_rotation := 0.0
var sounded := false

func _init(world: Node3D) -> void:
	host = world

func active() -> bool:
	return is_instance_valid(circle)

static func chance(world: Node3D, target: Beast, fine: bool) -> float:
	if (target.kind == 0 and not world.party.has(0)) or target.id in [8,21]:
		return 1.0
	var ratio: float = target.hp/Beast.HEALTH[target.kind]
	var baseline: float = [0.76,0.71,0.67,0.69,0.66,0.65][target.kind]
	var recovery := 0.14 if target.recovery > 0.0 else 0.0
	var adaptation := 0.18*int(world.slips.get(target.id,0))
	return clampf(baseline+(0.43-ratio)*0.43+recovery+adaptation+(0.18 if fine else 0.0),0.60,1.0)

func begin(target: Beast, fine: bool) -> void:
	if active():
		return
	enemy = target
	jade = fine
	age = 0.0
	answered = false
	sounded = false
	starting_hit_serial = host.combat_hit_serial
	opening_chance = chance(host,target,jade)
	original_rotation = target.rotation.y
	var facing: Vector3 = (target.position-host.player.position).slide(Vector3.UP)
	if facing.length_squared() > 0.04:
		host.player.rotation.y = host.heading(facing)
	host.velocity = Vector3.ZERO
	if host.tactics != null:
		host.tactics.stop_guard()
	circle = Form.pivot(host,target.position)
	var tint := Items.MINT if fine else Items.BRASS
	make_ring(circle,1.36,0.1,tint,48)
	make_ring(circle,1.64,0.05,tint,48)
	threads = Form.pivot(circle,Vector3.UP*0.12)
	make_ring(threads,1.19,0.0,tint,36)
	for index in 12:
		var turn := index*TAU/12
		var direction := Vector3(cos(turn),0,sin(turn))
		Form.beam(circle,direction*1.39+Vector3.UP*0.12,direction*1.64+Vector3.UP*0.12,0.012,0.013,tint,4)
		if index%3 == 0:
			var point := direction*1.28
			Form.beam(threads,point,point*0.77+Vector3.UP*1.06,0.022,0.012,tint,5)
			Form.beam(threads,point*0.77+Vector3.UP*1.06,point*0.46+Vector3.UP*1.72,0.012,0.02,tint,5)
	hint_key = ""
	hint_caption = "落印"
	slip = Form.pivot(host,host.player.position+Vector3.UP*1.13)
	tablet = Items.model(slip,"jade_seal" if jade else "seal")
	tablet.scale *= 0.28
	host.play_sound("grip",host.player.position)
	host.combat.vfx.cancel_tell(enemy)
	enemy.windup = 0.0
	enemy.move_phase = 0.0
	enemy.move_age = -1.0
	enemy.lunge = 0.0
	enemy.moving = 0.0

func make_ring(parent: Node3D, radius: float, lift: float, hue: Color, segments: int) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = hue
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,material)
	for index in segments+1:
		var theta := TAU*index/segments
		var direction := Vector3(cos(theta),0,sin(theta))
		mesh.surface_add_vertex(direction*(radius-0.019)+Vector3.UP*lift)
		mesh.surface_add_vertex(direction*(radius+0.019)+Vector3.UP*lift)
	mesh.surface_end()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var drawing := MeshInstance3D.new()
	drawing.mesh = mesh
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(drawing)

func answer() -> void:
	if age >= ANSWER_FROM and age <= ANSWER_TO and not answered:
		answered = true
		host.play_sound("ward_catch",enemy.position)
		host.effect(enemy.position,Items.MINT,1.65,0.40)

func tick(delta: float) -> void:
	if not is_instance_valid(enemy) or enemy.hp <= 0.0 or host.hp <= 0.0 or host.combat_hit_serial != starting_hit_serial or host.player.position.distance_to(circle.position) > 7.6:
		cancel("施契中断 · 契印未消耗")
		return
	age += delta
	circle.scale = Vector3.ONE*lerpf(0.47,1.0,smoothstep(0.05,0.53,age))
	threads.rotation.y = age*2.3
	threads.scale = Vector3.ONE*lerpf(1.1,0.69,smoothstep(0.42,DURATION,age))
	var center := enemy.position+Vector3.UP*(1.38+0.28*sin(age*2.7))
	slip.position = slip.position.lerp(center,1.0-exp(-delta*6.0))
	tablet.rotation.y += delta*5.4
	enemy.rotation.y = original_rotation+sin(age*(15.0+enemy.kind))*0.18*sin(clampf(age/DURATION,0,1)*PI)
	if age >= ANSWER_FROM and age <= ANSWER_TO and not answered:
		hint_key = "E"
		hint_caption = "初遇灵犀 · 必成（按 E 应印）" if opening_chance >= 0.99 else ("合印  ·  %d%% → %d%%" % [roundi(opening_chance*100),roundi(minf(1.0,opening_chance+0.28)*100)])
		if not sounded:
			sounded = true
			host.play_sound("ward_ping",enemy.position)
	else:
		hint_key = ""
		hint_caption = "灵纹已合" if answered else ("落印" if age < ANSWER_FROM else "结纹")
	if age >= DURATION:
		var resolved := enemy
		var boost := 0.28 if answered else 0.0
		cancel()
		host.resolve_contract(resolved,jade,minf(1.0,opening_chance+boost),answered)

func cancel(message := "") -> void:
	if is_instance_valid(enemy):
		enemy.rotation.y = original_rotation
	enemy = null
	if is_instance_valid(circle):
		circle.queue_free()
	if is_instance_valid(slip):
		slip.queue_free()
	circle = null
	slip = null
	host.player.show_labor("",0)
	if not message.is_empty():
		host.notify(message)
