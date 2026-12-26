shader_type spatial;
// The player as one soft colour where something stands in front, see scripts/silhouette.gd.
// The depth test is turned round: only what is hidden is drawn. All of it lies in one plane a bit
// before the middle of the player, so close blades of grass and the player's own hat do not count
// as "in front". Figures and coins write 1 into the stencil buffer and are left alone; writing 1
// here too means that parts lying over each other are blended only once.
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, depth_test_inverted, cull_back;
stencil_mode read, write, compare_not_equal, 1;

const int PARTS = 14;

uniform vec4 tint : source_color = vec4(0.23, 0.27, 0.56, 0.62);
// How far before the middle of the player something has to be to count, in metres.
uniform float before = 0.6;
// Below the first height above the feet nothing is drawn, from the second on everything.
uniform float low = 0.26;
uniform float high = 0.56;
// Middle of the player, seen from the model's root.
uniform vec3 middle = vec3(0.0, 0.55, 0.0);
uniform mat4 parts[PARTS];

varying float shown;

void vertex() {
	vec3 at = (parts[int(UV.x + 0.5)] * vec4(VERTEX, 1.0)).xyz;
	vec3 world = (MODEL_MATRIX * vec4(at, 1.0)).xyz;
	shown = smoothstep(low, high, world.y - MODEL_MATRIX[3].y);
	vec4 spot = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
	vec4 plane = VIEW_MATRIX * (MODEL_MATRIX * vec4(middle, 1.0));
	plane.z = min(plane.z + before, -0.2);
	plane = PROJECTION_MATRIX * plane;
	POSITION = vec4(spot.xy, plane.z / plane.w * spot.w, spot.w);
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a * shown;
}
