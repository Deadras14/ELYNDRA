shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 grass_dark : source_color = vec4(0.145, 0.285, 0.135, 1.0);
uniform vec4 grass_light : source_color = vec4(0.265, 0.435, 0.185, 1.0);
uniform vec4 dirt_color : source_color = vec4(0.365, 0.285, 0.195, 1.0);
uniform vec4 rock_color : source_color = vec4(0.285, 0.305, 0.295, 1.0);
uniform vec4 bank_sand : source_color = vec4(0.310, 0.260, 0.185, 1.0);
uniform float path_half_width : hint_range(0.5, 5.0) = 2.0;
uniform float trail_freq : hint_range(0.01, 0.5) = 0.12;
uniform float trail_amp : hint_range(0.0, 4.0) = 1.6;
uniform float water_level = -0.30;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n1 = texture(noise_tex, v_world_pos.xz * 0.045).r;
	float n2 = texture(noise_tex, v_world_pos.xz * 0.18).r;
	float macro = smoothstep(0.22, 0.78, n1 * 0.68 + n2 * 0.32);
	vec3 grass_mix = mix(grass_dark.rgb, grass_light.rgb, macro);

	// Winding earthen trail aligned with the Ancient Stone Trail
	float trail_x = sin(v_world_pos.z * trail_freq) * trail_amp;
	float dist_to_path = abs(v_world_pos.x - trail_x) + (n2 - 0.5) * 0.70;
	float path_z_mask = smoothstep(-27.0, -22.0, v_world_pos.z) * (1.0 - smoothstep(20.0, 25.0, v_world_pos.z));
	float path_mask = (1.0 - smoothstep(path_half_width - 0.55, path_half_width + 0.75, dist_to_path)) * path_z_mask;

	// Natural weathered stone on steeper rim cliffs
	float slope_rock = 1.0 - smoothstep(0.76, 0.90, v_world_normal.y);

	// Damp sandy bank near and below water_level
	float shore_mask = 1.0 - smoothstep(water_level - 0.15, water_level + 0.42, v_world_pos.y);

	vec3 col = mix(grass_mix, dirt_color.rgb, path_mask * 0.88);
	col = mix(col, rock_color.rgb, slope_rock * 0.85);
	col = mix(col, bank_sand.rgb, shore_mask * 0.82);

	ALBEDO = col;
	ROUGHNESS = 0.94;
	SPECULAR = 0.02;
	METALLIC = 0.0;
}
