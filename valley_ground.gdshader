shader_type spatial;

varying vec2 ground_point;
uniform bool journey = false;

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

void fragment() {
	float dust = texture_noise(ground_point * 5.0);
	float grain = texture_noise(ground_point * 32.0);
	float mottling = texture_noise(ground_point * 0.68);
	float detail_weight = 1.0 - smoothstep(0.25, 0.90, length(fwidth(ground_point * 32.0)));
	ALBEDO = COLOR.rgb * (0.80 + 0.23 * mottling + 0.14 * dust + 0.11 * grain * detail_weight);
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
		vec3 colors = mix(ALBEDO, vec3(0.45, 0.27, 0.18) * flecks, red_path * boundary * 0.88);
		colors = mix(colors, vec3(0.40, 0.38, 0.32) * flecks, old_path * boundary * 0.85);
		ALBEDO = mix(colors, vec3(0.36, 0.43, 0.37) * flecks, wind * boundary * 0.83);
	}
	ROUGHNESS = 0.98;
}
