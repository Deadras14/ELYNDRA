// GLYPHLUX magic circle as a distance field, shared by the 3D circle (glyphlux_circle) and the
// 2D one (glyphlux_circle_2d) so the two draw the very same figure. Units are whatever the
// caller's `sg_p` and `sg_r` are in (metres in 3D, pixels in 2D). Elements, outside in:
//   outer double ring with ticks - a band of procedural glyphs - inner double ring - a star
//   (pentagram, or hexagram for sg_star_n 6) drawn stroke by stroke - a small counter-turning
//   glyph ring - the centre ring.
// sg_draw (0..1) draws them in one after another, each sweeping round.
// Needs glyphlux_noise.gdshaderinc (sg_hash21) and SG_TAU (glyphlux_pattern.gdshaderinc).

// x = distance to segment a-b, y = how far along it the closest point is (0..1).
vec2 sg_seg(vec2 sg_q, vec2 sg_a, vec2 sg_b) {
	vec2 pa = sg_q - sg_a;
	vec2 ba = sg_b - sg_a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.000001), 0.0, 1.0);
	return vec2(length(pa - ba * h), h);
}

// Reveal 0..1 of an element drawn between draw = t0 and t1.
float sg_rev(float sg_draw, float sg_t0, float sg_t1) {
	return clamp((sg_draw - sg_t0) / max(sg_t1 - sg_t0, 0.0001), 0.0, 1.0);
}

// One glyph in a sector cell: uv = (along the arc, across the band), h the band's half
// height, w the cell width. Up to four strokes picked by the cell's hash.
float sg_glyph(vec2 sg_uv, float sg_cell, float sg_h, float sg_w, float sg_seed) {
	float d = 1000.0;
	float k1 = sg_hash21(vec2(sg_cell, 1.3 + sg_seed));
	float k2 = sg_hash21(vec2(sg_cell, 7.1 + sg_seed));
	float k3 = sg_hash21(vec2(sg_cell, 3.7 + sg_seed));
	float k4 = sg_hash21(vec2(sg_cell, 9.9 + sg_seed));
	float hw = sg_w * 0.32;
	if (k1 > 0.25) { d = min(d, sg_seg(sg_uv, vec2(0.0, -sg_h * 0.75), vec2(0.0, sg_h * 0.75)).x); }
	if (k2 > 0.45) { d = min(d, sg_seg(sg_uv, vec2(-hw, sg_h * 0.45 * sign(k2 - 0.7)), vec2(hw, sg_h * 0.45 * sign(k2 - 0.7))).x); }
	if (k3 > 0.5) { d = min(d, sg_seg(sg_uv, vec2(-hw, -sg_h * 0.7), vec2(hw, sg_h * 0.7)).x); }
	if (k4 > 0.6) { d = min(d, abs(length(sg_uv - vec2(0.0, sg_h * 0.2 * sign(k4 - 0.8))) - sg_h * 0.28)); }
	return d;
}

// Distance from sg_p to the nearest drawn line of the circle of radius sg_r.
float sg_circle_d(vec2 sg_p, float sg_r, float sg_draw, float sg_spin, int sg_star_n, float sg_seed) {
	float R = sg_r;
	float r = length(sg_p);
	float ang = atan(sg_p.y, sg_p.x + 1e-7);
	float a01 = fract(ang / SG_TAU + 0.25);
	float d = 1000.0;

	// 1 outer double ring + ticks (0.00-0.30)
	float rv1 = sg_rev(sg_draw, 0.0, 0.3);
	float d1 = min(abs(r - R * 0.97), abs(r - R * 0.915));
	float tick_s = (ang + sg_spin * 0.3) / SG_TAU * 72.0;
	float d_tick = max(abs(fract(tick_s) - 0.5) * SG_TAU * r / 72.0, abs(r - R * 0.9425) - R * 0.016);
	d1 = min(d1, d_tick);
	d = min(d, a01 < rv1 ? d1 : 1000.0);

	// 2 glyph band between 0.90 R and 0.74 R, turning (0.15-0.55)
	float rv2 = sg_rev(sg_draw, 0.15, 0.55);
	float rc = R * 0.82;
	float bh = R * 0.06;
	float sectors = 28.0;
	float s2 = (ang + sg_spin) / SG_TAU * sectors;
	float cellw = SG_TAU * rc / sectors;
	vec2 guv = vec2((fract(s2) - 0.5) * cellw, r - rc);
	float d2 = abs(r - rc) < bh * 1.3 ? sg_glyph(guv, floor(s2), bh, cellw, sg_seed) : 1000.0;
	d = min(d, a01 < rv2 ? d2 : 1000.0);

	// 3 inner double ring (0.3-0.6)
	float rv3 = sg_rev(sg_draw, 0.3, 0.6);
	float d3 = min(abs(r - R * 0.72), abs(r - R * 0.665));
	d = min(d, (1.0 - a01) < rv3 ? d3 : 1000.0);

	// 4 star inscribed in 0.665 R, stroke by stroke (0.45-0.85)
	float sn = float(sg_star_n);
	float rv4 = sg_rev(sg_draw, 0.45, 0.85) * sn;
	float rs = R * 0.665;
	for (int k = 0; k < 6; k++) {
		if (k >= sg_star_n) { break; }
		float a0 = SG_TAU * float(k) / sn + 1.5708 + sg_spin * 0.15;
		float a1 = SG_TAU * float(k + 2) / sn + 1.5708 + sg_spin * 0.15;
		vec2 sd = sg_seg(sg_p, vec2(cos(a0), sin(a0)) * rs, vec2(cos(a1), sin(a1)) * rs);
		float shown = clamp(rv4 - float(k), 0.0, 1.0);
		d = min(d, sd.y <= shown && shown > 0.0 ? sd.x : 1000.0);
	}

	// 5 small glyph ring turning the other way + centre ring (0.6-1.0)
	float rv5 = sg_rev(sg_draw, 0.6, 1.0);
	float rc5 = R * 0.3;
	float s5 = (ang - sg_spin * 1.6) / SG_TAU * 12.0;
	float cw5 = SG_TAU * rc5 / 12.0;
	float d5 = abs(r - rc5) < R * 0.05 ? sg_glyph(vec2((fract(s5) - 0.5) * cw5, r - rc5), floor(s5) + 50.0, R * 0.035, cw5, sg_seed) : 1000.0;
	d5 = min(d5, min(abs(r - R * 0.37), abs(r - R * 0.13)));
	d = min(d, a01 < rv5 ? d5 : 1000.0);
	return d;
}

// ---------------------------------------------------------------- step 7b: the 3D circle
// Blind m14 item 9: "one line weight, runes are sticks, no white core". The 3D circle draws this
// figure instead (the 2D circle and Mark3D's small floating sigil keep sg_circle_d above):
//   three weights - hairline double rings, one heavy ring that carries a white core, the runes -
//   runes built from 4-6 strokes that include arcs, hooks and small rings, a denser rune band,
//   rings turning in alternate directions, and now and then one rune flaring.
// Returns x = distance already shifted by the element's own half-width offset (so the caller's
// one line width draws three weights), y = 0..1 flare of the rune under the pixel.

// Distance to an arc of radius sg_ar round sg_c from angle sg_a0 to sg_a1 (radians, a0 < a1).
float sg_arc(vec2 sg_q, vec2 sg_c, float sg_ar, float sg_a0, float sg_a1) {
	vec2 v = sg_q - sg_c;
	float a = atan(v.y, v.x + 1e-7);
	float mid = (sg_a0 + sg_a1) * 0.5;
	float half_span = (sg_a1 - sg_a0) * 0.5;
	float rel = a - mid;
	rel = rel - SG_TAU * floor((rel + 3.14159265) / SG_TAU);
	float ac = mid + clamp(rel, -half_span, half_span);
	return length(sg_q - sg_c - vec2(cos(ac), sin(ac)) * sg_ar);
}

// One rune in a cell: uv = (along the arc, across the band), h = band half height, w = cell
// width. A stem plus 3-5 of: a bowl (half circle) on either side, a hook over the top, a
// diagonal, a cross bar, a small ring at the foot, a chevron. Hashed per cell.
float sg_rune(vec2 sg_uv, float sg_cell, float sg_h, float sg_w, float sg_seed) {
	float k0 = sg_hash21(vec2(sg_cell, 1.3 + sg_seed));
	float k1 = sg_hash21(vec2(sg_cell, 7.1 + sg_seed));
	float k2 = sg_hash21(vec2(sg_cell, 3.7 + sg_seed));
	float k3 = sg_hash21(vec2(sg_cell, 9.9 + sg_seed));
	float k4 = sg_hash21(vec2(sg_cell, 5.3 + sg_seed));
	float k5 = sg_hash21(vec2(sg_cell, 2.9 + sg_seed));
	float hw = min(sg_w * 0.3, sg_h * 0.62);
	float hh = sg_h * 0.78;
	float sx = (k0 - 0.5) * hw * 0.5;
	float d = sg_seg(sg_uv, vec2(sx, -hh), vec2(sx, hh)).x;
	float side = k1 > 0.5 ? 1.0 : -1.0;
	if (k1 > 0.2) {
		// bowl: a half circle on one side of the stem, upper or lower half
		float by = (k2 > 0.5 ? 0.38 : -0.38) * hh;
		d = min(d, side > 0.0 ? sg_arc(sg_uv, vec2(sx, by), hh * 0.38, -1.5708, 1.5708) : sg_arc(sg_uv, vec2(sx, by), hh * 0.38, 1.5708, 4.7124));
	}
	if (k2 > 0.35 && k2 < 0.85) {
		// hook over the top
		d = min(d, sg_arc(sg_uv, vec2(sx - side * hw * 0.35, hh * 0.72), hw * 0.38, side > 0.0 ? 0.0 : 1.5708, side > 0.0 ? 1.5708 : 3.14159));
	}
	if (k3 > 0.45) {
		d = min(d, sg_seg(sg_uv, vec2(-hw, -hh * 0.55), vec2(hw, hh * 0.15 * sign(k3 - 0.7))).x);
	}
	if (k3 < 0.4) {
		d = min(d, sg_seg(sg_uv, vec2(-hw * 0.8, hh * 0.1), vec2(hw * 0.8, hh * 0.1)).x);
	}
	if (k4 > 0.55) {
		d = min(d, abs(length(sg_uv - vec2(sx + side * hw * 0.55, -hh * 0.72)) - hh * 0.16));
	}
	if (k5 > 0.6) {
		d = min(d, sg_seg(sg_uv, vec2(-hw * 0.7, hh * 0.95), vec2(sx, hh * 0.55)).x);
		d = min(d, sg_seg(sg_uv, vec2(hw * 0.7, hh * 0.95), vec2(sx, hh * 0.55)).x);
	}
	return d;
}

vec2 sg_circle3_d(vec2 sg_p, float sg_r, float sg_draw, float sg_spin, int sg_star_n, float sg_seed, float sg_lw, float sg_t) {
	float R = sg_r;
	float r = length(sg_p);
	float ang = atan(sg_p.y, sg_p.x + 1e-7);
	float a01 = fract(ang / SG_TAU + 0.25);
	float thin = sg_lw * 0.28;   // hairlines draw at ~45 % of the line width
	float heavy = -sg_lw * 0.3;  // the heavy ring at ~1.6x, wide enough for a white core
	float d = 1000.0;
	float flare = 0.0;

	// 1 outer: hairline pair, the heavy ring, ticks turning backwards (0.00-0.30)
	float rv1 = sg_rev(sg_draw, 0.0, 0.3);
	float d1 = min(abs(r - R * 0.985), abs(r - R * 0.962)) + thin;
	d1 = min(d1, abs(r - R * 0.93) + heavy);
	float tick_s = (ang - sg_spin * 0.35) / SG_TAU * 96.0;
	float tick_long = step(0.75, fract(floor(tick_s) / 4.0));
	float d_tick = max(abs(fract(tick_s) - 0.5) * SG_TAU * r / 96.0, abs(r - R * 0.9) - R * mix(0.008, 0.018, tick_long)) + thin;
	d1 = min(d1, d_tick);
	d = min(d, a01 < rv1 ? d1 : 1000.0);

	// 2 rune band between 0.885 R and 0.745 R, turning forwards (0.15-0.55)
	float rv2 = sg_rev(sg_draw, 0.15, 0.55);
	float rc = R * 0.815;
	float bh = R * 0.055;
	float sectors = 36.0;
	float s2 = (ang + sg_spin) / SG_TAU * sectors;
	float cellw = SG_TAU * rc / sectors;
	vec2 guv = vec2((fract(s2) - 0.5) * cellw, r - rc);
	float cell = floor(s2);
	cell = cell - sectors * floor(cell / sectors);
	float d2 = abs(r - rc) < bh * 1.4 ? sg_rune(guv, cell, bh, cellw, sg_seed) : 1000.0;
	float fl = step(0.94, sg_hash21(vec2(cell, floor(sg_t * 1.7) + sg_seed)));
	if (a01 < rv2 && d2 < d) {
		d = d2;
		flare = fl;
	}
	d = min(d, a01 < rv2 ? min(abs(r - R * 0.875), abs(r - R * 0.755)) + thin : 1000.0);

	// 3 inner rings: heavy ring and a hairline just inside (0.3-0.6)
	float rv3 = sg_rev(sg_draw, 0.3, 0.6);
	float d3 = min(abs(r - R * 0.71) + heavy * 0.6, abs(r - R * 0.675) + thin);
	d = min(d, (1.0 - a01) < rv3 ? d3 : 1000.0);

	// 4 star inscribed in 0.675 R, hairline double strokes (0.45-0.85)
	float sn = float(sg_star_n);
	float rv4 = sg_rev(sg_draw, 0.45, 0.85) * sn;
	float rs = R * 0.675;
	for (int k = 0; k < 6; k++) {
		if (k >= sg_star_n) { break; }
		float a0 = SG_TAU * float(k) / sn + 1.5708 + sg_spin * 0.15;
		float a1 = SG_TAU * float(k + 2) / sn + 1.5708 + sg_spin * 0.15;
		vec2 sd = sg_seg(sg_p, vec2(cos(a0), sin(a0)) * rs, vec2(cos(a1), sin(a1)) * rs);
		float shown = clamp(rv4 - float(k), 0.0, 1.0);
		float ds = abs(sd.x - sg_lw * 0.9) + thin;
		d = min(d, sd.y <= shown && shown > 0.0 ? ds : 1000.0);
	}

	// 5 inner rune ring turning backwards, the hub rings (0.6-1.0)
	float rv5 = sg_rev(sg_draw, 0.6, 1.0);
	float rc5 = R * 0.3;
	float n5 = 14.0;
	float s5 = (ang - sg_spin * 1.6) / SG_TAU * n5;
	float cw5 = SG_TAU * rc5 / n5;
	float c5 = floor(s5);
	c5 = c5 - n5 * floor(c5 / n5) + 50.0;
	float d5 = abs(r - rc5) < R * 0.05 ? sg_rune(vec2((fract(s5) - 0.5) * cw5, r - rc5), c5, R * 0.034, cw5, sg_seed) + sg_lw * 0.1 : 1000.0;
	d5 = min(d5, abs(r - R * 0.37) + heavy * 0.5);
	d5 = min(d5, abs(r - R * 0.235) + thin);
	d5 = min(d5, abs(r - R * 0.12) + thin);
	d = min(d, a01 < rv5 ? d5 : 1000.0);
	return vec2(max(d, 0.0), flare);
}
