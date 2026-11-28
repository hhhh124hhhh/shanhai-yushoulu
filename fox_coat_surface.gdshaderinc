varying vec3 coat_position;

void vertex() {
	coat_position = VERTEX;
}

void fragment() {
	float fiber = coat_position.x * 77.0 + coat_position.y * 59.0 + sin(coat_position.z * 10.0) * 3.0;
	float grain = sin(fiber) * (1.0 - smoothstep(0.30, 1.6, fwidth(fiber)));
	float dappling = sin(coat_position.z * 12.0 + coat_position.y * 8.0) * sin(coat_position.x * 13.0);
	float ember = COLOR.a * COLOR.a;
	ALBEDO = COLOR.rgb * (0.98 + 0.028 * grain + 0.052 * dappling);
	ROUGHNESS = 0.88 - ember * 0.34;
	SPECULAR = 0.29 + ember * 0.21;
	EMISSION = vec3(1.0, 0.27, 0.06) * ember * (0.32 + 0.07 * sin(TIME * 4.0 + coat_position.x * 3.0));
#ifdef CAMERA_CUT
	ALPHA = 1.0 - camera_cut_strength * 0.96 * (1.0 - smoothstep(camera_cut_depth - 0.34, camera_cut_depth + 0.29, -VERTEX.z));
	ALPHA_HASH_SCALE = 1.0;
#endif
}
