shader_type spatial;
render_mode specular_schlick_ggx;

uniform bool valley_finish = false;

void fragment() {
	float ripple = sin(UV.x*870.0+sin(UV.y*312.0)*2.0+TIME*0.7)
		+ sin(UV.y*1160.0-UV.x*480.0-TIME*0.85);
	ALBEDO = mix(vec3(0.08,0.29,0.37),vec3(0.29,0.55,0.57),smoothstep(-0.3,1.9,ripple));
	if (valley_finish) {
		vec2 p = UV * 490.0;
		float flow = sin(p.y*0.81 + sin(p.x*0.16)*1.9 + TIME*0.42);
		float sheen = pow(max(0.0,flow),4.0)*0.38;
		ALBEDO = mix(vec3(0.055,0.16,0.16),vec3(0.14,0.26,0.24),0.3+sheen);
	}
	ROUGHNESS = 0.34;
	METALLIC = 0.17;
}
