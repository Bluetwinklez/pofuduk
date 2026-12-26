shader_type sky;
// Painted sky: a gradient, a warm glow around the sun and a band of clouds around the horizon.
// No TIME here: it would make the engine redraw the sky's reflection map every frame. The clouds
// drift because look.gd turns the whole sky slowly.

uniform vec3 top_color : source_color = vec3(0.25, 0.56, 0.93);
uniform vec3 horizon_color : source_color = vec3(0.78, 0.91, 0.99);
uniform vec3 bottom_color : source_color = vec3(0.55, 0.78, 0.96);
uniform vec3 glow_color : source_color = vec3(1.0, 0.95, 0.8);
uniform float glow_amount = 0.4;
uniform vec3 cloud_light : source_color = vec3(1.0);
uniform vec3 cloud_shade : source_color = vec3(0.65, 0.72, 0.92);
uniform float cloud_amount = 0.9;
uniform float cloud_count = 8.0; // whole number: repeats around the horizon
uniform float cloud_height = 0.34; // height of the band, as the sine of the angle
uniform float sea_amount = 0.0; // a sea of clouds far below the horizon
uniform float sun_disc = 0.8;
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
// red: light on the clouds, green: how much cloud
uniform sampler2D clouds : filter_linear, repeat_enable, hint_default_black;
// the same from above, tileable
uniform sampler2D sea : filter_linear_mipmap, repeat_enable, hint_default_black;

void sky() {
	float h = EYEDIR.y;
	float rise = 1.0 - clamp(h, 0.0, 1.0);
	vec3 color = h > 0.0 ? mix(top_color, horizon_color, rise * rise * rise * rise) : mix(horizon_color, bottom_color, clamp(-h * 2.2, 0.0, 1.0));
	float near = max(dot(EYEDIR, sun_direction), 0.0);
	near *= near;
	float glow = near * near * glow_amount;
	color = mix(color, glow_color, glow);
	if (!AT_CUBEMAP_PASS) {
		if (h < -0.02 && sea_amount > 0.0) {
			// The view ray meets a flat sea; far away it flattens out into the haze.
			vec2 spot = EYEDIR.xz / -h * 0.42;
			float blur = log2(max(0.42 * 256.0 * 0.0028 / (h * h), 1.0));
			vec2 c = textureLod(sea, spot, blur).rg;
			vec2 wide = textureLod(sea, spot * 0.37 + 0.31, max(blur - 1.4, 0.0)).rg;
			vec3 cloud = mix(cloud_shade, cloud_light, smoothstep(0.25, 0.85, c.r * 0.7 + wide.r * 0.3));
			cloud = mix(color, cloud, smoothstep(0.05, 0.45, -h) * 0.9 + 0.1);
			color = mix(color, cloud, clamp(c.g * 0.7 + wide.g * 0.5, 0.0, 1.0) * sea_amount * smoothstep(0.02, 0.2, -h));
		}
		float disc = dot(EYEDIR, sun_direction);
		color = mix(color, vec3(1.0, 0.99, 0.93), smoothstep(0.9975, 0.9985, disc) * sun_disc + smoothstep(0.985, 0.999, disc) * 0.25);
		// The picture's own horizon is at 84 % of its height.
		float around = atan(EYEDIR.x, -EYEDIR.z);
		// Taller and lower stretches hide that the picture repeats.
		float v = 0.84 - h / (cloud_height * (1.0 + 0.28 * sin(around * 3.0 + 0.6)));
		if (v > 0.0 && v < 1.0) {
			vec2 c = textureLod(clouds, vec2(around / TAU * cloud_count, v), 0.0).rg;
			vec3 cloud = mix(cloud_shade, cloud_light, c.r);
			// Clouds low on the horizon sink into the haze.
			cloud = mix(cloud, color, smoothstep(0.5, 0.9, v) * 0.6);
			color = mix(color, cloud, c.g * cloud_amount);
		}
	}
	COLOR = color;
}
