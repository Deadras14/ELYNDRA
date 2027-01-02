// m_puff: Toon smoke column + ground dust as real displaced icosphere puffs on one MultiMesh (built by core/vfx_puff.gd).
// Opaque + depth write (overlapping puffs merge, ink only on the merged outline); outline = inverted hull baked in the same
// mesh (COLOR.r = UV.x = 1; read from UV.x: Compatibility gives vertex COLOR 0 on this MultiMesh), pushed along the
// view-space normal by a fixed pixel width. Stateless: birth pop, rise / spread,
// spin of the lumps, shrink + round punch-out are closed-form functions of effect time.
// INSTANCE_CUSTOM = (kind 0 smoke / 1 dust, seed, i / n within the kind, size multiplier).
// Flat cel colours: hex as linear x per-band gain (pre-compensates the demo ACES tonemap, white 6) -> screen = hex.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, blend_mix;
#include "res://addons/vfxkit_boss/core/shaders/inc/vfx_common.gdshaderinc"

// ---- tuning constants ----
const float PUFF_T_REF = 0.367;      // the times below are effect times for a hit at this time (shifted by u_t_hit - this)
const float PHI_STEP = 0.6180340;    // s = fract(i x this) (= vfx_puff PHI_STEP)
const float GOLDEN = 2.3999632;      // azimuth step (rad)
const vec3 PUFF_L = vec3(-0.45, 0.70, 0.55);   // view-space light direction (normalised in code), fixed: bands do not turn with the camera
// shape
const float DISP_A = 0.22;           // radius = 1 + this x (two value noises - 0.5) x 2
const float DISP_F = 2.0;            // noise frequency on the unit sphere
const float DISP_E = 0.06;           // tangent step for the recomputed normal
const vec2 SPIN_DEG = vec2(20.0, 40.0);   // lump spin (deg/s): the noise turns, the light does not
// ink
uniform float u_ink_px = 2.0;            // outline width (screen px): hull push + punch-out rim
const float INK_CAP = 0.30;          // hull push <= radius x this
// pop (both kinds): 0 -> POP_PEAK at POP_AT of the pop time (ease-out), then -> 1
const float POP_PEAK = 1.12;
const float POP_AT = 0.6;
// smoke
const vec2 SMK_BIRTH = vec2(0.50, 0.12);  // birth = x + y x hash
const float SMK_POP = 0.12;
const vec2 SMK_R = vec2(0.24, 0.46);      // radius clamp (m)
const vec2 SMK_R_LAYER = vec2(0.37, 0.30); // base radius bottom / top layer (m), x the size multiplier mix(1.25, 0.6, s)
const vec2 SMK_DISK = vec2(0.10, 0.50);   // horizontal offset from the axis (m)
const float SMK_AZ_JIT = 0.6;             // rad
const vec2 SMK_H = vec2(0.35, 2.3);       // final centre height bottom / top layer (m), layers by index
const float SMK_H_JIT = 0.12;             // m
const float SMK_Y0 = 0.30;                // centre height at birth (m)
const float SMK_RISE_END = 1.05;          // ease-out rise ends here
const vec2 SMK_DIE = vec2(1.06, 0.267);    // shrink start = x + y x mix(s, layer, SMK_DIE_LAY)
const float SMK_DIE_LAY = 0.75;           // death order leans bottom-first: the column lifts off and the top goes last
const float SMK_DIE_LEN = 0.10;
const vec2 SMK_BAND = vec2(0.55, 0.15);   // ndl thresholds: lit / mid / shade
const vec3 SMK_C0 = vec3(0.1119, 0.1470, 0.2159);   // #5E6B80 linear
const vec3 SMK_G0 = vec3(0.896, 0.844, 0.790);
const vec3 SMK_C1 = vec3(0.0252, 0.0331, 0.0545);   // #2C3342
const vec3 SMK_G1 = vec3(1.553, 1.418, 1.216);
const vec3 SMK_C2 = vec3(0.0070, 0.0086, 0.0144);   // #141720
const vec3 SMK_G2 = vec3(2.526, 2.365, 2.012);
const vec3 RIM_C = vec3(1.0, 0.1946, 0.0222);       // #FF7A29 ember rim (one band)
const vec3 RIM_G = vec3(1.102, 0.547, 0.345);
const float RIM_NY = -0.30;               // world normal y below this ...
const float RIM_Y = 0.9;                  // ... and effect-local height below this (m) ...
const vec2 RIM_TEMP = vec2(0.15, 0.45);   // ... while u_temp > mix(x, y, hash)
// dust
const float DST_BIRTH = 0.40;
const float DST_POP = 0.07;
const float DST_R = 0.17;                 // m x size multiplier (0.4 .. 1.8)
const float DST_D0 = 0.45;                // distance at birth (m)
const vec2 DST_D_END = vec2(1.3, 2.4);    // final distance range (m), per pair
const float DST_MOVE = 0.30;              // ease-out cubic spread time (s)
const float DST_AZ_JIT = 0.45;            // rad, per pair
const float DST_PAIR = 0.6;               // 2nd of a pair: centre distance = big radius + this x small radius, sideways
const float DST_PAIR_RAD = 0.35;          // outward share of that sideways offset
const float DST_Y = 0.55;                 // centre height = this x current radius
const vec2 DST_DIE = vec2(0.56, 0.63);    // shrink start = mix(x, y, s)
const float DST_DIE_LEN = 0.10;
const vec2 DST_MUL = vec2(0.4, 1.8);      // = vfx_puff DUST_MUL / DUST_POW
const float DST_POW = 1.6;
const float DST_BAND = 0.15;
const vec3 DST_C0 = vec3(0.4793, 0.5520, 0.6867);   // #B8C4D8
const vec3 DST_G0 = vec3(0.716, 0.796, 0.985);
const vec3 DST_C1 = vec3(0.0423, 0.0578, 0.0976);   // #3A4458
const vec3 DST_G1 = vec3(1.271, 1.152, 0.992);
const vec3 INK_C = vec3(0.0060, 0.0080, 0.0160);    // #121622
const vec3 INK_G = vec3(2.666, 2.424, 1.953);
// smoke dying motion (from the hole start ds - HOLE_LEAD; closed-form in time)
const vec2 SMK_UP = vec2(0.6, 1.0);       // buoyancy (m/s), per puff hash
const vec2 SMK_OUT = vec2(0.15, 0.35);    // sideways along the disk radius (m/s), per puff hash
const float SMK_MOVE_RAMP = 0.04;         // s: those speeds ramp in linearly over this
const float SMK_DISP_K = 1.4;             // lump amplitude x mix(1, this, shrink progress)
const float SMK_RES_V = 0.25;             // residual rise (m/s) on top of the ease-out, every smoke puff ...
const float SMK_RES_T0 = 0.80;            // ... from this effect time ...
const float SMK_RES_RAMP = 0.10;          // ... ramping in over this (s)
// punch-out: a circle on SCREEN (px) cuts body and hull alike, so the background shows straight through
const float HOLE_LEAD = 0.06;             // hole opens this much before the shrink starts
const float HOLE_OFF = 0.30;              // hole centre offset (x current radius, hashed direction, view plane)
const float HOLE_A = 0.60;                // hole radius / current radius reached at progress HOLE_PA (linear) ...
const vec2 HOLE_PA = vec2(0.55, 0.60);    // smoke, dust
const float HOLE_END = 1.95;              // ... then to this at HOLE_PB (>= HOLE_OFF + lumps 1 + 0.22 x 1.4 + hull cap 0.30): crescent gone
const vec2 HOLE_PB = vec2(0.85, 1.0);     // smoke, dust: progress where the puff is fully cut (no fragment after it)
const vec2 HOLE_EASE = vec2(1.0, 2.0);    // smoke, dust: power on the PA -> PB part (2 = the dust crescent thins, then goes)
const float HOLE_DIR = -0.99;             // hole offset direction (rad, view plane): away from PUFF_L, the lit side stays as the crescent ...
const float HOLE_DIR_JIT = 1.4;           // ... +- half this, per puff hash
// strike light on the lit band
const float PUFF_LIT_STEP = 0.5;          // u_lit_hit above this: lit band + u_lit_col x PUFF_LIT_K (hard step, no gradient)
const float PUFF_LIT_K = 0.25;

uniform float u_t = -1.0;            // effect time (s)
uniform float u_t_hit = 0.367;       // main hit (s)
uniform float u_temp = 0.0;          // crater temperature 1 -> 0 (ember rim)
uniform float u_lit_hit = 0.0;       // main-hit light curve (1 = peak)
uniform vec3 u_lit_col = vec3(0.32, 0.69, 1.0);
uniform int u_kind_mask = 3;         // bit0 smoke, bit1 dust
uniform vec2 u_n = vec2(16.0, 12.0); // instances per kind (set by vfx_puff)
uniform float u_dust_shade = 0.0;    // dust shade band: 0 = authored dark band, 1 = lit band colour

varying vec4 v_clip;    // clip-space position (fragment px = xy / w x half viewport, exact)
varying vec3 v_hole;    // hole centre (px from the viewport centre), hole radius (px, 0 = none)
varying vec3 v_inst;    // kind, ember rim threshold, effect-local height
varying float v_shell;  // 1 = inverted hull

vec3 rot_axis(vec3 v, vec3 k, float a) {
	float c = cos(a);
	float s = sin(a);
	return v * c + cross(k, v) * s + k * dot(k, v) * (1.0 - c);
}

float ramp_in(float x, float r) {
	return x <= 0.0 ? 0.0 : (x < r ? x * x / (2.0 * r) : x - 0.5 * r);
}

float disp_r(vec3 n, vec2 s, float amp) {
	return 1.0 + amp * (0.5 * vnoise(n.xy * DISP_F + s) + 0.5 * vnoise(n.zy * DISP_F + s.yx * 1.37 + 5.0) - 0.5) * 2.0;
}

float dust_mul(float i, float n) {
	float lo = 0.0;
	float hi = 0.0;
	for (int k = 0; k < 64; k++) {
		float fk = float(k);
		if (fk >= n) {
			break;
		}
		if (fract(fk * PHI_STEP) < fract(lo * PHI_STEP)) {
			lo = fk;
		}
		if (fract(fk * PHI_STEP) > fract(hi * PHI_STEP)) {
			hi = fk;
		}
	}
	if (abs(i - lo) < 0.5) {
		return DST_MUL.x;
	}
	if (abs(i - hi) < 0.5) {
		return DST_MUL.y;
	}
	return mix(DST_MUL.x, DST_MUL.y, pow(fract(i * PHI_STEP), DST_POW));
}

void vertex() {
	float dust = step(0.5, INSTANCE_CUSTOM.x);
	float sd = INSTANCE_CUSTOM.y;
	float fi = INSTANCE_CUSTOM.z;
	float w = INSTANCE_CUSTOM.w;
	float h0 = h21(vec2(sd, 1.0));
	float h1 = h21(vec2(sd, 2.0));
	float h2 = h21(vec2(sd, 3.0));
	float h3 = h21(vec2(sd, 4.0));
	float h4 = h21(vec2(sd, 5.0));
	float h5 = h21(vec2(sd, 6.0));
	float h6 = h21(vec2(sd, 7.0));
	float tt = u_t - u_t_hit + PUFF_T_REF;
	float on = dust > 0.5 ? float((u_kind_mask >> 1) & 1) : float(u_kind_mask & 1);
	vec3 ctr;
	float R;
	float tb;
	float popl;
	float ds;
	float dl;
	if (dust < 0.5) {
		float n = max(u_n.x, 1.0);
		float i = floor(fi * n + 0.5);
		float s = fract(i * PHI_STEP);
		float lay = i / max(n - 1.0, 1.0);
		tb = SMK_BIRTH.x + SMK_BIRTH.y * h0;
		popl = SMK_POP;
		R = clamp(mix(SMK_R_LAYER.x, SMK_R_LAYER.y, lay) * w, SMK_R.x, SMK_R.y);
		float az = i * GOLDEN + (h1 - 0.5) * SMK_AZ_JIT;
		float rr = mix(SMK_DISK.x, SMK_DISK.y, h2);
		float yend = mix(SMK_H.x, SMK_H.y, lay) + (h3 - 0.5) * SMK_H_JIT;
		float kr = clamp((tt - tb) / max(SMK_RISE_END - tb, 1e-3), 0.0, 1.0);
		float ke = 1.0 - (1.0 - kr) * (1.0 - kr);
		ctr = vec3(cos(az) * rr, mix(SMK_Y0, yend, ke), sin(az) * rr);
		ds = SMK_DIE.x + SMK_DIE.y * mix(s, lay, SMK_DIE_LAY);
		dl = SMK_DIE_LEN;
		// residual rise (the ease-out never stops the column) + dying buoyancy / sideways drift
		float md = ramp_in(tt - (ds - HOLE_LEAD), SMK_MOVE_RAMP);
		float vu = mix(SMK_UP.x, SMK_UP.y, h21(vec2(sd, 8.0)));
		float vo = mix(SMK_OUT.x, SMK_OUT.y, h21(vec2(sd, 9.0)));
		ctr += vec3(cos(az) * vo * md, vu * md + SMK_RES_V * ramp_in(tt - SMK_RES_T0, SMK_RES_RAMP), sin(az) * vo * md);
	} else {
		float n = max(u_n.y, 1.0);
		float i = floor(fi * n + 0.5);
		float s = fract(i * PHI_STEP);
		tb = DST_BIRTH;
		popl = DST_POP;
		R = DST_R * w;
		float c = floor(i * 0.5);
		float m = i - 2.0 * c;
		float hc0 = h21(vec2(c * 5.17 + 3.0, 21.0));
		float hc1 = h21(vec2(c * 5.17 + 3.0, 22.0));
		float hc2 = h21(vec2(c * 5.17 + 3.0, 23.0));
		float az = c * GOLDEN + (hc0 - 0.5) * DST_AZ_JIT;
		float kd = clamp((tt - tb) / DST_MOVE, 0.0, 1.0);
		float ke = 1.0 - (1.0 - kd) * (1.0 - kd) * (1.0 - kd);
		vec2 dir = vec2(cos(az), sin(az));
		vec2 p = dir * mix(DST_D0, mix(DST_D_END.x, DST_D_END.y, hc1), ke);
		if (m > 0.5) {
			float r0 = DST_R * dust_mul(i - 1.0, n);
			float off = max(R, r0) + DST_PAIR * min(R, r0);
			vec2 tg = vec2(-dir.y, dir.x) * (hc2 < 0.5 ? -1.0 : 1.0);
			p += safe_normalize2(tg + dir * DST_PAIR_RAD) * off;
		}
		ctr = vec3(p.x, 0.0, p.y);
		ds = mix(DST_DIE.x, DST_DIE.y, s);
		dl = DST_DIE_LEN;
	}
	float a = tt - tb;
	float pp = clamp(a / popl, 0.0, 1.0);
	float q = 1.0 - min(pp / POP_AT, 1.0);
	float pop = pp < POP_AT ? POP_PEAK * (1.0 - q * q) : mix(POP_PEAK, 1.0, smoothstep(0.0, 1.0, (pp - POP_AT) / (1.0 - POP_AT)));
	float pd = clamp((tt - ds) / dl, 0.0, 1.0);
	float sc = pop * (1.0 - pd * pd) * step(0.0, a) * on;
	float rad = R * sc;
	if (dust > 0.5) {
		ctr.y = DST_Y * rad;
	}
	// lumps: displaced radius from the spun direction (the light stays fixed), normal from two tangent steps
	vec3 ax = safe_normalize(vec3(h4 - 0.5, h5 - 0.5, h6 - 0.5) + vec3(0.0, 0.3, 0.0));
	float ang = radians(mix(SPIN_DEG.x, SPIN_DEG.y, h3)) * max(a, 0.0);
	vec2 so = vec2(h1, h2) * 17.0 + 3.0;
	vec3 nn = safe_normalize(NORMAL);
	vec3 t1 = safe_normalize(cross(nn, abs(nn.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 t2 = cross(nn, t1);
	vec3 n1 = safe_normalize(nn + DISP_E * t1);
	vec3 n2 = safe_normalize(nn + DISP_E * t2);
	float amp = DISP_A * (dust > 0.5 ? 1.0 : mix(1.0, SMK_DISP_K, pd));
	vec3 p0 = nn * disp_r(rot_axis(nn, ax, ang), so, amp);
	vec3 p1 = n1 * disp_r(rot_axis(n1, ax, ang), so, amp);
	vec3 p2 = n2 * disp_r(rot_axis(n2, ax, ang), so, amp);
	vec3 nd = safe_normalize(cross(p1 - p0, p2 - p0));
	nd = dot(nd, nn) < 0.0 ? -nd : nd;
	VERTEX = ctr + p0 * rad;
	NORMAL = nd;
	// view space: hull pushed along the view normal by INK_PX (capped by the radius); punch-out hole = a screen circle (px), body and hull cut alike
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 vc = MODELVIEW_MATRIX * vec4(ctr, 1.0);
	vec3 vn = safe_normalize((MODELVIEW_MATRIX * vec4(nd, 0.0)).xyz);
	float msc = length(MODELVIEW_MATRIX[0].xyz);
	float ortho = step(0.5, PROJECTION_MATRIX[3][3]);
	float ppx = 0.5 * VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]);   // abs: the RD renderers flip y in the projection
	float rv = rad * msc;
	v_shell = step(0.5, UV.x);
	vp.xyz += vn * (v_shell * min(u_ink_px * mix(max(-vp.z, 1e-3), 1.0, ortho) / ppx, INK_CAP * rv));
	float ph = clamp((tt - (ds - HOLE_LEAD)) / (dl + HOLE_LEAD), 0.0, 1.0);
	float hpa = dust > 0.5 ? HOLE_PA.y : HOLE_PA.x;
	float hpb = dust > 0.5 ? HOLE_PB.y : HOLE_PB.x;
	float hf = ph < hpa ? HOLE_A * ph / hpa : mix(HOLE_A, HOLE_END, pow(clamp((ph - hpa) / (hpb - hpa), 0.0, 1.0), dust > 0.5 ? HOLE_EASE.y : HOLE_EASE.x));
	float ha = HOLE_DIR + (h6 - 0.5) * HOLE_DIR_JIT;
	vec4 hc = PROJECTION_MATRIX * vec4(vc.xy + vec2(cos(ha), sin(ha)) * HOLE_OFF * rv, vc.z, 1.0);
	float mpp = mix(max(-vc.z, 1e-3), 1.0, ortho) / ppx;   // m per px at the puff centre
	v_hole = vec3(hc.xy / hc.w * 0.5 * VIEWPORT_SIZE, ph > 0.0 ? hf * rv / mpp : 0.0);
	v_inst = vec3(dust, dust > 0.5 ? 2.0 : mix(RIM_TEMP.x, RIM_TEMP.y, h0), VERTEX.y);
	POSITION = PROJECTION_MATRIX * vp;
	v_clip = POSITION;
	if (rad <= 0.0 || ph >= hpb) {
		POSITION = vec4(0.0, 0.0, 2.0, 1.0);   // unborn / gone / masked: outside the clip volume, no fragment
	}
}

void fragment() {
	if (u_ink_px <= 0.0 && v_shell > 0.5) {
		discard;
	}
	float d = length(v_clip.xy / v_clip.w * 0.5 * VIEWPORT_SIZE - v_hole.xy);
	if (v_hole.z > 0.0 && d < v_hole.z) {
		discard;
	}
	float ndl = dot(safe_normalize(NORMAL), normalize(PUFF_L));
	vec3 col;
	float top;
	if (v_inst.x > 0.5) {
		top = step(DST_BAND, ndl);
		col = ndl > DST_BAND ? DST_C0 * DST_G0 : mix(DST_C1 * DST_G1, DST_C0 * DST_G0, u_dust_shade);
	} else {
		top = step(SMK_BAND.x, ndl);
		col = ndl > SMK_BAND.x ? SMK_C0 * SMK_G0 : (ndl > SMK_BAND.y ? SMK_C1 * SMK_G1 : SMK_C2 * SMK_G2);
		float wny = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		if (wny < RIM_NY && v_inst.z < RIM_Y && u_temp > v_inst.y) {
			col = RIM_C * RIM_G;
			top = 0.0;
		}
	}
	if (u_lit_hit > PUFF_LIT_STEP) {
		col += u_lit_col * PUFF_LIT_K * top;
	}
	if (u_ink_px > 0.0 && (v_shell > 0.5 || (v_hole.z > 0.0 && d < v_hole.z + u_ink_px))) {
		col = INK_C * INK_G;
	}
	col *= u_gain;
	if (OUTPUT_IS_SRGB) {
		col = vfx_linear_to_srgb(col);
	}
	ALBEDO = col;
}
