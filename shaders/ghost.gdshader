shader_type spatial;
// The see-through copy of the player's best run, see scripts/things/ghost.gd. Writes neither depth
// nor stencil, so the silhouette of the player and everything else are drawn as if it was not there.
render_mode unshaded, shadows_disabled, depth_draw_never, cull_back;

uniform vec4 inside : source_color = vec4(0.86, 0.96, 1.0, 0.5);
uniform vec4 edge : source_color = vec4(0.16, 0.42, 0.95, 0.95);
uniform float strength = 0.0;

void fragment() {
	float rim = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	vec4 color = mix(inside, edge, rim * rim);
	ALBEDO = color.rgb;
	ALPHA = color.a * strength;
}
