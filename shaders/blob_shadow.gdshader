shader_type spatial;
// Soft round spot under enemies, see scripts/things/blob_shadows.gd. The instance colour carries
// only the strength. Same dark blue as the spots under the player and the coins.
render_mode unshaded, shadows_disabled, depth_draw_never;

varying float strength;

void vertex() {
	strength = COLOR.a;
}

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = vec3(0.07, 0.06, 0.16);
	ALPHA = (1.0 - smoothstep(0.35, 1.0, d)) * strength;
}
