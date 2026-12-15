extends Node3D
## Scene-only material overrides and terrain-aligned contact decals. No physics or rig edits.
const Land = preload("res://landscape.gd")
const Traveler = preload("res://traveler.gd")
const Beast = preload("res://beast.gd")

# Sole centres from the authored R6 toe lofts, in rig metres. Xuan Gui
# uses its own splayed-paw calibration instead of the narrow movement rig.
const TOE_REACH := [0.0,0.094,0.079,0.085,0.0,0.112]
const PAW_WIDTH := [0.0,0.41,0.61,0.48,0.87,0.69]
var shades: Array[StandardMaterial3D] = []
var decals: Array[Dictionary] = []
var actors: Dictionary = {}
var materials: Dictionary = {}
var decal_material: StandardMaterial3D
var plane: PlaneMesh
var visual_time := 0.0

func _ready() -> void:
	name = "LookDevContactShadows"
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var brown := Color("#2B2118")
	for y in range(64):
		for x in range(64):
			var r := (Vector2(x + 0.5, y + 0.5) / 32.0 - Vector2.ONE).length()
			brown.a = (1.0 - smoothstep(0.12, 0.98, r)) * 0.39
			image.set_pixel(x, y, brown)
	image.generate_mipmaps()
	decal_material = StandardMaterial3D.new()
	decal_material.albedo_texture = ImageTexture.create_from_image(image)
	decal_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	decal_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	decal_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	decal_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# A small material ramp is shared by every paw (also works on GL).
	for i in range(1,13):
		var shade := decal_material.duplicate() as StandardMaterial3D
		shade.albedo_color.a = i/12.0
		shades.append(shade)
	plane = PlaneMesh.new()
	plane.size = Vector2.ONE
	get_tree().node_added.connect(_node_added)
	_discover(get_parent())
	var journey = get_parent().get("journey")
	if journey != null:
		for lamp in journey.lanterns:
			var post := lamp.get_parent() as Node3D
			if post != null and absf(post.global_position.y - Land.grounded(post.global_position).y) <= 0.24:
				_add_blob(post, -1, Vector2(0.72, 0.65))

func _discover(node: Node) -> void:
	if node == self:
		return
	_register(node)
	for child in node.get_children():
		_discover(child)

func _node_added(node: Node) -> void:
	if node is Traveler or node is Beast or node is MeshInstance3D:
		_register.call_deferred(node)

func _register(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree() or node.get_parent() == self:
		return
	if node is Traveler or node is Beast:
		if actors.has(node.get_instance_id()):
			return
		actors[node.get_instance_id()] = weakref(node)
		if node is Traveler:
			_add_blob(node, 0, Vector2(0.52, 0.64))
			_add_blob(node, 1, Vector2(0.52, 0.64))
		else:
			var sizes := [Vector2(1.20, 1.65), Vector2(1.26, 1.98), Vector2(1.65, 2.31),
				Vector2(1.55, 2.2), Vector2(2.0, 2.2), Vector2(1.75, 2.37)]
			_add_blob(node, -1, sizes[clampi(node.kind, 0, sizes.size() - 1)])
			if node.herd != null or not node.production_pose.is_empty():
				for foot in range(4):
					_add_blob(node, foot, Vector2(1.0,1.25)*float(PAW_WIDTH[node.kind]))
		_apply_to_actor(node)
	elif node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			return
		var kind := mesh.mesh.resource_name.to_lower()
		if kind.is_empty():
			kind = String(mesh.name).to_lower()
		if ("mushroom" in kind or "fungus" in kind or "glowcap" in kind or "lamp_post" in kind or "lantern_post" in kind):
			_add_blob(mesh, -1, Vector2(0.55, 0.55))
		var parent := mesh.get_parent()
		while parent != null and parent != get_parent():
			if parent is Traveler or parent is Beast:
				_apply_mesh(mesh, parent)
				return
			parent = parent.get_parent()
		if kind in ["slate", "escarpment", "boulder", "timber", "log", "bench", "gate_pier", "gate_span"]:
			_matte_mesh(mesh, false)

func _apply_to_actor(actor: Node3D) -> void:
	for node in actor.find_children("*", "MeshInstance3D", true, false):
		_apply_mesh(node, actor)

func _apply_mesh(mesh: MeshInstance3D, actor: Node3D) -> void:
	if actor is Beast and (mesh.material_override == actor.hp_bar_bg_mat
		or mesh.material_override == actor.hp_bar_fill_mat
		or mesh.material_override == actor.hp_bar_tick_mat):
		return
	_matte_mesh(mesh, true)

func _matte_mesh(mesh: MeshInstance3D, rimmed: bool) -> void:
	if mesh.mesh == null:
		return
	if mesh.material_override != null:
		var after := _material(mesh.material_override, rimmed)
		if after != null:
			mesh.material_override = after
		return
	for i in range(mesh.mesh.get_surface_count()):
		var after := _material(mesh.get_active_material(i), rimmed)
		if after != null:
			mesh.set_surface_override_material(i, after)

func _material(original: Material, rimmed: bool) -> StandardMaterial3D:
	var source := original as StandardMaterial3D
	if source == null or source.emission_enabled or source.metallic > 0.24 or source.get_meta(&"lookdev_matte", false):
		return null
	if source.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return null
	var key := Vector2i(source.get_instance_id(), int(rimmed))
	if materials.has(key):
		return materials[key] as StandardMaterial3D
	var material := source.duplicate() as StandardMaterial3D
	material.set_meta(&"lookdev_matte", true)
	material.roughness = clampf(source.roughness, 0.88 if rimmed else 0.91, 0.95)
	if rimmed:
		material.rim_enabled = true
		material.rim = 0.45
		material.rim_tint = 0.65
	materials[key] = material
	return material

func _add_blob(source: Node3D, foot: int, size: Vector2) -> void:
	var flag := StringName("lookdev_contact_" + str(foot + 1))
	if source.has_meta(flag):
		return
	source.set_meta(flag, true)
	var blob := MeshInstance3D.new()
	blob.name = "ShadowBlob"
	blob.mesh = plane
	blob.material_override = decal_material
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(blob)
	var entry := {"source": weakref(source), "foot": foot, "blob": blob, "size": size}
	if foot >= 0 and source is Beast:
		_bind_sole(entry, source, foot)
	decals.append(entry)
	_place(entry, source)

# Cache the bind-space point once. Read the *animated* joint; procedural
# movement targets alone miss the wider turtle stance and the raised toes.
func _bind_sole(entry: Dictionary, actor: Beast, foot: int) -> void:
	var skin: Skeleton3D
	var bone: int
	var sole: Vector3
	if actor.herd != null:
		skin = actor.herd.skin
		bone = actor.herd.ids[Beast.Herd.LIMBS[foot]+"Hock"]
		var span := 0.39 if actor.kind == 5 else 0.37
		sole = Vector3(-span if foot < 2 else span,0.0,(-0.6 if foot%2 == 0 else 0.6)-float(TOE_REACH[actor.kind]))
	else:
		skin = actor.production_pose.skeleton
		bone = actor.production_pose.ids["Knee"+Beast.Production.LIMBS[foot]]
		sole = Beast.Production.PAWS[foot]
	entry.skin = skin
	entry.bone = bone
	entry.sole = skin.get_bone_global_rest(bone).affine_inverse()*skin.to_local(actor.rig.to_global(sole))

func _process(delta: float) -> void:
	visual_time += delta
	if visual_time < 1.0 / 30.0:
		return
	visual_time = fmod(visual_time, 1.0 / 30.0)
	for i in range(decals.size() - 1, -1, -1):
		var entry := decals[i]
		var source := entry.source.get_ref() as Node3D
		if source == null or not source.is_inside_tree():
			(entry.blob as MeshInstance3D).queue_free()
			decals.remove_at(i)
			continue
		if source is Traveler or source is Beast:
			_place(entry, source)
	for id in actors.keys():
		if actors[id].get_ref() == null:
			actors.erase(id)

func _place(entry: Dictionary, source: Node3D) -> void:
	var blob := entry.blob as MeshInstance3D
	var at := source.global_position
	var foot := int(entry.foot)
	if foot >= 0 and source is Traveler:
		if source.steps != null and source.steps.targets.size() > foot:
			var target: Vector3 = source.steps.targets[foot]
			at = target if target.distance_squared_to(source.global_position) < 2.0 else source.to_global(source.feet[foot])
		else:
			at = source.to_global(source.feet[foot])
	elif foot >= 0 and source is Beast:
		var camera := get_viewport().get_camera_3d()
		var distance := at.distance_squared_to(camera.global_position) if camera != null else 0.0
		if distance >= 900.0 or not source.is_visible_in_tree() or not is_instance_valid(entry.skin):
			blob.visible = false
			return
		var skin := entry.skin as Skeleton3D
		at = skin.to_global(skin.get_bone_global_pose(entry.bone)*entry.sole)
		var clearance := at.y-Land.elevation(at.x,at.z)
		var density := (1.0-smoothstep(0.035,0.42,clearance))*(1.0-smoothstep(0.08,0.60,source.flight))
		var level := roundi(12.0*density*(1.0-smoothstep(576.0,900.0,distance)))
		if level <= 0:
			blob.visible = false
			return
		if blob.material_override != shades[level-1]:
			blob.material_override = shades[level-1]
	var grounded := Land.grounded(at)
	var gap := absf(at.y - grounded.y)
	blob.visible = source.is_visible_in_tree() and gap < (0.43 if foot >= 0 else 0.70)
	if not blob.visible:
		return
	var epsilon := 0.24
	var dx := Land.ground(at.x + epsilon, at.z) - Land.ground(at.x - epsilon, at.z)
	var dz := Land.ground(at.x, at.z + epsilon) - Land.ground(at.x, at.z - epsilon)
	var normal := dz.cross(dx).normalized()
	var right := source.global_basis.x.slide(normal).normalized()
	if right.length_squared() < 0.01:
		right = dx.normalized()
	var depth := right.cross(normal).normalized()
	var size: Vector2 = entry.size
	var footprint := 1.0 - clampf(gap, 0.0, 0.7) * 0.3
	blob.global_transform = Transform3D(Basis(right * size.x * footprint, normal, depth * size.y * footprint), grounded + normal * 0.02)
