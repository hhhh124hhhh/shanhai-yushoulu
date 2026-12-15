shader_type spatial;

varying vec2 ground_point;
uniform sampler2D micro_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool journey = false;
uniform vec3 sunward = vec3(-0.832,0.53,-0.162);
uniform bool rain = false;
uniform int season_index = 0;
uniform vec4 traveler_contact;
uniform vec4 companion_contact;

float trail_segment(vec2 p, vec2 a, vec2 b, float width) {
	vec2 segment = b - a;
	float along = clamp(dot(p - a, segment) / dot(segment, segment), 0.0, 1.0);
	float d = length(p - a - segment * along);
	return 1.0 - smoothstep(width * 0.54, width, d);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float texture_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	ground_point = VERTEX.xz;
}

float contact_at(vec2 point, vec4 anchor) {
	float distance_to_anchor = length(point - anchor.xy);
	return (1.0 - smoothstep(0.0, max(anchor.z,0.01), distance_to_anchor)) * anchor.w;
}

void fragment() {
	float dust = texture_noise(ground_point * 3.0);
	float grain = texture_noise(ground_point * 32.0);
	float mottling = texture_noise(ground_point * 0.68);
	float detail_weight = 1.0 - smoothstep(0.25, 0.90, length(fwidth(ground_point * 32.0)));
	ROUGHNESS = 0.98;
	SPECULAR = 0.25;
	ALBEDO = COLOR.rgb * (0.80 + 0.23 * mottling + 0.14 * dust + 0.11 * grain * detail_weight);
	float trail_mask = 0.0;
	if (journey && ground_point.y > -82.0) {
		vec2 p = ground_point;
		p += vec2(mottling - 0.5, dust - 0.5) * 0.65;
		float red_path = trail_segment(p, vec2(0.0, 18.0), vec2(-3.0, 4.0), 3.7);
		red_path = max(red_path, trail_segment(p, vec2(-3.0, 4.0), vec2(-6.0, -18.0), 3.6));
		red_path = max(red_path, trail_segment(p, vec2(-6.0, -18.0), vec2(-20.0, -27.0), 3.5));
		red_path = max(red_path, trail_segment(p, vec2(-20.0, -27.0), vec2(-19.8, -35.5), 1.12));
		red_path = max(red_path, trail_segment(p, vec2(-19.8, -35.5), vec2(-8.0, -42.0), 2.7));
		float old_path = trail_segment(p, vec2(-6.0, -18.0), vec2(-2.0, -34.0), 3.65);
		old_path = max(old_path, trail_segment(p, vec2(-2.0, -34.0), vec2(13.0, -45.0), 3.8));
		old_path = max(old_path, trail_segment(p, vec2(-8.0, -42.0), vec2(13.0, -45.0), 3.4));
		old_path = max(old_path, trail_segment(p, vec2(13.0, -45.0), vec2(29.0, -54.0), 4.3));
		old_path = max(old_path, trail_segment(p, vec2(29.0, -54.0), vec2(10.0, -68.0), 3.5));
		old_path = max(old_path, trail_segment(p, vec2(10.0, -68.0), vec2(6.0, -81.0), 2.9));
		float wind = trail_segment(p, vec2(29.0, -54.0), vec2(28.0, -76.0), 3.0);
		wind = max(wind, trail_segment(p, vec2(28.0, -76.0), vec2(6.0, -81.0), 3.0));
		float flecks = 0.62 + 0.30 * mottling + 0.18 * dust + 0.1 * grain * detail_weight;
		float boundary = smoothstep(-82.0, -78.0, p.y);
		vec3 colors = mix(ALBEDO, vec3(0.39, 0.235, 0.142) * flecks, red_path * boundary * 0.88);
		colors = mix(colors, vec3(0.335, 0.323, 0.279) * flecks, old_path * boundary * 0.85);
		// Warm gravel on the fox trail, cool slate on the bell path.
		float grit = smoothstep(0.60, 0.82, grain) * detail_weight * boundary;
		colors += grit * (vec3(0.07,0.045,0.023)*red_path + vec3(0.06,0.085,0.09)*old_path);
		// Broad worn tracks follow the trail edges without a tiled texture.
		float tread = smoothstep(0.55,0.94,red_path) * (1.0-smoothstep(0.94,1.0,red_path));
		colors *= 1.0 - 0.18*tread*boundary;
		float path_coverage = max(max(red_path, old_path), wind);
		trail_mask = path_coverage * boundary;
		float bank = 1.0 - smoothstep(0.60, 1.28, length((p - vec2(10.0, -33.0)) / vec2(12.0, 9.0)));
		float drift = smoothstep(0.24, 0.80, texture_noise(p * 0.19) * 0.8 + 0.2 * mottling);
		vec3 loam = mix(vec3(0.115, 0.242, 0.201), vec3(0.318, 0.382, 0.218), drift) * flecks;
		loam = mix(loam, vec3(0.24, 0.40, 0.34) * (0.7 + dust * 0.35), bank * 0.65);
		float exposure = smoothstep(0.12, 0.54, 1.0 - abs(dot(normalize(NORMAL), normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz))));
		ROUGHNESS = mix(ROUGHNESS, 0.75, max(exposure, old_path * 0.58));
		float grain_band = smoothstep(0.44, 0.75, sin(p.x * 0.92 + p.y * 0.32 + mottling * 2.1) * 0.5 + 0.5);
		loam = mix(loam, mix(vec3(0.28, 0.33, 0.36), vec3(0.43, 0.41, 0.38), grain_band) * flecks, exposure * 0.78);
		colors = mix(colors, loam, (1.0 - path_coverage) * boundary * 0.84);
		ALBEDO = mix(colors, vec3(0.31, 0.385, 0.34) * flecks, wind * boundary * 0.83);
	}
	if (journey) {
		// Work in world space before disturbing the normal with grit. Subtract
		// the flat-ground contribution so western/eastern banks separate at dusk.
		vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.0)).xyz);
		float facing = dot(world_normal,sunward) - sunward.y;
		float patchwork = texture_noise(ground_point * 0.052 + vec2(19.2,7.8));
		float warmth = smoothstep(-0.26,0.28,facing + (patchwork-0.5)*0.48);
		vec3 field_tint = mix(vec3(0.76,0.89,0.84),vec3(1.23,1.08,0.80),warmth);
		ALBEDO *= mix(field_tint,vec3(0.96 + patchwork*0.08),trail_mask);
		float breakup = smoothstep(0.28,0.78,mottling*0.68+dust*0.32);
		ALBEDO *= mix(vec3(0.82,0.88,0.91),vec3(1.06,1.03,0.96),breakup);
	}
	if (season_index == 1) {
		ALBEDO *= vec3(0.94,1.06,0.91);
	} else if (season_index == 2) {
		ALBEDO *= vec3(1.17,0.99,0.80);
	} else if (season_index == 3) {
		float level = dot(normalize(NORMAL),normalize((VIEW_MATRIX * vec4(0.0,1.0,0.0,0.0)).xyz));
		float frost = smoothstep(0.3,0.76,mottling) * smoothstep(0.45,0.96,level);
		ALBEDO = mix(ALBEDO*vec3(0.86,0.94,1.07),vec3(0.48,0.56,0.58),frost*0.64);
	}
	ALBEDO *= 1.0 - max(contact_at(ground_point, traveler_contact), contact_at(ground_point, companion_contact));
	// Terrain uses world-planar UVs, so construct the planar tangent frame explicitly.
	vec3 n = normalize(NORMAL);
	vec3 x_axis = (VIEW_MATRIX * vec4(1.0,0.0,0.0,0.0)).xyz;
	vec3 z_axis = (VIEW_MATRIX * vec4(0.0,0.0,1.0,0.0)).xyz;
	vec3 t = normalize(x_axis - n * dot(n,x_axis) + vec3(0.00001));
	vec3 b = normalize(z_axis - n * dot(n,z_axis) - t * dot(t,z_axis) + vec3(0.00001));
	vec2 micro_uv = ground_point * (24.0 / 7.0);
	float micro_fade = 1.0 - smoothstep(0.12, 0.40, length(fwidth(micro_uv)));
	vec2 micro = texture(micro_normal,micro_uv).xy * 2.0 - 1.0;
	NORMAL = normalize(n + (t * micro.x - b * micro.y) * (0.39 * micro_fade));
	if (rain) {
		float wetness = 0.25 + 0.62 * mottling;
		ALBEDO *= 1.0 - wetness * 0.19;
		ROUGHNESS = mix(ROUGHNESS, 0.52, wetness);
	}
}
