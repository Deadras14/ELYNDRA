// render_mode unshaded is used everywhere: Godot 4 drops EMISSION in unshaded, so the glow
// is written to ALBEDO.
//
// Every GLYPHLUX rune, bolt, circle and aura draws its own light this way: a near-white core,
// a coloured edge and a soft outer halo over the same distance field, instead of relying on
// WorldEnvironment glow (which reads differently on Compatibility - probe step 0 section A).

// Strength of the core, edge and halo bands at `sg_dist` (0 = on the line), each 0..1.
// `sg_core_w` / `sg_half_w` are the half widths of the white centre and of the coloured line,
// `sg_halo_w` the extra distance the halo reaches past the line.
// AA uses fwidth(dist) (NOTES.md decision 4) instead of a fixed epsilon, so the edge stays
// one pixel wide whether the line is near or far.
// Parameters are sg_-prefixed so they never shadow a uniform of the same (unprefixed) name
// the calling .gdshader declares - col_core / half_w / period and friends are exactly the
// names a real caller wants for its own uniforms (shader_audit.py's SHADOW check caught this
// the first time these were plain `half_w`/`halo_w`/`gain`).
vec3 sg_band3(float sg_dist, float sg_core_w, float sg_half_w, float sg_halo_w) {
	float aa = max(fwidth(sg_dist), 1e-5);
	float core = 1.0 - smoothstep(sg_core_w, sg_core_w + aa, sg_dist);
	float edge = 1.0 - smoothstep(sg_half_w, sg_half_w + aa, sg_dist);
	float halo = 1.0 - smoothstep(sg_half_w, sg_half_w + max(sg_halo_w, aa), sg_dist);
	return vec3(core, edge, halo);
}

// sg_band3 with the core fixed at 0.35 of the line's half width. A rune line is only 3-4 px
// wide at the store GIF's 640 px (PASS.md G4 caps it at 5) and 0.35 of that is under half a
// pixel, so the white core antialiases away and the line reads as its coloured edge alone -
// which is how a DARK rune ends up failing G3's "core L >= 0.55" on a sunlit body.
// The full pack's rune node calls sg_band3 with a wider core for exactly that reason; this wrapper keeps
// the old 0.35 so the probes measured with it still mean what they measured.
vec3 sg_band(float sg_dist, float sg_half_w, float sg_halo_w) {
	return sg_band3(sg_dist, sg_half_w * 0.35, sg_half_w, sg_halo_w);
}

// Blend-ready colour for the `blend_premul_alpha` screen composite: rgb = col*m, a = m.
// `blend_add` is for layers that never overlap (a single impact's core, say); anything that
// can stack (several runes, several bands of the same rune) must go through this instead.
// Probe step 0 section C: 6 add layers over Compatibility reach L > 0.97 on 8% of pixels by
// the 4th layer, but the same 6 screen layers never cross it.
vec4 sg_screen_out(vec3 sg_col, float sg_m) {
	return vec4(sg_col * sg_m, sg_m);
}

// Combines the core / edge / halo bands (sg_band's three components) into one colour.
// `sg_gain` is the palette's own `emission` multiplied by Glyphlux.renderer_gain() - the
// Compatibility brightness correction GDScript computes, since the shader cannot branch on
// which renderer it is running under.
// The three bands are nested - a pixel on the core is inside the edge and inside the halo - so
// each one contributes only the ring it owns. Adding them whole instead (what this did until
// step 2a) sums all three colours at the centre line, which on a DARK rune came to an ALBEDO of
// about (3.2, 1.5, 4.0): every line blew out to white and the school's own hue only survived in
// the halo. Measured on the step 2a A/B capture.
vec3 sg_compose(vec3 sg_core_c, vec3 sg_edge_c, vec3 sg_halo_c, vec3 sg_band, float sg_gain) {
	vec3 col = sg_core_c * sg_band.x
			+ sg_edge_c * max(sg_band.y - sg_band.x, 0.0)
			+ sg_halo_c * max(sg_band.z - sg_band.y, 0.0) * 0.6;
	return col * sg_gain;
}
