shader_type spatial;
render_mode specular_disabled;
// The painted look of everything that carries its colours in the vertices: ground detail from
// above on level surfaces, wall detail from the side on steep ones, a soft two-step light and a
// thin light rim. One texture holds both details (red ground, green wall), 0.5 = no change.
// Positions are the mesh's own, so the paint sticks to things that move.
// A vertex alpha below 1 marks a Sculta model: it keeps its plain colours.

uniform sampler2D detail : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float ground_amount = 0.0;
uniform float wall_amount = 0.0;
uniform float ground_size = 4.0; // metres per repeat
uniform float wall_size = 4.0;
uniform float leafy = 0.0; // 1: ground that is not green (a path) gets only a third of the detail
uniform vec3 dark_tint : source_color = vec3(1.0);
uniform vec3 light_tint : source_color = vec3(1.0);
uniform vec3 under_tint : source_color = vec3(1.0);
uniform vec3 rim_color : source_color = vec3(0.0);

varying vec3 place;
varying vec3 facing;
varying float painted;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
	place = VERTEX;
	facing = NORMAL;
	painted = step(0.99, COLOR.a);
}

void fragment() {
	vec3 n = normalize(facing);
	float up = smoothstep(0.55, 0.8, n.y);
	vec2 side = abs(n.x) > abs(n.z) ? place.zy : place.xy;
	// The side changes from one pixel to the next, so the mip level comes from the distance.
	float texel = -VERTEX.z * 256.0 / (wall_size * PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5);
	float ground = (texture(detail, place.xz / ground_size).r - 0.5) * ground_amount;
	float wall = (textureLod(detail, vec2(side.x, -side.y) / wall_size, log2(max(texel, 1.0)) + 0.3).g - 0.5) * wall_amount;
	ground *= 1.0 - leafy * 0.65 * smoothstep(-0.03, 0.03, COLOR.r - COLOR.g);
	// Far away the pattern would only be noise.
	float d = mix(wall, ground, up) * painted * clamp(1.25 + VERTEX.z * 0.018, 0.25, 1.0);
	vec3 color = COLOR.rgb * mix(under_tint, vec3(1.0), clamp(n.y * 0.5 + 0.6, 0.0, 1.0));
	color *= 1.0 + d * 2.0;
	color *= mix(vec3(1.0), d < 0.0 ? dark_tint : light_tint, min(abs(d) * 6.0, 1.0));
	ALBEDO = color;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = rim_color * (color + 0.08) * edge * edge * edge * (1.0 - up);
}

void light() {
	float l = dot(NORMAL, LIGHT);
	// Full light a little earlier than in nature, with a soft step at the edge of the shade.
	float ramp = mix(clamp(l, 0.0, 1.0), smoothstep(-0.05, 0.4, l) * 0.8, 0.6);
	DIFFUSE_LIGHT += ramp * ATTENUATION * LIGHT_COLOR / PI;
}
