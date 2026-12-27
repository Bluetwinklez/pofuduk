shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;
stencil_mode write, compare_always, 1;

// Ordered fading keeps the guest in the opaque figure pass.
uniform float strength = 1.0;
uniform int face_emote = -1;
uniform vec3 eye_at;
uniform vec4 lid : source_color;
varying vec3 animal_point;

void vertex() {
	animal_point = VERTEX;
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)),
			COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	float tile = mod(floor(FRAGCOORD.x) + 2.0 * floor(FRAGCOORD.y), 4.0);
	if (strength <= (tile + 0.5) * 0.25) {
		discard;
	}
	vec3 color = COLOR.rgb;
	vec3 at = vec3(abs(animal_point.x), animal_point.yz) - eye_at;
	float front = 1.0 - smoothstep(0.03, 0.16, at.z);
	if (face_emote == 6 && animal_point.x > 0.0) {
		float close_eye = 1.0 - smoothstep(0.8, 1.0, length(at.xy / vec2(0.10, 0.08)));
		float arc = 1.0 - smoothstep(0.008, 0.02, abs(at.y + 2.0 * at.x * at.x));
		color = mix(color, mix(lid.rgb, vec3(0.12, 0.09, 0.17), arc), close_eye * front);
	} else if (face_emote == 7) {
		float rosy = 1.0 - smoothstep(0.05, 0.10, length(at.xy + vec2(0.0, 0.095)));
		color = mix(color, vec3(1.0, 0.35, 0.39), 0.45 * rosy * front);
	}
	float shade = 0.78 + 0.22 * max(dot(NORMAL, normalize(vec3(-0.35, 0.8, 0.4))), 0.0);
	ALBEDO = color * shade;
}
