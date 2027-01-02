shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D stream_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 deep_water : source_color = vec4(0.08, 0.42, 0.95, 0.92);
uniform vec4 foam_color : source_color = vec4(0.92, 0.98, 1.0, 1.0);
uniform float scroll_speed = 1.65;
uniform float emission_strength : hint_range(0.0, 8.0) = 1.45;
uniform float opacity : hint_range(0.0, 1.0) = 0.94;

void fragment() {
	vec2 uv1 = vec2(UV.x * 1.4, UV.y * 1.8 - TIME * scroll_speed);
	vec2 uv2 = vec2(UV.x * 2.2 + 0.35, UV.y * 2.6 - TIME * scroll_speed * 1.35);
	vec4 s1 = texture(stream_tex, uv1);
	vec4 s2 = texture(stream_tex, uv2);

	float flow = clamp(s1.a * 0.72 + s2.a * 0.45, 0.0, 1.0);
	// Extra white foam crest near top of arc (UV.y ~ 0.15..0.55) and splash tip
	float crest = smoothstep(0.08, 0.35, UV.y) * (1.0 - smoothstep(0.55, 0.92, UV.y));
	float foam = clamp(smoothstep(0.45, 0.85, s1.r * 0.65 + s2.r * 0.55) + crest * 0.25, 0.0, 1.0);

	// Smooth alpha fade at the bottom splash tips so streams break into droplets cleanly
	float tip_fade = 1.0 - smoothstep(0.76, 1.0, UV.y);
	float alpha = smoothstep(0.18, 0.52, flow) * tip_fade * opacity;

	vec3 col = mix(deep_water.rgb, foam_color.rgb, foam);
	ALBEDO = col * emission_strength;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
