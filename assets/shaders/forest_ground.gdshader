shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_toon;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 grass_dark : source_color = vec4(0.29, 0.52, 0.24, 1.0);
uniform vec4 grass_light : source_color = vec4(0.38, 0.62, 0.27, 1.0);
uniform vec4 dirt_color : source_color = vec4(0.55, 0.43, 0.29, 1.0);
uniform float path_half_width : hint_range(0.5, 5.0) = 2.1;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n1 = texture(noise_tex, v_world_pos.xz * 0.06).r;
	float n2 = texture(noise_tex, v_world_pos.xz * 0.22).r;
	vec3 grass_mix = mix(grass_dark.rgb, grass_light.rgb, smoothstep(0.3, 0.7, n1 * 0.7 + n2 * 0.3));

	float wobble = sin(v_world_pos.z * 0.22) * 0.55;
	float dist_to_path = abs(v_world_pos.x + wobble) + (n2 - 0.5) * 0.9;
	float path_mask = 1.0 - smoothstep(path_half_width - 0.55, path_half_width + 0.75, dist_to_path);

	ALBEDO = mix(grass_mix, dirt_color.rgb, path_mask);
	ROUGHNESS = mix(0.88, 0.95, path_mask);
	METALLIC = 0.0;
}
