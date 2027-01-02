// Smooth C2 Parabolic Hairline Spark Ribbon (for blade-wake & optional floor-scrape sparks)
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled;

uniform vec4 col_head : source_color = vec4(1.00, 0.96, 0.82, 1.0);
uniform vec4 col_tail : source_color = vec4(1.00, 0.42, 0.12, 1.0);
uniform vec3 p0 = vec3(0.0, 0.5, 0.0);
uniform vec3 v0 = vec3(8.0, 2.0, -4.0);
uniform float cur_t = 0.0;
uniform float trail_span = 0.11;
uniform float drag_k = 3.4;
uniform float grav = 8.0;
uniform float floor_y = -999.0;     // floor plane constant: dot(point_on_floor, floor_n). Used when use_floor (or legacy floor_y >= -500)
uniform vec3 floor_n = vec3(0.0, 1.0, 0.0);   // floor plane normal (tilted for slopes)
uniform bool use_floor = false;
uniform float ribbon_width = 0.016;
uniform float hdr_energy = 3.4;
uniform float alpha_mul = 1.0;

vec3 eval_pos(float t) {
	float tc = max(t, 0.0);
	float d = (1.0 - exp(-drag_k * tc)) / drag_k;
	vec3 p = p0 + v0 * d + vec3(0.0, -0.5 * grav * tc * tc, 0.0);
	if (use_floor || floor_y > -500.0) {
		float h = dot(p, floor_n) - (floor_y + 0.02);
		if (h < 0.0) {
			p -= floor_n * h;
		}
	}
	return p;
}

void vertex() {
	float span_eff = min(max(cur_t, 0.004), trail_span);
	float t_here = max(cur_t - UV.x * span_eff, 0.0);
	float dt_eps = max(span_eff * 0.08, 0.002);
	vec3 w_here = eval_pos(t_here);
	vec3 w_ahead = eval_pos(t_here + dt_eps);
	vec3 w_behind = eval_pos(max(t_here - dt_eps, 0.0));

	vec3 v_here = (VIEW_MATRIX * vec4(w_here, 1.0)).xyz;
	vec3 v_tan = (VIEW_MATRIX * vec4(w_ahead - w_behind, 0.0)).xyz;
	vec2 dir2 = length(v_tan.xy) > 1e-5 ? normalize(v_tan.xy) : vec2(1.0, 0.0);
	vec2 nrm2 = vec2(-dir2.y, dir2.x);

	float taper = pow(clamp(UV.x / 0.08, 0.0, 1.0), 0.55) * pow(clamp(1.0 - UV.x, 0.0, 1.0), 0.75);
	float side = (UV.y - 0.5) * 2.0;
	VERTEX = v_here + vec3(nrm2 * (side * ribbon_width * 0.5 * taper), 0.0) + normalize(-v_here) * 0.06;
}

void fragment() {
	float core_line = 1.0 - abs(UV.y * 2.0 - 1.0);
	float sharp = smoothstep(0.08, 0.72, core_line);
	float along = pow(clamp(1.0 - UV.x, 0.0, 1.0), 0.80);
	float a = clamp(sharp * along * alpha_mul, 0.0, 1.0);
	if (a < 0.01) { discard; }

	float tip_hot = (1.0 - smoothstep(0.0, 0.22, UV.x)) * smoothstep(0.45, 0.90, core_line);
	ALBEDO = mix(col_tail.rgb * hdr_energy, col_head.rgb * (hdr_energy * 1.65), tip_hot);
	ALPHA = a;
}
