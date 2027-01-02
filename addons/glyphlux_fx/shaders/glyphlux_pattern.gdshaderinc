// GLYPHLUX triplanar procedural runes. No texture, no imported mesh: every line, grid, ring
// and branch is a distance field evaluated from the world-space position the caller passes
// in. This file declares no uniforms of its own (NOTES.md decision 4/5) - the calling
// .gdshader owns `period`, `half_w` and friends and hands the numbers down. Function
// parameters are sg_-prefixed so they never shadow those caller uniforms (shader_audit.py's
// SHADOW check).

#include "res://addons/glyphlux_fx/shaders/glyphlux_noise.gdshaderinc"

// AA'd line mask from a signed distance `sg_d` (already in the same units as `sg_half_w`).
// fwidth(d) sizes the antialiased edge to one screen pixel regardless of distance, and once
// the line's own width drops under one pixel, the mask is faded instead of kept hard-edged
// (min(1.0, half_w*2.0/fwidth(d))) so a line far away thins into nothing rather than
// aliasing into a moiré of flickering dots (probe step 0 section B, 10 m+).
float sg_line_aa(float sg_d, float sg_half_w) {
	float px = max(fwidth(sg_d), 1e-6);
	float mask = 1.0 - smoothstep(sg_half_w, sg_half_w + px, abs(sg_d));
	float sub_px_fade = min(1.0, (sg_half_w * 2.0) / px);
	return mask * sub_px_fade;
}

// World-space triplanar grid line mask. `sg_wpos`/`sg_wnrm` are world position and normal
// (the caller transforms by MODEL_MATRIX before calling this); `sg_period` is the world
// -space spacing between lines, `sg_half_w` the line half width, both in the same world
// units.
float sg_grid(vec3 sg_wpos, vec3 sg_wnrm, float sg_period, float sg_half_w) {
	vec3 w = sg_wnrm * sg_wnrm;
	vec3 p = sg_wpos / max(sg_period, 0.0001);
	vec3 g = abs(fract(p) - 0.5) * sg_period;
	float dx = min(g.y, g.z);
	float dy = min(g.x, g.z);
	float dz = min(g.x, g.y);
	float d = dx * w.x + dy * w.y + dz * w.z;
	return sg_line_aa(d, sg_half_w);
}

// Concentric rings around `sg_wpos`'s projection onto the plane perpendicular to `sg_wnrm`,
// centred at `sg_center`. `sg_period` is the ring spacing, `sg_half_w` the line half width.
float sg_rings(vec3 sg_wpos, vec3 sg_wnrm, vec3 sg_center, float sg_period, float sg_half_w) {
	vec3 rel = sg_wpos - sg_center;
	vec3 n = normalize(sg_wnrm);
	vec3 flat_rel = rel - n * dot(rel, n);
	float r = length(flat_rel);
	float d = abs(fract(r / max(sg_period, 0.0001) - 0.5) - 0.5) * sg_period;
	return sg_line_aa(d, sg_half_w);
}

// Branching veins: follows the Voronoi cell edges (sg_voronoi3's second component), masked
// to a fraction of edges by `sg_seed` so the branches look sparse rather than a full cell
// wall.
float sg_branch(vec3 sg_wpos, vec3 sg_wnrm, float sg_period, float sg_half_w, float sg_seed) {
	vec3 p = sg_wpos / max(sg_period, 0.0001);
	vec2 v = sg_voronoi3(p);
	float d = v.y * sg_period;
	float mask = sg_line_aa(d, sg_half_w);
	vec3 cell = floor(p);
	float keep = step(0.45, sg_hash31(cell + vec3(sg_seed, sg_seed * 1.7, sg_seed * 2.3)));
	return mask * keep;
}

// ---------------------------------------------------------------- step 2a: signed distances
// The mask functions above answer "is this pixel on a line". The full pack's rune node needs the
// *distance* to the nearest line instead, because its core / edge / halo bands
// (sg_band in glyphlux_glow.gdshaderinc) are three thresholds on one distance field: a mask
// has already thrown that away. Every function below returns metres (same units as wpos),
// 0 on the line's centre line, growing outward, and is evaluated in WORLD space so the line
// width does not change when the parent is scaled (PASS.md M12, probe step 0 section E).

const float SG_TAU = 6.2831853;

// Distance to the nearest edge of a unit-hexagon lattice, scaled to `sg_period`. The HOLY
// school's "sacred geometry" layer.
float sg_p_hex(vec2 sg_p, float sg_period) {
	vec2 q = sg_p / max(sg_period, 0.0001);
	vec2 hs = vec2(1.0, 1.7320508);
	vec2 a = mod(q, hs) - hs * 0.5;
	vec2 b = mod(q - hs * 0.5, hs) - hs * 0.5;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	vec2 ap = abs(gv);
	float c = max(dot(ap, normalize(vec2(1.0, 1.7320508))), ap.x);
	return (0.5 - c) * sg_period;
}

// Straight "circuit" runs: a line every period along one axis, and a line along the other
// axis only on about half the columns (hashed by `sg_seed`), so the result reads as an
// engraved circuit rather than graph paper.
float sg_p_circuit(vec2 sg_p, float sg_period, float sg_seed) {
	vec2 q = sg_p / max(sg_period, 0.0001);
	float gy = abs(fract(q.y) - 0.5);
	float gx = abs(fract(q.x) - 0.5);
	float keep = step(0.45, sg_hash21(vec2(floor(q.x), sg_seed)));
	float dv = mix(0.5, gx, keep);
	// Short right-angle stubs hanging off the long runs: every other cell, half a period long.
	float stub_keep = step(0.62, sg_hash21(vec2(floor(q.x) * 1.7, floor(q.y) + sg_seed)));
	float ds = max(abs(fract(q.y) - 0.5) - 0.28, abs(fract(q.x) - 0.5) * 0.0) + (1.0 - stub_keep) * 0.5;
	return min(min(gy, dv), ds) * sg_period;
}

// Step 7b (blind m14 item 6: "the blessed knight reads as gold glitter"): circuit traces as
// the cell walls of a Voronoi diagram measured in Manhattan distance - walls that run straight
// and turn at right angles or 45 degrees - with about a third of the walls dropped so the traces
// end like printed wiring, and a small round pad on some cell centres.
float sg_p_mvor(vec2 sg_p, float sg_period, float sg_seed) {
	vec2 q = sg_p / max(sg_period, 0.0001);
	vec2 ci = floor(q);
	vec2 cf = fract(q);
	float d1 = 1000.0;
	float d2 = 1000.0;
	vec2 id1 = vec2(0.0);
	vec2 id2 = vec2(0.0);
	vec2 o1 = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 id = ci + g;
			vec2 o = vec2(sg_hash21(id + sg_seed * 1.37), sg_hash21(id * 1.71 + sg_seed + 5.3)) * 0.8 + 0.1;
			vec2 rr = g + o - cf;
			float dm = abs(rr.x) + abs(rr.y);
			if (dm < d1) {
				d2 = d1;
				id2 = id1;
				d1 = dm;
				id1 = id;
				o1 = rr;
			} else if (dm < d2) {
				d2 = dm;
				id2 = id;
			}
		}
	}
	float wall = (d2 - d1) * 0.5;
	// Drop a wall by the pair of cells it separates (the same answer from both sides).
	vec2 lo = min(id1, id2);
	vec2 hi = max(id1, id2);
	float keep = step(0.34, sg_hash21(lo * 3.1 + hi * 7.7 + sg_seed));
	wall = mix(0.5, wall, keep);
	float pad = sg_hash21(id1 * 2.3 + sg_seed + 11.0) > 0.62 ? abs(length(o1) - 0.09) : 0.5;
	return min(wall, pad) * sg_period;
}

// Triplanar blend of a 2D pattern. `sg_kind` 0 = hex, 1 = circuit. Weights are |n|^8 so the
// dominant plane really dominates: squared weights (what sg_grid above uses for a mask) smear
// two patterns together on any 45-degree face, and even |n|^4 left dark blobs wherever all
// three plane distances happened to be small at once (step 2a, second A/B capture).
float sg_tri_d(vec3 sg_wpos, vec3 sg_wnrm, float sg_period, float sg_seed, int sg_kind) {
	vec3 n = abs(normalize(sg_wnrm));
	vec3 w = n * n * n * n;
	w = w * w;
	w /= max(w.x + w.y + w.z, 0.0001);
	vec3 d = vec3(0.0);
	if (sg_kind == 0) {
		d.x = sg_p_hex(sg_wpos.zy, sg_period);
		d.y = sg_p_hex(sg_wpos.xz, sg_period);
		d.z = sg_p_hex(sg_wpos.xy, sg_period);
	} else if (sg_kind == 2) {
		d.x = sg_p_mvor(sg_wpos.zy, sg_period, sg_seed);
		d.y = sg_p_mvor(sg_wpos.xz, sg_period, sg_seed + 3.0);
		d.z = sg_p_mvor(sg_wpos.xy, sg_period, sg_seed + 7.0);
	} else {
		d.x = sg_p_circuit(sg_wpos.zy, sg_period, sg_seed);
		d.y = sg_p_circuit(sg_wpos.xz, sg_period, sg_seed + 3.0);
		d.z = sg_p_circuit(sg_wpos.xy, sg_period, sg_seed + 7.0);
	}
	return dot(d, w);
}

// DARK: branching veins. Two levels of voronoi cell edges in world space, the cells stretched
// along Y so the walls run downward (the curse creeps down the body), the second level kept
// only in some cells so the branches get finer instead of turning into a full honeycomb.
float sg_dark_d(vec3 sg_wpos, float sg_period, float sg_seed) {
	// 1.6x the caller's period: at the period the AABB hands down, two levels of voronoi walls
	// covered the body in a net rather than in veins (step 2a, first A/B capture).
	vec3 q = sg_wpos / max(sg_period * 1.6, 0.0001);
	q.y *= 0.5;
	vec3 o = vec3(sg_seed, sg_seed * 1.7, sg_seed * 2.3);
	float d1 = sg_voronoi3(q + o).y * sg_period * 1.6;
	vec3 q2 = q * 2.4;
	float d2 = sg_voronoi3(q2 + o * 1.3).y * sg_period * 1.6 / 2.4;
	float keep = step(0.62, sg_hash31(floor(q2) + o));
	return min(d1, mix(1000.0, d2, keep));
}

// ARCANE: concentric rings centred on the hit, radial ticks between them and short glyph bars
// in one band, the whole thing turning slowly (`sg_spin` radians). Spherical radius, so on a
// curved body the rings read as rings around the hit point from every angle.
float sg_arcane_d(vec3 sg_wpos, vec3 sg_center, float sg_period, float sg_seed, float sg_spin) {
	vec3 rel = sg_wpos - sg_center;
	float r = max(length(rel), 0.0001);
	float d_ring = abs(fract(r / max(sg_period, 0.0001) - 0.5) - 0.5) * sg_period;
	float ang = atan(rel.x, rel.z + 1e-7) + sg_spin;
	float sectors = 20.0;
	float s = ang / SG_TAU * sectors;
	float band = fract(r / max(sg_period, 0.0001));
	// Ticks: only in the outer half of each ring gap, so they hang off the rings.
	float tick_live = step(0.55, band) * step(0.5, sg_hash21(vec2(floor(s), floor(r / sg_period) + sg_seed)));
	float d_tick = abs(fract(s) - 0.5) * SG_TAU * r / sectors + (1.0 - tick_live) * 1000.0;
	// Glyph bars: a short chord inside every third ring gap.
	float glyph_live = step(0.62, sg_hash21(vec2(floor(s) * 1.3, floor(r / sg_period) * 2.1 + sg_seed)));
	float d_glyph = max(abs(band - 0.28) * sg_period, (abs(fract(s) - 0.5) - 0.22) * SG_TAU * r / sectors) + (1.0 - glyph_live) * 1000.0;
	return min(min(d_ring, d_tick), d_glyph);
}

// The rune distance field for one school: HOLY 0, DARK 1, ARCANE 2 (Glyphlux.School's order).
// PASS.md M4 asks the three to be recognisable with the colour removed, so these are three
// different constructions, not one pattern in three hues.
float sg_school_d(vec3 sg_wpos, vec3 sg_wnrm, vec3 sg_center, float sg_period, int sg_school, float sg_seed, float sg_spin) {
	if (sg_school == 1) {
		return sg_dark_d(sg_wpos, sg_period, sg_seed);
	}
	if (sg_school == 2) {
		return sg_arcane_d(sg_wpos, sg_center, sg_period, sg_seed, sg_spin);
	}
	// Step 7b: Manhattan-Voronoi circuit traces (the hex lattice read as glitter, blind m14).
	return sg_tri_d(sg_wpos, sg_wnrm, sg_period * 1.9, sg_seed, 2);
}
