shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_toon;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool use_albedo_texture = false;

uniform vec4 shadow_color : source_color = vec4(0.45, 0.42, 0.62, 1.0);
uniform int diffuse_bands : hint_range(2, 4) = 3;
uniform float band_smoothness : hint_range(0.0, 0.25) = 0.04;

uniform vec4 rim_color : source_color = vec4(0.95, 0.92, 0.80, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.0;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec4 base = albedo_color;
	if (use_albedo_texture) {
		base *= texture(albedo_texture, UV);
	}
	ALBEDO = base.rgb;
	ALPHA = base.a;
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION;
	float bands = float(max(diffuse_bands, 2));
	float step_val = ndl * bands;
	float stepped = floor(step_val) + smoothstep(0.5 - band_smoothness, 0.5 + band_smoothness, fract(step_val));
	float cel = clamp(stepped / bands, 0.0, 1.0);

	vec3 lit_tint = mix(shadow_color.rgb, vec3(1.0), cel);
	vec3 diffuse_contrib = ALBEDO * LIGHT_COLOR / PI * lit_tint;

	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, rim_power);
	float lit_mask = smoothstep(0.1, 0.35, ndl);
	vec3 rim_contrib = rim_color.rgb * fresnel * lit_mask * rim_strength * LIGHT_COLOR / PI;

	DIFFUSE_LIGHT += diffuse_contrib + rim_contrib;
}
