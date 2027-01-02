shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D particle_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform int h_frames = 1;
uniform int v_frames = 1;
uniform float anim_speed = 0.0;
uniform float emission_boost : hint_range(0.0, 12.0) = 1.0;
uniform float soft_fade : hint_range(0.0, 3.0) = 0.45;
uniform bool additive_feel = false;

void vertex() {
	// Camera-facing billboard preserving particle scale & Z rotation
	mat4 mat_world = mat4(
		normalize(INV_VIEW_MATRIX[0]),
		normalize(INV_VIEW_MATRIX[1]),
		normalize(INV_VIEW_MATRIX[2]),
		MODEL_MATRIX[3]
	);
	mat_world = mat_world * mat4(
		vec4(cos(INSTANCE_CUSTOM.x), -sin(INSTANCE_CUSTOM.x), 0.0, 0.0),
		vec4(sin(INSTANCE_CUSTOM.x), cos(INSTANCE_CUSTOM.x), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
	mat_world = mat_world * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;

	// Flipbook UV calculation
	int total = max(1, h_frames * v_frames);
	float frame_f = 0.0;
	if (anim_speed > 0.0) {
		frame_f = floor(mod(TIME * anim_speed + INSTANCE_CUSTOM.y * float(total), float(total)));
	} else {
		frame_f = floor(clamp(INSTANCE_CUSTOM.z, 0.0, 0.999) * float(total));
	}
	int fi = int(frame_f);
	float fx = float(fi % max(1, h_frames));
	float fy = float(fi / max(1, h_frames));
	UV = (UV + vec2(fx, fy)) / vec2(float(max(1, h_frames)), float(max(1, v_frames)));
}

void fragment() {
	vec4 tex = texture(particle_tex, UV);
	float alpha = tex.a * COLOR.a;

	// Soft-particle depth fade in Forward+
	if (soft_fade > 0.001) {
		float raw_depth = texture(depth_tex, SCREEN_UV).r;
		vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
		vec4 view_pos = INV_PROJECTION_MATRIX * ndc;
		view_pos.xyz /= view_pos.w;
		float depth_diff = VERTEX.z - view_pos.z;
		alpha *= clamp(depth_diff / soft_fade, 0.0, 1.0);
	}

	ALBEDO = tex.rgb * COLOR.rgb * emission_boost;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
