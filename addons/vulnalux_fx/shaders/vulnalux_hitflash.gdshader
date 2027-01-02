// VulnaluxFlash3D body flash (body_fill > 0 or blinks > 1): the classic "hit flash". Set as the
// host's material_overlay while it plays, so it is drawn over the host's own material with the
// host's own skin and bones (any mesh, walking or still) and the host's material is never
// touched. The whole surface takes body_color (body_fill of the way), the rim a little more,
// held for hold_s and falling back by rim_s; with blinks > 1 it blinks on and off for blink_s
// (invincibility frames) instead.
// Colour: mixed over what is already drawn (blend_mix), unshaded, so the peak is the same flat
// colour in every renderer. Compatibility blends in sRGB where Forward+ / Mobile blend in linear
// light, so a part-way mix there reads darker and more saturated. With srgb_blend the shader
// lifts the mix amount and solves, per channel, the colour that lands where the linear mix would
// over a mid-bright surface (srgb_base): exact there, close over most bodies
// (godot-vfx-pack section 7, measured on the white mannequin in free_hitflash_1029).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled, fog_disabled;

uniform float vx_time = 0.0;
uniform float t0 = -100.0;
uniform float hold_s = 0.04;
uniform float rim_s = 0.12;
uniform int blinks = 1;
uniform float blink_s = 1.0;
uniform float blink_on = 0.5;
uniform float fill = 1.0;
uniform float rim_pow = 2.2;
uniform float rim_strength = 1.0;
uniform vec3 body_color : source_color = vec3(1.0);
uniform vec3 rim_color : source_color = vec3(1.0);
uniform float energy = 1.0;
uniform float strength = 1.0;
uniform bool srgb_blend = false;
uniform float srgb_pow = 0.6;
uniform float srgb_base = 0.55;
// How far toward the solved colour (Forward+'s filmic tonemap darkens a coloured mix a little
// more than the plain linear mix the solve aims at: 0.6 measured on hit_flash_damage).
uniform float srgb_solve = 0.6;

vec3 hf_to_srgb(vec3 l) {
	l = clamp(l, vec3(0.0), vec3(1.0));
	return mix(l * 12.92, 1.055 * pow(l, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), l));
}

vec3 hf_to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hf_env(float age) {
	if (blinks <= 1) {
		if (age < 0.0 || age > rim_s) {
			return 0.0;
		}
		if (age < hold_s) {
			return 1.0;
		}
		float x = (age - hold_s) / max(rim_s - hold_s, 1e-4);
		return (1.0 - x) * (1.0 - x);
	}
	if (age < 0.0 || age > blink_s) {
		return 0.0;
	}
	float period = blink_s / float(blinks);
	float ph = fract(age / period);
	// Square on / off with a one-frame-ish soft edge; the last blinks a little lighter.
	float on = smoothstep(0.0, 0.06, ph) * (1.0 - smoothstep(blink_on, blink_on + 0.06, ph));
	return on * mix(1.0, 0.7, age / blink_s);
}

void fragment() {
	float env = hf_env(vx_time - t0) * strength;
	if (env <= 0.001) {
		discard;
	}
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), rim_pow);
	float rim = clamp(fres * rim_strength, 0.0, 1.0);
	float a = clamp(env * (fill + (1.0 - fill) * rim), 0.0, 1.0);
	vec3 c = mix(body_color, rim_color, rim);
	if (srgb_blend) {
		// Compatibility: body_color arrives as written (sRGB). Where the linear mix over a
		// srgb_base surface lands, reached with the sRGB blend at the lifted amount.
		float a2 = max(pow(a, srgb_pow), 1e-3);
		vec3 sb = vec3(srgb_base);
		vec3 target = hf_to_srgb(hf_to_lin(sb) * (1.0 - a) + hf_to_lin(c) * energy * a);
		vec3 solved = clamp((target - sb * (1.0 - a2)) / a2, vec3(0.0), vec3(1.0));
		ALBEDO = mix(clamp(c * energy, vec3(0.0), vec3(1.0)), solved, srgb_solve);
		ALPHA = a2;
	} else {
		ALBEDO = max(c * energy, vec3(0.0));
		ALPHA = a;
	}
}
