shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// A cut-jade imprint in a broken gilt seal. A translucent dark wash keeps
// the mark legible against both pale water and a shaded canopy on GLES3.
uniform vec3 ink : source_color = vec3(0.015,0.15,0.18);
uniform vec3 jade : source_color = vec3(0.27,0.98,0.89);
uniform vec3 gilt : source_color = vec3(1.0,0.81,0.38);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float aa = clamp(fwidth(r)*0.62,0.007,0.18);
	p.x = abs(p.x);
	float pad = length((p - vec2(0.0,0.17)) * vec2(0.78,1.0)) - 0.31;
	pad = min(pad, length(p - vec2(0.22,0.30))-0.21);
	vec2 toe = p - vec2(0.17,-0.43);
	vec2 side = p - vec2(0.49,-0.26);
	float print_sdf = min(pad, min(length(vec2(toe.x+toe.y*0.18,toe.y*0.74))-0.135,
		length(vec2(side.x+side.y*0.42,side.y*0.81))-0.122));
	float mark = 1.0 - smoothstep(-aa,aa,print_sdf);
	float rim = 1.0 - smoothstep(0.023-aa,0.023+aa,abs(r-0.892));
	float crest = abs(max(p.x,abs(p.y))-0.856) + min(p.x,abs(p.y))*1.35;
	float gold = max(rim*smoothstep(0.08,0.16,min(p.x,abs(p.y))),
		1.0 - smoothstep(0.12-aa,0.12+aa,crest));
	float wash = 0.62*(1.0-smoothstep(0.83,0.99,r));
	float halo = 0.28*exp(-12.0*abs(print_sdf));
	ALBEDO = mix(mix(ink,jade,mark+halo*0.65),gilt,gold);
	ALPHA = max(wash+halo, max(0.89*mark,0.95*gold));
}
