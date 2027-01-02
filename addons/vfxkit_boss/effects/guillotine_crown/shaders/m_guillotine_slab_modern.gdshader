shader_type spatial;
render_mode cull_back, fog_disabled, shadows_disabled, diffuse_lambert;

// Collapsing hexagonal floor slabs (MultiMesh, OPAQUE cutout so slabs properly occlude dark pit & cracks)
// INSTANCE_CUSTOM: x = shade_var (0..1), y = purple_glow (0..1), z = active (0 or 1), w = seed
uniform vec3 color_main = vec3(0.48, 0.135, 0.98);
uniform float ground_y = 0.0;

varying vec4 v_custom;
varying vec3 v_wpos;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	if (length(VERTEX.xz) > 0.001) {
		float a = atan(VERTEX.z, VERTEX.x);
		VERTEX.xz *= mix(0.60, 1.25, h21(vec2(floor(a * 3.0), INSTANCE_CUSTOM.w * 37.0)));
	}
	v_custom = INSTANCE_CUSTOM;
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (v_custom.z < 0.5 || v_wpos.y < ground_y + 0.002) {
		discard;
	}
	float svar = v_custom.x;
	float glow = v_custom.y;
	float sd = v_custom.w;

	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float top_fac = smoothstep(0.45, 0.88, world_n.y);
	float side_fac = 1.0 - top_fac;
	float grain = vn(v_wpos.xz * 3.4 + vec2(sd * 5.1, sd * 2.7)) * 0.65
		+ vn(v_wpos.xz * 9.5 + vec2(3.1, sd * 7.3)) * 0.35;

	// Grounded cool stone matching the procedural floor albedo (darker so slabs never upstage swords)
	vec3 stone_top = mix(vec3(0.092, 0.100, 0.126) * 0.72, vec3(0.155, 0.168, 0.205) * 0.72, clamp(svar * 0.60 + grain * 0.45, 0.0, 1.0));
	vec3 stone_side = mix(vec3(0.024, 0.027, 0.040), vec3(0.056, 0.062, 0.088), grain);
	vec3 base_col = mix(stone_side, stone_top, top_fac);

	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, 2.6);

	ALBEDO = base_col;
	if (OUTPUT_IS_SRGB) {
		ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
	}
	ROUGHNESS = mix(0.86, 0.62, top_fac);
	METALLIC = 0.03;
	EMISSION = vec3(0.014, 0.017, 0.026) * (top_fac * 0.15 + rim * 0.85)
		+ color_main * (0.24 * glow * (side_fac * 0.90 + rim * 0.22));
}
