shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D ring_tex : source_color, repeat_disable;
uniform vec4 ring_color : source_color = vec4(0.2, 1.0, 0.55, 1.0);
uniform vec4 core_color : source_color = vec4(0.85, 1.0, 0.92, 1.0);
uniform float emission_strength : hint_range(0.0, 10.0) = 3.0;
uniform float rotation_speed = 0.8;
uniform float pulse_speed = 2.5;
uniform float pulse_amount : hint_range(0.0, 0.6) = 0.15;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float a = TIME * rotation_speed;
	float cs = cos(a);
	float sn = sin(a);
	vec2 rot_uv = vec2(centered.x * cs - centered.y * sn, centered.x * sn + centered.y * cs) + vec2(0.5);
	vec4 tex = texture(ring_tex, rot_uv);
	float pulse = 1.0 + sin(TIME * pulse_speed) * pulse_amount;
	vec3 col = mix(ring_color.rgb, core_color.rgb, tex.a * 0.55);
	ALBEDO = col * emission_strength * pulse;
	ALPHA = tex.a * opacity * COLOR.a;
}
