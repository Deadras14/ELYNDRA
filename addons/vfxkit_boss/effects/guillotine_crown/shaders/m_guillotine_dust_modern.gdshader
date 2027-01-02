shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// Low ground-creeping dust puffs (MultiMesh)
// INSTANCE_CUSTOM: x = age (0..1), y = max_alpha (<=0.35), z = purple_bounce (0..1), w = seed
uniform vec3 dust_base = vec3(0.27, 0.24, 0.35);
uniform vec3 dust_lit = vec3(0.45, 0.41, 0.56);
uniform vec3 color_main = vec3(0.48, 0.135, 0.98);

varying vec4 v_custom;
varying float v_asp;

float h21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x),
		mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	v_asp = sx / max(sy, 0.001);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sy, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * sz, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	float age = v_custom.x;
	float max_a = min(v_custom.y, 0.34);
	float bounce = v_custom.z;
	float sd = v_custom.w;
	if (max_a <= 0.002) { discard; }
	bool irr = sd >= 15.0;
	if (irr) { sd -= 20.0; }

	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) { discard; }

	// Billowing 2-octave cloud noise evolving gently with age
	vec2 q = p * 2.4 + vec2(sd * 7.3, sd * 4.1 - age * 0.9);
	float n = vnoise(q) * 0.65 + vnoise(q * 2.15 + vec2(3.7, -age * 1.4)) * 0.35;

	float radial = 1.0 - smoothstep(0.28, 0.98, r + (n - 0.5) * 0.36);
	// Soft ground contact fade at bottom edge of billboard
	float bot_soft = smoothstep(0.0, 0.18, 1.0 - UV.y);
	float cloud = radial * bot_soft * smoothstep(0.12 + age * 0.24, 0.64, n + (1.0 - r) * 0.58);
	if (irr) {
		vec2 w = vec2(vnoise(p * 1.6 + vec2(sd * 3.1, 1.7)), vnoise(p * 1.6 + vec2(9.2, sd * 5.7))) - 0.5;
		vec2 pw = p + w * 0.60;
		float lobes = sin(atan(pw.y, pw.x) * (2.0 + floor(fract(sd * 1.37) * 3.0)) + sd * 6.3) * 0.14;
		float rw = length(pw * vec2(0.92, 1.10)) + lobes;
		vec2 qa = vec2(p.x * clamp(v_asp, 1.0, 4.0), p.y) * 1.5 + vec2(sd * 7.3, sd * 4.1 - age * 0.9);
		float n3 = vnoise(qa) * 0.6 + vnoise(qa * 2.1 + vec2(3.7, -age * 1.4)) * 0.4;
		float radial_i = 1.0 - smoothstep(0.05, 0.95, rw + (n3 - 0.5) * 0.50);
		cloud = radial_i * bot_soft * smoothstep(0.04 + age * 0.22, 0.62, n3 + (1.0 - rw) * 0.58);
	}

	float a = clamp(cloud * max_a * 1.25, 0.0, 0.34);
	if (a < 0.004) { discard; }

	// Soft top-down shading + rich purple impact bounce on early frames
	float top_shade = clamp(1.0 - UV.y * 0.80 + (n - 0.5) * 0.28, 0.0, 1.0);
	vec3 col = mix(dust_base, dust_lit, top_shade);
	col += color_main * (0.48 * bounce * (0.45 + 0.55 * (1.0 - r)));

	ALBEDO = col;
	if (OUTPUT_IS_SRGB) {
		ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
	}
	ALPHA = a;
}
