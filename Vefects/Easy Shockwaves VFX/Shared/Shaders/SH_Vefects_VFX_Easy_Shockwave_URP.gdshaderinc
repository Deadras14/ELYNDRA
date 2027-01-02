// Vefects - SH_Vefects_VFX_Easy_Shockwave_URP (Unity URP, Amplify Shader Editor), Forward pass.
// Colored shockwave ring: a base texture panned along the ring and distorted by a normal map noise, with a small
// RGB split (chromatic aberration), desaturation and emission driven per particle. The ring is shaped by an
// intensity mask read along the mesh V coordinate, offset by a second noise and eroded by a smoothstep, then
// faded against the scene depth (soft particles).
// Vertex streams: TEXCOORD0.xy = UV, TEXCOORD0.z = custom offset (intensity mask V offset),
// TEXCOORD0.w = chromatic aberration (in 1/1000 UV), TEXCOORD1.x = noise multiply, TEXCOORD1.y = emissiveness,
// TEXCOORD1.z = desaturation, TEXCOORD1.w = erosion. Vertex color tints the color and multiplies the alpha.
// Render state (blend / cull) is set by the variant .gdshader files that include this one. Note: the Unity
// SubShader hard-codes Cull Back and the Forward pass Blend SrcAlpha OneMinusSrcAlpha, so the material's
// _Cull / _Src / _Dst floats have no effect in Unity: the culled variant matches the Unity look.

group_uniforms Base_Texture;
uniform sampler2D base_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform ivec3 base_texture_sampling = ivec3(0, 0, 1);
group_uniforms;

group_uniforms Noise;
uniform sampler2D noise_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform ivec3 noise_texture_sampling = ivec3(0, 0, 1);
/** xy = noise UV scale. */
uniform vec4 noise01_uvs = vec4(1.0, 1.0, 0.0, 0.0);
/** xy = noise panning speed. */
uniform vec4 noise01_uvp = vec4(0.1, 0.3, 0.0, 0.0);
group_uniforms;

group_uniforms Noise_Distortion;
// Unity default "white" on a normal map slot.
uniform sampler2D noise_distortion_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform ivec3 noise_distortion_texture_sampling = ivec3(0, 0, 1);
/** xy = distortion noise UV scale. */
uniform vec4 noise_dist_uvs = vec4(1.0, 1.0, 0.0, 0.0);
/** xy = distortion noise panning speed. */
uniform vec4 noise_dist_uvp = vec4(-0.2, -0.1, 0.0, 0.0);
/** xy = base texture UV scale. */
uniform vec4 tile_uvs = vec4(1.0, 1.0, 0.0, 0.0);
/** xy = base texture panning speed. */
uniform vec4 tile02_uvp = vec4(-0.2, -0.1, 0.0, 0.0);
uniform float noise01_intensity = -1.0;
uniform float noise02_intensity = 1.0;
uniform float custom_offset_lerp = 0.0;
uniform float custom_offset_base = 0.0;
group_uniforms;

group_uniforms Intensity_Mask;
uniform sampler2D intensity_mask : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform ivec3 intensity_mask_sampling = ivec3(0, 0, 1);
/** xy = intensity mask V scale (both components multiply the mesh V). */
uniform vec4 intensity_mask_uvs = vec4(1.0, 1.0, 0.0, 0.0);
uniform float intensity_mask_power = 1.0;
uniform float intensity_mask_multiply = 1.0;
group_uniforms;

group_uniforms Depth_Fade;
uniform float depth_fade = 0.0;
uniform float opacity_multiply = 1.0;
group_uniforms;

group_uniforms Opacity_Cutout_Mask;
uniform sampler2D opacity_mask : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform ivec3 opacity_mask_sampling = ivec3(0, 0, 1);
uniform vec4 opacity_mask_st = vec4(1.0, 1.0, 0.0, 0.0);
group_uniforms;

uniform float erosion_smoothness = 1.0;

#include "res://Vefects/Easy Shockwaves VFX/Shared/Shaders/VFX_Unity_Common.gdshaderinc"

/** HLSL smoothstep: with equal edges it is a step (x > edge), where GLSL's is undefined. */
float vfx_smoothstep(float edge0, float edge1, float x) {
	if (edge0 == edge1) {
		return x > edge0 ? 1.0 : 0.0;
	}
	return smoothstep(edge0, edge1, x);
}

void fragment() {
	vec2 uv = vfx_tc0.xy;

	// Base texture UV: panned, distorted by the normal map noise (UnpackNormalScale, then remapped once more
	// like the graph does: (n.xy - 0.5) * 2).
	vec2 dist_uv = TIME * noise_dist_uvp.xy + uv * noise_dist_uvs.xy;
	vec2 dist_normal = vfx_sample(noise_distortion_texture, dist_uv, noise_distortion_texture_sampling).rg * 2.0 - 1.0;
	vec2 tile_uv = TIME * tile02_uvp.xy + uv * tile_uvs.xy;
	vec2 base_uv = (dist_normal + -0.5) * 2.0 * noise02_intensity + tile_uv;

	// Chromatic aberration: red and blue sampled with opposite offsets.
	float aberration = vfx_tc0.w * 0.001;
	vec3 base = vec3(
			vfx_sample(base_texture, base_uv + aberration, base_texture_sampling).r,
			vfx_sample(base_texture, base_uv, base_texture_sampling).g,
			vfx_sample(base_texture, base_uv - vec2(aberration), base_texture_sampling).b);
	float desaturation = clamp(vfx_tc1.z, 0.0, 1.0);
	base = mix(base, vec3(dot(base, vec3(0.299, 0.587, 0.114))), desaturation);
	float emissiveness = vfx_tc1.y;
	float erosion = vfx_tc1.w;

	// Intensity mask: read along V, offset by the custom stream (or the base value) and by the noise.
	vec2 noise_uv = TIME * noise01_uvp.xy + uv * noise01_uvs.xy;
	float noise = vfx_sample(noise_texture, noise_uv, noise_texture_sampling).r * (noise01_intensity * vfx_tc1.x);
	float custom_offset = mix(custom_offset_base, vfx_tc0.z, custom_offset_lerp);
	vec2 mask_uv = noise + (uv.y * intensity_mask_uvs.xy + custom_offset);
	float mask = vfx_sample(intensity_mask, mask_uv, intensity_mask_sampling).g;
	float eroded = vfx_smoothstep(erosion, erosion + erosion_smoothness, mask);
	float intensity = clamp(clamp(vfx_pow(eroded, intensity_mask_power), 0.0, 1.0) * intensity_mask_multiply, 0.0, 1.0);

	vec2 opacity_uv = uv * opacity_mask_st.xy + opacity_mask_st.zw;
	float opacity = vfx_sample(opacity_mask, opacity_uv, opacity_mask_sampling).g;
	float fade = vfx_depth_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, depth_fade);

	vec3 color = (vfx_color * vec4(base * emissiveness * intensity, 0.0)).rgb;
	float alpha = clamp(intensity * opacity, 0.0, 1.0);
	alpha = clamp(alpha * fade, 0.0, 1.0);
	alpha = clamp(alpha * opacity_multiply, 0.0, 1.0);
	alpha = clamp(alpha * vfx_color.a, 0.0, 1.0);
	VFX_OUTPUT(color, alpha);
}
