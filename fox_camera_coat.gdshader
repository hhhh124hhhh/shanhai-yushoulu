shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 rider_focus = vec4(0.0);
uniform float camera_cut_depth = 0.0;
uniform float camera_cut_strength : hint_range(0.0, 1.0) = 0.0;
#define CAMERA_CUT
#include "res://fox_coat_surface.gdshaderinc"
