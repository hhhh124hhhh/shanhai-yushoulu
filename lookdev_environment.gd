extends RefCounted
## LookDev preset only. Weather/time still come from WorldLife.
const TOP := Color("#5B8FA8")
const HORIZON := Color("#F5D6A7")
const GROUND := Color("#3D3226")
const VALLEY_FOG := Color(0.84,0.77,0.66)
const LATE_FOG := Color("#DAB88F")
const DEPTH_DENSITY := 0.78
const DUSK_DENSITY := 0.84

# 4.7.2 GLES3 doesn't sample the radiance map in geometry fog. Bring the
# horizon towards the fog on that path; never recolor the playable assets.
static func horizon_for(fog: Color, sky: Color) -> Color:
	return sky.lerp(fog,0.34) if RenderingServer.get_current_rendering_method() == "gl_compatibility" else sky

static func evening_fog(base: Color, dusk: float, night: float) -> Color:
	return base.lerp(LATE_FOG,dusk).lerp(Color("#344a70"),night*0.84)

static func configure(env: Environment, sun: DirectionalLight3D) -> void:
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = TOP
	sky.sky_horizon_color = horizon_for(VALLEY_FOG,HORIZON)
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = GROUND
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_BG
	env.ambient_light_sky_contribution = 0.65
	env.ambient_light_color = Color("#A7C7D4")
	env.ambient_light_energy = 0.56
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 42.0
	env.fog_depth_end = 195.0
	env.fog_depth_curve = 1.35
	env.fog_light_color = VALLEY_FOG
	env.fog_density = DEPTH_DENSITY
	env.fog_sun_scatter = 0.38
	env.fog_sky_affect = 0.78
	env.fog_aerial_perspective = 0.45
	env.fog_height = 2.5
	env.fog_height_density = 0.032
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.06
	env.glow_hdr_threshold = 0.95
	env.glow_bloom = 0.08
	env.glow_intensity = 0.16
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_enabled = true
	var renderer := str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "gl_compatibility"))
	if RenderingServer.has_method("get_current_rendering_method"):
		renderer = str(RenderingServer.call("get_current_rendering_method"))
	env.ssao_enabled = renderer == "forward_plus"
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.5
	sun.rotation_degrees = Vector3(-32.0, -101.0, 0.0)
	sun.light_color = Color(1.0, 0.88, 0.68)
	sun.light_energy = 1.35
	# Desktop renderers both support shadows. Preserve the Web project's cheaper default.
	sun.shadow_enabled = not OS.has_feature("web")
	sun.shadow_bias = 0.045
	sun.shadow_normal_bias = 0.9
	sun.directional_shadow_max_distance = 85.0

static func recolor_sky(sky: ProceduralSkyMaterial, dark: float, dusk: float, wet: int) -> void:
	var haze := 0.0 if wet == 0 else (0.32 if wet == 1 else 0.58)
	sky.sky_top_color = TOP.lerp(Color("#879AA7"), haze).lerp(Color("#12283C"), dark)
	var warm_sky := HORIZON.lerp(Color("#D3A17B"), dusk * 0.55).lerp(Color("#ADC0C3"), haze).lerp(Color("#314862"), dark)
	sky.sky_horizon_color = horizon_for(evening_fog(VALLEY_FOG,dusk,dark),warm_sky)
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = GROUND.lerp(Color("#202B38"), dark)

static func fog_strength(base: float, dusk: float, wet: int) -> float:
	return clampf(lerpf(base, DUSK_DENSITY, dusk) * (1.0 if wet == 0 else (1.24 if wet == 1 else 1.17)), 0.0, 0.94)
