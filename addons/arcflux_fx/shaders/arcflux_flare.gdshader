// ARCFLUX flare: camera-facing radial glow with optional star rays.
// Use with a 1x1 QuadMesh. Drawn without depth test so it never shows a hard cut where it
// meets geometry; the owning script hides it with a line-of-sight test instead (visibility).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(0.86, 0.93, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.24, 0.52, 1.0, 1.0);
uniform float core_energy = 5.0;
uniform float glow_energy = 2.2;
uniform float size = 1.0;
uniform float intensity = 1.0;
// 0..1 line-of-sight factor written by script.
uniform float visibility = 1.0;
uniform float core_size : hint_range(0.01, 1.0) = 0.1;
uniform float glow_falloff = 5.0;
uniform float rays = 6.0;
uniform float ray_strength : hint_range(0.0, 4.0) = 0.6;
uniform float ray_sharpness = 24.0;
uniform float rotation = 0.0;
// Horizontal streak through the flare (anamorphic look). 0 keeps the flare round.
uniform float streak : hint_range(0.0, 2.0) = 0.0;
// Fraction of the flare radius the quad is moved toward the camera.
uniform float camera_push : hint_range(0.0, 1.0) = 0.9;

void vertex() {
	vec3 c = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5;
	float s = length(MODEL_MATRIX[0].xyz) * size;
	if (ortho) {
		c.z += camera_push * s * 0.5;
	} else {
		float dist = length(c);
		float push = min(camera_push * s * 0.5, max(dist - 0.1, 0.0));
		float nd = dist - push;
		c *= nd / max(dist, 1e-4);
		s *= nd / max(dist, 1e-4);
	}
	VERTEX = c + vec3(VERTEX.xy * s, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

float af_hash(float n) {
	return fract(sin(mod(n, 4096.0) * 78.233 + 11.137) * 24634.6345);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float edge = 1.0 - smoothstep(0.6, 1.0, r);
	float core = exp(-(r * r) / (core_size * core_size));
	// Lorentzian tail instead of exp(-r * k): an exponential has a visible end, and that end is
	// what made the old flare read as a disc with a rim. Renormalised on the quad edge so the
	// profile still reaches zero there.
	float a0 = max(2.0 / glow_falloff, 0.02);
	float g = 1.0 / (1.0 + (r / a0) * (r / a0));
	float g1 = 1.0 / (1.0 + (1.0 / a0) * (1.0 / a0));
	float glow = max(g - g1, 0.0) / max(1.0 - g1, 1e-4) * edge;
	float a = atan(q.y, q.x) + rotation;
	float ray = 0.0;
	if (ray_strength > 0.0 && rays >= 1.0) {
		// |cos(a * rays / 2)| has one lobe per ray, so round(a * rays / (2 PI)) names the lobe
		// this fragment belongs to. Hashing that index gives every ray its own length and
		// sharpness: a regular six-pointed star is the one shape a real flash never makes.
		float k = a * rays * 0.5 / PI;
		float idx = floor(k + 0.5);
		// Step 1e, E4: 0.12-0.26 of the quad radius, down from 0.4-1.0. At the old length the
		// ray pointing down out of ArcfluxSkyStrike3D's 4 m flare was a pale vertical band
		// running from the strike to the bottom edge of a close camera; this keeps every ray
		// inside 0.6 m of the strike while still giving each its own length.
		float len = 0.12 + 0.14 * af_hash(idx * 3.17 + rotation * 11.0);
		float sharp = max(ray_sharpness * (0.5 + 1.0 * af_hash(idx * 7.91 + rotation * 11.0 + 23.0)), 2.0);
		float along = max(1.0 - r / len, 0.0);
		ray = pow(abs(cos(a * rays * 0.5)), sharp) * along * along * edge;
	}
	float st = 0.0;
	if (streak > 0.0) {
		float sy = q.y / 0.055;
		st = exp(-sy * sy) * max(1.0 - r, 0.0) * streak;
	}
	vec3 col = core_color.rgb * (core_energy * core)
			+ glow_color.rgb * (glow_energy * (glow + ray * ray_strength + st));
	ALBEDO = col * intensity * visibility;
}
