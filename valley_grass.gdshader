shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

void vertex() {
	float height = UV.y * UV.y;
	float sway = sin(TIME * 1.55 + VERTEX.x * 0.34 + VERTEX.z * 0.26);
	VERTEX.x += height * sway * 0.044;
	VERTEX.z += height * sin(TIME * 1.12 + VERTEX.z * 0.41) * 0.024;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}
