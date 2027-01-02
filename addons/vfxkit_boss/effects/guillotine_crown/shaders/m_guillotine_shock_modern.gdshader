shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// mode 0 = exec contact flash disc
// mode 1 = exec contact flash low vertical pillar
// mode 2 = exec main shockwave ring
// mode 3 = outer small shockwave rings (MultiMesh, INSTANCE_CUSTOM: r_norm, w_norm, alpha, seed)
uniform int mode = 0;
uniform vec3 color_main = vec3(0.48, 0.135, 0.98);
uniform vec3 color_hot = vec3(0.92, 0.84, 1.0);
uniform float intensity = 1.0;
uniform float ring_r = 0.25;
uniform float ring_w = 0.12;
uniform float progress = 0.0;

varying vec4 v_custom;

float h11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h11(i), h11(i + 1.0), f);
}

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	vec3 col = vec3(0.0);
	float a = 0.0;

	if (mode == 0) {
		// Contact flash ground disc: bright lavender center, radial arcane burst rays, rapid falloff
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float ang = atan(p.y, p.x);
		float rays = 0.58 + 0.42 * (0.5 + 0.5 * cos(ang * 12.0 + 0.4))
			* (0.55 + 0.45 * n1(ang * 5.5 + 3.1));
		float core = exp(-r * r * 8.5);
		float halo = exp(-r * r * 2.4) * rays * (1.0 - smoothstep(0.72, 1.0, r));
		vec3 c_core = mix(color_main * 1.65, color_hot * 2.15, clamp(core * 1.10, 0.0, 0.88));
		col = c_core * (core * 1.45 + halo * 0.95) * intensity;
		a = clamp((core + halo * 0.85) * intensity, 0.0, 1.0);
	} else if (mode == 1) {
		// Low vertical light pillar (height <= 1.2 m): bright base, crisp vertical energy streaks, soft top/edges
		float y = 1.0 - UV.y; // 0 at ground, 1 at top
		float x = UV.x;
		float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
		float edge_soft = pow(ndotv, 1.15);
		float streak = 0.55 + 0.45 * (0.5 + 0.5 * sin(x * 37.699 + 1.2))
			* (0.55 + 0.45 * n1(x * 16.0 + y * 3.0));
		float v_prof = (1.0 - smoothstep(0.08, 1.0, y)) * smoothstep(0.0, 0.05, y);
		float base_hot = exp(-y * 3.6);
		vec3 c = mix(color_main * 1.65, color_hot * 2.10, clamp(base_hot * 0.85 + edge_soft * 0.30, 0.0, 0.88));
		float m = v_prof * edge_soft * streak;
		col = c * m * (1.10 + 1.15 * base_hot) * intensity;
		a = clamp(m * intensity, 0.0, 1.0);
	} else if (mode == 2) {
		// Executioner main ground shockwave ring
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float ang = atan(p.y, p.x);
		float warp = (n1(ang * 7.0 + progress * 4.0) - 0.5) * 0.022
			+ (n1(ang * 17.0 - progress * 6.0) - 0.5) * 0.010;
		float rr = r + warp;
		float d = rr - ring_r;
		// Sharp leading front (d > 0), slightly wider trailing wake (d < 0)
		float lead = 1.0 - smoothstep(0.0, max(ring_w * 0.48, 0.008), abs(d));
		float trail = smoothstep(-ring_w * 2.4, -ring_w * 0.1, d) * (1.0 - smoothstep(0.0, ring_w * 0.55, d));
		float secondary = exp(-pow(abs((rr - ring_r * 0.74) / max(ring_w * 0.75, 0.015)), 2.0)) * 0.36;
		float wisps = 0.74 + 0.26 * n1(ang * 14.0 + r * 8.0 - progress * 5.0);
		float outer_cut = 1.0 - smoothstep(0.92, 1.0, r);
		float energy = (lead * 1.45 + trail * 0.85 + secondary) * wisps * outer_cut;
		vec3 c = mix(color_main * 1.75, color_hot * 1.95, clamp(lead * 0.78 * (1.0 - 0.55 * progress), 0.0, 0.82));
		// Radiant purple floor bounce on F60..F61 (world-space ground glow inside ring_radius, snaps off by F62)
		float early_bounce = pow(1.0 - clamp(progress * 5.2, 0.0, 1.0), 1.35);
		float floor_wash = exp(-r * r * 1.45) * (1.0 - smoothstep(0.82, 1.0, r)) * early_bounce;
		col = c * energy * intensity + color_main * (1.08 * floor_wash);
		a = clamp(energy * intensity + floor_wash * 0.72, 0.0, 1.0);
	} else {
		// Outer sword small shockwave rings (MultiMesh)
		float ir = v_custom.x;
		float iw = max(v_custom.y, 0.02);
		float ia = v_custom.z;
		float sd = v_custom.w;
		if (ia <= 0.002) { discard; }
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float ang = atan(p.y, p.x);
		float warp = (n1(ang * 6.0 + sd * 5.0) - 0.5) * 0.032;
		float d = (r + warp) - ir;
		float lead = 1.0 - smoothstep(0.0, iw * 0.55, abs(d));
		float trail = smoothstep(-iw * 1.9, 0.0, d) * (1.0 - smoothstep(0.0, iw * 0.65, d));
		float center_pop = exp(-r * r * 14.0) * max(0.0, 1.0 - ir * 2.4);
		float outer_cut = 1.0 - smoothstep(0.90, 1.0, r);
		float energy = (lead * 1.40 + trail * 0.65 + center_pop * 1.20) * outer_cut;
		vec3 c = mix(color_main * 1.65, color_hot * 2.15, clamp(lead * 0.82 + center_pop * 0.75, 0.0, 0.90));
		col = c * energy * ia;
		a = clamp(energy * ia, 0.0, 1.0);
	}

	if (a < 0.004) { discard; }
	ALBEDO = col;
	if (OUTPUT_IS_SRGB) {
		ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
	}
	ALPHA = a;
}
