shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// GlyphluxCircle3D, style SUMMON: a summoning circle drawn on the floor, entirely as a distance
// field over one flat quad (no texture). Elements, outside in:
//   outer double ring with ticks between - a glyph band (one procedural glyph per sector,
//   turning) - inner double ring - a pentagram - a small ring of glyphs turning the other way -
//   the centre ring.
// draw_t (0..1) draws them in one after another, each sweeping round (the star stroke by
// stroke); charge brightens and quickens the pulse; flash is release()'s burst.
// The same pass darkens the floor inside the circle (premultiplied: rgb is the light it adds,
// alpha how much of the floor it hides), which is what lets a violet line read on daylit stone.

#include "res://addons/glyphlux_fx/shaders/glyphlux_noise.gdshaderinc"
#include "res://addons/glyphlux_fx/shaders/glyphlux_pattern.gdshaderinc"
#include "res://addons/glyphlux_fx/shaders/glyphlux_glow.gdshaderinc"
#include "res://addons/glyphlux_fx/shaders/glyphlux_circle_df.gdshaderinc"

uniform vec4 col_core: source_color = vec4(1.0);
uniform vec4 col_edge: source_color = vec4(0.55, 0.15, 0.75, 1.0);
uniform vec4 col_halo: source_color = vec4(0.4, 0.05, 0.55, 0.45);
uniform vec4 col_tint: source_color = vec4(0.03, 0.0, 0.05, 0.35);
uniform float emission: hint_range(0.0, 8.0) = 1.3;
uniform float glow_gain = 1.0;
// Step 7: how far past 1.0 the white core of each line goes (blooms under WorldEnvironment glow).
uniform float hdr = 1.0;

uniform float radius = 1.2;
// World metres, so a bigger circle does not get fatter lines (PASS.md M12's rule, here too).
uniform float line_w = 0.022;
uniform float halo_w = 0.07;
uniform float core_frac: hint_range(0.1, 0.9) = 0.4;
uniform float sg_time = 0.0;
uniform float draw_t: hint_range(0.0, 1.0) = 1.0;
uniform float charge: hint_range(0.0, 1.0) = 0.0;
uniform float flash: hint_range(0.0, 1.0) = 0.0;
uniform float fade: hint_range(0.0, 1.0) = 1.0;
uniform float spin = 0.0;
uniform float ground_dark: hint_range(0.0, 1.0) = 0.4;
uniform float pattern_seed = 0.0;
// 5 = pentagram (SUMMON), 6 = hexagram (ARCANE).
uniform int star_n: hint_range(5, 6) = 5;
// Camera-facing mode (the full pack's arcane sigil floating over a hit): the quad is laid
// out round `bb_center` in view space and pulled `bb_pull` toward the camera.
uniform bool billboard = false;
uniform vec3 bb_center = vec3(0.0);
uniform float bb_pull = 0.0;

varying vec2 v_p;

void vertex() {
	v_p = VERTEX.xz;
	if (billboard) {
		vec4 vc = VIEW_MATRIX * vec4(bb_center, 1.0);
		vc.xyz -= normalize(vc.xyz) * bb_pull;
		vc.xy += vec2(VERTEX.x, -VERTEX.z);
		POSITION = PROJECTION_MATRIX * vc;
	} else {
		// Written in both branches: a vertex() that writes POSITION anywhere loses the default
		// transform everywhere (step 3).
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	float R = radius;
	vec2 p = v_p;
	float r = length(p);
	// Step 7b: the floor / standing circles draw the three-weight figure (blind m14 item 9);
	// Mark3D's small billboard sigil keeps the step 3 figure, which is what reads at 0.26 m.
	float d;
	float flare = 0.0;
	if (billboard) {
		d = sg_circle_d(p, R, draw_t, spin, star_n, pattern_seed);
	} else {
		vec2 dd = sg_circle3_d(p, R, draw_t, spin, star_n, pattern_seed, line_w, sg_time);
		d = dd.x;
		flare = dd.y;
	}

	float live = fade * (1.0 - step(R * 1.02 + halo_w, r));
	float px = max(fwidth(r), 0.000001);
	float sub = min(1.0, line_w / px);
	vec3 band = sg_band3(d, line_w * 0.5 * core_frac, line_w * 0.5, halo_w);
	float pulse = 1.0 + (0.12 + 0.25 * charge) * sin(sg_time * mix(3.0, 9.0, charge) - r * 4.0);
	float gain = emission * glow_gain * (0.8 + 0.7 * charge + 2.0 * flash) * pulse * (1.0 + 1.4 * flare);
	vec3 col = sg_compose(col_core.rgb, col_edge.rgb, col_halo.rgb, band, gain);
	col += col_core.rgb * band.x * max(hdr - 1.0, 0.0) * gain;
	float a_glow = (band.y + (band.z - band.y) * clamp(col_halo.a * 1.6, 0.0, 1.0)) * sub * live;

	// Floor inside the circle goes dark and smoky.
	float n = sg_fbm3(vec3(p * 2.2, sg_time * 0.15 + pattern_seed), 3);
	float dark = ground_dark * (1.0 - smoothstep(R * 0.8, R * 1.0, r)) * mix(0.55, 1.25, n) * live * min(draw_t * 2.0, 1.0);
	// The line hides what is behind it; the halo mostly adds light. With the halo as opaque as
	// the line, the dense middle of a floating circle turned into a dark disc (step 3, arcane).
	float a_line = band.y * sub * live;
	float a_hide = a_line * 0.6 + max(a_glow - a_line, 0.0) * 0.2;
	ALBEDO = sg_safe3(col * a_glow + col_tint.rgb * dark * (1.0 - a_hide));
	ALPHA = sg_safe1(clamp(a_hide + dark * (1.0 - a_hide), 0.0, 1.0));
}
