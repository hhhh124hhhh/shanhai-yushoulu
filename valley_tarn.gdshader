shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

varying vec2 place;
uniform bool rain = false;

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
	float shore = smoothstep(0.56, 0.96, rim + a * 0.038);
	// Tilt the normal in view space so reflections move with the waves.
	vec3 slope = vec3(cos(place.x*2.4-place.y*1.3+TIME*0.64),0.0,cos(place.y*3.7+sin(place.x*1.8)-TIME*0.83));
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*slope*mix(0.054,0.016,shore));
	float sky = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 color = mix(vec3(0.038, 0.135, 0.144), vec3(0.145, 0.32, 0.251), shore);
	color = mix(color, vec3(0.31, 0.46, 0.48), (sky * 0.32 + glint * 0.16) * (1.0 - shore * 0.4));
	float crest = smoothstep(0.86,0.99,sin(rim*68.0+a*0.56-TIME*1.05));
	color += vec3(0.105,0.155,0.125)*crest*shore*smoothstep(0.30,0.84,ripple);
	float rain_ripples = 0.0;
	if (rain) {
		vec2 drop = place * 2.8;
		float phase = fract(dot(floor(drop), vec2(0.381, 0.217)));
		float age = fract(TIME * 1.7 + phase);
		float ring = abs(length(fract(drop) - 0.5) - age * 0.43);
		rain_ripples = (1.0 - smoothstep(0.02, 0.06, ring)) * age * (1.0 - age);
	}
	ALBEDO = color + vec3(0.15, 0.20, 0.18) * rain_ripples;
	ROUGHNESS = mix(0.27, 0.50, shore) + rain_ripples * 0.3;
	SPECULAR = 0.48;
}
