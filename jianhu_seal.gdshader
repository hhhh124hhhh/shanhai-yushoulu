shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// A single water decal: thin gilt trigram strokes on a rotating jade seal.
// Local coordinates are metres. The wave is driven by game time, not wall time.
uniform float clock_s = 0.0;
uniform float wave = 2.0;
uniform vec3 ink : source_color = vec3(0.02,0.16,0.20);
uniform vec3 jade : source_color = vec3(0.28,0.98,0.90);
uniform vec3 gold : source_color = vec3(1.0,0.80,0.39);
varying vec2 place;

void vertex() {
	place = VERTEX.xz;
}

float stroke(float distance_to_line, float width, float aa) {
	return 1.0 - smoothstep(width-aa, width+aa, abs(distance_to_line));
}

void fragment() {
	float r = length(place);
	float aa = clamp(fwidth(r)*0.70, 0.005, 0.14);
	float theta = atan(place.y,place.x + 0.00001);
	float angle = theta + clock_s*0.19;
	float sector = mod(angle + PI/8.0, PI/4.0) - PI/8.0;
	float tangent = abs(sin(sector)*r);
	float radial = cos(sector)*r;
	float beats = 0.78 + 0.22*sin(clock_s*2.5);
	float border = stroke(r-3.73,0.044,aa) + 0.55*stroke(r-3.58,0.013,aa);
	float inner = stroke(r-2.42,0.035,aa) * smoothstep(-0.82,-0.52,cos(8.0*angle));
	float filigree = stroke(abs(radial-2.06)+tangent*0.65-0.45,0.034,aa);
	float beams = stroke(radial-3.25,0.045,aa);
	beams += stroke(radial-3.05,0.045,aa)*smoothstep(0.06,0.14,tangent);
	beams += stroke(radial-2.85,0.045,aa)*smoothstep(0.0,0.14,tangent+sin(angle*4.0)*0.22);
	beams *= 1.0-smoothstep(0.53,0.57,tangent);
	float gilding = beams + stroke(r-3.9,0.026,aa)*smoothstep(0.1,0.3,cos(angle*8.0));
	float moving = fract(clock_s*0.37);
	float shimmer = stroke(r-3.56*moving,0.065,aa)*sin(moving*PI)*0.44;
	float flash = 1.0-smoothstep(0.60,1.0,wave);
	float crest = r - (0.30+wave*6.45);
	float wash = (stroke(crest,0.13,aa) + 0.66*stroke(crest+0.56,0.044,aa)
		+ 0.55*exp(-3.4*abs(crest))) * flash;
	float light = (border+inner+filigree+0.17*exp(-3.4*abs(r-3.73)))*beats + wash + shimmer;
	float gilded = clamp(gilding+flash*stroke(crest+1.03,0.042,aa),0.0,1.0);
	float intensity = clamp(light+gilded,0.0,1.0);
	// Maintain contrast against grazing sky reflections, even without bloom.
	float well = 0.58*(1.0-smoothstep(3.84,5.28,r));
	float opacity = max(well,intensity);
	ALBEDO = mix(ink, mix(jade,gold,gilded)*(1.06+wash*0.65), intensity/max(0.001,opacity));
	ALPHA = opacity;
}
