@tool
class_name VfxBossHitDebug
extends MeshInstance3D
## Outline of an attack's hit shapes on the ground. It exists only while VfxBossAttack.debug_hit_area is on.
## Red = danger, green = safe, dashed = not live yet.

const WIDTH := 0.07
const LIFT := 0.05
const STEP_DEG := 5.0
const COL_DANGER := Color(1.0, 0.16, 0.10)
const COL_SAFE := Color(0.20, 1.0, 0.42)

var _im := ImmediateMesh.new()
var _key := 0

func _init() -> void:
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	m.render_priority = 100
	material_override = m

## shapes = VfxBossAttack._hit_shapes(), t = effect time (s). Rebuilds only when something changed.
func draw(shapes: Array, t: float) -> void:
	var lives := []
	for s in shapes:
		lives.append(t + 0.0001 >= s.t_on)
	var key := hash([shapes, lives])
	if key == _key:
		return
	_key = key
	_im.clear_surfaces()
	if shapes.is_empty():
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in shapes.size():
		var s: Dictionary = shapes[i]
		var col := COL_SAFE if s.safe else COL_DANGER
		for line in _outline(s):
			_ribbon(line, col, not lives[i])
	_im.surface_end()

## Closed or open polylines (local points) around one shape.
func _outline(s: Dictionary) -> Array:
	var out := []
	var c: Vector3 = s.center
	match s.kind:
		&"capsule":
			var a: Vector3 = s.a
			var b: Vector3 = s.b
			var ax := Vector2(b.x - a.x, b.z - a.z)
			var base := ax.angle() if ax.length_squared() > 0.000001 else 0.0
			var pts := _arc(b, s.r, base - PI * 0.5, base + PI * 0.5)
			pts.append_array(_arc(a, s.r, base + PI * 0.5, base + PI * 1.5))
			pts.append(pts[0])
			out.append(pts)
		&"ring":
			out.append(_arc(c, s.r, 0.0, TAU))
			if s.r_in > 0.0:
				out.append(_arc(c, s.r_in, 0.0, TAU))
		&"sector":
			if s.half_arc >= PI - 0.0001:
				out.append(_arc(c, s.r, 0.0, TAU))
				if s.r_in > 0.0:
					out.append(_arc(c, s.r_in, 0.0, TAU))
			else:
				var pts := _arc(c, s.r, s.ang - s.half_arc, s.ang + s.half_arc)
				if s.r_in > 0.0:
					pts.append_array(_arc(c, s.r_in, s.ang + s.half_arc, s.ang - s.half_arc))
				else:
					pts.append(c)
				pts.append(pts[0])
				out.append(pts)
		_:
			out.append(_arc(c, s.r, 0.0, TAU))
	return out

func _arc(c: Vector3, r: float, a0: float, a1: float) -> Array:
	var n := maxi(2, int(ceil(absf(a1 - a0) / deg_to_rad(STEP_DEG))))
	var pts := []
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / float(n))
		pts.append(c + Vector3(cos(a), 0.0, sin(a)) * r)
	return pts

func _ribbon(pts: Array, col: Color, dashed: bool) -> void:
	for i in pts.size() - 1:
		if dashed and i % 2 == 1:
			continue
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
		if d.length_squared() < 0.0000001:
			continue
		var side := Vector3(-d.z, 0.0, d.x).normalized() * (WIDTH * 0.5)
		var up := Vector3(0.0, LIFT, 0.0)
		for v in [a - side, b - side, b + side, a - side, b + side, a + side]:
			_im.surface_set_color(col)
			_im.surface_add_vertex(v + up)
