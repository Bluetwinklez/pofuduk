shader_type spatial;
render_mode specular_disabled;
// Keeps the player's silhouette (silhouette.gdshader) off all figures, its own hat included.
stencil_mode write, compare_always, 1;
// Animals, hats, friends and enemies: colours from the vertices, a wide soft step between light and
// shade, a cool tint underneath and a light edge that lifts them off the background.
// The lowest picture quality uses world_plain.gdshader instead.

uniform vec3 rim_color : source_color = vec3(1.0, 0.95, 0.88);
uniform vec3 under_tint : source_color = vec3(0.80, 0.80, 0.97);
// Raised in dark places (look.gd, "figures"): a stronger, broader rim and more of the own colour.
uniform float rim_gain = 1.0;
uniform float own_light = 0.07;

varying vec3 up_view;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
	up_view = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	float up = dot(NORMAL, up_view) * 0.5 + 0.5;
	vec3 color = COLOR.rgb * mix(under_tint, vec3(1.0), smoothstep(0.0, 0.7, up));
	ALBEDO = color;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = rim_color * (color + 0.20) * edge * edge * mix(edge, 1.0, clamp(rim_gain - 1.0, 0.0, 1.0) * 0.5) * (0.35 + 0.65 * up) * rim_gain
			+ color * own_light;
}

void light() {
	float l = dot(NORMAL, LIGHT);
	float ramp = mix(clamp(l, 0.0, 1.0), smoothstep(-0.25, 0.55, l) * 0.85, 0.7);
	ramp *= 1.0 - 0.22 * smoothstep(0.25, 0.8, dot(ALBEDO, vec3(0.3, 0.6, 0.1)));
	DIFFUSE_LIGHT += ramp * ATTENUATION * LIGHT_COLOR / PI;
}
