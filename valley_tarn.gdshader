shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

varying vec2 place;

void vertex() {
	place = VERTEX.xz;
}

void fragment() {
	float rim = length(place / vec2(10.6, 8.05));
	if (rim > 1.0) {
		discard;
	}
	float a = sin(place.x * 2.4 - place.y * 1.3 + TIME * 0.64);
	float b = sin(place.y * 3.7 + sin(place.x * 1.8) - TIME * 0.83);
	float ripple = 0.5 + 0.25 * (a + b);
	float glint = pow(ripple, 5.0);
	vec3 deep = mix(vec3(0.038, 0.135, 0.144), vec3(0.105, 0.255, 0.218), smoothstep(0.40, 0.95, rim));
	ALBEDO = mix(deep, vec3(0.38, 0.49, 0.41), glint * 0.36);
	ROUGHNESS = 0.32;
	METALLIC = 0.10;
	SPECULAR = 0.55;
}
