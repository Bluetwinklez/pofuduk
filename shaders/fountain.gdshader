shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;

// Red picks the part (basin 0, upper bowl 0.5, falling water 1), green the spray, blue its beat.
uniform float flow_phase = 0.0;
uniform float wavelength;

const float STREAM_LANDING = 1.40;
const float BASIN_Y = 0.48;

void vertex() {
	if (COLOR.g > 0.5) {
		float leap = 0.5 + 0.5 * sin((flow_phase + COLOR.b) * TAU);
		VERTEX.y = BASIN_Y + (VERTEX.y - BASIN_Y) * (0.35 + 0.65 * leap);
	}
}

void fragment() {
	vec3 deep = vec3(0.17, 0.60, 0.84);
	vec3 water = vec3(0.29, 0.74, 0.96);
	vec3 foam = vec3(0.96, 1.0, 1.0);
	vec3 color;
	if (COLOR.g > 0.5) {
		color = mix(foam, water, 0.25 * UV.y);
	} else if (COLOR.r > 0.75) {
		float across = abs(UV.x - 0.5) * 2.0;
		// Two threads of drops that overtake nothing but are out of step, so the fall has no bands.
		float wave = fract(UV.y / wavelength - flow_phase + 0.19 * across + 0.5 * step(0.5, UV.x));
		float streak = smoothstep(0.12, 0.42, wave) * (1.0 - smoothstep(0.52, 0.82, wave));
		// The outline pinches between the streaks and breaks up on the way down.
		float body = 0.76 + 0.24 * streak - 0.08 * smoothstep(0.4, 1.2, UV.y);
		if (across > body && UV.y > 0.12) {
			discard;
		}
		float edge = smoothstep(body - 0.30, body, across);
		float splash = smoothstep(1.12, 1.34, UV.y);
		color = mix(water, foam, max(streak * (1.0 - across * 0.3), max(edge * 0.45, splash)));
	} else {
		float radius = length(UV);
		float bowl = step(0.25, COLOR.r);
		float rim = mix(1.63, 0.74, bowl);
		float bend = 0.018 * sin(UV.x * 14.0 + UV.y * 9.0 + flow_phase * TAU);
		// Rings running outwards.
		float wave = fract((radius + bend) / wavelength - flow_phase);
		float ripple = smoothstep(0.62, 0.80, wave) * (1.0 - smoothstep(0.80, 0.96, wave));
		float edge = smoothstep(rim - 0.035, rim + 0.035, radius + bend);
		color = mix(deep, foam, max(edge * 0.8, ripple * 0.35));
		if (bowl < 0.5) {
			// Churned water and rings where the eight streams land.
			float turn = round(atan(UV.x, UV.y) / (TAU / 8.0)) * (TAU / 8.0);
			float away = length(UV - STREAM_LANDING * vec2(sin(turn), cos(turn))) + bend;
			float ring = fract(away / 0.22 - flow_phase * 2.0);
			float rings = step(0.66, ring) * (1.0 - smoothstep(0.20, 0.42, away));
			float churn = 1.0 - smoothstep(0.14, 0.19, away + 0.025 * sin(flow_phase * TAU * 2.0 + turn * 3.0));
			color = mix(color, foam, max(churn, rings * 0.75));
		}
	}
	if (!OUTPUT_IS_SRGB) {
		color = pow(color, vec3(2.2));
	}
	ALBEDO = color;
}
