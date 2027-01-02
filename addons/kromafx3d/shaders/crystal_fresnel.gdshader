shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 base_color : source_color = vec4(0.18, 0.78, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.85, 0.98, 1.0, 1.0);
uniform vec4 deep_color : source_color = vec4(0.04, 0.25, 0.62, 1.0);
uniform float fresnel_power : hint_range(0.5, 8.0) = 2.4;
uniform float emission_strength : hint_range(0.0, 8.0) = 1.9;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.12;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.15;
uniform float alpha_val : hint_range(0.1, 1.0) = 0.92;

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), fresnel_power);
	float height_grad = clamp(UV.y, 0.0, 1.0);
	vec3 col = mix(deep_color.rgb, base_color.rgb, height_grad);
	col = mix(col, rim_color.rgb, fres);
	ALBEDO = col;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
	EMISSION = mix(base_color.rgb * 0.55, rim_color.rgb, fres) * emission_strength;
	ALPHA = alpha_val;
}
