// Impact Lite shader — 3D shockwave ring + directional 4x4 Hit Star in fixed Physical three-band cel shading (Godot 4.x)
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled;

const vec3 CORE_COLOR = vec3(1.0, 1.0, 1.0);
const vec3 MID_COLOR  = vec3(1.0, 0.95, 0.82);
const vec3 EDGE_COLOR = vec3(0.90, 0.74, 0.45);

uniform bool is_star = false;
uniform bool billboard = false;
uniform sampler2D star_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float roll = 0.0;
uniform float emission_energy : hint_range(0.0, 8.0) = 1.0;

void vertex() {
	float s = 1.0;
	if (!is_star) {
		float e = 1.0 - pow(1.0 - clamp(progress / 0.85, 0.0, 1.0), 3.0);
		s = mix(0.30, 1.70, e);
	}
	mat3 ry = mat3(vec3(cos(roll), 0.0, -sin(roll)), vec3(0.0, 1.0, 0.0), vec3(sin(roll), 0.0, cos(roll)));
	vec3 v = (ry * VERTEX) * s;
	vec3 n = ry * NORMAL;
	float sc_len = length(MODEL_MATRIX[0].xyz);
	if (billboard || is_star) {
		vec3 sc = vec3(sc_len, length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		vec3 c = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
		VERTEX = c + vec3(v.x * sc.x, -v.z * sc.z, v.y * sc.y);
		NORMAL = normalize(vec3(n.x, -n.z, n.y));
	} else {
		VERTEX = (MODELVIEW_MATRIX * vec4(v, 1.0)).xyz;
		NORMAL = normalize(MODELVIEW_NORMAL_MATRIX * n);
	}
	float bias = is_star ? 0.45 : 0.03;
	VERTEX += normalize(-VERTEX) * bias * sc_len;
}

void fragment() {
	float p = progress;
	float i;
	float core_th;
	float mid_th;
	float edge_th;

	if (is_star) {
		int f = clamp(int(floor(p * 16.0)), 0, 15);
		vec2 cell = vec2(float(f % 4), float(f / 4));
		vec4 t = texture(star_tex, (cell + clamp(UV, 0.002, 0.998)) / 4.0);
		i = t.r * t.a;
		core_th = 0.93;
		mid_th = 0.72;
		edge_th = 0.22;
	} else {
		float thin = 0.85 * p;
		float v = clamp((UV.y - thin) / max(1.0 - thin, 1e-3), 0.0, 1.0);
		i = pow(v, 1.6) * step(thin, UV.y);
		float n = texture(noise_tex, UV * vec2(3.0, 0.5) + vec2(0.2, -0.4) * p).r;
		i *= 0.75 + 0.50 * n;
		i += 0.30 * (1.0 - smoothstep(0.0, 0.12, p)) * step(0.001, i);
		float d = clamp((p - 0.30) / 0.70, 0.0, 1.0);
		i = i * (1.0 - d) + (n - 1.0) * d * 0.90;
		core_th = 0.74;
		mid_th = 0.46;
		edge_th = 0.20;
	}

	float aa = fwidth(i) * 0.75 + 1e-4;
	float a_edge = smoothstep(edge_th - aa, edge_th + aa, i);
	if (a_edge < 0.003) {
		discard;
	}
	float a_mid  = smoothstep(mid_th - aa, mid_th + aa, i);
	float a_core = smoothstep(core_th - aa, core_th + aa, i);
	vec3 col = mix(EDGE_COLOR, MID_COLOR, a_mid);
	col = mix(col, CORE_COLOR, a_core);
	ALBEDO = col * emission_energy;
	ALPHA = a_edge;
}
