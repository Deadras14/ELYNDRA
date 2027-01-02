// VFXKit common: noise, safe math, style, halo, output. Included by every master shader.
// ---- tuning constants ----
const float VFX_HALO_A = 0.48;   // halo weights for sigma 3w / 8w / 20w
const float VFX_HALO_B = 0.30;
const float VFX_HALO_C = 0.15;
const float VFX_HALO_S1 = 3.0;
const float VFX_HALO_S2 = 8.0;
const float VFX_HALO_S3 = 20.0;
const float VFX_INK = 0.35;      // Toon ink edge = color x this at the first band boundary
const float VFX_INK_PX = 1.5;    // ink width in screen pixels (fwidth units)
const float VFX_MAX = 16.0;      // NaN / Inf guard ceiling
const float VFX_TAU = 6.2831853;
const vec3 VFX_SCREEN_W = vec3(0.2126, 0.7152, 0.0722);   // Compatibility screen-blend alpha weights (sRGB luma)

// style: a = (bands, uv pixel cells, vertex snap resolution, time fps), b = (opacity, halo, dither, saturation)
uniform vec4 u_style_a = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 u_style_b = vec4(0.0, 1.0, 0.0, 1.0);
uniform float u_gain = 1.0;
uniform float u_pix_mul = 1.0;   // per-layer multiplier of the UV pixel cell count (1 = style value)
uniform float u_band_lo = 0.0;   // Toon: alpha ramps 0 -> opacity from this band level up (0 = flat opacity)
uniform float u_op_mul = 1.0;    // per-layer multiplier of the style opacity (0 = additive in every style)
uniform float u_bands_max = 0.0; // per-layer cap of the style band count (0 = style value)

// ---- noise (hatchfx h21 / vnoise) ----
float h21(vec2 p) {
	vec2 a = fract(p * vec2(0.2137, 0.1747) + vec2(0.37, 0.61));
	float s = a.x * 57.83 + a.y * 31.29 + a.x * a.y * 113.7;
	return fract(s * fract(s * 0.0731 + 0.47));
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}

// ---- safe math ----
float safe_pow(float x, float e) { return pow(max(x, 1e-6), e); }
vec3 safe_normalize(vec3 v) { return v * inversesqrt(max(dot(v, v), 1e-20)); }
vec2 safe_normalize2(vec2 v) { return v * inversesqrt(max(dot(v, v), 1e-20)); }
float safe_atan(float y, float x) { return atan(y, x + 1e-6); }

// ---- halo: core(d) is the caller's, this is the soft part ----
float vfx_g(float d, float s) { float q = d / max(s, 1e-5); return exp(-q * q); }
float vfx_halo(float d, float w) {
	return VFX_HALO_A * vfx_g(d, VFX_HALO_S1 * w) + VFX_HALO_B * vfx_g(d, VFX_HALO_S2 * w) + VFX_HALO_C * vfx_g(d, VFX_HALO_S3 * w);
}

// ---- style helpers ----
vec2 vfx_uv(vec2 uv) {
	float n = u_style_a.y * u_pix_mul;
	return n > 0.5 ? (floor(uv * n) + 0.5) / n : uv;
}
vec4 vfx_snap(vec4 clip) {
	float n = u_style_a.z;
	if (n > 0.5) {
		vec2 ndc = clip.xy / max(abs(clip.w), 1e-5);
		ndc = floor(ndc * n + 0.5) / n;
		clip.xy = ndc * abs(clip.w);
	}
	return clip;
}
float vfx_bayer(vec2 fc) {
	ivec2 p = ivec2(mod(floor(fc), 4.0));
	int i = p.x + p.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}
vec3 vfx_linear_to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

// ---- PSX (screen-block look). vfx_out below hands PSX to vfx_out_psx; its own body is unchanged. ----
const float VFX_PSX_ROWS = 216.0;    // virtual rows (1080p -> 5 px blocks, 384x216)
const float VFX_PSX_LEVELS = 31.0;   // colour steps per channel in sRGB (32 levels, 5-5-5)
const float VFX_PSX_LUM_CUT = 0.06;  // drop the fragment below this emission (max rgb) ...
const float VFX_PSX_A_CUT = 0.08;    // ... when dark-matter alpha is also below this

vec3 vfx_srgb_to_linear(vec3 s) {
	s = max(s, vec3(0.0));
	return mix(s / 12.92, pow((s + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), s));
}
// true only for the PSX look: vertex snap on and dither on
bool vfx_psx() { return u_style_a.z > 0.5 && u_style_b.z > 0.5; }
// block size in screen pixels for viewport height vh (1080 -> 5, min 1)
float vfx_px(float vh) { return max(1.0, floor(vh / VFX_PSX_ROWS + 0.5)); }
// integer block index of fragment coord fc (FRAGCOORD.xy); feed it to vfx_bayer for block dither
vec2 vfx_cell(vec2 fc, float px) { return floor(fc / px); }
// offset from fc to its block centre (X_c = X + dFdx(X) * d.x + dFdy(X) * d.y)
vec2 vfx_cdelta(vec2 fc, float px) { return (floor(fc / px) + 0.5) * px - fc; }
// PSX: snap the clip position to block corners in pixel space (vp = VIEWPORT_SIZE); other looks: vfx_snap (unchanged)
vec4 vfx_snap_px(vec4 clip, vec2 vp) {
	if (!vfx_psx()) {
		return vfx_snap(clip);
	}
	float w = max(abs(clip.w), 1e-5);
	float px = vfx_px(vp.y);
	vec2 p = (clip.xy / w * 0.5 + 0.5) * vp;
	p = floor(p / px + 0.5) * px;
	clip.xy = (p / vp * 2.0 - 1.0) * w;
	return clip;
}
// PSX flat ground layers (pv / nv = view-space vertex / plane normal): vfx_snap_px, then clip z = the unsnapped plane's depth
// under the snapped pixel. Snapping xy alone kept each corner's old depth, tilting the depth plane up to a block (~2.5 px) of
// floor depth: under camera shake a whole triangle went below the floor and failed the depth test. z/w is affine in screen space
// over a plane, so every pixel now tests at the true plane height (colour, xy and w unchanged).
vec4 vfx_snap_px_plane(vec4 clip, vec2 vp, vec3 pv, vec3 nv, mat4 proj, mat4 iproj) {
	vec4 s = vfx_snap_px(clip, vp);
	if (!vfx_psx() || clip.w <= 1e-5) {
		return s;
	}
	vec2 ndc = s.xy / s.w;
	vec4 a4 = iproj * vec4(ndc, 0.25, 1.0);
	vec4 b4 = iproj * vec4(ndc, 0.75, 1.0);
	vec3 a = a4.xyz / a4.w;
	vec3 b = b4.xyz / b4.w;
	float den = dot(nv, b - a);
	if (abs(den) < 1e-7) {
		return s;
	}
	vec4 cq = proj * vec4(a + (b - a) * (dot(nv, pv - a) / den), 1.0);
	s.z = cq.z / cq.w * s.w;
	return s;
}
// linear colour -> sRGB 31-step ordered quantise (bay = bayer threshold) -> linear
vec3 vfx_q555(vec3 lin, float bay) {
	vec3 s = vfx_linear_to_srgb(clamp(lin, vec3(0.0), vec3(1.0)));
	s = floor(s * VFX_PSX_LEVELS + bay) / VFX_PSX_LEVELS;
	return vfx_srgb_to_linear(min(s, vec3(1.0)));
}
// vfx_out for the PSX look (same arguments): faint drop, dark matter cutout, sRGB 31-step colour.
// fc picks the bayer cell: pass vfx_cell(FRAGCOORD.xy, px) for block dither.
vec4 vfx_out_psx(vec3 col, float dark_a, vec2 fc, bool out_srgb) {
	col = max(col, vec3(0.0)) * u_gain;
	float bay = vfx_bayer(fc);
	if (max(max(col.r, col.g), col.b) < VFX_PSX_LUM_CUT && dark_a < VFX_PSX_A_CUT) {
		return vec4(0.0);
	}
	float bands = u_style_a.x;
	if (u_bands_max > 0.5 && bands > 0.5) {
		bands = min(bands, u_bands_max);
	}
	float alpha = 0.0;
	if (bands > 0.5) {
		float lum = max(max(col.r, col.g), col.b);
		float d = (bay - 0.5) * u_style_b.z / bands;
		float lv = lum + d;
		float mask = step(0.5 / bands, lv);
		float q = clamp(floor(lv * bands + 0.5) / bands, 0.0, 1.5);
		col = col / max(lum, 1e-4) * q * mask;
		alpha = u_style_b.x * u_op_mul * mask;
		if (u_band_lo > 0.0) {
			alpha *= smoothstep(u_band_lo, 1.0, q);
		}
	}
	dark_a = step(bay, dark_a);
	float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = max(mix(vec3(l), col, u_style_b.w), vec3(0.0));
	col = vfx_q555(col, bay);
	alpha = max(alpha, dark_a);
	if (out_srgb) {
		col = vfx_linear_to_srgb(col);
		alpha = max(alpha, clamp(dot(col, VFX_SCREEN_W), 0.0, 1.0));
	}
	return vec4(clamp(col, vec3(0.0), vec3(VFX_MAX)), clamp(alpha, 0.0, 1.0));
}

// col: linear premultiplied emission. dark_a: alpha of dark matter (smoke, soot), already in col.
// returns (rgb, alpha) for blend_premul_alpha.
vec4 vfx_out(vec3 col, float dark_a, vec2 fc, bool out_srgb) {
	if (vfx_psx()) {
		return vfx_out_psx(col, dark_a, fc, out_srgb);
	}
	col = max(col, vec3(0.0)) * u_gain;
	float bands = u_style_a.x;
	if (u_bands_max > 0.5 && bands > 0.5) {
		bands = min(bands, u_bands_max);
	}
	float alpha = 0.0;
	float bay = vfx_bayer(fc);
	if (bands > 0.5) {
		float lum = max(max(col.r, col.g), col.b);
		float d = (bay - 0.5) * u_style_b.z / bands;
		float lv = lum + d;
		float t0 = 0.5 / bands;
		float mask = step(t0, lv);
		float q = clamp(floor(lv * bands + 0.5) / bands, 0.0, 1.5);
		vec3 hue = col / max(lum, 1e-4);
		col = hue * q * mask;
		if (u_style_a.y < 0.5) {
			float fw = max(fwidth(lum), 1e-4);
			float ink = mask * (1.0 - step(VFX_INK_PX * fw, lv - t0));
			col *= mix(1.0, VFX_INK, ink);
		}
		alpha = u_style_b.x * u_op_mul * mask;
		if (u_band_lo > 0.0) {
			alpha *= smoothstep(u_band_lo, 1.0, q);
		}
		float da = dark_a + d;
		dark_a = clamp(floor(da * bands + 0.5) / bands, 0.0, 1.0);
	}
	float sat = u_style_b.w;
	float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = max(mix(vec3(l), col, sat), vec3(0.0));
	if (u_style_b.z > 0.5) {
		col = floor(clamp(col, 0.0, 1.0) * 31.0 + bay) / 31.0;
	}
	alpha = max(alpha, dark_a);
	if (out_srgb) {
		col = vfx_linear_to_srgb(col);
		// screen-like blend in the sRGB buffer: scalar alpha = luma, not max(rgb) (max over-subtracts the other channels -> tint)
		alpha = max(alpha, clamp(dot(col, VFX_SCREEN_W), 0.0, 1.0));
	}
	return vec4(clamp(col, vec3(0.0), vec3(VFX_MAX)), clamp(alpha, 0.0, 1.0));
}
