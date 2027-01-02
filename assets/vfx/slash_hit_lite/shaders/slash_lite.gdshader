// Slash Lite shader — 180-degree 3D crescent slash in fixed Physical three-band cel shading (Godot 4.x)
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled;

const vec3 CORE_COLOR = vec3(1.0, 1.0, 1.0);
const vec3 MID_COLOR  = vec3(1.0, 0.95, 0.82);
const vec3 EDGE_COLOR = vec3(0.90, 0.74, 0.45);
const float CORE_THRESHOLD = 0.80;
const float MID_THRESHOLD  = 0.48;
const float EDGE_THRESHOLD = 0.18;

const float WIPE_HEAD = 0.26;
const float HEAD_POWER = 2.6;
const float WIPE_TAIL = 0.16;
const float TAIL_POWER = 1.5;
const float TAIL_END = 0.28;
const float MIN_SPAN = 0.82;
const float HEAD_SOFT = 0.003;
const float HEAD_GLOW = 0.12;
const float HEAD_GLOW_LEN = 0.10;
const float FOLLOW_SPIN = 0.10;
const float START_SCALE = 0.90;
const float END_SCALE = 1.04;
const float EXPAND_TIME = 0.6;
const float EXPAND_POWER = 3.0;
const vec2 NOISE_SCALE = vec2(3.0, 1.0);
const vec2 NOISE_SCROLL = vec2(-0.6, 0.0);
const float DISSOLVE_START = 0.40;
const float EROSION_STRENGTH = 0.90;
const float DISSOLVE_EDGE_BIAS = 0.94;
const float FLASH_BOOST = 0.20;
const float FLASH_TIME = 0.07;
const float CAMERA_BIAS = 0.04;

uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform bool flip_dir = false;
uniform float emission_energy : hint_range(0.0, 8.0) = 1.0;

float ease_out(float x, float p) { return 1.0 - pow(1.0 - clamp(x, 0.0, 1.0), p); }

void vertex() {
	float e = ease_out(progress / EXPAND_TIME, EXPAND_POWER);
	float s = mix(START_SCALE, END_SCALE, e);
	float ang = FOLLOW_SPIN * ease_out(progress / WIPE_HEAD, 2.0);
	mat3 ry = mat3(vec3(cos(ang), 0.0, -sin(ang)), vec3(0.0, 1.0, 0.0), vec3(sin(ang), 0.0, cos(ang)));
	vec3 v = ry * VERTEX;
	v *= vec3(s, 1.0, s);
	vec3 n = ry * NORMAL;
	if (flip_dir) {
		v.x = -v.x;
		n.x = -n.x;
	}
	VERTEX = (MODELVIEW_MATRIX * vec4(v, 1.0)).xyz;
	NORMAL = normalize(MODELVIEW_NORMAL_MATRIX * n);
	VERTEX += normalize(-VERTEX) * CAMERA_BIAS * length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	float p = progress;
	float n = texture(noise_tex, UV * NOISE_SCALE + NOISE_SCROLL * p).r;

	float head = ease_out(p / WIPE_HEAD, HEAD_POWER) * (1.0 + HEAD_SOFT);
	float tp = clamp((p - WIPE_TAIL) / (1.0 - WIPE_TAIL), 0.0, 1.0);
	float tail = pow(tp, TAIL_POWER) * TAIL_END;
	float s = (UV.x - tail) / max(head - tail, max(MIN_SPAN * min(head, 1.0), 1e-3));
	float a = clamp(UV.y, 0.0, 1.0);

	vec4 t = texture(mask_tex, vec2(clamp(s, 0.0, 1.0), 1.0 - a));
	float i = t.r * t.a;
	i += HEAD_GLOW * (1.0 - smoothstep(0.0, HEAD_GLOW_LEN, head - UV.x)) * a * smoothstep(0.02, 0.15, i);
	i *= smoothstep(0.0, HEAD_SOFT, head - UV.x) * step(0.0, s);
	i += FLASH_BOOST * (1.0 - smoothstep(0.0, FLASH_TIME, p)) * step(0.001, i);

	float d = clamp((p - DISSOLVE_START) / (1.0 - DISSOLVE_START), 0.0, 1.0);
	if (d > 0.0) {
		float u_min = clamp(tail, 0.0, 0.98);
		float u_max = clamp(head, u_min + 1e-3, 1.0);
		float u_span = clamp((UV.x - u_min) / max(u_max - u_min, 1e-3), 0.0, 1.0);
		float u_lo = mix(0.0, 0.28, d);
		float u_hi = mix(1.0, 0.96, d * d);
		float u_t = clamp((u_span - u_lo) / max(u_hi - u_lo, 1e-3), 0.0, 1.0);
		float spindle = sin(3.14159265 * pow(u_t, 1.35));
		float w = 0.24 * pow(max(1.0 - d * 0.92, 0.0), 1.15) * spindle;
		float r_dist = 1.0 - a;
		float peak_i = mix(0.76, 0.15, pow(d, 1.35)) * smoothstep(0.0, 0.03, spindle);
		float i_trace = clamp(1.0 - r_dist / max(w, 1e-4), 0.0, 1.0) * peak_i;
		float i_orig = i * (1.0 - d) + (a - 1.0) * d * EROSION_STRENGTH;
		i = mix(i_orig, i_trace, smoothstep(0.06, 0.46, d));
	}

	float aa = clamp(fwidth(i) * 1.15, 1e-4, EDGE_THRESHOLD * 0.55);
	float a_edge = smoothstep(EDGE_THRESHOLD - aa, EDGE_THRESHOLD + aa, i);
	if (a_edge < 0.003) {
		discard;
	}
	float a_mid  = smoothstep(MID_THRESHOLD - aa, MID_THRESHOLD + aa, i);
	float a_core = smoothstep(CORE_THRESHOLD - aa, CORE_THRESHOLD + aa, i);
	vec3 col = mix(EDGE_COLOR, MID_COLOR, a_mid);
	col = mix(col, CORE_COLOR, a_core);
	ALBEDO = col * emission_energy;
	ALPHA = a_edge;
}
