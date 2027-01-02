shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// Soft round contact shadow owned by the effect (one quad per sword, alpha from INSTANCE_CUSTOM.a).
const vec3 BLOB_COL = vec3(0.010, 0.006, 0.022);

varying float v_alpha;

void vertex() {
	v_alpha = INSTANCE_CUSTOM.a;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float soft = exp(-r * r * 2.2) * (1.0 - smoothstep(0.55, 1.0, r));
	float a = v_alpha * soft;
	if (a < 0.001) {
		discard;
	}
	ALBEDO = BLOB_COL;
	if (OUTPUT_IS_SRGB) {
		ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
	}
	ALPHA = a;
}
