shader_type spatial;
// The exported Col channel already contains the artist's linear tint and ray AO.
// Only the leaf surface uses this shader. The woody roots and trunk are rigid.
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float weight = smoothstep(1.65, 5.3, VERTEX.y);
	float wave = sin(TIME * 1.37 + dot(at.xz, vec2(0.42, 0.27)));
	float breeze = sin(TIME * 2.31 + at.z * 1.69 + at.y * 1.17);
	VERTEX += vec3(0.049 * wave + 0.012 * breeze, 0.016 * breeze, 0.021 * wave) * weight;
}
void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? pow(max(COLOR.rgb, vec3(0.0)), vec3(1.0/2.2)) : COLOR.rgb;
	ROUGHNESS = 0.93;
	SPECULAR = 0.13;
}
