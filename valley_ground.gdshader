shader_type spatial;

varying vec2 ground_point;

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
	ROUGHNESS = 0.98;
}
