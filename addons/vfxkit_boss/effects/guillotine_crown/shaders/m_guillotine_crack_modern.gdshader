shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 color_main = vec3(0.48, 0.135, 0.98);
uniform vec3 color_hot = vec3(0.92, 0.84, 1.0);
uniform float progress = 1.0;
uniform float cool = 0.0;
uniform bool contact = false;
uniform bool hex_pit = false;
uniform bool from_both_ends = false;
uniform float surge = 0.0;
uniform float front = -1.0;
uniform float front_gain = 1.0;
uniform float brightness = 1.0;
uniform float opacity = 1.0;
uniform float seed = 0.0;

float h11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

// Piecewise-linear jagged fracture displacement (sharp angular rock-crack bends)
float jagged_noise(float x, float sd) {
	float i = floor(x);
	float f = fract(x);
	float a = h11(i + sd * 13.7) * 2.0 - 1.0;
	float b = h11(i + 1.0 + sd * 13.7) * 2.0 - 1.0;
	return mix(a, b, f);
}

float spine(float u) {
	float envelope = smoothstep(0.02, 0.14, u) * (1.0 - smoothstep(0.86, 1.0, u));
	return 0.5 + envelope * (0.155 * jagged_noise(u * 6.0, seed)
		+ 0.069 * jagged_noise(u * 15.0, seed + 4.3)
		+ 0.023 * jagged_noise(u * 33.0, seed + 9.1));
}

float branch(vec2 p, float start, float run, float rise) {
	float t = (p.x - start) / run;
	float y = spine(start) + rise * (t + 0.18 * jagged_noise(t * 4.0, seed) * t);
	float w = mix(0.057, 0.007, clamp(t, 0.0, 1.0));
	return (t < 0.0 || t > 1.0) ? 10.0 : abs(p.y - y) / w;
}

void fragment() {
	// Deep violet-charred fissure bed (never flat opaque black sticker)
	vec3 bed = vec3(0.032, 0.012, 0.065);
	float hot_phase = 1.0 - smoothstep(0.0, 0.36, cool);
	float warm_phase = 1.0 - smoothstep(0.28, 0.82, cool);
	float ember_gain = mix(0.42, 1.0, warm_phase);

	if (hex_pit) {
		vec2 q = UV * 2.0 - 1.0;
		vec2 ap = abs(q);
		// Regular hexagon aligned with vertices at 0, 60, 120, ... deg (circumradius = 1.0)
		float hex_d = max(ap.y / 0.8660254, (ap.x * 0.8660254 + ap.y * 0.5) / 0.8660254);
		float ang = atan(q.y, q.x);
		float jag = 0.032 * jagged_noise(ang * 9.0, 4.1);
		if (hex_d > 0.96) { discard; }
		float mask = 1.0 - smoothstep(0.76, 0.94, hex_d + jag);
		float center_deep = 1.0 - smoothstep(0.15, 0.88, hex_d);
		vec3 col = mix(vec3(0.014, 0.008, 0.026), vec3(0.006, 0.003, 0.012), center_deep);
		float a = clamp(mask * opacity * 0.54, 0.0, 0.55);
		if (a < 0.003) { discard; }
		ALBEDO = col;
		if (OUTPUT_IS_SRGB) {
			ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
		}
		ALPHA = a;
	} else if (contact) {
		vec2 q = UV * 2.0 - 1.0;
		float cut = abs(q.y) + 0.31 * abs(q.x) + 0.085 * jagged_noise(q.x * 13.0, 3.7);
		float scar = (1.0 - smoothstep(0.22, 0.56, cut)) * (1.0 - smoothstep(0.38, 0.85, abs(q.x)));
		float scar_rim = (1.0 - smoothstep(0.18, 0.72, cut)) * (1.0 - smoothstep(0.34, 0.92, abs(q.x)));
		float a = atan(q.y, q.x);
		float split = abs(sin(a * 4.0 + 0.65 + jagged_noise(length(q) * 9.0, 7.0) * 0.2));
		float hair = (1.0 - smoothstep(0.02, 0.18, split)) * (1.0 - smoothstep(0.30, 0.98, length(q)));
		float hot_c = clamp(surge * hot_phase, 0.0, 1.0);
		vec3 glow_c = mix(color_main * (0.95 + 1.15 * ember_gain), color_hot * 1.45, hot_c * 0.62);
		vec3 col = mix(bed + color_main * (0.35 * ember_gain), glow_c, clamp(hair * 0.9 + (scar_rim - scar * 0.55) * 1.2 + hot_c * 0.75, 0.0, 1.0));
		ALBEDO = col * brightness;
		if (OUTPUT_IS_SRGB) {
			ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
		}
		ALPHA = clamp(max(max(scar, hair), scar_rim * 0.65) * opacity, 0.0, 0.95);
	} else {
		float u = UV.x;
		float taper = 1.0;
		if (from_both_ends) {
			float end_d = min(u, 1.0 - u) * 2.0;
			if (end_d > progress) { discard; }
			taper = mix(0.95, 0.68, end_d);
		} else {
			if (u > progress) { discard; }
			taper = mix(1.0, 0.51 + 0.73 * u * u, smoothstep(0.03, 0.25, u));
		}

		float noise = jagged_noise(u * 12.0, seed + 17.0);
		float fine = jagged_noise(u * 27.0, seed + 29.0);

		// Traveling shock head from center (u=1, front=0) -> outer sword (u=0, front=1)
		float head = 0.0;
		float wake = 0.0;
		if (front >= 0.0) {
			float head_u = 1.0 - front;
			float delta_u = u - head_u;
			float head_active = smoothstep(1.18, 0.85, front);
			float head_atten = mix(1.12, 0.72, clamp(front, 0.0, 1.0));
			head = exp(-pow(abs(delta_u / 0.105), 2.0)) * head_active * head_atten * front_gain;
			float behind = smoothstep(-0.04, 0.06, delta_u);
			wake = behind * surge * (1.0 - smoothstep(0.0, 0.24, cool));
		} else if (surge > 0.001) {
			wake = surge * (1.0 - smoothstep(0.0, 0.24, cool));
		}

		float w_base = 0.073 * taper * (1.0 + (0.38 * noise + 0.18 * fine) * smoothstep(0.02, 0.15, u));
		float w = w_base * mix(1.0, 1.42, wake) * mix(1.0, 2.0, clamp(head, 0.0, 1.0));
		float dist = abs(UV.y - spine(u)) / w;
		float sign_y = h11(seed) > 0.5 ? 1.0 : -1.0;
		float fork = branch(UV, 0.15 + 0.08 * h11(seed), 0.16, 0.27 * sign_y);
		fork = min(fork, branch(UV, 0.40 + 0.06 * h11(seed + 1.0), 0.12, -0.32 * sign_y));
		fork = min(fork, branch(UV, 0.63 + 0.06 * h11(seed + 2.0), 0.15, 0.30 * sign_y));
		float d = min(dist, fork);

		float cleft = 1.0 - smoothstep(0.28, 0.65, d);
		float vein = 1.0 - smoothstep(0.32, 0.95, d);
		float outer_halo = 1.0 - smoothstep(0.65, 1.75, d);
		float core = 1.0 - smoothstep(0.05, 0.50, dist);

		// Base crack: arcane violet. Wake behind head: thick bright violet cooling quickly. Pure white ONLY on head.
		float post_cool = smoothstep(0.01, 0.08, cool);
		vec3 base_violet = color_main * mix(1.15, mix(1.25, 0.45, cool), post_cool);
		vec3 wake_violet = mix(base_violet, color_main * 1.95 + color_hot * 0.20, clamp(wake * (0.50 + 0.45 * core), 0.0, 1.0));
		vec3 head_white = mix(wake_violet, color_hot * 2.55, clamp(head * (0.45 + 0.68 * core), 0.0, 1.0));

		vec3 edge_glow = color_main * mix(0.75, 0.32, cool) * (1.0 + 0.38 * wake);
		vec3 col = mix(edge_glow, head_white, clamp(vein * (0.68 + 0.32 * (1.0 - cool)) + head * 0.48, 0.0, 1.0));
		float dark_cleft = cleft * (1.0 - clamp(wake + head, 0.0, 1.0)) * 0.38 * (1.0 - 0.45 * cool);
		col = mix(col, bed + color_main * 0.20, dark_cleft);

		float shape_a = max(1.0 - smoothstep(0.84, 1.54, d), outer_halo * (0.42 + 0.30 * max(wake, clamp(head, 0.0, 1.0))));
		ALBEDO = col * brightness;
		if (OUTPUT_IS_SRGB) {
			ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
		}
		ALPHA = clamp(shape_a * opacity * 0.95, 0.0, 0.95);
	}
}
