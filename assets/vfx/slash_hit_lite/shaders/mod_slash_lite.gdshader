// Universal Modern Slash shader — Modern 3D Anime Action Style (Godot 4.x)
// Combines:
//   1) Calligraphic front brush-head swell (`kissaki`) tapering to a razor 2.2% zanshin outer spine
//   2) Longitudinal stroke temperature gradient + chromatic Iro-Tresu rim + sheer multi-strand silk wake
//   3) Screen-space spatial air refraction with subtle RGB prism dispersion (`hint_screen_texture`)
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled;

group_uniforms Palette;
uniform vec4 stop0_core   : source_color = vec4(1.00, 0.98, 0.90, 1.0);
uniform vec4 stop1_head   : source_color = vec4(1.00, 0.68, 0.22, 1.0);
uniform vec4 stop2_body   : source_color = vec4(0.96, 0.40, 0.52, 1.0);
uniform vec4 stop3_fringe : source_color = vec4(0.88, 0.22, 1.00, 1.0);
uniform float hdr_power : hint_range(0.5, 16.0) = 5.4;
uniform float body_opacity : hint_range(0.0, 1.5) = 0.85;

group_uniforms Refraction;
uniform bool use_refraction = true;
uniform float refract_strength : hint_range(0.0, 0.12) = 0.036;

group_uniforms WipeAndMotion;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float wipe_head : hint_range(0.02, 1.0) = 0.095;
uniform float wipe_tail : hint_range(0.0, 1.0) = 0.12;
uniform float tail_end : hint_range(0.0, 1.2) = 0.24;
uniform float min_span : hint_range(0.01, 1.0) = 0.76;
uniform float follow_spin : hint_range(-3.5, 3.5) = 0.07;
uniform float start_scale : hint_range(0.2, 2.0) = 0.95;
uniform float end_scale : hint_range(0.2, 2.5) = 1.03;
uniform vec3 expand_axes = vec3(1.0, 0.0, 1.0);
uniform int across_mode : hint_range(0, 2) = 0;   // 0 = outer edge (arcs/waves), 1 = centerline (claws/straight), 2 = pointed lance (thrust)
uniform int shape_mode : hint_range(0, 1) = 0;    // 0 = mesh UVs, 1 = lightweight single-quad calligraphic arc (SPRITE_2D)
uniform float fresnel_power : hint_range(0.1, 6.0) = 1.3;   // across_mode 2: how much fins turned edge-on are thinned
uniform float root_taper : hint_range(0.01, 0.6) = 0.24;   // across_mode 2: length (in U) over which the lance root narrows to a point
uniform bool billboard = false;          // SPRITE_2D: lay the local XZ arc flat on the screen (always faces the camera)
uniform float billboard_roll = 0.0;      // SPRITE_2D: on-screen rotation in radians (driven by tilt_deg)
uniform bool flip_dir = false;
uniform bool heavy_mode = false;
uniform float camera_bias = 0.038;

uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D flow_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

varying vec2 v_refract_dir;
varying vec2 v_local;

float ease_out(float x, float p) { return 1.0 - pow(1.0 - clamp(x, 0.0, 1.0), p); }

void vertex() {
	float sc = mix(start_scale, end_scale, ease_out(progress / max(wipe_head * 1.4, 0.08), 3.0));
	float spin = follow_spin * ease_out(progress / max(wipe_head * 1.6, 0.10), 2.0);
	mat3 ry = mat3(vec3(cos(spin), 0.0, -sin(spin)), vec3(0.0, 1.0, 0.0), vec3(sin(spin), 0.0, cos(spin)));
	vec3 v = ry * VERTEX * mix(vec3(1.0), vec3(sc), expand_axes);
	vec3 n = ry * NORMAL;
	v_local = VERTEX.xz;
	if (flip_dir) {
		v.x = -v.x;
		n.x = -n.x;
	}

	vec3 radial_local = normalize(vec3(v.x, 0.0, v.z) + vec3(1e-4));
	vec3 tang_local = vec3(-radial_local.z, 0.0, radial_local.x) * (flip_dir ? -1.0 : 1.0);
	vec3 shock_dir = normalize(radial_local * 0.72 + tang_local * 0.68);
	if (across_mode == 2) {
		// Thrust: the air is shoved outward from the lance axis and forward along the lunge (-Z)
		vec3 radial_ax = normalize(vec3(v.x, v.y, 0.0) + vec3(1e-4));
		shock_dir = normalize(radial_ax * 0.55 + vec3(0.0, 0.0, -0.80));
	}
	vec3 shock_v = (MODELVIEW_MATRIX * vec4(shock_dir, 0.0)).xyz;
	v_refract_dir = length(shock_v.xy) > 1e-4 ? normalize(shock_v.xy) : vec2(0.707, 0.707);

	if (billboard) {
		// Screen-aligned: local X -> screen right, local -Z -> screen up, then roll in the screen plane
		vec3 c = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
		vec3 scl = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		vec2 sxy = vec2(v.x * scl.x, -v.z * scl.z);
		float cr = cos(billboard_roll);
		float sr = sin(billboard_roll);
		sxy = vec2(cr * sxy.x - sr * sxy.y, sr * sxy.x + cr * sxy.y);
		v_refract_dir = length(sxy) > 1e-5 ? normalize(sxy) : vec2(0.707, 0.707);
		VERTEX = c + vec3(sxy, v.y * scl.y);
		NORMAL = vec3(0.0, 0.0, 1.0);
	} else {
		VERTEX = (MODELVIEW_MATRIX * vec4(v, 1.0)).xyz;
		NORMAL = normalize((MODELVIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
	VERTEX += normalize(-VERTEX) * camera_bias * length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	float p = progress;
	vec2 uv0 = UV;
	float inside = 1.0;
	if (shape_mode == 1) {
		// SPRITE_2D: rebuild the calligraphic arc's (along, across) coordinates analytically on one flat quad.
		// Matches slash_modern_arc_180.glb: -6 deg to 186 deg, outer radius 0.86 + 0.18 * sin(pi * u^0.86),
		// band width 0.64, local X squashed by 0.96 and Z stretched by 1.10.
		vec2 q = vec2(v_local.x / 0.96, -v_local.y / 1.10);
		float ang = degrees(atan(q.y, q.x));
		if (ang < -90.0) { ang += 360.0; }
		float u_arc = (ang + 6.0) / 192.0;
		float r_out = 0.86 + 0.18 * sin(3.14159 * pow(clamp(u_arc, 0.0, 1.0), 0.86));
		float v_arc = 1.0 - (r_out - length(q)) / 0.64;
		inside = step(0.0, u_arc) * step(u_arc, 1.0) * step(0.0, v_arc) * step(v_arc, 1.0);
		uv0 = clamp(vec2(u_arc, v_arc), vec2(0.0), vec2(1.0));
	}
	float head = ease_out(p / max(wipe_head, 0.02), 3.0) * 1.004;
	float tp = clamp((p - wipe_tail) / max(1.0 - wipe_tail, 0.05), 0.0, 1.0);
	float tail = pow(tp, 1.45) * tail_end;
	float L = max(head - tail, max(min_span * min(head, 1.0), 1e-3));
	float s = clamp((uv0.x - tail) / L, 0.0, 1.0);
	float span_vis = smoothstep(0.0, 0.008, head - uv0.x) * smoothstep(0.0, 0.04, (uv0.x - tail) / L) * inside;

	float d_raw;
	float facing = 1.0;
	if (across_mode == 0) {
		d_raw = 1.0 - uv0.y;
	} else if (across_mode == 1) {
		d_raw = clamp(0.042 + abs(uv0.y - 0.5) * 1.85, 0.0, 1.0);
	} else {
		// Thrust lance (thrust_cone_lance.glb = crossed fins, V = 0.5 on the lance axis, 0 / 1 at the fin edges).
		// The hot spine follows the axis; the root (U -> 0) is pinched so both ends read as sharp points.
		float axis_d = abs(uv0.y - 0.5) * 2.0;
		float root_w = mix(0.18, 1.0, smoothstep(0.0, root_taper, uv0.x));
		// The lance is only ~0.25 x reach wide, so the arc mask's 4% spine would be sub-pixel: widen it with a power curve
		float d_lin = 0.042 + pow(axis_d / root_w, 2.2) * 0.958;
		span_vis *= step(d_lin, 0.999) * smoothstep(0.0, 0.05, uv0.x);
		d_raw = clamp(d_lin, 0.0, 1.0);
		// Fins turned edge-on to the camera only keep their spine (no flat white slab)
		facing = mix(0.35, 1.0, pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.0 / max(fresnel_power, 0.1)));
	}
	vec4 m = texture(mask_tex, vec2(s, d_raw));

	vec4 fl1 = texture(flow_tex, vec2(s * 2.4 - p * 2.7, d_raw * 2.1));
	vec4 fl2 = texture(flow_tex, vec2(s * 1.2 - p * 1.4 + 0.37, d_raw * 1.1 - s * 0.25));
	float brush_silk = 0.60 * fl1.g + 0.40 * fl2.r;

	float veil_fade = (1.0 - smoothstep(0.14, 0.76, p)) * (0.45 + 0.55 * smoothstep(0.04, 0.68, s));
	float sheer_veil = m.g * (0.46 + 0.78 * brush_silk) * span_vis * veil_fade * facing;

	float head_pinch = mix(1.0, 0.22, smoothstep(0.16, 0.58, p));
	float wire_pinch = max(1.0 - smoothstep(0.38, 0.98, p), 0.004);
	float d_core_uv = clamp(0.042 + (d_raw - 0.042) / (head_pinch * wire_pinch), 0.0, 1.0);
	float hot_core = texture(mask_tex, vec2(s, d_core_uv)).r * span_vis * (1.0 - smoothstep(0.90, 1.0, p));
	float fringe_mask = m.a * span_vis * (1.0 - smoothstep(0.18, 0.78, p)) * facing;

	float head_zone = smoothstep(0.54, 0.86, s);
	float mid_shoulder = sin(3.14159 * clamp((s - 0.15) / 0.72, 0.0, 1.0));
	float radial_in = clamp((d_raw - 0.042) / 0.48, 0.0, 1.0);

	vec3 wake_hue = mix(stop2_body.rgb, stop3_fringe.rgb, (1.0 - radial_in) * mid_shoulder * 0.68);
	wake_hue = mix(wake_hue, stop1_head.rgb, head_zone * (1.0 - radial_in * 0.55));
	vec3 add_silk = wake_hue * (sheer_veil * (1.55 * body_opacity)) + stop3_fringe.rgb * (fringe_mask * 1.45);

	float birth = 1.0 - smoothstep(0.0, 0.08, p);
	float core_hdr = hdr_power * (0.68 + 0.52 * head_zone) * (1.0 + 0.40 * birth) * (1.0 - 0.48 * smoothstep(0.55, 1.0, p));
	vec3 collar_col = mix(stop3_fringe.rgb, stop1_head.rgb, smoothstep(0.38, 0.78, s)) * max(hdr_power * 0.48, 1.2);
	vec3 core_col = mix(collar_col, stop0_core.rgb * core_hdr, smoothstep(0.16, 0.64, hot_core));

	float dist_amt = 0.0;
	vec3 base_layer = add_silk;
	if (use_refraction && refract_strength > 0.0005) {
		float dist_fade = 1.0 - smoothstep(0.08, 0.88, p);
		float shock_lip = exp(-pow((d_raw - 0.052) / 0.052, 2.0));
		float ripple = sin((uv0.x * 17.0 - p * 25.0) + fl1.b * 4.2) * 0.32 + (fl2.b - 0.35);
		dist_amt = m.b * span_vis * dist_fade * (0.55 + 0.65 * shock_lip + 0.32 * ripple);
		vec2 uv_off = v_refract_dir * (dist_amt * refract_strength);
		vec3 bg_r = textureLod(screen_tex, clamp(SCREEN_UV + uv_off * 0.72, vec2(0.001), vec2(0.999)), 0.0).rgb;
		vec3 bg_g = textureLod(screen_tex, clamp(SCREEN_UV + uv_off * 1.00, vec2(0.001), vec2(0.999)), 0.0).rgb;
		vec3 bg_b = textureLod(screen_tex, clamp(SCREEN_UV + uv_off * 1.32, vec2(0.001), vec2(0.999)), 0.0).rgb;
		vec3 refracted_bg = vec3(bg_r.r, bg_g.g, bg_b.b);
		vec3 bg_glazed = refracted_bg * mix(vec3(1.0), mix(vec3(0.42), stop2_body.rgb * 0.65, 0.55), clamp(sheer_veil * 0.45, 0.0, 0.38));
		base_layer = bg_glazed + add_silk;
	}

	vec3 composed = mix(base_layer, core_col, smoothstep(0.06, 0.44, hot_core));

	if (heavy_mode) {
		float jag = abs((d_raw - 0.078) + (fl1.r - 0.5) * 0.020);
		float blk_slit = (1.0 - smoothstep(0.003, 0.011, jag)) * smoothstep(0.22, 0.40, s) * smoothstep(0.94, 0.78, s) * (1.0 - smoothstep(0.30, 0.68, p));
		composed = mix(composed, vec3(0.010, 0.010, 0.018), blk_slit * 0.88);
	}

	float master_alpha = clamp(max(max(dist_amt * 2.6, sheer_veil * 2.2), max(fringe_mask * 2.0, hot_core * 2.5)), 0.0, 1.0);
	if (master_alpha < 0.004) { discard; }

	ALBEDO = composed;
	ALPHA = master_alpha;
}
