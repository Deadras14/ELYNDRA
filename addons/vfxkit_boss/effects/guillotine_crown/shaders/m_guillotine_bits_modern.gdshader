shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, diffuse_lambert;

// mode 0 = faceted stone debris chunks (shaded dark blue-grey stone; INSTANCE_CUSTOM: x=shade_var, y=purple_flash, z=alpha, w=seed)
// mode 1 = outer & exec spark streaks (emissive lavender -> purple; INSTANCE_CUSTOM: x=age, y=intensity, z=alpha, w=seed)
// mode 2 = dissolve rising motes (emissive violet embers; INSTANCE_CUSTOM: x=age, y=intensity, z=alpha, w=seed)
uniform int mode = 0;
uniform vec3 color_main = vec3(0.48, 0.135, 0.98);
uniform vec3 color_hot = vec3(0.92, 0.84, 1.0);

varying vec4 v_custom;
varying vec3 v_local_p;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_local_p = VERTEX;
	if (mode == 1) {
		// Cylindrical velocity-aligned billboard: Basis.y = velocity * length, Basis.x = width
		vec3 world_pos = MODEL_MATRIX[3].xyz;
		float len = length(MODEL_MATRIX[1].xyz);
		float wid = length(MODEL_MATRIX[0].xyz);
		if (len > 0.0001 && wid > 0.0001) {
			vec3 vel_dir = MODEL_MATRIX[1].xyz / len;
			vec3 to_cam = normalize(CAMERA_POSITION_WORLD - world_pos);
			vec3 side = cross(vel_dir, to_cam);
			float sl = length(side);
			side = sl > 0.001 ? side / sl : INV_VIEW_MATRIX[0].xyz;
			vec3 fwd = normalize(cross(side, vel_dir));
			MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
				vec4(side * wid, 0.0),
				vec4(vel_dir * len, 0.0),
				vec4(fwd, 0.0),
				MODEL_MATRIX[3]
			);
		}
	} else if (mode == 2) {
		// Spherical camera-facing billboard for dissolve motes
		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		float sz = length(MODEL_MATRIX[2].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(INV_VIEW_MATRIX[0].xyz * sx, 0.0),
			vec4(INV_VIEW_MATRIX[1].xyz * sy, 0.0),
			vec4(INV_VIEW_MATRIX[2].xyz * sz, 0.0),
			MODEL_MATRIX[3]
		);
	}
}

void fragment() {
	if (mode == 0) {
		// Solid convex stone chunks: backface cull manually so facets render cleanly without overdraw
		if (!FRONT_FACING) { discard; }
		float a = v_custom.z;
		if (a <= 0.01) { discard; }
		float svar = v_custom.x;
		float flash = v_custom.y;
		// Floor stone color: dark cool blue-grey with crisp top-facet & purple impact underglow so chunks read cleanly
		vec3 stone = mix(vec3(0.12, 0.14, 0.19), vec3(0.26, 0.30, 0.38), svar);
		vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float top_fac = smoothstep(0.15, 0.85, world_n.y);
		float bot_fac = smoothstep(0.10, 0.80, -world_n.y);
		float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		float rim = pow(1.0 - ndotv, 2.0);
		ALBEDO = mix(stone * 0.75, vec3(0.36, 0.40, 0.50), top_fac * 0.65);
		if (OUTPUT_IS_SRGB) {
			ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
		}
		ROUGHNESS = 0.68;
		METALLIC = 0.05;
		EMISSION = vec3(0.18, 0.21, 0.28) * (rim * 0.75 + top_fac * 0.45)
			+ color_main * (0.95 * flash * (0.25 + 0.55 * rim + 0.65 * bot_fac));
		if (OUTPUT_IS_SRGB) {
			EMISSION = mix(EMISSION * 12.92, 1.055 * pow(max(EMISSION, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), EMISSION));
		}
		ALPHA = clamp(a, 0.0, 1.0);
	} else if (mode == 1) {
		// Velocity-aligned glowing spark streak (UV.x = width 0..1, UV.y = length 0..1 tail->head)
		float age = v_custom.x;
		float inten = v_custom.y;
		float a_inst = v_custom.z;
		if (a_inst <= 0.004) { discard; }
		vec2 q = vec2((UV.x - 0.5) * 2.0, (UV.y - 0.5) * 2.0);
		// Tapered sharp needle streak
		float taper = 1.0 - smoothstep(0.0, 1.0, abs(q.y));
		float w_mask = 1.0 - smoothstep(0.12, max(taper, 0.15), abs(q.x));
		float head_bias = smoothstep(-1.0, 0.65, q.y);
		float core = exp(-q.x * q.x * 8.0 - q.y * q.y * 2.2);
		float shape = clamp(w_mask * (0.45 + 0.55 * head_bias) + core * 0.5, 0.0, 1.0);
		float a = shape * a_inst;
		if (a < 0.01) { discard; }
		vec3 c = mix(color_hot * 1.95, color_main * 1.85, clamp(age * 1.15, 0.0, 1.0));
		ALBEDO = vec3(0.0);
		EMISSION = c * inten * (0.65 + 0.65 * core);
		if (OUTPUT_IS_SRGB) {
			EMISSION = mix(EMISSION * 12.92, 1.055 * pow(max(EMISSION, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), EMISSION));
		}
		ALPHA = clamp(a, 0.0, 0.96);
	} else {
		// Dissolve rising arcane mote (soft glowing diamond/orb)
		float age = v_custom.x;
		float inten = v_custom.y;
		float a_inst = v_custom.z;
		if (a_inst <= 0.004) { discard; }
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float diam = abs(p.x) + abs(p.y);
		float core = exp(-r * r * 6.5);
		float halo = (1.0 - smoothstep(0.15, 1.0, mix(r, diam * 0.72, 0.45)));
		float a = clamp((halo * 0.75 + core * 0.55) * a_inst, 0.0, 0.95);
		if (a < 0.01) { discard; }
		vec3 c = mix(color_hot * 1.85, color_main * 1.75, clamp(0.25 + age * 0.85, 0.0, 1.0));
		ALBEDO = vec3(0.0);
		EMISSION = c * inten * (0.55 + 0.75 * core);
		if (OUTPUT_IS_SRGB) {
			EMISSION = mix(EMISSION * 12.92, 1.055 * pow(max(EMISSION, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), EMISSION));
		}
		ALPHA = a;
	}
}
