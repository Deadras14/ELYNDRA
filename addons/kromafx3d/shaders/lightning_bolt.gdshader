shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 outer_color : source_color = vec4(0.2, 0.65, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.95, 0.99, 1.0, 1.0);
uniform float emission_strength : hint_range(0.0, 12.0) = 5.0;
uniform float flicker_speed = 38.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	// High-frequency micro-jitter for live electric feel
	float t = floor(TIME * 24.0);
	float j = sin(t * 17.3 + VERTEX.y * 5.7) * 0.06;
	VERTEX.x += j;
	VERTEX.z += cos(t * 13.1 + VERTEX.y * 4.3) * 0.06;
}

void fragment() {
	float fres = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float flicker = 0.78 + 0.22 * sin(TIME * flicker_speed + UV.y * 12.0);
	vec3 col = mix(outer_color.rgb, core_color.rgb, pow(fres, 1.2));
	ALBEDO = col * emission_strength * flicker;
	ALPHA = opacity;
}
