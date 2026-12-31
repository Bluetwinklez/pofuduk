// Centre and radius as shares of the picture: its resolution changes with the quality.
uniform vec2 cut_centre;
uniform vec2 cut_ahead;
uniform float cut_radius;
uniform float cut_depth;
uniform float cut_amount;
uniform float cut_feet;

float bayer2(vec2 cell) {
	return 2.0 * abs(cell.x - cell.y) + cell.y;
}

float bayer4(vec2 pixel) {
	vec2 cell = mod(floor(pixel), 4.0);
	return (4.0 * bayer2(mod(cell, 2.0)) + bayer2(floor(cell * 0.5))) / 16.0;
}

void world_cut(vec2 pixel, vec2 at, float wide, vec3 point, vec3 normal, mat4 to_world, bool shadow) {
	// The sun has its own picture: a hole in it would be a hole in the shadow.
	if (shadow || cut_amount <= 0.0 || -point.z >= cut_depth) {
		return;
	}
	vec2 scale = vec2(wide, 1.0);
	vec2 line = (cut_ahead - cut_centre) * scale;
	vec2 offset = (at - cut_centre) * scale;
	float along = clamp(dot(offset, line) / max(dot(line, line), 0.000001), 0.0, 1.0);
	// A round opening and a capsule to the landing. The capsule cannot
	// narrow the opening over the head when the two centres nearly coincide.
	float edge = 0.09 * bayer4(pixel);
	float radius = (cut_radius + edge) * cut_amount;
	float path = (0.16 + edge) * cut_amount;
	// Whatever is right before the lens (a gate, a roof, the wall of a house)
	// dissolves over the whole picture, so that it is no porthole.
	float close = (1.0 - smoothstep(2.6, 4.6, -point.z)) * cut_amount;
	if (bayer4(pixel) >= close && length(offset) >= radius && length(offset - line * along) >= path) {
		return;
	}
	// Keep the floor even when the camera looks down along it.
	float up = (mat3(to_world) * normal).y;
	if (up > 0.7 && (to_world * vec4(point, 1.0)).y <= cut_feet + 0.03) {
		return;
	}
	discard;
}
