@tool
class_name VfxBossStyle
extends Resource
## Look of every VFXKit effect: two vec4 uniforms. Edit a preset or the raw values; effects follow the `changed` signal.

enum Preset { MODERN, TOON, PSX, CUSTOM }

# a = (bands, UV pixel cells, vertex snap resolution, time fps), b = (opacity, halo, dither, saturation)
const PRESET_A := [Vector4(0, 0, 0, 0), Vector4(3, 0, 0, 0), Vector4(4, 48, 120, 15)]
const PRESET_B := [Vector4(0.0, 1.0, 0, 1.0), Vector4(0.85, 0.15, 0, 1.15), Vector4(0.5, 0, 1, 1.0)]

@export var preset: Preset = Preset.MODERN:
	set(v):
		preset = v
		if v != Preset.CUSTOM:
			style_a = PRESET_A[v]
			style_b = PRESET_B[v]
		emit_changed()
@export var style_a := Vector4(0, 0, 0, 0):
	set(v):
		style_a = v
		emit_changed()
@export var style_b := Vector4(0.0, 1.0, 0, 1.0):
	set(v):
		style_b = v
		emit_changed()

static func make(p: int) -> VfxBossStyle:
	var s := VfxBossStyle.new()
	s.preset = p
	return s

## Time step for the timeline (0 = continuous).
func time_fps() -> float:
	return style_a.w
