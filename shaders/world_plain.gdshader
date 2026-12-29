shader_type spatial;
render_mode specular_disabled;
// The cheapest version of world_grass.gdshader, for the lowest picture quality: vertex colours only.
// Exposes the same setting as the detailed shader; this quality has no detail texture to scale.
uniform float detail_strength : hint_range(0.0, 1.0) = 1.0;

uniform int treatment = 0;
uniform vec3 top_tint : source_color = vec3(1.0);
uniform vec3 side_tint : source_color = vec3(1.0);
uniform float pale_soft = 0.0;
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

vec3 terrain_tone(vec3 rgb, float up) {
	if (treatment == 1) {
		// The court has mauve vertices, including the worn strip.
		float marble = smoothstep(0.04, 0.14, rgb.r - rgb.g) * smoothstep(0.005, 0.06, rgb.b - rgb.g);
		rgb = mix(rgb, vec3(0.914, 0.894, 0.855) * (0.77 + 0.30 * rgb.g), marble * up);
	} else if (treatment == 2) {
		float grass = smoothstep(0.025, 0.1, rgb.g - rgb.r) * smoothstep(0.12, 0.28, rgb.g - rgb.b);
		rgb = mix(rgb, vec3(0.44, 0.63, 0.24) * (0.5 + 0.65 * rgb.g), grass * up);
	} else if (treatment == 3) {
		float drift = smoothstep(0.5, 0.85, rgb.r) * smoothstep(0.76, 0.91, rgb.b);
		rgb *= mix(vec3(1.0), vec3(0.84, 0.89, 0.96), drift * up);
	} else if (treatment == 4) {
		float moss = smoothstep(0.025, 0.12, rgb.g - rgb.r);
		rgb *= mix(vec3(1.0), vec3(1.06, 1.26, 1.0), moss * up);
		float stone = smoothstep(0.06, 0.17, rgb.b - rgb.r) * smoothstep(0.35, 0.52, rgb.r);
		rgb = mix(rgb, vec3(0.77, 0.72, 0.61), stone * up);
		float amber = smoothstep(0.02, 0.14, rgb.r - rgb.g) * smoothstep(0.05, 0.18, rgb.g - rgb.b);
		rgb *= mix(vec3(1.0), vec3(1.22, 1.12, 0.89), amber * up);
	} else if (treatment == 7 || treatment == 8) {
		float grass = smoothstep(0.03, 0.12, rgb.g - rgb.r);
		rgb *= mix(vec3(1.0), vec3(0.94, 0.90, 1.0), grass * up);
	} else if (treatment == 5) {
		float moss = smoothstep(0.06, 0.15, rgb.g - rgb.r);
		rgb *= mix(vec3(1.0), vec3(0.96, 0.89, 0.78), moss * up);
	}
	return rgb;
}

void fragment() {
	float up = smoothstep(0.55, 0.8, facing_y);
	vec3 color = terrain_tone(COLOR.rgb, up);
	if (top_strength + side_strength > 0.0) {
		color *= mix(under_tint, vec3(1.0), clamp(facing_y * 0.5 + 0.6, 0.0, 1.0));
	}
	color *= mix(vec3(1.0), top_tint, up * top_strength);
	color *= mix(vec3(1.0), side_tint, (1.0 - up) * side_strength);
	// Match the painted shader's softer light on pale stone without a texture lookup.
	float pale = smoothstep(0.25, 0.8, dot(color, vec3(0.3, 0.6, 0.1)));
	ALBEDO = color * (1.0 - 0.48 * pale_soft * pale);
}
