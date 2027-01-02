shader_type spatial;
render_mode depth_draw_always, cull_back, fog_disabled, shadows_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D relief_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D steel_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rune_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float reveal = 1.0;
uniform float reveal_edge = 0.0;
uniform float dissolve = 0.0;
uniform float dissolve_raw = 0.0;
uniform float impact_flash = 0.0;
uniform float rune_mult = 1.65;
uniform float rune_fill = 1.0;
uniform float blade_edge_flash = 0.0;
uniform float inner_glow = 0.0;
uniform float seed = 0.0;
uniform float sword_half_w = 0.76;
uniform vec3 key_dir = vec3(-0.483, 0.825, -0.296);
uniform float ground_y = 0.0;


varying vec3 v_local_n;
varying vec3 v_local_pos;
varying float v_world_y;

void vertex() {
	v_local_pos = VERTEX;
	v_local_n = NORMAL;
	v_world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float edge_g = COLOR.g;
	float part_b = COLOR.b;
	float executioner = step(1.0, sword_half_w);
	float length_m = mix(5.0, 9.0, executioner);
	// Project the moving cut onto a plane through the long axis. All layers
	// along a camera ray cross it together, including inset metalwork.
	float rev_lim = reveal;
	float r_eff = 0.0;
	float dis_band = 0.0;
	if (reveal < 0.9999 || dissolve > 0.0001) {
		vec3 ray = transpose(mat3(VIEW_MATRIX * MODEL_MATRIX)) * VIEW;
		float side = dot(ray.xz, ray.xz);
		vec3 plane = v_local_pos - ray * dot(ray.xz, v_local_pos.xz) / max(side, 0.25);
		float order = 1.0 - plane.y / length_m;
		float width = length(plane.xz) / sword_half_w;
		float wing = clamp((width - 0.25) * 1.50, 0.0, 1.0);
		float zone = smoothstep(0.07, 0.12, order) * (1.0 - smoothstep(0.36, 0.46, order));
		float slant = executioner * plane.x * 0.086 * smoothstep(0.34, 0.46, order)
			* (1.0 - smoothstep(0.84, 1.0, order));
		r_eff = mix(order, 0.235 + wing * 0.091, wing * zone) + slant;
		float erase = mix(order, 0.23 - wing * 0.116, wing * zone);

		// Horizontal-only jagged noise along blade width (6..10% of sword length peak-to-peak).
		// Tapered at blade edges, crossguard wings, and ground entry so zero fragments ever detach.
		float nx = plane.x / max(sword_half_w, 0.25);
		float edge_taper = 1.0 - smoothstep(0.52, 0.92, abs(nx));
		float jag_n = sin(nx * 6.5 + seed * 4.1) * 0.52
			+ sin(nx * 14.0 - seed * 7.3) * 0.34
			+ sin(nx * 23.0 + seed * 11.7) * 0.14;
		float guard_quiet = 1.0 - smoothstep(0.04, 0.10, order) * (1.0 - smoothstep(0.44, 0.56, order)) * smoothstep(0.0, 0.30, wing);
		float ground_quiet = 1.0 - smoothstep(0.66, 0.80, dissolve_raw);
		float jag_amp = 0.044 * smoothstep(0.0, 0.08, dissolve_raw) * ground_quiet * guard_quiet * (0.08 + 0.92 * edge_taper);
		float erase_j = erase + jag_n * jag_amp;

		if (r_eff > rev_lim || erase_j < dissolve) {
			discard;
		}
		if (dissolve > 0.0001) {
			float dist_cut = erase_j - dissolve;
			float band_w = 0.068;
			float core_burn = 1.0 - smoothstep(0.0, band_w * 0.42, dist_cut);
			float outer_burn = 1.0 - smoothstep(0.0, band_w, dist_cut);
			float ember_var = 0.72 + 0.28 * sin(nx * 31.0 + plane.y * 14.0 + seed * 5.3);
			dis_band = (outer_burn * 0.58 + core_burn * 0.95) * ember_var * smoothstep(0.0, 0.05, dissolve_raw);
		}
	}
	vec2 uv = vec2(0.5 * (executioner + 0.5 + v_local_pos.x / (0.36 * length_m)), UV.x);
	vec3 surface = texture(steel_map, uv).rgb;
	vec2 slope = texture(relief_map, uv).xy * 2.0 - 1.0;

	// Three spaced lozenges and a short inlaid shaft on the narrower blades.
	float rune_raw = texture(rune_map, uv).r;
	float rune_halo_raw = smoothstep(0.05, 0.55, rune_raw);
	if (executioner < 0.5) {
		vec2 q = vec2(abs(v_local_pos.x), v_local_pos.y - 2.14);
		float y = abs(mod(q.y + 0.27, 0.54) - 0.27);
		float stroke = abs(q.x + 0.48 * y - 0.086);
		float finial = length(vec2(q.x, max(0.0, abs(q.y) - 0.95)));
		float glyph = abs(q.y) < 0.78 ? stroke : finial;
		rune_raw = 1.0 - smoothstep(0.014, 0.042, glyph);
		rune_halo_raw = 1.0 - smoothstep(0.020, 0.088, glyph);
	}
	float face_mask = (1.0 - step(0.2, part_b)) * step(0.45, abs(v_local_n.z));
	float rune = rune_raw * face_mask;
	float rune_halo = rune_halo_raw * face_mask;

	float blade = 1.0 - step(0.2, part_b);
	float wrap = step(0.8, part_b) * step(v_local_pos.y, mix(4.72, 8.26, executioner));
	float guard = (1.0 - blade) * (1.0 - wrap);

	// Shader-owned key light (scene lights do not decide which facet is bright)
	vec3 n_geo_w = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float key_side = dot(n_geo_w, normalize(key_dir));
	float key_lit = smoothstep(0.0, 0.60, key_side);

	// Dampen harsh micro-slope noise on crossguard to eliminate thin black-and-white stripes
	vec3 perturb = mat3(VIEW_MATRIX * MODEL_MATRIX) * vec3(slope, 0.0);
	float norm_amt = mix(0.82, 0.30, guard) * abs(v_local_n.z) * mix(1.0, 0.35, blade);
	// Subtle broad forged-steel face curvature gradient on executioner flat blade
	vec3 grad_n = vec3(0.0);
	if (executioner > 0.5 && blade > 0.5) {
		float hy = clamp(v_local_pos.y / 6.2, 0.0, 1.0) - 0.5;
		float hx = clamp(v_local_pos.x / 0.80, -1.0, 1.0);
		grad_n = 0.4 * mat3(VIEW_MATRIX * MODEL_MATRIX) * vec3(hx * 0.055 + 0.035 * sin(9.0 * hy), hy * 0.105 + 0.068 * sin(hy * 11.0 - hx), 0.0);
	}
	NORMAL = normalize(NORMAL + perturb * norm_amt + grad_n);

	// 3-tier value & roughness separation (>= 4x contrast between dark forged body and bright silver edges)
	float edge = smoothstep(0.46, 0.90, edge_g) * blade;
	float wear = max(edge, surface.g * 0.80);
	float guard_ridge = guard * smoothstep(0.44, 0.88, max(edge_g, surface.g * 0.75));
	float ao = surface.r;
	float grain = surface.b - 0.5;

	float ao_eff = max(ao, 0.24 + 0.22 * guard);
	float card = 0.5 + 0.5 * cos(2.1 * v_local_pos.y - 1.4 * v_local_pos.x);

	// Dark forged steel bodies (0.07..0.13) vs bright machined silver cutting edges (0.62..0.76) -> >=4x contrast
	vec3 body_blade = vec3(0.072, 0.086, 0.118);
	vec3 body_guard = vec3(0.075, 0.082, 0.106);
	vec3 body_wrap = vec3(0.102, 0.070, 0.090);
	vec3 body = mix(body_blade, body_guard, guard);
	body = mix(body, body_wrap, wrap);

	// Outer sword: dark steel core vs bright silver machined edges
	float side_x = smoothstep(-0.35, 0.35, v_local_pos.x / max(sword_half_w, 0.25));
	vec3 out_cool = mix(vec3(0.062, 0.086, 0.132), body, side_x * 0.72 + 0.28);
	float out_edge_w = smoothstep(0.38, 0.88, edge_g + side_x * 0.10) * blade;
	vec3 steel_out = mix(out_cool, vec3(0.19, 0.23, 0.30), wear * 0.42);
	steel_out = mix(steel_out, vec3(0.64, 0.71, 0.80), out_edge_w * 0.94 * mix(0.20, 1.0, key_lit));
	steel_out = mix(steel_out, vec3(0.25, 0.29, 0.36), guard_ridge * 0.48);

	// Executioner sword: dark forged core vs bright silver cutting edges
	float ex_grad = clamp(0.84 + 0.26 * (v_local_pos.y / 7.5) + 0.12 * (v_local_pos.x / 1.4), 0.76, 1.16);
	vec3 body_ex = mix(body * 0.76 * ex_grad, body, wrap);
	float groove = (1.0 - smoothstep(0.18, 0.58, ao_eff)) * blade;
	body_ex = mix(body_ex, vec3(0.038, 0.045, 0.065), groove * 0.60);

	float bevel = smoothstep(0.54, 0.96, edge_g) * blade;
	float glint = clamp(0.56 + 0.36 * v_local_n.x + 0.28 * card, 0.28, 1.0);
	float ex_edge = bevel * glint;
	body_ex *= 0.88 + 0.48 * card * blade;
	float ex_flat_wear = surface.g * blade * 0.26;
	vec3 steel_ex = mix(body_ex, vec3(0.20, 0.24, 0.31), ex_flat_wear);
	steel_ex = mix(steel_ex, vec3(0.68, 0.75, 0.84), ex_edge * 0.96 * mix(0.20, 1.0, key_lit));
	steel_ex = mix(steel_ex, vec3(0.28, 0.32, 0.40), guard_ridge * 0.50);

	vec3 steel = mix(steel_out, steel_ex, executioner);
	steel = mix(steel, vec3(0.17, 0.16, 0.26), guard * 0.18 * (1.0 - guard_ridge));

	// Facet value split by the key light, darker blade tip third, brighter guard top
	float blade_len = mix(3.5, 6.2, executioner);
	float tip_dark = mix(0.6, 1.0, smoothstep(0.0, 0.36 * blade_len, v_local_pos.y));
	float guard_top = mix(1.0, 1.8, smoothstep(0.35, 0.85, n_geo_w.y));
	float flat_face = blade * step(0.45, abs(v_local_n.z));
	float key_body = mix(key_lit, key_lit * key_lit, flat_face);
	float facet = mix(mix(0.035, 1.15, key_body) * tip_dark, mix(0.06, 1.08, key_lit) * guard_top, guard);
	facet = mix(facet, mix(0.32, 1.0, key_lit), wrap);
	ALBEDO = steel * (0.52 + 0.48 * ao_eff) * (1.0 + 0.20 * grain) * facet;
	if (OUTPUT_IS_SRGB) {
		ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
	}
	METALLIC = mix(mix(0.90, 0.93, executioner), 0.38, wrap);
	SPECULAR = mix(0.02, 0.50, key_lit);

	// Roughness in brief target ranges:
	// Blade: 0.22..0.35 / Guard: 0.50..0.65 / Wrap: >= 0.80
	float r_blade_out = clamp(mix(0.33, 0.22, out_edge_w) - side_x * 0.015 + grain * 0.04 + (1.0 - ao_eff) * 0.04, 0.22, 0.35);
	float r_blade_ex  = clamp(mix(0.34 - 0.05 * card, 0.225, ex_edge) + groove * 0.05 + grain * 0.04, 0.22, 0.35);
	float r_blade = mix(r_blade_out, r_blade_ex, executioner);
	float r_guard = clamp(mix(0.62, 0.51, guard_ridge) + grain * 0.04 + (1.0 - ao_eff) * 0.03, 0.50, 0.65);
	float r_wrap  = clamp(0.84 + grain * 0.06, 0.80, 0.92);
	ROUGHNESS = mix(mix(r_blade, r_guard, guard), r_wrap, wrap);

	AO = ao_eff * mix(0.28, 1.0, key_lit);
	AO_LIGHT_AFFECT = 0.55;

	// ---- Environment-independent metallic highlights inside shader (4-D) ----
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// 1. Viewing-angle rim light (cool blue-white, strength 0.25..0.60 on steel)
	float fresnel = pow(1.0 - ndotv, 2.8);
	float rim_mask = mix(0.90, 0.52, guard) * (1.0 - 0.90 * wrap);
	float rim_str = (0.28 + 0.32 * max(edge, ex_edge)) * fresnel * rim_mask;
	rim_str *= mix(0.18, 1.0, smoothstep(-0.25, 0.45, key_side));

	// 2. Narrow bright sheen band running along blade length, moving with view angle
	vec3 refl_view = reflect(-normalize(VIEW), normalize(NORMAL));
	vec3 refl_loc = normalize(transpose(mat3(VIEW_MATRIX * MODEL_MATRIX)) * refl_view);
	float sheen_coord = refl_loc.x * 0.82 + refl_loc.z * 0.38 + (v_local_pos.x / max(sword_half_w, 0.25)) * 0.34
		+ 0.09 * sin(v_local_pos.y * 0.55);
	float sheen_band = exp(-pow(abs((sheen_coord - 0.22) / 0.13), 2.0)) * blade * (0.45 + 0.55 * ao_eff);
	float sheen_edge = exp(-pow(abs((sheen_coord + 0.42) / 0.10), 2.0)) * max(out_edge_w, ex_edge);

	// Edge bright flash on executioner impact (4-A)
	float edge_hi = max(out_edge_w, ex_edge);
	vec3 steel_sheen = vec3(0.66, 0.78, 0.98) * (rim_str + (sheen_band * 0.30 + sheen_edge * 0.34) * mix(0.25, 1.0, key_lit))
		+ vec3(0.84, 0.76, 1.0) * (edge_hi * blade_edge_flash * 1.45);

	float rev_band = 0.0;
	if (reveal_edge > 0.001 && rev_lim < 1.01) {
		float edge_d = max(rev_lim - r_eff, 0.0);
		rev_band = (1.0 - smoothstep(0.0, 0.036, edge_d)) * reveal_edge;
	}

	// ---- Rune emission: lavender core + vivid purple halo, with bottom-to-top charge (4-D & 4-E) ----
	float y_norm = clamp(v_local_pos.y / (length_m * 0.76), 0.0, 1.0);
	float charge_mask = 1.0;
	float charge_front = 0.0;
	if (rune_fill < 0.999) {
		charge_mask = mix(0.28, 1.0, 1.0 - smoothstep(rune_fill - 0.08, rune_fill + 0.06, y_norm));
		charge_front = exp(-pow(abs((y_norm - rune_fill) / 0.09), 2.0)) * smoothstep(0.01, 0.12, rune_fill);
	}
	float mult_eff = rune_mult * charge_mask + charge_front * 1.45;
	float rune_core = smoothstep(0.45, 0.90, rune);
	vec3 col_purple = vec3(0.48, 0.135, 0.98);
	vec3 col_lav = vec3(0.92, 0.84, 1.0);
	float hot_mix = clamp(0.20 + 0.52 * rune_core + 0.14 * clamp(rune_mult - 1.5, 0.0, 3.0) * rune_core, 0.0, 0.84);
	vec3 rune_col = mix(col_purple * 1.85, col_lav * 1.40, hot_mix);
	float base_gain = mix(1.18, 1.32, executioner);
	vec3 rune_em = rune * mult_eff * rune_col * base_gain
		+ max(rune_halo - rune * 0.7, 0.0) * mult_eff * col_purple * 1.35;
	// Soft cap per channel so high impact_flash stays electric lavender-violet, never pure white blowout
	rune_em = rune_em / (vec3(1.0) + rune_em * vec3(0.10, 0.24, 0.05));

	// Burning dissolve edge (lavender core + purple outer at ~3x rune brightness)
	vec3 dis_col = mix(col_purple * 2.8, col_lav * 2.5, clamp(dis_band * 0.75, 0.0, 1.0));
	vec3 dis_em = dis_col * dis_band;

	// Subtle cool bounce on lower guard and cutting edge
	float reflected = (out_edge_w * (1.0 - executioner) * (0.04 + 0.10 * side_x) * mix(0.25, 1.0, key_lit)
		+ guard * (0.015 + 0.03 * (guard_top - 1.0) / 0.8) + wrap * 0.008) * tip_dark;

	// Key-lit facet glow (lit bevel reads bright, the far bevel stays dark), thin lit ridge line, purple floor bounce
	float ridge_x = mix(0.088, 0.155, executioner);
	float ridge = (1.0 - smoothstep(0.004, 0.016, abs(abs(v_local_pos.x) - ridge_x))) * blade * step(0.45, abs(v_local_n.z));
	vec3 key_em = vec3(0.60, 0.68, 0.80) * (blade * 0.24 * mix(1.0, 0.40, flat_face) * key_lit * key_lit * key_lit * tip_dark + ridge * 0.22 * key_lit);
	key_em += vec3(0.70, 0.78, 0.90) * edge_hi * 0.30 * key_lit * key_lit;
	float tip_glow = 1.0 - smoothstep(0.0, 0.38, v_local_pos.y / length_m);
	float floor_near = 1.0 - smoothstep(0.0, 2.5, v_world_y - ground_y);
	float low_blade = tip_glow * 0.60 * blade + floor_near * 0.40 * (blade + guard * 0.5);
	vec3 bounce_em = col_purple * 0.13 * low_blade * mix(1.0, 0.75, key_lit);

	vec3 soft_em = steel_sheen + key_em + bounce_em + reflected * vec3(0.68, 0.82, 1.0);
	if (OUTPUT_IS_SRGB) {
		soft_em = mix(soft_em * 12.92, 1.055 * pow(max(soft_em, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), soft_em));
	}
	EMISSION = rune_em + dis_em + soft_em
		+ rev_band * vec3(0.92, 0.34, 2.8);
	if (inner_glow > 0.0) {
		float core_x = 1.0 - smoothstep(0.08, 0.60, abs(v_local_pos.x) / max(sword_half_w, 0.25));
		float yl = v_local_pos.y / length_m;
		float core_y = smoothstep(0.10, 0.32, yl) * (1.0 - smoothstep(0.78, 0.96, yl));
		EMISSION += mix(col_purple * 1.60, col_lav * 1.05, 0.18 * core_x)
			* (inner_glow * executioner * blade * core_x * core_y * (0.60 + 0.40 * rune_halo));
	}
}
