shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_albedo_texture = false;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal_texture = false;

uniform vec4 shadow_color : source_color = vec4(0.62, 0.56, 0.68, 1.0);
uniform float shadow_threshold : hint_range(-0.5, 0.8) = 0.08;
uniform float shadow_softness : hint_range(0.01, 0.35) = 0.14;

uniform vec4 rim_color : source_color = vec4(1.0, 0.94, 0.78, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.4;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.36;

uniform float specular_strength : hint_range(0.0, 1.0) = 0.14;
uniform float specular_shininess : hint_range(4.0, 64.0) = 24.0;

uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength : hint_range(0.0, 8.0) = 0.0;
uniform sampler2D emission_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_emission_texture = false;

uniform float roughness_value : hint_range(0.0, 1.0) = 0.78;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 base = tint_color;
	if (use_albedo_texture) {
		base *= texture(albedo_texture, UV);
	}
	ALBEDO = base.rgb;
	ALPHA = base.a;
	if (alpha_scissor > 0.0) {
		ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	}
	if (use_normal_texture) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
		NORMAL_MAP_DEPTH = 0.85;
	}
	vec3 emit_sample = emission_color.rgb;
	if (use_emission_texture) {
		emit_sample *= texture(emission_texture, UV).rgb;
	}
	EMISSION = emit_sample * emission_strength;
	ROUGHNESS = roughness_value;
	METALLIC = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float atten_soft = sqrt(max(ATTENUATION, 0.0));
	float lit_band = smoothstep(
		shadow_threshold - shadow_softness,
		shadow_threshold + shadow_softness,
		ndl * atten_soft
	);

	vec3 shade_tint = mix(shadow_color.rgb, vec3(1.0), lit_band);
	vec3 diffuse_step = ALBEDO * (LIGHT_COLOR / PI) * shade_tint * atten_soft;

	// Subtle stylized specular sheen (enhances hair highlights and outfit gold trim)
	vec3 half_vec = normalize(LIGHT + VIEW);
	float ndh = max(dot(NORMAL, half_vec), 0.0);
	float spec_band = smoothstep(0.62, 0.78, pow(ndh, specular_shininess)) * lit_band;
	vec3 spec_light = LIGHT_COLOR * spec_band * specular_strength * atten_soft * (1.0 - roughness_value * 0.65);

	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, rim_power);
	float rim_mask = smoothstep(0.05, 0.45, ndl * atten_soft + 0.25);
	vec3 rim_light = rim_color.rgb * rim * rim_mask * rim_strength * (LIGHT_COLOR / PI) * atten_soft;

	DIFFUSE_LIGHT += diffuse_step + spec_light + rim_light;
}
