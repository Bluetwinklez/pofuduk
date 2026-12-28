shader_type spatial;
render_mode specular_disabled;
// The cheapest version of world_grass.gdshader, for the lowest picture quality: vertex colours only.
// Exposes the same setting as the detailed shader; this quality has no detail texture to scale.
uniform float detail_strength : hint_range(0.0, 1.0) = 1.0;

uniform vec3 top_tint : source_color = vec3(1.0);
uniform vec3 side_tint : source_color = vec3(1.0);
uniform float top_strength = 0.0;
uniform float side_strength = 0.0;
uniform vec3 under_tint : source_color = vec3(1.0);
varying float facing_y;

void vertex() {
	facing_y = NORMAL.y;
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	float up = smoothstep(0.55, 0.8, facing_y);
	vec3 color = COLOR.rgb;
	if (top_strength + side_strength > 0.0) {
		color *= mix(under_tint, vec3(1.0), clamp(facing_y * 0.5 + 0.6, 0.0, 1.0));
	}
	color *= mix(vec3(1.0), top_tint, up * top_strength);
	color *= mix(vec3(1.0), side_tint, (1.0 - up) * side_strength);
	ALBEDO = color;
}
