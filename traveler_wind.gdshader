shader_type spatial;
render_mode cull_disabled;
uniform vec4 cloth_tint : source_color = vec4(.44,.12,.065,1.0);
uniform int wind_axis = 0;
void vertex() {
	float weight = (wind_axis == 0) ? 1.0-smoothstep(0.02,0.22,VERTEX.y) :
		(wind_axis == 1) ? smoothstep(0.02,0.48,VERTEX.z) : 1.0-smoothstep(0.69,1.01,VERTEX.y);
	float breeze = sin(TIME * 2.15 + VERTEX.y * 5.8 + VERTEX.z * 6.2);
	VERTEX.x += breeze * weight * 0.021;
	VERTEX.z += cos(TIME * 2.7 + VERTEX.y * 4.0) * weight * 0.016;
}
void fragment() {
	ALBEDO = cloth_tint.rgb * COLOR.rgb;
	ROUGHNESS = .92;
	SPECULAR = .19;
}
