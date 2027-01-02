shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 core_color : source_color = vec4(0.32, 0.74, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.98, 0.86, 0.50, 1.0);
uniform vec4 hit_color : source_color = vec4(1.0, 0.96, 0.82, 1.0);

uniform float rim_power : hint_range(1.0, 6.0) = 2.8;
uniform float hex_scale : hint_range(4.0, 32.0) = 14.0;
uniform float pulse_speed : hint_range(0.0, 5.0) = 1.6;
uniform float base_alpha : hint_range(0.0, 0.6) = 0.08;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.82;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform float reveal_progress : hint_range(0.0, 1.0) = 1.0;

varying vec3 v_local_pos;

float hex_edge(vec2 p) {
	p *= hex_scale;
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	float edge_dist = max(abs(gv.x), dot(abs(gv), normalize(r)));
	return smoothstep(0.42, 0.495, edge_dist);
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(clamp(1.0 - ndv, 0.0, 1.0), rim_power);

	// Normalized height along dome (-1..1 -> 0..1)
	float h01 = clamp((v_local_pos.y + 1.05) / 2.1, 0.0, 1.0);

	// Flowing upward energy scanline + procedural hex lattice
	float hex_grid = hex_edge(vec2(UV.x * 2.0, UV.y));
	float scan = sin(h01 * 14.0 - TIME * pulse_speed * 3.0) * 0.5 + 0.5;
	float scan_band = pow(scan, 4.0) * 0.45;

	// Bottom-to-top reveal & dissolve mask
	float reveal_edge = smoothstep(reveal_progress + 0.06, reveal_progress - 0.08, h01);
	float reveal_seam = smoothstep(0.10, 0.0, abs(h01 - reveal_progress)) * step(0.02, reveal_progress) * step(reveal_progress, 0.98);

	vec3 base_col = mix(core_color.rgb, rim_color.rgb, clamp(fresnel * 0.85 + hex_grid * 0.35, 0.0, 1.0));
	vec3 final_col = mix(base_col, hit_color.rgb, clamp(hit_flash + reveal_seam * 0.8, 0.0, 1.0));
	float energy = 1.15 + fresnel * 1.4 + hex_grid * 0.55 + scan_band + hit_flash * 1.6 + reveal_seam * 1.8;

	float alpha = (base_alpha + fresnel * rim_alpha + hex_grid * (0.14 + fresnel * 0.32) + scan_band * 0.16 + hit_flash * 0.38 + reveal_seam * 0.65) * reveal_edge;
	ALBEDO = final_col * energy;
	ALPHA = clamp(alpha, 0.0, 0.92);
}
