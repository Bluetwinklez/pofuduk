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
uniform float drift_amount = 0.0; // world metres
uniform bool drift_marked_only = false;

varying float lit;
varying float clear;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	lit = smoothstep(-0.55, 0.85, dot(n, sun_direction) * 0.6 + n.y * 0.4);
	clear = smoothstep(haze_low, haze_high, haze_own ? VERTEX.y : (MODEL_MATRIX * vec4(VERTEX, 1.0)).y);
	if (drift_amount > 0.0 && (!drift_marked_only || COLOR.a < 0.75)) {
		// The origin includes the MultiMesh copy's transform. Every vertex of a puff moves together.
		float phase = dot(MODEL_MATRIX[3].xz, vec2(0.017, -0.012));
		float travel = sin(TIME * 0.2007 + phase) * drift_amount; // a whole number of turns per TIME rollover
		vec3 offset = vec3(0.9, 0.0, 0.43) * travel;
		mat3 axes = mat3(MODEL_MATRIX);
		// Convert the world offset to the puff's rotated, scaled local axes.
		VERTEX += (offset * axes) / vec3(dot(axes[0], axes[0]), dot(axes[1], axes[1]), dot(axes[2], axes[2]));
	}
}

void fragment() {
	ALBEDO = mix(haze, COLOR.rgb * tint * mix(shade_tint, light_tint, lit), clear);
}
