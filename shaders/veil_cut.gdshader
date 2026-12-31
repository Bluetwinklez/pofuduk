shader_type spatial;
// The gate's curtain of light, with the same opening as the walls.
render_mode unshaded, cull_disabled;

#include "res://shaders/world_cut.gdshaderinc"

uniform vec4 tint : source_color;
uniform sampler2D rays : source_color, hint_default_white, filter_linear, repeat_enable;

void fragment() {
	world_cut(FRAGCOORD.xy, SCREEN_UV, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, VERTEX, NORMAL, INV_VIEW_MATRIX, IN_SHADOW_PASS);
	vec4 paint = tint * texture(rays, UV);
	ALBEDO = paint.rgb;
	ALPHA = paint.a;
}
