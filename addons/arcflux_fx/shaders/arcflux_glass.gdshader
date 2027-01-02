// ARCFLUX glass: additive fresnel shell for the plasma ball and shield-like domes.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(0.24, 0.52, 1.0, 1.0);
uniform float glow_energy = 2.2;
uniform float intensity = 1.0;
uniform float rim_power = 3.0;
uniform float base_alpha = 0.04;
// Pushes the shell outward along its normals (local units), for shells around a mesh.
uniform float grow = 0.0;
// Patches of charge drifting over the shell. 0 leaves the shell smooth, which is what every
// user of this shader but ArcfluxAura3D wants. Sampled in the mesh's own space, so the
// patches sit on the surface and turn with it instead of swimming across the screen.
uniform float mottle : hint_range(0.0, 1.0) = 0.0;
uniform float mottle_scale = 4.0;
uniform float phase = 0.0;
uniform float seed = 0.0;

varying vec3 v_obj;

float ag_hash3(vec3 p) {
	p = mod(p, 512.0);
	return fract(sin(dot(p, vec3(27.17, 113.51, 57.09)) + 3.77) * 43758.5453);
}

float ag_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = ag_hash3(i);
	float n100 = ag_hash3(i + vec3(1.0, 0.0, 0.0));
	float n010 = ag_hash3(i + vec3(0.0, 1.0, 0.0));
	float n110 = ag_hash3(i + vec3(1.0, 1.0, 0.0));
	float n001 = ag_hash3(i + vec3(0.0, 0.0, 1.0));
	float n101 = ag_hash3(i + vec3(1.0, 0.0, 1.0));
	float n011 = ag_hash3(i + vec3(0.0, 1.0, 1.0));
	float n111 = ag_hash3(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
			mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

float ag_fbm3(vec3 p) {
	float v = 0.0;
	float amp = 0.6;
	for (int i = 0; i < 3; i++) {
		v += ag_noise3(p) * amp;
		p = p * 2.13 + vec3(3.7, 8.1, 5.3);
		amp *= 0.5;
	}
	return v / 1.05;
}

void vertex() {
	VERTEX += NORMAL * grow;
	v_obj = VERTEX;
}

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, rim_power);
	float m = 1.0;
	if (mottle > 0.0) {
		vec3 q = normalize(v_obj + vec3(1e-4));
		// Two drifts at different rates, so the patches travel over the shell instead of
		// pulsing in place.
		float a = ag_fbm3(q * mottle_scale + vec3(seed * 3.1, seed * 1.7, -seed * 2.3)
				+ vec3(phase * 0.21, -phase * 0.13, phase * 0.08));
		float b = ag_fbm3(q * mottle_scale * 2.3 + vec3(-seed * 1.1, seed * 4.3, seed * 0.7)
				+ vec3(-phase * 0.33, phase * 0.19, -phase * 0.27));
		m = mix(1.0, 0.15 + 1.75 * (a * 0.68 + b * 0.32), mottle);
	}
	ALBEDO = glow_color.rgb * glow_energy * (rim + base_alpha) * intensity * m;
}
