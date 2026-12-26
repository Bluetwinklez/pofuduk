shader_type spatial;
// Warning areas on the arena floor, see scripts/things/boss_marks.gd (covers() there is the same
// shape in GDScript: change both). Each copy is one area; its size in metres comes from its matrix.
// INSTANCE_CUSTOM: kind (0 lane, 1 wave, 2 spot), share that is filled, inner radius already
// passed, shift of the pattern. The strength is the alpha of the copy's colour.
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;

uniform vec3 light_line : source_color = vec3(1.0, 0.97, 0.85);
uniform vec3 dark_line : source_color = vec3(0.35, 0.08, 0.16);
uniform vec3 warm : source_color = vec3(1.0, 0.45, 0.10);
uniform vec3 shade : source_color = vec3(0.30, 0.10, 0.32);
// Middle of the arena floor (x, z) and its radius: nothing is drawn beyond it.
uniform vec3 arena = vec3(0.0, 0.0, 1000.0);

varying vec2 place;
varying vec2 size;
varying vec2 from_middle;
varying flat vec4 what;
varying flat float strength;

void vertex() {
	size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	place = VERTEX.xz * size;
	from_middle = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - arena.xy;
	what = INSTANCE_CUSTOM;
	strength = COLOR.a;
}

void fragment() {
	float radius = size.x * 0.5;
	float inside;  // metres to the edge of the area
	float ahead;  // metres to the edge of the filled part, negative where it is filled
	float line = 0.0;  // the pattern
	float base = 0.20;
	float full = 0.48;
	vec3 color = warm;
	if (what.x < 0.5) {
		// The way of a charge: arrows that point along it.
		float way = size.y - 2.0 * radius;
		float z = place.y + size.y * 0.5 - radius;
		inside = radius - length(vec2(place.x, z - clamp(z, 0.0, way)));
		ahead = z + radius - what.y * size.y;
		float v = fract((z - way + abs(place.x) * 0.8) / 2.2 - what.w);
		line = smoothstep(0.0, 0.05, v) * (1.0 - smoothstep(0.30, 0.35, v)) * step(0.35, inside);
	} else if (what.x < 1.5) {
		// A wave over the floor: rings that run outwards.
		float r = length(place);
		inside = min(radius - r, r - what.z);
		ahead = r - what.y * radius;
		float v = fract(r / 2.6 - what.w);
		line = smoothstep(0.0, 0.05, v) * (1.0 - smoothstep(0.14, 0.19, v));
		base = 0.12;
		full = 0.34;
	} else {
		// Something falls here: a growing shadow, and four marks that point to the middle.
		float r = length(place);
		inside = radius - r;
		ahead = r - what.y * radius;
		vec2 a = abs(place);
		float side = min(a.x, a.y);
		line = step(side, 0.09) * step(radius * 0.62, r);
		color = shade;
		base = 0.30;
		full = 0.85;
	}
	inside = min(inside, arena.z - length(from_middle));
	float soft = max(fwidth(inside), 0.001);
	float filled = 1.0 - smoothstep(-soft, soft, ahead);
	float front = 1.0 - smoothstep(0.05, 0.05 + soft, abs(ahead));
	float alpha = mix(base, full, filled);
	color = mix(color, light_line, line * 0.75);
	alpha = max(alpha, line * mix(0.40, 0.75, filled));
	float dark = 1.0 - smoothstep(0.24, 0.24 + soft, inside);
	color = mix(color, dark_line, dark);
	alpha = max(alpha, dark * 0.8);
	float edge = max(1.0 - smoothstep(0.14, 0.14 + soft, inside), front * step(what.y, 0.995));
	color = mix(color, light_line, edge);
	alpha = max(alpha, edge * 0.95);
	ALBEDO = color;
	ALPHA = alpha * strength * smoothstep(0.0, soft, inside);
}
