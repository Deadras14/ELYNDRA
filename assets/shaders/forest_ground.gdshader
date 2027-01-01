shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_toon;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 grass_dark : source_color = vec4(0.290, 0.490, 0.227, 1.0);   // #4a7d3a
uniform vec4 grass_light : source_color = vec4(0.416, 0.612, 0.275, 1.0);  // #6a9c46
uniform vec4 dirt_color : source_color = vec4(0.549, 0.427, 0.290, 1.0);   // #8c6d4a
uniform vec4 bank_sand : source_color = vec4(0.46, 0.39, 0.28, 1.0);
uniform float path_half_width : hint_range(0.5, 5.0) = 1.9;
uniform float water_level = -0.28;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n1 = texture(noise_tex, v_world_pos.xz * 0.055).r;
	float n2 = texture(noise_tex, v_world_pos.xz * 0.20).r;
	vec3 grass_mix = mix(grass_dark.rgb, grass_light.rgb, smoothstep(0.28, 0.72, n1 * 0.7 + n2 * 0.3));

	float wobble = sin(v_world_pos.z * 0.20) * 0.55;
	float dist_to_path = abs(v_world_pos.x + wobble) + (n2 - 0.5) * 0.75;
	float path_mask = 1.0 - smoothstep(path_half_width - 0.55, path_half_width + 0.65, dist_to_path);

	// Blend wet sandy shore near and below water_level
	float shore_mask = 1.0 - smoothstep(water_level - 0.15, water_level + 0.45, v_world_pos.y);

	vec3 col = mix(grass_mix, dirt_color.rgb, path_mask);
	col = mix(col, bank_sand.rgb, shore_mask * 0.85);

	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.05;
	METALLIC = 0.0;
}
