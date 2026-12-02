shader_type sky;

uniform float night_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dusk_amount : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.0;

void sky() {
	vec3 dir = EYEDIR;
	float above = max(dir.y, 0.0);
	float warmth = pow(max(dot(normalize(vec3(-0.54,0.11,-0.84)), dir),0.0), 5.0);
	float horizon = exp(-abs(dir.y)*7.8);
	vec3 blue = mix(vec3(0.255,0.365,0.404),vec3(0.075,0.142,0.201),smoothstep(0.01,0.69,above));
	vec3 ochre = mix(vec3(0.39,0.45,0.45),vec3(0.88,0.64,0.43),warmth);
	float stretch = dir.x*19.0+dir.z*10.0+dir.y*59.0;
	float ribbon = (sin(stretch + sin(dir.x*27.0-dir.z*13.0)*0.44)
		+ 0.42*sin(stretch*0.53-dir.x*10.0) + 1.42) / 2.84;
	float cloud = smoothstep(0.63,0.97,ribbon)*smoothstep(0.03,0.12,above)*(1.0-smoothstep(0.15,0.33,above));
	vec3 sky_tint = mix(blue,ochre,horizon*0.72);
	sky_tint += vec3(0.085,0.049,0.02)*cloud*(0.35+0.65*warmth);
	sky_tint = mix(sky_tint,vec3(0.69,0.45,0.29),dusk_amount*horizon*(0.29+0.40*warmth));
	vec3 day = mix(vec3(0.18,0.31,0.33),sky_tint,smoothstep(-0.25,0.035,dir.y));
	day = mix(day, vec3(0.22,0.29,0.32)*(1.0+cloud*0.17), cloud_cover);
	vec3 night = mix(vec3(0.019,0.035,0.082), vec3(0.065,0.104,0.166), horizon);
	vec3 stars = floor(dir * 760.0);
	float star = step(0.998, fract(sin(dot(stars,vec3(12.98,78.23,41.72)))*42517.65));
	night += vec3(0.43,0.51,0.67)*star*smoothstep(0.03,0.3,above)*(1.0-cloud_cover);
	float moon = smoothstep(0.9993,0.9998,dot(dir,normalize(vec3(0.57,0.30,-0.76))));
	night += vec3(0.66,0.74,0.78)*moon*(1.0-cloud_cover);
	COLOR = mix(day,night,night_amount);
}
