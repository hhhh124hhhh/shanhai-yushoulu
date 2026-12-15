shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 stone_color : source_color = vec4(1.0);
varying vec3 world_p;
varying vec3 world_n;
void vertex(){
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
vec3 projection(vec3 p, vec3 n, float t){
	vec3 w = pow(abs(n),vec3(5.0));
	w /= max(0.0001,w.x+w.y+w.z);
	return texture(grain,p.zy*t).rgb*w.x+texture(grain,p.xz*t).rgb*w.y+texture(grain,p.xy*t).rgb*w.z;
}
void fragment(){
	vec3 normal = normalize(world_n);
	if (!FRONT_FACING) { normal = -normal; }
	vec3 clasts = projection(world_p,normal,0.50);
	vec3 patches = projection(world_p+vec3(3.7,-1.8,11.5),normal,0.145);
	float moss = smoothstep(0.53,0.69,patches.g*0.72+clasts.b*0.28)
		* smoothstep(0.49,0.68,normal.y);
	vec3 inherited = COLOR.rgb*stone_color.rgb;
	vec3 stone = mix(inherited,vec3(0.32,0.25,0.19),0.59) * (clasts.r * 1.02);
	vec3 moss_color = mix(vec3(0.17,0.24,0.115),vec3(0.33,0.39,0.19),clasts.b);
	ALBEDO = mix(stone,moss_color,moss*0.90);
	ROUGHNESS = mix(0.88,0.96,moss);
	SPECULAR = 0.19;
}
