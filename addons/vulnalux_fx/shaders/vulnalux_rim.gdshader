// VulnaluxFlash3D: the hit pulse on the body that was hit. Set as the host's material_overlay
// for rim_s seconds, so it is drawn with the host's own skin and bones (any mesh, walking or
// still). A rim of light (fresnel) that flares white and falls back through the palette's
// edge colour; the face towards the camera stays clear.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded, shadows_disabled;

#include "res://addons/vulnalux_fx/shaders/vulnalux_common.gdshaderinc"

uniform float vx_time = 0.0;
uniform bool blood = true;
uniform float t0 = -100.0;
uniform float rim_s = 0.18;
uniform float rim_pow = 2.2;
uniform float strength = 1.0;
uniform vec3 col_fresh : source_color = vec3(0.42, 0.012, 0.012);
uniform vec3 col_dark : source_color = vec3(0.12, 0.003, 0.004);
uniform vec3 col_dry : source_color = vec3(0.085, 0.032, 0.02);
uniform vec3 col_core : source_color = vec3(1.0, 0.86, 0.74);
uniform vec3 col_edge : source_color = vec3(1.0, 0.3, 0.1);
uniform vec3 col_halo : source_color = vec3(0.5, 0.03, 0.02);
uniform float glow_gain = 2.4;

void fragment() {
	float age = vx_time - t0;
	if (age < 0.0 || age > rim_s) {
		discard;
	}
	float x = age / rim_s;
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), rim_pow);
	float env = smoothstep(0.0, 0.015, age) * pow(1.0 - x, 2.0);
	vec3 c = mix(col_edge, col_core, (1.0 - smoothstep(0.0, 0.3, x)) * fres);
	ALBEDO = vx_safe(c * fres * env * glow_gain * strength * 0.5);
	ALPHA = 1.0;
}
