shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D noise_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_mask = false;
uniform vec4 color_core : source_color = vec4(1.0, 0.95, 0.75, 1.0);
uniform vec4 color_mid : source_color = vec4(0.35, 0.85, 1.0, 1.0);
uniform vec4 color_edge : source_color = vec4(0.08, 0.42, 0.95, 1.0);
uniform float emission_strength : hint_range(0.0, 12.0) = 2.4;
uniform vec2 scroll_speed = vec2(1.2, -1.6);
uniform vec2 uv_scale = vec2(1.5, 1.5);
uniform float dissolve : hint_range(0.0, 1.0) = 0.28;
uniform float edge_softness : hint_range(0.01, 0.5) = 0.18;
uniform float fade_top : hint_range(0.0, 1.0) = 0.18;
uniform float fade_bottom : hint_range(0.0, 1.0) = 0.15;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 uv_s = UV * uv_scale + TIME * scroll_speed;
	float n = texture(noise_tex, uv_s).r;
	float m = 1.0;
	if (use_mask) {
		m = texture(mask_tex, UV).a;
	}
	float v_fade = smoothstep(0.0, max(0.001, fade_bottom), UV.y) * (1.0 - smoothstep(1.0 - max(0.001, fade_top), 1.0, UV.y));
	float val = n * m * v_fade;
	float a = smoothstep(dissolve, dissolve + edge_softness, val);
	float core = smoothstep(dissolve + edge_softness, dissolve + edge_softness + 0.32, val);
	vec3 col = mix(color_edge.rgb, color_mid.rgb, a);
	col = mix(col, color_core.rgb, core * 0.85);
	ALBEDO = col * emission_strength;
	ALPHA = a * opacity * COLOR.a;
}
