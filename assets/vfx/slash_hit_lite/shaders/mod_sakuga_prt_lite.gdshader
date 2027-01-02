// Analytical Sub-Pixel Sakuga Particles (Glints, Cel Sliver Chips, 4-Pt Twinkles, Black Debris Shards, Hairline Filaments & V-Plume)
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled;

uniform vec4 col_core : source_color = vec4(1.0, 0.97, 0.90, 1.0);
uniform vec4 col_mid  : source_color = vec4(1.0, 0.32, 0.58, 1.0);
uniform vec4 col_tail : source_color = vec4(0.55, 0.18, 0.98, 1.0);
uniform vec3 world_dir = vec3(1.0, 0.0, 0.0);
uniform vec2 quad_size = vec2(0.3, 0.3);
uniform float rot_rad = 0.0;
uniform float life_q : hint_range(0.0, 1.0) = 0.0;
uniform float hdr_energy = 6.0;
uniform float alpha_mul = 1.0;
uniform float shape_seed = 0.0;
// 0=Needle Cross Glint, 1=Sakuga Cel Sliver Chip, 2=4-Pt Twinkle, 3=Pitch-Black 5-Sided Debris, 4=Hairline Filament, 6=Sheer V-Plume
uniform int p_kind = 0;

void vertex() {
	vec3 center_v = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec2 dir_2d = vec2(cos(rot_rad), sin(rot_rad));
	if (p_kind == 1 || p_kind == 4 || p_kind == 6) {
		vec3 dv = (VIEW_MATRIX * vec4(normalize(world_dir), 0.0)).xyz;
		dir_2d = length(dv.xy) > 1e-4 ? normalize(dv.xy) : vec2(1.0, 0.0);
	}
	vec2 perp_2d = vec2(-dir_2d.y, dir_2d.x);
	vec2 local = VERTEX.xy * 2.0;
	if (p_kind == 6) {
		local.x = local.x + 0.85;
	}
	vec2 offset = dir_2d * (local.x * quad_size.x * 0.5) + perp_2d * (local.y * quad_size.y * 0.5);
	VERTEX = center_v + vec3(offset, 0.0) + normalize(-center_v) * 0.12;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);

	if (p_kind == 0) {
		float ax = abs(p.x);
		float ay = abs(p.y);
		float circle_fade = 1.0 - smoothstep(0.78, 0.98, r);
		float ray_h = exp(-ay / (0.015 * pow(max(1.0 - ax, 0.0), 1.6) + 0.0015)) * pow(max(1.0 - ax / 0.96, 0.0), 2.2);
		float ray_v = exp(-ax / (0.018 * pow(max(1.0 - ay, 0.0), 1.6) + 0.0015)) * pow(max(1.0 - ay / 0.90, 0.0), 2.4) * 0.85;
		float core_orb = exp(-(p.x * p.x * 28.0 + p.y * p.y * 36.0)) * circle_fade;
		float v = clamp(max(max(ray_h, ray_v), core_orb), 0.0, 1.0);
		float a = clamp(pow(v, 1.12) * alpha_mul * 1.25, 0.0, 1.0);
		if (a < 0.006) { discard; }
		ALBEDO = mix(col_mid.rgb * (hdr_energy * 0.48), col_core.rgb * hdr_energy, smoothstep(0.30, 0.74, v));
		ALPHA = a;

	} else if (p_kind == 1) {
		float skew = mix(0.48, -0.45, step(0.5, fract(shape_seed * 3.17)));
		float d_shape = 0.0;
		if (fract(shape_seed * 7.13) < 0.65) {
			d_shape = max(abs(p.x + p.y * skew) * 1.04, abs(p.y) * 1.25);
		} else {
			float px_asym = (p.x > 0.0) ? p.x * 0.98 : -p.x * 1.35;
			d_shape = px_asym + abs(p.y) * 1.15;
		}
		float mask = 1.0 - smoothstep(0.76, 0.86, d_shape);
		if (mask * alpha_mul < 0.02) { discard; }
		float hot_tip = (1.0 - smoothstep(0.22, 0.36, d_shape)) * smoothstep(-0.1, 0.55, p.x);
		vec3 chip_body = (fract(shape_seed * 13.7) < 0.52) ? col_mid.rgb : col_tail.rgb;
		ALBEDO = mix(chip_body * hdr_energy, col_core.rgb * (hdr_energy * 1.65), hot_tip * (1.0 - 0.5 * life_q));
		ALPHA = clamp(mask * alpha_mul, 0.0, 1.0);

	} else if (p_kind == 2) {
		float ast = pow(abs(p.x) + 1e-5, 0.46) + pow(abs(p.y * 1.16) + 1e-5, 0.46);
		float v = (1.0 - smoothstep(0.74, 0.86, ast)) * (1.0 - smoothstep(0.84, 0.98, r));
		if (v * alpha_mul < 0.01) { discard; }
		ALBEDO = mix(col_mid.rgb * (hdr_energy * 0.5), col_core.rgb * hdr_energy, smoothstep(0.25, 0.70, v));
		ALPHA = clamp(v * alpha_mul, 0.0, 1.0);

	} else if (p_kind == 3) {
		float a0 = shape_seed * 6.283;
		float d_poly = -10.0;
		for (int i = 0; i < 5; i++) {
			float ang = a0 + float(i) * 1.2566 + sin(float(i) * 2.3 + shape_seed * 9.0) * 0.28;
			float dist_edge = 0.54 + 0.16 * cos(float(i) * 3.1 + shape_seed * 5.0);
			d_poly = max(d_poly, dot(p, vec2(cos(ang), sin(ang))) - dist_edge);
		}
		float mask = 1.0 - smoothstep(-0.04, 0.04, d_poly);
		if (mask * alpha_mul < 0.04) { discard; }
		float rim_lit = smoothstep(-0.16, -0.03, d_poly) * clamp(dot(normalize(p + vec2(1e-4)), vec2(-0.5, 0.86)), 0.0, 1.0);
		ALBEDO = mix(vec3(0.012, 0.013, 0.022), col_mid.rgb * 2.4, rim_lit * 0.55);
		ALPHA = clamp(mask * alpha_mul, 0.0, 1.0);

	} else if (p_kind == 4) {
		float taper_x = pow(max(1.0 - abs(p.x), 0.0), 1.35);
		float hw = 0.22 * taper_x + 0.01;
		float line_v = pow(max(1.0 - abs(p.y) / hw, 0.0), 1.6) * taper_x;
		float a = clamp(line_v * alpha_mul, 0.0, 1.0);
		if (a < 0.01) { discard; }
		ALBEDO = mix(col_tail.rgb * (hdr_energy * 0.45), col_core.rgb * (hdr_energy * 0.85), smoothstep(0.35, 0.85, line_v));
		ALPHA = a;

	} else if (p_kind == 6) {
		float s_up = clamp((p.x + 1.0) * 0.5, 0.0, 1.0);
		float col_env = pow(s_up + 0.04, 0.30) * pow(max(1.0 - s_up, 0.0), 0.75) * 1.75;
		float v_rib = 0.72 + 0.28 * cos(p.y * 8.5 + shape_seed * 6.28);
		float d_y = abs(p.y) / max(col_env * 0.75, 1e-4);
		float body = pow(max(1.0 - d_y, 0.0), 1.65) * v_rib;
		float base_glow = (1.0 - smoothstep(0.0, 0.32, s_up)) * (1.0 - smoothstep(0.0, 0.55, d_y));
		float fade = (1.0 - smoothstep(0.22, 1.0, life_q)) * (1.0 - smoothstep(0.25, 0.76, s_up));
		float a = clamp(body * fade * alpha_mul * 0.46, 0.0, 0.54);
		if (a < 0.005) { discard; }
		vec3 plume_c = mix(col_mid.rgb, col_tail.rgb, s_up * 0.55);
		ALBEDO = mix(plume_c * hdr_energy, col_core.rgb * (hdr_energy * 2.1), base_glow * (1.0 - life_q));
		ALPHA = a;
	}
}
