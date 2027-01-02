class_name MobFX extends Node3D
## Drop-in mob: model + animations + sounds + effects, all synced by mob_events.json.
## Usage:  var m := MobFX.create("Orc_Warrior", "Green"); add_child(m); m.play("Attack")
## The "event" signal fires on every key moment (use the "Impact"/"hit" moments to apply damage).
signal event(clip: String, sound: String, effect: String)
const LOOPS := ["Idle", "Walk", "Run", "Disguise"]
static var base := ""  ## folder that contains GLB/ and Audio/. Empty = the folder of this script
static var _tabla := {}
static var _tex := {}
@export var mob := "Orc_Warrior"
@export var variant := "Green"
@export var effects := true
@export var sounds := true
@export var volume_db := -4.0
var ap: AnimationPlayer; var esq: Skeleton3D; var malla: MeshInstance3D; var datos := {}; var alto := 1.0
var col := Color.WHITE; var col_t := Color.WHITE
var _clip := ""; var _pos := -1.0; var _cintas := []; var _vivos := []; var _bolas := []

static func create(m: String, v: String) -> MobFX:
	var n := MobFX.new(); n.mob = m; n.variant = v; n.name = m; return n

func _ready() -> void:
	process_priority = 50    # after the AnimationPlayer: trails and effects read this frame's pose
	if base == "": base = (get_script() as Script).resource_path.get_base_dir()
	if _tabla.is_empty(): _tabla = JSON.parse_string(FileAccess.get_file_as_string((get_script() as Script).resource_path.get_base_dir() + "/mob_events.json"))
	datos = _tabla[mob]; var f: Dictionary = datos.fx; col = Color(f.get("var", {}).get(variant, f.c)); col_t = Color(f.tr).lerp(col, .25) if f.has("var") and f.var.has(variant) else Color(f.tr)
	var ruta := base.path_join("GLB/%s_%s.glb" % [mob, variant]); var e: Node
	if ResourceLoader.exists(ruta): e = (load(ruta) as PackedScene).instantiate()
	else: var d := GLTFDocument.new(); var s := GLTFState.new(); d.append_from_file(ruta, s); e = d.generate_scene(s)
	add_child(e); ap = e.find_children("*", "AnimationPlayer")[0]; esq = e.find_children("*", "Skeleton3D")[0]; malla = e.find_children("*", "MeshInstance3D")[0]
	malla.extra_cull_margin = 2.0; var c := malla.get_aabb(); alto = c.position.y + c.size.y
	for n in ap.get_animation_list(): ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR if n in LOOPS else Animation.LOOP_NONE
	if effects: _aura(f.get("aura", ""))
	play("Idle")

func play(clip: String, blend := .12, speed := 1.0) -> void:
	for i in malla.mesh.get_surface_count(): malla.set_surface_override_material(i, null)
	_soltar_cintas(); ap.stop(true); ap.play(clip, blend, speed); _clip = clip; _pos = -.0001

func _soltar_cintas() -> void:    # an interrupted attack must not leave its trail behind
	for c in _cintas:
		if is_instance_valid(c.n): c.n.queue_free()
	_cintas.clear()

func _exit_tree() -> void:    # nothing may stay floating if the mob is removed in the middle of a spell
	_soltar_cintas()
	for n in _vivos.map(func(v): return v[0]) + _bolas: if is_instance_valid(n): n.queue_free()
	_vivos.clear(); _bolas.clear()

func _process(d: float) -> void:
	if ap == null: return
	if ap.is_playing() or _pos >= 0:
		var an := ap.get_animation(_clip); var L := an.length; var p := ap.current_animation_position if ap.is_playing() else L
		for e: Dictionary in datos.clips.get(_clip, []):
			var t: float = e.t * L
			if (t > _pos and t <= p) if p >= _pos else (t > _pos or t <= p): _momento(e, L)
		_pos = p
	_cinta(d)

func _momento(e: Dictionary, L: float) -> void:
	event.emit(_clip, e.s, e.fx)
	if sounds and e.s != "": _son(e.s, ancla(e.get("b", "")) if e.has("b") else global_position + Vector3.UP * alto * .5)
	if effects and e.fx != "": _efecto(e, L)

# ---------------------------------------------------------------- positions
func _b2g(a: Array) -> Vector3: return Vector3(a[0], a[2], -a[1])
func punto(hueso: String, p: Vector3) -> Vector3:
	var i := esq.find_bone(hueso)
	if i < 0: i = esq.find_bone(hueso.replace(".", "_"))
	return esq.global_transform * (esq.get_bone_global_pose(i) * (esq.get_bone_global_rest(i).affine_inverse() * p)) if i >= 0 else global_transform * p
func ancla(b: String) -> Vector3:
	match b:
		"": return global_position
		"@tip": return punto(_arma(), _b2g(datos.tip))
		"@base": return punto(_arma(), _b2g(datos.base))
		"@mouth": return punto("Hips" if mob == "Treasure_Mimic" else ("Mid" if mob == "Slime" else "Head"), _b2g(datos.mouth))
		"@hands": var a := ancla("Hand.R"); var c := ancla("Hand.L"); return (a + c) * .5
	var i := esq.find_bone(b)
	if i < 0: i = esq.find_bone(b.replace(".", "_"))
	return esq.global_transform * esq.get_bone_global_pose(i).origin if i >= 0 else global_position
func _arma() -> String:
	return {"Venom_Spider": "Leg1B.R", "Treasure_Mimic": "Tongue4", "Slime": "Tip", "Cave_Bat": "Foot.R"}.get(mob, "Hand.R")
func piso(p: Vector3) -> Vector3: return Vector3(p.x, global_position.y, p.z)

# ---------------------------------------------------------------- sound
func _son(n: String, p: Vector3) -> void:
	var r := base.path_join("Audio/%s/%s_%s.wav" % [mob, mob, n]); var s: AudioStream
	if _tex.has(r): s = _tex[r]
	else: s = load(r) if ResourceLoader.exists(r) else AudioStreamWAV.load_from_file(r); _tex[r] = s
	var a := AudioStreamPlayer3D.new(); a.stream = s; a.pitch_scale = randf_range(.95, 1.05); a.volume_db = volume_db; a.unit_size = 9; a.max_db = 0; a.attenuation_filter_cutoff_hz = 20500
	_fuera().add_child(a); a.global_position = p; a.play(); a.finished.connect(a.queue_free)
func _fuera() -> Node: return get_parent()

# ---------------------------------------------------------------- effect parts
static func tex(n: String) -> Texture2D:
	if _tex.has(n): return _tex[n]
	var im := Image.create(128, 128, true, Image.FORMAT_RGBA8); var fn := FastNoiseLite.new(); fn.frequency = .022; fn.fractal_octaves = 4; fn.seed = n.length()
	for y in 128: for x in 128:
		var u := Vector2(x - 63.5, y - 63.5) / 63.5; var r := u.length(); var a := 0.0; var g := 1.0
		match n:
			"dot": a = pow(clampf(1 - r, 0, 1), 2.2)
			"spark": a = pow(clampf(1 - absf(u.x) * 5.0, 0, 1), 1.5) * pow(clampf(1 - absf(u.y), 0, 1), .8)
			"smoke": var q := fn.get_noise_2d(x, y); a = clampf((1 - r) * 1.7 + q * 1.1 - .28, 0, 1); a = a * a * (3 - 2 * a) * smoothstep(1.0, .75, r); g = .78 + .35 * fn.get_noise_2d(x + 300, y) - .16 * u.y
			"flame": var q := fn.get_noise_2d(x, y * .6); var w := .62 * sqrt(clampf(1 - absf(u.y * .95 - .1), 0, 1)) * (.55 + .45 * clampf(u.y + .7, 0, 1.4)); a = smoothstep(w, w * .25, absf(u.x + q * .18)) * smoothstep(1.0, .7, r)
			"leaf": a = 1.0 if absf(u.x) < .42 * (1 - u.y * u.y) * (1.0 - .25 * u.y) and absf(u.y) < .97 else 0.0; g = .7 + .4 * smoothstep(0, .06, absf(u.x)) - .15 * u.y
			"coin": a = smoothstep(.93, .87, r); g = (.80 if r > .74 else 1.0) + (.25 if absf(u.x) < .12 and absf(u.y) < .42 else 0.0) - .2 * (u.y + u.x)
			"drop": a = smoothstep(.95, .75, r); g = .75 + .6 * pow(clampf(1 - (u - Vector2(-.3, -.35)).length() * 1.7, 0, 1), 2)
			"soul": var w := clampf(.55 - .38 * (u.y + .35), 0, 1) if u.y > -.35 else sqrt(clampf(.30 - pow(u.y + .35, 2), 0, 1)); a = smoothstep(maxf(w, .02), w * .4, absf(u.x + .12 * sin(u.y * 6) * clampf(u.y + .4, 0, 1))) * smoothstep(1.0, .6, u.y) * smoothstep(-.93, -.80, u.y); if (Vector2(absf(u.x), u.y) - Vector2(.2, -.38)).length() < .1: a = 0.0
		im.set_pixel(x, y, Color(g, g, g, a))
	im.generate_mipmaps(); _tex[n] = ImageTexture.create_from_image(im); return _tex[n]
static func _mat_p(t: String, suma: bool) -> StandardMaterial3D:
	var k := "m" + t + str(suma)
	if _tex.has(k): return _tex[k]
	var m := StandardMaterial3D.new(); m.albedo_texture = tex(t); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.vertex_color_use_as_albedo = true; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.proximity_fade_enabled = t in ["smoke", "dot"]; m.proximity_fade_distance = .25
	if suma: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if t in ["leaf", "coin"]: m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tex[k] = m; return m
## o: tex, add, n, life, vel [min,max], dir, spread, grav, size [min,max], grow [start,end], c0, c1, box/ring radius, damp, spin, loop, turb, align, mesh
func _part(p: Vector3, o: Dictionary, padre: Node = null) -> GPUParticles3D:
	var g := GPUParticles3D.new(); var m := ParticleProcessMaterial.new(); g.amount = maxi(1, int(o.n)); g.lifetime = o.life; g.one_shot = not o.get("loop", false); g.explosiveness = o.get("expl", 1.0 if g.one_shot else 0.0); g.randomness = .4; g.local_coords = o.get("local", false); g.fixed_fps = 60
	var v: Array = o.get("vel", [0, 0]); m.initial_velocity_min = v[0]; m.initial_velocity_max = v[1]; m.direction = o.get("dir", Vector3.UP); m.spread = o.get("spread", 45.0); m.gravity = Vector3(0, o.get("grav", 0.0), 0); var dm: float = o.get("damp", 0.0); m.damping_min = dm; m.damping_max = dm * 1.4; m.lifetime_randomness = .35
	var s: Array = o.get("size", [.1, .2]); m.scale_min = s[0]; m.scale_max = s[1]; var gr: Array = o.get("grow", [1.0, 1.0]); var cu := Curve.new(); cu.max_value = maxf(1.0, maxf(gr[0], gr[1])); cu.add_point(Vector2(0, gr[0])); cu.add_point(Vector2(1, gr[1])); var ct := CurveTexture.new(); ct.curve = cu; m.scale_curve = ct
	var c0: Color = o.get("c0", Color.WHITE); var c1: Color = o.get("c1", Color(c0, 0)); var gd := Gradient.new(); gd.offsets = PackedFloat32Array([0, .12, .55, 1]); gd.colors = PackedColorArray([Color(c0, c0.a * o.get("fin", 1.0)), c0, c0.lerp(c1, .5), Color(c1, 0)]); var gt := GradientTexture1D.new(); gt.gradient = gd; gt.use_hdr = true; m.color_ramp = gt
	if o.has("ring"): m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING; m.emission_ring_axis = Vector3.UP; m.emission_ring_radius = o.ring; m.emission_ring_inner_radius = o.ring * .6; m.emission_ring_height = .02; m.radial_velocity_min = o.get("rad", [0, 0])[0]; m.radial_velocity_max = o.get("rad", [0, 0])[1]
	elif o.has("ball"): m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE if o.get("hacia", 0.0) != 0.0 else ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = o.ball; m.radial_velocity_min = -o.get("hacia", 0.0); m.radial_velocity_max = -o.get("hacia", 0.0) * .8
	elif o.has("box"): m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = o.box
	m.angle_min = 0.0 if o.get("align", false) or o.get("up", false) else -180.0; m.angle_max = -m.angle_min; var sp: float = o.get("spin", 0.0); m.angular_velocity_min = -sp; m.angular_velocity_max = sp
	if o.get("turb", 0.0) > 0: m.turbulence_enabled = true; m.turbulence_noise_strength = o.turb; m.turbulence_noise_scale = 2.2; m.turbulence_influence_min = .06; m.turbulence_influence_max = .16
	if o.has("mesh"): g.draw_pass_1 = o.mesh; m.angle_min = -180; m.angle_max = 180; m.particle_flag_rotate_y = true
	else:
		var q := QuadMesh.new(); q.size = Vector2(1, 1); var mt := _mat_p(o.get("tex", "dot"), o.get("add", false))
		if o.get("align", false): mt = mt.duplicate(); mt.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED; m.particle_flag_align_y = true; q.size = Vector2(.35, o.get("len", 1.0)); mt.cull_mode = BaseMaterial3D.CULL_DISABLED; g.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
		q.material = mt; g.draw_pass_1 = q
	g.process_material = m; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if not o.has("mesh") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON; g.visibility_aabb = AABB(Vector3(-4, -3, -4), Vector3(8, 8, 8))
	(padre if padre else _fuera()).add_child(g); g.global_position = p; g.emitting = true
	if g.one_shot: g.finished.connect(g.queue_free)
	return g
func _luz(p: Vector3, c: Color, e: float, r: float, d: float) -> void:
	var l := OmniLight3D.new(); l.light_color = c; l.light_energy = e; l.omni_range = r; _fuera().add_child(l); l.global_position = p; var t := l.create_tween(); t.tween_property(l, "light_energy", 0.0, d).set_ease(Tween.EASE_OUT); t.tween_callback(l.queue_free)
const SH_RING := "shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled; uniform vec4 c : source_color; uniform float t; uniform float w = .16; void fragment(){ vec2 u=UV*2.-1.; float r=length(u); float a=atan(u.y,u.x); float R=mix(.12,.94,1.-pow(1.-t,2.6)); float n=.5+.5*sin(a*9.+sin(a*5.)*2.); float k=smoothstep(R-w*(1.2+n*.8),R,r)*smoothstep(R+.03,R,r); k+=.35*smoothstep(R,0.,r)*pow(1.-t,3.); ALBEDO=c.rgb*(1.+k); ALPHA=clamp(k*pow(1.-t,1.3)*c.a*.75,0.,1.);}"
const SH_CRACK := "shader_type spatial; render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled; uniform vec4 c : source_color; uniform float t; uniform float s; vec2 h(vec2 p){p=vec2(dot(p,vec2(127.1,311.7)),dot(p,vec2(269.5,183.3)))+s; return fract(sin(p)*43758.5453);} void fragment(){ vec2 u=UV*2.-1.; float r=length(u); vec2 x=u*3.4+s; vec2 n=floor(x),f=fract(x); vec2 mg,mr; float md=8.; for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){vec2 g=vec2(float(i),float(j)); vec2 q=g+h(n+g)-f; float d=dot(q,q); if(d<md){md=d;mr=q;mg=g;}} md=8.; for(int j=-2;j<=2;j++)for(int i=-2;i<=2;i++){vec2 g=mg+vec2(float(i),float(j)); vec2 q=g+h(n+g)-f; if(dot(mr-q,mr-q)>.00001) md=min(md,dot(.5*(mr+q),normalize(q-mr)));} float an=atan(u.y,u.x); float ra=.72+.2*sin(an*5.+s)+.1*sin(an*11.); float ap=smoothstep(0.,.12,t); float k=smoothstep(.075*(1.-r/ra),0.,md)*smoothstep(ra*ap,ra*ap*.6,r); float glow=smoothstep(.28,0.,md)*smoothstep(ra*ap,0.,r); float hot=pow(1.-t,2.2); ALBEDO=mix(vec3(.02,.016,.014),c.rgb*2.4,clamp(hot*1.2*k,0.,1.))+c.rgb*glow*hot*.6; ALPHA=clamp(k*.92+glow*hot*.55,0.,1.)*smoothstep(1.,.65,t);}"
const SH_ONDA := "shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled; uniform vec4 c : source_color; uniform float t; void fragment(){ vec2 u=UV*2.-1.; float r=length(u); float k=0.; for(int i=0;i<2;i++){float R=.25+t*.7-float(i)*.13; k+=smoothstep(.13,0.,abs(r-R))*(1.-float(i)*.5);} k*=sin(3.1416*pow(t,.7)); ALBEDO=c.rgb; ALPHA=k*c.a*smoothstep(1.,.7,r)*.28;}"
const SH_FADE := "shader_type spatial; render_mode cull_disabled; uniform sampler2D ta : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D tn : hint_normal, filter_linear_mipmap_anisotropic; uniform sampler2D to; uniform sampler2D te : source_color; uniform vec4 c : source_color; uniform float t; uniform float em; uniform float esc; uniform float met; varying vec3 q; float h(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);} float n(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z);} void vertex(){q=VERTEX/esc;} void fragment(){ float v=n(q*9.)*.55+n(q*21.)*.3+n(q*47.)*.15; float d=v-(t*1.02-.05); if(d<0.) discard; vec3 o=texture(to,UV).rgb; ALBEDO=texture(ta,UV).rgb; NORMAL_MAP=texture(tn,UV).rgb; ROUGHNESS=o.g; METALLIC=o.b*met; float b=smoothstep(.085,0.,d)*smoothstep(0.,.08,t); EMISSION=texture(te,UV).rgb*em+c.rgb*b*3.2+vec3(1.)*pow(b,4.)*1.2;}"
func _sh(cod: String) -> Shader:
	if not _tex.has(cod): var s := Shader.new(); s.code = cod; _tex[cod] = s
	return _tex[cod]
func _plano(p: Vector3, cod: String, lado: float, d: float, c: Color, piso_ := true, extra := {}) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE * lado; m.mesh = q; var s := ShaderMaterial.new(); s.shader = _sh(cod); s.set_shader_parameter("c", c)
	for k in extra: s.set_shader_parameter(k, extra[k])
	m.material_override = s; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _fuera().add_child(m); m.global_position = p
	if piso_: m.rotation = Vector3(-PI / 2, randf() * TAU, 0)
	else: m.global_rotation = global_rotation
	var t := m.create_tween(); t.tween_method(func(v: float) -> void: s.set_shader_parameter("t", v), 0.0, 1.0, d); t.tween_callback(m.queue_free); return m
static func _roca() -> Mesh:
	if _tex.has("roca"): return _tex["roca"]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var ic := [Vector3(0, .5, 0), Vector3(.42, .12, .1), Vector3(.05, .05, .5), Vector3(-.45, .1, .12), Vector3(-.12, -.02, -.46), Vector3(.1, -.48, .02)]
	for f in [[0, 2, 1], [0, 3, 2], [0, 4, 3], [0, 1, 4], [5, 1, 2], [5, 2, 3], [5, 3, 4], [5, 4, 1]]:
		for i in f: st.add_vertex(ic[i])
	st.generate_normals(); var m := StandardMaterial3D.new(); m.albedo_color = Color(.33, .30, .27); m.roughness = .95; m.cull_mode = BaseMaterial3D.CULL_DISABLED; st.set_material(m); _tex["roca"] = st.commit(); return _tex["roca"]
static func _hueso() -> Mesh:
	if _tex.has("hueso"): return _tex["hueso"]
	var c := CapsuleMesh.new(); c.radius = .10; c.height = .8; c.radial_segments = 8; c.rings = 3; var m := StandardMaterial3D.new(); m.albedo_color = Color(.86, .80, .66); c.material = m; _tex["hueso"] = c; return c
static func _moneda() -> Mesh:
	if _tex.has("moneda"): return _tex["moneda"]
	var c := CylinderMesh.new(); c.top_radius = .5; c.bottom_radius = .5; c.height = .12; c.radial_segments = 14; c.rings = 1; var m := StandardMaterial3D.new(); m.albedo_color = Color(1, .74, .20); m.metallic = .9; m.roughness = .25; m.emission_enabled = true; m.emission = Color(.5, .3, .02); m.emission_energy_multiplier = .5; var st := SurfaceTool.new(); st.append_from(c, 0, Transform3D(Basis(Vector3(1, 0, .35).normalized(), 1.05), Vector3.ZERO)); st.set_material(m); _tex["moneda"] = st.commit(); return _tex["moneda"]

# ---------------------------------------------------------------- effects
func _efecto(e: Dictionary, L: float) -> void:
	var k: float = e.get("k", 1.0); var h := alto; var b: String = e.get("b", ""); var p := ancla(b); var fr := global_basis.z.normalized(); var hd := Color(col.r * 1.8, col.g * 1.8, col.b * 1.8, 1); var po := Color(.62, .55, .46, .55)
	match e.fx:
		"dust": _part(piso(p) + Vector3.UP * .03 * h, {tex = "smoke", n = 5 + 4 * k, life = .55 + .15 * k, vel = [.2 * h, .7 * h * k], spread = 80.0, damp = 1.6, size = [.10 * h * k, .20 * h * k], grow = [.5, 1.6], c0 = Color(po, .38), ring = .06 * h, rad = [.2 * h, .6 * h], spin = 40.0})
		"dust_ring":
			_part(piso(p) + Vector3.UP * .05 * h, {tex = "smoke", n = 26 * k, life = .95, vel = [.05, .35 * h], spread = 60.0, damp = 2.4, size = [.20 * h, .38 * h], grow = [.5, 1.7], c0 = Color(po, .46), ring = .24 * h, rad = [1.1 * h * k, 2.2 * h * k], spin = 50.0}); _part(piso(p) + Vector3.UP * .04, {mesh = _roca(), n = 9 * k, life = .8, vel = [1.0 * h, 2.1 * h], spread = 60.0, grav = -8.5, size = [.02 * h, .055 * h], c0 = Color.WHITE, c1 = Color.WHITE, spin = 500.0})
		"slam":
			var q := piso(p); _plano(q + Vector3.UP * .03, SH_CRACK, 2.5 * h * k, 2.4, col, true, {s = randf() * 9.0}); _plano(q + Vector3.UP * .05, SH_RING, 3.6 * h * k, .60, Color(col.lightened(.25), 1)); _luz(q + Vector3.UP * .4 * h, col, 5.0, 4.5 * h, .45)
			_part(q + Vector3.UP * .05, {mesh = _roca(), n = 34 * k, life = 1.15, vel = [1.8 * h, 4.0 * h], spread = 48.0, grav = -10.5, size = [.03 * h, .10 * h], c0 = Color.WHITE, c1 = Color.WHITE, ring = .25 * h, rad = [.3 * h, 1.2 * h], spin = 600.0})
			_part(q + Vector3.UP * .06, {tex = "smoke", n = 46 * k, life = 1.35, vel = [.2 * h, 1.1 * h], spread = 70.0, damp = 2.2, size = [.30 * h, .58 * h], grow = [.45, 1.6], c0 = Color(po, .55), ring = .30 * h, rad = [1.6 * h * k, 3.2 * h * k], spin = 45.0}); _chispas(q + Vector3.UP * .08, 26, 3.6 * h, hd)
		"rocks": _part(p, {mesh = _roca(), n = 14, life = .9, vel = [.8 * h, 2.0 * h], spread = 100.0, grav = -9.5, size = [.02 * h, .06 * h], c0 = Color.WHITE, c1 = Color.WHITE, spin = 600.0}); _part(p, {tex = "smoke", n = 12, life = .7, vel = [.3 * h, .9 * h], spread = 180.0, damp = 2.0, size = [.14 * h, .28 * h], grow = [.5, 1.5], c0 = Color(po, .45), spin = 50.0}); _golpe(p, h, hd)
		"bones": _part(p + Vector3.UP * .15 * h, {mesh = _hueso(), n = 14, life = 1.2, vel = [1.0 * h, 2.1 * h], spread = 70.0, grav = -8.5, size = [.07 * h, .15 * h], c0 = Color.WHITE, c1 = Color.WHITE, ball = .2 * h, spin = 700.0}); _efecto({fx = "dust_ring", t = 0}, L)
		"hit", "bite": _golpe(p, h, hd)
		"venom_hit": _gotas(p, 16, 1.6 * h, h * .8); _part(p, {tex = "dot", add = true, n = 1, life = .16, size = [.5 * h, .5 * h], grow = [.6, 1.2], c0 = Color(col, .7)})
		"roar", "sonic":
			var m := ancla("@mouth"); var n := 4 if e.fx == "roar" else 7; var du := .5 * L if e.fx == "roar" else float(e.get("d", .4)) * L
			for i in n: _luego(i * du / n, func() -> void: _onda(ancla("@mouth") + fr * .12 * h, h * (1.1 if e.fx == "roar" else 1.5), fr))
			_part(piso(global_position) + Vector3.UP * .05, {tex = "smoke", n = 20, life = 1.1, expl = .3, vel = [.05, .3 * h], spread = 60.0, damp = 1.6, size = [.16 * h, .32 * h], grow = [.5, 1.6], c0 = Color(po, .30), ring = .35 * h, rad = [.9 * h, 1.8 * h], spin = 40.0}); _luz(m, col, .7, 2.0 * h, .6)
		"trail", "claw", "streak": _cintas.append({t = 0.0, d = float(e.get("d", .25)) * L, m = e.fx, h = [], n = null})
		"charge": var g := _part(p, {tex = "dot", add = true, n = 46, life = .42, loop = true, local = true, ball = .55 * h, hacia = 1.25 * h, size = [.03 * h, .08 * h], grow = [.4, 1.0], c0 = Color(hd, .0), c1 = hd, fin = .2}); g.set_meta("b", b); _sigue(g, b, e.d * L); var g2 := _part(p, {tex = "dot", add = true, n = 6, life = .30, loop = true, local = true, size = [.30 * h, .55 * h], grow = [.3, 1.0], c0 = Color(col, .42)}); _sigue(g2, b, e.d * L)
		"bolt": _proyectil(p, fr, e.get("hs", ""), false)
		"spit": _proyectil(p, fr, e.get("hs", ""), true)
		"nova":
			var q := piso(global_position); _plano(q + Vector3.UP * .06, SH_RING, 4.4 * h, .75, Color(col.lightened(.2), 1)); _luego(.12, func() -> void: _plano(q + Vector3.UP * .07, SH_RING, 3.0 * h, .65, Color(col, .8))); _plano(q + Vector3.UP * .03, SH_CRACK, 2.4 * h, 1.9, col, true, {s = randf() * 9.0}); _luz(q + Vector3.UP * .8 * h, col, 7.0, 5.0 * h, .7)
			_part(q + Vector3.UP * .1 * h, {tex = "flame", add = true, up = true, n = 34, life = .75, vel = [1.2 * h, 2.4 * h], spread = 10.0, damp = 2.0, size = [.20 * h, .42 * h], grow = [1.0, .3], c0 = Color(col, .42), ring = .75 * h, rad = [.6 * h, 1.4 * h]}); _part(q + Vector3.UP * .4 * h, {tex = "dot", add = true, n = 60, life = 1.1, vel = [.8 * h, 2.6 * h], spread = 180.0, damp = 2.2, size = [.03 * h, .09 * h], grow = [1.0, .2], c0 = hd, turb = 1.2, ball = .3 * h}); _chispas(q + Vector3.UP * .5 * h, 24, 4.0 * h, hd)
		"fire": _part(piso(p) + Vector3.UP * .05, {tex = "flame", add = true, up = true, n = 46, life = .85, expl = .75, vel = [1.0 * h, 2.6 * h], spread = 22.0, damp = 1.8, size = [.18 * h, .42 * h], grow = [1.0, .25], c0 = Color(col, .34), c1 = Color(col.darkened(.4), 0), ring = .45 * h, rad = [.2 * h, .9 * h]}); _part(piso(p), {tex = "dot", add = true, n = 60, life = 1.6, vel = [1.2 * h, 2.8 * h], spread = 40.0, grav = -1.2, size = [.015 * h, .04 * h], c0 = hd, turb = 1.5, ring = .4 * h})
		"leaves": _hojas(ancla("Crown") + Vector3.UP * .2 * h, int(22 * k), h)
		"roots":
			for i in 9: var an := TAU * i / 9.0 + randf() * .3; var r := h * randf_range(.42, .72); _luego(i * .025, func() -> void: _raiz(piso(global_position) + Vector3(cos(an), 0, sin(an)) * r + fr * .25 * h, h * randf_range(.20, .36), an))
		"spores": _part(ancla("Cap") + Vector3.UP * .15 * h, {tex = "smoke", n = 34 * k, life = 1.9, vel = [.3 * h, 1.1 * h], spread = 100.0, damp = 1.1, size = [.18 * h, .36 * h], grow = [.4, 1.5], c0 = Color(col.lerp(Color.WHITE, .2), .42), ring = .32 * h, rad = [.4 * h, 1.2 * h], spin = 30.0, turb = .8}); _part(ancla("Cap"), {tex = "dot", add = true, n = 46 * k, life = 2.2, vel = [.3 * h, 1.4 * h], spread = 100.0, damp = .9, grav = -.25, size = [.02 * h, .05 * h], c0 = hd, ball = .3 * h, turb = 1.4})
		"coins": _part(ancla("@mouth"), {mesh = _moneda(), n = 22 * k, life = 1.3, expl = .85, vel = [1.8 * h, 3.6 * h], dir = Vector3(0, 1, .35).rotated(Vector3.UP, global_rotation.y), spread = 36.0, grav = -9.0, size = [.06 * h, .10 * h], c0 = Color.WHITE, c1 = Color.WHITE, spin = 800.0}); _part(ancla("@mouth"), {tex = "spark", add = true, n = 10 * k, life = .6, vel = [.4 * h, 1.4 * h], spread = 70.0, size = [.10 * h, .22 * h], grow = [1.0, .1], c0 = hd, spin = 200.0, damp = 1.0})
		"splat": _gotas(piso(p) + Vector3.UP * .06 * h, int(22 * k), 2.1 * h * sqrt(k), h); _charco(piso(p), h * (.9 + .5 * k))
		"ring": _plano(piso(p) + Vector3.UP * .05, SH_RING, 4.6 * h, .6, Color(col, .9)); _luz(p + Vector3.UP * .3, col, 3.0, 4.0 * h, .4)
		"souls": _part(ancla("Chest"), {tex = "soul", add = true, up = true, n = 9, life = 1.5, expl = .6, vel = [.7 * h, 1.5 * h], spread = 60.0, damp = .5, size = [.16 * h, .30 * h], grow = [.4, 1.2], c0 = Color(col, .9), ball = .25 * h, turb = 1.6})
		"fade": _desaparece()
func _chispas(p: Vector3, n: int, v: float, c: Color) -> void: _part(p, {tex = "spark", add = true, align = true, n = n, life = .42, vel = [v * .5, v], spread = 90.0, damp = 4.0, grav = -5.0, size = [.10 * alto, .20 * alto], grow = [1.0, .1], c0 = c})
func _golpe(p: Vector3, h: float, c: Color) -> void:
	_part(p, {tex = "dot", add = true, n = 1, life = .14, size = [.48 * h, .48 * h], grow = [.5, 1.2], c0 = Color(col, .6)}); _part(p, {tex = "spark", add = true, n = 4, life = .16, size = [.45 * h, .70 * h], grow = [.6, 1.1], c0 = Color(col_t.lerp(col, .3), .85)}); _chispas(p, 14, 3.0 * h, c); _luz(p, col, 2.2, 2.2 * h, .22)
func _gotas(p: Vector3, n: int, v: float, h: float) -> void: _part(p, {tex = "drop", n = n, life = .75, vel = [v * .45, v], spread = 62.0, grav = -8.5, size = [.035 * h, .11 * h], grow = [1.0, .5], c0 = Color(col, .92), c1 = Color(col, .7), ring = .2 * h, rad = [.4 * h, 1.4 * h]})
func _charco(p: Vector3, r: float) -> void:
	var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE * r; m.mesh = q; var s := StandardMaterial3D.new(); s.albedo_texture = tex("smoke"); s.albedo_color = Color(col, .55); s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.roughness = .12; s.metallic_specular = .8; m.material_override = s; _fuera().add_child(m); m.global_position = p + Vector3.UP * (.015 + randf() * .01); m.rotation = Vector3(-PI / 2, randf() * TAU, 0); m.scale = Vector3.ONE * .4
	var t := m.create_tween(); t.tween_property(m, "scale", Vector3.ONE, .14).set_ease(Tween.EASE_OUT); t.tween_property(s, "albedo_color:a", 0.0, .9); t.tween_callback(m.queue_free)
func _onda(p: Vector3, r: float, fr: Vector3) -> void: var m := _plano(p, SH_ONDA, r, .55, Color(col.lerp(Color.WHITE, .45), .55), false); var t := m.create_tween(); t.set_parallel(); t.tween_property(m, "global_position", p + fr * r * .9, .55); t.tween_property(m, "scale", Vector3.ONE * 1.7, .55)
func _luego(d: float, f: Callable) -> void:
	if d <= 0: f.call(); return
	get_tree().create_timer(d).timeout.connect(func() -> void:
		if is_inside_tree(): f.call())
func _sigue(g: Node3D, b: String, d: float) -> void: _vivos.append([g, b, d])
func _hojas(p: Vector3, n: int, h: float) -> void: var f: Dictionary = datos.fx; var c := Color(f.get("leafvar", {}).get(variant, f.get("leaf", "7fbf3a"))); _part(p, {tex = "leaf", n = n, life = 2.4, expl = .8, vel = [.3 * h, 1.1 * h], spread = 110.0, grav = -.9, damp = .7, size = [.05 * h, .09 * h], c0 = c, c1 = c, box = Vector3(.3, .12, .3) * h, spin = 260.0, turb = 1.6})
func _raiz(p: Vector3, l: float, an: float) -> void:
	var m := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = .01; c.bottom_radius = l * .17; c.height = l * 1.6; c.radial_segments = 7; var s := StandardMaterial3D.new(); s.albedo_color = Color(.33, .21, .13); s.roughness = 1.0; c.material = s; m.mesh = c; _fuera().add_child(m); m.global_position = p - Vector3.UP * l; m.rotation = Vector3(sin(an) * .5, 0, -cos(an) * .5); _part(p, {tex = "smoke", n = 6, life = .7, vel = [.3, .9], spread = 60.0, damp = 1.5, size = [.15, .3], grow = [.5, 1.4], c0 = Color(.5, .42, .33, .5)})
	var t := m.create_tween(); t.tween_property(m, "global_position", p + Vector3.UP * l * .55, .12).set_ease(Tween.EASE_OUT); t.tween_interval(.45); t.tween_property(m, "global_position", p - Vector3.UP * l, .4).set_ease(Tween.EASE_IN); t.tween_callback(m.queue_free)
func _proyectil(p: Vector3, fr: Vector3, hs: String, arco: bool) -> void:
	var n := Node3D.new(); _fuera().add_child(n); _bolas = _bolas.filter(func(x): return is_instance_valid(x)); _bolas.append(n); n.global_position = p; var h := alto; var hd := Color(col.r * 1.8, col.g * 1.8, col.b * 1.8); var fin := piso(p) + fr * 2.4 * h + (Vector3.ZERO if arco else Vector3.UP * p.y * .75)
	if arco: _part(p, {tex = "drop", n = 22, life = .55, loop = true, local = false, vel = [.1, .5 * h], spread = 180.0, grav = -3.0, size = [.05 * h, .14 * h], grow = [1.0, .3], c0 = Color(col, .95), c1 = Color(col, .8), ball = .06 * h}, n)
	else: _part(p, {tex = "dot", add = true, n = 3, life = .2, loop = true, local = true, size = [.42 * h, .55 * h], c0 = Color(col, .75), fin = 1.0}, n); _part(p, {tex = "flame", add = true, n = 40, life = .4, loop = true, vel = [.0, .3 * h], spread = 180.0, size = [.14 * h, .30 * h], grow = [1.0, .1], c0 = Color(hd, .8), ball = .05 * h, spin = 90.0}, n)
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = 1.6; l.omni_range = 2.0 * h; n.add_child(l); var du := .46 if arco else .38; var t := n.create_tween()
	t.tween_method(func(u: float) -> void: n.global_position = p.lerp(fin, u) + Vector3.UP * (.45 * h * sin(PI * u) if arco else 0.0), 0.0, 1.0, du)
	t.tween_callback(func() -> void:
		if hs != "" and sounds: _son(hs, fin)
		if arco: _gotas(fin + Vector3.UP * .05, 30, 1.9 * h, h); _charco(fin, 1.5 * h); _part(fin + Vector3.UP * .1, {tex = "smoke", n = 14, life = 1.5, vel = [.1, .5 * h], spread = 70.0, damp = .8, size = [.2 * h, .4 * h], grow = [.4, 1.4], c0 = Color(col, .30), ring = .2 * h, rad = [.1, .5 * h], spin = 30.0})
		else: _golpe(fin, h * 1.4, hd); _part(fin, {tex = "flame", add = true, n = 22, life = .5, vel = [.6 * h, 1.8 * h], spread = 180.0, damp = 2.0, size = [.16 * h, .34 * h], grow = [1.0, .2], c0 = Color(col, .9)})
		for c in n.get_children(): if c is GPUParticles3D: c.emitting = false
		l.queue_free(); get_tree().create_timer(.8).timeout.connect(n.queue_free))
func _desaparece() -> void:
	var su: Array[ShaderMaterial] = []
	for i in malla.mesh.get_surface_count():
		var o := malla.mesh.surface_get_material(i) as BaseMaterial3D; var s := ShaderMaterial.new(); s.shader = _sh(SH_FADE); s.set_shader_parameter("c", col); s.set_shader_parameter("esc", alto)
		if o: s.set_shader_parameter("ta", o.albedo_texture); s.set_shader_parameter("tn", o.normal_texture); s.set_shader_parameter("to", o.roughness_texture); s.set_shader_parameter("te", o.emission_texture); s.set_shader_parameter("em", o.emission_energy_multiplier if o.emission_enabled and o.emission_texture else 0.0); s.set_shader_parameter("met", o.metallic)
		malla.set_surface_override_material(i, s); su.append(s)
	var t := create_tween(); t.tween_method(func(v: float) -> void:
		for s in su: s.set_shader_parameter("t", v), 0.0, 1.0, 1.15)
	_part(piso(ancla("Hips" if esq.find_bone("Hips") >= 0 else "")) + Vector3.UP * .1 * alto, {tex = "dot", add = true, n = 50, life = 1.5, expl = .25, vel = [.3 * alto, 1.0 * alto], spread = 25.0, size = [.02 * alto, .06 * alto], c0 = Color(col.r * 1.6, col.g * 1.6, col.b * 1.6), box = Vector3(.4, .1, .5) * alto, turb = 1.0})
func _aura(a: String) -> void:
	var h := alto; var hd := Color(col.r * 1.6, col.g * 1.6, col.b * 1.6); var o := {}; var b := "Chest"
	match a:
		"embers": o = {tex = "dot", add = true, n = 26, life = 1.7, vel = [.15 * h, .5 * h], spread = 30.0, size = [.010 * h, .028 * h], c0 = hd, box = Vector3(.42, .35, .3) * h, turb = 1.0}
		"motes": o = {tex = "dot", add = true, n = 12, life = 2.2, vel = [.03 * h, .14 * h], spread = 60.0, size = [.010 * h, .024 * h], c0 = Color(hd, .8), box = Vector3(.4, .4, .3) * h, turb = .6}
		"soul_fire": b = "Hips"; o = {tex = "flame", add = true, up = true, n = 20, life = 1.0, vel = [.08 * h, .32 * h], spread = 20.0, size = [.07 * h, .17 * h], grow = [1.0, .2], c0 = Color(col, .36), box = Vector3(.20, .16, .16) * h}
		"tip_glow": b = "@tip"; o = {tex = "dot", add = true, n = 14, life = .9, vel = [.05 * h, .2 * h], spread = 60.0, size = [.02 * h, .06 * h], grow = [1.0, .1], c0 = hd, ball = .05 * h}
		"spore_dust": b = "Cap"; o = {tex = "dot", add = true, n = 12, life = 2.4, vel = [.02 * h, .1 * h], spread = 180.0, grav = -.08, size = [.012 * h, .03 * h], c0 = Color(hd, .7), box = Vector3(.45, .1, .4) * h, turb = .8}
		"falling_leaves": b = "Crown"; var f: Dictionary = datos.fx; o = {tex = "leaf", n = 4, life = 3.0, vel = [.02, .15], spread = 180.0, grav = -.35, size = [.028 * h, .045 * h], c0 = Color(f.get("leafvar", {}).get(variant, f.leaf)), c1 = Color(f.get("leafvar", {}).get(variant, f.leaf)), box = Vector3(.32, .02, .3) * h, spin = 120.0, turb = 1.0}
		"dark": o = {tex = "smoke", n = 10, life = 1.4, vel = [.03, .18 * h], spread = 40.0, size = [.16 * h, .30 * h], grow = [.6, 1.4], c0 = Color(.05, .04, .06, .26), box = Vector3(.2, .15, .6) * h, spin = 25.0}
	if not o.is_empty(): o.loop = true; _sigue(_part(ancla(b), o, self), b, 1e9)
func _cinta(d: float) -> void:
	for i in range(_vivos.size() - 1, -1, -1):
		var v: Array = _vivos[i]; v[2] -= d
		if not is_instance_valid(v[0]): _vivos.remove_at(i); continue
		(v[0] as Node3D).global_position = ancla(v[1])
		if v[2] <= 0: (v[0] as GPUParticles3D).emitting = false; var g: Node = v[0]; get_tree().create_timer(1.0).timeout.connect(func() -> void: if is_instance_valid(g): g.queue_free()); _vivos.remove_at(i)
	for i in range(_cintas.size() - 1, -1, -1):
		var c: Dictionary = _cintas[i]; c.t += d
		if c.n == null: c.n = MeshInstance3D.new(); c.n.mesh = ImmediateMesh.new(); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.vertex_color_use_as_albedo = true; c.n.material_override = m; c.n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _fuera().add_child(c.n)
		if c.t < c.d:
			var a := ancla("@base"); var b := ancla("@tip")
			if c.m == "streak": var l := ancla("Wing3.L"); var r := ancla("Wing3.R"); a = l; b = l.lerp(r, .12); c.h.push_front([a, b, r, r.lerp(l, .12), c.t])
			else: c.h.push_front([a.lerp(b, .25), b, null, null, c.t])
		while c.h.size() and c.t - c.h[-1][4] > .16: c.h.pop_back()
		var im: ImmediateMesh = c.n.mesh; im.clear_surfaces()
		if c.h.size() < 2:
			if c.t >= c.d: c.n.queue_free(); _cintas.remove_at(i)
			continue
		for lado in ([0, 2] if c.m == "streak" else [0]):
			var fr := 3 if c.m == "claw" else 1; im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			for g in fr:
				var u0 := float(g) / fr + (.10 if fr > 1 else 0.0); var u1 := float(g + 1) / fr - (.12 if fr > 1 else 0.0)
				for j in c.h.size() - 1:
					for s in 4:
						var q0: Array = c.h[maxi(j - 1, 0)]; var q1: Array = c.h[j]; var q2: Array = c.h[j + 1]; var q3: Array = c.h[mini(j + 2, c.h.size() - 1)]; var w0 := s / 4.0; var w1 := (s + 1) / 4.0
						var a0: Vector3 = (q1[lado] as Vector3).cubic_interpolate(q2[lado], q0[lado], q3[lado], w0); var a1: Vector3 = (q1[lado] as Vector3).cubic_interpolate(q2[lado], q0[lado], q3[lado], w1); var b0: Vector3 = (q1[lado + 1] as Vector3).cubic_interpolate(q2[lado + 1], q0[lado + 1], q3[lado + 1], w0); var b1: Vector3 = (q1[lado + 1] as Vector3).cubic_interpolate(q2[lado + 1], q0[lado + 1], q3[lado + 1], w1)
						var e0 := pow(1.0 - clampf((c.t - lerpf(q1[4], q2[4], w0)) / .16, 0, 1), 1.5); var e1 := pow(1.0 - clampf((c.t - lerpf(q1[4], q2[4], w1)) / .16, 0, 1), 1.5); var c_in := Color(col_t, 0.0); var c0 := Color(col_t.r, col_t.g, col_t.b, .62 * e0); var c1 := Color(col_t.r, col_t.g, col_t.b, .62 * e1)
						for z in [[a0.lerp(b0, u0), c_in], [a0.lerp(b0, u1), c0], [a1.lerp(b1, u1), c1], [a0.lerp(b0, u0), c_in], [a1.lerp(b1, u1), c1], [a1.lerp(b1, u0), c_in]]: im.surface_set_color(z[1]); im.surface_add_vertex(z[0])
			im.surface_end()
