shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_toon, specular_toon;

uniform vec4 grass_bottom_color : source_color = vec4(0.24, 0.48, 0.20, 1.0);
uniform vec4 grass_tip_color : source_color = vec4(0.45, 0.72, 0.28, 1.0);
uniform float wind_speed : hint_range(0.2, 4.0) = 1.8;
uniform float wind_strength : hint_range(0.0, 0.35) = 0.09;

varying float v_height;

void vertex() {
	v_height = clamp(VERTEX.y / 0.55, 0.0, 1.0);
	float world_phase = NODE_POSITION_WORLD.x * 0.45 + NODE_POSITION_WORLD.z * 0.35;
	float sway = sin(TIME * wind_speed + world_phase) * wind_strength * v_height * v_height;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.5;
}

void fragment() {
	ALBEDO = mix(grass_bottom_color.rgb, grass_tip_color.rgb, v_height);
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
}
