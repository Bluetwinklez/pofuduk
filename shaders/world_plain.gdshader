shader_type spatial;
render_mode specular_disabled;
// The cheapest version of world_grass.gdshader, for the lowest picture quality: vertex colours only.
// Exposes the same setting as the detailed shader; this quality has no detail texture to scale.
uniform float detail_strength : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
