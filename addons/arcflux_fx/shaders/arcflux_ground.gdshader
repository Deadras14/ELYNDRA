// ARCFLUX ground mark: one flat quad that combines an additive flash, an expanding ring and
// the soot left at the centre. Uses premultiplied alpha so dark and additive parts can live
// in the same draw call on every renderer.
// The flash is the floor lit by a point source at height h, not a painted disc; the ring is
// hollow; the burnt streaks and the warm embers are not here at all - they are drawn along the
// path the discharge crawled by arcflux_scorch.gdshader, so this quad can never read as a
// brown lump sitting on the floor.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.86, 0.93, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.24, 0.52, 1.0, 1.0);
uniform vec4 ember_color : source_color = vec4(1.0, 0.55, 0.25, 1.0);
uniform float core_energy = 5.0;
uniform float glow_energy = 2.2;
uniform float intensity = 1.0;
// Radial flash in the middle of the quad.
uniform float flash = 0.0;
uniform float flash_size : hint_range(0.05, 1.0) = 0.6;
// Ring at radius ring_radius (0..1 of the quad half size).
uniform float ring = 0.0;
uniform float ring_radius : hint_range(0.0, 1.0) = 0.5;
uniform float ring_width : hint_range(0.005, 0.5) = 0.06;
uniform float ring_breakup : hint_range(0.0, 1.0) = 0.5;
// Scorch darkening and embers.
uniform float scorch = 0.0;
uniform float scorch_size : hint_range(0.05, 1.0) = 0.8;
uniform float embers = 0.0;
// Field (ArcfluxField3D): the lit floor of an area effect, shaped to the area itself rather
// than to this quad. Disc (ellipse) or rounded box. Every length here is in metres, because a
// 6 x 1.2 m corridor trap stretches its quad 5:1 and noise sampled in quad space would draw
// features five times as long as they are wide - a smear, not a crackling floor. Defaults are
// all zero/off, so the nodes that only use the flash, the ring and the scorch above are
// bit-for-bit unchanged.
uniform float field = 0.0;
uniform bool field_box = false;
// Half size of this quad and of the area, in metres.
uniform vec2 field_quad_half = vec2(1.0);
uniform vec2 field_extent = vec2(0.9);
uniform float field_round = 0.3;
// Mottling features per metre.
uniform float field_noise = 1.6;
uniform float field_edge = 0.0;
uniform float field_edge_width = 0.05;
// Shape of the outside of the boundary: the tail is EDGE_OUT times the line's own width at
// EDGE_OUT_GAIN of its brightness, and the lit floor itself reaches EDGE_SPILL metres past the
// boundary before it starts to fall.
const float EDGE_OUT = 1.2;
const float EDGE_OUT_GAIN = 0.30;
const float EDGE_SPILL = 0.0;
uniform float seed = 0.0;
uniform float phase = 0.0;

float af_hash2(vec2 p) {
	p = mod(p, 1024.0);
	return fract(sin(dot(p, vec2(41.37, 289.13)) + 7.31) * 31718.927);
}

float af_noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = af_hash2(i);
	float b = af_hash2(i + vec2(1.0, 0.0));
	float c = af_hash2(i + vec2(0.0, 1.0));
	float d = af_hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float af_fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 4; i++) {
		v += af_noise2(p) * amp;
		p = p * 2.07 + vec2(5.3, 9.1);
		amp *= 0.5;
	}
	return v / 1.03125;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	vec2 sp = vec2(seed * 7.1, seed * 3.3);
	float n = af_fbm(q * 3.0 + sp);
	vec3 add = vec3(0.0);
	float alpha = 0.0;

	if (flash > 0.0) {
		// A point source of height h over a plane lights it as h^3 / (h^2 + r^2)^1.5. The old
		// Gaussian had a visible rim, which is what made the flash read as a blue plate glued
		// to the floor; this profile has none, and it keeps falling off out to the quad edge.
		float h = max(flash_size * 0.35, 1e-3);
		float f = (h * h * h) / pow(h * h + r * r, 1.5);
		// FLOOR_GAIN: the profile has no shoulder, so at full glow_energy it leaves every
		// pixel of a close-up frame above the white point and the floor reads as one flat
		// sheet - the lit pool has to fall off inside the frame to read as light at all.
		add += (glow_color.rgb * glow_energy * f * 0.35
				+ core_color.rgb * core_energy * pow(f, 6.0) * 0.3) * flash;
	}
	if (ring > 0.0) {
		// Sharp on the leading edge, trailing inward - a shock passing by, not a painted band.
		// Nothing fills the inside: the previous `inner` term is what made the mark a disc.
		float dr = (r - ring_radius) / ring_width;
		float band = exp(-max(dr, 0.0) * 6.0) * exp(min(dr, 0.0) * 1.6);
		// Gaps come from 2D noise over the quad, not from the angle: an angular mask makes
		// every gap a wedge pointing at the centre, so the ring reads as a cut pie.
		float brk = mix(1.0, smoothstep(0.25, 0.75,
				af_fbm(q * 4.0 + sp + vec2(phase * 0.35, -phase * 0.2))), ring_breakup);
		add += (glow_color.rgb * glow_energy * band
				+ core_color.rgb * core_energy * pow(band, 4.0) * 0.4) * brk * ring;
	}
	if (scorch > 0.0) {
		// Soot only, and only near the strike point. No cracks, no warm cast: the streaks that
		// carry the shape of the burn are the scorch trail mesh.
		float rr = r / scorch_size;
		alpha = max(alpha, 0.20 * scorch * (1.0 - smoothstep(0.15, 0.6, rr)) * (0.6 + 0.4 * n));
	}
	// `embers` is deliberately not drawn here. The uniform stays for the nodes that set it,
	// but every ember belongs to the scorch trail: any glow spread over this quad - warm or
	// cold - reads as a smudge painted around the strike rather than as something burning.
	if (field > 0.0 || field_edge > 0.0) {
		vec2 pm = q * field_quad_half;
		float sd;
		if (field_box) {
			vec2 b = max(field_extent - vec2(field_round), vec2(0.0));
			vec2 d2 = abs(pm) - b;
			sd = length(max(d2, vec2(0.0))) + min(max(d2.x, d2.y), 0.0) - field_round;
		} else {
			vec2 e = max(field_extent, vec2(1e-3));
			sd = (length(pm / e) - 1.0) * min(e.x, e.y);
		}
		// Patches of charged floor, not a pool of light. Two octaves at different scales run
		// through a threshold, so the fill has edges inside it and dark floor between them: a
		// smooth radial fill - which is what this started as - reads as a blue decal stuck to
		// the floor however well the arcs on top of it are drawn.
		// The lit floor spills a little past the boundary for the same reason: an area effect
		// that stops dead on a line reads as a decal, and on the far rim the 0.35 m ramp on the
		// inside is all the gradient there is.
		float inner = smoothstep(EDGE_SPILL, -0.35, sd);
		float n1 = af_fbm(pm * field_noise + sp + vec2(phase * 0.13, -phase * 0.09));
		float n2 = af_fbm(pm * field_noise * 2.7 + sp * 1.3 + vec2(-phase * 0.21, phase * 0.17));
		float cells = smoothstep(0.30, 0.78, n1 * 0.72 + n2 * 0.28);
		// Review 1208 (Field): the fill read as a painted rug. It now falls from the middle (for a box,
		// the distance inside the box) to nothing at the boundary, and the mottling is 0.4 as strong.
		float nd = sd <= 0.0 ? clamp(1.0 + sd / max(min(field_extent.x, field_extent.y), 1e-3), 0.0, 1.0) : 1.0;
		float fall = 1.0 - smoothstep(0.1, 0.8, nd);
		float mottle = 1.0 - 0.4 * (1.0 - (0.12 + 0.88 * cells));
		add += glow_color.rgb * glow_energy * 0.03 * field * inner * fall * mottle;
		// The boundary line is where the damage stops, so it has to be readable - but thin and
		// broken by the same noise, or it draws as a neon outline stuck to the floor.
		// Asymmetric: tight on the inside, with a long dim tail on the outside. Seen from a
		// shallow angle the far side of a 5 m disc runs about thirty pixels to the metre, so a
		// symmetric 4 cm line ends the area in a one-pixel step - and a one-pixel step along a
		// rim this foreshortened is a straight line across the top of the frame, which is what
		// the step 5 review called a circle cut off square (item 1).
		float wi = max(field_edge_width, 1e-4);
		float line = sd <= 0.0 ? exp(sd / wi) : exp(-sd / (wi * EDGE_OUT)) * EDGE_OUT_GAIN;
		float brk = smoothstep(0.30, 0.70, af_fbm(pm * field_noise * 1.8 + sp * 1.7
				+ vec2(-phase * 0.35, phase * 0.22)));
		add += (glow_color.rgb * glow_energy * 0.55 + core_color.rgb * core_energy * 0.06)
				* line * (0.18 + 0.82 * brk) * field_edge;
	}
	// The radial taper would cut the corners off a box-shaped field (r reaches 1.41 there), so
	// a field tapers on the square instead: whatever is left of the fill and of the boundary
	// line at the quad's own border has to reach zero before it, or the border - a straight
	// line in world space, and a horizontal one across the far side of the frame - cuts the
	// rim of the area off in a hard step (the step 5 review, item 1).
	float edge = 1.0 - smoothstep(0.9, 1.0, r);
	if (field > 0.0 || field_edge > 0.0) {
		edge = 1.0 - smoothstep(0.80, 0.98, max(abs(q.x), abs(q.y)));
	}
	ALBEDO = add * intensity * edge;
	ALPHA = alpha * edge;
}
