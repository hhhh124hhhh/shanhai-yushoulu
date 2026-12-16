extends RefCounted
# Baize's moving compass is a bearing, not a pathfinder: it never grants
# traversal, records a note or picks up a prize. It lives only for this cast.
const L = preload("res://landscape.gd")
const Terrain = preload("res://valley_topography.gd")
const Space = preload("res://combat_space.gd")
const SOUTH := -101.0
const DURATION := 6.0
const STEPS := 36

var seconds := 0.0
var target := Vector3.INF
var root: MeshInstance3D
var ribbon := ImmediateMesh.new()

func build(parent: Node3D) -> void:
	root = MeshInstance3D.new()
	root.name = "BaizeTraceGuide"
	root.mesh = ribbon
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	root.material_override = mat
	root.hide()
	parent.add_child(root)

func available(world: Node3D) -> bool:
	return world.journey != null and is_instance_valid(world.player) and world.player.position.z < SOUTH \
		and world.active == 5 and is_instance_valid(world.companion)

func nearest(world: Node3D) -> Vector3:
	if world.journey == null or not is_instance_valid(world.player):
		return Vector3.INF
	var origin: Vector3 = world.player.position
	var best: Vector3 = world.trails.unclaimed_trace(world) if world.trails != null else Vector3.INF
	var gap := Space.flat(best-origin).length_squared() if best.is_finite() else INF
	for i in world.journey.TRACES.size():
		var spot: Vector3 = world.journey.TRACES[i]
		if spot.z >= SOUTH or world.journey.trail_notes.has(i):
			continue
		var distance := Space.flat(spot-origin).length_squared()
		if distance < gap:
			gap = distance
			best = spot
	return best

func cast(world: Node3D) -> bool:
	if not available(world):
		return false
	target = nearest(world)
	if not target.is_finite():
		return false
	seconds = DURATION
	world.play_sound("bond",world.player.position)
	world.effect(world.player.position,Color("#76e6cd"),1.6,0.72)
	world.notify("瑞眼巡踪 · 随青金流光寻找兽迹",2.8)
	world.playtest.emit("exploration_event",{"id":"trace_reveal","target":[target.x,target.z]})
	draw(world.player.position)
	return true

func stop() -> void:
	seconds = 0.0
	target = Vector3.INF
	if is_instance_valid(root):
		root.hide()

func update(world: Node3D, delta: float) -> void:
	if seconds <= 0.0:
		return
	seconds -= delta
	if seconds <= 0.0 or not available(world):
		stop()
		return
	# Re-select after an E pickup or a change of direction; never lead back
	# to an already-recorded trace.
	target = nearest(world)
	if not target.is_finite():
		stop()
		return
	draw(world.player.position)

func draw(origin: Vector3) -> void:
	var offset := (target-origin).slide(Vector3.UP)
	var length := minf(16.0,offset.length())
	root.visible = length > 0.12
	if not root.visible:
		return
	var direction := offset.normalized()
	var side := Vector3.UP.cross(direction)
	var age := DURATION-seconds
	# One unlit GL-compatible strip, hugging the ground even across a slope.
	# The moving gold crests carry direction without a full-screen overlay.
	ribbon.clear_surfaces()
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(STEPS+1):
		var u := float(i)/STEPS
		var wave := u*TAU*2.0-age*4.0
		var at := origin+direction*length*u+side*0.19*sin(wave)*sin(PI*u)
		at = L.grounded(at)
		at.y += Terrain.jianhu_depth(at,L)+0.36+0.24*sin(PI*u)+0.065*cos(wave)
		var crest := pow(0.5+0.5*cos(wave*2.0),4.0)
		var tint := Color("#4de3d8").lerp(Color("#ffdb80"),crest)
		tint.a = minf(1.0,seconds*2.0)*(0.60+0.40*crest)
		var wing := side*(0.049+0.07*crest)*(1.0-smoothstep(0.91,1.0,u))
		ribbon.surface_set_color(tint)
		ribbon.surface_add_vertex(at-wing)
		ribbon.surface_add_vertex(at+wing)
	ribbon.surface_end()
