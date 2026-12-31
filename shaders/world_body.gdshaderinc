#ifdef CUT
#include "res://shaders/world_cut.gdshaderinc"
#endif

#ifdef WORLD_GRASS
// The painted look of everything that carries its colours in the vertices: ground detail from
// above on level surfaces, wall detail from the side on steep ones, a soft two-step light and a
// thin light rim. One texture holds both details (red ground, green wall), 0.5 = no change.
// Positions are the mesh's own, so the paint sticks to things that move.
// A vertex alpha below 1 marks a Sculta model: it keeps its plain colours. From 0.97 down to 0.5
// it also bends in the wind, the more the lower the alpha (LevelParts.SWAY). From 0.48 down it is
// a ground plant (LevelParts.GRASS): it bends in waves that travel over the land, its tips are
// lighter than its roots and its green differs a little from patch to patch.

uniform sampler2D detail : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float ground_amount = 0.0;
uniform float detail_strength : hint_range(0.0, 1.0) = 1.0;
uniform float wall_amount = 0.0;
uniform float ground_size = 4.0; // metres per repeat
uniform float wall_size = 4.0;
uniform float leafy = 0.0; // 1: ground that is not green (a path) gets only a third of the detail
uniform vec3 dark_tint : source_color = vec3(1.0);
uniform vec3 light_tint : source_color = vec3(1.0);
uniform vec3 under_tint : source_color = vec3(1.0);
uniform int treatment = 0;
uniform vec3 top_tint : source_color = vec3(1.0);
uniform vec3 side_tint : source_color = vec3(1.0);
uniform float top_strength = 0.0;
uniform float side_strength = 0.0;
uniform vec3 rim_color : source_color = vec3(0.0);
uniform float broad = 0.0; // large warm and cool patches on the ground, they also hide the repeats
uniform float pale_soft = 0.4; // how much less sun pale surfaces take, so that they keep their form
uniform float wind_amount = 1.0; // 0 stills every plant (reduce motion)

// Where the waves run to, on the ground.
const vec2 WIND = vec2(0.86, 0.51);

varying vec3 place;
varying vec3 facing;
varying float painted;
varying flat float oasis_water;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
	place = VERTEX;
	bool grass = COLOR.a < 0.49;
	float bend = COLOR.a < 0.975 ? clamp(((grass ? 0.48 : 0.97) - COLOR.a) / 0.47, 0.0, 1.0) : 0.0;
	if (grass) {
		vec3 spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		// Height along the blade, 0 at the root: the bend grows with its square.
		float part = sqrt(clamp(bend / 0.45, 0.0, 1.0));
		// Before the wind, so that the colour stays still while the blade moves. The values work on
		// sRGB colours (GL Compatibility), where a small factor already shows clearly.
		float patchy = 0.5 * (sin(spot.x * 0.43 + spot.z * 0.31) + sin(spot.x * 1.13 - spot.z * 0.87));
		COLOR.rgb *= mix(vec3(0.91, 0.94, 0.95), vec3(1.20, 1.17, 1.0), smoothstep(0.15, 1.0, part));
		COLOR.rgb = min(COLOR.rgb * (vec3(1.02) + patchy * vec3(0.09, 0.04, -0.05)), vec3(1.0));
		if (wind_amount > 0.0) {
			// A broad front about 9 m long, with calm between the gusts and a small quick flutter.
			float wave = 0.5 + 0.5 * sin(TIME * 2.3 - dot(spot.xz, WIND) * 0.7 + 0.8 * sin(spot.z * 0.21 - spot.x * 0.13));
			float push = -0.3 + 1.9 * wave * wave + 0.25 * wave * sin(TIME * 5.3 + spot.x * 2.1 + spot.z * 1.7);
			vec3 move = vec3(WIND.x, 0.0, WIND.y) * push * bend * 0.13 * wind_amount;
			// Into the plant's own axes: every copy is turned its own way, the wind is not.
			vec3 own = move * mat3(MODEL_MATRIX) / length(MODEL_MATRIX[0].xyz);
			VERTEX.xz += own.xz;
		}
	} else if (bend > 0.0 && wind_amount > 0.0) {
		vec3 spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float gust = sin(TIME * 1.7 + spot.x * 0.35 + spot.z * 0.28) + 0.4 * sin(TIME * 4.1 + spot.x * 1.3 + spot.y);
		VERTEX.xz += vec2(0.10, 0.06) * gust * bend * wind_amount;
	}
	facing = NORMAL;
	// Classify before interpolation so blended weights on other faces cannot pick up the water.
	oasis_water = (COLOR.a > 0.982 && COLOR.a < 0.987) ? 1.0 : 0.0;
	painted = max(step(0.99, COLOR.a), oasis_water);
}

#else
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

#endif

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
#ifdef CUT
	world_cut(FRAGCOORD.xy, SCREEN_UV, VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, VERTEX, NORMAL, INV_VIEW_MATRIX, IN_SHADOW_PASS);
#endif
#ifdef WORLD_GRASS
	vec3 n = normalize(facing);
	float up = smoothstep(0.55, 0.8, n.y);
	vec2 side = abs(n.x) > abs(n.z) ? place.zy : place.xy;
	// The side changes from one pixel to the next, so the mip level comes from the distance.
	float texel = -VERTEX.z * 256.0 / (wall_size * PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5);
	float ground = (texture(detail, place.xz / ground_size).r - 0.5) * ground_amount;
	float wall = (textureLod(detail, vec2(side.x, -side.y) / wall_size, log2(max(texel, 1.0)) + 0.3).g - 0.5) * wall_amount;
	ground *= 1.0 - leafy * 0.65 * smoothstep(-0.03, 0.03, COLOR.r - COLOR.g);
	ground *= detail_strength;
	// Far away the pattern would only be noise.
	float masonry = painted;
	if (treatment == 6 && COLOR.a > 0.975) {
		// The terraced sand walls use the same alpha as smooth models.
		float clay = smoothstep(0.10, 0.23, COLOR.r - COLOR.b);
		masonry = max(masonry, clay * smoothstep(0.35, 0.55, COLOR.g));
	}
	if (treatment == 2 || treatment == 3 || treatment == 5) {
		float slate = smoothstep(0.08, 0.18, max(COLOR.r, COLOR.b) - COLOR.g);
		float stone = 1.0 - smoothstep(0.15, 0.34, abs(COLOR.r - COLOR.b));
		masonry = max(masonry, slate * stone * step(0.975, COLOR.a));
	}
	float d = mix(wall * masonry, ground * painted, up) * clamp(1.25 + VERTEX.z * 0.018, 0.25, 1.0);
	vec3 color = terrain_tone(COLOR.rgb, up) * mix(under_tint, vec3(1.0), clamp(n.y * 0.5 + 0.6, 0.0, 1.0));
	color *= 1.0 + d * (treatment == 0 ? 2.0 : 1.6);
	if (treatment == 1) {
		color *= mix(vec3(1.0), vec3(0.76, 0.79, 1.0), clamp(-wall * 5.0, 0.0, 1.0) * painted * (1.0 - up));
	}
	color *= mix(vec3(1.0), d < 0.0 ? dark_tint : light_tint, min(abs(d) * 6.0, 1.0));
	float patch_tone = (texture(detail, place.zx / (ground_size * 6.3)).r - 0.5) * broad * up * painted;
	color *= vec3(1.0) + patch_tone * vec3(1.3, 0.95, 0.5);
	if (treatment == 5) {
		float sun_patch = smoothstep(0.0, 0.026, patch_tone);
		color *= mix(vec3(1.0), vec3(1.22, 1.1, 0.87), sun_patch);
	}
	if (oasis_water > 0.5 && wind_amount > 0.0) {
		// The phase runs downward on the fall and across the top of the pond.
		float across = dot(place.xz, vec2(0.7, 2.1));
		float phase = mix(place.y * 8.0 + place.x * 0.9, across, up) + TIME * mix(5.4, 2.1, up);
		float band = smoothstep(0.35, 0.95, sin(phase));
		color = mix(color, vec3(0.79, 0.97, 1.0), band * 0.24 * wind_amount);
	}
	color *= mix(vec3(1.0), top_tint, up * top_strength);
	color *= mix(vec3(1.0), side_tint, (1.0 - up) * side_strength);
	ALBEDO = color;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = rim_color * (color + 0.08) * edge * edge * edge * (1.0 - up);
#else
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
#endif
}

#ifdef WORLD_GRASS
void light() {
	float l = dot(NORMAL, LIGHT);
	// Full light a little earlier than in nature, with a soft step at the edge of the shade.
	float ramp = mix(clamp(l, 0.0, 1.0), smoothstep(-0.05, 0.4, l) * 0.8, 0.6);
	ramp *= 1.0 - pale_soft * smoothstep(0.25, 0.8, dot(ALBEDO, vec3(0.3, 0.6, 0.1)));
	DIFFUSE_LIGHT += ramp * ATTENUATION * LIGHT_COLOR / PI;
}
#endif
