shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 base_color : source_color = vec4(0.030, 0.034, 0.046, 1.0);
uniform vec4 grid_color : source_color = vec4(0.11, 0.125, 0.16, 1.0);
uniform vec4 major_grid_color : source_color = vec4(0.16, 0.18, 0.23, 1.0);
uniform float cell_size = 0.9;
uniform float fade_dist = 28.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 coord = world_pos.xz / cell_size;
	vec2 grid = abs(fract(coord - 0.5) - 0.5) / fwidth(coord);
	float minor_line = 1.0 - min(min(grid.x, grid.y), 1.0);

	vec2 mcoord = world_pos.xz / (cell_size * 4.0);
	vec2 mgrid = abs(fract(mcoord - 0.5) - 0.5) / fwidth(mcoord);
	float major_line = 1.0 - min(min(mgrid.x, mgrid.y), 1.0);

	float dist = length(world_pos.xz);
	float fade = 1.0 - smoothstep(fade_dist * 0.42, fade_dist, dist);

	vec3 col = base_color.rgb;
	col = mix(col, grid_color.rgb, minor_line * 0.52 * fade);
	col = mix(col, major_grid_color.rgb, major_line * 0.65 * fade);

	ALBEDO = col;
	ROUGHNESS = 0.80;
	METALLIC = 0.04;
	SPECULAR = 0.22;
}
