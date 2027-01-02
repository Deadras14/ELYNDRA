// Transparent Supersonic Air-Lens Shockwave with RGB Prism Dispersion (`hint_screen_texture`)
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled;

uniform vec4 ring_tint : source_color = vec4(0.45, 0.85, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float radius_world = 1.25;
uniform bool use_refraction = true;
uniform float strength = 0.035;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

float ease_out(float x, float p) { return 1.0 - pow(1.0 - clamp(x, 0.0, 1.0), p); }

void vertex() {
	vec3 center_v = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float cur_r = radius_world * (0.18 + 0.82 * ease_out(progress, 2.4));
	vec2 local = VERTEX.xy * 2.0 * cur_r;
	VERTEX = center_v + vec3(local, 0.0) + normalize(-center_v) * 0.15;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 0.98) { discard; }
	float ring = exp(-pow((r - 0.76) / 0.14, 2.0)) * (1.0 - smoothstep(0.86, 0.98, r)) * smoothstep(0.08, 0.38, r);
	float fade = 1.0 - pow(clamp(progress, 0.0, 1.0), 1.25);
	float w = ring * fade;
	if (w < 0.003) { discard; }

	float lip = exp(-pow((r - 0.80) / 0.014, 2.0)) * pow(fade, 1.8);
	if (use_refraction && strength > 0.0005) {
		vec2 dir = normalize(p + vec2(1e-5)) * vec2(1.0, -1.0);
		vec2 off = dir * (w * strength);
		float cr = textureLod(screen_tex, clamp(SCREEN_UV + off * 0.68, vec2(0.001), vec2(0.999)), 0.0).r;
		float cg = textureLod(screen_tex, clamp(SCREEN_UV + off * 1.00, vec2(0.001), vec2(0.999)), 0.0).g;
		float cb = textureLod(screen_tex, clamp(SCREEN_UV + off * 1.38, vec2(0.001), vec2(0.999)), 0.0).b;
		ALBEDO = vec3(cr, cg, cb) + ring_tint.rgb * (lip * 0.11);
		ALPHA = clamp(w * 2.8, 0.0, 1.0);
	} else {
		ALBEDO = ring_tint.rgb * 1.6;
		ALPHA = clamp(lip * 0.65, 0.0, 1.0);
	}
}
