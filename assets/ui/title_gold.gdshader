shader_type canvas_item;
render_mode unshaded;

uniform vec4 sunlit : source_color = vec4(0.964706, 0.874510, 0.623529, 1.0);
uniform vec4 shaded : source_color = vec4(0.788235, 0.596078, 0.274510, 1.0);
uniform float line_height = 76.0;

varying float row;

void vertex() {
	row = VERTEX.y / line_height;
}

void fragment() {
	// Only tint white glyphs. The dark outline and shadow keep their own inks.
	if (COLOR.r > 0.5) {
		COLOR.rgb *= mix(sunlit.rgb, shaded.rgb, smoothstep(0.14, 0.88, row));
	}
}
