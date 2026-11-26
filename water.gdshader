shader_type spatial;
render_mode specular_schlick_ggx;

void fragment() {
	float ripple = sin(UV.x*870.0+sin(UV.y*312.0)*2.0+TIME*0.7)
		+ sin(UV.y*1160.0-UV.x*480.0-TIME*0.85);
	ALBEDO = mix(vec3(0.08,0.29,0.37),vec3(0.29,0.55,0.57),smoothstep(-0.3,1.9,ripple));
	ROUGHNESS = 0.34;
	METALLIC = 0.17;
}
