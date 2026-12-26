shader_type spatial;
render_mode unshaded, shadows_disabled;
// Clouds, far islands and peaks: no real light, only a painted light and shade from the direction
// of the sun, and a foot that sinks into the haze of the place.

uniform vec3 tint : source_color = vec3(1.0); // colour of meshes without vertex colours
uniform vec3 light_tint : source_color = vec3(1.0);
uniform vec3 shade_tint : source_color = vec3(0.7, 0.75, 0.9);
uniform vec3 haze : source_color = vec3(0.8, 0.9, 1.0);
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform bool haze_own = false; // heights measured in the mesh itself, not in the world
uniform float haze_low = -1000.0; // all haze at this height
uniform float haze_high = -999.0; // none from here on

varying float lit;
varying float clear;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	lit = smoothstep(-0.55, 0.85, dot(n, sun_direction) * 0.6 + n.y * 0.4);
	clear = smoothstep(haze_low, haze_high, haze_own ? VERTEX.y : (MODEL_MATRIX * vec4(VERTEX, 1.0)).y);
}

void fragment() {
	ALBEDO = mix(haze, COLOR.rgb * tint * mix(shade_tint, light_tint, lit), clear);
}
