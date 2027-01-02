// ARCFLUX scorch trail: the burn left behind by the discharge that crawled over the surface.
// Geometry comes from ArcfluxRibbon, exactly the vertex layout the ribbon shader reads, so the
// trail follows the same point list the crawling arcs were drawn from - the burn then has the
// shape of the discharge instead of being a radial pattern that happens to sit near it.
//
// Unlike the ribbon this strip does not face the camera: it is widened inside the surface the
// discharge crawled over (plane_normal), so it lies flat like a mark rather than standing up
// like a wall. Premultiplied alpha lets the dark band and the warm embers share one draw call.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 ember_color : source_color = vec4(1.0, 0.55, 0.25, 1.0);
uniform float glow_energy = 2.2;
uniform float intensity = 1.0;
// Normal of the surface the trail lies on, in the effect node's local space.
uniform vec3 plane_normal = vec3(0.0, 1.0, 0.0);
// Strip width relative to the width baked into UV2.x. Step 1e lowered it from 1.6: a burn
// wider than the discharge that drew it reads as a shadow with a line in it, and the criterion
// is that the discharge stays the star.
uniform float width_scale = 1.5;
// 0..1 darkness of the burn.
uniform float scorch = 0.0;
// 0..1 strength of the embers still glowing inside it.
uniform float embers = 0.0;
// Peak opacity of the burnt band.
uniform float scorch_alpha : hint_range(0.0, 1.0) = 0.68;
// Colour of the burnt surface. Charred brown, not black: a pure black line with a hard edge
// reads as a crack in the floor, a soft brown one as a mark left on it.
uniform vec4 char_color : source_color = vec4(0.11, 0.07, 0.045, 1.0);
uniform float seed = 0.0;
uniform float phase = 0.0;

varying float v_s;
varying float v_bright;
varying float v_ph;

float af_hash(float n) {
	return fract(sin(mod(n, 4096.0) * 78.233 + 11.137) * 24634.6345);
}

float af_noise(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(af_hash(i), af_hash(i + 1.0), f);
}

void vertex() {
	vec3 t = NORMAL;
	if (dot(t, t) < 1e-10) {
		t = vec3(1.0, 0.0, 0.0);
	}
	t = normalize(t);
	vec3 n = normalize(plane_normal);
	vec3 side = cross(t, n);
	float sl = length(side);
	// A segment running straight up the normal has no sideways direction in the plane; fall
	// back to anything perpendicular rather than collapsing the strip to zero width.
	side = sl > 1e-4 ? side / sl : normalize(cross(t, vec3(n.y, n.z, n.x)));
	VERTEX += side * (UV2.x * width_scale * 0.5 * UV.y);
	NORMAL = n;
	v_s = COLOR.b;
	v_bright = COLOR.r;
	// UV2.y packs the level in the integer part and the strand number (mod 40) in the
	// fraction, so each arc's burn gets its own noise phase.
	v_ph = (UV2.y - floor(UV2.y)) * 100.0 * 0.613;
}

void fragment() {
	float d = abs(UV.y);
	// Ragged across and along: a burn with a constant half width is a drawn line.
	float n1 = af_noise(UV.x * 2.6 + seed * 13.0 + v_ph);
	float n2 = af_noise(UV.x * 9.0 + seed * 29.0 + v_ph * 1.7);
	float half_w = clamp(0.45 + 0.5 * n1 - 0.25 * n2, 0.14, 0.80);
	// Soft from the centre line all the way out: the old profile was flat to 62% of the half
	// width and then dropped, which drew a hard-edged stroke.
	float q = d / half_w;
	float band = exp(-q * q * 3.2) * (1.0 - smoothstep(0.8, 1.0, d));
	// Patchy along its length: soot settles in blotches, a continuous stroke is a drawn line.
	float patch = 0.40 + 0.60 * smoothstep(0.25, 0.70, af_noise(UV.x * 6.0 + seed * 5.0 + v_ph * 2.3));
	band *= patch;
	// Both ends fade out, or the trail stops at a square edge.
	float ends = smoothstep(0.0, 0.12, v_s) * smoothstep(1.0, 0.86, v_s);
	// Lighter toward the tip, the same way the arc that drew it got thinner and dimmer: a burn
	// of even darkness end to end is the one thing that reads as a crack rather than a scorch.
	float taper = mix(1.0, 0.22, v_s);
	float alpha = clamp(scorch_alpha * scorch * band * ends * taper * (0.72 + 0.28 * n1), 0.0, 0.68);

	// Embers: short dots along the centre of the burn. UV.x is metres along the strand, so
	// the x40 scale puts a cell about 2.5 cm long and the high threshold lights only a few of
	// them - long lit runs read as cracks in lava, which is the look this replaced.
	float dots = smoothstep(0.70, 0.96, af_noise(UV.x * 40.0 + seed * 3.0 + v_ph * 0.4))
			* smoothstep(0.45, 0.82, af_noise(UV.x * 3.0 + seed * 7.0));
	float flick = 0.7 + 0.3 * af_noise(phase * 2.5 + v_ph);
	float heart = 1.0 - smoothstep(0.0, half_w * 0.3, d);
	vec3 add = ember_color.rgb * (glow_energy * 0.22 * embers * dots * heart * ends * flick * v_bright);

	ALBEDO = char_color.rgb * alpha + add * intensity;
	ALPHA = alpha;
}
