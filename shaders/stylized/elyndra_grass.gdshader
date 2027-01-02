shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform vec4 base_color : source_color = vec4(0.145, 0.285, 0.135, 1.0);
uniform vec4 tip_color : source_color = vec4(0.365, 0.565, 0.225, 1.0);

uniform float wind_speed : hint_range(0.0, 6.0) = 1.65;
uniform float wind_strength : hint_range(0.0, 0.6) = 0.11;
uniform float wind_scale : hint_range(0.05, 2.0) = 0.30;

varying float v_height_factor;

void vertex() {
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	v_height_factor = h;

	vec3 world_pos = NODE_POSITION_WORLD + VERTEX;
	float wave_a = sin(TIME * wind_speed + world_pos.x * wind_scale + world_pos.z * wind_scale * 0.7);
	float wave_b = cos(TIME * wind_speed * 0.63 + world_pos.z * wind_scale * 1.1 - world_pos.x * 0.18);
	float sway = h * h * wind_strength;

	VERTEX.x += (wave_a * 0.7 + wave_b * 0.3) * sway;
	VERTEX.z += (wave_b * 0.65 - wave_a * 0.25) * sway;
	NORMAL = normalize(vec3(0.0, 1.0, 0.0));
}

void fragment() {
	float g = clamp(v_height_factor, 0.0, 1.0);
	vec3 col = mix(base_color.rgb, tip_color.rgb, g);
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.04;
	METALLIC = 0.0;
	BACKLIGHT = tip_color.rgb * 0.10 * g;
}
