shader_type spatial;
render_mode unshaded, fog_disabled;

#include "res://shaders/world_cut.gdshaderinc"

uniform float lantern_travel = 0.9;
uniform float star_twinkle = 0.45;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
	// Every vertex of a piece shares its kind and phase. The rest stay at alpha 1.
	if (COLOR.a > 0.29 && COLOR.a < 0.70) {
		float phase = (COLOR.a - 0.30) * TAU / 0.39;
		VERTEX.y += lantern_travel * sin(TIME * 1.15 + phase);
	} else if (COLOR.a < 0.29 && star_twinkle > 0.0) {
		float phase = (COLOR.a - 0.02) * TAU / 0.26;
		float pulse = 0.5 + 0.5 * sin(TIME * 1.8 + phase);
		COLOR.rgb *= 1.0 - star_twinkle * pulse;
	}
}

void fragment() {
	world_cut(FRAGCOORD.xy, SCREEN_UV, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, VERTEX, NORMAL, INV_VIEW_MATRIX);
	ALBEDO = COLOR.rgb;
}
