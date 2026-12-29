// Centre and radius as shares of the picture: its resolution changes with the quality.
uniform vec2 cut_centre;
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

void world_cut(vec2 pixel, vec2 at, float wide, vec3 point, vec3 normal, mat4 to_world) {
	if (cut_amount <= 0.0 || -point.z >= cut_depth) {
		return;
	}
	float radius = cut_radius * (0.55 + 0.45 * bayer4(pixel)) * cut_amount;
	if (length((at - cut_centre) * vec2(wide, 1.0)) >= radius) {
		return;
	}
	// Keep the floor even when the camera looks down along it.
	float up = (mat3(to_world) * normal).y;
	if (up > 0.7 && (to_world * vec4(point, 1.0)).y <= cut_feet + 0.01) {
		return;
	}
	discard;
}
