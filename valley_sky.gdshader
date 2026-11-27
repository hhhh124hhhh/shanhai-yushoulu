shader_type sky;

void sky() {
	vec3 dir = EYEDIR;
	float above = max(dir.y, 0.0);
	float warmth = pow(max(dot(normalize(vec3(-0.54,0.11,-0.84)), dir),0.0), 5.0);
	float horizon = exp(-abs(dir.y)*7.8);
	vec3 blue = mix(vec3(0.255,0.365,0.404),vec3(0.075,0.142,0.201),smoothstep(0.01,0.69,above));
	vec3 ochre = mix(vec3(0.39,0.45,0.45),vec3(0.88,0.64,0.43),warmth);
	float ribbon = sin(dir.x*23.0+dir.z*8.0+sin(dir.x*42.0)*0.27+dir.y*61.0)*0.5+0.5;
	float cloud = smoothstep(0.63,0.97,ribbon)*smoothstep(0.03,0.12,above)*(1.0-smoothstep(0.15,0.33,above));
	vec3 sky_tint = mix(blue,ochre,horizon*0.72);
	sky_tint += vec3(0.085,0.049,0.02)*cloud*(0.35+0.65*warmth);
	COLOR = mix(vec3(0.18,0.31,0.33),sky_tint,smoothstep(-0.25,0.035,dir.y));
}
