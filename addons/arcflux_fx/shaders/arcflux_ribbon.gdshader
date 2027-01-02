// ARCFLUX ribbon: camera-facing strips for bolts, arcs and sparks.
// Geometry comes from ArcfluxRibbon; see that script for the vertex layout.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(0.86, 0.93, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.24, 0.52, 1.0, 1.0);
uniform float core_energy = 5.0;
uniform float glow_energy = 2.2;
// Core width as a fraction of the full ribbon width.
uniform float core_ratio : hint_range(0.02, 1.0) = 0.45;
// Width of the Lorentzian bleed around the core, as a multiple of the core width.
// Higher values tighten it; 2.4 is the width the pre-1.1.0 cone showed.
uniform float glow_falloff : hint_range(0.5, 8.0) = 2.4;
uniform float width_scale = 1.0;
// Core never gets thinner than this many pixels; energy is conserved when widened.
uniform float min_core_pixels = 1.25;
uniform float intensity = 1.0;
// Multiplies only the white-hot core; lowering it leaves the coloured afterglow.
uniform float core_gain = 1.0;
// Extra multiplier for branch strands (level >= 1).
uniform float branch_intensity = 1.0;
// Leader head position in reveal units. Values above 1 show the whole channel.
uniform float reveal = 2.0;
// Brightness noise travelling along the strand.
uniform float crackle : hint_range(0.0, 1.0) = 0.35;
uniform float crackle_scale = 3.0;
uniform float phase = 0.0;
uniform float seed = 0.0;
// Strands flagged as halo (COLOR.a > 0.5) draw only a wide soft glow.
// The halo strip is the long coloured tail of the bleed. halo_falloff is the width of its
// Lorentzian as a fraction of the strip's half width: 2.0 keeps the tail long without letting
// the strip flatten into the pale sheet a near-constant profile draws inside a bowed channel.
uniform float halo_gain = 0.22;
uniform float halo_falloff = 2.0;
// Fades both ends of each strand over this fraction of its length.
uniform float end_fade : hint_range(0.0, 0.5) = 0.0;
// Breaks the channel into beads as it dies, so it never thins down to an even grey wire.
// 0 leaves the channel continuous.
uniform float decay : hint_range(0.0, 1.0) = 0.0;
// Position (in reveal units) of a return stroke running back up the channel; it triples the
// brightness within 0.08 either side. Negative disables it.
uniform float return_front = -1.0;

varying float v_bright;
varying float v_reveal;
varying float v_s;
varying float v_level;
varying float v_energy;
varying float v_halo;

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
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 t = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5;
	vec3 view_dir = ortho ? vec3(0.0, 0.0, -1.0) : normalize(p);
	vec3 side = cross(t, view_dir);
	float sl = length(side);
	side = sl > 1e-5 ? side / sl : vec3(1.0, 0.0, 0.0);
	float scale = length(MODEL_MATRIX[0].xyz);
	float w = UV2.x * scale * width_scale;
	float px = 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y) * (ortho ? 1.0 : max(-p.z, 0.001));
	float w_min = min_core_pixels * px / max(core_ratio, 0.02);
	float w2 = max(w, w_min);
	v_energy = w / w2;
	VERTEX = p + side * (w2 * 0.5 * UV.y);
	NORMAL = vec3(0.0, 0.0, 1.0);
	v_bright = COLOR.r;
	v_reveal = COLOR.g;
	v_s = COLOR.b;
	v_level = UV2.y;
	v_halo = COLOR.a;
}

void fragment() {
	float d = abs(UV.y);
	// UV2.y packs the level in the integer part and the strand number (mod 40) in the fraction.
	float lvl = floor(v_level);
	float ph = (v_level - lvl) * 100.0 * 0.613;
	// Two noise scales along the channel: the coarse one flickers the brightness, the fine one
	// also breathes the core width so the white thread is never a constant-width band.
	float n1 = af_noise(UV.x * crackle_scale + seed * 37.0 + phase + ph);
	float n2 = af_noise(UV.x * (crackle_scale / 0.31) + seed * 19.0 + phase * 0.45 + ph);
	float n = mix(n1, n2, 0.4);
	float cr = max(core_ratio * (0.7 + 0.6 * n2), 0.01);
	// Core: a Gaussian thread that blows out to white. Bleed: a Lorentzian, whose long tail is
	// what reads as light spilling into the air instead of as the wall of a tube.
	float core = exp(-(d / (0.6 * cr)) * (d / (0.6 * cr)));
	float gw = glow_falloff * (1.6 / 2.4) * cr;
	float g_edge = 1.0 / (1.0 + (1.0 / gw) * (1.0 / gw));
	float halo = max(1.0 / (1.0 + (d / gw) * (d / gw)) - g_edge, 0.0) / max(1.0 - g_edge, 1e-4);
	// The slope is not zero at the strip edge, so the bleed showed a rim (a tube). Roll it off
	// to zero over the outer 45% (review 1208, C2).
	halo *= 1.0 - smoothstep(0.55, 1.0, d);
	float branch = lvl > 0.5 ? branch_intensity : 1.0;
	float head = 1.0 - smoothstep(reveal - 0.03, reveal, v_reveal);
	float tip = 1.0 + 3.0 * exp(-max(reveal - v_reveal, 0.0) * 60.0) * step(reveal, 1.0);
	float crk = mix(1.0, 0.5 + 1.0 * n, crackle);
	float ends = 1.0;
	if (end_fade > 0.0) {
		ends = smoothstep(0.0, end_fade, v_s) * smoothstep(1.0, 1.0 - end_fade, v_s);
	}
	// Dying channels break into beads rather than fading as a whole.
	float n_bead = af_noise(UV.x * (1.0 / 0.45) + seed * 5.0 + ph * 1.3);
	float bead = mix(1.0, smoothstep(decay * 0.9, decay * 0.9 + 0.25, n_bead), step(1e-4, decay));
	float rf = 1.0;
	if (return_front >= 0.0) {
		rf = 1.0 + 2.0 * (1.0 - smoothstep(0.0, 0.08, abs(v_reveal - return_front)));
	}
	// Outside the bleed the colour deepens: glow_color squared, renormalised on its own peak.
	vec3 deep = glow_color.rgb * glow_color.rgb
			/ max(max(glow_color.r, max(glow_color.g, glow_color.b)), 1e-4);
	vec3 col;
	if (v_halo > 0.5) {
		float hw = max(halo_falloff * (1.0 / 2.5), 0.05);
		float h_edge = 1.0 / (1.0 + (1.0 / hw) * (1.0 / hw));
		float h = max(1.0 / (1.0 + (d / hw) * (d / hw)) - h_edge, 0.0) / max(1.0 - h_edge, 1e-4);
		h *= 1.0 - smoothstep(0.55, 1.0, d);
		col = glow_color.rgb * (glow_energy * halo_gain * h);
	} else if (lvl > 2.5) {
		// Sparks: white while hot, the glow colour once they cool.
		col = mix(glow_color.rgb, core_color.rgb, v_bright * v_bright)
				* (core_energy * core * core_gain + glow_energy * halo);
	} else {
		col = core_color.rgb * (core_energy * core * core_gain)
				+ mix(glow_color.rgb, deep, smoothstep(2.0 * cr, 6.0 * cr, d)) * (glow_energy * halo);
	}
	ALBEDO = col * (v_bright * v_energy * intensity * branch * head * tip * crk * ends * bead * rf);
}
