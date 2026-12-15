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
	if (use_gltf) {
		ALBEDO = COLOR.rgb * tint.rgb;
		ROUGHNESS = matte;
		METALLIC = metal;
		SPECULAR = 0.25;
		EMISSION = glow.rgb * energy;
	}
	// Outside combat, open only a window around the rider's sightline.
	vec3 focus = (VIEW_MATRIX * vec4(rider_focus.xyz,1.0)).xyz;
	vec2 offset = VERTEX.xy * max(0.1,-focus.z) / max(0.1,-VERTEX.z) - focus.xy;
	float window = 1.0 - smoothstep(0.44,1.03,length(offset*vec2(1.0,0.70)));
	float local_cut = mix(1.0,window,rider_focus.w*smoothstep(0.8,2.5,-VERTEX.z));
	float coverage = 1.0 - local_cut * camera_cut_strength * 0.78 * (1.0 - smoothstep(camera_cut_depth - 0.72, camera_cut_depth + 0.08, -VERTEX.z));
	/* Keep the coat in the opaque pass while fading near-camera fur. */
	float threshold = fract(52.982 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711,0.005837))));
	if (threshold > coverage) { discard; }
#endif
}
