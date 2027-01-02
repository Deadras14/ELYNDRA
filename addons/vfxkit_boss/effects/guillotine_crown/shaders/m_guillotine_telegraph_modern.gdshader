shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 color_main = vec3(0.62, 0.28, 0.98);
uniform vec3 color_hot = vec3(0.90, 0.76, 1.0);
uniform float opacity = 1.0;
uniform float pulse = 0.0;
uniform float ring_width = 0.075;
uniform bool boundary = false;
uniform float is_center = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	// Crisp primary ring at r = 0.86
	float d_outer = abs(r - 0.86);
	float line_outer = 1.0 - smoothstep(ring_width * 0.45, ring_width, d_outer);
	float dark_outer = 1.0 - smoothstep(ring_width * 0.9, ring_width * 2.1, d_outer);

	// Secondary subtle inner ring for the center executioner circle
	float d_inner = abs(r - 0.52);
	float line_inner = (1.0 - smoothstep(0.025, 0.055, d_inner)) * is_center * 0.72;
	float dark_inner = (1.0 - smoothstep(0.05, 0.11, d_inner)) * is_center * 0.55;

	// Subtle center dot
	float dot_c = (1.0 - smoothstep(0.05, 0.11, r)) * (0.45 + 0.35 * is_center);

	// Faint radial tick marks on center circle (6-fold matching outer swords)
	float ticks = pow(max(0.0, cos(ang * 6.0)), 24.0) * smoothstep(0.54, 0.62, r) * (1.0 - smoothstep(0.76, 0.82, r)) * is_center * 0.65;

	float bright_mask = clamp(max(max(line_outer, line_inner), max(dot_c, ticks)), 0.0, 1.0);
	float border_mask = clamp(max(dark_outer, dark_inner), 0.0, 1.0);

	// Dark violet backing rim makes the telegraph clearly readable on bright sunlit grass too
	vec3 dark_col = vec3(0.05, 0.01, 0.10);
	vec3 core_col = mix(color_main, color_hot, 0.36 + 0.44 * pulse);
	vec3 rgb = mix(dark_col, core_col, bright_mask);
	float a = max(border_mask * 0.86, bright_mask) * opacity;

	if (boundary) {
		rgb = mix(color_main * 0.68, color_hot * 0.92, pulse);
		a = line_outer * opacity;
		// A dark rim under the line, 9 cm to each side: the hit line also reads on a bright floor.
		float ad = (1.0 - smoothstep(ring_width * 1.2, ring_width * 3.4, d_outer)) * 0.86 * clamp(opacity / 0.46, 0.0, 1.0);
		float ao = a + ad * (1.0 - a);
		rgb = (rgb * a + vec3(0.004, 0.002, 0.008) * ad * (1.0 - a)) / max(ao, 0.0001);
		a = ao;
	}
	if (a < 0.01) {
		discard;
	}
	rgb = min(rgb, vec3(0.94));
	if (OUTPUT_IS_SRGB) {
		rgb = mix(rgb * 12.92, 1.055 * pow(rgb, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), rgb));
	}
	ALBEDO = rgb;
	ALPHA = clamp(a, 0.0, 0.96);
}
