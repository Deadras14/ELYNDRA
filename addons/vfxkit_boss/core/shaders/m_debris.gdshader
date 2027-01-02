// m_debris: lit 3D basalt wedges on one MultiMesh (built by core/vfx_debris.gd). Stateless: ballistic flight, one bounce, roll to
// rest, tumble that settles flat and shrink-out are closed-form functions of age = u_t - u_t_launch.
// INSTANCE_CUSTOM = (speed m/s, elevation rad, long-axis length m, azimuth rad). Seed = INSTANCE_ID hash.
// Mesh: flat-shaded wedge variants, COLOR = (fracture face, lighter face, face random), UV = (half x, half y), UV2 = (variant id, half z) of the unit-length shape.
// Matte dark rock lit by the scene (real lights + ambient); residual heat only as a blotch on the fracture faces, 0 after DEB_HOT_END.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert_wrap, specular_schlick_ggx;   // wrap (roughness 0.9): faces turned from the strike light keep 0.05..0.10, no light = black
#include "res://addons/vfxkit_boss/core/shaders/inc/vfx_common.gdshaderinc"

// ---- tuning constants ----
const float DEB_G = 27.0;        // gravity (m/s2), = vfx_debris G
const float DEB_R0 = 0.20;       // launch ring radius (m), = vfx_debris R0
const vec2 DEB_E = vec2(0.35, 0.45);      // vertical restitution range, one bounce
const float DEB_SKID = 0.55;     // horizontal speed x this on the bounce
const float DEB_ROLL = 0.60;     // horizontal speed x this when the hop lands, then rolls to rest
const float DEB_DEC = 8.0;       // roll deceleration (m/s2)
const vec2 DEB_SPIN = vec2(7.0, 14.0);    // flight tumble rate (rad/s) about the horizontal axis across the throw; slows to 0 at rest
const vec2 DEB_AXIS = vec2(0.85, 1.15);   // per-instance axis scale range (keeps the 1 : 0.6 : 0.35 wedge)
const vec3 DEB_ALB = vec3(0.0103, 0.0103, 0.0129);   // #1A1A1E (sRGB) as linear albedo: darkest shade face
const vec3 DEB_ALB_D1 = vec3(0.0194, 0.0194, 0.0242); // #26262B: other faces spread DEB_ALB .. this by face random
const vec3 DEB_ALB_B0 = vec3(0.0343, 0.0343, 0.0423); // #34343A .. #44444C: fracture faces + 1..2 random faces per shape
const vec3 DEB_ALB_B1 = vec3(0.0578, 0.0578, 0.0723);
const float DEB_HEMI = 0.35;     // lit-only hemisphere bias: albedo x (1 + this x world normal y), no emission
const vec2 DEB_ALB_VAR = vec2(0.90, 1.10);           // per-instance albedo multiplier
const float DEB_ROUGH = 0.9;
const float DEB_SPEC = 0.3;
const vec3 DEB_HOT = vec3(1.0, 0.30, 0.05);   // residual heat colour (linear)
const float DEB_HOT_K = 3.0;     // heat emission at launch
const float DEB_HOT_END = 0.60;  // s after launch: heat is exactly 0 from here
const float DEB_HOT_POW = 2.5;   // decay shape: (1 - age / end) ^ pow
const vec2 DEB_HOT_VAR = vec2(0.6, 1.0);      // per-instance heat multiplier
const float DEB_BLOT_F = 14.0;   // blotch noise frequency (unit-shape space)
const vec2 DEB_BLOT = vec2(0.40, 0.62);       // blotch threshold (part of the fracture face only)
const vec2 TOON_ALB = vec2(0.010, 0.030);     // Toon: two flat albedo bands (shade side / lit side by face normal y)
const vec2 DEB_FADE_DUR = vec2(0.10, 0.15);   // per-chip shrink-out duration (s), by seed
const float DEB_FADE_PHI = 0.6180340;         // start-time spread: fract(id x this + offset) -> even, fixed per chip
const float DEB_FADE_OFF = 0.31;
const float DEB_FADE_POW = 2.0;  // ease-in: scale = 1 - p^pow
const float DEB_SINK = 0.05;     // m sunk into the floor over the shrink (same ease)
// Toon (u_toon_fx = 1, thunder only): bigger chips, two flat colours by face, inverted-hull ink shell, speed trail on the first flight.
// Mesh (vfx_debris): part = UV2.x offset (body vid / shell vid + TDEB_PART / trail vid + 2 x TDEB_PART): the existing variant keep is
// 0 for shell and trail, so they are size 0 outside Toon (Modern / PSX unchanged); the Toon branch rebuilds keep per part.
const float TDEB_PART = 10.0;    // = vfx_debris PART_STEP
const float TDEB_SIZE = 1.6;     // chip size x this
const vec3 TDEB_L = vec3(-0.45, 0.70, 0.55);  // view-space light direction (normalized in use), shared with the Toon puffs
const float TDEB_LIT_T = 0.15;   // face lit when dot(N_view, L) > this
const vec3 TDEB_LIT = vec3(0.0685, 0.0802, 0.1119);     // #4A505E as linear
const vec3 TDEB_SHADE = vec3(0.0123, 0.0144, 0.0212);   // #1D2028 as linear
const vec3 TDEB_TRAIL = vec3(0.4793, 0.5520, 0.6867);   // #B8C4D8 as linear
const vec3 TDEB_GAIN = vec3(1.0, 2.0, 0.80);  // (lit, shade, trail) emission gain: screen colour after the demo ACES tonemapper = the hex (measured)
const float TDEB_INK_PX = 2.2;   // ink shell vertex push (screen px at 1080 lines) -> measured ring 1.3..1.6 px (target 1.5)
const float TDEB_INK_CAP = 0.30; // ... at most this x chip radius
const vec2 TDEB_TRAIL_T = vec2(0.036, 0.060); // trail time span (s) by seed: length = speed x this (-40 %)
const float TDEB_TRAIL_W = 0.26; // trail width at the chip = this x chip length, tapering to 0
const vec2 TDEB_LAND = vec2(0.10, 0.02);      // trail width x 1 -> 0 from (first landing - x) to (first landing - y) s
const float TDEB_TRAIL_PX = 86.0;             // trail screen length cap (px at 1080 lines; measured max 93.6 px at 90 -> 86): longer -> that chip's time span shrinks
const float TDEB_OFF_NDC = 1.05;              // chip centre beyond this |ndc x| or |ndc y| (or behind the camera) -> trail folded
// PSX (vfx_psx()): vertices snapped to the 5 px block grid, unlit flat faces in 4 tones by the plane normal (EMISSION, ALBEDO 0),
// block-bayer dissolve over PDEB_FADE instead of the shrink-out (size stays). Order: dissolve cut -> 4-tone palette -> vfx_q555.
const vec3 PDEB_TONE0 = vec3(10.0, 10.0, 14.0) / 255.0;    // #0A0A0E (sRGB): faces away from PDEB_L
const vec3 PDEB_TONE1 = vec3(26.0, 28.0, 36.0) / 255.0;    // #1A1C24
const vec3 PDEB_TONE2 = vec3(46.0, 52.0, 64.0) / 255.0;    // #2E3440
const vec3 PDEB_TONE3 = vec3(74.0, 90.0, 112.0) / 255.0;   // #4A5A70: faces toward PDEB_L
const vec3 PDEB_L = vec3(-0.45, 0.70, 0.55);   // view-space light direction (normalized in use), = TDEB_L
const vec3 PDEB_EDGE = vec3(-0.25, 0.20, 0.60); // dot(plane normal, L) edges between tones 0|1, 1|2, 2|3
const float PDEB_Q_BAY = 0.5;    // vfx_q555 threshold: 0.5 = nearest 5-bit step, flat faces stay one colour (no in-face dither)
const vec3 PDEB_GAIN0 = vec3(3.757, 3.757, 2.940);   // per-tone emission gain: screen colour after the demo ACES tonemapper (white 6) =
const vec3 PDEB_GAIN1 = vec3(2.264, 2.264, 1.954);   // the 5-bit tone (measured, Forward+)
const vec3 PDEB_GAIN2 = vec3(1.430, 1.449, 1.211);
const vec3 PDEB_GAIN3 = vec3(1.064, 0.939, 0.838);
const vec2 PDEB_FADE = vec2(1.15, 1.37);  // effect time (s): block-bayer dissolve 0 -> all blocks gone

uniform float u_t = -1.0;            // effect time (s)
uniform float u_t_launch = 0.367;    // launch (s)
uniform vec2 u_fade = vec2(1.15, 1.43);   // effect time (s): first chip starts shrinking .. last chip is gone (starts spread evenly)
uniform int u_variants = 4;          // shape variants baked in the mesh (UV2.x = 0 .. n-1)
uniform float u_dbg_rmin = 0.0;      // debug: hide chips whose rest distance (m) is below this (0 = all)
uniform float u_toon_fx = 0.0;       // 1 = Toon chips (thunder_strike in Toon only)

varying float v_age;
varying float v_alb;
varying vec2 v_hot;   // (heat strength, blotch offset)
varying vec3 v_lp;

vec3 rot_axis(vec3 v, vec3 k, float a) {
	float c = cos(a);
	float s = sin(a);
	return v * c + cross(k, v) * s + k * dot(k, v) * (1.0 - c);
}

vec3 rot_y(vec3 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z);
}

// Toon trail: first-flight position (model space, before lift) at time tf after launch
vec3 toon_flight(float vh, float vy, float az, float tf) {
	float x = DEB_R0 + vh * tf;
	return vec3(cos(az) * x, vy * tf - 0.5 * DEB_G * tf * tf, sin(az) * x);
}

void vertex() {
	float sp = INSTANCE_CUSTOM.x;
	float el = INSTANCE_CUSTOM.y;
	float sz = INSTANCE_CUSTOM.z;
	float az = INSTANCE_CUSTOM.w;
	float sd = float(INSTANCE_ID) * 7.31 + 3.7;
	float h0 = h21(vec2(sd, 1.0));
	float h1 = h21(vec2(sd, 2.0));
	float h2 = h21(vec2(sd, 3.0));
	float h3 = h21(vec2(sd, 4.0));
	float h4 = h21(vec2(sd, 5.0));
	float h5 = h21(vec2(sd, 6.0));
	float h6 = h21(vec2(sd, 7.0));
	float keep = step(abs(UV2.x - floor(h0 * float(max(u_variants, 1)))), 0.5);
	float age = u_t - u_t_launch;
	float t = max(age, 0.0);
	// flight -> one hop -> roll to rest
	float vy = sp * sin(el);
	float vh = sp * cos(el);
	float e = mix(DEB_E.x, DEB_E.y, h4);
	float t1 = 2.0 * vy / DEB_G;
	float vy2 = vy * e;
	float vh2 = vh * DEB_SKID;
	float t2 = t1 + 2.0 * vy2 / DEB_G;
	float v3 = vh2 * DEB_ROLL;
	float t3 = t2 + v3 / DEB_DEC;
	float x2 = DEB_R0 + vh * t1 + vh2 * (t2 - t1);
	float rest = x2 + 0.5 * v3 * v3 / DEB_DEC;
	float x = DEB_R0;
	float y = 0.0;
	if (t < t1) {
		x += vh * t;
		y = vy * t - 0.5 * DEB_G * t * t;
	} else if (t < t2) {
		float a = t - t1;
		x += vh * t1 + vh2 * a;
		y = vy2 * a - 0.5 * DEB_G * a * a;
	} else if (t < t3) {
		float a = t - t2;
		x = x2 + v3 * a - 0.5 * DEB_DEC * a * a;
	} else {
		x = rest;
	}
	// tumble about the horizontal axis across the throw; spin decays linearly from first landing to rest and ends on a multiple
	// of pi, so the wedge comes to rest flat (thin axis vertical)
	float w = mix(DEB_SPIN.x, DEB_SPIN.y, h5);
	float ts = max(t3 - t1, 1e-3);
	float th_tot = w * t1 + 0.5 * w * ts;
	float th0 = mod(-th_tot, 3.14159265);
	float th = th0 + w * min(t, t1);
	if (t > t1) {
		float a = min(t - t1, ts);
		th += w * (a - 0.5 * a * a / ts);
	}
	vec3 kw = vec3(sin(az), 0.0, -cos(az));
	float yaw = h1 * VFX_TAU;
	// staggered shrink-out: fixed per-chip order fr spreads starts evenly over u_fade.x .. u_fade.y - dur max; early chips go
	// quick (dur min), late ones slow (dur max, gone exactly at u_fade.y); ease-in scale 1 -> 0 while sinking DEB_SINK
	float fr = fract(float(INSTANCE_ID) * DEB_FADE_PHI + DEB_FADE_OFF);
	float fdur = mix(DEB_FADE_DUR.x, DEB_FADE_DUR.y, fr);
	float fst = mix(u_fade.x, max(u_fade.y - DEB_FADE_DUR.y, u_fade.x), fr);
	float fe = safe_pow(clamp((u_t - fst) / fdur, 0.0, 1.0), DEB_FADE_POW);
	float shrink = 1.0 - fe;
	if (vfx_psx()) {
		// PSX: no shrink / sink (the fragment dissolves by block bayer); size 0 once fully dissolved
		fe = 0.0;
		shrink = 1.0 - step(PDEB_FADE.y, u_t);
	}
	float on = step(0.0, age) * keep * step(0.001, shrink) * step(u_dbg_rmin, rest);
	vec3 ax3 = mix(vec3(DEB_AXIS.x), vec3(DEB_AXIS.y), vec3(h2, h3, h6));
	float s = sz * shrink * on;
	v_lp = VERTEX;
	vec3 p = rot_axis(rot_y(VERTEX * ax3 * s, yaw), kw, th);
	NORMAL = safe_normalize(rot_axis(rot_y(NORMAL / ax3, yaw), kw, th));
	// lowest point: rotated half-box of this variant (rests exactly flat on the floor once th = n * pi)
	vec3 he = vec3(UV.x, UV.y, UV2.y) * ax3 * s;
	float lift = he.x * abs(rot_axis(rot_y(vec3(1.0, 0.0, 0.0), yaw), kw, th).y)
		+ he.y * abs(rot_axis(rot_y(vec3(0.0, 1.0, 0.0), yaw), kw, th).y)
		+ he.z * abs(rot_axis(rot_y(vec3(0.0, 0.0, 1.0), yaw), kw, th).y);
	VERTEX = p + vec3(cos(az) * x, max(y, 0.0) + lift - DEB_SINK * fe, sin(az) * x);
	v_age = age;
	v_alb = mix(DEB_ALB_VAR.x, DEB_ALB_VAR.y, h2);
	v_hot = vec2(mix(DEB_HOT_VAR.x, DEB_HOT_VAR.y, h3), floor(h0 * 37.0));
	// POSITION is written on every path (a shader that writes it anywhere uses it everywhere); vfx_snap_px = vfx_snap outside PSX
	POSITION = vfx_snap_px(PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)), VIEWPORT_SIZE);
	if (u_toon_fx > 0.5) {
		// Toon: chip x TDEB_SIZE; shell pushed TDEB_INK_PX screen px along the view-space centre -> vertex direction; trail ribbon
		// along the first flight pos(t - u x trail time), camera-facing, width tapering to 0, only before the first landing
		// part = shell / trail by UV2.x offset (vfx_debris PART_STEP): their keep above is 0, so they are size 0 in Modern / PSX;
		// here keep and size are rebuilt for every part (body: same as s)
		float part = floor((UV2.x + 0.5) / TDEB_PART);
		float keep_t = step(abs(UV2.x - TDEB_PART * part - floor(h0 * float(max(u_variants, 1)))), 0.5);
		float st = sz * shrink * step(0.0, age) * keep_t * step(0.001, shrink) * step(u_dbg_rmin, rest) * TDEB_SIZE;
		vec3 pt = rot_axis(rot_y(v_lp * ax3 * st, yaw), kw, th);
		vec3 het = vec3(UV.x, UV.y, UV2.y) * ax3 * st;
		float lift_t = het.x * abs(rot_axis(rot_y(vec3(1.0, 0.0, 0.0), yaw), kw, th).y)
			+ het.y * abs(rot_axis(rot_y(vec3(0.0, 1.0, 0.0), yaw), kw, th).y)
			+ het.z * abs(rot_axis(rot_y(vec3(0.0, 0.0, 1.0), yaw), kw, th).y);
		vec3 c0 = vec3(cos(az) * x, max(y, 0.0) + lift_t - DEB_SINK * fe, sin(az) * x);
		VERTEX = pt + c0;
		vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		if (part > 0.5 && part < 1.5) {
			vec3 nd = safe_normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
			float px_m = -vp.z / (0.5 * VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));   // abs: Forward+ / Mobile projection has y flipped
			vp.xyz += nd * min(TDEB_INK_PX * px_m, TDEB_INK_CAP * 0.5 * st);
		} else if (part > 1.5) {
			float tr = mix(TDEB_TRAIL_T.x, TDEB_TRAIL_T.y, h21(vec2(sd, 8.0)));
			vec3 lf = vec3(0.0, lift_t, 0.0);
			// screen length cap: head (chip centre now) to tail (pos(t - tr)) in px at 1080 lines; longer -> tr x cap / length
			vec4 hc = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(toon_flight(vh, vy, az, t) + lf, 1.0));
			vec4 tc4 = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(toon_flight(vh, vy, az, max(t - tr, 0.0)) + lf, 1.0));
			vec2 hn = hc.xy / max(abs(hc.w), 1e-5);
			vec2 sl = (hn - tc4.xy / max(abs(tc4.w), 1e-5)) * 0.5 * VIEWPORT_SIZE * (1080.0 / max(VIEWPORT_SIZE.y, 1.0));
			tr *= min(1.0, TDEB_TRAIL_PX / max(length(sl), 1e-3));
			float tf = max(t - v_lp.x * tr, 0.0);
			float fly = step(0.0, age) * (1.0 - step(t1, t));
			// width taper to 0 before the first landing; folded while the chip centre is off screen
			fly *= 1.0 - smoothstep(t1 - TDEB_LAND.x, t1 - TDEB_LAND.y, t);
			fly *= step(0.0, hc.w) * step(max(abs(hn.x), abs(hn.y)), TDEB_OFF_NDC);
			vec4 cv = MODELVIEW_MATRIX * vec4(toon_flight(vh, vy, az, tf) + lf, 1.0);
			vec3 tv = (MODELVIEW_MATRIX * vec4(cos(az) * vh, vy - DEB_G * tf, sin(az) * vh, 0.0)).xyz;
			vec3 side = safe_normalize(cross(tv, -cv.xyz));
			float wd = 0.5 * TDEB_TRAIL_W * st * (1.0 - v_lp.x) * fly;
			vp = vec4(cv.xyz + side * (v_lp.y * wd), 1.0);
			NORMAL = vec3(0.0, 1.0, 0.0);
		}
		POSITION = vfx_snap(PROJECTION_MATRIX * vp);
	}
}

void fragment() {
	float hk = DEB_HOT_K * safe_pow(clamp(1.0 - max(v_age, 0.0) / DEB_HOT_END, 0.0, 1.0), DEB_HOT_POW);
	float off = v_hot.y;
	float hs = v_hot.x;
	float nz = vnoise(v_lp.yz * DEB_BLOT_F + vec2(off, off * 0.37)) * 0.65 + vnoise(v_lp.xy * DEB_BLOT_F * 1.7 + vec2(3.1, off)) * 0.35;
	float blot = smoothstep(DEB_BLOT.x, DEB_BLOT.y, nz);
	float ny = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	vec3 alb = mix(mix(DEB_ALB, DEB_ALB_D1, COLOR.b), mix(DEB_ALB_B0, DEB_ALB_B1, COLOR.b), step(0.5, max(COLOR.r, COLOR.g)));
	alb *= v_alb * max(1.0 + DEB_HEMI * ny, 0.0);
	if (u_style_a.x > 0.5 && u_style_b.z < 0.5) {
		// Toon: flat two-band albedo by face direction, hard-edged heat blotch
		float up = step(0.0, ny);
		alb = vec3(mix(TOON_ALB.x, TOON_ALB.y, up));
		blot = step(0.5 * (DEB_BLOT.x + DEB_BLOT.y), nz);
	}
	vec3 em = DEB_HOT * (hk * hs * blot * step(0.5, COLOR.r));
	if (u_style_b.z > 0.5) {
		// PSX: 5-bit albedo
		alb = floor(clamp(alb, 0.0, 1.0) * 31.0 + 0.5) / 31.0;
	}
	if (OUTPUT_IS_SRGB) {
		// Compatibility reads ALBEDO / EMISSION as sRGB: hand it the sRGB encoding of the linear values
		alb = vfx_linear_to_srgb(alb);
		em = vfx_linear_to_srgb(em);
	}
	ALBEDO = alb;
	ROUGHNESS = DEB_ROUGH;
	METALLIC = 0.0;
	SPECULAR = DEB_SPEC;
	EMISSION = em * u_gain;
	if (u_toon_fx > 0.5) {
		// Toon: unlit flat colour (albedo / specular 0): two face bands by the fixed view light, black shell, pale trail; heat blotch kept
		float part = floor((UV2.x + 0.5) / TDEB_PART);   // 0 body, 1 shell, 2 trail (COLOR reads 0 in Compatibility here)
		vec3 tc = TDEB_TRAIL * TDEB_GAIN.z;
		if (part > 0.5 && part < 1.5) {
			tc = vec3(0.0);
		} else if (part < 0.5) {
			float lit = step(TDEB_LIT_T, dot(normalize(NORMAL), normalize(TDEB_L)));
			tc = mix(TDEB_SHADE * TDEB_GAIN.y, TDEB_LIT * TDEB_GAIN.x, lit) + DEB_HOT * (hk * hs * blot * step(0.5, COLOR.r));
		}
		if (OUTPUT_IS_SRGB) {
			tc = vfx_linear_to_srgb(tc);
		}
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		EMISSION = tc * u_gain;
	}
	if (vfx_psx()) {
		// PSX: block-bayer dissolve -> 4 flat tones by the plane normal -> 5-bit sRGB step -> unlit emission (+ residual heat)
		float px = vfx_px(VIEWPORT_SIZE.y);
		float pf = clamp((u_t - PDEB_FADE.x) / (PDEB_FADE.y - PDEB_FADE.x), 0.0, 1.0);
		if (vfx_bayer(vfx_cell(FRAGCOORD.xy, px)) < pf) {
			discard;
		}
		vec3 fn = safe_normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		fn *= sign(dot(fn, -VERTEX) + 1e-6);   // face the camera (derivative y direction differs by renderer)
		float k = dot(fn, normalize(PDEB_L));
		vec3 tone = PDEB_TONE0;
		vec3 tg = PDEB_GAIN0;
		if (k > PDEB_EDGE.z) {
			tone = PDEB_TONE3;
			tg = PDEB_GAIN3;
		} else if (k > PDEB_EDGE.y) {
			tone = PDEB_TONE2;
			tg = PDEB_GAIN2;
		} else if (k > PDEB_EDGE.x) {
			tone = PDEB_TONE1;
			tg = PDEB_GAIN1;
		}
		vec3 pc = vfx_q555(vfx_srgb_to_linear(tone), PDEB_Q_BAY) * tg
			+ vfx_q555(DEB_HOT * (hk * hs * step(0.5 * (DEB_BLOT.x + DEB_BLOT.y), nz) * step(0.5, COLOR.r)), PDEB_Q_BAY);
		if (OUTPUT_IS_SRGB) {
			pc = vfx_linear_to_srgb(pc);
		}
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		EMISSION = pc * u_gain;
	}
}
